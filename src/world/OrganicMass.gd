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

# Paleta "Aura" detali krawedzi (ART_BIBLE §2b). Najjasniejsze tony tylko na powierzchniach do chodzenia.
const EDGE_PAL := {
	0: {"body": "2f6b3a", "lit": "4f9a45", "rim": "8ccb52", "refl": "c8ec7a", "shade": "1e4a2e"},
	1: {"body": "6b6a2a", "lit": "a8862e", "rim": "e0b85a", "refl": "f2d58a", "shade": "3e4a22"},
	2: {"body": "5a2a14", "lit": "8a3f1a", "rim": "c26a2e", "refl": "e08a48", "shade": "2e1a10"},
	3: {"body": "4a3022", "lit": "6b4a2e", "rim": "b9c4b4", "refl": "eaf2de", "shade": "2e2019"},
}
const C_RHIZOID := ["8a3f1a", "c26a2e", "5a2a14"]
const C_HYPHA := "dfe9d2"
const C_DEW := "2b8ca0"
const C_DEW_HI := "d6fbff"
const C_QUARTZ := ["7e8c86", "b9c4b4", "eaf2de", "4e5a55"]


func _pal(key: String) -> Color:
	return Color(EDGE_PAL.get(material_type, EDGE_PAL[1])[key])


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
	var dens := maxf(0.1, foliage_density)

	# 1) jasna krawedz po ktorej sie chodzi (zasada czytelnosci: tylko gorne powierzchnie)
	var rim_runs: Array = []
	var run := PackedVector2Array()
	for i in range(n + 1):
		var k := i % n
		if nrms[k].y < -0.45:
			run.append(pts[k] + nrms[k] * 0.5)
		elif run.size() > 0:
			rim_runs.append(run)
			run = PackedVector2Array()
	if run.size() > 0:
		rim_runs.append(run)
	for r in rim_runs:
		if r.size() < 3:
			continue
		var line := Line2D.new()
		line.points = r
		line.width = 1.0
		line.default_color = _pal("rim")
		line.antialiased = false
		edge_details.add_child(line)

	# 2) detale co kilka px wzdluz obrysu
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
				next_top = accum + rng.randf_range(5.0, 19.0) / dens
				_spawn_top_detail(batches, p, nrm, rng)
		elif nrm.y > 0.4:
			if accum >= next_ceil:
				next_ceil = accum + rng.randf_range(6.0, 13.0) / dens
				_spawn_ceiling_detail(batches, p, nrm, rng)
		else:
			if accum >= next_wall:
				next_wall = accum + rng.randf_range(9.0, 16.0) / dens
				_spawn_wall_detail(batches, p, nrm, rng)

	var keys := batches.keys()
	keys.sort_custom(func(a, b): return batches[a]["order"] < batches[b]["order"])
	for key in keys:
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


## Lancetowaty listek: blaszka + jasniejsza polowa od strony swiatla + zeberko.
func _leaf_blade(batches: Dictionary, root: Vector2, dir: Vector2, length: float, half_w: float, body: Color, lit: Color, rib: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var up_side := -perp if perp.y > 0.0 else perp
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var l := PackedVector2Array()
	for k in range(7):
		var t := float(k) / 6.0
		var w := half_w * sin(PI * pow(t, 0.7)) * (1.0 - t * 0.2)
		var c := root + dir * length * t
		a.append(c + up_side * w)
		b.append(c - up_side * w)
		l.append(c + up_side * w * 0.15)
	var full := a.duplicate()
	var rb := b.duplicate()
	rb.reverse()
	full.append_array(rb)
	_add_shape(batches, body, full)
	var half := a.duplicate()
	var rl := l.duplicate()
	rl.reverse()
	half.append_array(rl)
	_add_shape(batches, lit, half)
	if length > 12.0:
		var rib_poly := PackedVector2Array([root, root + dir * length * 0.75 + up_side * 0.4, root + dir * length * 0.75 - up_side * 0.6])
		_add_shape(batches, rib, rib_poly)


func _quartz(batches: Dictionary, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	var sides := rng.randi_range(5, 7)
	var rot := rng.randf() * TAU
	var body := PackedVector2Array()
	for k in range(sides):
		var a := rot + TAU * float(k) / float(sides)
		body.append(c + Vector2(cos(a), sin(a) * 0.8) * r * rng.randf_range(0.85, 1.1))
	_add_shape(batches, Color(C_QUARTZ[3]), body)
	var top := PackedVector2Array()
	for p in body:
		if p.y < c.y:
			top.append(p)
	if top.size() >= 2:
		top.append(c + Vector2(r * 0.2, r * 0.1))
		_add_shape(batches, Color(C_QUARTZ[0]), top)
		var hi := PackedVector2Array([top[0], top[1], c + Vector2(0, -r * 0.2)])
		_add_shape(batches, Color(C_QUARTZ[1]), hi)


func _spawn_top_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	match material_type:
		0:
			# zywe listki Korony: dachowkowo zachodza na siebie, pochylone w jedna strone (jak dywan mchu)
			var lean := 1.0 if sin(p.x * 0.013 + float(seed_offset)) > 0.0 else -1.0
			var count := 1 if rng.randf() < 0.7 else 2
			var d := Vector2.UP
			var length := 0.0
			for _c in range(count):
				if rng.randf() < 0.15:
					lean = -lean
				d = (nrm + Vector2(lean * rng.randf_range(0.3, 1.6), -0.2)).normalized()
				length = rng.randf_range(7.0, 21.0)
				var root := p - nrm * 2.0 + Vector2(rng.randf_range(-3.0, 3.0), 0.0)
				_leaf_blade(batches, root, d, length, length * rng.randf_range(0.22, 0.32), _pal("body"), _pal("lit"), _pal("rim"))
			if rng.randf() < 0.035:
				var tip := p - nrm * 2.0 + d * length
				_add_shape(batches, Color(C_DEW), _circle(tip + Vector2(0, 1.5), 2.4))
				_add_shape(batches, Color(C_DEW_HI), _circle(tip + Vector2(-0.8, 0.6), 0.8))
		1:
			# zolknace liscie Gestwiny: luzno opadaja na boki, wiekszosc lezy na powierzchni
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var d := Vector2(side, rng.randf_range(-0.45, -0.1)).normalized()
			var length := rng.randf_range(10.0, 17.0)
			_leaf_blade(batches, p - nrm * 1.5, d, length, length * 0.26, _pal("body"), _pal("lit"), _pal("shade"))
		2:
			# petelki ryzoidow wystajace z filcu
			_add_rhizoid(p, Vector2(0, -1).rotated(rng.randf_range(-1.2, 1.2)), rng.randf_range(4.0, 10.0), rng)
		_:
			# Podloze: ziarna kwarcu do polowy w torfie, czasem plaski martwy listek
			if rng.randf() < 0.55:
				_quartz(batches, p - nrm * rng.randf_range(0.5, 2.0), rng.randf_range(3.0, 7.0), rng)
			else:
				var d := Vector2(1, 0).rotated(rng.randf_range(-0.3, 0.3)) * (1.0 if rng.randf() < 0.5 else -1.0)
				_leaf_blade(batches, p - nrm * 1.0, d, rng.randf_range(10.0, 18.0), 2.2, _pal("body"), _pal("lit"), _pal("shade"))


func _spawn_wall_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	if material_type == 3:
		if rng.randf() < 0.5:
			_quartz(batches, p - nrm * 1.5, rng.randf_range(2.5, 5.0), rng)
		return
	if material_type == 2:
		_add_rhizoid(p, (nrm + Vector2(0, 0.6)).normalized(), rng.randf_range(5.0, 14.0), rng)
		return
	var d := (nrm + Vector2(0, -0.35)).normalized().rotated(rng.randf_range(-0.5, 0.5))
	var length := rng.randf_range(7.0, 14.0)
	_leaf_blade(batches, p - nrm * 1.5, d, length, length * 0.2, _pal("shade"), _pal("body"), _pal("shade"))


func _spawn_ceiling_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var roll := rng.randf()
	if material_type == 0 and roll < 0.55:
		# spody listkow zwisaja w tunel; na czubku czasem kropla
		var d := Vector2(0, 1).rotated(rng.randf_range(-0.7, 0.7))
		var length := rng.randf_range(6.0, 13.0)
		_leaf_blade(batches, p - nrm * 1.5, d, length, length * 0.2, _pal("shade"), _pal("body"), _pal("shade"))
		if rng.randf() < 0.18:
			var tip := p + d * length
			_add_shape(batches, Color(C_DEW), _circle(tip + Vector2(0, 1.5), 1.8))
			_add_shape(batches, Color(C_DEW_HI), _circle(tip + Vector2(-0.5, 1.0), 0.6))
		return
	if roll < 0.12:
		# biala strzepka grzybni: dluga, prosta nitka
		_add_thread(p, Vector2(0, 1).rotated(rng.randf_range(-0.5, 0.5)), rng.randf_range(10.0, 26.0), Color(C_HYPHA, 0.75), rng)
	else:
		_add_rhizoid(p, Vector2(nrm.x * 0.4, 1.0).normalized(), rng.randf_range(4.0, 16.0), rng)


func _add_rhizoid(p: Vector2, dir: Vector2, length: float, rng: RandomNumberGenerator) -> void:
	_add_thread(p, dir, length, Color(C_RHIZOID[rng.randi() % C_RHIZOID.size()]), rng)


func _add_thread(p: Vector2, dir: Vector2, length: float, col: Color, rng: RandomNumberGenerator) -> void:
	var line := Line2D.new()
	var lp := PackedVector2Array()
	var ph := rng.randf() * TAU
	var sway := rng.randf_range(0.6, 2.2)
	var perp := Vector2(-dir.y, dir.x)
	for k in range(5):
		var t := float(k) / 4.0
		lp.append(p + dir * length * t + perp * sin(ph + t * 4.2) * sway * t)
	line.points = lp
	line.width = 1.0
	line.antialiased = false
	line.default_color = col
	edge_details.add_child(line)


func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(8):
		var a := TAU * float(k) / 8.0
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out
