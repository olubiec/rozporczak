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

@export var meniscus_color: Color = Color(0.737, 0.933, 0.949, 0.95): # #BCEEF2
	set(value):
		meniscus_color = value
		if is_node_ready():
			_rebuild_meniscus(_active_polygon)

@export var flow_velocity: Vector2 = Vector2.ZERO:
	set(value):
		flow_velocity = value
		_sync_shader_params()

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
	mat.set_shader_parameter(&"flow_dir", flow_velocity)


func get_surface_y_at(world_x: float) -> float:
	if _active_polygon.size() < 3:
		return global_position.y - zone_size.y * 0.5
	var n := _active_polygon.size()
	var best_y := INF
	var min_poly_y := INF
	for i in range(n):
		var a := to_global(_active_polygon[i])
		var b := to_global(_active_polygon[(i + 1) % n])
		min_poly_y = minf(min_poly_y, a.y)
		var seg := b - a
		if seg.length_squared() < 0.0001:
			continue
		var nrm := Vector2(seg.y, -seg.x).normalized()
		if nrm.y >= -0.45:
			continue
		var min_x := minf(a.x, b.x)
		var max_x := maxf(a.x, b.x)
		if world_x >= min_x - 0.5 and world_x <= max_x + 0.5:
			var t := clampf((world_x - a.x) / (b.x - a.x), 0.0, 1.0) if absf(b.x - a.x) > 0.001 else 0.5
			var y_at := lerpf(a.y, b.y, t)
			best_y = minf(best_y, y_at)
	return best_y if best_y < INF else min_poly_y


func get_surface_point_nearest(world_x: float) -> Vector2:
	if _active_polygon.size() < 3:
		return Vector2(world_x, global_position.y - zone_size.y * 0.5)
	var n := _active_polygon.size()
	var best_hit_y := INF
	var has_hit := false
	var nearest_pt := Vector2(world_x, global_position.y - zone_size.y * 0.5)
	var nearest_dx := INF
	for i in range(n):
		var a := to_global(_active_polygon[i])
		var b := to_global(_active_polygon[(i + 1) % n])
		var seg := b - a
		if seg.length_squared() < 0.0001:
			continue
		var nrm := Vector2(seg.y, -seg.x).normalized()
		if nrm.y >= -0.45:
			continue
		var min_x := minf(a.x, b.x)
		var max_x := maxf(a.x, b.x)
		if world_x >= min_x - 0.5 and world_x <= max_x + 0.5:
			var t := clampf((world_x - a.x) / (b.x - a.x), 0.0, 1.0) if absf(b.x - a.x) > 0.001 else 0.5
			var y_at := lerpf(a.y, b.y, t)
			if y_at < best_hit_y:
				best_hit_y = y_at
				has_hit = true
		var da := absf(a.x - world_x)
		if da < nearest_dx or (is_equal_approx(da, nearest_dx) and a.y < nearest_pt.y):
			nearest_dx = da
			nearest_pt = a
		var db := absf(b.x - world_x)
		if db < nearest_dx or (is_equal_approx(db, nearest_dx) and b.y < nearest_pt.y):
			nearest_dx = db
			nearest_pt = b
	if has_hit:
		return Vector2(world_x, best_hit_y)
	return nearest_pt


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
		# Leave upper free water-air surface completely smooth (no random bumps)
		if nrm.y < -0.45:
			out[i] = curr
			continue
		var w := sin(float(i) * 0.85 + float(seed_offset) * 1.7) * 1.2
		out[i] = curr + nrm * w
	return out


func _rebuild_meniscus(pts: PackedVector2Array) -> void:
	if _meniscus_container == null:
		return
	for ch in _meniscus_container.get_children():
		_meniscus_container.remove_child(ch)
		ch.queue_free()
	if pts.size() < 4:
		return

	var n := pts.size()
	# Klasyfikacja per krawedz: gora (wolna powierzchnia woda-powietrze, tylko krawedzie skierowane w gore),
	# sciana (zmoczona krawedz), dol. Brak zawijania na pionowe sciany.
	var edge_kind := PackedInt32Array()
	edge_kind.resize(n)
	var edge_normals := PackedVector2Array()
	edge_normals.resize(n)
	for i in range(n):
		var a := pts[i]
		var b := pts[(i + 1) % n]
		var seg := b - a
		var nrm := Vector2(seg.y, -seg.x).normalized() if seg.length_squared() > 0.0001 else Vector2.UP
		edge_normals[i] = nrm
		if nrm.y < -0.55 and absf(seg.x) >= absf(seg.y) * 0.65:
			edge_kind[i] = 0
		elif nrm.y > 0.55:
			edge_kind[i] = 2
		else:
			edge_kind[i] = 1

	var start := 0
	for i in range(n):
		if edge_kind[i] != edge_kind[(i - 1 + n) % n]:
			start = i
			break

	var run := PackedVector2Array()
	var run_kind := edge_kind[start]
	for step in range(n):
		var idx := (start + step) % n
		var k := edge_kind[idx]
		var nrm := edge_normals[idx]
		var p_a := pts[idx] - nrm * 0.35
		var p_b := pts[(idx + 1) % n] - nrm * 0.35
		if k != run_kind:
			_emit_meniscus_run(run, run_kind)
			run = PackedVector2Array()
			run_kind = k
		if run.is_empty():
			run.append(p_a)
		run.append(p_b)
	_emit_meniscus_run(run, run_kind)


func _emit_meniscus_run(run: PackedVector2Array, run_kind: int) -> void:
	if run.size() < 2:
		return
	if run_kind == 0:
		_add_meniscus_line(run, meniscus_color, 1.0, 2)
	elif run_kind == 1:
		# Zmoczona sciana: ciemna, wchlonieta krawedz zamiast bialej ramki
		_add_meniscus_line(run, Color(0.043, 0.137, 0.173, 0.85), 2.0, 1)
	else:
		_add_meniscus_line(run, Color(0.043, 0.137, 0.173, 0.9), 2.0, 1)


func _add_meniscus_line(pts: PackedVector2Array, col: Color, w: float, _z_off: int) -> void:
	var line := Line2D.new()
	line.points = pts
	line.default_color = col
	line.width = w
	line.antialiased = false
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.z_index = 0
	_meniscus_container.add_child(line)
