class_name Player
extends CharacterBody2D

@export_group("Movement")
## ~2.4x a real tardigrade (0.235 body lengths/s): see NIESPORCZAK_REFERENCJE.md
@export var crawl_speed: float = 16.0
@export var crawl_accel: float = 180.0
@export var crawl_friction: float = 210.0
## Exponential response (1/s): soft, gooey start and stop instead of linear ramps.
@export var crawl_response: float = 6.5
@export var crawl_brake: float = 9.0
@export var swim_speed: float = 54.0
@export var swim_accel: float = 155.0
@export var swim_drag: float = 80.0
@export var swim_open_speed: float = 22.0
@export var swim_open_accel: float = 52.0
@export var swim_open_drag: float = 28.0
@export var swim_grip_speed: float = 38.0
@export var swim_grip_accel: float = 175.0
@export var swim_grip_drag: float = 135.0
@export var swim_grip_radius: float = 14.0
@export var surface_tension_delay: float = 0.22
@export var surface_tension_speed_mult: float = 0.30
@export var gravity: float = 280.0
@export var max_fall_speed: float = 240.0

@export_group("Tun & Curling")
@export var curl_duration: float = 1.5
@export var tun_roll_gravity: float = 0.55
@export var tun_roll_friction: float = 26.0
@export var tun_max_roll_speed: float = 60.0

@export_group("Biology & Hydration")
@export var max_hydration: float = 100.0
@export var water_regen_rate: float = 25.0
@export var air_drain_rate: float = 1.8
@export var dehydrated_threshold: float = 25.0
@export var dehydrated_speed_multiplier: float = 0.60

var hydration: float = 100.0
var facing_vec: Vector2 = Vector2.RIGHT
var facing_left: bool = false
var facing_cardinal: StringName = &"side"
var spawn_position: Vector2 = Vector2.ZERO
var current_water_zones: Array[Area2D] = []
var current_exposure_zones: Array[Area2D] = []
var current_interactables: Array[Area2D] = []
var surface_tension_timer: float = 0.0
var is_water_gripping: bool = false
var water_grip_normal: Vector2 = Vector2.UP
var water_grip_point: Vector2 = Vector2.ZERO
var smoothed_floor_normal: Vector2 = Vector2.UP
var _was_on_floor: bool = true

@onready var visual_root: Node2D = $VisualRoot
@onready var shadow_sprite: Sprite2D = $VisualRoot/ShadowSprite
@onready var rig: TardigradeSprite = $VisualRoot/TardigradeSprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var tun_shape: CollisionShape2D = $TunShape
@onready var water_detector: Area2D = $WaterDetector
@onready var exposure_detector: Area2D = $ExposureDetector
@onready var interact_detector: Area2D = $InteractDetector
@onready var interaction_pivot: Node2D = $InteractionPivot
@onready var pierce_hitbox: Area2D = $InteractionPivot/PierceHitbox
@onready var surface_drops: CPUParticles2D = $SurfaceDrops
@onready var state_machine: StateMachine = $StateMachine
@onready var crawl_sfx: AudioStreamPlayer = $AudioPlayers/CrawlSFX
@onready var splash_sfx: AudioStreamPlayer = $AudioPlayers/SplashSFX
@onready var pierce_sfx: AudioStreamPlayer = $AudioPlayers/PierceSFX
@onready var curl_sfx: AudioStreamPlayer = $AudioPlayers/CurlSFX
@onready var sense_sfx: AudioStreamPlayer = $AudioPlayers/SenseSFX


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_max_angle = deg_to_rad(62.0)
	floor_snap_length = 6.0
	floor_constant_speed = true
	floor_stop_on_slope = true
	gravity = float(ProjectSettings.get_setting("physics/2d/default_gravity", 280.0))

	spawn_position = global_position
	if GameState.active_shelter_pos == Vector2.ZERO:
		GameState.set_active_shelter(spawn_position)
	if rig != null:
		rig.setup(self)
	_setup_audio()
	water_detector.area_entered.connect(_on_water_area_entered)
	water_detector.area_exited.connect(_on_water_area_exited)
	exposure_detector.area_entered.connect(_on_exposure_area_entered)
	exposure_detector.area_exited.connect(_on_exposure_area_exited)
	interact_detector.area_entered.connect(_on_interact_area_entered)
	interact_detector.area_exited.connect(_on_interact_area_exited)
	EventBus.player_gut_color_changed.connect(_on_gut_color_changed)
	_on_gut_color_changed(GameState.gut_color)

	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	state_machine.init(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sense"):
		if sense_sfx.stream != null:
			sense_sfx.play()
		EventBus.shelter_sense_triggered.emit(GameState.active_shelter_pos)
	state_machine.process_input(event)


func _process(delta: float) -> void:
	state_machine.process_frame(delta)


func _physics_process(delta: float) -> void:
	if surface_tension_timer > 0.0:
		surface_tension_timer = maxf(0.0, surface_tension_timer - delta)
	state_machine.process_physics(delta)


func apply_gravity(delta: float) -> void:
	velocity.y = minf(max_fall_speed, velocity.y + gravity * delta)


## move_and_slide + soft landing squash + smoothed floor normal for the tilt.
func soft_move_and_slide() -> void:
	var fall_speed := velocity.y
	move_and_slide()
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor and rig != null:
		rig.notify_landed(fall_speed)
	_was_on_floor = on_floor


## Exponential approach: frame-rate independent, eases into the target speed.
func approach_speed_x(target: float, response: float, delta: float) -> void:
	velocity.x = lerpf(velocity.x, target, 1.0 - exp(-response * delta))
	if absf(velocity.x - target) < 0.5:
		velocity.x = target


## Slope tilt from a low-passed floor normal: no snapping at polygon vertices.
func update_floor_tilt(delta: float) -> void:
	if is_on_floor():
		var n := get_floor_normal()
		smoothed_floor_normal = smoothed_floor_normal.lerp(n, clampf(14.0 * delta, 0.0, 1.0)).normalized()
		update_slope_tilt(delta, smoothed_floor_normal.angle() + PI * 0.5, 10.0)
	else:
		smoothed_floor_normal = smoothed_floor_normal.lerp(Vector2.UP, clampf(6.0 * delta, 0.0, 1.0)).normalized()
		update_slope_tilt(delta, 0.0, 6.0)


## TUN: swap the 16x11 crawling capsule for an ~11x11 circle that can roll.
func set_tun_shape(enabled: bool) -> void:
	if tun_shape == null:
		return
	collision_shape.set_deferred(&"disabled", enabled)
	tun_shape.set_deferred(&"disabled", not enabled)


## Called by TardigradeSprite on crawl footfalls (frames 0 and 3).
func on_footstep() -> void:
	if crawl_sfx.stream != null and is_on_floor():
		crawl_sfx.pitch_scale = randf_range(0.92, 1.08)
		crawl_sfx.play()


func update_slope_tilt(delta: float, target_angle: float, weight: float = 12.0) -> void:
	if visual_root == null:
		return
	var clamped := clampf(target_angle, deg_to_rad(-55.0), deg_to_rad(55.0))
	visual_root.rotation = lerp_angle(visual_root.rotation, clamped, clampf(weight * delta, 0.0, 1.0))


func detect_submerged_surface() -> Dictionary:
	var space_state := get_world_2d().direct_space_state
	var origin := global_position + Vector2(0.0, -6.0)
	var best_dist := INF
	var best_res: Dictionary = {"hit": false}
	for i in range(8):
		var angle := (float(i) / 8.0) * TAU
		var dir := Vector2.from_angle(angle)
		var query := PhysicsRayQueryParameters2D.create(origin, origin + dir * swim_grip_radius, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var d := origin.distance_to(hit["position"])
			if d < best_dist:
				best_dist = d
				best_res = {
					"hit": true,
					"position": hit["position"],
					"normal": hit["normal"],
				}
	return best_res


func is_in_water() -> bool:
	return not current_water_zones.is_empty()


func get_current_exposure() -> int:
	if current_exposure_zones.is_empty():
		return 1
	var has_sheltered := false
	var highest := 0
	for zone in current_exposure_zones:
		if is_instance_valid(zone) and "exposure" in zone:
			var lvl: int = int(zone.get("exposure"))
			if lvl == 0:
				has_sheltered = true
			if lvl > highest:
				highest = lvl
	if has_sheltered:
		return 0
	return highest


func get_exposure_drain_multiplier() -> float:
	match get_current_exposure():
		0:
			return 0.2
		1:
			return 1.0
		_:
			return 1.8


func get_speed_multiplier() -> float:
	var mult := 1.0
	if hydration < dehydrated_threshold:
		mult *= dehydrated_speed_multiplier
	if surface_tension_timer > 0.0 and not is_in_water():
		mult *= surface_tension_speed_mult
	if rig != null:
		# while the barrel is still unwinding the legs only gradually find grip
		mult *= 1.0 - clampf(rig.get_curl_amount(), 0.0, 1.0)
	return mult


## True when the ground ends just ahead of the snout (for the edge-reach pose).
func is_edge_ahead(probe_ahead: float = 11.0, probe_depth: float = 10.0) -> bool:
	if not is_on_floor():
		return false
	var dir := -1.0 if facing_left else 1.0
	var from := global_position + Vector2(dir * probe_ahead, -4.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 4.0 + probe_depth), collision_mask, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func set_facing_vector(dir: Vector2) -> void:
	if dir.length_squared() < 0.002:
		return
	facing_vec = dir.normalized()
	facing_cardinal = &"side"
	if absf(facing_vec.x) > 0.05:
		facing_left = facing_vec.x < 0.0
	if rig != null:
		rig.set_facing(facing_vec)
	interaction_pivot.rotation = facing_vec.angle()


func play_directional_anim(prefix: StringName) -> void:
	var anim_name := StringName("%s_%s" % [prefix, facing_cardinal])
	play_anim(anim_name)


func play_anim(anim_name: StringName) -> void:
	if rig != null:
		rig.set_anim_state(anim_name)


func trigger_surface_tension_exit() -> void:
	surface_tension_timer = surface_tension_delay
	if surface_drops != null:
		surface_drops.restart()
		surface_drops.emitting = true
	if splash_sfx.stream != null:
		var tension_stream := load("res://assets/audio/sfx/surface_tension.wav")
		if tension_stream != null:
			splash_sfx.stream = tension_stream
			splash_sfx.play()


func update_hydration(delta: float, is_protected: bool = false) -> void:
	var prev := hydration
	if is_in_water():
		hydration = minf(max_hydration, hydration + water_regen_rate * delta)
	elif not is_protected:
		var mult := WeatherManager.get_drying_multiplier() * get_exposure_drain_multiplier()
		hydration = maxf(0.0, hydration - air_drain_rate * mult * delta)

	if not is_equal_approx(prev, hydration):
		EventBus.hydration_changed.emit(hydration, max_hydration)


func try_interact() -> bool:
	for area in current_interactables:
		if is_instance_valid(area) and area.has_method("interact"):
			area.call("interact", self)
			return true
	return false


func reset_to_shelter() -> void:
	var target := GameState.active_shelter_pos
	if target == Vector2.ZERO:
		target = spawn_position
	global_position = target
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	is_water_gripping = false
	if visual_root != null:
		visual_root.rotation = 0.0
	if rig != null:
		rig.set_water_grip(false)
		rig.set_curl_target(0.0)
		rig.set_dehydrated(false)
		rig.snap_to_player()
	set_tun_shape(false)
	smoothed_floor_normal = Vector2.UP
	reset_physics_interpolation()
	hydration = maxf(hydration, max_hydration * 0.65)
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	state_machine.transition_to(&"Crawl")


func reset_to_spawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	is_water_gripping = false
	if visual_root != null:
		visual_root.rotation = 0.0
	if rig != null:
		rig.set_water_grip(false)
		rig.set_curl_target(0.0)
		rig.set_dehydrated(false)
		rig.snap_to_player()
	set_tun_shape(false)
	smoothed_floor_normal = Vector2.UP
	reset_physics_interpolation()
	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	state_machine.transition_to(&"Crawl")


func _on_gut_color_changed(tint: Color) -> void:
	if rig != null:
		rig.set_gut_color(tint)


func _on_water_area_entered(area: Area2D) -> void:
	if not current_water_zones.has(area):
		current_water_zones.append(area)


func _on_water_area_exited(area: Area2D) -> void:
	current_water_zones.erase(area)


func _on_exposure_area_entered(area: Area2D) -> void:
	if not current_exposure_zones.has(area):
		current_exposure_zones.append(area)


func _on_exposure_area_exited(area: Area2D) -> void:
	current_exposure_zones.erase(area)


func _on_interact_area_entered(area: Area2D) -> void:
	if not current_interactables.has(area):
		current_interactables.append(area)
	_refresh_interact_prompt()


func _on_interact_area_exited(area: Area2D) -> void:
	current_interactables.erase(area)
	_refresh_interact_prompt()


func _refresh_interact_prompt() -> void:
	for area in current_interactables:
		if is_instance_valid(area) and area.has_method("get_prompt_text"):
			EventBus.interaction_prompt_changed.emit(str(area.call("get_prompt_text")))
			return
	EventBus.interaction_prompt_changed.emit("")


func _setup_audio() -> void:
	var step := load("res://assets/audio/sfx/step_soft.wav")
	var splash := load("res://assets/audio/sfx/water_splash.wav")
	var pierce := load("res://assets/audio/sfx/pierce.wav")
	var curl := load("res://assets/audio/sfx/curl.wav")
	var sense := load("res://assets/audio/sfx/sense_pulse.wav")
	if step:
		crawl_sfx.stream = step
	if splash:
		splash_sfx.stream = splash
	if pierce:
		pierce_sfx.stream = pierce
	if curl:
		curl_sfx.stream = curl
	if sense:
		sense_sfx.stream = sense
