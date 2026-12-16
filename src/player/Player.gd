class_name Player
extends CharacterBody2D

const SPRITE_FRAME_SIZE := Vector2i(32, 24)
const ANIM_CONFIGS := {
	&"idle_side": {"path": "res://assets/sprites/player/idle_side.png", "fps": 5.0, "loop": true},
	&"crawl_side": {"path": "res://assets/sprites/player/crawl_side.png", "fps": 8.0, "loop": true},
	&"swim_side": {"path": "res://assets/sprites/player/swim_side.png", "fps": 6.0, "loop": true},
	&"pierce_side": {"path": "res://assets/sprites/player/pierce_side.png", "fps": 12.0, "loop": false},
	&"curl_in": {"path": "res://assets/sprites/player/curl_in.png", "fps": 4.0, "loop": false},
	&"tun_idle": {"path": "res://assets/sprites/player/tun_idle.png", "fps": 2.0, "loop": true},
	&"dehydrated": {"path": "res://assets/sprites/player/dehydrated.png", "fps": 3.0, "loop": false},
}

@export_group("Movement")
@export var crawl_speed: float = 68.0
@export var crawl_accel: float = 520.0
@export var crawl_friction: float = 540.0
@export var swim_speed: float = 78.0
@export var swim_accel: float = 260.0
@export var swim_drag: float = 105.0
@export var surface_tension_delay: float = 0.22
@export var surface_tension_speed_mult: float = 0.30
@export var gravity: float = 420.0
@export var max_fall_speed: float = 240.0

@export_group("Tun & Curling")
@export var curl_duration: float = 1.5

@export_group("Biology & Hydration")
@export var max_hydration: float = 100.0
@export var water_regen_rate: float = 30.0
@export var air_drain_rate: float = 1.8
@export var dehydrated_threshold: float = 25.0
@export var dehydrated_speed_multiplier: float = 0.65

var hydration: float = 100.0
var facing_vec: Vector2 = Vector2.RIGHT
var facing_cardinal: StringName = &"side"
var spawn_position: Vector2 = Vector2.ZERO
var current_water_zones: Array[Area2D] = []
var current_exposure_zones: Array[Area2D] = []
var current_interactables: Array[Area2D] = []
var surface_tension_timer: float = 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var shadow_sprite: Sprite2D = $VisualRoot/ShadowSprite
@onready var sprite: AnimatedSprite2D = $VisualRoot/AnimatedSprite2D
@onready var gut_tint_sprite: Sprite2D = $VisualRoot/GutTintSprite
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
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
	floor_snap_length = 8.0
	floor_constant_speed = true
	floor_stop_on_slope = true
	gravity = float(ProjectSettings.get_setting("physics/2d/default_gravity", 420.0))

	spawn_position = global_position
	if GameState.active_shelter_pos == Vector2.ZERO:
		GameState.set_active_shelter(spawn_position)
	_build_sprite_frames()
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


func update_slope_tilt(delta: float, target_angle: float, weight: float = 12.0) -> void:
	if visual_root == null:
		return
	var clamped := clampf(target_angle, deg_to_rad(-55.0), deg_to_rad(55.0))
	visual_root.rotation = lerp_angle(visual_root.rotation, clamped, clampf(weight * delta, 0.0, 1.0))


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
	return mult


func set_facing_vector(dir: Vector2) -> void:
	if dir.length_squared() < 0.002:
		return
	facing_vec = dir.normalized()
	facing_cardinal = &"side"
	if absf(facing_vec.x) > 0.05:
		var flip := facing_vec.x < 0.0
		sprite.flip_h = flip
		if gut_tint_sprite != null:
			gut_tint_sprite.flip_h = flip
	interaction_pivot.rotation = facing_vec.angle()


func play_directional_anim(prefix: StringName) -> void:
	var anim_name := StringName("%s_%s" % [prefix, facing_cardinal])
	play_anim(anim_name)


func play_anim(anim_name: StringName) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		if sprite.animation != anim_name or not sprite.is_playing():
			sprite.play(anim_name)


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
	if visual_root != null:
		visual_root.rotation = 0.0
	hydration = maxf(hydration, max_hydration * 0.65)
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	state_machine.transition_to(&"Crawl")


func reset_to_spawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	if visual_root != null:
		visual_root.rotation = 0.0
	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	state_machine.transition_to(&"Crawl")


func _on_gut_color_changed(tint: Color) -> void:
	if gut_tint_sprite == null:
		return
	gut_tint_sprite.modulate = Color(tint.r, tint.g, tint.b, tint.a * 0.65)
	gut_tint_sprite.visible = tint.a > 0.01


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


func _build_sprite_frames() -> void:
	var frames := SpriteFrames.new()
	if frames.has_animation(&"default"):
		frames.remove_animation(&"default")

	for anim_name in ANIM_CONFIGS:
		var cfg: Dictionary = ANIM_CONFIGS[anim_name]
		var tex: Texture2D = load(cfg["path"])
		if tex == null:
			push_warning("Player: failed to load sprite sheet '%s'" % cfg["path"])
			continue
		frames.add_animation(anim_name)
		frames.set_animation_speed(anim_name, cfg["fps"])
		frames.set_animation_loop(anim_name, cfg["loop"])

		var sheet_w: int = tex.get_width()
		var frame_count: int = maxi(1, sheet_w / SPRITE_FRAME_SIZE.x)
		for i in range(frame_count):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(
				i * SPRITE_FRAME_SIZE.x,
				0,
				SPRITE_FRAME_SIZE.x,
				SPRITE_FRAME_SIZE.y
			)
			frames.add_frame(anim_name, atlas)

	sprite.sprite_frames = frames
