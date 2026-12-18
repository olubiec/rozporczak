@tool
class_name OrganicMass
extends StaticBody2D
## Gesta masa mchu (poduszka 0.5 mm): kontur z dwuoktawowym szumem, shader komorek/wlokien
## oraz proceduralne detale (fyloidy, ryzoidy, detrytus) wokol calego obrysu.

const SHADER_PATH := "res://assets/shaders/organic_moss_earth.gdshader"
const DEPTH_LAYERS := [
	[3.0, 0.28],
	[6.5, 0.55],
	[11.0, 0.82],
	[17.0, 1.0],
]

@export var control_points: PackedVector2Array = PackedVector2Array([
	Vector2(-80, -24),
	Vector2(0, -34),
	Vector2(80, -24),
	Vector2(92, 12),
	Vector2(45, 36),
	Vector2(-45, 36),
	Vector2(-92, 12),
]):
	set(value):
		control_points = value
		if is_node_ready():
			rebuild()

@export var seed_offset: int = 0:
	set(value):
		seed_offset = value
		if is_node_ready():
			rebuild()

## 0 = wyliczany deterministycznie z pozycji globalnej.
@export var structure_seed: int = 0:
	set(value):
		structure_seed = value
		if is_node_ready():
			rebuild()

@export_enum("FreshMoss", "TangledThicket", "RhizoidMat", "WetPeat") var material_type: int = 1:
	set(value):
		material_type = value
		if is_node_ready():
			rebuild()

@export_range(4.0, 20.0, 0.5) var segment_length: float = 7.0:
	set(value):
		segment_length = value
		if is_node_ready():
			rebuild()

@export_range(0.0, 12.0, 0.25) var noise_amplitude: float = 3.5:
	set(value):
		noise_amplitude = value
		if is_node_ready():
			rebuild()

@export_range(0.0, 10.0, 0.25) var edge_roughness: float = 4.5:
	set(value):
		edge_roughness = value
		if is_node_ready():
			rebuild()

@export_range(0.0, 3.0, 0.05) var foliage_density: float = 1.0:
	set(value):
		foliage_density = value
		if is_node_ready():
			rebuild()

@export var enable_collision: bool = true:
	set(value):
		enable_collision = value
		if is_node_ready():
			rebuild()

@export var add_edge_foliage: bool = true:
	set(value):
		add_edge_foliage = value
		if is_node_ready():
			rebuild()

@export var mass_tint: Color = Color(1.0, 1.0, 1.0, 1.0):
	set(value):
		mass_tint = value
		if is_node_ready():
			_sync_shader_params(0.0)

@export var foliage_tint: Color = Color(1.0, 1.0, 1.0, 1.0):
	set(value):
		foliage_tint = value
		if is_node_ready() and edge_details != null:
			edge_details.modulate = foliage_tint

var _material_unique: bool = false
var _shader_seed: float = 0.0

@onready var body_polygon: Polygon2D = $BodyPolygon
@onready var collision_polygon: CollisionPolygon2D = $CollisionPolygon2D
@onready var edge_details: Node2D = $EdgeDetails
@onready var depth_layers: Node2D = get_node_or_null("DepthLayers")


func _ready() -> void:
	if depth_layers == null:
		depth_layers = Node2D.new()
		depth_layers.name = "DepthLayers"
		add_child(depth_layers)
		move_child(depth_layers, body_polygon.get_index() + 1)
	rebuild()


func rebuild() -> void:
	if not is_node_ready() or body_polygon == null or collision_polygon == null:
		return

	var base_pts := _ensure_clockwise(control_points)
	if base_pts.size() < 3:
		return

	var rseed := _resolve_seed()
	_shader_seed = float(rseed % 997)

	var dense := _subdivide_catmull_rom(base_pts, 4.0)
	var normals := _compute_normals(dense, 1)

	# Kolizja: wygladzony kontur (tylko gruba oktawa), wizual: gruba + drobna z ostrymi zebami
	var smooth_pts := _smooth_loop(_displace(dense, normals, rseed, false), 3)
	var visual_pts := _displace(dense, normals, rseed, true)

	if Geometry2D.triangulate_polygon(smooth_pts).is_empty():
		smooth_pts = _smooth_loop(dense, 1)
		if Geometry2D.triangulate_polygon(smooth_pts).is_empty():
			smooth_pts = base_pts
	if Geometry2D.triangulate_polygon(visual_pts).is_empty():
		visual_pts = smooth_pts

	_ensure_material()
	body_polygon.color = Color(0.0, 0.0, 0.0, 1.0)
	body_polygon.polygon = visual_pts
	_sync_shader_params(_shader_seed)
	_rebuild_depth_layers(smooth_pts)

	if enable_collision:
		collision_layer = 1
		collision_polygon.disabled = false
		collision_polygon.polygon = smooth_pts
	else:
		collision_layer = 0
		collision_polygon.disabled = true
		collision_polygon.polygon = PackedVector2Array()

	_rebuild_edge_details(visual_pts, rseed)


func _resolve_seed() -> int:
	if structure_seed != 0:
		return absi(structure_seed)
	var gp := global_position
	var h := (int(roundf(gp.x)) * 73856093) ^ (int(roundf(gp.y)) * 19349663) ^ (seed_offset * 83492791)
	return absi(h) & 0x7fffffff


func _ensure_material() -> void:
	var mat := body_polygon.material as ShaderMaterial
	if mat == null:
		mat = ShaderMaterial.new()
		mat.shader = load(SHADER_PATH) as Shader
		body_polygon.material = mat
		_material_unique = true
	elif not _material_unique:
		mat = mat.duplicate() as ShaderMaterial
		body_polygon.material = mat
		_material_unique = true


func _sync_shader_params(_unused: float = 0.0) -> void:
	if body_polygon == null:
		return
	var mat := body_polygon.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter(&"tint_color", mass_tint)
	mat.set_shader_parameter(&"biome_mode", material_type)
	mat.set_shader_parameter(&"seed_offset", _shader_seed)


func _rebuild_depth_layers(smooth_pts: PackedVector2Array) -> void:
	if depth_layers == null:
		return
	_clear_children(depth_layers)
	var mat := body_polygon.material
	for layer in DEPTH_LAYERS:
		var inset: float = layer[0]
		var depth: float = layer[1]
		var polys := Geometry2D.offset_polygon(smooth_pts, -inset, Geometry2D.JOIN_ROUND)
		for poly in polys:
			if poly.size() < 3:
				continue
			var pg := Polygon2D.new()
			pg.polygon = poly
			pg.color = Color(depth, 0.0, 0.0, 1.0)
			pg.material = mat
			depth_layers.add_child(pg)


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _ensure_clockwise(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var signed_area2: float = 0.0
	var count := pts.size()
	for i in range(count):
		var a := pts[i]
		var b := pts[(i + 1) % count]
		signed_area2 += a.x * b.y - b.x * a.y
	if signed_area2 >= 0.0:
		return pts
	var rev := PackedVector2Array()
	rev.resize(count)
	for i in range(count):
		rev[i] = pts[count - 1 - i]
	return rev


func _subdivide_catmull_rom(pts: PackedVector2Array, seg_len: float) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	for i in range(n):
		var p0 := pts[(i - 1 + n) % n]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n]
		var edge_len := p1.distance_to(p2)
		var steps := clampi(int(ceilf(edge_len / seg_len)), 1, 120)
		for s in range(steps):
			var t := float(s) / float(steps)
			out.append(_catmull_rom(p0, p1, p2, p3, t))
	return out


func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


## Normalne zewnetrzne (kontur zgodny z ruchem wskazowek zegara na ekranie, y w dol).
func _compute_normals(pts: PackedVector2Array, window: int) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i in range(n):
		var t := pts[(i + window) % n] - pts[((i - window) % n + n) % n]
		out[i] = Vector2(t.y, -t.x).normalized() if t.length_squared() > 0.0001 else Vector2.UP
	return out


func _displace(pts: PackedVector2Array, normals: PackedVector2Array, rseed: int, fine: bool) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	out.resize(n)

	var coarse := FastNoiseLite.new()
	coarse.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	coarse.seed = rseed
	coarse.frequency = 0.028

	var teeth := FastNoiseLite.new()
	teeth.noise_type = FastNoiseLite.TYPE_SIMPLEX
	teeth.seed = rseed + 7
	teeth.frequency = 0.13

	var origin := global_position
	for i in range(n):
		var nrm := normals[i]
		var w := origin + pts[i]
		var is_top := nrm.y < -0.35
		var amp := noise_amplitude * (0.42 if is_top else 1.0)
		var d := coarse.get_noise_2d(w.x, w.y) * amp
		if fine and edge_roughness > 0.01:
			# grzebieniowy (ridged) szum daje ostre zeby kierowane na zewnatrz
			var v := teeth.get_noise_2d(w.x, w.y)
			var peak := maxf(0.0, 1.0 - absf(v) * 2.2)
			peak *= peak
			var rough := edge_roughness * (0.45 if is_top else 1.0)
			d += rough * (peak * 0.9 - 0.3)
		out[i] = pts[i] + nrm * d
	return out


func _smooth_loop(pts: PackedVector2Array, passes: int) -> PackedVector2Array:
	var res := pts
	var n := res.size()
	if n < 3:
		return res
	for _p in range(passes):
		var next_pts := PackedVector2Array()
		next_pts.resize(n)
		for i in range(n):
			var prev := res[(i - 1 + n) % n]
			var curr := res[i]
			var nxt := res[(i + 1) % n]
			next_pts[i] = prev * 0.25 + curr * 0.5 + nxt * 0.25
		res = next_pts
	return res


# --------------------------------------------------------------------------------------
# Detale krawedzi
# --------------------------------------------------------------------------------------

func _hc(h: String) -> Color:
	return Color.html(h)


func _leaf_palette() -> Array:
	match material_type:
		0:
			return [_hc("6D9142"), _hc("4A6B34"), _hc("8AAE55"), _hc("4A6B34"), _hc("2E4728")]
		2:
			return [_hc("2E4728"), _hc("3F3024"), _hc("4A6B34"), _hc("2E4728"), _hc("524B3E")]
		3:
			return [_hc("1F3326"), _hc("2E4728"), _hc("2B3A2F"), _hc("3A5A4A"), _hc("2E4728")]
		_:
			return [_hc("4A6B34"), _hc("2E4728"), _hc("3A5A2C"), _hc("6D9142"), _hc("2E4728")]


func _pick(rng: RandomNumberGenerator, arr: Array) -> Color:
	return arr[rng.randi() % arr.size()]


func _rebuild_edge_details(pts: PackedVector2Array, rseed: int) -> void:
	if edge_details == null:
		return
	_clear_children(edge_details)
	edge_details.modulate = foliage_tint
	if not add_edge_foliage or pts.size() < 12 or foliage_density <= 0.01:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = rseed * 977 + 4242

	var n := pts.size()
	var nrms := _compute_normals(pts, 5)
	var batches := {}
	var leaf_pal := _leaf_palette()
	var stem_pal: Array = [_hc("6B6A3E"), _hc("4A6B34"), _hc("524B3E"), _hc("3F3024")]
	var grain_pal: Array = [_hc("524B3E"), _hc("3F3024"), _hc("1C1812"), _hc("2E4728")]
	var rhiz_pal: Array = [_hc("5A4630"), _hc("3F3024"), _hc("2E2418"), _hc("524B3E")]
	var algae_pal: Array = [_hc("3C6B4A"), _hc("2E4728"), _hc("4A6B34")]
	var dew := _hc("BCEEF2")
	var dens := maxf(0.1, foliage_density)

	var accum := 0.0
	var next_top := 0.0
	var next_wall := 0.0
	var next_ceil := 0.0

	for i in range(n):
		var p := pts[i]
		var nrm := nrms[i]
		accum += p.distance_to(pts[(i + 1) % n])

		if nrm.y < -0.3:
			if accum >= next_top:
				next_top = accum + rng.randf_range(2.4, 4.6) / dens
				var count := rng.randi_range(1, 3)
				for _k in range(count):
					_spawn_phylloid(batches, p + Vector2(rng.randf_range(-1.5, 1.5), 0.0), nrm, rng, leaf_pal)
		elif nrm.y > 0.4:
			if accum >= next_ceil:
				next_ceil = accum + rng.randf_range(5.0, 11.0) / dens
				_spawn_rhizoid(batches, p, nrm, rng, rhiz_pal, algae_pal, dew)
		else:
			if accum >= next_wall:
				next_wall = accum + rng.randf_range(4.0, 8.0) / dens
				_spawn_wall_detail(batches, p, nrm, rng, stem_pal, grain_pal)

	for key in batches:
		var b: Dictionary = batches[key]
		var poly := Polygon2D.new()
		poly.polygon = b["pts"]
		poly.polygons = b["polys"]
		poly.color = b["color"]
		poly.antialiased = false
		edge_details.add_child(poly)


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


func _spawn_phylloid(batches: Dictionary, pos: Vector2, nrm: Vector2, rng: RandomNumberGenerator, pal: Array) -> void:
	var dir := (nrm + Vector2(0.0, -0.35)).normalized().rotated(rng.randf_range(-0.95, 0.95))
	var perp := Vector2(-dir.y, dir.x)
	var length := rng.randf_range(3.0, 6.0)
	var w := rng.randf_range(0.8, 1.6)
	var base := pos - nrm * 0.8
	var bend := perp * rng.randf_range(-1.0, 1.0)
	var tip := base + dir * length + bend
	var shape := PackedVector2Array([
		base - perp * w,
		base + dir * length * 0.45 - perp * w * 1.15 + bend * 0.4,
		tip,
		base + dir * length * 0.55 + perp * w * 1.15 + bend * 0.4,
		base + perp * w,
	])
	_add_shape(batches, _pick(rng, pal), shape)


func _spawn_wall_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator, stem_pal: Array, grain_pal: Array) -> void:
	var tangent := Vector2(-nrm.y, nrm.x)
	var roll := rng.randf()
	if roll < 0.42:
		# postrzepiony czubek lodygi
		var dir := (nrm + Vector2(0.0, 0.3)).normalized().rotated(rng.randf_range(-0.5, 0.5))
		var perp := Vector2(-dir.y, dir.x)
		var length := rng.randf_range(2.0, 5.0)
		var w := rng.randf_range(0.6, 1.2)
		var base := p - nrm * 0.8
		_add_shape(batches, _pick(rng, stem_pal), PackedVector2Array([
			base - perp * w, base + dir * length, base + perp * w,
		]))
	elif roll < 0.72:
		# ziarno detrytusu tuz pod powierzchnia
		var g := p - nrm * rng.randf_range(0.5, 2.5) + tangent * rng.randf_range(-2.0, 2.0)
		var gx := floorf(g.x)
		var gy := floorf(g.y)
		var gw := 1.0 + float(rng.randi_range(0, 1))
		_add_shape(batches, _pick(rng, grain_pal), PackedVector2Array([
			Vector2(gx, gy), Vector2(gx + gw, gy), Vector2(gx + gw, gy + 1.0), Vector2(gx, gy + 1.0),
		]))
	else:
		# nawis 2-4 px
		var len_o := rng.randf_range(2.0, 4.0)
		var base := p - nrm * 1.0
		_add_shape(batches, _pick(rng, grain_pal), PackedVector2Array([
			base - tangent * 1.8, base + nrm * len_o + Vector2(0.0, 1.0), base + tangent * 1.8,
		]))


func _spawn_rhizoid(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator, rhiz_pal: Array, algae_pal: Array, dew: Color) -> void:
	var is_algae := rng.randf() < 0.28
	var length := rng.randf_range(4.0, 18.0)
	if is_algae:
		length = rng.randf_range(3.0, 9.0)
	var phase := rng.randf() * TAU
	var sway := rng.randf_range(0.8, 2.6)
	var down := Vector2(nrm.x * 0.5, 1.0).normalized()
	var line := Line2D.new()
	var lp := PackedVector2Array()
	var steps := 4
	for k in range(steps + 1):
		var t := float(k) / float(steps)
		lp.append(p - nrm * 0.5 + down * (length * t) + Vector2(sin(phase + t * 4.2) * sway * t, 0.0))
	line.points = lp
	line.width = 1.0
	line.antialiased = false
	line.default_color = _pick(rng, algae_pal if is_algae else rhiz_pal)
	edge_details.add_child(line)
	if rng.randf() < 0.14:
		var tip := lp[lp.size() - 1]
		var tx := floorf(tip.x)
		var ty := floorf(tip.y) + 1.0
		_add_shape(batches, dew, PackedVector2Array([
			Vector2(tx, ty), Vector2(tx + 1.0, ty), Vector2(tx + 1.0, ty + 1.0), Vector2(tx, ty + 1.0),
		]))
