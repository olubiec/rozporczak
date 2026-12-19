class_name SurfaceTensionFilm
extends Node2D
## Draws the capillary water film:
##  - When partially protruding from water: a meniscus collar rising from water_surface_y
##    up onto the emerging torso + a crisp 1 px dorsal sheen arc.
##  - When pulling clear of water: a waist-pinched stretching capillary bridge between
##    the water surface anchor and the emerging rear before snap.

const FILL_COLOR := Color(0.247, 0.592, 0.651, 0.58) # #3F97A6
const EDGE_COLOR := Color(0.737, 0.933, 0.949, 0.92) # #BCEEF2

var active: bool = false
var anchor_world: Vector2 = Vector2.ZERO
var body_world: Vector2 = Vector2.ZERO
var tension: float = 0.0
var facing_left: bool = false
var is_stretching_exit: bool = false


func _ready() -> void:
	top_level = true
	z_index = 2
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func update_film(is_active: bool, anchor: Vector2, body_pos: Vector2, t: float, is_left: bool, stretching_exit: bool = true) -> void:
	active = is_active
	anchor_world = anchor
	body_world = body_pos
	tension = clampf(t, 0.0, 1.0)
	facing_left = is_left
	is_stretching_exit = stretching_exit
	visible = active and tension > 0.005
	if visible:
		global_position = Vector2.ZERO
		queue_redraw()


func _draw() -> void:
	if not active or tension <= 0.005:
		return

	if not is_stretching_exit:
		_draw_partial_emergence_film()
		return

	var rear_off := Vector2(4.0 if facing_left else -4.0, -4.0)
	var p_body := body_world + rear_off
	var p_water := anchor_world
	var diff := p_body - p_water
	var dist := diff.length()
	if dist < 1.5:
		diff = Vector2(0.0, -4.0)
		p_body = p_water + diff
		dist = 4.0

	var dir := diff / dist
	var perp := Vector2(-dir.y, dir.x)

	# Capillary bridge half-widths: wider at water surface, pinched waist in center
	var base_hw := lerpf(6.5, 3.8, tension)
	var body_hw := lerpf(4.5, 2.2, tension)
	var waist_hw := lerpf(3.4, 0.75, tension)

	var segs := 6
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	left_edge.resize(segs + 1)
	right_edge.resize(segs + 1)

	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var center := p_water.lerp(p_body, u)
		var linear_hw := lerpf(base_hw, body_hw, u)
		var pinch := sin(u * PI)
		var hw := lerpf(linear_hw, waist_hw, pinch * 0.85)
		left_edge[i] = center - perp * hw
		right_edge[i] = center + perp * hw

	var poly := PackedVector2Array()
	for i in range(segs + 1):
		poly.append(left_edge[i])
	for i in range(segs, -1, -1):
		poly.append(right_edge[i])

	var fill_col := FILL_COLOR
	fill_col.a = FILL_COLOR.a * (1.0 - tension * 0.22)
	if poly.size() >= 3:
		draw_colored_polygon(poly, fill_col)

	var edge_col := EDGE_COLOR
	edge_col.a = EDGE_COLOR.a * (1.0 - tension * 0.15)
	draw_polyline(left_edge, edge_col, 1.0, false)
	draw_polyline(right_edge, edge_col, 1.0, false)

	# Thin 1 px film arc hugging the emerging torso
	var torso_center := body_world + Vector2(0.0, -5.0)
	var wrap_pts := PackedVector2Array()
	var wrap_col := EDGE_COLOR
	wrap_col.a = 0.72 * (1.0 - tension * 0.28)
	for i in range(7):
		var a := lerpf(PI * 1.15, PI * 1.85, float(i) / 6.0)
		wrap_pts.append(torso_center + Vector2(cos(a) * 6.5, sin(a) * 4.2))
	draw_polyline(wrap_pts, wrap_col, 1.0, false)


func _draw_partial_emergence_film() -> void:
	# Meniscus film hugging the protruding part of the tardigrade above water_surface_y
	var surf_y := anchor_world.y
	var cx := body_world.x
	var top_y := minf(surf_y - 1.5, body_world.y - 10.5)
	var base_hw := lerpf(8.5, 6.0, tension)
	var top_hw := lerpf(5.5, 3.8, tension)

	var segs := 5
	var left_edge := PackedVector2Array()
	var right_edge := PackedVector2Array()
	left_edge.resize(segs + 1)
	right_edge.resize(segs + 1)
	for i in range(segs + 1):
		var u := float(i) / float(segs)
		var y := lerpf(surf_y + 1.0, top_y, u)
		# Concave inward curve as surface tension clings up the sides of the body
		var curve := 1.0 - pow(1.0 - u, 1.8)
		var hw := lerpf(base_hw, top_hw, curve)
		left_edge[i] = Vector2(cx - hw, y)
		right_edge[i] = Vector2(cx + hw, y)

	var poly := PackedVector2Array()
	for i in range(segs + 1):
		poly.append(left_edge[i])
	# Gentle dome over protruding back
	poly.append(Vector2(cx, top_y - 1.5))
	for i in range(segs, -1, -1):
		poly.append(right_edge[i])

	var fill_col := FILL_COLOR
	fill_col.a = 0.42 + 0.14 * tension
	if poly.size() >= 3:
		draw_colored_polygon(poly, fill_col)

	var edge_col := EDGE_COLOR
	edge_col.a = 0.85
	var outline := PackedVector2Array()
	for p in left_edge:
		outline.append(p)
	outline.append(Vector2(cx, top_y - 1.5))
	for i in range(segs, -1, -1):
		outline.append(right_edge[i])
	draw_polyline(outline, edge_col, 1.0, false)
