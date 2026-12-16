class_name TardigradeRig
extends Node2D

const CANVAS_CENTER := Vector2(40.0, 40.0)
const LEG_PHASE_OFFSETS: Array[float] = [0.0, 2.1, 4.0, 1.1, 3.14, 5.2, 0.9, 4.3]
const SEG_RADII: Array[Vector2] = [
	Vector2(4.8, 4.6), # 0: Head (tapers bluntly forward, NO eyes)
	Vector2(6.2, 6.4), # 1: Trunk anterior
	Vector2(6.6, 6.9), # 2: Trunk mid
	Vector2(6.2, 6.5), # 3: Trunk posterior
	Vector2(5.0, 5.2), # 4: Rear segment
]

@export_group("Anatomy & Proportions")
@export_range(0.6, 1.6, 0.05) var body_scale: float = 1.0
@export_range(3.5, 9.0, 0.1) var segment_spacing: float = 5.6
@export_range(4.0, 14.0, 0.2) var body_clearance: float = 8.0
@export_range(0.0, 4.5, 0.1) var head_telescope_range: float = 2.6
@export_range(4.0, 12.0, 0.2) var leg_length: float = 7.4
@export_range(2.2, 6.5, 0.1) var leg_thickness: float = 4.2
@export_range(2.0, 9.0, 0.2) var rear_leg_angle_back: float = 5.2
@export_range(1.0, 4.0, 0.1) var claw_length: float = 2.2

@export_group("Chain & Flexibility")
@export_range(4.0, 30.0, 0.5) var chain_stiffness: float = 14.0
@export_range(4.0, 25.0, 0.5) var ground_conform_speed: float = 13.0
@export_range(0.2, 1.5, 0.05) var swim_flexibility: float = 0.85
@export_range(0.15, 0.8, 0.02) var turn_bend_duration: float = 0.36

@export_group("Peristalsis & Gait")
@export_range(1.0, 10.0, 0.1) var peristalsis_speed: float = 4.8
@export_range(0.0, 0.45, 0.01) var peristalsis_stretch: float = 0.24
@export_range(0.0, 0.30, 0.01) var peristalsis_bulge: float = 0.13
@export_range(2.5, 10.0, 0.1) var step_trigger_distance: float = 5.4
@export_range(0.10, 0.60, 0.01) var step_duration: float = 0.26
@export_range(1.0, 6.0, 0.1) var step_lift_height: float = 3.2
@export_range(1.0, 8.0, 0.1) var swim_paddle_speed: float = 3.4
@export_range(0.5, 5.0, 0.1) var probe_sway_speed: float = 1.8
@export_range(1.0, 7.0, 0.1) var probe_lift_height: float = 3.8

@export_group("Colors & Shading")
@export var cuticle_base: Color = Color(0.745, 0.486, 0.212, 0.78)       # glassy warm honey-amber
@export var cuticle_highlight: Color = Color(0.863, 0.620, 0.302, 0.72)  # translucent dorsal amber
@export var fold_shadow: Color = Color(0.490, 0.247, 0.094, 0.92)        # #7D3F18
@export var outline_color: Color = Color(0.231, 0.106, 0.051, 1.0)       # #3B1B0D
@export var rim_refraction_color: Color = Color(0.96, 0.87, 0.66, 1.0)   # darkfield edge refraction
@export var leg_glass_color: Color = Color(0.922, 0.835, 0.690, 0.84)    # #EBD5B0
@export var claw_color: Color = Color(1.0, 0.961, 0.863, 0.92)           # #FFF5DC
@export var base_gut_color: Color = Color(0.361, 0.231, 0.078, 0.76)     # rich deep amber gut
@export var stylet_internal_color: Color = Color(0.96, 0.91, 0.78, 0.76) # internal V stylets
@export var pharynx_color: Color = Color(0.88, 0.73, 0.49, 0.72)         # pulsing pharynx bulb
@export var storage_cell_color: Color = Color(0.93, 0.82, 0.58, 0.54)    # granular reserve cells
@export var wet_sheen_color: Color = Color(0.961, 0.824, 0.549, 0.55)    # #F5D28C
@export var tun_base_color: Color = Color(0.561, 0.302, 0.118, 0.98)     # #8F4D1E
@export var tun_shadow_color: Color = Color(0.361, 0.180, 0.071, 0.98)   # #5C2E12

var seg_pos: Array[Vector2] = []
var seg_normal: Array[Vector2] = []
var seg_tangent: Array[Vector2] = []
var seg_grounded: Array[bool] = []
var legs: Array[Dictionary] = []

var curl_amount: float = 0.0
var curl_target: float = 0.0
var dehydrated_amount: float = 0.0
var is_dehydrated: bool = false
var gut_tint: Color = Color(0.369, 0.275, 0.125, 0.0)
var pierce_timer: float = 0.0
var pierce_duration: float = 0.32
var pharynx_pulse_timer: float = 0.0
var head_telescope: float = 0.0
var facing_dir_x: float = 1.0
var probe_weight: float = 0.0
var is_at_ledge: bool = false
var is_water_gripping: bool = false
var water_grip_point: Vector2 = Vector2.ZERO
var water_grip_normal: Vector2 = Vector2.UP

var _player: CharacterBody2D = null
var _anim_mode: StringName = &"idle"
var _swim_heading: Vector2 = Vector2.RIGHT
var _time: float = 0.0
var _peristalsis_phase: float = 0.0
var _swim_phase: float = 0.0
var _wave_values: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _wave_strength: float = 0.0
var _prev_vx: float = 0.0
var _accel_impulse: float = 0.0
var _turn_progress: float = 1.0
var _turn_from_dir: float = 1.0
var _turn_to_dir: float = 1.0
var _storage_cells: Array[Dictionary] = []
var _anchor_world: Vector2 = Vector2.ZERO
var _initialized_chain: bool = false

@onready var sub_viewport: SubViewport = $SubViewport
@onready var rig_canvas: Node2D = $SubViewport/RigCanvas
@onready var rig_display: Sprite2D = $RigDisplay


func _ready() -> void:
	if rig_display != null and sub_viewport != null:
		rig_display.texture = sub_viewport.get_texture()
	if rig_canvas != null and not rig_canvas.draw.is_connected(_on_canvas_draw):
		rig_canvas.draw.connect(_on_canvas_draw)
	_init_data_arrays()


func setup(owner_player: CharacterBody2D) -> void:
	_player = owner_player
	if seg_pos.is_empty():
		_init_data_arrays()
	snap_to_player()


func _init_data_arrays() -> void:
	if seg_pos.size() == 5 and legs.size() == 8:
		return
	seg_pos.resize(5)
	seg_normal.resize(5)
	seg_tangent.resize(5)
	seg_grounded.resize(5)
	for i in range(5):
		seg_pos[i] = Vector2.ZERO
		seg_normal[i] = Vector2.UP
		seg_tangent[i] = Vector2.RIGHT
		seg_grounded[i] = false

	legs.clear()
	for idx in range(8):
		var is_far := idx >= 4
		var pair_idx := idx % 4
		legs.append({
			"pair_idx": pair_idx,
			"seg_idx": pair_idx + 1,
			"is_far": is_far,
			"phase_offset": LEG_PHASE_OFFSETS[idx],
			"foot_world_pos": Vector2.ZERO,
			"step_start_pos": Vector2.ZERO,
			"step_target_pos": Vector2.ZERO,
			"step_progress": 1.0,
			"grounded": true,
			"is_rear_anchor": pair_idx == 3,
		})

	_storage_cells = [
		{"seg_idx": 1, "local_t": 1.6, "local_n": 1.8, "radius": 1.05, "phase": 0.4},
		{"seg_idx": 1, "local_t": -1.4, "local_n": -1.6, "radius": 0.90, "phase": 1.7},
		{"seg_idx": 2, "local_t": 2.1, "local_n": 2.2, "radius": 1.25, "phase": 2.6},
		{"seg_idx": 2, "local_t": -0.6, "local_n": -2.3, "radius": 1.10, "phase": 3.8},
		{"seg_idx": 2, "local_t": -2.4, "local_n": 1.5, "radius": 0.95, "phase": 4.9},
		{"seg_idx": 3, "local_t": 1.5, "local_n": -1.7, "radius": 1.15, "phase": 5.5},
		{"seg_idx": 3, "local_t": -1.7, "local_n": 1.6, "radius": 0.88, "phase": 1.1},
	]


func snap_to_player() -> void:
	if _player == null:
		return
	_init_data_arrays()
	var origin := _player.global_position
	var clearance := body_clearance * body_scale * (1.0 - curl_amount * 0.32)
	var gap := segment_spacing * body_scale * (1.0 - curl_amount * 0.86)
	var dir_x := 1.0 if facing_dir_x >= 0.0 else -1.0

	for i in range(5):
		var offset_x := float(2 - i) * gap * dir_x
		seg_pos[i] = origin + Vector2(offset_x, -clearance)
		seg_normal[i] = Vector2.UP
		seg_tangent[i] = Vector2(dir_x, 0.0)
		seg_grounded[i] = true

	for leg in legs:
		var hip := _compute_hip_pos(leg)
		var bias_x := _get_leg_bias_x(int(leg["pair_idx"]))
		var foot := Vector2(hip.x + bias_x * dir_x, origin.y)
		leg["foot_world_pos"] = foot
		leg["step_start_pos"] = foot
		leg["step_target_pos"] = foot
		leg["step_progress"] = 1.0
		leg["grounded"] = true

	_anchor_world = seg_pos[2]
	_turn_progress = 1.0
	_turn_from_dir = dir_x
	_turn_to_dir = dir_x
	_initialized_chain = true


func set_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.002:
		return
	var norm := dir.normalized()
	_swim_heading = norm
	if absf(norm.x) > 0.05:
		var new_dir := -1.0 if norm.x < 0.0 else 1.0
		if _initialized_chain and not _is_swimming_mode() and curl_amount < 0.25 and not is_equal_approx(new_dir, facing_dir_x):
			_turn_from_dir = facing_dir_x
			_turn_to_dir = new_dir
			_turn_progress = 0.0
		facing_dir_x = new_dir


func set_anim_state(anim_name: StringName) -> void:
	var s := String(anim_name)
	if s.begins_with("swim"):
		_anim_mode = &"swim"
	elif s.begins_with("crawl"):
		_anim_mode = &"crawl"
	elif s.begins_with("pierce"):
		_anim_mode = &"pierce"
	elif s.begins_with("curl"):
		_anim_mode = &"curl"
	elif s.begins_with("tun"):
		_anim_mode = &"tun"
	elif s.begins_with("dehydrated"):
		_anim_mode = &"dehydrated"
	else:
		_anim_mode = &"idle"


func set_gut_color(tint: Color) -> void:
	gut_tint = tint


func set_curl_target(target: float) -> void:
	curl_target = clampf(target, 0.0, 1.0)


func set_dehydrated(active: bool) -> void:
	is_dehydrated = active


func trigger_pierce(duration: float = 0.32) -> void:
	pierce_duration = maxf(0.05, duration)
	pierce_timer = pierce_duration
	pharynx_pulse_timer = maxf(0.90, pierce_duration + 0.55)


func set_water_grip(gripping: bool, surface_pos: Vector2 = Vector2.ZERO, surface_normal: Vector2 = Vector2.UP) -> void:
	is_water_gripping = gripping
	water_grip_point = surface_pos
	water_grip_normal = surface_normal.normalized() if surface_normal.length_squared() > 0.001 else Vector2.UP


func _physics_process(delta: float) -> void:
	if _player == null or not is_inside_tree():
		return
	if not _initialized_chain:
		snap_to_player()

	# Auto-snap on teleports (reset_to_spawn / reset_to_shelter / wind blow-away)
	if seg_pos[2].distance_to(_player.global_position) > 48.0:
		snap_to_player()

	_time += delta

	if pierce_timer > 0.0:
		pierce_timer = maxf(0.0, pierce_timer - delta)
	if pharynx_pulse_timer > 0.0:
		pharynx_pulse_timer = maxf(0.0, pharynx_pulse_timer - delta)

	# Smooth curling / uncurling transition
	if curl_target >= curl_amount:
		curl_amount = move_toward(curl_amount, curl_target, delta * 3.5)
	else:
		curl_amount = move_toward(curl_amount, curl_target, delta * 2.2)

	var target_dehyd := 1.0 if is_dehydrated else 0.0
	dehydrated_amount = move_toward(dehydrated_amount, target_dehyd, delta * 3.2)

	var is_swimming := _is_swimming_mode()
	var vx := _player.velocity.x
	var dvx := (vx - _prev_vx) / maxf(delta, 0.001)
	_prev_vx = vx
	if absf(dvx) > 35.0 and not is_swimming:
		_accel_impulse = clampf(_accel_impulse + signf(dvx * facing_dir_x) * delta * 2.5, -0.35, 0.35)
	_accel_impulse = move_toward(_accel_impulse, 0.0, delta * 1.4)

	# Update telescopic head extension/retraction
	var target_tele := 0.0
	if curl_amount <= 0.15:
		if pierce_timer > 0.0:
			target_tele = head_telescope_range * 1.15
		elif is_at_ledge:
			target_tele = head_telescope_range * 0.85
		else:
			var space_state := get_world_2d().direct_space_state
			var ceiling_hit := _raycast_world(space_state, seg_pos[0], seg_pos[0] + Vector2(0.0, -15.0))
			if not ceiling_hit.is_empty():
				target_tele = head_telescope_range * 0.75
			elif is_swimming or absf(vx) > 6.0:
				target_tele = head_telescope_range * (0.40 + 0.30 * maxf(0.0, _wave_values[0]))
			elif _accel_impulse < -0.08 or (_player.is_on_floor() and absf(vx) < 3.0):
				target_tele = -1.45
	var tele_rate := 18.0 if pierce_timer > 0.0 else 9.0
	head_telescope = move_toward(head_telescope, target_tele, delta * tele_rate)

	if is_swimming:
		_turn_progress = 1.0
		var paddle_mult := 1.25 if is_water_gripping else 0.78
		_swim_phase += delta * swim_paddle_speed * paddle_mult
		_wave_strength = move_toward(_wave_strength, 0.0, delta * 3.5)
		_update_swim_chain(delta)
	else:
		if _turn_progress < 1.0:
			_turn_progress = minf(1.0, _turn_progress + delta / maxf(0.12, turn_bend_duration))
		var speed_x := absf(vx)
		if speed_x > 2.0 and curl_amount < 0.25:
			_peristalsis_phase += delta * peristalsis_speed * clampf(speed_x / 32.0, 0.35, 1.45)
			_wave_strength = move_toward(_wave_strength, 1.0, delta * 5.0)
		else:
			_wave_strength = move_toward(_wave_strength, 0.0, delta * 3.5)
		_update_land_chain(delta)

	_recompute_tangents()
	_update_legs(delta, is_swimming)


func _process(_delta: float) -> void:
	if _player == null or seg_pos.size() < 5:
		return
	_anchor_world = seg_pos[2]
	if rig_display != null:
		rig_display.global_position = _anchor_world.round()
		rig_display.global_rotation = 0.0
		var mat := rig_display.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"outline_color", outline_color)
			mat.set_shader_parameter(&"edge_shade_color", fold_shadow)
			mat.set_shader_parameter(&"rim_refraction_color", rim_refraction_color)
			mat.set_shader_parameter(&"tun_base_color", tun_base_color)
			mat.set_shader_parameter(&"tun_shadow_color", tun_shadow_color)
			mat.set_shader_parameter(&"tun_dryness", curl_amount)
			mat.set_shader_parameter(&"dehydrated_amount", dehydrated_amount)
	if rig_canvas != null:
		rig_canvas.queue_redraw()


func _is_swimming_mode() -> bool:
	if _anim_mode == &"swim":
		return true
	if _player.has_method("is_in_water") and bool(_player.call("is_in_water")):
		return curl_amount < 0.25 and not is_dehydrated and _anim_mode != &"curl" and _anim_mode != &"tun"
	return false


func _update_land_chain(delta: float) -> void:
	var space_state := get_world_2d().direct_space_state
	var dir_x := 1.0 if facing_dir_x >= 0.0 else -1.0

	# Compute peristaltic wave along 4 inter-segment gaps
	for g in range(4):
		var raw_sin := sin(_peristalsis_phase - float(g) * 0.85)
		var impulse_bias := _accel_impulse * (1.0 - float(g) * 0.28)
		_wave_values[g] = clampf(raw_sin * _wave_strength + impulse_bias, -1.0, 1.0)

	var clearance := body_clearance * body_scale * (1.0 - curl_amount * 0.34)
	var floor_up := _player.get_floor_normal() if _player.is_on_floor() else Vector2.UP
	var anchor_target := _player.global_position + floor_up * clearance
	seg_pos[2] = seg_pos[2].lerp(anchor_target, clampf(chain_stiffness * delta, 0.0, 1.0))

	# Raycast ground under all 5 segments so body naturally conforms to terrain curvature
	var hit_points: Array[Vector2] = []
	var hit_normals: Array[Vector2] = []
	hit_points.resize(5)
	hit_normals.resize(5)

	for i in range(5):
		var from_pt := seg_pos[i] + Vector2(0.0, -12.0)
		var to_pt := seg_pos[i] + Vector2(0.0, 22.0)
		var res := _raycast_world(space_state, from_pt, to_pt)
		if not res.is_empty():
			seg_grounded[i] = true
			hit_points[i] = res["position"]
			hit_normals[i] = (res["normal"] as Vector2).normalized()
			seg_normal[i] = seg_normal[i].lerp(hit_normals[i], clampf(ground_conform_speed * delta, 0.0, 1.0)).normalized()
		else:
			seg_grounded[i] = false
			hit_points[i] = seg_pos[i] - Vector2(0.0, clearance)
			hit_normals[i] = Vector2.UP
			seg_normal[i] = seg_normal[i].lerp(Vector2.UP, clampf(6.0 * delta, 0.0, 1.0)).normalized()

	# Ledge / Idle blind probing detection
	var head_fwd := Vector2(seg_normal[0].y * dir_x, -seg_normal[0].x * dir_x).normalized()
	if head_fwd.x * dir_x < 0.0:
		head_fwd = -head_fwd
	var ledge_origin := seg_pos[0] + head_fwd * (7.5 * body_scale) + Vector2(0.0, -6.0)
	var ledge_res := _raycast_world(space_state, ledge_origin, ledge_origin + Vector2(0.0, 22.0))
	is_at_ledge = ledge_res.is_empty() and seg_grounded[2] and curl_amount < 0.15 and not is_dehydrated

	var is_idle_land := (_anim_mode == &"idle" or absf(_player.velocity.x) < 4.0) and _player.is_on_floor() and curl_amount < 0.15 and not is_dehydrated
	var target_probe := 1.0 if is_at_ledge else (0.55 if is_idle_land else 0.0)
	probe_weight = move_toward(probe_weight, target_probe, delta * 2.2)

	# Target segment spacing with peristalsis, telescopic head & curling contraction
	var curl_compact := 1.0 - curl_amount * 0.86
	var gap_targets: Array[float] = []
	gap_targets.resize(4)
	for g in range(4):
		var base_g := segment_spacing * body_scale
		if g == 0 or g == 3:
			base_g *= 0.92
		var target_g := base_g * (1.0 + _wave_values[g] * peristalsis_stretch * (1.0 - curl_amount)) * curl_compact
		if g == 0:
			target_g += head_telescope * body_scale * (1.0 - curl_amount)
			if curl_amount < 0.25:
				target_g = maxf(2.2 * body_scale, target_g)
		gap_targets[g] = maxf(0.6, target_g)

	# Conform each segment to terrain along its local surface normal & tangent (plus sequential C/U bend on turns)
	for i: int in [1, 0, 3, 4]:
		var seg_dir_x := dir_x
		var turn_arch := 0.0
		if _turn_progress < 1.0:
			var t_i := clampf((_turn_progress - float(i) * 0.10) / 0.60, 0.0, 1.0)
			t_i = t_i * t_i * (3.0 - 2.0 * t_i)
			seg_dir_x = lerpf(_turn_from_dir, _turn_to_dir, 0.5 - 0.5 * cos(t_i * PI))
			var arch_amp := 5.2 if i == 0 else (3.6 if i == 1 else (1.8 if i == 3 else 0.8))
			turn_arch = sin(t_i * PI) * arch_amp * body_scale
		var nrm := seg_normal[i]
		var tang := Vector2(-nrm.y, nrm.x)
		if tang.x * seg_dir_x < 0.0:
			tang = -tang
		var sign_from_center := 1.0 if i < 2 else -1.0
		var ref_idx := i + 1 if i < 2 else i - 1
		var g_idx := i if i < 2 else i - 1
		var desired := seg_pos[ref_idx] + tang * (sign_from_center * gap_targets[g_idx]) + nrm * turn_arch
		if seg_grounded[i] and turn_arch < 0.8:
			var ground_target := hit_points[i] + hit_normals[i] * clearance
			desired.y = lerpf(desired.y, ground_target.y, clampf(ground_conform_speed * delta, 0.0, 1.0))
			desired.x = lerpf(desired.x, ground_target.x + sign_from_center * seg_dir_x * 1.5, clampf(ground_conform_speed * 0.35 * delta, 0.0, 1.0))
		seg_pos[i] = seg_pos[i].lerp(desired, clampf(chain_stiffness * delta, 0.0, 1.0))

	# Blind probing lift and gentle lateral/vertical sweep of head & anterior trunk
	if probe_weight > 0.01:
		var sway := sin(_time * probe_sway_speed)
		var lift := probe_lift_height * body_scale * probe_weight * (0.65 + 0.35 * (0.5 + 0.5 * sin(_time * probe_sway_speed * 0.8 + 0.6)))
		seg_pos[0] += seg_normal[0] * (lift * delta * 8.0) + Vector2(dir_x * 1.2 * probe_weight * delta * 6.0, sway * 1.1 * probe_weight * delta * 6.0)
		seg_pos[1] += seg_normal[1] * (lift * 0.42 * delta * 8.0)

	# 3 iterations of pairwise distance constraints outward from Segment 2
	for _iter in range(3):
		_constrain_pair(2, 1, gap_targets[1], 0.15)
		_constrain_pair(1, 0, gap_targets[0], 0.08)
		_constrain_pair(2, 3, gap_targets[2], 0.15)
		_constrain_pair(3, 4, gap_targets[3], 0.08)

	# Subtle C-curl pucker during tun curling
	if curl_amount > 0.02:
		var center := seg_pos[2]
		for i in range(5):
			if i != 2:
				seg_pos[i] = seg_pos[i].lerp(center + Vector2(0.0, absf(float(i - 2)) * 0.9 * curl_amount), curl_amount * 0.28)


func _update_swim_chain(delta: float) -> void:
	probe_weight = move_toward(probe_weight, 0.0, delta * 3.5)
	is_at_ledge = false
	for g in range(4):
		_wave_values[g] = 0.0

	var dir_x := 1.0 if facing_dir_x >= 0.0 else -1.0
	var heading := _swim_heading.normalized()
	if heading.length_squared() < 0.01:
		heading = Vector2(dir_x, 0.0)
	var lat := Vector2(-heading.y, heading.x)
	var sway_offset := lat * sin(_swim_phase * 0.85) * (1.8 * body_scale)

	var head_target := _player.global_position + heading * ((7.5 + head_telescope * 0.7) * body_scale) + sway_offset
	seg_pos[0] = seg_pos[0].lerp(head_target, clampf(11.0 * delta, 0.0, 1.0))

	var gap := segment_spacing * body_scale * 1.04
	var follow_rate := clampf((14.0 - swim_flexibility * 4.5) * delta, 0.05, 1.0)
	for i in range(1, 5):
		var seg_gap := maxf(2.2 * body_scale, gap + (head_telescope * 0.65 * body_scale if i == 1 else 0.0))
		var prev_pos := seg_pos[i - 1]
		var diff := seg_pos[i] - prev_pos
		if diff.length_squared() < 0.001:
			diff = -heading * seg_gap
		var desired := prev_pos + diff.normalized() * seg_gap
		# Soft sinuous swimming undulation down the trunk
		desired += lat * sin(_swim_phase - float(i) * 0.9) * (0.65 * swim_flexibility * body_scale) * delta * 8.0
		seg_pos[i] = seg_pos[i].lerp(desired, follow_rate)
		_constrain_pair(i - 1, i, seg_gap, 0.1)

	for i in range(5):
		seg_grounded[i] = false
		var t_vec := _compute_raw_tangent(i)
		var dorsal := Vector2(t_vec.y, -t_vec.x) if dir_x >= 0.0 else Vector2(-t_vec.y, t_vec.x)
		if dorsal.y > 0.35 and absf(heading.x) > 0.35:
			dorsal = -dorsal
		seg_normal[i] = seg_normal[i].lerp(dorsal.normalized(), clampf(9.0 * delta, 0.0, 1.0)).normalized()


func _constrain_pair(a_idx: int, b_idx: int, target_dist: float, a_weight: float) -> void:
	var diff := seg_pos[b_idx] - seg_pos[a_idx]
	var dist := diff.length()
	if dist < 0.0001:
		diff = Vector2(-facing_dir_x, 0.0)
		dist = 0.0001
	var err := (dist - target_dist) / dist
	var corr := diff * err
	seg_pos[a_idx] += corr * a_weight
	seg_pos[b_idx] -= corr * (1.0 - a_weight)


func _compute_raw_tangent(i: int) -> Vector2:
	var t := Vector2(facing_dir_x, 0.0)
	if i == 0:
		t = seg_pos[0] - seg_pos[1]
	elif i == 4:
		t = seg_pos[3] - seg_pos[4]
	else:
		t = seg_pos[i - 1] - seg_pos[i + 1]
	if t.length_squared() < 0.001:
		return Vector2(facing_dir_x, 0.0)
	return t.normalized()


func _recompute_tangents() -> void:
	for i in range(5):
		seg_tangent[i] = _compute_raw_tangent(i)


func _compute_hip_pos(leg: Dictionary) -> Vector2:
	var pair_idx: int = int(leg["pair_idx"])
	var seg_idx: int = int(leg["seg_idx"])
	var is_far: bool = bool(leg["is_far"])
	var pos := seg_pos[seg_idx]
	var nrm := seg_normal[seg_idx]
	var tang := seg_tangent[seg_idx]
	var far_off := tang * (1.2 if is_far else -0.4) + nrm * (0.9 if is_far else -0.2)

	if pair_idx == 3:
		# 4th (rear) pair emerges from the rear end of segment 4, pointing backward!
		return pos - tang * (2.8 * body_scale) - nrm * (2.0 * body_scale) + far_off
	return pos - nrm * (3.5 * body_scale) + far_off


func _get_leg_bias_x(pair_idx: int) -> float:
	if pair_idx == 3:
		return -rear_leg_angle_back * body_scale
	return (2.6 - float(pair_idx) * 0.85) * body_scale


func _update_legs(delta: float, is_swimming: bool) -> void:
	var space_state := get_world_2d().direct_space_state
	var dir_x := 1.0 if facing_dir_x >= 0.0 else -1.0
	var vel_lead := clampf(_player.velocity.x * 0.08, -3.5, 3.5)

	for idx in range(legs.size()):
		var leg: Dictionary = legs[idx]
		var pair_idx: int = int(leg["pair_idx"])
		var seg_idx: int = int(leg["seg_idx"])
		var is_far: bool = bool(leg["is_far"])
		var hip := _compute_hip_pos(leg)
		var nrm := seg_normal[seg_idx]
		var tang := seg_tangent[seg_idx]

		if curl_amount > 0.12:
			var retract := smoothstep(0.12, 0.85, curl_amount)
			var target_retracted := hip.lerp(seg_pos[2], 0.45)
			leg["foot_world_pos"] = (leg["foot_world_pos"] as Vector2).lerp(target_retracted, clampf(delta * 10.0 + retract * 0.3, 0.0, 1.0))
			leg["step_progress"] = 1.0
			continue

		if is_swimming:
			if is_water_gripping:
				var grip_origin := hip + water_grip_normal * (3.0 * body_scale)
				var grip_end := grip_origin - water_grip_normal * (leg_length * 2.1 * body_scale + 6.0)
				var grip_res := _raycast_world(space_state, grip_origin, grip_end)
				if not grip_res.is_empty():
					var g_pos: Vector2 = grip_res["position"]
					var g_nrm: Vector2 = (grip_res["normal"] as Vector2).normalized()
					var prog_w := float(leg["step_progress"])
					if prog_w < 1.0:
						prog_w = minf(1.0, prog_w + delta / maxf(0.08, step_duration * 0.9))
						leg["step_progress"] = prog_w
						var tw := prog_w * prog_w * (3.0 - 2.0 * prog_w)
						var sp_w: Vector2 = leg["step_start_pos"]
						var tp_w: Vector2 = leg["step_target_pos"]
						leg["foot_world_pos"] = sp_w.lerp(tp_w, tw) + g_nrm * (sin(prog_w * PI) * step_lift_height * 0.85 * body_scale)
					else:
						var cf_w: Vector2 = leg["foot_world_pos"]
						if cf_w.distance_to(g_pos) > step_trigger_distance * 0.95 * body_scale:
							leg["step_start_pos"] = cf_w
							leg["step_target_pos"] = g_pos
							leg["step_progress"] = 0.0
						else:
							leg["foot_world_pos"] = cf_w.lerp(g_pos, clampf(4.0 * delta, 0.0, 1.0))
					leg["grounded"] = true
					continue

			# Open water: clumsy slow asymmetric grasping/searching arcs (looking for a strand to hook)
			var ph := _swim_phase + float(leg["phase_offset"])
			var base_angle := -0.45 if pair_idx == 3 else (0.42 - float(pair_idx) * 0.14)
			var rest_dir := (tang * base_angle - nrm).normalized()
			var search_arc := tang * ((cos(ph) + 0.35 * sin(ph * 1.7)) * 3.6 * body_scale) + nrm * ((sin(ph) + 0.28 * cos(ph * 1.4)) * 2.8 * body_scale)
			var swim_foot := hip + rest_dir * (leg_length * 0.96 * body_scale) + search_arc
			leg["foot_world_pos"] = (leg["foot_world_pos"] as Vector2).lerp(swim_foot, clampf(8.5 * delta, 0.0, 1.0))
			leg["step_progress"] = 1.0
			leg["grounded"] = false
			continue

		# Blind probing: front pair (pair 0) lifts & reaches forward when at a ledge, or periodically when idle
		var should_probe := is_at_ledge or (probe_weight > 0.25 and sin(_time * 0.95) > 0.1)
		if pair_idx == 0 and probe_weight > 0.25 and should_probe:
			var ph_p := _time * probe_sway_speed + (1.6 if is_far else 0.0)
			var reach_foot := hip + tang * ((4.2 + sin(ph_p) * 2.4) * body_scale) - nrm * ((3.0 - cos(ph_p) * 1.8) * body_scale)
			leg["foot_world_pos"] = (leg["foot_world_pos"] as Vector2).lerp(reach_foot, clampf(8.0 * delta * probe_weight, 0.0, 1.0))
			leg["step_progress"] = 1.0
			leg["grounded"] = false
			continue

		# Land stepping with real surface raycast targets
		var bias := _get_leg_bias_x(pair_idx)
		var ray_origin := hip + tang * bias + Vector2(vel_lead, 0.0) + nrm * 4.0
		var ray_end := ray_origin - nrm * (leg_length * 2.2 * body_scale + 8.0)
		var res := _raycast_world(space_state, ray_origin, ray_end)
		var ideal_pos: Vector2
		if not res.is_empty():
			ideal_pos = res["position"]
			leg["grounded"] = true
		else:
			ideal_pos = hip + tang * bias - nrm * (leg_length * 0.85 * body_scale)
			leg["grounded"] = false

		var prog := float(leg["step_progress"])
		if prog < 1.0:
			prog = minf(1.0, prog + delta / maxf(0.08, step_duration))
			leg["step_progress"] = prog
			var t_smooth := prog * prog * (3.0 - 2.0 * prog)
			var start_p: Vector2 = leg["step_start_pos"]
			var targ_p: Vector2 = leg["step_target_pos"]
			var interp := start_p.lerp(targ_p, t_smooth) + nrm * (sin(prog * PI) * step_lift_height * body_scale)
			leg["foot_world_pos"] = interp
		else:
			var curr_foot: Vector2 = leg["foot_world_pos"]
			var sibling_idx := idx - 4 if is_far else idx + 4
			var sibling_prog := float(legs[sibling_idx]["step_progress"])
			var dist := curr_foot.distance_to(ideal_pos)
			if dist > step_trigger_distance * body_scale and sibling_prog >= 0.45:
				leg["step_start_pos"] = curr_foot
				leg["step_target_pos"] = ideal_pos + Vector2(dir_x * 1.2 * signf(absf(vel_lead)), 0.0)
				leg["step_progress"] = 0.0
			elif not res.is_empty():
				leg["foot_world_pos"] = curr_foot.lerp(ideal_pos, clampf(2.5 * delta, 0.0, 1.0))


func _raycast_world(space_state: PhysicsDirectSpaceState2D, from_pt: Vector2, to_pt: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from_pt, to_pt, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return space_state.intersect_ray(query)


func _to_canvas(world_pt: Vector2) -> Vector2:
	return CANVAS_CENTER + (world_pt - _anchor_world.round())


func _on_canvas_draw() -> void:
	if rig_canvas == null or seg_pos.size() < 5 or legs.size() < 8:
		return

	# 1. Far-side 4 legs (drawn behind the body, ~30% darker for 3D depth)
	for i in range(4, 8):
		_draw_leg(legs[i], true)

	# 2. Plump 5-segment barrel body (rear -> head overlap)
	_draw_body_segments()

	# 3. Visible translucent inner gut & storage cells across segments 1..3
	_draw_inner_gut()

	# 3b. Internal buccal apparatus inside head (V-shaped stylets + pulsing pharynx — ZERO eyes!)
	_draw_internal_buccal_apparatus()

	# 4. Dorsal translucent cuticle highlights, inter-segment fold shadows & wet sheen
	_draw_cuticle_folds_and_sheen()

	# 5. Head oral apparatus (telescopic mouth ring + optional stylets — ZERO eyes!)
	_draw_oral_apparatus()

	# 6. Near-side 4 legs (drawn in front of body, full brightness)
	for i in range(4):
		_draw_leg(legs[i], false)


func _get_seg_radii(idx: int) -> Vector2:
	var base := SEG_RADII[idx] * body_scale
	var wave := 0.0
	if idx == 0:
		wave = _wave_values[0]
	elif idx == 4:
		wave = _wave_values[3]
	else:
		wave = (_wave_values[idx - 1] + _wave_values[idx]) * 0.5

	# Hydrostatic volume conservation: stretching thins slightly, compressing bulges
	var bulge := 1.0 - wave * peristalsis_bulge * _wave_strength
	var rx := base.x * lerpf(1.0, 0.88, curl_amount) * lerpf(1.0, 0.94, dehydrated_amount)
	var ry := base.y * bulge * lerpf(1.0, 1.06, curl_amount) * lerpf(1.0, 0.82, dehydrated_amount)
	return Vector2(rx, ry)


func _build_oval_points(center: Vector2, tangent: Vector2, normal: Vector2, rx: float, ry: float, steps: int = 14) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(steps)
	for s in range(steps):
		var a := (float(s) / float(steps)) * TAU
		pts[s] = center + tangent * (cos(a) * rx) + normal * (sin(a) * ry)
	return pts


func _draw_body_segments() -> void:
	# Soft continuous convex body core ovals bridging adjacent segments so no pinched/concave gaps appear
	for i in range(4):
		var p_a := _to_canvas(seg_pos[i])
		var p_b := _to_canvas(seg_pos[i + 1])
		var r_a := _get_seg_radii(i)
		var r_b := _get_seg_radii(i + 1)
		var mid := (p_a + p_b) * 0.5
		var span := p_a - p_b
		var seg_t := span.normalized() if span.length_squared() > 0.001 else seg_tangent[i]
		var seg_n := (seg_normal[i] + seg_normal[i + 1]).normalized()
		if seg_n.length_squared() < 0.001:
			seg_n = seg_normal[i]
		var bridge_rx := maxf(span.length() * 0.62, 3.2 * body_scale)
		var bridge_ry := (r_a.y + r_b.y) * 0.46
		var bridge_pts := _build_oval_points(mid, seg_t, seg_n, bridge_rx, bridge_ry, 12)
		rig_canvas.draw_colored_polygon(bridge_pts, cuticle_base)

	# Individual plump pillow-like segments (back-to-front: 4 -> 0)
	for i in range(4, -1, -1):
		var c := _to_canvas(seg_pos[i])
		var r := _get_seg_radii(i)
		var t := seg_tangent[i]
		var n := seg_normal[i]
		var body_pts := _build_oval_points(c, t, n, r.x, r.y, 14)
		rig_canvas.draw_colored_polygon(body_pts, cuticle_base)

		# Soft ventral belly shadow
		var belly_c := c - n * (r.y * 0.34)
		var belly_pts := _build_oval_points(belly_c, t, n, r.x * 0.84, r.y * 0.56, 12)
		var belly_col := Color(fold_shadow.r, fold_shadow.g, fold_shadow.b, 0.42)
		rig_canvas.draw_colored_polygon(belly_pts, belly_col)


func _draw_inner_gut() -> void:
	var blend_w := clampf(gut_tint.a, 0.0, 1.0)
	var gut_col := base_gut_color.lerp(Color(gut_tint.r, gut_tint.g, gut_tint.b, maxf(base_gut_color.a, gut_tint.a * 0.92)), blend_w * 0.85)
	gut_col.a = clampf(lerpf(0.62, 0.78, blend_w) * (1.0 - curl_amount * 0.45), 0.15, 0.85)
	var curl_scale := 1.0 - curl_amount * 0.35

	# Overlapping convex rotated ovals across segments 1..3 so sharp C-bends never fail triangulation
	for i: int in [1, 2, 3]:
		var c := _to_canvas(seg_pos[i])
		var r := _get_seg_radii(i)
		var gut_pts := _build_oval_points(c, seg_tangent[i], seg_normal[i], r.x * 0.62 * curl_scale, r.y * 0.44 * curl_scale, 10)
		rig_canvas.draw_colored_polygon(gut_pts, gut_col)

	for pair_a: int in [1, 2]:
		var pair_b := pair_a + 1
		var mid := _to_canvas((seg_pos[pair_a] + seg_pos[pair_b]) * 0.5)
		var r_mid := (_get_seg_radii(pair_a) + _get_seg_radii(pair_b)) * 0.5
		var t_mid := (seg_tangent[pair_a] + seg_tangent[pair_b]).normalized()
		var n_mid := (seg_normal[pair_a] + seg_normal[pair_b]).normalized()
		var mid_pts := _build_oval_points(mid, t_mid, n_mid, r_mid.x * 0.50 * curl_scale, r_mid.y * 0.38 * curl_scale, 10)
		rig_canvas.draw_colored_polygon(mid_pts, gut_col)

	# Translucent granular storage cells drifting subtly around the gut inside segments 1..3
	var cell_alpha := storage_cell_color.a * (1.0 - curl_amount * 0.65)
	if cell_alpha > 0.04:
		var cell_col := Color(storage_cell_color.r, storage_cell_color.g, storage_cell_color.b, cell_alpha)
		for cell: Dictionary in _storage_cells:
			var s_idx: int = int(cell["seg_idx"])
			var ph: float = float(cell["phase"])
			var drift_t := sin(_time * 1.3 + ph) * 0.55
			var drift_n := cos(_time * 1.1 + ph * 0.7) * 0.45
			var c_pos := _to_canvas(seg_pos[s_idx]) + seg_tangent[s_idx] * ((float(cell["local_t"]) + drift_t) * body_scale * curl_scale) + seg_normal[s_idx] * ((float(cell["local_n"]) + drift_n) * body_scale * curl_scale)
			var c_rad := float(cell["radius"]) * body_scale * curl_scale
			var c_pts := _build_oval_points(c_pos, seg_tangent[s_idx], seg_normal[s_idx], c_rad, c_rad * 0.85, 8)
			rig_canvas.draw_colored_polygon(c_pts, cell_col)


func _draw_internal_buccal_apparatus() -> void:
	# Visible internal V-shaped glassy stylets + muscular pharynx bulb inside Segment 0 (NO eyes!)
	var retract := 1.0 - smoothstep(0.15, 0.85, curl_amount)
	if retract <= 0.08:
		return

	var head_c := _to_canvas(seg_pos[0])
	var t0 := seg_tangent[0]
	var n0 := seg_normal[0]
	var r0 := _get_seg_radii(0)

	var pierce_shift := 0.0
	if pierce_timer > 0.0:
		var p_norm := 1.0 - (pierce_timer / maxf(0.05, pierce_duration))
		pierce_shift = sin(clampf(p_norm, 0.0, 1.0) * PI) * 1.8 * body_scale

	# Muscular pharynx bulb near back of Segment 0 (pulses fast during feeding/PierceState)
	var pulse_speed := 20.0 if pharynx_pulse_timer > 0.0 else 4.0
	var pulse_amp := 0.24 if pharynx_pulse_timer > 0.0 else 0.05
	var pulse := 1.0 + pulse_amp * sin(_time * pulse_speed)
	var pharynx_center := head_c - t0 * (2.0 * body_scale * retract) + t0 * (pierce_shift * 0.4)
	var ph_col := Color(pharynx_color.r, pharynx_color.g, pharynx_color.b, pharynx_color.a * retract)
	var ph_pts := _build_oval_points(pharynx_center, t0, n0, 1.85 * body_scale * pulse * retract, 1.95 * body_scale * pulse * retract, 10)
	rig_canvas.draw_colored_polygon(ph_pts, ph_col)

	var lumen_col := Color(fold_shadow.r, fold_shadow.g, fold_shadow.b, 0.52 * retract)
	var lumen_pts := _build_oval_points(pharynx_center, t0, n0, 0.72 * body_scale * retract, 0.78 * body_scale * retract, 8)
	rig_canvas.draw_colored_polygon(lumen_pts, lumen_col)

	# Pair of glassy internal stylets forming a 'V' converging toward the oral pore
	var v_tip := head_c + t0 * (r0.x * 0.72 * retract + pierce_shift) - n0 * (r0.y * 0.08)
	var s_col := Color(stylet_internal_color.r, stylet_internal_color.g, stylet_internal_color.b, stylet_internal_color.a * retract)
	for side_sign: float in [-1.0, 1.0]:
		var wing_back := pharynx_center + t0 * (0.6 * body_scale) + n0 * (side_sign * 1.95 * body_scale * retract)
		rig_canvas.draw_line(wing_back, v_tip, s_col, 1.05 * body_scale, false)


func _draw_cuticle_folds_and_sheen() -> void:
	# Dorsal translucent amber cushion over gut + inter-segment skin folds + wet sheen
	for i in range(4, -1, -1):
		var c := _to_canvas(seg_pos[i])
		var r := _get_seg_radii(i)
		var t := seg_tangent[i]
		var n := seg_normal[i]

		# Warm translucent dorsal lobe
		var lobe_col := Color(cuticle_highlight.r, cuticle_highlight.g, cuticle_highlight.b, 0.54)
		var lobe_pts := _build_oval_points(c + n * (r.y * 0.28), t, n, r.x * 0.80, r.y * 0.56, 12)
		rig_canvas.draw_colored_polygon(lobe_pts, lobe_col)

		# Narrow dorsal wet sheen highlight
		var sheen_alpha := wet_sheen_color.a * (1.0 - curl_amount * 0.78) * (1.0 - dehydrated_amount * 0.65)
		if sheen_alpha > 0.04:
			var sheen_col := Color(wet_sheen_color.r, wet_sheen_color.g, wet_sheen_color.b, sheen_alpha)
			var sheen_pts := _build_oval_points(c + n * (r.y * 0.56), t, n, r.x * 0.54, maxf(0.85, r.y * 0.16), 10)
			rig_canvas.draw_colored_polygon(sheen_pts, sheen_col)

	# Deep organic transverse skin folds between segments (4 seams: 0-1, 1-2, 2-3, 3-4)
	var fold_col := Color(fold_shadow.r, fold_shadow.g, fold_shadow.b, 0.84)
	for g in range(4):
		var mid_pos := _to_canvas((seg_pos[g] + seg_pos[g + 1]) * 0.5)
		var n_mid := (seg_normal[g] + seg_normal[g + 1]).normalized()
		var t_mid := (seg_tangent[g] + seg_tangent[g + 1]).normalized()
		var ry_mid := (_get_seg_radii(g).y + _get_seg_radii(g + 1).y) * 0.5
		var crease := PackedVector2Array([
			mid_pos + n_mid * (ry_mid * 0.86) - t_mid * 0.4,
			mid_pos + n_mid * (ry_mid * 0.25) + t_mid * 0.7,
			mid_pos - n_mid * (ry_mid * 0.48) + t_mid * 0.3,
		])
		rig_canvas.draw_polyline(crease, fold_col, 1.35 * body_scale, false)

	# Extra concentric tun-pucker wrinkles when curled into a barrel
	if curl_amount > 0.30:
		var pucker_col := Color(fold_shadow.r, fold_shadow.g, fold_shadow.b, clampf((curl_amount - 0.30) * 1.1, 0.0, 0.75))
		var c2 := _to_canvas(seg_pos[2])
		var t2 := seg_tangent[2]
		var n2 := seg_normal[2]
		for off: float in [-2.2, 2.2]:
			var arc := PackedVector2Array([
				c2 + t2 * (off * body_scale) + n2 * (4.0 * body_scale),
				c2 + t2 * (off * 1.2 * body_scale),
				c2 + t2 * (off * body_scale) - n2 * (4.0 * body_scale),
			])
			rig_canvas.draw_polyline(arc, pucker_col, 1.2, false)


func _draw_oral_apparatus() -> void:
	# Strictly NO EYES — only the fleshy circular telescopic mouth opening & optional stylets
	var head_c := _to_canvas(seg_pos[0])
	var t0 := seg_tangent[0]
	var n0 := seg_normal[0]
	var r0 := _get_seg_radii(0)
	var retract := 1.0 - smoothstep(0.15, 0.85, curl_amount)
	if retract <= 0.05:
		return

	var thrust := 0.0
	if pierce_timer > 0.0:
		var p_norm := 1.0 - (pierce_timer / maxf(0.05, pierce_duration))
		thrust = sin(clampf(p_norm, 0.0, 1.0) * PI)

	var mouth_center := head_c + t0 * (r0.x * 0.92 * retract + thrust * 1.8 * body_scale) - n0 * (r0.y * 0.14)
	# Fleshy outer oral lip folds
	var lip_pts := _build_oval_points(mouth_center, t0, n0, 1.9 * body_scale * retract, 2.3 * body_scale * retract, 10)
	rig_canvas.draw_colored_polygon(lip_pts, cuticle_highlight)

	# Concentric inner ring & dark circular mouth pore
	var ring_pts := _build_oval_points(mouth_center + t0 * (0.4 * body_scale), t0, n0, 1.25 * body_scale * retract, 1.55 * body_scale * retract, 10)
	rig_canvas.draw_colored_polygon(ring_pts, fold_shadow)

	var pore_pts := _build_oval_points(mouth_center + t0 * (0.65 * body_scale), t0, n0, 0.75 * body_scale * retract, 0.95 * body_scale * retract, 8)
	rig_canvas.draw_colored_polygon(pore_pts, outline_color)

	# Needle-like oral stylets thrust out during PierceState
	if pierce_timer > 0.0:
		var ext := thrust * 6.5 * body_scale
		if ext > 0.4:
			var stylet_origin := mouth_center + t0 * (0.5 * body_scale)
			for side_sign: float in [-1.0, 1.0]:
				var s_base := stylet_origin + n0 * (side_sign * 0.55 * body_scale)
				var s_tip := stylet_origin + t0 * ext + n0 * (side_sign * 0.95 * body_scale)
				rig_canvas.draw_line(s_base, s_tip, claw_color, 1.1 * body_scale, false)


func _draw_leg(leg: Dictionary, is_far: bool) -> void:
	var retract := smoothstep(0.18, 0.88, curl_amount)
	if retract >= 0.96:
		return

	var pair_idx: int = int(leg["pair_idx"])
	var seg_idx: int = int(leg["seg_idx"])
	var hip_w := _compute_hip_pos(leg)
	var foot_w: Vector2 = leg["foot_world_pos"]

	var hip := _to_canvas(hip_w)
	var foot := _to_canvas(foot_w)
	var leg_vec := foot - hip
	var dist := leg_vec.length()
	if dist < 0.7:
		return

	var nrm := seg_normal[seg_idx]
	var tang := seg_tangent[seg_idx]
	var leg_dir := leg_vec / dist
	dist = minf(dist, leg_length * 1.18 * body_scale)
	foot = hip + leg_dir * dist
	var perp := Vector2(-leg_dir.y, leg_dir.x)

	# Fleshy mid-joint knee with slight organic bend (rear anchor bends backward!)
	var knee_bend := (-1.1 if pair_idx == 3 else 0.9) * body_scale
	var knee := hip.lerp(foot, 0.54) + tang * knee_bend + nrm * (0.6 * body_scale)

	var far_tint := Color(0.68, 0.65, 0.62, 1.0) if is_far else Color.WHITE
	var upper_col := cuticle_base * far_tint
	upper_col.a = cuticle_base.a * (1.0 - retract * 0.5)
	var lower_col := leg_glass_color * far_tint
	lower_col.a = leg_glass_color.a * (1.0 - retract * 0.5)
	var crease_col := fold_shadow * far_tint
	crease_col.a = 0.72 * (1.0 - retract * 0.5)
	var c_col := claw_color * far_tint
	c_col.a = claw_color.a * (1.0 - retract * 0.7)

	var hip_hw := (leg_thickness * 0.56) * body_scale * (1.0 - retract * 0.6)
	var knee_hw := (leg_thickness * 0.40) * body_scale * (1.0 - retract * 0.6)
	var ankle_hw := (leg_thickness * 0.25) * body_scale * (1.0 - retract * 0.6)

	# Upper fleshy conical segment (hip -> knee)
	var upper_quad := PackedVector2Array([
		hip + perp * hip_hw,
		hip - perp * hip_hw,
		knee - perp * knee_hw,
		knee + perp * knee_hw,
	])
	rig_canvas.draw_colored_polygon(upper_quad, upper_col)

	# Lower milky-glassy segment (knee -> foot)
	var lower_quad := PackedVector2Array([
		knee + perp * knee_hw,
		knee - perp * knee_hw,
		foot - perp * ankle_hw,
		foot + perp * ankle_hw,
	])
	rig_canvas.draw_colored_polygon(lower_quad, lower_col)

	# Subtle joint wrinkle across knee
	rig_canvas.draw_line(knee + perp * (knee_hw * 0.9), knee - perp * (knee_hw * 0.9), crease_col, 1.0, false)

	# 2-3 distinct curved hooked claws (pazurki jak haczyki) curling inward toward grip surface
	var claw_dir_base := (tang * (-0.50 if pair_idx == 3 else 0.42) - nrm * 0.88).normalized()
	var claw_angles := [-0.42, 0.02, 0.46] if (pair_idx == 3 or not is_far) else [-0.28, 0.28]
	var hook_bend := 1.02 * (-1.0 if pair_idx == 3 else 1.0)
	var c_len := claw_length * body_scale * (1.0 - retract)
	if c_len > 0.35:
		for ang: float in claw_angles:
			var c_dir := claw_dir_base.rotated(ang)
			var c_mid := foot + c_dir * (c_len * 0.60)
			var c_tip := c_mid + c_dir.rotated(hook_bend) * (c_len * 0.58)
			rig_canvas.draw_polyline(PackedVector2Array([foot, c_mid, c_tip]), c_col, 1.0, false)
