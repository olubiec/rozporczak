extends Node2D

@export_group("Microscope Depth Tint")
@export var canopy_modulate: Color = Color(0.863, 0.910, 0.784, 1.0) # #DCE8C8
@export var thicket_modulate: Color = Color(0.549, 0.639, 0.569, 1.0) # #8CA391
@export var peat_modulate: Color = Color(0.290, 0.361, 0.322, 1.0)    # #4A5C52
@export var drought_tint: Color = Color(0.902, 0.722, 0.478, 1.0)     # #E6B87A

@export_group("Vertical Zone Bounds (px)")
@export var canopy_y: float = 160.0
@export var thicket_y: float = 430.0
@export var peat_y: float = 720.0

@onready var player: Player = $Player
@onready var follow_camera: Camera2D = get_node_or_null("FollowCamera")
@onready var shelter_marker: Marker2D = $ShelterMarker
@onready var depth_modulate: CanvasModulate = $DepthModulate
@onready var canopy_lights: Array[PointLight2D] = []

var _current_weather_tint: Color = Color.WHITE
var _target_weather_tint: Color = Color.WHITE


func _ready() -> void:
	if shelter_marker != null:
		GameState.set_active_shelter(shelter_marker.global_position)
		player.spawn_position = shelter_marker.global_position
		player.global_position = shelter_marker.global_position
	if follow_camera != null:
		follow_camera.global_position = player.global_position
		follow_camera.reset_smoothing()

	for child in get_children():
		if child is PointLight2D and child.name.begins_with("CanopyLight"):
			canopy_lights.append(child)

	EventBus.weather_phase_changed.connect(_on_weather_phase_changed)
	_on_weather_phase_changed(int(WeatherManager.current_phase))
	_update_depth_lighting(1.0)


func _process(delta: float) -> void:
	_current_weather_tint = _current_weather_tint.lerp(_target_weather_tint, minf(1.0, delta * 2.5))
	_update_depth_lighting(delta)
	if follow_camera != null and player != null:
		follow_camera.global_position = player.global_position


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_weather"):
		WeatherManager.cycle_phase()
	elif event.is_action_pressed(&"debug_reset"):
		player.reset_to_spawn()


func _update_depth_lighting(delta: float) -> void:
	if depth_modulate == null or player == null:
		return
	var py := player.global_position.y
	var depth_col: Color
	if py <= thicket_y:
		var t := clampf((py - canopy_y) / maxf(1.0, thicket_y - canopy_y), 0.0, 1.0)
		depth_col = canopy_modulate.lerp(thicket_modulate, t)
	else:
		var t := clampf((py - thicket_y) / maxf(1.0, peat_y - thicket_y), 0.0, 1.0)
		depth_col = thicket_modulate.lerp(peat_modulate, t)

	var target := depth_col * _current_weather_tint
	if delta >= 1.0:
		depth_modulate.color = target
	else:
		depth_modulate.color = depth_modulate.color.lerp(target, minf(1.0, delta * 5.0))


func _on_weather_phase_changed(phase: int) -> void:
	match phase:
		WeatherManager.WeatherPhase.HUMID:
			_target_weather_tint = Color.WHITE
			_set_canopy_light_energy(1.05, Color(1.0, 0.957, 0.761, 1.0))
		WeatherManager.WeatherPhase.DRYING_WARNING:
			_target_weather_tint = Color.WHITE.lerp(drought_tint, 0.55)
			_set_canopy_light_energy(1.30, Color(1.0, 0.87, 0.58, 1.0))
		WeatherManager.WeatherPhase.DROUGHT:
			_target_weather_tint = drought_tint
			_set_canopy_light_energy(1.55, Color(1.0, 0.76, 0.44, 1.0))


func _set_canopy_light_energy(energy_val: float, light_col: Color) -> void:
	for l in canopy_lights:
		if is_instance_valid(l):
			l.energy = energy_val
			l.color = light_col
