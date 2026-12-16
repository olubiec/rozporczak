class_name Player
extends CharacterBody2D

const SPRITE_FRAME_SIZE := Vector2i(32, 24)
const ANIM_CONFIGS := {
	&"idle": {"path": "res://assets/sprites/player/idle.png", "fps": 5.0, "loop": true},
	&"crawl": {"path": "res://assets/sprites/player/crawl.png", "fps": 9.0, "loop": true},
	&"climb": {"path": "res://assets/sprites/player/climb.png", "fps": 7.0, "loop": true},
	&"swim": {"path": "res://assets/sprites/player/swim.png", "fps": 7.0, "loop": true},
	&"pierce": {"path": "res://assets/sprites/player/pierce.png", "fps": 12.0, "loop": false},
	&"curl_in": {"path": "res://assets/sprites/player/curl_in.png", "fps": 5.33, "loop": false},
	&"tun_idle": {"path": "res://assets/sprites/player/tun_idle.png", "fps": 3.0, "loop": true},
	&"uncurl": {"path": "res://assets/sprites/player/uncurl.png", "fps": 6.0, "loop": false},
	&"dehydrated": {"path": "res://assets/sprites/player/dehydrated.png", "fps": 4.0, "loop": false},
}

@export_group("Movement")
@export var crawl_speed: float = 54.0
@export var crawl_accel: float = 380.0
@export var crawl_friction: float = 440.0
@export var climb_speed: float = 46.0
@export var swim_speed: float = 68.0
@export var swim_accel: float = 240.0
@export var swim_drag: float = 130.0
@export var surface_tension_delay: float = 0.22
@export var surface_exit_pop: float = 78.0
@export var gravity: float = 450.0

@export_group("Tun & Curling")
@export var curl_duration: float = 1.5
@export var tun_gravity_scale: float = 1.35
@export var tun_slope_accel: float = 200.0
@export var tun_friction: float = 32.0
@export var tun_max_roll_speed: float = 190.0

@export_group("Biology & Hydration")
@export var max_hydration: float = 100.0
@export var water_regen_rate: float = 25.0
@export var air_drain_rate: float = 2.0
@export var dehydrated_threshold: float = 25.0
@export var dehydrated_speed_multiplier: float = 0.6

var hydration: float = 100.0
var facing_dir: float = 1.0
var spawn_position: Vector2 = Vector2.ZERO
var current_water_zones: Array[Area2D] = []
var current_climb_stems: Array[Area2D] = []
var last_in_water_pos: Vector2 = Vector2.ZERO

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var normal_collision: CollisionShape2D = $NormalCollisionShape
@onready var tun_collision: CollisionShape2D = $TunCollisionShape
@onready var water_detector: Area2D = $WaterDetector
@onready var climb_detector: Area2D = $ClimbDetector
@onready var state_machine: StateMachine = $StateMachine


func _ready() -> void:
	spawn_position = global_position
	if GameState.active_shelter_pos == Vector2.ZERO:
		GameState.set_active_shelter(spawn_position)
	_build_sprite_frames()
	water_detector.area_entered.connect(_on_water_area_entered)
	water_detector.area_exited.connect(_on_water_area_exited)
	climb_detector.area_entered.connect(_on_climb_area_entered)
	climb_detector.area_exited.connect(_on_climb_area_exited)
	set_tun_collision(false)
	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	state_machine.init(self)


func _unhandled_input(event: InputEvent) -> void:
	state_machine.process_input(event)


func _process(delta: float) -> void:
	state_machine.process_frame(delta)


func _physics_process(delta: float) -> void:
	if is_in_water():
		last_in_water_pos = global_position
	state_machine.process_physics(delta)


func is_in_water() -> bool:
	return not current_water_zones.is_empty()


func can_climb() -> bool:
	return not current_climb_stems.is_empty()


func get_speed_multiplier() -> float:
	if hydration < dehydrated_threshold:
		return dehydrated_speed_multiplier
	return 1.0


func set_facing(dir: float) -> void:
	if absf(dir) < 0.05:
		return
	facing_dir = signf(dir)
	sprite.flip_h = facing_dir < 0.0


func set_tun_collision(enabled: bool) -> void:
	normal_collision.disabled = enabled
	tun_collision.disabled = not enabled


func play_anim(anim_name: StringName) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(anim_name):
		if sprite.animation != anim_name or not sprite.is_playing():
			sprite.play(anim_name)


func update_hydration(delta: float, is_protected: bool = false) -> void:
	var prev := hydration
	if is_in_water():
		hydration = minf(max_hydration, hydration + water_regen_rate * delta)
	elif not is_protected:
		var mult := WeatherManager.get_drying_multiplier()
		hydration = maxf(0.0, hydration - air_drain_rate * mult * delta)

	if not is_equal_approx(prev, hydration):
		EventBus.hydration_changed.emit(hydration, max_hydration)


func reset_to_spawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	sprite.rotation = 0.0
	sprite.scale = Vector2.ONE
	hydration = max_hydration
	set_tun_collision(false)
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	state_machine.transition_to(&"Crawl")


func _on_water_area_entered(area: Area2D) -> void:
	if not current_water_zones.has(area):
		current_water_zones.append(area)
	last_in_water_pos = global_position


func _on_water_area_exited(area: Area2D) -> void:
	current_water_zones.erase(area)


func _on_climb_area_entered(area: Area2D) -> void:
	if not current_climb_stems.has(area):
		current_climb_stems.append(area)


func _on_climb_area_exited(area: Area2D) -> void:
	current_climb_stems.erase(area)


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
