@tool
class_name WaterZone
extends Area2D

@export var zone_size: Vector2 = Vector2(96, 48):
	set(value):
		zone_size = value
		if is_node_ready():
			_rebuild_geometry()

@export var control_points: PackedVector2Array = PackedVector2Array():
	set(value):
		control_points = value
		if is_node_ready():
			_rebuild_geometry()

@export var seed_offset: int = 0:
	set(value):
		seed_offset = value
		if is_node_ready():
			_rebuild_geometry()

@export var fill_color: Color = Color(0.247, 0.592, 0.651, 0.62): # #3F97A6
	set(value):
		fill_color = value
		_sync_shader_params()

@export var deep_color: Color = Color(0.122, 0.357, 0.420, 0.72): # #1F5B6B
	set(value):
		deep_color = value
		_sync_shader_params()

@export var meniscus_color: Color = Color(0.780, 0.969, 0.980, 0.95): # #C7F7FA
	set(value):
		meniscus_color = value
		if is_node_ready():
			_rebuild_meniscus(_active_polygon)

var _active_polygon := PackedVector2Array()

@onready var _collision_polygon: CollisionPolygon2D = $CollisionPolygon2D
@onready var _water_visual: Polygon2D = $WaterVisual
@onready var _meniscus_container: Node2D = $MeniscusContainer
@onready var _water_glow: PointLight2D = get_node_or_null("WaterGlow")


func _ready() -> void:
	_rebuild_geometry()
	_sync_shader_params()


func _rebuild_geometry() -> void:
	if not is_node_ready() or _collision_polygon == null or _water_visual == null:
		return

	var base_pts := control_points
	if base_pts.size() < 3:
		base_pts = _generate_organic_oval(zone_size)

	base_pts = _ensure_clockwise(base_pts)
	var smoothed := _subdivide_catmull_rom(base_pts, 6.0)
	smoothed = _apply_subtle_wobble(smoothed)

	if Geometry2D.triangulate_polygon(smoothed).is_empty():
		smoothed = base_pts

	_active_polygon = smoothed
	_collision_polygon.polygon = smoothed
	_water_visual.polygon = smoothed

	# Compute bounds for WaterGlow scaling
	var min_p := smoothed[0]
	var max_p := smoothed[0]
	for p in smoothed:
		min_p = min_p.min(p)
		max_p = max_p.max(p)
	var span := max_p - min_p
	var center := (min_p + max_p) * 0.5
	if _water_glow != null:
		_water_glow.position = center
		_water_glow.texture_scale = maxf(0.85, maxf(span.x, span.y) / 60.0)

	_rebuild_meniscus(smoothed)
	_sync_shader_params()


func _sync_shader_params() -> void:
	if _water_visual == null:
		return
	var mat := _water_visual.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter(&"shallow_color", fill_color)
	mat.set_shader_parameter(&"deep_color", deep_color)


func _generate_organic_oval(sz: Vector2) -> PackedVector2Array:
	var rx := maxf(10.0, sz.x * 0.5)
	var ry := maxf(8.0, sz.y * 0.5)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed_offset) * 313 + 91
	var pts := PackedVector2Array()
	var count := 12
	for i in range(count):
		var ang := (float(i) / float(count)) * TAU
		var r_mod := 1.0 + 0.10 * sin(ang * 2.0 + rng.randf() * 0.8) + 0.06 * cos(ang * 3.0)
		pts.append(Vector2(cos(ang) * rx * r_mod, sin(ang) * ry * r_mod))
	return pts


func _ensure_clockwise(pts: PackedVector2Array) -> PackedVector2Array:
	if pts.size() < 3:
		return pts
	var area2 := 0.0
	var n := pts.size()
	for i in range(n):
		var a := pts[i]
		var b := pts[(i + 1) % n]
		area2 += a.x * b.y - b.x * a.y
	if area2 >= 0.0:
		return pts
	var rev := PackedVector2Array()
	rev.resize(n)
	for i in range(n):
		rev[i] = pts[n - 1 - i]
	return rev


func _subdivide_catmull_rom(pts: PackedVector2Array, seg_len: float) -> PackedVector2Array:
	var n := pts.size()
	var out := PackedVector2Array()
	for i in range(n):
		var p0 := pts[(i - 1 + n) % n]
		var p1 := pts[i]
		var p2 := pts[(i + 1) % n]
		var p3 := pts[(i + 2) % n]
		var steps := clampi(int(ceilf(p1.distance_to(p2) / seg_len)), 1, 20)
		for s in range(steps):
			var t := float(s) / float(steps)
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * (
				(2.0 * p1)
				+ (-p0 + p2) * t
				+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
				+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
			))
	return out


func _apply_subtle_wobble(pts: PackedVector2Array) -> PackedVector2Array:
	var n := pts.size()
	if n < 4:
		return pts
	var out := PackedVector2Array()
	out.resize(n)
	for i in range(n):
		var prev := pts[(i - 1 + n) % n]
		var curr := pts[i]
		var nxt := pts[(i + 1) % n]
		var t := nxt - prev
		var nrm := Vector2(t.y, -t.x).normalized() if t.length_squared() > 0.0001 else Vector2.UP
		var w := sin(float(i) * 0.85 + float(seed_offset) * 1.7) * 1.2
		out[i] = curr + nrm * w
	return out


func _rebuild_meniscus(pts: PackedVector2Array) -> void:
	if _meniscus_container == null:
		return
	for ch in _meniscus_container.get_children():
		ch.queue_free()
	if pts.size() < 4:
		return

	var n := pts.size()
	var upper_run := PackedVector2Array()
	var lower_run := PackedVector2Array()

	for i in range(n + 1):
		var idx := i % n
		var prev := pts[(idx - 1 + n) % n]
		var curr := pts[idx]
		var nxt := pts[(idx + 1) % n]
		var t := nxt - prev
		var nrm := Vector2(t.y, -t.x).normalized() if t.length_squared() > 0.0001 else Vector2.UP

		if nrm.y < 0.30:
			upper_run.append(curr - nrm * 0.5)
		elif upper_run.size() >= 2:
			_add_meniscus_line(upper_run, meniscus_color, 1.5, 2)
			_add_meniscus_line(upper_run, Color(0.557, 0.878, 0.910, 0.45), 3.0, 1)
			upper_run = PackedVector2Array()
		else:
			upper_run = PackedVector2Array()

		if nrm.y >= 0.30:
			lower_run.append(curr - nrm * 0.4)
		elif lower_run.size() >= 2:
			_add_meniscus_line(lower_run, Color(0.071, 0.208, 0.251, 0.82), 1.5, 1)
			lower_run = PackedVector2Array()
		else:
			lower_run = PackedVector2Array()

	if upper_run.size() >= 2:
		_add_meniscus_line(upper_run, meniscus_color, 1.5, 2)
		_add_meniscus_line(upper_run, Color(0.557, 0.878, 0.910, 0.45), 3.0, 1)
	if lower_run.size() >= 2:
		_add_meniscus_line(lower_run, Color(0.071, 0.208, 0.251, 0.82), 1.5, 1)


func _add_meniscus_line(pts: PackedVector2Array, col: Color, w: float, z_off: int) -> void:
	var line := Line2D.new()
	line.points = pts
	line.default_color = col
	line.width = w
	line.antialiased = false
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.z_index = z_off
	_meniscus_container.add_child(line)
