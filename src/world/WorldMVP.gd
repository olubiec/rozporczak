class_name WorldMVP
extends Node2D

const THICKET_HUMID_MOD := Color(0.188, 0.271, 0.278, 1.0)    # #304547 cool emerald-forest twilight
const THICKET_DRYING_MOD := Color(0.329, 0.306, 0.263, 1.0)   # transitional muted dusk
const THICKET_DROUGHT_MOD := Color(0.431, 0.345, 0.251, 1.0)  # #6E5840 parched warm shadow

const CANOPY_HUMID_MOD := Color(0.961, 0.929, 0.784, 1.0)     # #F5EDC8 bright warm canopy
const CANOPY_DRYING_MOD := Color(0.97, 0.87, 0.66, 1.0)
const CANOPY_DROUGHT_MOD := Color(0.95, 0.76, 0.49, 1.0)

var _sense_timer: float = 0.0
var _sense_target: Vector2 = Vector2.ZERO
var _is_transitioning: bool = false
var _light_tween: Tween = null

@onready var player: Player = $YSort/Player
@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var transition_fade: ColorRect = $TransitionLayer/TransitionFade
@onready var sense_arrow: Sprite2D = $SenseArrow
@onready var ambience_player: AudioStreamPlayer = $AmbiencePlayer
@onready var wind_player: AudioStreamPlayer = $WindPlayer


func _ready() -> void:
	EventBus.weather_phase_changed.connect(_on_weather_changed)
	EventBus.strata_changed.connect(_on_strata_changed)
	EventBus.shelter_sense_triggered.connect(_on_shelter_sense_triggered)
	_setup_audio()
	_apply_lighting(true)
	if sense_arrow != null:
		sense_arrow.visible = false
	if transition_fade != null:
		transition_fade.color.a = 0.0


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_weather"):
		WeatherManager.cycle_phase()
	elif event.is_action_pressed(&"debug_reset"):
		GameState.reset_run()
		WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
		player.reset_to_spawn()


func _process(delta: float) -> void:
	_update_sense_arrow(delta)
	_update_wind_volume(delta)


func transition_player_strata(p: Player, target_pos: Vector2, target_strata: StringName) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	if transition_fade != null:
		var tw := create_tween()
		tw.tween_property(transition_fade, "color:a", 1.0, 0.15)
		await tw.finished
	p.global_position = target_pos
	p.velocity = Vector2.ZERO
	GameState.set_strata(target_strata)
	_apply_lighting(true)
	if transition_fade != null:
		var tw2 := create_tween()
		tw2.tween_property(transition_fade, "color:a", 0.0, 0.15)
		await tw2.finished
	_is_transitioning = false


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
	sense_arrow.global_position = player.global_position + Vector2.from_angle(angle) * 22.0 + Vector2(0, -6)
	sense_arrow.rotation = angle
	sense_arrow.modulate.a = clampf(_sense_timer / 0.8, 0.25, 1.0)


func _apply_lighting(instant: bool) -> void:
	if canvas_modulate == null:
		return
	var target := THICKET_HUMID_MOD
	var is_canopy := GameState.current_strata == &"canopy"
	match WeatherManager.current_phase:
		WeatherManager.WeatherPhase.HUMID:
			target = CANOPY_HUMID_MOD if is_canopy else THICKET_HUMID_MOD
		WeatherManager.WeatherPhase.DRYING_WARNING:
			target = CANOPY_DRYING_MOD if is_canopy else THICKET_DRYING_MOD
		WeatherManager.WeatherPhase.DROUGHT:
			target = CANOPY_DROUGHT_MOD if is_canopy else THICKET_DROUGHT_MOD

	if _light_tween != null and _light_tween.is_valid():
		_light_tween.kill()
	if instant:
		canvas_modulate.color = target
	else:
		_light_tween = create_tween()
		_light_tween.tween_property(canvas_modulate, "color", target, 0.8)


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
