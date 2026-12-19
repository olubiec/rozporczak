class_name TardigradeSprite
extends Node2D
## Sprite-based tardigrade visual with a soft-body layer on top of the atlas.
## Player.gd rotates VisualRoot (slope tilt); this node only deforms VisualPivot:
##  - damped springs for squash (volume-preserving, scale 0.95..1.05) and shear
##    (the body lags behind the feet when accelerating),
##  - idle / tun breathing,
##  - curl_in frames driven by a smoothed curl amount (curls in AND unwinds),
##  - barrel rolling about its own centre while in TUN,
##  - one-shot behaviours: rear_up (idle fidget), turn (after turning around),
##    reach (front dips over an edge, via set_edge_reach), rehydrate (after
##    drying out), fall (legs flail while airborne).
## Gait / timing data: docs/reference/NIESPORCZAK_REFERENCJE.md.

const ATLAS_BODY := "res://assets/sprites/player/tardigrade_32.png"
const ATLAS_GUT := "res://assets/sprites/player/tardigrade_gut_32.png"
const FRAME_SIZE := 32
const FEET_Y := 25.0
const BARREL_CENTER := Vector2(0.0, -6.5)
const CURL_FRAMES := 6
# name, row, frame count, fps, loop
const ANIMS := [
	[&"idle", 0, 8, 4.0, true],
	[&"crawl", 1, 9, 18.75, true],  # one 0.48 s cycle = 6 px stride at crawl_speed 16
	[&"swim", 2, 6, 8.0, true],
	[&"pierce", 3, 6, 18.0, false],
	[&"curl_in", 4, 6, 0.0, false],
	[&"tun_idle", 5, 2, 2.0, true],
	[&"dehydrated", 6, 3, 3.0, false],
	[&"rear_up", 7, 6, 5.0, false],
	[&"turn", 8, 3, 14.0, false],
	[&"reach", 9, 3, 8.0, false],
	[&"rehydrate", 10, 6, 9.0, false],
	[&"fall", 11, 4, 10.0, true],
]
const ONESHOT_FROM := {
	&"rear_up": [&"idle"],
	&"turn": [&"idle", &"crawl"],
	&"rehydrate": [&"idle", &"crawl", &"swim"],
}

@export_group("Softness")
@export var squash_stiffness: float = 210.0
@export var squash_damping: float = 11.0
@export var squash_limit: float = 0.05
@export var shear_stiffness: float = 140.0
@export var shear_damping: float = 9.0
@export var shear_limit: float = 0.10
@export var shear_from_accel: float = 0.0008
@export var breath_amount: float = 0.018
@export_group("Curl")
@export var uncurl_time: float = 0.42
@export var curl_follow: float = 14.0
@export_group("Behaviour")
## Seconds of idling before the tardigrade rears up to sniff the air.
@export var rear_up_delay: Vector2 = Vector2(5.0, 11.0)
@export var footfall_impulse: float = -0.32
## Walking speed ripples +-this fraction in time with the 3 body pulses per
## cycle (measured: 0.18..0.45 BL/s at 2.75 Hz, i.e. a series of small pushes).
@export var gait_ripple: float = 0.25
## Falling faster than this (px/s) for fall_delay seconds plays "fall".
@export var fall_speed: float = 45.0
@export var fall_delay: float = 0.12

@onready var pivot: Node2D = $VisualPivot
@onready var body: AnimatedSprite2D = $VisualPivot/AnimatedSprite2D
@onready var gut: AnimatedSprite2D = $VisualPivot/GutTintSprite

var _player: CharacterBody2D
var _mode: StringName = &"idle"
var _curl_target: float = 0.0
var _curl: float = 0.0
var _dehydrated: bool = false
var _debug_anim: StringName = &""
var _pierce_timer: float = 0.0
var _grip_tilt: float = 0.0
var _tilt: float = 0.0
var _last_frame: int = -1
var _flip: bool = false
var _roll: float = 0.0
var _breath_t: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _accel: Vector2 = Vector2.ZERO
# springs: value + velocity
var _sq: float = 0.0
var _sq_v: float = 0.0
var _sh: float = 0.0
var _sh_v: float = 0.0
var _oneshot: StringName = &""
var _idle_t: float = 0.0
var _next_rear: float = 8.0
var _edge_reach: bool = false
var _climbing: bool = false
var _air_t: float = 0.0
var _falling: bool = false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.sprite_frames = _build_frames(load(ATLAS_BODY) as Texture2D)
	gut.sprite_frames = _build_frames(load(ATLAS_GUT) as Texture2D)
	for s in [body, gut]:
		s.centered = false
		s.offset = Vector2(-FRAME_SIZE * 0.5, -FEET_Y)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gut.modulate = Color(1, 1, 1, 1)
	body.animation_finished.connect(_on_anim_finished)
	_next_rear = randf_range(rear_up_delay.x, rear_up_delay.y)
	_apply_anim(&"idle")


func _build_frames(atlas: Texture2D) -> SpriteFrames:
	var sf := SpriteFrames.new()
	if sf.has_animation(&"default"):
		sf.remove_animation(&"default")
	for a in ANIMS:
		var anim_name: StringName = a[0]
		sf.add_animation(anim_name)
		sf.set_animation_speed(anim_name, maxf(0.01, a[3]))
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
	_sq = 0.0
	_sq_v = 0.0
	_sh = 0.0
	_sh_v = 0.0
	_roll = 0.0
	_tilt = 0.0
	_pierce_timer = 0.0
	_curl = _curl_target
	_accel = Vector2.ZERO
	if _player != null:
		_prev_vel = _player.velocity
	pivot.transform = Transform2D.IDENTITY


# ---------------------------------------------------------------- public API

func set_facing(dir: Vector2) -> void:
	if absf(dir.x) <= 0.05:
		return
	var flip := dir.x < 0.0
	if flip != _flip:
		_flip = flip
		body.flip_h = flip
		gut.flip_h = flip
		# turning on the spot: the body bunches up for a moment
		add_squash_impulse(-0.9)
		_sh_v += (1.0 if flip else -1.0) * 1.4
		# bend turn: the body re-extends in the new direction
		if _mode == &"idle" or _mode == &"crawl":
			_play_oneshot(&"turn")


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
		m = &"curl_in"
	elif s.begins_with("tun"):
		m = &"tun_idle"
	elif s.begins_with("dehydrated"):
		m = &"dehydrated"
	_climbing = s.begins_with("climb")
	if m != _mode:
		if m == &"crawl" and _mode == &"idle":
			add_squash_impulse(0.6)  # first push off: a soft stretch
		elif m == &"idle" and _mode == &"crawl":
			add_squash_impulse(-0.5)  # settling down
		_mode = m
		_idle_t = 0.0
		if _oneshot != &"" and not (ONESHOT_FROM.get(_oneshot, []) as Array).has(m):
			_oneshot = &""
	_refresh_anim()


## While true and idle, the front of the body dips over an edge to feel for
## footing (Player calls this when the floor ahead ends).
func set_edge_reach(active: bool) -> void:
	if active != _edge_reach:
		_edge_reach = active
		_refresh_anim()


## Podglad animacji z panelu testowego: wymusza klip w petli, "" wraca do normalnej logiki.
func debug_play(anim_name: StringName) -> void:
	_debug_anim = anim_name
	if not EventBus.player_state_changed.is_connected(_on_state_changed_clear_debug):
		EventBus.player_state_changed.connect(_on_state_changed_clear_debug)
	if anim_name == &"":
		body.animation = &""
		_refresh_anim()
		return
	for s in [body, gut]:
		var sf: SpriteFrames = s.sprite_frames
		if not sf.has_animation(anim_name):
			return
		sf.set_animation_loop(anim_name, true)
		if sf.get_animation_speed(anim_name) <= 0.0:
			sf.set_animation_speed(anim_name, 5.0)
		s.play(anim_name)


func _on_state_changed_clear_debug(_s: StringName) -> void:
	if _debug_anim != &"":
		debug_play(&"")


func is_debug_anim() -> bool:
	return _debug_anim != &""


func set_gut_color(tint: Color) -> void:
	gut.modulate = tint


func set_curl_target(target: float) -> void:
	_curl_target = clampf(target, 0.0, 1.0)
	_refresh_anim()


## 0 = fully open body, 1 = closed barrel. Lags behind the target (unwinding too).
func get_curl_amount() -> float:
	return _curl


func is_unwinding() -> bool:
	return _curl > 0.02 and _curl_target < _curl


func set_dehydrated(active: bool) -> void:
	var was := _dehydrated
	_dehydrated = active
	if active:
		add_squash_impulse(-1.0)
		_refresh_anim()
	elif was:
		add_squash_impulse(1.1)  # swells back with water
		_play_oneshot(&"rehydrate")
	else:
		_refresh_anim()


func trigger_pierce(duration: float = 0.32) -> void:
	_pierce_timer = duration
	_refresh_anim()


func set_water_grip(gripping: bool, _surface_pos: Vector2 = Vector2.ZERO, surface_normal: Vector2 = Vector2.UP) -> void:
	_grip_tilt = 0.0
	if gripping:
		_grip_tilt = clampf(surface_normal.angle() + PI * 0.5, -0.6, 0.6)


## Velocity in px/s of a fall that just ended; squashes proportionally.
func notify_landed(impact_speed: float) -> void:
	if impact_speed < 25.0:
		return
	add_squash_impulse(-clampf(impact_speed / 70.0, 0.4, 2.2))


## Positive = stretch (taller, narrower), negative = squash. Units: spring velocity.
func add_squash_impulse(amount: float) -> void:
	_sq_v += amount


## Rolling distance in px along the ground while in TUN (sign = direction).
func add_roll(distance: float) -> void:
	_roll += distance / 6.5


# ---------------------------------------------------------------- animation

func _refresh_anim() -> void:
	if _debug_anim != &"":
		return
	var target: StringName = _mode
	if _dehydrated:
		target = &"dehydrated"
	elif _curl > 0.02 or _curl_target > 0.0:
		target = &"tun_idle" if (_curl >= 0.995 and _curl_target >= 0.995) else &"curl_in"
	elif _pierce_timer > 0.0:
		target = &"pierce"
	elif _oneshot != &"":
		target = _oneshot
	elif _falling and (_mode == &"idle" or _mode == &"crawl"):
		target = &"fall"
	elif _edge_reach and _mode == &"idle":
		target = &"reach"
	_apply_anim(target)
	if target == &"curl_in":
		var f := clampi(int(round(_curl * float(CURL_FRAMES - 1))), 0, CURL_FRAMES - 1)
		if f != body.frame:
			# each fold of the body is a small soft contraction (or release)
			add_squash_impulse(-0.35 if _curl_target >= _curl else 0.3)
		body.frame = f
		gut.frame = f


func _apply_anim(anim_name: StringName) -> void:
	if body.sprite_frames == null:
		return
	if body.animation == anim_name and (body.is_playing() or anim_name == &"curl_in" or anim_name == &"reach"):
		return
	if anim_name == &"curl_in":
		body.animation = anim_name
		gut.animation = anim_name
		body.pause()
		gut.pause()
	else:
		body.play(anim_name)
		gut.play(anim_name)


func _play_oneshot(anim_name: StringName) -> void:
	_oneshot = anim_name
	if body.animation == anim_name:
		body.stop()  # restart from frame 0 in _apply_anim
		gut.stop()
	_refresh_anim()


func _on_anim_finished() -> void:
	if _oneshot != &"" and body.animation == _oneshot:
		_oneshot = &""
		_refresh_anim()


func _update_idle_fidget(delta: float) -> void:
	if _mode != &"idle" or body.animation != &"idle":
		_idle_t = 0.0
		return
	_idle_t += delta
	if _idle_t >= _next_rear:
		_idle_t = 0.0
		_next_rear = randf_range(rear_up_delay.x, rear_up_delay.y)
		_play_oneshot(&"rear_up")


func _update_fall(delta: float) -> void:
	var airborne := false
	if _player != null and not _climbing:
		airborne = not _player.is_on_floor() and _player.velocity.y > fall_speed
	_air_t = _air_t + delta if airborne else 0.0
	var f := _air_t >= fall_delay
	if f != _falling:
		_falling = f
		_refresh_anim()


func _process(delta: float) -> void:
	_update_fall(delta)
	_update_idle_fidget(delta)
	if _pierce_timer > 0.0:
		_pierce_timer -= delta
		if _pierce_timer <= 0.0:
			_refresh_anim()

	_update_curl(delta)
	_update_playback_speed()
	_update_step_pulse()
	_update_springs(delta)
	_apply_transform(delta)


func _update_curl(delta: float) -> void:
	var prev := _curl
	if _curl_target >= _curl:
		# curling follows the hold progress closely, with a soft ease
		_curl = lerpf(_curl, _curl_target, clampf(curl_follow * delta, 0.0, 1.0))
		if _curl_target - _curl < 0.004:
			_curl = _curl_target
	else:
		# unwinding plays the fold frames backwards at a fixed pace
		_curl = maxf(_curl_target, _curl - delta / maxf(0.05, uncurl_time))
	if prev < 0.995 and _curl >= 0.995 and _curl_target >= 0.995:
		add_squash_impulse(-1.2)  # barrel closes with a little bounce
	if not is_equal_approx(prev, _curl) or (prev > 0.0 and _curl <= 0.0):
		_refresh_anim()


## Multiplier (mean 1.0) for the walking speed: peaks just after each footfall.
func get_gait_speed_factor() -> float:
	if body == null or body.animation != &"crawl" or not body.is_playing():
		return 1.0
	var phase := (float(body.frame) + body.frame_progress) / 9.0
	return 1.0 + gait_ripple * cos(TAU * 3.0 * (phase - 0.05))


func _update_playback_speed() -> void:
	var scale_v := 1.0
	if _player != null:
		var p := _player as Node
		if body.animation == &"crawl":
			var ref: float = maxf(1.0, float(p.get("crawl_speed")))
			scale_v = clampf(absf(_player.velocity.x) / ref, 0.35, 1.35)
		elif body.animation == &"swim":
			var ref_s: float = maxf(1.0, float(p.get("swim_open_speed")))
			scale_v = clampf(_player.velocity.length() / ref_s, 0.4, 1.6)
	body.speed_scale = scale_v
	gut.speed_scale = scale_v


func _update_step_pulse() -> void:
	if body.animation == &"crawl" or body.animation == &"swim":
		if body.frame != _last_frame:
			_last_frame = body.frame
			# L3, L2, L1 land on frames 0, 3, 6: three body pulses per cycle
			if body.animation == &"crawl" and body.frame % 3 == 0:
				add_squash_impulse(footfall_impulse)
				if _player != null and _player.has_method("on_footstep"):
					_player.call("on_footstep")
			elif body.animation == &"swim" and body.frame % 2 == 0:
				add_squash_impulse(0.35)
	else:
		_last_frame = -1


func _update_springs(delta: float) -> void:
	if _player != null and delta > 0.0:
		# velocity changes only on physics ticks: low-pass so render frames
		# without a tick do not make the lean flicker
		var raw := (_player.velocity - _prev_vel) / delta
		_prev_vel = _player.velocity
		_accel = _accel.lerp(raw, clampf(1.0 - exp(-10.0 * delta), 0.0, 1.0))
	var accel := _accel
	# body lags behind the feet: shear against horizontal acceleration
	var shear_target := clampf(-accel.x * shear_from_accel, -shear_limit, shear_limit)
	if _curl > 0.5:
		shear_target = 0.0
	_sh_v += (shear_stiffness * (shear_target - _sh) - shear_damping * _sh_v) * delta
	_sh += _sh_v * delta
	_sh = clampf(_sh, -shear_limit, shear_limit)
	# squash spring towards 0 (underdamped: a jelly wobble)
	_sq_v += (-squash_stiffness * _sq - squash_damping * _sq_v) * delta
	_sq += _sq_v * delta
	_sq = clampf(_sq, -squash_limit * 2.0, squash_limit * 2.0)


func _apply_transform(delta: float) -> void:
	_breath_t += delta
	var breath := 0.0
	match body.animation:
		&"idle":
			breath = sin(_breath_t * TAU * 0.55) * breath_amount
		&"tun_idle":
			breath = sin(_breath_t * TAU * 0.25) * breath_amount * 0.6
		_:
			breath = 0.0
	var s := clampf(_sq + breath, -squash_limit, squash_limit)
	# volume-preserving: wider when flatter
	var sc := Vector2(1.0 / (1.0 + s), 1.0 + s)
	sc = sc.clamp(Vector2(1.0 - squash_limit, 1.0 - squash_limit), Vector2(1.0 + squash_limit, 1.0 + squash_limit))
	_tilt = lerp_angle(_tilt, _grip_tilt, clampf(10.0 * delta, 0.0, 1.0))
	var shear := _sh  # >0 leans the top right; feet stay planted (origin at feet)
	var rolling := body.animation == &"tun_idle" or (body.animation == &"curl_in" and _curl > 0.8)
	var rot := _tilt
	var origin := Vector2.ZERO
	if rolling:
		# roll about the barrel's centre, snapped to 8 steps to stay pixel-crisp
		rot += snappedf(_roll, TAU / 8.0)
		origin = BARREL_CENTER
		shear = 0.0
	else:
		_roll = 0.0
	var xf := Transform2D(rot, sc, shear, Vector2.ZERO)
	# keep `origin` fixed under the transform (feet for squash, centre for roll)
	xf.origin = origin - xf.basis_xform(origin)
	pivot.transform = xf
