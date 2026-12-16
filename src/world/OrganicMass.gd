@tool
class_name OrganicMass
extends StaticBody2D

const MOSS_DARK := Color(0.114, 0.239, 0.149, 1.0)    # #1D3D26
const MOSS_DEEP := Color(0.176, 0.349, 0.208, 1.0)    # #2D5935
const MOSS_MID := Color(0.306, 0.541, 0.282, 1.0)     # #4E8A48
const MOSS_LIGHT := Color(0.518, 0.741, 0.345, 1.0)   # #84BD58
const CEILING_SHADOW := Color(0.055, 0.086, 0.067, 1.0)
const ROOT_DARK := Color(0.180, 0.141, 0.110, 1.0)    # #2E241C
const ROOT_WARM := Color(0.247, 0.188, 0.141, 1.0)    # #3F3024
const ROOT_MOSSY := Color(0.122, 0.169, 0.129, 1.0)   # #1F2B21
const SIDE_EARTH := Color(0.141, 0.110, 0.086, 1.0)   # #241C16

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
			_sync_shader_tint()

@export var foliage_tint: Color = Color(1.0, 1.0, 1.0, 1.0):
	set(value):
		foliage_tint = value
		if is_node_ready() and edge_details != null:
			edge_details.modulate = foliage_tint

@onready var body_polygon: Polygon2D = $BodyPolygon
@onready var collision_polygon: CollisionPolygon2D = $CollisionPolygon2D
@onready var edge_details: Node2D = $EdgeDetails


func _ready() -> void:
	rebuild()


func rebuild() -> void:
	if not is_node_ready() or body_polygon == null or collision_polygon == null:
		return

	var base_pts := _ensure_clockwise(control_points)
	if base_pts.size() < 3:
		return

	var curved_pts := _subdivide_catmull_rom(base_pts, maxf(4.0, segment_length))
	var organic_pts := _apply_organic_noise(curved_pts)
	organic_pts = _smooth_loop(organic_pts, 1)

	if Geometry2D.triangulate_polygon(organic_pts).is_empty():
		organic_pts = _smooth_loop(curved_pts, 1)
		if Geometry2D.triangulate_polygon(organic_pts).is_empty():
			organic_pts = base_pts

	body_polygon.polygon = organic_pts
	_sync_shader_tint()

	if enable_collision:
		collision_layer = 1
		collision_polygon.disabled = false
		collision_polygon.polygon = organic_pts
	else:
		collision_layer = 0
		collision_polygon.disabled = true
		collision_polygon.polygon = PackedVector2Array()

	_rebuild_edge_details(organic_pts)


func _sync_shader_tint() -> void:
	if body_polygon == null:
		return
	var mat := body_polygon.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"tint_color", mass_tint)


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
		var steps := clampi(int(ceilf(edge_len / seg_len)), 1, 24)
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


func _apply_organic_noise(pts: PackedVector2Array) -> PackedVector2Array:
	if noise_amplitude <= 0.01 or pts.size() < 3:
		return pts
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = seed_offset * 131 + 101
	noise.frequency = 0.028

	var n := pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	for i in range(n):
		var prev := pts[(i - 1 + n) % n]
		var curr := pts[i]
		var next := pts[(i + 1) % n]
		var tangent := (next - prev)
		if tangent.length_squared() < 0.0001:
			out[i] = curr
			continue
		var outward := Vector2(tangent.y, -tangent.x).normalized()
		# Keep walkable top slopes gently undulating so character never snags
		var amp := noise_amplitude * (0.42 if outward.y < -0.35 else 1.0)
		var sample := noise.get_noise_2d(curr.x + float(seed_offset) * 19.0, curr.y - float(seed_offset) * 13.0)
		out[i] = curr + outward * (sample * amp)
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
			next_pts[i] = prev * 0.2 + curr * 0.6 + nxt * 0.2
		res = next_pts
	return res


func _rebuild_edge_details(pts: PackedVector2Array) -> void:
	if edge_details == null:
		return
	for child in edge_details.get_children():
		child.queue_free()

	edge_details.modulate = foliage_tint
	if not add_edge_foliage or pts.size() < 4:
		return

	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_offset) * 977 + 4242

	var n := pts.size()
	var normals: Array[Vector2] = []
	normals.resize(n)
	for i in range(n):
		var prev := pts[(i - 1 + n) % n]
		var nxt := pts[(i + 1) % n]
		var t := nxt - prev
		normals[i] = Vector2(t.y, -t.x).normalized() if t.length_squared() > 0.0001 else Vector2.UP

	# 1. Classify vertices and collect contiguous runs for top moss, ceiling shadow, and rough walls
	var top_run := PackedVector2Array()
	var bottom_run := PackedVector2Array()
	var side_run := PackedVector2Array()

	for i in range(n + 1):
		var idx := i % n
		var p := pts[idx]
		var nrm := normals[idx]
		var is_top := nrm.y < -0.55
		var is_bottom := nrm.y > 0.35
		var is_side := (not is_top) and (not is_bottom)

		if is_top:
			top_run.append(p + nrm * 0.5)
		elif top_run.size() >= 3 and _polyline_length(top_run) >= 12.0:
			_spawn_moss_carpet_run(top_run, rng)
			top_run = PackedVector2Array()
		else:
			top_run = PackedVector2Array()

		if is_bottom:
			bottom_run.append(p + nrm * 0.4)
		elif bottom_run.size() >= 2:
			_spawn_ceiling_run(bottom_run)
			bottom_run = PackedVector2Array()
		else:
			bottom_run = PackedVector2Array()

		if is_side:
			side_run.append(p)
		elif side_run.size() >= 2:
			_spawn_side_run(side_run)
			side_run = PackedVector2Array()
		else:
			side_run = PackedVector2Array()

	# Wrap-around flush
	if top_run.size() >= 3 and _polyline_length(top_run) >= 12.0:
		_spawn_moss_carpet_run(top_run, rng)
	if bottom_run.size() >= 2:
		_spawn_ceiling_run(bottom_run)
	if side_run.size() >= 2:
		_spawn_side_run(side_run)

	# 2. Scattered irregular tufts, blades, and dangling rhizoids along perimeter
	var accum_dist: float = 0.0
	var next_tuft_at: float = rng.randf_range(6.0, 12.0)
	var next_root_at: float = rng.randf_range(10.0, 20.0)
	var next_side_root_at: float = rng.randf_range(16.0, 28.0)

	for i in range(n):
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var seg := a.distance_to(b)
		accum_dist += seg
		var nrm := normals[i]
		var mid := (a + b) * 0.5

		if nrm.y < -0.55 and accum_dist >= next_tuft_at:
			_spawn_moss_tuft(mid, nrm, rng)
			next_tuft_at = accum_dist + rng.randf_range(8.5, 16.0)
		elif nrm.y > 0.35 and accum_dist >= next_root_at:
			_spawn_dangling_rootlet(mid, rng)
			next_root_at = accum_dist + rng.randf_range(11.0, 24.0)
		elif absf(nrm.y) <= 0.35 and accum_dist >= next_side_root_at:
			_spawn_side_rootlet(mid, nrm, rng)
			next_side_root_at = accum_dist + rng.randf_range(18.0, 34.0)


func _make_line(points: PackedVector2Array, color: Color, width: float, z_off: int = 1) -> Line2D:
	var line := Line2D.new()
	line.points = points
	line.default_color = color
	line.width = width
	line.antialiased = false
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.z_index = z_off
	return line


func _spawn_moss_carpet_run(pts: PackedVector2Array, rng: RandomNumberGenerator) -> void:
	# Base dark moss cushion underglow
	edge_details.add_child(_make_line(pts, MOSS_DARK, 5.4, 1))

	# Uneven mid-green moss strip tucked tightly against the surface rim
	var mid_pts := PackedVector2Array()
	var hi_pts := PackedVector2Array()
	for p in pts:
		var wob := rng.randf_range(-0.9, 0.6)
		mid_pts.append(Vector2(p.x, p.y - 0.8 + wob * 0.6))
		hi_pts.append(Vector2(p.x, p.y - 1.5 + wob * 0.45))

	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.65))
	curve.add_point(Vector2(0.35, 1.05))
	curve.add_point(Vector2(0.7, 0.8))
	curve.add_point(Vector2(1.0, 0.65))

	var mid_line := _make_line(mid_pts, MOSS_MID if rng.randf() > 0.3 else MOSS_DEEP, 3.6, 2)
	mid_line.width_curve = curve
	edge_details.add_child(mid_line)

	var hi_line := _make_line(hi_pts, MOSS_LIGHT, 1.4, 3)
	edge_details.add_child(hi_line)


func _polyline_length(pts: PackedVector2Array) -> float:
	var total := 0.0
	for i in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total


func _spawn_ceiling_run(pts: PackedVector2Array) -> void:
	edge_details.add_child(_make_line(pts, CEILING_SHADOW, 3.4, 1))


func _spawn_side_run(pts: PackedVector2Array) -> void:
	edge_details.add_child(_make_line(pts, SIDE_EARTH, 2.4, 1))


func _spawn_moss_tuft(pos: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var blades := rng.randi_range(2, 4)
	for _b in range(blades):
		var base := pos + Vector2(rng.randf_range(-3.5, 3.5), rng.randf_range(-1.0, 0.5))
		var h := rng.randf_range(3.5, 8.5)
		var tilt := rng.randf_range(-3.0, 3.0)
		var tip := base + (nrm * 0.7 + Vector2(0, -0.3)).normalized() * h + Vector2(tilt, 0.0)
		var w := rng.randf_range(1.1, 2.1)
		var col := MOSS_LIGHT if rng.randf() > 0.55 else (MOSS_MID if rng.randf() > 0.35 else MOSS_DEEP)
		edge_details.add_child(_make_line(PackedVector2Array([base, tip]), col, w, 3))


func _spawn_dangling_rootlet(pos: Vector2, rng: RandomNumberGenerator) -> void:
	var length := rng.randf_range(7.0, 24.0)
	var mid_dx := rng.randf_range(-4.5, 4.5)
	var end_dx := mid_dx + rng.randf_range(-3.5, 3.5)
	var p0 := pos + Vector2(0, -1.0)
	var p1 := pos + Vector2(mid_dx, length * 0.52)
	var p2 := pos + Vector2(end_dx, length)
	var col := ROOT_WARM if rng.randf() > 0.5 else (ROOT_DARK if rng.randf() > 0.35 else ROOT_MOSSY)
	edge_details.add_child(_make_line(PackedVector2Array([p0, p1, p2]), col, rng.randf_range(1.0, 1.9), 2))
	if rng.randf() > 0.62 and length > 12.0:
		var fork_end := p1 + Vector2(rng.randf_range(-6.0, 6.0), rng.randf_range(4.0, 9.0))
		edge_details.add_child(_make_line(PackedVector2Array([p1, fork_end]), ROOT_DARK, 1.0, 2))


func _spawn_side_rootlet(pos: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var len_val := rng.randf_range(4.0, 10.0)
	var p0 := pos - nrm * 1.0
	var p1 := pos + nrm * len_val + Vector2(0.0, rng.randf_range(1.5, 5.0))
	edge_details.add_child(_make_line(PackedVector2Array([p0, p1]), ROOT_DARK, rng.randf_range(1.0, 1.6), 2))
