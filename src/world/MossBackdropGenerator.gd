@tool
class_name MossBackdropGenerator
extends Node2D
## Proceduralne tlo przekroju kepki mchu w skali niesporczaka (1 px ~ 14 um, docs/research/HABITAT_RESEARCH.md).
##
## Za plaszczyzna przekroju stoja kolejne pedy mchu. Kazdy ped biegnie przez wszystkie trzy strefy:
## u gory zielone, przeswietlone listki Korony, nizej zolknace liscie Gestwiny, na dole brazowe,
## martwe liscie owiniete rudym filcem ryzoidow, miedzy ziarnami kwarcu jak glazy.
##
## Warstwy:
##   BackParallax (0.35, z -30) -> FarShoots: najdalsze sylwetki pedow na tle swiatla
##   z -16 Atmosphere: ditherowane pasma glebi (Korona / Gestwina / Podloze)
##   z -14 DeepShoots: dalekie pedy (ciemne, mala amplituda kolysania)
##   z -12 NearShoots: blizsze pedy (pelna paleta tla, prześwit w Koronie)
##   z -11 SubstrateProps: glazy kwarcu, martwe liscie, ryzoidy, strzepki
##   z  +8 FrontThreads: pojedyncze strzepki i krople przed graczem (oszczednie)
##   ForeParallax (1.2, z 20) -> ogromne, nieostre liscie na brzegach kadru

const SWAY_SHADER := "res://assets/shaders/moss_sway.gdshader"
const GEN_META := &"backdrop_gen"

@export var world_rect: Rect2 = Rect2(0, 0, 1680, 760):
	set(value):
		world_rect = value
		if is_node_ready():
			rebuild()

@export var generator_seed: int = 4107:
	set(value):
		generator_seed = value
		if is_node_ready():
			rebuild()

@export var canopy_y: float = 235.0
@export var substrate_y: float = 515.0
@export var back_parallax_path: NodePath = NodePath("../BackParallax")
@export var fore_parallax_path: NodePath = NodePath("../ForeParallax")
@export var deep_shoot_spacing: float = 62.0
@export var near_shoot_spacing: float = 150.0
@export var fore_leaf_count: int = 16
## Tylko elementy w Parallax2D (dalekie pedy, duze liscie na pierwszym planie).
@export var parallax_only: bool = false

var _rng := RandomNumberGenerator.new()

# --- Paleta "Aura" (HABITAT_RESEARCH §7, dopracowana pod gre; ART_BIBLE §2b) ---
# tlo zawsze chlodne i ciemne; najjasniejsza krawedz tla <= #24433C
const C_VOID := Color("070e10")
const C_DEEP_0 := Color("0b1616")
const C_DEEP_1 := Color("101e1f")
const C_BACK_0 := Color("122220")
const C_BACK_1 := Color("182d28")
const C_BACK_2 := Color("1e3832")
const C_BACK_RIM := Color("24433c")
const C_CANOPY_LEAF := Color("153024")
const C_CANOPY_LEAF_LIT := Color("1f4232")
const C_THICKET_LEAF := Color("1b2519")
const C_THICKET_LEAF_LIT := Color("243422")
const C_DEAD_LEAF := Color("1a120e")
const C_DEAD_LEAF_LIT := Color("241a13")
const C_STEM := Color("121d18")
const C_STEM_SUB := Color("1b1410")
const C_RHIZOID := Color("5a2a14")
const C_RHIZOID_LIT := Color("7a3b1c")
const C_QUARTZ_0 := Color("1f2624")
const C_QUARTZ_1 := Color("2e3835")
const C_QUARTZ_RIM := Color("4a5a54")
const C_HYPHA := Color("c8d8c0")
const C_DEW := Color("123e4c")
const C_DEW_RIM := Color("2b8ca0")
const C_FORE := Color("050c0b")
const C_FORE_RIB := Color("0c1a16")


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_clear_generated(get_node_or_null(back_parallax_path))
	_clear_generated(get_node_or_null(fore_parallax_path))
	_rng.seed = generator_seed

	_build_far_shoots()
	if parallax_only:
		_build_fore_leaves()
		return
	_build_atmosphere()
	_build_shoot_layer("DeepShoots", -14, deep_shoot_spacing, 0.55, 0.5, 1.0, 0.0)
	_build_shoot_layer("NearShoots", -12, near_shoot_spacing, 0.9, 0.25, 1.4, 0.06)
	_build_substrate_props()
	_build_front_threads()
	_build_fore_leaves()


func _clear_generated(node: Node) -> void:
	if node == null:
		return
	for child in node.get_children():
		if child.has_meta(GEN_META):
			node.remove_child(child)
			child.queue_free()


func _mark(node: Node) -> Node:
	node.set_meta(GEN_META, true)
	return node


func _sway_material(amp: float, fog: float, translucency: float) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load(SWAY_SHADER) as Shader
	mat.set_shader_parameter(&"sway_amp", amp)
	mat.set_shader_parameter(&"fog_amount", fog)
	mat.set_shader_parameter(&"translucency", translucency)
	mat.set_shader_parameter(&"root_y", world_rect.end.y)
	mat.set_shader_parameter(&"canopy_y", canopy_y)
	mat.set_shader_parameter(&"substrate_y", substrate_y)
	return mat


# --------------------------------------------------------------------------------------
# z -16: pasma glebi (bez szumu, tylko 2-3 tony na strefe, ditherowane przejscia)
# --------------------------------------------------------------------------------------

func _build_atmosphere() -> void:
	var layer := Node2D.new()
	layer.name = "Atmosphere"
	layer.z_index = -16
	add_child(layer)
	var l := world_rect.position.x - 80.0
	var r := world_rect.end.x + 80.0
	var top := canopy_y - 95.0
	var bottom := world_rect.end.y + 80.0
	# pasma: [y0, y1, kolor gora, kolor dol]
	var bands := [
		[top, canopy_y, Color("1b3a30"), Color("142a26")],
		[canopy_y, substrate_y, Color("101f1d"), Color("0c1715")],
		[substrate_y, bottom, Color("120f0d"), Color("0a0807")],
	]
	for b in bands:
		var poly := Polygon2D.new()
		poly.polygon = PackedVector2Array([Vector2(l, b[0]), Vector2(r, b[0]), Vector2(r, b[1]), Vector2(l, b[1])])
		poly.vertex_colors = PackedColorArray([b[2], b[2], b[3], b[3]])
		layer.add_child(poly)
	# poswiata nad Korona: miekkie przejscie z nieba w gestwine
	var glow := Polygon2D.new()
	glow.polygon = PackedVector2Array([Vector2(l, top - 60.0), Vector2(r, top - 60.0), Vector2(r, top), Vector2(l, top)])
	var sky := Color("2f5a40")
	sky.a = 0.0
	glow.vertex_colors = PackedColorArray([sky, sky, Color("1b3a30"), Color("1b3a30")])
	layer.add_child(glow)


# --------------------------------------------------------------------------------------
# Pedy: lodyga + spiralnie odchodzace, lancetowate listki; kolor zalezy od strefy
# --------------------------------------------------------------------------------------

func _leaf_colors_for(y: float, dim: float) -> Array:
	var body: Color
	var lit: Color
	if y < canopy_y:
		body = C_CANOPY_LEAF
		lit = C_CANOPY_LEAF_LIT
	elif y < substrate_y:
		body = C_THICKET_LEAF
		lit = C_THICKET_LEAF_LIT
	else:
		body = C_DEAD_LEAF
		lit = C_DEAD_LEAF_LIT
	return [body.lerp(C_VOID, dim), lit.lerp(C_VOID, dim)]


func _build_shoot_layer(layer_name: String, z: int, spacing: float, scale: float, dim: float, sway: float, translucency: float) -> void:
	var layer := Node2D.new()
	layer.name = layer_name
	layer.z_index = z
	layer.material = _sway_material(sway, 0.0, translucency)
	add_child(layer)
	var batches := {}
	var x := world_rect.position.x - 40.0 + _rng.randf() * spacing
	while x < world_rect.end.x + 40.0:
		var base := Vector2(x, world_rect.end.y + 30.0)
		var tip_y := _rng.randf_range(canopy_y - 120.0, canopy_y - 30.0)
		_draw_shoot(layer, batches, base, tip_y, scale, dim)
		x += spacing * _rng.randf_range(0.7, 1.3)
	_flush(batches, layer, true)


func _draw_shoot(layer: Node2D, batches: Dictionary, base: Vector2, tip_y: float, scale: float, dim: float) -> void:
	var lean := _rng.randf_range(-0.22, 0.22)
	var wobble := _rng.randf() * TAU
	var stem_w := _rng.randf_range(5.0, 9.0) * scale
	var pts := PackedVector2Array()
	var y := base.y
	var step := 12.0
	var x := base.x
	while y > tip_y:
		pts.append(Vector2(x, y))
		y -= step
		x += lean * step + sin(y * 0.012 + wobble) * 1.6
	pts.append(Vector2(x, tip_y))

	# lodyga: w Podlozu brazowa, wyzej chlodna zielen; zweza sie ku gorze
	var stem := Line2D.new()
	stem.points = pts
	stem.width = stem_w
	var wc := Curve.new()
	wc.add_point(Vector2(0.0, 1.0))
	wc.add_point(Vector2(1.0, 0.45))
	stem.width_curve = wc
	var grad := Gradient.new()
	var sub_t := clampf((base.y - substrate_y) / maxf(1.0, base.y - tip_y), 0.0, 1.0)
	grad.offsets = PackedFloat32Array([0.0, sub_t, minf(1.0, sub_t + 0.08), 1.0])
	grad.colors = PackedColorArray([
		C_STEM_SUB.lerp(C_VOID, dim), C_STEM_SUB.lerp(C_VOID, dim),
		C_STEM.lerp(C_VOID, dim), C_BACK_0.lerp(C_VOID, dim),
	])
	stem.gradient = grad
	stem.antialiased = false
	stem.use_parent_material = true
	stem.joint_mode = Line2D.LINE_JOINT_ROUND
	stem.end_cap_mode = Line2D.LINE_CAP_ROUND
	layer.add_child(stem)

	# filc ryzoidow wokol podstawy lodygi (tylko blizsze warstwy)
	if dim < 0.3:
		for i in range(_rng.randi_range(5, 9)):
			var a := pts[_rng.randi_range(0, mini(pts.size() - 1, 8))]
			_add_thread(layer, a, _rng.randf_range(18.0, 46.0), C_RHIZOID if _rng.randf() < 0.7 else C_RHIZOID_LIT, 1.0, 0.9)

	# liscie: co 1-2 segmenty, na przemian strony; dluzsze i luzniejsze nizej
	var side := 1.0 if _rng.randf() < 0.5 else -1.0
	var i := 1
	while i < pts.size() - 1:
		var p := pts[i]
		var tangent := (pts[i + 1] - pts[i - 1]).normalized()
		var in_canopy := p.y < canopy_y
		var in_sub := p.y > substrate_y
		var ang := _rng.randf_range(0.45, 0.8) if in_canopy else (_rng.randf_range(0.7, 1.15) if not in_sub else _rng.randf_range(1.2, 1.9))
		var ldir := tangent.rotated(side * ang)
		var length := _rng.randf_range(24.0, 46.0) if in_canopy else _rng.randf_range(30.0, 62.0)
		if in_sub:
			length = _rng.randf_range(24.0, 48.0)
		length *= scale
		var half_w := length * _rng.randf_range(0.09, 0.14)
		var droop := 0.25 if in_canopy else (0.55 if not in_sub else 1.1) # starsze liscie opadaja
		var cols := _leaf_colors_for(p.y, dim)
		var root := p + Vector2(side * stem_w * 0.4, 0.0)
		_add_leaf(batches, root, ldir, length, half_w, side * droop, cols[0], cols[1])
		# kropla rosy na czubku liscia w Koronie
		if in_canopy and dim < 0.3 and _rng.randf() < 0.18:
			var tip := root + ldir * length * 0.92
			_add_dew(batches, tip + Vector2(0, 2), _rng.randf_range(3.0, 7.0))
		side = -side
		i += 1 if _rng.randf() < 0.6 else 2


func _leaf_polygon(root: Vector2, dir: Vector2, length: float, half_w: float, droop: float, inset: float) -> PackedVector2Array:
	var perp := Vector2(-dir.y, dir.x)
	var down := Vector2(0, 1)
	var upper := PackedVector2Array()
	var lower := PackedVector2Array()
	var n := 8
	for k in range(n + 1):
		var t := float(k) / float(n)
		var w := half_w * sin(PI * pow(t, 0.7)) * (1.0 - t * 0.2) - inset
		w = maxf(w, 0.0)
		var c := root + dir * length * t + down * droop * absf(droop) * t * t * length * 0.18
		upper.append(c - perp * w)
		lower.append(c + perp * w)
	var shape := PackedVector2Array()
	shape.append_array(upper)
	lower.reverse()
	shape.append_array(lower)
	return shape


func _add_leaf(batches: Dictionary, root: Vector2, dir: Vector2, length: float, half_w: float, droop: float, body: Color, lit: Color) -> void:
	# dwa tony: cala blaszka + jasniejsza polowa od strony swiatla (gora)
	_add_shape(batches, body, _leaf_polygon(root, dir, length, half_w, droop, 0.0))
	var perp := Vector2(-dir.y, dir.x)
	var lit_side := -perp if perp.y > 0.0 else perp
	var soft_lit := body.lerp(lit, 0.45)
	var half := _leaf_polygon(root + lit_side * half_w * 0.25, dir, length * 0.9, half_w * 0.35, droop, 0.0)
	_add_shape(batches, soft_lit, half)


func _add_dew(batches: Dictionary, c: Vector2, r: float) -> void:
	var body := PackedVector2Array()
	var rim := PackedVector2Array()
	for k in range(12):
		var a := TAU * float(k) / 12.0
		body.append(c + Vector2(cos(a), sin(a)) * r)
	for k in range(7):
		var a := PI * 1.1 + PI * 0.8 * float(k) / 6.0
		rim.append(c + Vector2(cos(a), sin(a)) * (r - 0.5))
	for k in range(6, -1, -1):
		var a := PI * 1.1 + PI * 0.8 * float(k) / 6.0
		rim.append(c + Vector2(cos(a), sin(a)) * (r - 1.6))
	_add_shape(batches, C_DEW, body)
	_add_shape(batches, C_DEW_RIM, rim)


func _add_thread(parent: Node, start: Vector2, length: float, col: Color, width: float, alpha: float) -> void:
	var line := Line2D.new()
	var lp := PackedVector2Array()
	var ang := _rng.randf_range(0.3, PI - 0.3)
	var ph := _rng.randf() * TAU
	var steps := 6
	var p := start
	for k in range(steps + 1):
		lp.append(p)
		ang += sin(ph + float(k) * 1.3) * 0.5
		p += Vector2.from_angle(ang) * (length / float(steps))
	line.points = lp
	line.width = width
	var c := col
	c.a = alpha
	line.default_color = c
	line.antialiased = false
	line.use_parent_material = true
	parent.add_child(line)


# --------------------------------------------------------------------------------------
# BackParallax: najdalsze pedy jako ciemne sylwetki na tle poswiaty
# --------------------------------------------------------------------------------------

func _build_far_shoots() -> void:
	var par := get_node_or_null(back_parallax_path)
	if par == null:
		return
	var holder := Node2D.new()
	holder.name = "FarShoots"
	_mark(holder)
	holder.material = _sway_material(0.8, 0.0, 0.0)
	par.add_child(holder)
	var batches := {}
	var x := -60.0
	while x < 900.0:
		var base := Vector2(x, 480.0)
		var tip_y := _rng.randf_range(40.0, 120.0)
		var lean := _rng.randf_range(-0.15, 0.15)
		var y := base.y
		var cx := x
		var col := C_DEEP_1 if _rng.randf() < 0.5 else C_DEEP_0
		var stem := PackedVector2Array()
		while y > tip_y:
			stem.append(Vector2(cx, y))
			if _rng.randf() < 0.55:
				var s := 1.0 if _rng.randf() < 0.5 else -1.0
				var d := Vector2(0, -1).rotated(s * _rng.randf_range(0.6, 1.1))
				var len := _rng.randf_range(20.0, 44.0)
				_add_shape(batches, col, _leaf_polygon(Vector2(cx, y), d, len, len * 0.16, s * 0.4, 0.0))
			y -= 10.0
			cx += lean * 10.0
		var line := Line2D.new()
		line.points = stem
		line.width = _rng.randf_range(4.0, 7.0)
		line.default_color = col
		line.antialiased = false
		line.use_parent_material = true
		holder.add_child(line)
		x += _rng.randf_range(28.0, 52.0)
	_flush(batches, holder, false)


# --------------------------------------------------------------------------------------
# z -11: Podloze: glazy kwarcu, martwe liscie, ryzoidy, strzepki grzybni
# --------------------------------------------------------------------------------------

func _build_substrate_props() -> void:
	var layer := Node2D.new()
	layer.name = "SubstrateProps"
	layer.z_index = -11
	add_child(layer)
	var batches := {}
	var y0 := substrate_y + 10.0
	var y1 := world_rect.end.y + 30.0

	# ziarna kwarcu 20-90 px: kanciaste wielokaty z jedna jasniejsza faseta od gory
	var x := world_rect.position.x
	while x < world_rect.end.x:
		var r := _rng.randf_range(10.0, 45.0)
		var c := Vector2(x, _rng.randf_range(y0 + r * 0.5, y1))
		var sides := _rng.randi_range(5, 8)
		var rot := _rng.randf() * TAU
		var body := PackedVector2Array()
		for k in range(sides):
			var a := rot + TAU * float(k) / float(sides) + _rng.randf_range(-0.2, 0.2)
			body.append(c + Vector2(cos(a), sin(a) * 0.85) * r * _rng.randf_range(0.85, 1.1))
		_add_shape(batches, C_QUARTZ_0, body)
		# gorna faseta: wycinek przy najwyzszych wierzcholkach
		var top := PackedVector2Array()
		for p in body:
			if p.y < c.y - r * 0.15:
				top.append(p)
		if top.size() >= 2:
			top.append(c + Vector2(0, -r * 0.1))
			_add_shape(batches, C_QUARTZ_1, top)
			var rim := Line2D.new()
			var rim_pts := PackedVector2Array()
			for p in top:
				if p != top[top.size() - 1]:
					rim_pts.append(p)
			rim.points = rim_pts
			rim.width = 1.0
			rim.default_color = C_QUARTZ_RIM
			rim.antialiased = false
			layer.add_child(rim)
		x += r * _rng.randf_range(1.4, 3.2)

	# martwe liscie lezace w poprzek
	for i in range(int(world_rect.size.x / 70.0)):
		var p := Vector2(_rng.randf_range(world_rect.position.x, world_rect.end.x), _rng.randf_range(y0, y1))
		var d := Vector2.RIGHT.rotated(_rng.randf_range(-0.5, 0.5) + (PI if _rng.randf() < 0.5 else 0.0))
		var len := _rng.randf_range(40.0, 90.0)
		_add_leaf(batches, p, d, len, len * 0.15, 0.3, C_DEAD_LEAF, C_DEAD_LEAF_LIT)

	_flush(batches, layer, false)

	# rude ryzoidy i biale strzepki: jedyne linie 1 px w swiecie
	for i in range(int(world_rect.size.x / 22.0)):
		var p := Vector2(_rng.randf_range(world_rect.position.x, world_rect.end.x), _rng.randf_range(y0 - 30.0, y1))
		_add_thread(layer, p, _rng.randf_range(20.0, 60.0), C_RHIZOID if _rng.randf() < 0.6 else C_RHIZOID_LIT, 1.0, 0.85)
	for i in range(int(world_rect.size.x / 60.0)):
		var p := Vector2(_rng.randf_range(world_rect.position.x, world_rect.end.x), _rng.randf_range(y0, y1))
		_add_thread(layer, p, _rng.randf_range(40.0, 110.0), C_HYPHA, 1.0, 0.22)


# --------------------------------------------------------------------------------------
# z +8: pojedyncze strzepki przed graczem (glebia kadru), tylko w Podlozu i Gestwinie
# --------------------------------------------------------------------------------------

func _build_front_threads() -> void:
	var layer := Node2D.new()
	layer.name = "FrontThreads"
	layer.z_index = 8
	add_child(layer)
	for i in range(int(world_rect.size.x / 140.0)):
		var p := Vector2(_rng.randf_range(world_rect.position.x, world_rect.end.x), _rng.randf_range(canopy_y + 40.0, world_rect.end.y))
		var col := C_HYPHA if p.y > substrate_y else C_RHIZOID_LIT
		_add_thread(layer, p, _rng.randf_range(16.0, 40.0), col, 1.0, 0.35)


# --------------------------------------------------------------------------------------
# ForeParallax: ogromne, nieostre liscie (120-260 px) wchodzace w kadr z brzegow
# --------------------------------------------------------------------------------------

func _build_fore_leaves() -> void:
	var par := get_node_or_null(fore_parallax_path)
	if par == null:
		return
	var holder := Node2D.new()
	holder.name = "ForeLeaves"
	_mark(holder)
	holder.material = _sway_material(2.0, 0.0, 0.0)
	par.add_child(holder)
	var span := Vector2(world_rect.size.x * 1.2 + 320.0, world_rect.size.y * 1.15 + 180.0)
	var batches := {}
	for i in range(fore_leaf_count):
		var top := i % 2 == 0
		var x := span.x * (float(i) + _rng.randf_range(0.0, 0.8)) / float(fore_leaf_count)
		var root: Vector2
		var d: Vector2
		if top:
			root = Vector2(x, _rng.randf_range(-60.0, -20.0))
			d = Vector2(0, 1).rotated(_rng.randf_range(-0.9, 0.9))
		else:
			root = Vector2(x, span.y + _rng.randf_range(20.0, 60.0))
			d = Vector2(0, -1).rotated(_rng.randf_range(-0.9, 0.9))
		var len := _rng.randf_range(120.0, 240.0)
		var hw := len * _rng.randf_range(0.14, 0.2)
		_add_shape(batches, C_FORE, _leaf_polygon(root, d, len, hw, 0.2, 0.0))
		# zeberko liscia, ledwie widoczne
		_add_shape(batches, C_FORE_RIB, _leaf_polygon(root, d, len * 0.85, 1.5, 0.2, 0.0))
	_flush(batches, holder, false)
	holder.modulate = Color(1, 1, 1, 0.94)


# --------------------------------------------------------------------------------------
# Pomocnicze
# --------------------------------------------------------------------------------------

func _add_shape(batches: Dictionary, color: Color, shape: PackedVector2Array) -> void:
	var key := color.to_html(true)
	if not batches.has(key):
		batches[key] = {"color": color, "pts": PackedVector2Array(), "polys": [], "order": batches.size()}
	var b: Dictionary = batches[key]
	var pts: PackedVector2Array = b["pts"]
	var base := pts.size()
	pts.append_array(shape)
	b["pts"] = pts
	var idx := PackedInt32Array()
	for k in range(shape.size()):
		idx.append(base + k)
	(b["polys"] as Array).append(idx)


func _flush(batches: Dictionary, parent: Node, on_top: bool) -> void:
	var keys := batches.keys()
	keys.sort_custom(func(a, b): return batches[a]["order"] < batches[b]["order"])
	for key in keys:
		var b: Dictionary = batches[key]
		var poly := Polygon2D.new()
		poly.polygon = b["pts"]
		poly.polygons = b["polys"]
		poly.color = b["color"]
		poly.antialiased = false
		poly.use_parent_material = true
		parent.add_child(poly)
		if not on_top:
			parent.move_child(poly, 0)
