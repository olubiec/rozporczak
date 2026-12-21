class_name SurfaceTensionFilm
extends Node2D
## Draws the capillary water film draping completely over the emerging tardigrade:
##  - When partially protruding from water: a continuous meniscus dome curving smoothly
##    from the water surface on both sides up over the tardigrade's back, closed submerged
##    inside the water so it blends seamlessly with the pool underneath.
##  - When pulling clear of water: one continuous water skin anchored wide on the surface
##    with a submerged skirt, pinched into a concave liquid waist, flaring back over the back.

const FILL_COLOR := Color(0.247, 0.592, 0.651, 0.58) # #3F97A6
const EDGE_COLOR := Color(0.737, 0.933, 0.949, 0.95) # #BCEEF2

var active: bool = false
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
	var target_alpha := 0.0
	if active:
		target_alpha = 1.0 if is_stretching_exit else clampf(tension, 0.0, 1.0)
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
			var k := 1.0 - exp(-18.0 * delta)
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


func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var inv := 1.0 - t
	return p0 * (inv * inv) + p1 * (2.0 * inv * t) + p2 * (t * t)


func _draw() -> void:
	if _vis_alpha <= 0.01:
		return

	if not is_stretching_exit:
		_draw_partial_emergence_film()
		return

	_draw_stretching_exit_film()


func _draw_partial_emergence_film() -> void:
	var p_left_x := water_left_world.x if (water_left_world.is_finite() and water_left_world.y < 90000.0) else anchor_world.x - 14.0
	var p_right_x := water_right_world.x if (water_right_world.is_finite() and water_right_world.y < 90000.0) else anchor_world.x + 14.0
	var p_left := Vector2(clampf(p_left_x, body_world.x - 18.0, body_world.x - 9.0), _smooth_left_y + 0.5)
	var p_right := Vector2(clampf(p_right_x, body_world.x + 9.0, body_world.x + 18.0), _smooth_right_y + 0.5)

	var d_l_flank := body_world + Vector2(-11.0, -6.5).rotated(body_rotation)
	var d_l_shldr := body_world + Vector2(-7.5, -10.5).rotated(body_rotation)
	var d_crown := body_world + Vector2(0.0, -12.0).rotated(body_rotation)
	var d_r_shldr := body_world + Vector2(7.5, -10.5).rotated(body_rotation)
	var d_r_flank := body_world + Vector2(11.0, -6.5).rotated(body_rotation)

	var left_contact := Vector2(d_l_flank.x, minf(d_l_flank.y, p_left.y - 0.8))
	var right_contact := Vector2(d_r_flank.x, minf(d_r_flank.y, p_right.y - 0.8))

	# Clamp dorsal points so the film never dips below the water chord
	var span_x := maxf(1.0, p_right.x - p_left.x)
	var dorsal_pts: Array[Vector2] = [d_l_shldr, d_crown, d_r_shldr]
	for i in range(dorsal_pts.size()):
		var pt := dorsal_pts[i]
		var u := clampf((pt.x - p_left.x) / span_x, 0.0, 1.0)
		var chord_y := lerpf(p_left.y, p_right.y, u)
		dorsal_pts[i] = Vector2(pt.x, minf(pt.y, chord_y - 0.5))

	var top_curve := PackedVector2Array()
	# 1. Left concave capillary fillet merging tangentially into water surface
	var left_ctrl := Vector2(lerpf(p_left.x, left_contact.x, 0.65), p_left.y)
	var fillet_steps := 4
	for i in range(fillet_steps + 1):
		var t := float(i) / float(fillet_steps)
		top_curve.append(_quad_bezier(p_left, left_ctrl, left_contact, t))

	# 2. Smooth dorsal dome over the protruding tardigrade back
	for pt in dorsal_pts:
		top_curve.append(pt)

	# 3. Right concave capillary fillet merging tangentially into water surface
	var right_ctrl := Vector2(lerpf(p_right.x, right_contact.x, 0.65), p_right.y)
	for i in range(fillet_steps + 1):
		var t := float(i) / float(fillet_steps)
		top_curve.append(_quad_bezier(right_contact, right_ctrl, p_right, t))

	# Close shallowly submerged inside the water so there is zero seam or dark blob
	var poly := PackedVector2Array()
	for p in top_curve:
		poly.append(p)
	poly.append(p_right + Vector2(-1.0, 2.5))
	poly.append(Vector2(body_world.x, maxf(_smooth_anchor_y + 2.5, body_world.y - 1.0)))
	poly.append(p_left + Vector2(1.0, 2.5))

	var fill_col := FILL_COLOR
	fill_col.a = FILL_COLOR.a * smoothstep(0.0, 0.35, _vis_alpha) * 0.90
	if poly.size() >= 3 and not Geometry2D.triangulate_polygon(poly).is_empty():
		draw_colored_polygon(poly, fill_col)

	var edge_col := EDGE_COLOR
	edge_col.a = EDGE_COLOR.a * smoothstep(0.0, 0.30, _vis_alpha)
	draw_polyline(top_curve, edge_col, 1.6, false)


func _draw_stretching_exit_film() -> void:
	var p_water := Vector2(anchor_world.x, _smooth_anchor_y + 0.5)
	var base_hw := lerpf(15.0, 5.5, tension)
	var cap_hw := lerpf(11.0, 7.5, tension)
	var waist_hw := lerpf(7.5, 1.0, tension)

	var p_left_base := p_water + Vector2(-base_hw, 0.0)
	var p_right_base := p_water + Vector2(base_hw, 0.0)

	var d_l_flank := body_world + Vector2(-cap_hw, -6.5).rotated(body_rotation)
	var d_l_shldr := body_world + Vector2(-cap_hw * 0.68, -10.5).rotated(body_rotation)
	var d_crown := body_world + Vector2(0.0, -12.0).rotated(body_rotation)
	var d_r_shldr := body_world + Vector2(cap_hw * 0.68, -10.5).rotated(body_rotation)
	var d_r_flank := body_world + Vector2(cap_hw, -6.5).rotated(body_rotation)

	var mid_body := (d_l_flank + d_r_flank) * 0.5
	var neck_center := p_water.lerp(mid_body, 0.5)
	var dir := mid_body - p_water
	if dir.length_squared() < 1.0:
		dir = Vector2.UP
	else:
		dir = dir.normalized()
	var perp := Vector2(-dir.y, dir.x)
	if perp.x < 0.0:
		perp = -perp

	var neck_left := neck_center - perp * waist_hw
	var neck_right := neck_center + perp * waist_hw

	var left_edge := PackedVector2Array()
	var segs := 5
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		left_edge.append(_quad_bezier(p_left_base, neck_left, d_l_flank, t))

	var right_edge := PackedVector2Array()
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		right_edge.append(_quad_bezier(d_r_flank, neck_right, p_right_base, t))

	# Single continuous air-water outline (left bridge + dorsal dome + right bridge, no bottom edge)
	var outer_curve := PackedVector2Array()
	for p in left_edge:
		outer_curve.append(p)
	outer_curve.append(d_l_shldr)
	outer_curve.append(d_crown)
	outer_curve.append(d_r_shldr)
	for p in right_edge:
		outer_curve.append(p)

	# Close with a submerged skirt anchored underneath the water surface
	var poly := PackedVector2Array()
	for p in outer_curve:
		poly.append(p)
	poly.append(p_right_base + Vector2(-1.0, 2.5))
	poly.append(Vector2(p_water.x, p_water.y + 3.0))
	poly.append(p_left_base + Vector2(1.0, 2.5))

	var fill_col := FILL_COLOR
	fill_col.a = FILL_COLOR.a * (1.0 - tension * 0.18) * _vis_alpha
	if poly.size() >= 3 and not Geometry2D.triangulate_polygon(poly).is_empty():
		draw_colored_polygon(poly, fill_col)

	var edge_col := EDGE_COLOR
	edge_col.a = EDGE_COLOR.a * (1.0 - tension * 0.12) * _vis_alpha
	draw_polyline(outer_curve, edge_col, 1.6, false)
