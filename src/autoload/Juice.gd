extends Node
## Game feel: hit-stop, latajace kulki pokarmu, wyskakujacy tekst, pingi zmyslu, tony.
## Wszystko rysowane proceduralnie w swiecie (320x180), bez dodatkowych assetow.

const PICKUP_SFX := "res://assets/audio/sfx/pickup.wav"
const FONT := "res://assets/fonts/pixel_8px.fnt"

var _hitstop_until_ms: int = 0
var _sfx_pool: Array[AudioStreamPlayer] = []
var _pickup_stream: AudioStream
var _font: Font
## Zywe napisy w swiecie: nowy omija te, na ktore by wszedl.
var _floats: Array[Label] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_pickup_stream = load(PICKUP_SFX)
	_font = load(FONT)
	for i in range(6):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		p.bus = &"Effects"
		add_child(p)
		_sfx_pool.append(p)
	EventBus.float_text.connect(float_text)


func _process(_delta: float) -> void:
	if _hitstop_until_ms > 0 and Time.get_ticks_msec() >= _hitstop_until_ms:
		_hitstop_until_ms = 0
		Engine.time_scale = 1.0


## Krotkie zamrozenie czasu na trafienie (sprawia, ze uklucie "wchodzi").
func hitstop(seconds: float = 0.05, scale: float = 0.05) -> void:
	# w sieci czas jest wspolny, wiec nie moze stanac tylko u jednego
	if get_tree().paused or Coop.is_lan():
		return
	Engine.time_scale = scale
	_hitstop_until_ms = maxi(_hitstop_until_ms, Time.get_ticks_msec() + int(seconds * 1000.0))


## Ton z puli; pitch rosnie z zapelnieniem brzucha (narastajaca melodia zbierania).
func tone(pitch: float = 1.0, volume_db: float = -8.0, stream: AudioStream = null) -> void:
	var s := stream if stream != null else _pickup_stream
	if s == null:
		return
	for p in _sfx_pool:
		if not p.playing:
			p.stream = s
			p.pitch_scale = clampf(pitch, 0.3, 3.0)
			p.volume_db = volume_db
			p.play()
			return


func _world() -> Node:
	return get_tree().current_scene


## Kulka pokarmu leci lukiem z punktu do celu (wezla albo pozycji) i znika z "plumknieciem".
func fly_orb(from: Vector2, target: Variant, color: Color, delay: float = 0.0, on_arrive: Callable = Callable()) -> void:
	var w := _world()
	if w == null:
		return
	Coop.lan.mirror(&"orb", [from, target if target is Vector2 else null, color])
	var orb := _Orb.new()
	orb.color = color
	orb.global_position = from
	orb.z_index = 60
	w.add_child(orb)
	orb.visible = delay <= 0.0
	var tw := orb.create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
		tw.tween_callback(func(): orb.visible = true)
	var dur := 0.42
	var side := randf_range(-1.0, 1.0)
	tw.tween_method(func(t: float):
		var to: Vector2 = (target as Node2D).global_position + Vector2(0, -8) if target is Node2D and is_instance_valid(target) else (target as Vector2 if target is Vector2 else from)
		var mid := from.lerp(to, 0.5) + Vector2(side * 14.0, -22.0)
		var a := from.lerp(mid, t)
		var b := mid.lerp(to, t)
		orb.global_position = a.lerp(b, t)
		orb.scale = Vector2.ONE * (1.0 + 0.6 * sin(t * PI))
	, 0.0, 1.0, dur).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if on_arrive.is_valid():
			on_arrive.call()
		orb.queue_free())


## Wyskakujacy tekst w swiecie (np. "+1", "BELLY FULL").
func float_text(world_pos: Vector2, text: String, color: Color = Color("F5E6B8")) -> void:
	var w := _world()
	if w == null or _font == null:
		return
	Coop.lan.mirror(&"float_text", [world_pos, text, color])
	text = Loc.t(text)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _font)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color(0.08, 0.05, 0.03, 1))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.z_index = 80
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var tw_px := maxf(120.0, _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x)
	l.size = Vector2(tw_px, 10)
	l.position = world_pos - Vector2(tw_px * 0.5, 18)
	# Napis nie moze wyjsc za boczna krawedz ekranu.
	var view := w.get_viewport().get_canvas_transform().affine_inverse() * w.get_viewport().get_visible_rect()
	var text_w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var half_gap := (tw_px - text_w) * 0.5
	var top := -INF
	if view.has_point(world_pos):
		# zapas na lot w gore (14 px), zeby napis nie wyszedl nad ekran
		top = view.position.y + 16.0
		var lo := view.position.x + 2.0 - half_gap
		l.position.x = clampf(l.position.x, lo, maxf(lo, view.end.x - 2.0 - tw_px + half_gap))
		l.position.y = maxf(l.position.y, top)
	l.position.y = _free_line(Rect2(l.position.x + half_gap, l.position.y, text_w, 10.0), top)
	l.set_meta(&"ink", Vector2(half_gap, text_w))
	_floats.append(l)
	w.add_child(l)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y - 14.0, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.55)
	tw.tween_callback(l.queue_free)


## Wysokosc, na ktorej napis nie wchodzi na inne: najpierw wyzej, pod gorna krawedzia ekranu nizej.
func _free_line(ink: Rect2, top: float) -> float:
	_floats = _floats.filter(func(f: Variant) -> bool: return is_instance_valid(f) and not f.is_queued_for_deletion())
	var y := ink.position.y
	var step := -10.0
	for _try in 6:
		var at := Rect2(Vector2(ink.position.x, y), ink.size)
		var hit := _floats.any(func(f: Label) -> bool:
			var m: Vector2 = f.get_meta(&"ink")
			return at.intersects(Rect2(f.position.x + m.x, f.position.y, m.y, 10.0)))
		if not hit:
			return y
		if y + step < top:
			step = 10.0
			y = ink.position.y
		y += step
	return y


## Ksztalty okruchow: kulka, wlokno (filc), odlamek (kwarc), listek (mech), patyczek (gestwina).
enum Shape { DOT, FIBRE, SHARD, LEAF, TWIG }


## Rozprysk kropelek (podniesienie, rozbicie cysty, linienie).
func burst(world_pos: Vector2, color: Color, count: int = 8, speed: float = 40.0, shape: Shape = Shape.DOT) -> void:
	var w := _world()
	if w == null:
		return
	Coop.lan.mirror(&"burst", [world_pos, color, count, speed])
	for i in range(count):
		var o := _Orb.new()
		o.color = color
		o.radius = 1.0
		o.shape = shape
		o.global_position = world_pos
		o.z_index = 55
		w.add_child(o)
		var ang := TAU * float(i) / float(count) + randf_range(-0.3, 0.3)
		var dist := speed * randf_range(0.25, 0.5)
		var tw := o.create_tween()
		tw.tween_property(o, "global_position", world_pos + Vector2.from_angle(ang) * dist, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(o, "modulate:a", 0.0, 0.35).set_delay(0.12)
		tw.tween_callback(o.queue_free)


## Pulsujacy znacznik pokarmu po impulsie [Q] z Biolumenem.
func ping(world_pos: Vector2, color: Color, delay: float = 0.0) -> void:
	var w := _world()
	if w == null:
		return
	var p := _Ping.new()
	p.color = color
	p.global_position = world_pos
	p.z_index = 58
	p.modulate.a = 0.0
	w.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(delay)
	tw.tween_property(p, "modulate:a", 1.0, 0.15)
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)


class _Orb extends Node2D:
	var color: Color = Color.WHITE
	var radius: float = 2.0
	var shape := 0

	func _draw() -> void:
		match shape:
			Shape.FIBRE:
				draw_rect(Rect2(-2, 0, 5, 1), color)
				draw_rect(Rect2(0, -1, 2, 1), color.lightened(0.3))
				return
			Shape.SHARD:
				draw_colored_polygon(PackedVector2Array([Vector2(0, -2.5), Vector2(2, 1.5), Vector2(-1.5, 1)]), color)
				draw_rect(Rect2(-1, -1, 1, 1), Color(1, 1, 1, 0.9))
				return
			Shape.LEAF:
				draw_rect(Rect2(-1, -1, 3, 2), color)
				draw_rect(Rect2(1, -2, 1, 1), color.lightened(0.25))
				return
			Shape.TWIG:
				draw_rect(Rect2(-1, -2, 1, 2), color)
				draw_rect(Rect2(0, 0, 1, 2), color.darkened(0.25))
				return
		draw_circle(Vector2.ZERO, radius + 1.0, Color(color.r * 0.35, color.g * 0.35, color.b * 0.35, 0.8))
		draw_circle(Vector2.ZERO, radius, color)
		draw_rect(Rect2(Vector2(-1, -1), Vector2(1, 1)), Color(1, 1, 1, 0.9))


class _Ping extends Node2D:
	var color: Color = Color.WHITE
	var _t: float = 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var r := 3.0 + 4.0 * fmod(_t * 1.4, 1.0)
		var a := 1.0 - fmod(_t * 1.4, 1.0)
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 12, Color(color.r, color.g, color.b, a), 1.0)
		var d := 2.0
		draw_colored_polygon(PackedVector2Array([Vector2(0, -d), Vector2(d, 0), Vector2(0, d), Vector2(-d, 0)]), color)
