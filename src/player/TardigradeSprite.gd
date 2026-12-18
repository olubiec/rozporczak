class_name TardigradeSprite
extends Node2D
## Sprite-based tardigrade visual. Player.gd rotates VisualRoot (slope tilt),
## so this node does not rotate to the floor itself.

const ATLAS_BODY := "res://assets/sprites/player/tardigrade_32.png"
const ATLAS_GUT := "res://assets/sprites/player/tardigrade_gut_32.png"
const FRAME_SIZE := 32
const FEET_Y := 25.0
# name, row, frame count, fps, loop
const ANIMS := [
	[&"idle", 0, 2, 3.0, true],
	[&"crawl", 1, 4, 8.0, true],
	[&"swim", 2, 4, 8.0, true],
	[&"pierce", 3, 2, 12.0, false],
	[&"curl", 4, 3, 10.0, false],
	[&"tun", 5, 1, 1.0, true],
	[&"dehydrated", 6, 1, 1.0, true],
]

@onready var pivot: Node2D = $VisualPivot
@onready var body: AnimatedSprite2D = $VisualPivot/AnimatedSprite2D
@onready var gut: AnimatedSprite2D = $VisualPivot/GutTintSprite

var _player: CharacterBody2D
var _mode: StringName = &"idle"
var _curl_target: float = 0.0
var _dehydrated: bool = false
var _pierce_timer: float = 0.0
var _squash: float = 0.0
var _grip_tilt: float = 0.0
var _last_frame: int = -1


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.sprite_frames = _build_frames(load(ATLAS_BODY) as Texture2D)
	gut.sprite_frames = _build_frames(load(ATLAS_GUT) as Texture2D)
	for s in [body, gut]:
		s.centered = false
		s.offset = Vector2(-FRAME_SIZE * 0.5, -FEET_Y)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gut.modulate = Color(1, 1, 1, 1)
	_apply_anim(&"idle")


func _build_frames(atlas: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	for a in ANIMS:
		var anim_name: StringName = a[0]
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, a[3])
		sf.set_animation_loop(anim_name, a[4])
		for i in int(a[2]):
			var at := AtlasTexture.new()
			at.atlas = atlas
			at.region = Rect2(i * FRAME_SIZE, int(a[1]) * FRAME_SIZE, FRAME_SIZE, FRAME_SIZE)
			sf.add_frame(anim_name, at)
	return sf


func setup(owner_player: CharacterBody2D) -> void:
	_player = owner_player
	snap_to_player()


func snap_to_player() -> void:
	pivot.scale = Vector2.ONE
	pivot.rotation = 0.0
	_squash = 0.0
	_pierce_timer = 0.0


func set_facing(dir: Vector2) -> void:
	if absf(dir.x) > 0.05:
		var flip := dir.x < 0.0
		body.flip_h = flip
		gut.flip_h = flip


func set_anim_state(anim_name: StringName) -> void:
	var s := String(anim_name)
	var m: StringName = &"idle"
	if s.begins_with("swim"):
		m = &"swim"
	elif s.begins_with("crawl") or s.begins_with("climb"):
		m = &"crawl"
	elif s.begins_with("pierce"):
		m = &"pierce"
	elif s.begins_with("curl"):
		m = &"curl"
	elif s.begins_with("tun"):
		m = &"tun"
	elif s.begins_with("dehydrated"):
		m = &"dehydrated"
	if m != _mode:
		_mode = m
		_squash = 0.06 if m == &"crawl" or m == &"swim" else 0.0
	_refresh_anim()


func set_gut_color(tint: Color) -> void:
	gut.modulate = tint


func set_curl_target(target: float) -> void:
	_curl_target = clampf(target, 0.0, 1.0)
	_refresh_anim()


func set_dehydrated(active: bool) -> void:
	_dehydrated = active
	_refresh_anim()


func trigger_pierce(duration: float = 0.32) -> void:
	_pierce_timer = duration
	_refresh_anim()


func set_water_grip(gripping: bool, _surface_pos: Vector2 = Vector2.ZERO, surface_normal: Vector2 = Vector2.UP) -> void:
	_grip_tilt = 0.0
	if gripping:
		# Tilt toward the surface normal (0 rad when normal is straight up).
		_grip_tilt = clampf(surface_normal.angle() + PI * 0.5, -0.6, 0.6)


func _refresh_anim() -> void:
	var target: StringName = _mode
	if _dehydrated:
		target = &"dehydrated"
	elif _curl_target > 0.0:
		target = &"tun" if (_curl_target >= 0.999 or _mode == &"tun") else &"curl"
	elif _pierce_timer > 0.0:
		target = &"pierce"
	_apply_anim(target)
	if target == &"curl":
		var f := clampi(int(_curl_target * 3.0), 0, 2)
		body.pause()
		gut.pause()
		body.frame = f
		gut.frame = f


func _apply_anim(anim_name: StringName) -> void:
	if body.sprite_frames == null:
		return
	if body.animation != anim_name or not body.is_playing():
		if anim_name == &"curl":
			body.animation = anim_name
			gut.animation = anim_name
		else:
			body.play(anim_name)
			gut.play(anim_name)


func _process(delta: float) -> void:
	if _pierce_timer > 0.0:
		_pierce_timer -= delta
		if _pierce_timer <= 0.0:
			_refresh_anim()
	# Squash & stretch pulse on each walk step (frame change), +-6%.
	if body.animation == &"crawl" or body.animation == &"swim":
		if body.frame != _last_frame:
			_last_frame = body.frame
			_squash = 0.06 if body.frame % 2 == 0 else -0.06
	else:
		_last_frame = -1
	_squash = lerpf(_squash, 0.0, clampf(10.0 * delta, 0.0, 1.0))
	pivot.scale = Vector2(1.0 + _squash, 1.0 - _squash)
	pivot.rotation = lerp_angle(pivot.rotation, _grip_tilt, clampf(10.0 * delta, 0.0, 1.0))
