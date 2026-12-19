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
var _light_tween: Tween = null

@onready var player: Player = $Gameplay/Player
@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var sense_arrow: Sprite2D = $SenseArrow
@onready var ambience_player: AudioStreamPlayer = $AmbiencePlayer
@onready var wind_player: AudioStreamPlayer = $WindPlayer
@onready var light_shafts: CanvasItem = get_node_or_null("LightShafts")
@onready var grade_rect: CanvasItem = get_node_or_null("AtmosphereLayer/AmbientVignette")

# Swiatlo i grading wg pogody: [kolor smug, sila smug, susza w gradingu]
const SHAFTS_BY_PHASE := {
	0: [Color("ffe6a0"), 0.16, 0.0],   # wilgotno: miekkie, zlotawe smugi
	1: [Color("ffd27a"), 0.22, 0.35],  # przesychanie: cieplej, ostrzej
	2: [Color("ffb84a"), 0.30, 0.8],   # susza: twarde, bursztynowe slonce
}


func _ready() -> void:
	EventBus.weather_phase_changed.connect(_on_weather_changed)
	EventBus.strata_changed.connect(_on_strata_changed)
	EventBus.shelter_sense_triggered.connect(_on_shelter_sense_triggered)
	_configure_camera_limits()
	_setup_audio()
	_update_strata_from_player(true)
	_apply_lighting(true)
	if sense_arrow != null:
		sense_arrow.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_weather"):
		WeatherManager.cycle_phase()
	elif event.is_action_pressed(&"debug_reset"):
		GameState.reset_run()
		WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
		player.reset_to_spawn()


func _process(delta: float) -> void:
	_update_strata_from_player(false)
	_update_sense_arrow(delta)
	_update_wind_volume(delta)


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


func _on_weather_changed(_phase: int) -> void:
	_apply_lighting(false)


func _on_strata_changed(_strata_name: StringName) -> void:
	_apply_lighting(false)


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


func _apply_lighting(instant: bool) -> void:
	if canvas_modulate == null:
		return
	var target := THICKET_HUMID_MOD
	match GameState.current_strata:
		&"canopy":
			match WeatherManager.current_phase:
				WeatherManager.WeatherPhase.HUMID:
					target = CANOPY_HUMID_MOD
				WeatherManager.WeatherPhase.DRYING_WARNING:
					target = CANOPY_DRYING_MOD
				WeatherManager.WeatherPhase.DROUGHT:
					target = CANOPY_DROUGHT_MOD
		&"substrate":
			match WeatherManager.current_phase:
				WeatherManager.WeatherPhase.HUMID:
					target = SUBSTRATE_HUMID_MOD
				WeatherManager.WeatherPhase.DRYING_WARNING:
					target = SUBSTRATE_DRYING_MOD
				WeatherManager.WeatherPhase.DROUGHT:
					target = SUBSTRATE_DROUGHT_MOD
		_:
			match WeatherManager.current_phase:
				WeatherManager.WeatherPhase.HUMID:
					target = THICKET_HUMID_MOD
				WeatherManager.WeatherPhase.DRYING_WARNING:
					target = THICKET_DRYING_MOD
				WeatherManager.WeatherPhase.DROUGHT:
					target = THICKET_DROUGHT_MOD

	var sh: Array = SHAFTS_BY_PHASE.get(int(WeatherManager.current_phase), SHAFTS_BY_PHASE[0])
	var shaft_mat := light_shafts.material as ShaderMaterial if light_shafts != null else null
	var grade_mat := grade_rect.material as ShaderMaterial if grade_rect != null else null

	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	if instant:
		canvas_modulate.color = target
		if shaft_mat != null:
			shaft_mat.set_shader_parameter(&"ray_color", sh[0])
			shaft_mat.set_shader_parameter(&"strength", sh[1])
		if grade_mat != null:
			grade_mat.set_shader_parameter(&"dryness", sh[2])
	else:
		_light_tween = create_tween().set_parallel(true)
		_light_tween.tween_property(canvas_modulate, "color", target, 0.8)
		if shaft_mat != null:
			_light_tween.tween_property(shaft_mat, "shader_parameter/ray_color", sh[0], 1.6)
			_light_tween.tween_property(shaft_mat, "shader_parameter/strength", sh[1], 1.6)
		if grade_mat != null:
			_light_tween.tween_property(grade_mat, "shader_parameter/dryness", sh[2], 2.4)


func _setup_audio() -> void:
	var amb: AudioStream = load("res://assets/audio/ambience/moss_ambience.wav")
	if amb is AudioStreamWAV:
		(amb as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
	if ambience_player != null and amb != null:
		ambience_player.stream = amb
		ambience_player.play()

	var wnd: AudioStream = load("res://assets/audio/ambience/drought_wind.wav")
	if wnd is AudioStreamWAV:
		(wnd as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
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
	wind_player.volume_db = move_toward(wind_player.volume_db, target_db, 28.0 * delta)
