@tool
class_name MossBackdropGenerator
extends Node2D
## Proceduralne tlo przekroju poduszki mchu: sciana tylna (z -15), splatane lodygi (z -8),
## rzadkie zwisajace fragmenty lisci przed graczem (z +8) oraz Parallax2D z duzymi ciemnymi lisciami (z 30).

const SHADER_PATH := "res://assets/shaders/organic_moss_earth.gdshader"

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

## Gorna krawedz tylnej sciany (nad nia jest otwarte niebo korony).
@export var wall_top_y: float = 150.0
@export var stem_count: int = 54
@export var fragment_count: int = 90
@export var fissure_count: int = 56
@export var border_leaf_count: int = 18

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	if not is_node_ready():
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_rng.seed = generator_seed
	_build_back_wall()
	_build_stems()
	_build_overhangs()
	_build_border_parallax()


func _hc(h: String) -> Color:
	return Color.html(h)


# --------------------------------------------------------------------------------------
# z -15: tylna sciana
# --------------------------------------------------------------------------------------

func _build_back_wall() -> void:
	var layer := Node2D.new()
	layer.name = "BackWall"
	layer.z_index = -15
	add_child(layer)

	var left := world_rect.position.x - 60.0
	var right := world_rect.end.x + 60.0
	var bottom := world_rect.end.y + 60.0

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = generator_seed
	noise.frequency = 0.02

	var pts := PackedVector2Array()
	var x := left
	while x <= right:
		var tooth := (_rng.randf() - 0.35) * 7.0
		pts.append(Vector2(x, wall_top_y + noise.get_noise_1d(x) * 16.0 - absf(tooth)))
		x += _rng.randf_range(4.0, 8.0)
	pts.append(Vector2(right, bottom))
	pts.append(Vector2(left, bottom))

	var wall := Polygon2D.new()
	wall.name = "WallMass"
	wall.polygon = pts
	wall.color = Color(0.58, 0.0, 0.0, 1.0) # COLOR.r = glebokosc krawedzi (srednio-ciemno)
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER_PATH) as Shader
	mat.set_shader_parameter(&"seed_offset", float(generator_seed % 997))
	mat.set_shader_parameter(&"biome_mode", 3)
	mat.set_shader_parameter(&"tint_color", Color(0.62, 0.68, 0.66, 1.0))
	wall.material = mat
	layer.add_child(wall)

	# Slepe szczeliny: ciemne soczewki 5-12 px grubosci
	var batches := {}
	var dark := Color(0.027, 0.051, 0.039, 0.92)
	for i in range(fissure_count):
		var c := _random_point(wall_top_y + 30.0)
		var length := _rng.randf_range(18.0, 52.0)
		var thick := _rng.randf_range(5.0, 12.0) * 0.5
		var ang := _rng.randf_range(-0.5, 0.5) + (PI * 0.5 if _rng.randf() < 0.25 else 0.0)
		var dir := Vector2.from_angle(ang)
		var perp := Vector2(-dir.y, dir.x)
		_add_shape(batches, dark, PackedVector2Array([
			c - dir * length * 0.5,
			c - dir * length * 0.2 + perp * thick,
			c + dir * length * 0.2 + perp * thick * 0.8,
			c + dir * length * 0.5,
			c + dir * length * 0.2 - perp * thick * 0.8,
			c - dir * length * 0.2 - perp * thick,
		]))
	_flush(batches, layer)


# --------------------------------------------------------------------------------------
# z -8: lodygi w tle
# --------------------------------------------------------------------------------------

func _build_stems() -> void:
	var layer := Node2D.new()
	layer.name = "BackStems"
	layer.z_index = -8
	add_child(layer)

	var stem_cols: Array = [_hc("16261B"), _hc("1D3223"), _hc("243A2A"), _hc("2B4331")]
	var leaf_cols: Array = [_hc("2A4330"), _hc("35523A"), _hc("3E5A3C")]
	var batches := {}

	for i in range(stem_count):
		var p := _random_point(wall_top_y + 10.0)
		var ang := -PI * 0.5 + _rng.randf_range(-0.7, 0.7)
		if _rng.randf() < 0.3:
			ang = _rng.randf() * TAU
		if _rng.randf() < 0.5:
			ang += PI
		var length := _rng.randf_range(110.0, 270.0)
		var phase := _rng.randf() * TAU
		var freq := _rng.randf_range(0.05, 0.12)
		var drift := _rng.randf_range(-0.012, 0.012)
		var width := float(_rng.randi_range(2, 5))
		var col: Color = stem_cols[_rng.randi() % stem_cols.size()]

		var line := Line2D.new()
		var lp := PackedVector2Array()
		var steps := int(length / 8.0)
		var cur := p
		var a := ang
		var next_leaf := 5.0
		for k in range(steps):
			lp.append(cur)
			var tangent := Vector2.from_angle(a)
			if k >= next_leaf and width >= 2.0:
				next_leaf += _rng.randf_range(0.8, 1.4)
				var side_ang := _rng.randf_range(0.7, 1.2)
				for sgn in [-1.0, 1.0]:
					var ldir := tangent.rotated(side_ang * sgn)
					var llen := _rng.randf_range(3.0, 7.0)
					_add_shape(batches, leaf_cols[_rng.randi() % leaf_cols.size()], _leaf_shape(cur, ldir, llen, 1.1))
			cur += tangent * 8.0
			a += sin(float(k) * freq * 3.0 + phase) * 0.09 + drift * 8.0
		lp.append(cur)
		line.points = lp
		line.width = width
		line.default_color = col
		line.antialiased = false
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		layer.add_child(line)

	_flush(batches, layer)


# --------------------------------------------------------------------------------------
# z +8: rzadkie fragmenty lisci i nici przed graczem
# --------------------------------------------------------------------------------------

func _build_overhangs() -> void:
	var layer := Node2D.new()
	layer.name = "FrontFragments"
	layer.z_index = 8
	layer.modulate = Color(1.0, 1.0, 1.0, 0.85)
	add_child(layer)

	var cols: Array = [_hc("1A2D20"), _hc("233A29"), _hc("2E4728"), _hc("16261B")]
	var thread_cols: Array = [_hc("3C6B4A"), _hc("5A4630"), _hc("2E4728")]
	var batches := {}

	for i in range(fragment_count):
		var p := _random_point(wall_top_y + 40.0)
		if _rng.randf() < 0.65:
			var ang := _rng.randf() * TAU
			_add_shape(batches, cols[_rng.randi() % cols.size()], _leaf_shape(p, Vector2.from_angle(ang), _rng.randf_range(7.0, 18.0), _rng.randf_range(1.6, 3.2)))
		else:
			var line := Line2D.new()
			var lp := PackedVector2Array()
			var len_t := _rng.randf_range(10.0, 30.0)
			var ph := _rng.randf() * TAU
			for k in range(5):
				var t := float(k) / 4.0
				lp.append(p + Vector2(sin(ph + t * 4.0) * 2.5 * t, len_t * t))
			line.points = lp
			line.width = 1.0
			line.antialiased = false
			line.default_color = thread_cols[_rng.randi() % thread_cols.size()]
			layer.add_child(line)
	_flush(batches, layer)


# --------------------------------------------------------------------------------------
# Parallax2D: duze ciemne liscie przy krawedziach ekranu
# --------------------------------------------------------------------------------------

func _build_border_parallax() -> void:
	var par := Parallax2D.new()
	par.name = "BorderLeaves"
	par.scroll_scale = Vector2(1.18, 1.18)
	par.z_index = 30
	add_child(par)

	var cols: Array = [_hc("08130D"), _hc("0C1B12"), _hc("101F15")]
	var batches := {}
	var span := world_rect.size * 1.18
	for i in range(border_leaf_count):
		# duze, krotkie, "grube" liscie; polowa z nich zakotwiczona przy gornej/dolnej krawedzi swiata
		var p := Vector2(world_rect.position.x + _rng.randf() * span.x, world_rect.position.y + _rng.randf() * span.y)
		var ang := _rng.randf() * TAU
		var length := _rng.randf_range(16.0, 38.0)
		var col: Color = cols[_rng.randi() % cols.size()]
		col.a = 0.9
		_add_shape(batches, col, _leaf_shape(p, Vector2.from_angle(ang), length, length * 0.28))
	_flush(batches, par)


# --------------------------------------------------------------------------------------
# Pomocnicze
# --------------------------------------------------------------------------------------

func _random_point(min_y: float) -> Vector2:
	return Vector2(
		_rng.randf_range(world_rect.position.x, world_rect.end.x),
		_rng.randf_range(maxf(world_rect.position.y, min_y), world_rect.end.y)
	)


func _leaf_shape(base: Vector2, dir: Vector2, length: float, half_width: float) -> PackedVector2Array:
	var perp := Vector2(-dir.y, dir.x)
	return PackedVector2Array([
		base,
		base + dir * length * 0.3 + perp * half_width,
		base + dir * length * 0.7 + perp * half_width * 0.6,
		base + dir * length,
		base + dir * length * 0.7 - perp * half_width * 0.6,
		base + dir * length * 0.3 - perp * half_width,
	])


func _add_shape(batches: Dictionary, color: Color, shape: PackedVector2Array) -> void:
	var key := color.to_html(true)
	if not batches.has(key):
		batches[key] = {"color": color, "pts": PackedVector2Array(), "polys": []}
	var b: Dictionary = batches[key]
	var pts: PackedVector2Array = b["pts"]
	var base := pts.size()
	pts.append_array(shape)
	b["pts"] = pts
	var idx := PackedInt32Array()
	for k in range(shape.size()):
		idx.append(base + k)
	(b["polys"] as Array).append(idx)


func _flush(batches: Dictionary, parent: Node) -> void:
	for key in batches:
		var b: Dictionary = batches[key]
		var poly := Polygon2D.new()
		poly.polygon = b["pts"]
		poly.polygons = b["polys"]
		poly.color = b["color"]
		poly.antialiased = false
		parent.add_child(poly)
