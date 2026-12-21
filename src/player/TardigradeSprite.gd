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
const ATLAS_OCELLUS := "res://assets/sprites/player/tardigrade_ocellus_32.png"
const WATER_TINT_SHADER := "res://assets/shaders/tardigrade_water_tint.gdshader"
const OCELLUS_BASE_COLOR := Color("#1A0704")
const TURN_SQUEEZE_DURATION := 0.07
const LANDING_SQUASH_DURATION := 0.14
const CONFORM_ENTER_THRESHOLD := 1.15
const CONFORM_EXIT_THRESHOLD := 0.55
const CONFORM_HOLD_COOLDOWN := 0.30
const SLOPE_GENTLE_ENTER_DEG := 6.5
const SLOPE_GENTLE_EXIT_DEG := 3.5
const SLOPE_ENTER_DEG := 17.5
const SLOPE_EXIT_DEG := 13.5
const SLOPE_STEEP_ENTER_DEG := 33.0
const SLOPE_STEEP_EXIT_DEG := 27.0
const SLOPE_HOLD_COOLDOWN := 0.12
const TUN_ROLL_FRAMES := 8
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
	[&"crawl_arch", 12, 9, 18.75, true],
	[&"idle_arch", 13, 4, 4.0, true],
	[&"crawl_dip", 14, 9, 18.75, true],
	[&"idle_dip", 15, 4, 4.0, true],
	[&"crawl_up_gentle", 16, 9, 18.75, true],
	[&"idle_up_gentle", 17, 4, 4.0, true],
	[&"crawl_up", 18, 9, 18.75, true],
	[&"idle_up", 19, 4, 4.0, true],
	[&"crawl_up_steep", 20, 9, 18.75, true],
	[&"idle_up_steep", 21, 4, 4.0, true],
	[&"crawl_down_gentle", 22, 9, 18.75, true],
	[&"idle_down_gentle", 23, 4, 4.0, true],
	[&"crawl_down", 24, 9, 18.75, true],
	[&"idle_down", 25, 4, 4.0, true],
	[&"crawl_down_steep", 26, 9, 18.75, true],
	[&"idle_down_steep", 27, 4, 4.0, true],
	[&"tun_roll", 28, 8, 0.0, true],
]
const ONESHOT_FROM := {
	&"rear_up": [&"idle"],
	&"turn": [&"idle", &"crawl"],
	&"rehydrate": [&"idle", &"crawl", &"swim"],
}

@export_group("Softness")
@export var squash_stiffness: float = 140.0
@export var squash_damping: float = 14.0
@export var squash_limit: float = 0.04
@export var shear_stiffness: float = 100.0
@export var shear_damping: float = 12.0
@export var shear_limit: float = 0.05
@export var shear_from_accel: float = 0.0008
@export var breath_amount: float = 0.045
@export var gut_lag_stiffness: float = 65.0
@export var gut_lag_damping: float = 10.0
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
@onready var ocellus: AnimatedSprite2D = $VisualPivot/OcellusSprite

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
var _gut_lag: Vector2 = Vector2.ZERO
var _gut_lag_vel: Vector2 = Vector2.ZERO
var _gut_base_pos: Vector2 = Vector2.ZERO
var _ocellus_base_pos: Vector2 = Vector2.ZERO
var _turn_squeeze_t: float = 0.0
var _landing_squash_t: float = 0.0
var _spine_bend: float = 0.0
var _front_droop: float = 0.0
var _rear_droop: float = 0.0
var _belly_settle: float = 0.0
var _fluid_wave: float = 0.0
var _wave_phase: float = 0.0
var _wave_amp: float = 0.0
var _breath_px: float = 0.0
var _oneshot: StringName = &""
var _idle_t: float = 0.0
var _next_rear: float = 8.0
var _edge_reach: bool = false
var _climbing: bool = false
var _air_t: float = 0.0
var _falling: bool = false
var _conform_pose: StringName = &""
var _conform_cooldown: float = 0.0
var _slope_pose: StringName = &""
var _slope_cooldown: float = 0.0
var _water_tint_mat: ShaderMaterial = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.sprite_frames = _build_frames(load(ATLAS_BODY) as Texture2D)
	gut.sprite_frames = _build_frames(load(ATLAS_GUT) as Texture2D)
	ocellus.sprite_frames = _build_frames(load(ATLAS_OCELLUS) as Texture2D)
	var water_shader := load(WATER_TINT_SHADER) as Shader
	if water_shader != null:
		_water_tint_mat = ShaderMaterial.new()
		_water_tint_mat.shader = water_shader
		_water_tint_mat.set_shader_parameter(&"water_surface_y", 100000.0)
		_water_tint_mat.set_shader_parameter(&"in_water", false)
		_water_tint_mat.set_shader_parameter(&"wet_sheen", 0.0)
	for s in [body, gut, ocellus]:
		s.centered = false
		s.offset = Vector2(-FRAME_SIZE * 0.5, -FEET_Y)
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.material = _water_tint_mat if (s == body or s == gut) else null
	# polysk po wyjsciu z wody tylko na obrysie ciala: na brzuchu dawal jasna kreske w poprzek
	if _water_tint_mat != null:
		var gut_mat := _water_tint_mat.duplicate() as ShaderMaterial
		gut.material = gut_mat
	_gut_base_pos = gut.position
	_ocellus_base_pos = ocellus.position
	gut.modulate = Color(1, 1, 1, 1)
	_update_ocellus_modulate()
	body.animation_finished.connect(_on_anim_finished)
	_next_rear = randf_range(rear_up_delay.x, rear_up_delay.y)
	_apply_anim(&"idle")
	_setup_belly_orbs()
	_body_image = (load(ATLAS_BODY) as Texture2D).get_image()
	back_load = BackLoad.new()
	back_load.name = "BackLoad"
	back_load.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pivot.add_child(back_load)
	pivot.move_child(back_load, 0)


# ---------------------------------------------------------------- obrys ciala (film wody, ladunek)

var back_load: BackLoad = null
var _body_image: Image = null
var _profile_cache := {}


## Obrys biezacej klatki: dla kazdej z 32 kolumn Vector2(gora, dol) w ukladzie sprite'a (bez odbicia).
## Pusta kolumna: x > y.
func _frame_profile() -> PackedVector2Array:
	var tex := body.sprite_frames.get_frame_texture(body.animation, body.frame) as AtlasTexture if body.sprite_frames != null else null
	if tex == null or _body_image == null:
		return PackedVector2Array()
	var key := tex.region
	if _profile_cache.has(key):
		return _profile_cache[key]
	var out := PackedVector2Array()
	var r := Rect2i(tex.region)
	for x in FRAME_SIZE:
		var top := 999.0
		var bot := -999.0
		for y in FRAME_SIZE:
			if _body_image.get_pixel(r.position.x + x, r.position.y + y).a > 0.3:
				top = minf(top, float(y) - FEET_Y)
				bot = float(y) + 1.0 - FEET_Y
		out.append(Vector2(top, bot))
	_profile_cache[key] = out
	return out


## Y grzbietu nad kolumna x w ukladzie VisualPivot (srednia z 3 kolumn).
func back_y(x: float) -> float:
	var prof := _frame_profile()
	if prof.is_empty():
		return -17.0
	var sum := 0.0
	var n := 0
	for dx in [-1, 0, 1]:
		var c := _column(x + float(dx))
		if c >= 0 and prof[c].x <= prof[c].y:
			sum += prof[c].x
			n += 1
	return sum / float(n) if n > 0 else -10.0


func _column(x: float) -> int:
	var c := floori(x + FRAME_SIZE * 0.5)
	if _flip:
		c = FRAME_SIZE - 1 - c
	return c if c >= 0 and c < FRAME_SIZE else -1


## Obrys ciala z ladunkiem w swiecie: {x0, top, bot} na calych kolumnach pikseli.
## Uwzglednia obrot (plywanie) i interpolacje fizyki, wiec pokrywa sie z tym, co widac.
func world_outline() -> Dictionary:
	var prof := _frame_profile()
	if prof.is_empty():
		return {}
	var xf := visual_transform()
	var x0 := floori(xf.origin.x) - 26
	var top := PackedFloat32Array()
	var bot := PackedFloat32Array()
	top.resize(52)
	bot.resize(52)
	top.fill(INF)
	bot.fill(-INF)
	for c in FRAME_SIZE:
		if prof[c].x > prof[c].y:
			continue
		var lx := float(c) + 0.5 - FRAME_SIZE * 0.5
		if _flip:
			lx = -lx
		var load_top := back_load.top_at(lx) if back_load != null else INF
		var a := xf * Vector2(lx, minf(prof[c].x, load_top))
		var b := xf * Vector2(lx, prof[c].y)
		for p: Vector2 in [a, b]:
			for dx in [-0.5, 0.5]:
				var i := floori(p.x + dx) - x0
				if i >= 0 and i < 52:
					top[i] = minf(top[i], p.y)
					bot[i] = maxf(bot[i], p.y)
	return {"x0": x0, "top": top, "bot": bot}


## Transformacja VisualPivot tak, jak jest narysowana w tej klatce.
func visual_transform() -> Transform2D:
	var xf := pivot.global_transform
	if _player is Player:
		xf.origin += (_player as Player).visual_lag()
	return xf


func set_load(cols: Array[Color], is_full: bool) -> void:
	if back_load != null:
		back_load.colors = cols
		back_load.full = is_full


func _update_back_load(delta: float) -> void:
	if back_load == null:
		return
	# przy zwijaniu bryly od razu chowaja sie pod oskorek
	back_load.show_amount = 1.0 - smoothstep(0.0, 0.22, maxf(_curl, _curl_target))
	back_load.update_load(back_y, -1.0 if _flip else 1.0, _gut_lag.x, delta)


# ---------------------------------------------------------------- brzuch: widoczne kesy

var _belly_orbs: _BellyOrbs = null
var _gut_bounds_cache := {}
var _gut_image: Image = null


func _setup_belly_orbs() -> void:
	_belly_orbs = _BellyOrbs.new()
	_belly_orbs.name = "BellyOrbs"
	_belly_orbs.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pivot.add_child(_belly_orbs)
	var gt := load(ATLAS_GUT) as Texture2D
	if gt != null:
		_gut_image = gt.get_image()
	EventBus.inventory_updated.connect(func(_i): _refresh_belly_orbs(true))
	_refresh_belly_orbs(false)


func _refresh_belly_orbs(pop: bool) -> void:
	if _belly_orbs == null:
		return
	var cols: Array[Color] = []
	for f in GameState.belly:
		cols.append(GameState.food_color(f))
	if pop and cols.size() > _belly_orbs.colors.size():
		_belly_orbs.pop = 1.0
	_belly_orbs.colors = cols
	_belly_orbs.queue_redraw()


## Granice brzucha w biezacej klatce (z maski gut), w ukladzie lokalnym sprite'a.
func _gut_bounds() -> Rect2:
	var tex := gut.sprite_frames.get_frame_texture(gut.animation, gut.frame) as AtlasTexture if gut.sprite_frames != null else null
	if tex == null or _gut_image == null:
		return Rect2()
	var key := tex.region
	if _gut_bounds_cache.has(key):
		return _gut_bounds_cache[key]
	var minp := Vector2i(999, 999)
	var maxp := Vector2i(-1, -1)
	var r := Rect2i(tex.region)
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			if _gut_image.get_pixel(x, y).a > 0.1:
				minp = Vector2i(mini(minp.x, x), mini(minp.y, y))
				maxp = Vector2i(maxi(maxp.x, x), maxi(maxp.y, y))
	var out := Rect2()
	if maxp.x >= 0:
		out = Rect2(Vector2(minp - r.position) + gut.offset, Vector2(maxp - minp + Vector2i.ONE))
	_gut_bounds_cache[key] = out
	return out


func _update_belly_orbs(delta: float) -> void:
	if _belly_orbs == null:
		return
	var b := _gut_bounds()
	var hidden := b.size.x < 4.0 or _curl > 0.1 or _mode == &"dehydrated"
	_belly_orbs.visible = not hidden and not _belly_orbs.colors.is_empty()
	if not _belly_orbs.visible:
		return
	var rect := b
	if _flip:
		rect.position.x = -rect.position.x - rect.size.x
	_belly_orbs.rect = rect
	_belly_orbs.slosh = _gut_lag.x
	_belly_orbs.pop = maxf(0.0, _belly_orbs.pop - delta * 3.0)
	_belly_orbs.position = gut.position
	_belly_orbs.queue_redraw()


class _BellyOrbs extends Node2D:
	var colors: Array[Color] = []
	var rect: Rect2 = Rect2()
	var slosh: float = 0.0
	var pop: float = 0.0

	func _draw() -> void:
		var n := colors.size()
		if n == 0 or rect.size.x <= 0.0:
			return
		var inner_l := rect.position.x + 2.0
		var inner_w := maxf(2.0, rect.size.x - 4.0)
		var cy := rect.position.y + rect.size.y * 0.5 - 1.0
		for i in range(n):
			var u := (float(i) + 0.5) / float(n)
			var x := roundf(inner_l + u * inner_w - 1.0 + slosh)
			var y := roundf(cy + (1.0 if i % 2 == 1 else 0.0))
			var c := colors[i]
			var grow := 1.0 if (i == n - 1 and pop > 0.5) else 0.0
			draw_rect(Rect2(x - grow, y - grow, 2.0 + grow * 2.0, 2.0 + grow * 2.0), c)
			draw_rect(Rect2(x, y, 1, 1), c.lightened(0.55))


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
	_gut_lag = Vector2.ZERO
	_gut_lag_vel = Vector2.ZERO
	_turn_squeeze_t = 0.0
	_landing_squash_t = 0.0
	_spine_bend = 0.0
	_front_droop = 0.0
	_rear_droop = 0.0
	_belly_settle = 0.0
	_fluid_wave = 0.0
	_wave_phase = 0.0
	_wave_amp = 0.0
	_breath_px = 0.0
	_roll = 0.0
	_tilt = 0.0
	_conform_pose = &""
	_conform_cooldown = 0.0
	_slope_pose = &""
	_slope_cooldown = 0.0
	_pierce_timer = 0.0
	_curl = _curl_target
	_accel = Vector2.ZERO
	if _player != null:
		_prev_vel = _player.velocity
	if gut != null:
		gut.position = _gut_base_pos
	if ocellus != null:
		ocellus.position = _ocellus_base_pos
	_update_ocellus_modulate()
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
		ocellus.flip_h = flip
		# turning on the spot: brief horizontal squeeze
		_turn_squeeze_t = TURN_SQUEEZE_DURATION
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
	for s in [body, gut, ocellus]:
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


func set_water_tint(in_water: bool, surface_y: float, wet_sheen: float) -> void:
	if _water_tint_mat == null:
		return
	_water_tint_mat.set_shader_parameter(&"in_water", in_water)
	_water_tint_mat.set_shader_parameter(&"water_surface_y", surface_y)
	_water_tint_mat.set_shader_parameter(&"wet_sheen", clampf(wet_sheen, 0.0, 1.0))
	var gm := gut.material as ShaderMaterial
	gm.set_shader_parameter(&"in_water", in_water)
	gm.set_shader_parameter(&"water_surface_y", surface_y)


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
		_refresh_anim()
	elif was:
		_play_oneshot(&"rehydrate")
	else:
		_refresh_anim()


func trigger_pierce(duration: float = 0.32) -> void:
	_pierce_timer = duration
	if body != null and body.sprite_frames != null and body.animation == &"pierce":
		body.frame = 0
		gut.frame = 0
		ocellus.frame = 0
		body.play(&"pierce")
		gut.play(&"pierce")
		ocellus.play(&"pierce")
	else:
		_refresh_anim()


func set_water_grip(gripping: bool, _surface_pos: Vector2 = Vector2.ZERO, surface_normal: Vector2 = Vector2.UP) -> void:
	_grip_tilt = 0.0
	if gripping:
		_grip_tilt = clampf(wrapf(surface_normal.angle() + PI * 0.5, -PI, PI), -0.6, 0.6)


## Velocity in px/s of a fall that just ended; squashes proportionally.
func notify_landed(impact_speed: float) -> void:
	if impact_speed < 40.0:
		return
	_landing_squash_t = LANDING_SQUASH_DURATION
	add_squash_impulse(-clampf(impact_speed / 80.0, 0.35, 1.8))


func set_terrain_conform(bend: float, front_droop: float, rear_droop: float, belly_settle: float) -> void:
	_spine_bend = clampf(bend, -1.8, 1.8)
	_front_droop = clampf(front_droop, 0.0, 2.2)
	_rear_droop = clampf(rear_droop, 0.0, 2.2)
	_belly_settle = clampf(belly_settle, 0.0, 1.0)
	_update_conform_pose()


func set_fluid_wave(amount: float) -> void:
	_fluid_wave = clampf(amount, 0.0, 0.7)


## Positive = stretch (taller, narrower), negative = squash. Units: spring velocity.
func add_squash_impulse(amount: float) -> void:
	_sq_v += amount


## Rolling distance in px along the ground while in TUN (sign = direction).
func add_roll(distance: float) -> void:
	_roll += distance / 6.5


# ---------------------------------------------------------------- animation

func _is_crawl_anim(anim_name: StringName) -> bool:
	return String(anim_name).begins_with("crawl")


func _is_idle_anim(anim_name: StringName) -> bool:
	return String(anim_name).begins_with("idle")


func _slope_pose_to_tier(pose: StringName) -> int:
	match pose:
		&"up_steep":
			return -3
		&"up":
			return -2
		&"up_gentle":
			return -1
		&"down_gentle":
			return 1
		&"down":
			return 2
		&"down_steep":
			return 3
		_:
			return 0


func _tier_to_slope_pose(tier: int) -> StringName:
	match tier:
		-3:
			return &"up_steep"
		-2:
			return &"up"
		-1:
			return &"up_gentle"
		1:
			return &"down_gentle"
		2:
			return &"down"
		3:
			return &"down_steep"
		_:
			return &""


func _eval_slope_tier_from_flat(rel_deg: float) -> int:
	var mag := absf(rel_deg)
	var sgn := 1 if rel_deg > 0.0 else -1
	if mag >= SLOPE_STEEP_ENTER_DEG:
		return 3 * sgn
	if mag >= SLOPE_ENTER_DEG:
		return 2 * sgn
	if mag >= SLOPE_GENTLE_ENTER_DEG:
		return 1 * sgn
	return 0


func _update_slope_pose() -> void:
	if _slope_cooldown > 0.0:
		return
	var parent_rot := 0.0
	var p_node := get_parent() as Node2D
	if p_node != null:
		parent_rot = p_node.rotation
	# Positive rel_deg = descending downhill in facing direction; negative = climbing uphill.
	var rel_deg := rad_to_deg(parent_rot * (-1.0 if _flip else 1.0))
	var cur := _slope_pose_to_tier(_slope_pose)
	var next_tier := cur
	if cur == 0:
		next_tier = _eval_slope_tier_from_flat(rel_deg)
	else:
		var sgn := 1 if cur > 0 else -1
		var same_sign_deg := rel_deg * float(sgn)
		var cur_mag := absi(cur)
		if same_sign_deg < SLOPE_GENTLE_EXIT_DEG:
			next_tier = _eval_slope_tier_from_flat(rel_deg)
		elif cur_mag == 1:
			if same_sign_deg >= SLOPE_STEEP_ENTER_DEG:
				next_tier = 3 * sgn
			elif same_sign_deg >= SLOPE_ENTER_DEG:
				next_tier = 2 * sgn
		elif cur_mag == 2:
			if same_sign_deg >= SLOPE_STEEP_ENTER_DEG:
				next_tier = 3 * sgn
			elif same_sign_deg < SLOPE_EXIT_DEG:
				next_tier = 1 * sgn
		elif cur_mag == 3:
			if same_sign_deg < SLOPE_EXIT_DEG:
				next_tier = 1 * sgn
			elif same_sign_deg < SLOPE_STEEP_EXIT_DEG:
				next_tier = 2 * sgn
	var next_pose := _tier_to_slope_pose(next_tier)
	if next_pose != _slope_pose:
		_slope_pose = next_pose
		_slope_cooldown = SLOPE_HOLD_COOLDOWN
		_refresh_anim()


func _update_conform_pose() -> void:
	if _conform_cooldown > 0.0:
		return
	var next_pose: StringName = _conform_pose
	match _conform_pose:
		&"arch":
			if _spine_bend < CONFORM_EXIT_THRESHOLD:
				next_pose = &"dip" if _spine_bend < -CONFORM_ENTER_THRESHOLD else &""
		&"dip":
			if _spine_bend > -CONFORM_EXIT_THRESHOLD:
				next_pose = &"arch" if _spine_bend > CONFORM_ENTER_THRESHOLD else &""
		_:
			if _spine_bend > CONFORM_ENTER_THRESHOLD:
				next_pose = &"arch"
			elif _spine_bend < -CONFORM_ENTER_THRESHOLD:
				next_pose = &"dip"
	if next_pose != _conform_pose:
		_conform_pose = next_pose
		_conform_cooldown = CONFORM_HOLD_COOLDOWN
		_refresh_anim()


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
	elif _mode == &"crawl":
		if _slope_pose != &"":
			target = StringName("crawl_" + String(_slope_pose))
		elif _conform_pose == &"arch":
			target = &"crawl_arch"
		elif _conform_pose == &"dip":
			target = &"crawl_dip"
	elif _mode == &"idle":
		if _slope_pose != &"":
			target = StringName("idle_" + String(_slope_pose))
		elif _conform_pose == &"arch":
			target = &"idle_arch"
		elif _conform_pose == &"dip":
			target = &"idle_dip"
	_apply_anim(target)
	if target == &"curl_in":
		var f := clampi(int(round(_curl * float(CURL_FRAMES - 1))), 0, CURL_FRAMES - 1)
		body.frame = f
		gut.frame = f
		ocellus.frame = f


func _apply_anim(anim_name: StringName) -> void:
	if body.sprite_frames == null:
		return
	if body.animation == anim_name and (body.is_playing() or anim_name == &"curl_in" or anim_name == &"tun_roll" or anim_name == &"reach"):
		return
	var same_family := (
		(_is_crawl_anim(body.animation) and _is_crawl_anim(anim_name))
		or (_is_idle_anim(body.animation) and _is_idle_anim(anim_name))
	)
	var saved_frame := body.frame
	var saved_progress := body.frame_progress
	if anim_name == &"curl_in" or anim_name == &"tun_roll":
		body.animation = anim_name
		gut.animation = anim_name
		ocellus.animation = anim_name
		body.pause()
		gut.pause()
		ocellus.pause()
	else:
		body.play(anim_name)
		gut.play(anim_name)
		ocellus.play(anim_name)
		if same_family:
			var count := body.sprite_frames.get_frame_count(anim_name)
			if count > 0:
				var f := saved_frame % count
				body.set_frame_and_progress(f, saved_progress)
				gut.set_frame_and_progress(f, saved_progress)
				ocellus.set_frame_and_progress(f, saved_progress)


func _play_oneshot(anim_name: StringName) -> void:
	_oneshot = anim_name
	if body.animation == anim_name:
		body.stop()  # restart from frame 0 in _apply_anim
		gut.stop()
		ocellus.stop()
	_refresh_anim()


func _on_anim_finished() -> void:
	if _oneshot != &"" and body.animation == _oneshot:
		_oneshot = &""
		_refresh_anim()


func _update_idle_fidget(delta: float) -> void:
	if _mode != &"idle" or not _is_idle_anim(body.animation):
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
	if _conform_cooldown > 0.0:
		_conform_cooldown = maxf(0.0, _conform_cooldown - delta)
	if _slope_cooldown > 0.0:
		_slope_cooldown = maxf(0.0, _slope_cooldown - delta)
	_update_slope_pose()
	_update_conform_pose()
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
	_update_ocellus_modulate()
	_update_belly_orbs(delta)
	_apply_transform(delta)
	_update_back_load(delta)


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
	if not is_equal_approx(prev, _curl) or (prev > 0.0 and _curl <= 0.0):
		_refresh_anim()


## Multiplier (mean 1.0) for the walking speed: peaks just after each footfall.
func get_gait_speed_factor() -> float:
	if body == null or not _is_crawl_anim(body.animation) or not body.is_playing():
		return 1.0
	var phase := (float(body.frame) + body.frame_progress) / 9.0
	return 1.0 + gait_ripple * cos(TAU * 3.0 * (phase - 0.05))


func _update_playback_speed() -> void:
	var scale_v := 1.0
	if _player != null:
		var p := _player as Node
		if _is_crawl_anim(body.animation):
			var ref: float = maxf(1.0, float(p.get("crawl_speed")))
			scale_v = clampf(absf(_player.velocity.x) / ref, 0.35, 1.35)
		elif body.animation == &"swim":
			var ref_s: float = maxf(1.0, float(p.get("swim_open_speed")))
			scale_v = clampf(_player.velocity.length() / ref_s, 0.4, 1.6)
	body.speed_scale = scale_v
	gut.speed_scale = scale_v
	ocellus.speed_scale = scale_v


func _update_step_pulse() -> void:
	if _is_crawl_anim(body.animation) or body.animation == &"swim":
		if body.frame != _last_frame:
			_last_frame = body.frame
			# L3, L2, L1 land on frames 0, 3, 6: play soft footstep sound
			if _is_crawl_anim(body.animation) and body.frame % 3 == 0:
				if _player != null and _player.has_method("on_footstep"):
					_player.call("on_footstep")
	else:
		_last_frame = -1


func _update_springs(delta: float) -> void:
	var dv := Vector2.ZERO
	if _player != null and delta > 0.0:
		# velocity changes only on physics ticks: low-pass so render frames
		# without a tick do not make the lean flicker
		dv = _player.velocity - _prev_vel
		var raw := dv / delta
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
	# internal inertia spring for gut & ocellus
	if _curl <= 0.5:
		if dv.length() > 8.0:
			var local_dv := dv.rotated(-global_rotation)
			_gut_lag_vel += (-local_dv * 0.45).limit_length(20.0)
		var local_accel := accel.rotated(-global_rotation)
		_gut_lag_vel += (-local_accel * 0.04) * delta
	_gut_lag_vel += (-gut_lag_stiffness * _gut_lag - gut_lag_damping * _gut_lag_vel) * delta
	_gut_lag_vel.y = 0.0
	_gut_lag += _gut_lag_vel * delta
	_gut_lag.x = clampf(_gut_lag.x, -1.0, 1.0)
	_gut_lag.y = 0.0
	gut.position = _gut_base_pos
	ocellus.position = _ocellus_base_pos


func _update_ocellus_modulate() -> void:
	if ocellus == null:
		return
	var base_alpha := 0.72
	if GameState != null:
		match GameState.current_strata:
			&"canopy":
				base_alpha = 0.90
			&"thicket":
				base_alpha = 0.72
			&"substrate":
				base_alpha = 0.50
			_:
				base_alpha = 0.72
	var alpha := base_alpha * clampf(1.0 - _curl, 0.0, 1.0)
	ocellus.modulate = Color(OCELLUS_BASE_COLOR, alpha)


func _apply_transform(delta: float) -> void:
	# Keep sprite strictly pixel-perfect (scale = 1, global_rotation = 0) on the 320x180
	# viewport grid. Slopes and rolling Tun use pre-drawn RotSprite atlas rows instead of GPU rotation.
	var sc := Vector2.ONE
	if _landing_squash_t > 0.0:
		_landing_squash_t = maxf(0.0, _landing_squash_t - delta)
		var s := clampf(_sq, -squash_limit, squash_limit)
		sc = Vector2(1.0 / (1.0 + s), 1.0 + s)
		sc = sc.clamp(Vector2(1.0 - squash_limit, 1.0 - squash_limit), Vector2(1.0 + squash_limit, 1.0 + squash_limit))
	if _turn_squeeze_t > 0.0:
		_turn_squeeze_t = maxf(0.0, _turn_squeeze_t - delta)
		var turn_t := 1.0 - (_turn_squeeze_t / TURN_SQUEEZE_DURATION)
		sc.x *= lerpf(0.90, 1.0, turn_t)
	var shear := 0.0
	var rolling := body.animation == &"tun_idle" or (body.animation == &"curl_in" and _curl > 0.8)
	var parent_rot := 0.0
	var p_node := get_parent() as Node2D
	if p_node != null:
		parent_rot = p_node.rotation
	# Counter-rotate VisualPivot so non-rolling pixel-art sprites always render axis-aligned (0 deg).
	# While rolling in TUN, restore the original 8-step barrel rotation about BARREL_CENTER.
	var rot := -parent_rot
	var origin := Vector2.ZERO
	if rolling:
		rot += snappedf(_roll, TAU / 8.0)
		origin = BARREL_CENTER
		shear = 0.0
	elif _mode == &"swim":
		var swim_rot := snappedf(clampf(parent_rot, deg_to_rad(-48.0), deg_to_rad(48.0)), deg_to_rad(15.0))
		rot = swim_rot - parent_rot
		origin = BARREL_CENTER
		_roll = 0.0
	else:
		_roll = 0.0
	var xf := Transform2D(rot, sc, shear, Vector2.ZERO)
	xf.origin = origin - xf.basis_xform(origin)
	pivot.transform = xf
