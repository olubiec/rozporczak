class_name SurfaceTensionFilm
extends Node2D
## Draws the capillary water film draping completely over the emerging tardigrade:
##  - The shape comes from the outline of the current body pose (plus the load on the back),
##    so the skin always covers the whole body, whatever the pose, slope or swim angle.
##  - Partially out of water: the skin joins the surface with concave fillets on both sides.
##  - Pulling clear: the skin wraps the whole body and trails a narrowing neck down to the water.
## Drawn as whole pixel columns, so it stays on the 320x180 grid.

const FILL_COLOR := Color(0.247, 0.592, 0.651, 0.62) # #3F97A6 = water_cells shallow_color
const EDGE_COLOR := Color(0.737, 0.933, 0.949, 0.95) # #BCEEF2 = water_cells meniscus_color

## Udzial koloru wody na samym ciele (ten sam ton ma cialo pod lustrem: tardigrade_body.gdshader).
const BODY_TINT := 0.34
## Grubosc plaszcza wody wokol ciala w px.
const COAT := 2

var active: bool = false
var outline_source: TardigradeSprite = null
var anchor_world: Vector2 = Vector2.ZERO
var body_world: Vector2 = Vector2.ZERO
var tension: float = 0.0
var facing_left: bool = false
var is_stretching_exit: bool = false
var water_left_world: Vector2 = Vector2.INF
var water_right_world: Vector2 = Vector2.INF
var body_rotation: float = 0.0


var _vis_alpha: float = 0.0
var _smooth_anchor_y: float = 0.0
var _smooth_left_y: float = 0.0
var _smooth_right_y: float = 0.0
var _has_smooth: bool = false


func _ready() -> void:
	top_level = true
	z_index = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(delta: float) -> void:
	var target_alpha := 1.0 if active else 0.0
	var rate := 14.0 if active else 12.0
	_vis_alpha = lerpf(_vis_alpha, target_alpha, 1.0 - exp(-rate * delta))
	if active:
		var a_y := anchor_world.y
		var l_y := water_left_world.y if (water_left_world.is_finite() and water_left_world.y < 90000.0) else a_y
		var r_y := water_right_world.y if (water_right_world.is_finite() and water_right_world.y < 90000.0) else a_y
		if not _has_smooth or _vis_alpha <= 0.02:
			_smooth_anchor_y = a_y
			_smooth_left_y = l_y
			_smooth_right_y = r_y
			_has_smooth = true
		else:
			var k := 1.0 - exp(-28.0 * delta)
			_smooth_anchor_y = lerpf(_smooth_anchor_y, a_y, k)
			_smooth_left_y = lerpf(_smooth_left_y, l_y, k)
			_smooth_right_y = lerpf(_smooth_right_y, r_y, k)
	else:
		if _vis_alpha <= 0.01:
			_vis_alpha = 0.0
			_has_smooth = false
			visible = false
			return
	visible = _vis_alpha > 0.01
	if visible:
		global_position = Vector2.ZERO
		queue_redraw()


func update_film(
	is_active: bool,
	anchor: Vector2,
	body_pos: Vector2,
	t: float,
	is_left: bool,
	stretching_exit: bool = true,
	water_left: Vector2 = Vector2.INF,
	water_right: Vector2 = Vector2.INF,
	body_rot: float = 0.0
) -> void:
	var was_inactive := not active or _vis_alpha <= 0.01
	active = is_active
	anchor_world = anchor
	body_world = body_pos
	tension = clampf(t, 0.0, 1.0)
	facing_left = is_left
	is_stretching_exit = stretching_exit
	water_left_world = water_left
	water_right_world = water_right
	body_rotation = body_rot
	if active and (was_inactive or not _has_smooth):
		_smooth_anchor_y = anchor_world.y
		_smooth_left_y = water_left_world.y if (water_left_world.is_finite() and water_left_world.y < 90000.0) else anchor_world.y
		_smooth_right_y = water_right_world.y if (water_right_world.is_finite() and water_right_world.y < 90000.0) else anchor_world.y
		_has_smooth = true
		visible = true
		global_position = Vector2.ZERO
		queue_redraw()


func _draw() -> void:
	if _vis_alpha <= 0.01:
		return
	var o: Dictionary = outline_source.world_outline() if outline_source != null else {}
	if o.is_empty():
		return
	var x0: int = o.x0
	var body_top: PackedFloat32Array = o.top
	var body_bot: PackedFloat32Array = o.bot
	var n := body_top.size()
	var a := smoothstep(0.0, 0.35, _vis_alpha)

	# lustro pod filmem: czysta, plynna linia miedzy wygladzonymi punktami po lewej i prawej
	var water := PackedFloat32Array()
	water.resize(n)
	var lx := water_left_world.x if water_left_world.is_finite() else anchor_world.x - 14.0
	var rx := water_right_world.x if water_right_world.is_finite() else anchor_world.x + 14.0
	if is_stretching_exit:
		for i in n:
			water[i] = _smooth_anchor_y
	else:
		for i in n:
			var u := clampf((float(x0 + i) - lx) / maxf(1.0, rx - lx), 0.0, 1.0)
			water[i] = lerpf(_smooth_left_y, _smooth_right_y, u)

	# plaszcz: obrys ciala poszerzony o COAT px w kazda strone
	var top := PackedFloat32Array()
	top.resize(n)
	for i in n:
		var t := INF
		for d in range(-COAT, COAT + 1):
			var k := i + d
			if k >= 0 and k < n and is_finite(body_top[k]):
				t = minf(t, body_top[k] - float(COAT) + absf(d) * 0.5)
		top[i] = t

	if is_stretching_exit:
		_draw_exit(x0, top, body_top, body_bot, a)
		return

	for i in n:
		top[i] = minf(top[i], water[i])
	# napiecie powierzchniowe wypelnia wklesle katy: woda gladko rozciaga sie nad cialem z obu stron
	for _pass in 14:
		var prev := top.duplicate()
		for i in range(1, n - 1):
			top[i] = minf(prev[i], (prev[i - 1] + prev[i + 1]) * 0.5 + 0.10)
	for i in range(1, n - 1):
		var y0 := roundf(top[i])
		var y1 := roundf(water[i])
		if y0 >= y1:
			continue
		var x := float(x0 + i)
		var by := clampf(roundf(body_top[i]), y0, y1) if is_finite(body_top[i]) else y1
		# 1 px zakladki pod lustrem poza cialem, zeby nigdy nie bylo szpary miedzy kopula a woda
		_col(x, y0, by if is_finite(body_top[i]) else by + 1.0, Color(FILL_COLOR, FILL_COLOR.a * a))
		_col(x, by, y1, Color(FILL_COLOR, BODY_TINT * a))
		# krawedz schodzi po schodku do nizszego sasiada, wiec linia jest ciagla
		var side := minf(maxf(roundf(top[i - 1]), roundf(top[i + 1])), y1)
		_col(x, y0, maxf(y0 + 1.0, side), Color(EDGE_COLOR, EDGE_COLOR.a * a))


## Wyjscie: plaszcz obejmuje cale cialo, a od spodu ciagnie sie za nim zwezajaca sie szyjka.
func _draw_exit(x0: int, top: PackedFloat32Array, body_top: PackedFloat32Array, body_bot: PackedFloat32Array, a: float) -> void:
	var n := top.size()
	var bot := PackedFloat32Array()
	bot.resize(n)
	var low := -INF
	for i in n:
		var b := -INF
		for d in range(-COAT, COAT + 1):
			var k := i + d
			if k >= 0 and k < n and is_finite(body_bot[k]):
				b = maxf(b, body_bot[k] + 0.5)
		bot[i] = b
		low = maxf(low, b)
	# plaszcz schodzi z ciala razem z napieciem: najpierw znika od gory krawedz, potem wypelnienie
	var fade := a * (1.0 - smoothstep(0.55, 1.0, tension) * 0.6)
	for i in range(1, n - 1):
		if not is_finite(top[i]) or bot[i] <= top[i]:
			continue
		var x := float(x0 + i)
		var y0 := roundf(top[i])
		var y1 := roundf(bot[i])
		var by := clampf(roundf(body_top[i]), y0, y1) if is_finite(body_top[i]) else y1
		_col(x, y0, by, Color(FILL_COLOR, FILL_COLOR.a * fade))
		_col(x, by, y1, Color(FILL_COLOR, BODY_TINT * fade))
		var side := y1
		if is_finite(top[i - 1]) and is_finite(top[i + 1]):
			side = minf(maxf(roundf(top[i - 1]), roundf(top[i + 1])), y1)
		_col(x, y0, maxf(y0 + 1.0, side), Color(EDGE_COLOR, EDGE_COLOR.a * fade * 0.8))
	# szyjka miedzy brzuchem a lustrem
	var y_top := roundf(low) - 1.0
	var y_bot := roundf(_smooth_anchor_y)
	if y_bot - y_top < 1.0 or y_bot - y_top > 40.0:
		return
	var cx := roundf(body_world.x)
	for y in range(int(y_top), int(y_bot)):
		var u := (float(y) - y_top) / (y_bot - y_top)
		var waist := lerpf(9.0, 1.0, tension)
		var hw := roundf(lerpf(waist, lerpf(12.0, 5.0, tension), pow(absf(u * 2.0 - 1.0), 2.2)))
		var mx := roundf(lerpf(cx, anchor_world.x, u))
		draw_rect(Rect2(mx - hw, y, hw * 2.0, 1.0), Color(FILL_COLOR, FILL_COLOR.a * fade))
		draw_rect(Rect2(mx - hw, y, 1.0, 1.0), Color(EDGE_COLOR, 0.45 * fade))


func _col(x: float, y0: float, y1: float, col: Color) -> void:
	if y1 > y0:
		draw_rect(Rect2(x, y0, 1.0, y1 - y0), col)
