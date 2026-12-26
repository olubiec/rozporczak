class_name MossCrossSection
extends Node2D

const WORLD_RECT := Rect2i(0, 0, 1680, 760)
const CANOPY_Y_THRESHOLD := 235.0
const SUBSTRATE_Y_THRESHOLD := 515.0

const THICKET_HUMID_MOD := Color(0.66, 0.80, 0.78, 1.0) # chlodny polmrok Gestwiny (reszte klimatu robi atmosphere_grade)
const THICKET_DRYING_MOD := Color(0.74, 0.78, 0.68, 1.0)
const THICKET_DROUGHT_MOD := Color(0.82, 0.74, 0.60, 1.0)

const SUBSTRATE_HUMID_MOD := Color(0.56, 0.66, 0.68, 1.0)
const SUBSTRATE_DRYING_MOD := Color(0.64, 0.66, 0.60, 1.0)
const SUBSTRATE_DROUGHT_MOD := Color(0.72, 0.64, 0.52, 1.0)

const CANOPY_HUMID_MOD := Color(0.96, 0.93, 0.80, 1.0)
const CANOPY_DRYING_MOD := Color(0.97, 0.86, 0.65, 1.0)
const CANOPY_DROUGHT_MOD := Color(0.95, 0.75, 0.48, 1.0)

var _sense_timer: float = 0.0
var _sense_target: Vector2 = Vector2.ZERO

@onready var player: Player = $Gameplay/Player
@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var sense_arrow: Sprite2D = $SenseArrow
@onready var ambience_player: AudioStreamPlayer = $AmbiencePlayer
@onready var wind_player: AudioStreamPlayer = $WindPlayer
@onready var light_shafts: CanvasItem = get_node_or_null("LightShafts")
@onready var grade_rect: CanvasItem = get_node_or_null("AtmosphereLayer/AmbientVignette")

# Klimat jest plynny: [wilgotno, przesycha, susza] dla suchosci 0, 0.5 i 1.
const STRATA_MODS := [
	[CANOPY_HUMID_MOD, CANOPY_DRYING_MOD, CANOPY_DROUGHT_MOD],
	[THICKET_HUMID_MOD, THICKET_DRYING_MOD, THICKET_DROUGHT_MOD],
	[SUBSTRATE_HUMID_MOD, SUBSTRATE_DRYING_MOD, SUBSTRATE_DROUGHT_MOD],
]
const SHAFT_COLORS := [Color("ffe6a0"), Color("ffd27a"), Color("ffb84a")]
const SHAFT_STRENGTH := [0.16, 0.21, 0.27]
## Ile suchosci trafia na caly ekran. Reszte pokazuje sam mech (organic_moss_world: dryness).
const GRADE_DRYNESS := 0.45

## 0 = mokro, 1 = pelna susza. Zmienia sie powoli za pogoda.
var dryness: float = 0.0
var _climate_fast: float = 0.0
## Ustawia DroughtSky: dolna granica suchosci (zapowiedz i susza) oraz zielenienie po ulewie.
var dryness_floor: float = 0.0
## Jasnosc dnia Wielkiej Suszy (1 = zwykla), ustawia DroughtSky.
var day_light: float = 1.0
var _light_now: float = 1.0
var greening: bool = false


func _ready() -> void:
	# przeskok czasu odbywa sie pod zaslona, wiec mech moze nasiaknac szybciej
	EventBus.timelapse_finished.connect(func(_b, _p): _climate_fast = 4.0)
	EventBus.shelter_sense_triggered.connect(_on_shelter_sense_triggered)
	_configure_camera_limits()
	_setup_audio()
	_update_strata_from_player(true)
	_update_climate(0.0)
	if sense_arrow != null:
		sense_arrow.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if debug_keys_on(event) and event.is_action_pressed(&"debug_weather"):
		WeatherManager.cycle_phase()


## Skroty robocze dzialaja tylko w edytorze i tylko z Shiftem: przypadkowy klawisz nie rusza gry.
static func debug_keys_on(event: InputEvent) -> bool:
	return OS.is_debug_build() and event is InputEventKey and (event as InputEventKey).shift_pressed


func _process(delta: float) -> void:
	_update_strata_from_player(false)
	_update_sense_arrow(delta)
	_update_wind_volume(delta)
	_update_ambience_cover(delta)
	_update_climate(delta)


func _configure_camera_limits() -> void:
	if player == null:
		return
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = WORLD_RECT.position.x
		cam.limit_top = WORLD_RECT.position.y
		cam.limit_right = WORLD_RECT.end.x
		cam.limit_bottom = WORLD_RECT.end.y
		cam.limit_smoothed = true
		if cam is SmoothCamera:
			cam.position_smoothing_enabled = false
			(cam as SmoothCamera).sync_to_target()
		else:
			cam.position_smoothing_enabled = true


func _update_strata_from_player(force_emit: bool) -> void:
	if player == null:
		return
	var y := player.global_position.y
	var target_strata: StringName = &"thicket"
	if y < CANOPY_Y_THRESHOLD:
		target_strata = &"canopy"
	elif y > SUBSTRATE_Y_THRESHOLD:
		target_strata = &"substrate"
	if force_emit or GameState.current_strata != target_strata:
		GameState.set_strata(target_strata)


func _on_shelter_sense_triggered(target_position: Vector2) -> void:
	_sense_target = target_position
	_sense_timer = 3.0
	if sense_arrow != null:
		sense_arrow.visible = true


func _update_sense_arrow(delta: float) -> void:
	if sense_arrow == null or not sense_arrow.visible:
		return
	_sense_timer -= delta
	if _sense_timer <= 0.0 or player == null:
		sense_arrow.visible = false
		return
	var dir := (_sense_target - player.global_position)
	if dir.length() < 16.0:
		sense_arrow.visible = false
		return
	var angle := dir.angle()
	sense_arrow.global_position = player.global_position + Vector2.from_angle(angle) * 24.0 + Vector2(0, -10)
	sense_arrow.rotation = angle
	sense_arrow.modulate.a = clampf(_sense_timer / 0.8, 0.25, 1.0)


## Docelowa suchosc z fazy i jej postepu: mech zaczyna schnac pod koniec wilgotnej fazy
## i dochodzi do suszy stopniowo, bez skoku na granicy faz.
func _dryness_target() -> float:
	var t := WeatherManager.get_phase_progress()
	match WeatherManager.current_phase:
		WeatherManager.WeatherPhase.DRYING_WARNING:
			return lerpf(0.15, 0.6, t)
		WeatherManager.WeatherPhase.DROUGHT:
			return lerpf(0.6, 1.0, minf(1.0, t * 1.6))
	return 0.15 * smoothstep(0.6, 1.0, t)


func _update_climate(delta: float) -> void:
	_climate_fast = maxf(0.0, _climate_fast - delta)
	var target := 0.0 if greening else maxf(_dryness_target(), dryness_floor)
	if greening:
		_climate_fast = maxf(_climate_fast, 0.1)
	var secs := Tuning.world.dry_out_s if target > dryness else Tuning.world.soak_s
	if _climate_fast > 0.0:
		secs = minf(secs, 2.5)
	dryness = move_toward(dryness, target, delta / maxf(0.1, secs))
	if canvas_modulate == null:
		return
	# strefy przechodza w siebie na ok. 120 px glebokosci
	var y := player.global_position.y if player != null else 400.0
	var to_thicket := smoothstep(CANOPY_Y_THRESHOLD - 60.0, CANOPY_Y_THRESHOLD + 60.0, y)
	var to_substrate := smoothstep(SUBSTRATE_Y_THRESHOLD - 60.0, SUBSTRATE_Y_THRESHOLD + 60.0, y)
	var c: Color = _key3(STRATA_MODS[0]).lerp(_key3(STRATA_MODS[1]), to_thicket).lerp(_key3(STRATA_MODS[2]), to_substrate)
	_light_now = lerpf(_light_now, day_light, 1.0 - exp(-1.2 * delta))
	canvas_modulate.color = Color(c.r * _light_now, c.g * _light_now, c.b * _light_now)
	var shaft_mat := light_shafts.material as ShaderMaterial if light_shafts != null else null
	if shaft_mat != null:
		shaft_mat.set_shader_parameter(&"ray_color", _key3(SHAFT_COLORS))
		shaft_mat.set_shader_parameter(&"strength", _key3(SHAFT_STRENGTH))
	var grade_mat := grade_rect.material as ShaderMaterial if grade_rect != null else null
	if grade_mat != null:
		grade_mat.set_shader_parameter(&"dryness", dryness * GRADE_DRYNESS)
	_apply_ground_dryness(dryness)


## Wartosc miedzy trzema kluczami dla biezacej suchosci.
func _key3(k: Array) -> Variant:
	return lerp(k[0], k[1], dryness * 2.0) if dryness < 0.5 else lerp(k[1], k[2], dryness * 2.0 - 1.0)


func _apply_ground_dryness(_d: float) -> void:
	pass


func _setup_audio() -> void:
	var amb: AudioStream = load("res://assets/audio/ambience/moss_ambience.wav")
	if amb != null:
		AudioTable.looped(amb)
	if ambience_player != null and amb != null:
		ambience_player.stream = amb
		ambience_player.play()

	var wnd: AudioStream = load("res://assets/audio/ambience/drought_wind.wav")
	if wnd != null:
		AudioTable.looped(wnd)
	if wind_player != null and wnd != null:
		wind_player.stream = wnd
		wind_player.volume_db = -48.0
		wind_player.play()


func _update_wind_volume(delta: float) -> void:
	if wind_player == null or player == null:
		return
	var target_db := -48.0
	var exp_lvl := player.get_current_exposure()
	if WeatherManager.current_phase == WeatherManager.WeatherPhase.DRYING_WARNING:
		target_db = -22.0 if exp_lvl >= 1 else -34.0
	elif WeatherManager.current_phase == WeatherManager.WeatherPhase.DROUGHT:
		target_db = -6.0 if exp_lvl == 2 else (-14.0 if exp_lvl == 1 else -28.0)
	if MusicDirector.ambience.covers():
		target_db = -80.0
	wind_player.volume_db = move_toward(wind_player.volume_db, target_db, 28.0 * delta)


## Gdy tlo ma plik amb_* dla tej sytuacji, stary wav mchu cichnie (i wraca, gdy pliku nie ma).
func _update_ambience_cover(delta: float) -> void:
	if ambience_player == null:
		return
	var covered: bool = MusicDirector.ambience.covers()
	if not ambience_player.has_meta(&"base_db"):
		ambience_player.set_meta(&"base_db", ambience_player.volume_db)
	var target: float = -80.0 if covered else float(ambience_player.get_meta(&"base_db"))
	ambience_player.volume_db = move_toward(ambience_player.volume_db, target, 28.0 * delta)
