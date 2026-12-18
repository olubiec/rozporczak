class_name TardigradeRig
extends Node2D
## Compact, spring-stiff tardigrade ("water bear") rig.
##
## BODY: a single spine of 5 nodes (0 head, 1-3 trunk, 4 rear) with FIXED link
## lengths. Only the joint angles move - driven by critically-damped springs and
## hard-clamped - so the body can conform to the ground, arch into a "C" at an
## edge, lift its head to feel around or tuck into a tun, but it can never sag,
## stretch or drape like a worm. Gait "waddle" is limited to ~1 px of squash.
##
## RENDERING: everything is rasterised at native resolution into a SubViewport
## as ONE opaque silhouette (spine strip with elliptical head/rear caps + legs).
## `tardigrade_pixel.gdshader` then adds a single 1 px outline around the union,
## a wet dorsal rim, the matte tun palette and the dehydration tint.
## Pixels drawn with alpha ~0.6 (claws) are displayed opaque but never outlined.

const NODE_COUNT := 5
const SPINE_SAMPLES := 32 # 8 samples per segment -> folds land exactly on samples
const CAP_SAMPLES := 6
const CANVAS_CENTER := Vector2(40.0, 50.0) # where the ground contact point maps inside the SubViewport
const VIEWPORT_HALF := Vector2(40.0, 40.0)
const SOFT_ALPHA := 0.6

# Per-node shape multipliers (0 head, 1-3 trunk, 4 rear).
const NODE_TOP: Array[float] = [0.8, 0.97, 1.0, 0.97, 0.84]
const NODE_BELLY: Array[float] = [0.8, 0.98, 1.0, 0.98, 0.86]
const NODE_BELLY_LIFT: Array[float] = [0.9, 0.1, 0.0, 0.1, 0.5]
const FOLD_WEIGHT: Array[float] = [1.5, 1.0, 1.0, 0.9] # neck, trunk1/2, trunk2/3, trunk3/rear
const LEG_REST_BIAS: Array[float] = [1.3, 0.4, -0.5, 0.0] # pair 3 uses rear_leg_reach_back
const LEG_SWIM_BIAS: Array[float] = [0.45, 0.12, -0.2, -0.95]
const LEG_PHASE: Array[float] = [0.0, 2.4, 4.7, 1.2, 3.5, 5.8, 1.9, 0.6]
# Translucent storage cells seen through the cuticle: (spine s, height fraction).
const STORAGE_CELLS: Array[Vector2] = [Vector2(1.35, -0.28), Vector2(2.2, 0.05), Vector2(2.95, -0.3)]

@export_group("Shape")
@export_range(0.6, 1.6, 0.05) var body_scale: float = 1.0
@export_range(3.0, 6.0, 0.1) var segment_spacing: float = 4.0
@export_range(4.0, 9.0, 0.1) var dorsal_radius: float = 6.3
@export_range(3.0, 8.0, 0.1) var belly_radius: float = 5.3
@export_range(0.4, 1.0, 0.02) var head_size: float = 1.0 ## multiplies NODE_TOP/BELLY of the head
@export_range(0.4, 1.2, 0.02) var rear_size: float = 1.0 ## multiplies NODE_TOP/BELLY of the rear
@export_range(0.6, 1.3, 0.02) var head_cap_ratio: float = 0.82
@export_range(0.6, 1.3, 0.02) var rear_cap_ratio: float = 0.85
@export_range(0.2, 1.0, 0.05) var head_bluntness: float = 0.45 ## < 1 = rounder, blunter front
@export_range(0.2, 1.0, 0.05) var rear_bluntness: float = 0.55
@export_range(1.0, 6.0, 0.1) var belly_clearance: float = 3.6
@export_range(0.0, 1.5, 0.05) var fold_depth: float = 0.4
@export_range(0.5, 3.0, 0.1) var snout_length: float = 1.5
@export_range(0.8, 2.2, 0.1) var snout_radius: float = 1.5
@export_range(0.0, 3.0, 0.1) var head_telescope_range: float = 1.6

@export_group("Legs")
@export_range(3.0, 9.0, 0.1) var leg_length: float = 6.4
@export_range(1.2, 3.0, 0.05) var leg_hip_radius: float = 2.05
@export_range(0.8, 2.2, 0.05) var leg_foot_radius: float = 1.4
@export_range(0.0, 3.0, 0.1) var far_leg_offset: float = 1.5
@export_range(0.0, 6.0, 0.1) var rear_leg_reach_back: float = 3.4
@export_range(0.5, 2.5, 0.1) var claw_length: float = 1.4

@export_group("Stiffness")
@export_range(4.0, 40.0, 0.5) var spine_stiffness: float = 16.0 ## natural frequency of the joint springs (rad/s)
@export_range(0.3, 1.2, 0.02) var spine_damping: float = 0.78 ## < 1 gives a tiny jelly-bear rebound
@export_range(0.0, 30.0, 0.5) var max_front_bend_deg: float = 16.0
@export_range(0.0, 30.0, 0.5) var max_back_bend_deg: float = 12.0
@export_range(4.0, 30.0, 0.5) var tilt_stiffness: float = 12.0
@export_range(0.0, 60.0, 1.0) var max_tilt_deg: float = 42.0 ## hard limit of whole-body slope tilt on land

@export_group("Gait")
@export_range(2.0, 8.0, 0.1) var step_trigger_distance: float = 4.0
@export_range(0.0, 3.0, 0.1) var step_lead: float = 1.6
@export_range(0.06, 0.4, 0.01) var step_duration: float = 0.15
@export_range(0.5, 3.0, 0.1) var step_lift_height: float = 1.5
@export_range(0.0, 2.0, 0.1) var waddle_squash_px: float = 1.0
@export_range(0.0, 1.5, 0.1) var waddle_bob_px: float = 0.5
@export_range(0.0, 4.0, 0.1) var waddle_rock_deg: float = 1.4
@export_range(3.0, 10.0, 0.1) var stride_length: float = 6.0
@export_range(0.1, 0.5, 0.01) var turn_duration: float = 0.2

@export_group("Feeling & Swimming")
@export_range(0.0, 30.0, 0.5) var probe_lift_deg: float = 12.0
@export_range(0.3, 4.0, 0.1) var probe_sway_speed: float = 1.6
@export_range(0.2, 4.0, 0.1) var idle_probe_delay: float = 1.4
@export_range(0.5, 6.0, 0.1) var swim_paddle_speed: float = 2.4
@export_range(0.0, 60.0, 1.0) var swim_max_pitch_deg: float = 32.0
@export_range(0.0, 8.0, 0.1) var swim_undulation_deg: float = 3.0

@export_group("Colours")
@export var cuticle_base: Color = Color("d98a36")
@export var cuticle_light: Color = Color("f2bc63")
@export var wet_sheen: Color = Color("fff0c2")
@export var fold_light: Color = Color("f6cd84")
@export var fold_shadow: Color = Color("a9581f")
@export var belly_shade: Color = Color("b9692b")
@export var deep_shade: Color = Color("8f4a1e")
@export var outline_color: Color = Color("3e1d0e")
@export var snout_color: Color = Color("e9a24f")
@export var leg_color: Color = Color("e2a058")
@export var leg_light: Color = Color("f2c88a")
@export var leg_edge: Color = Color("9c5022")
@export var leg_tip_color: Color = Color("edd8b5")
@export var claw_color: Color = Color("fff5dc")
@export var gut_base: Color = Color("b26a28")
@export var storage_cell_color: Color = Color("f7d28c")
@export var stylet_color: Color = Color("fff0c2")
@export var pharynx_color: Color = Color("c27531")
@export var tun_base_color: Color = Color("a8622a")
@export var tun_shadow_color: Color = Color("6e3816")
@export var tun_light_color: Color = Color("c98a45")

@export_group("Rendering")
@export_range(0.0, 1.0, 0.05) var scene_light_influence: float = 0.4 ## how much the scene CanvasModulate darkens the hero
@export_range(0.5, 1.0, 0.01) var body_opacity: float = 1.0
@export var display_z_index: int = 3

# --- Public state (read by states / HUD) ---
var curl_amount: float = 0.0
var curl_target: float = 0.0
var dehydrated_amount: float = 0.0
var is_dehydrated: bool = false
var gut_tint: Color = Color(0.494, 0.659, 0.306, 0.0)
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
var legs: Array[Dictionary] = []

# --- Internal pose ---
var _player: CharacterBody2D = null
var _anim_mode: StringName = &"idle"
var _swim_heading: Vector2 = Vector2.RIGHT
var _time: float = 0.0
var _initialized: bool = false
var _root: Vector2 = Vector2.ZERO # world ground-contact point under the trunk centre
var _up: Vector2 = Vector2.UP # world dorsal direction (unit)
var _fwd: Vector2 = Vector2.RIGHT # world forward direction (unit)
var _up_angle: float = 0.0
var _up_angle_vel: float = 0.0
var _bend: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _bend_vel: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
var _gait_phase: float = 0.0
var _walk_weight: float = 0.0
var _idle_time: float = 0.0
var _turn_t: float = 1.0
var _swim_phase: float = 0.0
var _swim_blend: float = 0.0
var _curl_e: float = 0.0

var _nodes: Array[Vector2] = []
var _node_rt: Array[float] = []
var _node_rb: Array[float] = []
# Sample arrays along the whole body, head tip -> rear tip, in body-local space
# (x = forward, y = dorsal). Index CAP_SAMPLES + k is spine sample k (s = k / 8).
var _sc: PackedVector2Array = PackedVector2Array()
var _sn: PackedVector2Array = PackedVector2Array()
var _st: PackedVector2Array = PackedVector2Array()
var _srt: PackedFloat32Array = PackedFloat32Array()
var _srb: PackedFloat32Array = PackedFloat32Array()
var _ambient_node: CanvasModulate = null
var _ambient_searched: bool = false

@onready var sub_viewport: SubViewport = $SubViewport
@onready var rig_canvas: Node2D = $SubViewport/RigCanvas
@onready var rig_display: Sprite2D = $RigDisplay


func _ready() -> void:
	if rig_display != null and sub_viewport != null:
		rig_display.texture = sub_viewport.get_texture()
		rig_display.z_index = display_z_index
	if rig_canvas != null and not rig_canvas.draw.is_connected(_on_canvas_draw):
		rig_canvas.draw.connect(_on_canvas_draw)
	_init_data()


# ---------------------------------------------------------------------------
# Public API (used by Player and the state machine)
# ---------------------------------------------------------------------------

func setup(owner_player: CharacterBody2D) -> void:
	_player = owner_player
	_init_data()
	snap_to_player()


func snap_to_player() -> void:
	if _player == null:
		return
	_init_data()
	_root = _player.global_position
	_up_angle = 0.0
	_up_angle_vel = 0.0
	_update_frame_vectors()
	for i in range(NODE_COUNT):
		_bend[i] = 0.0
		_bend_vel[i] = 0.0
	_turn_t = 1.0
	_build_pose()
	for leg in legs:
		var foot := _rest_foot_world(leg)
		leg["foot"] = foot
		leg["start"] = foot
		leg["target"] = foot
		leg["prog"] = 1.0
		leg["grounded"] = true
	_initialized = true


func set_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.002:
		return
	var norm := dir.normalized()
	_swim_heading = norm
	if absf(norm.x) > 0.05:
		var new_dir := -1.0 if norm.x < 0.0 else 1.0
		if not is_equal_approx(new_dir, facing_dir_x):
			facing_dir_x = new_dir
			if _initialized:
				_turn_t = 0.0
				_update_frame_vectors()
				_restep_all_legs()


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
	pharynx_pulse_timer = maxf(0.9, pierce_duration + 0.55)


func set_water_grip(gripping: bool, surface_pos: Vector2 = Vector2.ZERO, surface_normal: Vector2 = Vector2.UP) -> void:
	is_water_gripping = gripping
	water_grip_point = surface_pos
	water_grip_normal = surface_normal.normalized() if surface_normal.length_squared() > 0.001 else Vector2.UP


# ---------------------------------------------------------------------------
# Simulation
# ---------------------------------------------------------------------------

func _init_data() -> void:
	if _nodes.size() == NODE_COUNT and legs.size() == 8:
		return
	_nodes.resize(NODE_COUNT)
	_node_rt.resize(NODE_COUNT)
	_node_rb.resize(NODE_COUNT)
	for i in range(NODE_COUNT):
		_nodes[i] = Vector2.ZERO
		_node_rt[i] = 1.0
		_node_rb[i] = 1.0
	legs.clear()
	for idx in range(8):
		legs.append({
			"pair": idx % 4,
			"far": idx >= 4,
			"phase": LEG_PHASE[idx],
			"foot": Vector2.ZERO,
			"start": Vector2.ZERO,
			"target": Vector2.ZERO,
			"prog": 1.0,
			"grounded": true,
		})


func _physics_process(delta: float) -> void:
	if _player == null or not is_inside_tree():
		return
	if not _initialized:
		snap_to_player()
	if _root.distance_to(_player.global_position) > 48.0:
		snap_to_player() # teleports: respawn, shelter reset, wind blow-away

	_time += delta
	pierce_timer = maxf(0.0, pierce_timer - delta)
	pharynx_pulse_timer = maxf(0.0, pharynx_pulse_timer - delta)
	curl_amount = move_toward(curl_amount, curl_target, delta * (3.0 if curl_target > curl_amount else 2.2))
	_curl_e = smoothstep(0.0, 1.0, curl_amount)
	dehydrated_amount = move_toward(dehydrated_amount, 1.0 if is_dehydrated else 0.0, delta * 2.5)
	_turn_t = minf(1.0, _turn_t + delta / maxf(0.05, turn_duration))

	var swimming := _is_swimming_mode()
	_swim_blend = move_toward(_swim_blend, 1.0 if swimming else 0.0, delta * 4.0)
	var vel := _player.velocity
	var grounded := _player.is_on_floor()

	# --- Gait bookkeeping ---
	var walking := not swimming and grounded and absf(vel.x) > 3.0 and curl_amount < 0.2
	_walk_weight = move_toward(_walk_weight, 1.0 if walking else 0.0, delta * 5.0)
	if walking:
		_gait_phase += delta * absf(vel.x) / maxf(1.0, stride_length) * TAU
		_idle_time = 0.0
	else:
		_idle_time += delta
	if swimming:
		_swim_phase += delta * swim_paddle_speed * (1.35 if is_water_gripping else 1.0)

	# --- Whole-body orientation (spring on the dorsal angle) ---
	var target_angle := 0.0
	if swimming:
		var h := _swim_heading if _swim_heading.length_squared() > 0.01 else Vector2(facing_dir_x, 0.0)
		var pitch := clampf(atan2(-h.y, maxf(absf(h.x), 0.2)), -deg_to_rad(swim_max_pitch_deg), deg_to_rad(swim_max_pitch_deg))
		pitch *= clampf(vel.length() / 20.0, 0.0, 1.0)
		target_angle = -pitch * facing_dir_x # nose up when heading up
	elif grounded:
		target_angle = _ground_tilt_angle()
	target_angle += deg_to_rad(waddle_rock_deg) * sin(_gait_phase) * _walk_weight * facing_dir_x
	var s := _spring(_up_angle, _up_angle_vel, target_angle, tilt_stiffness, 1.0, delta)
	var tilt_lim := deg_to_rad(max_tilt_deg if not swimming else maxf(max_tilt_deg, swim_max_pitch_deg))
	_up_angle = clampf(s.x, -tilt_lim, tilt_lim)
	_up_angle_vel = s.y
	_update_frame_vectors()

	# --- Root: ground point (land) or around the collision centre (water) ---
	var land_root := _player.global_position
	var body_center_h := (belly_clearance + belly_radius) * body_scale
	var water_root := _player.global_position + Vector2(0.0, -5.5) - _up * body_center_h
	_root = land_root.lerp(water_root, _swim_blend)

	# --- Joint targets ---
	var k := body_scale
	var reach := 2.0 * segment_spacing * k
	var front_target := 0.0
	var back_target := 0.0
	var space := get_world_2d().direct_space_state
	is_at_ledge = false

	if not swimming and grounded:
		var gf := _ground_height_local(space, reach + 2.0 * k)
		var gb := _ground_height_local(space, -reach)
		if gf > -50.0:
			front_target = atan2(gf, reach)
		else:
			front_target = -deg_to_rad(max_front_bend_deg) * 0.6 # gentle "C" over an edge
			is_at_ledge = curl_amount < 0.15 and not is_dehydrated
		if gb > -50.0:
			back_target = -atan2(gb, reach)
		front_target = clampf(front_target, -deg_to_rad(max_front_bend_deg), deg_to_rad(max_front_bend_deg))
		back_target = clampf(back_target, -deg_to_rad(max_back_bend_deg), deg_to_rad(max_back_bend_deg))

	# Blind feeling: head rises and sways while idle or at a ledge.
	var idle_land := not swimming and grounded and _walk_weight < 0.1 and curl_amount < 0.1 and not is_dehydrated and pierce_timer <= 0.0
	var probe_goal := 0.0
	if is_at_ledge:
		probe_goal = 1.0
	elif idle_land and _idle_time > idle_probe_delay:
		probe_goal = 0.6 * clampf(0.5 + 0.8 * sin(_time * 0.55), 0.0, 1.0)
	probe_weight = move_toward(probe_weight, probe_goal, delta * 1.8)
	var probe_lift := deg_to_rad(probe_lift_deg) * probe_weight * (0.65 + 0.35 * sin(_time * probe_sway_speed))

	# Telescopic mouth cone.
	var tele_goal := 0.0
	if pierce_timer > 0.0:
		tele_goal = head_telescope_range
	elif probe_weight > 0.2:
		tele_goal = head_telescope_range * 0.45 * probe_weight
	elif _walk_weight > 0.5 or swimming:
		tele_goal = head_telescope_range * 0.2
	tele_goal = lerpf(tele_goal, -1.0, _curl_e)
	head_telescope = move_toward(head_telescope, tele_goal, delta * (16.0 if pierce_timer > 0.0 else 6.0))

	var pierce_dip := 0.0
	if pierce_timer > 0.0:
		pierce_dip = -deg_to_rad(6.0) * sin(PI * (1.0 - pierce_timer / pierce_duration))

	var swim_wave := 0.0
	if swimming:
		swim_wave = deg_to_rad(swim_undulation_deg) * sin(_swim_phase * 0.8)

	var tuck := deg_to_rad(16.0) * _curl_e
	var front_total := front_target * (1.0 - _curl_e) + probe_lift + pierce_dip + swim_wave - tuck
	var back_total := back_target * (1.0 - _curl_e) + swim_wave * 0.8 + tuck
	var lim_f := deg_to_rad(max_front_bend_deg + probe_lift_deg + 8.0)
	var lim_b := deg_to_rad(max_back_bend_deg + 8.0)
	front_total = clampf(front_total, -lim_f, lim_f)
	back_total = clampf(back_total, -lim_b, lim_b)

	# Distribute over the two joints on each side, spring them, then HARD clamp.
	var targets: Array[float] = [front_total * 0.45, front_total * 0.55, 0.0, back_total * 0.55, back_total * 0.45]
	for i in range(NODE_COUNT):
		if i == 2:
			continue
		var r := _spring(_bend[i], _bend_vel[i], targets[i], spine_stiffness, spine_damping, delta)
		var lim := lim_f * 0.6 if i < 2 else lim_b * 0.6
		_bend[i] = clampf(r.x, -lim, lim)
		_bend_vel[i] = r.y

	_build_pose()
	_update_legs(delta, swimming)


func _process(_delta: float) -> void:
	if _player == null or not _initialized:
		return
	if rig_display != null:
		rig_display.global_position = _root.round() + (VIEWPORT_HALF - CANVAS_CENTER)
		rig_display.global_rotation = 0.0
		rig_display.global_scale = Vector2.ONE
		var mat := rig_display.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter(&"outline_color", outline_color)
			mat.set_shader_parameter(&"rim_shade_color", deep_shade)
			mat.set_shader_parameter(&"rim_light_color", wet_sheen)
			mat.set_shader_parameter(&"tun_base_color", tun_base_color)
			mat.set_shader_parameter(&"tun_shadow_color", tun_shadow_color)
			mat.set_shader_parameter(&"tun_light_color", tun_light_color)
			mat.set_shader_parameter(&"tun_dryness", _curl_e)
			mat.set_shader_parameter(&"dehydrated_amount", dehydrated_amount)
			mat.set_shader_parameter(&"ambient_tint", _get_ambient_tint())
			mat.set_shader_parameter(&"ambient_influence", scene_light_influence)
			mat.set_shader_parameter(&"opacity", body_opacity)
	if rig_canvas != null:
		rig_canvas.queue_redraw()


func _is_swimming_mode() -> bool:
	if curl_amount > 0.25 or is_dehydrated or _anim_mode == &"curl" or _anim_mode == &"tun":
		return false
	if _anim_mode == &"swim":
		return true
	if _player.has_method("is_in_water"):
		return bool(_player.call("is_in_water"))
	return false


func _spring(x: float, v: float, target: float, freq: float, zeta: float, dt: float) -> Vector2:
	var a := freq * freq * (target - x) - 2.0 * zeta * freq * v
	var nv := v + a * dt
	return Vector2(x + nv * dt, nv)


func _update_frame_vectors() -> void:
	_up = Vector2(sin(_up_angle), -cos(_up_angle))
	_fwd = Vector2(-_up.y, _up.x) if facing_dir_x >= 0.0 else Vector2(_up.y, -_up.x)


func _l2w(p: Vector2) -> Vector2:
	return _root + _fwd * p.x + _up * p.y


func _l2c(p: Vector2) -> Vector2:
	return CANVAS_CENTER + _fwd * p.x + _up * p.y


func _w2c(w: Vector2) -> Vector2:
	return CANVAS_CENTER + (w - _root)


func _raycast(space: PhysicsDirectSpaceState2D, from_pt: Vector2, to_pt: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(from_pt, to_pt, 1)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return space.intersect_ray(query)


## Whole-body tilt from two vertical probes under the front and rear of the
## body (robust on convex corners where the single floor normal is extreme).
## At a ledge (no ground in front) the body stays level and feels forward.
func _ground_tilt_angle() -> float:
	var space := get_world_2d().direct_space_state
	var half := 1.6 * segment_spacing * body_scale
	var base := _player.global_position
	var hits: Array[Vector2] = []
	for side in [-1.0, 1.0]:
		var o: Vector2 = base + Vector2(float(side) * half, -12.0 * body_scale)
		var res := _raycast(space, o, o + Vector2(0.0, 24.0 * body_scale))
		hits.append(res["position"] if not res.is_empty() else Vector2.INF)
	var lim := deg_to_rad(max_tilt_deg)
	if hits[0] != Vector2.INF and hits[1] != Vector2.INF:
		var d := hits[1] - hits[0]
		return clampf(atan2(d.y, d.x), -lim, lim)
	var n := _player.get_floor_normal()
	return clampf(atan2(n.x, -n.y), -lim * 0.4, lim * 0.4)


## Ground height (along the dorsal axis) under body-local x, or -100 if none.
func _ground_height_local(space: PhysicsDirectSpaceState2D, local_x: float) -> float:
	var origin := _root + _fwd * local_x + _up * (10.0 * body_scale)
	var res := _raycast(space, origin, origin - _up * (20.0 * body_scale))
	if res.is_empty():
		return -100.0
	return clampf((res["position"] - _root).dot(_up), -8.0, 8.0)


# ---------------------------------------------------------------------------
# Pose construction (body-local space)
# ---------------------------------------------------------------------------

func _build_pose() -> void:
	var k := body_scale
	var c := _curl_e
	var dry := dehydrated_amount
	var squash := waddle_squash_px * _walk_weight * (0.5 - 0.5 * cos(2.0 * _gait_phase))
	var breath := 0.3 * sin(_time * 2.1) * (1.0 - _walk_weight) * (1.0 - c) * (1.0 - _swim_blend)
	var bob := waddle_bob_px * _walk_weight * (0.5 + 0.5 * sin(2.0 * _gait_phase + 0.8))
	var gap := segment_spacing * k * lerpf(1.0, 0.5, c) - squash * 0.25 * k
	if _turn_t < 1.0:
		gap *= 1.0 - 0.16 * sin(PI * _turn_t)
	var size_mul := (1.0 + 0.1 * c) * (1.0 - 0.07 * dry)
	var bulge := 1.0 + squash * 0.035 + breath * 0.05

	var rest: Array[Vector2] = []
	rest.resize(NODE_COUNT)
	for i in range(NODE_COUNT):
		var top_m := NODE_TOP[i]
		var bel_m := NODE_BELLY[i]
		if i == 0:
			top_m *= head_size
			bel_m *= head_size
		elif i == 4:
			top_m *= rear_size
			bel_m *= rear_size
		if i == 0 or i == 4:
			top_m = lerpf(top_m, 0.86, c)
			bel_m = lerpf(bel_m, 0.86, c)
		_node_rt[i] = dorsal_radius * k * top_m * size_mul * bulge
		_node_rb[i] = belly_radius * k * bel_m * size_mul * bulge
		var h := lerpf(belly_clearance * k, 0.5 * k, c) + _node_rb[i] + NODE_BELLY_LIFT[i] * k * (1.0 - c) + bob
		var link := gap * (0.92 if i == 0 else (0.96 if i == 4 else 1.0))
		var x := 0.0
		if i < 2:
			x = gap * float(1 - i) + link if i == 0 else gap
		elif i > 2:
			x = -gap if i == 3 else -gap - link
		rest[i] = Vector2(x, h)

	var lunge := 0.0
	if pierce_timer > 0.0:
		lunge = 0.9 * k * sin(PI * (1.0 - pierce_timer / pierce_duration))

	# Rigid chain from the trunk centre outwards: fixed lengths, only angles bend.
	_nodes[2] = rest[2] + Vector2(lunge, 0.0)
	_nodes[1] = _nodes[2] + (rest[1] - rest[2]).rotated(_bend[1])
	_nodes[0] = _nodes[1] + (rest[0] - rest[1]).rotated(_bend[1] + _bend[0])
	_nodes[3] = _nodes[2] + (rest[3] - rest[2]).rotated(_bend[3])
	_nodes[4] = _nodes[3] + (rest[4] - rest[3]).rotated(_bend[3] + _bend[4])

	_sample_body()


func _node_at(i: int) -> Vector2:
	if i < 0:
		return _nodes[0] * 2.0 - _nodes[1]
	if i >= NODE_COUNT:
		return _nodes[NODE_COUNT - 1] * 2.0 - _nodes[NODE_COUNT - 2]
	return _nodes[i]


func _radius_at(arr: Array[float], i: int) -> float:
	return arr[clampi(i, 0, NODE_COUNT - 1)]


func _cr(p0: float, p1: float, p2: float, p3: float, t: float) -> float:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)


func _cr_v(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	return Vector2(_cr(p0.x, p1.x, p2.x, p3.x, t), _cr(p0.y, p1.y, p2.y, p3.y, t))


func _fold_dip(s: float) -> float:
	var dip := 0.0
	for b in range(4):
		var d := (s - (float(b) + 0.5)) / 0.14
		dip += FOLD_WEIGHT[b] * exp(-d * d)
	var depth := fold_depth * body_scale * (1.0 + 1.2 * _curl_e + 0.6 * dehydrated_amount)
	return dip * depth


func _sample_body() -> void:
	var total := CAP_SAMPLES * 2 + SPINE_SAMPLES + 1
	_sc.resize(total)
	_sn.resize(total)
	_st.resize(total)
	_srt.resize(total)
	_srb.resize(total)

	for k in range(SPINE_SAMPLES + 1):
		var s := float(k) * 4.0 / float(SPINE_SAMPLES)
		var i := mini(int(floor(s)), 3)
		var t := s - float(i)
		var p := _cr_v(_node_at(i - 1), _node_at(i), _node_at(i + 1), _node_at(i + 2), t)
		var p_eps := _cr_v(_node_at(i - 1), _node_at(i), _node_at(i + 1), _node_at(i + 2), minf(t + 0.02, 1.0))
		var p_bak := _cr_v(_node_at(i - 1), _node_at(i), _node_at(i + 1), _node_at(i + 2), maxf(t - 0.02, 0.0))
		var tang := (p_bak - p_eps).normalized() # pointing forward (towards the head)
		if tang.length_squared() < 0.5:
			tang = Vector2.RIGHT
		var rt := _cr(_radius_at(_node_rt, i - 1), _radius_at(_node_rt, i), _radius_at(_node_rt, i + 1), _radius_at(_node_rt, i + 2), t)
		var rb := _cr(_radius_at(_node_rb, i - 1), _radius_at(_node_rb, i), _radius_at(_node_rb, i + 1), _radius_at(_node_rb, i + 2), t)
		var dip := _fold_dip(s)
		var idx := CAP_SAMPLES + k
		_sc[idx] = p
		_st[idx] = tang
		_sn[idx] = Vector2(-tang.y, tang.x)
		_srt[idx] = maxf(0.6, rt - dip)
		_srb[idx] = maxf(0.6, rb - dip * 0.35)

	# Elliptical caps: head (front) and rear.
	var h_idx := CAP_SAMPLES
	var r_idx := CAP_SAMPLES + SPINE_SAMPLES
	var head_len := 0.5 * (_srt[h_idx] + _srb[h_idx]) * head_cap_ratio
	var rear_len := 0.5 * (_srt[r_idx] + _srb[r_idx]) * rear_cap_ratio
	for j in range(CAP_SAMPLES):
		var phi := float(j) / float(CAP_SAMPLES) * PI * 0.5
		# Head cap: j = 0 is the tip.
		_sc[j] = _sc[h_idx] + _st[h_idx] * (head_len * cos(phi))
		_st[j] = _st[h_idx]
		_sn[j] = _sn[h_idx]
		var hb := pow(sin(phi), head_bluntness)
		_srt[j] = _srt[h_idx] * hb
		_srb[j] = _srb[h_idx] * hb
		# Rear cap: last index is the tip.
		var ri := total - 1 - j
		_sc[ri] = _sc[r_idx] - _st[r_idx] * (rear_len * cos(phi))
		_st[ri] = _st[r_idx]
		_sn[ri] = _sn[r_idx]
		var rbl := pow(sin(phi), rear_bluntness)
		_srt[ri] = _srt[r_idx] * rbl
		_srb[ri] = _srb[r_idx] * rbl


## Body-local point at (fractional) sample index `fi`, at height fraction `f`
## (+1 = dorsal edge, -1 = belly edge).
func _bp(fi: float, f: float) -> Vector2:
	var n := _sc.size()
	var i0 := clampi(int(floor(fi)), 0, n - 1)
	var i1 := mini(i0 + 1, n - 1)
	var t := clampf(fi - float(i0), 0.0, 1.0)
	var c := _sc[i0].lerp(_sc[i1], t)
	var nr := _sn[i0].lerp(_sn[i1], t)
	var r := lerpf(_srt[i0], _srt[i1], t) if f >= 0.0 else lerpf(_srb[i0], _srb[i1], t)
	return c + nr * (f * r)


func _spine_index(s: float) -> float:
	return float(CAP_SAMPLES) + s * float(SPINE_SAMPLES) / 4.0


func _hip_local(pair: int, far: bool) -> Vector2:
	var node := 4 if pair == 3 else pair + 1
	var idx := int(_spine_index(float(node)))
	var p := _sc[idx]
	var t := _st[idx]
	var n := _sn[idx]
	var hip: Vector2
	if pair == 3:
		hip = p - t * (_srb[idx] * 0.45) - n * (_srb[idx] * 0.5)
	else:
		hip = p - n * (_srb[idx] * 0.55) + t * (0.3 * body_scale)
	if far:
		hip += t * (far_leg_offset * body_scale) + n * (0.9 * body_scale)
	return hip


func _leg_bias(pair: int) -> float:
	if pair == 3:
		return -rear_leg_reach_back * body_scale
	return LEG_REST_BIAS[pair] * body_scale


func _rest_foot_world(leg: Dictionary) -> Vector2:
	var pair: int = leg["pair"]
	var hip_w := _l2w(_hip_local(pair, leg["far"]))
	var origin := hip_w + _fwd * _leg_bias(pair) + _up * (3.0 * body_scale)
	if is_inside_tree():
		var res := _raycast(get_world_2d().direct_space_state, origin, origin - _up * (leg_length * body_scale + 6.0))
		if not res.is_empty():
			return res["position"]
	return hip_w + _fwd * _leg_bias(pair) - _up * (leg_length * 0.8 * body_scale)


func _restep_all_legs() -> void:
	for leg in legs:
		leg["prog"] = 1.0


func _update_legs(delta: float, swimming: bool) -> void:
	var space := get_world_2d().direct_space_state
	var k := body_scale
	var vel := _player.velocity
	var move_sign := signf(vel.x) if absf(vel.x) > 3.0 else 0.0
	var retract := smoothstep(0.08, 0.7, curl_amount)
	var stepping_count := 0
	for leg in legs:
		if float(leg["prog"]) < 1.0:
			stepping_count += 1

	for idx in range(legs.size()):
		var leg: Dictionary = legs[idx]
		var pair: int = leg["pair"]
		var far: bool = leg["far"]
		var hip_w := _l2w(_hip_local(pair, far))
		var foot: Vector2 = leg["foot"]

		# Tun: all eight legs are pulled into the body.
		if retract > 0.0:
			var tucked := hip_w - _up * (0.6 * k)
			leg["foot"] = foot.lerp(tucked, clampf(delta * (6.0 + 14.0 * retract), 0.0, 1.0))
			leg["prog"] = 1.0
			leg["grounded"] = false
			continue

		if swimming:
			if is_water_gripping:
				var g_origin := hip_w + water_grip_normal * (3.0 * k)
				var g_res := _raycast(space, g_origin, g_origin - water_grip_normal * (leg_length * 1.8 * k + 4.0))
				if not g_res.is_empty():
					var g_pos: Vector2 = g_res["position"]
					var ph_g := _swim_phase * 2.0 + float(leg["phase"])
					var grip_foot := g_pos + _fwd * (sin(ph_g) * 1.2 * k)
					leg["foot"] = foot.lerp(grip_foot, clampf(delta * 9.0, 0.0, 1.0))
					leg["prog"] = 1.0
					leg["grounded"] = true
					continue
			# Open water: slow, clumsy rowing with all eight legs.
			var ph := _swim_phase + float(leg["phase"])
			var rest_dir := (-_up + _fwd * LEG_SWIM_BIAS[pair]).normalized()
			var paddle := _fwd * (cos(ph) * 2.0 * k) + _up * (sin(ph) * 1.0 * k)
			var swim_foot := hip_w + rest_dir * (leg_length * 0.8 * k) + paddle
			leg["foot"] = foot.lerp(swim_foot, clampf(delta * 8.0, 0.0, 1.0))
			leg["prog"] = 1.0
			leg["grounded"] = false
			continue

		# Blind feeling with the first pair.
		if pair == 0 and probe_weight > 0.3:
			var wave := sin(_time * probe_sway_speed * 1.3 + (1.7 if far else 0.0))
			if is_at_ledge or wave > -0.2:
				var reach_foot := hip_w + _fwd * ((2.4 + 1.3 * wave) * k) - _up * ((leg_length * 0.55 - 1.2 * wave) * k)
				leg["foot"] = foot.lerp(reach_foot, clampf(delta * 6.0, 0.0, 1.0))
				leg["prog"] = 1.0
				leg["grounded"] = false
				continue

		# Land stepping on real ground.
		var origin := hip_w + _fwd * _leg_bias(pair) + _up * (3.0 * k)
		var res := _raycast(space, origin, origin - _up * (leg_length * k + 6.0))
		var ideal: Vector2
		var has_ground := not res.is_empty()
		if has_ground:
			ideal = res["position"]
		else:
			ideal = hip_w + _fwd * _leg_bias(pair) - _up * (leg_length * 0.8 * k)

		var prog := float(leg["prog"])
		if prog < 1.0:
			prog = minf(1.0, prog + delta / maxf(0.05, step_duration))
			leg["prog"] = prog
			var ts := prog * prog * (3.0 - 2.0 * prog)
			var a: Vector2 = leg["start"]
			var b: Vector2 = leg["target"]
			leg["foot"] = a.lerp(b, ts) + _up * (sin(prog * PI) * step_lift_height * k)
			leg["grounded"] = prog >= 1.0
			continue

		var dist := foot.distance_to(ideal)
		var overreach := foot.distance_to(hip_w) > leg_length * k * 1.15
		var trigger := step_trigger_distance * k if move_sign != 0.0 else 1.6 * k
		var want := dist > trigger or overreach or not bool(leg["grounded"])
		if want and (overreach or _can_step(idx, stepping_count, move_sign != 0.0)):
			leg["start"] = foot
			leg["target"] = ideal + Vector2(move_sign * step_lead * k, 0.0) if has_ground else ideal
			leg["prog"] = 0.0
			stepping_count += 1
		elif has_ground and bool(leg["grounded"]):
			leg["foot"] = foot # planted: stays put in the world
		else:
			leg["foot"] = foot.lerp(ideal, clampf(delta * 8.0, 0.0, 1.0))
			leg["grounded"] = has_ground


func _can_step(idx: int, stepping_count: int, moving: bool) -> bool:
	if stepping_count >= (3 if moving else 1):
		return false
	var pair: int = idx % 4
	var base := idx - pair
	var sibling := (idx + 4) % 8
	if float(legs[sibling]["prog"]) < 0.7:
		return false
	for adj in [pair - 1, pair + 1]:
		if adj < 0 or adj > 3:
			continue
		if float(legs[base + adj]["prog"]) < 0.55:
			return false
	return true


# ---------------------------------------------------------------------------
# Drawing (inside the SubViewport, native pixels)
# ---------------------------------------------------------------------------

func _get_ambient_tint() -> Color:
	if not _ambient_searched:
		_ambient_searched = true
		var scene := get_tree().current_scene
		if scene != null:
			var found := scene.find_children("*", "CanvasModulate", true, false)
			if not found.is_empty():
				_ambient_node = found[0] as CanvasModulate
	if _ambient_node != null and is_instance_valid(_ambient_node) and _ambient_node.visible:
		return _ambient_node.color
	return Color.WHITE


func _on_canvas_draw() -> void:
	if rig_canvas == null or _sc.size() < CAP_SAMPLES * 2 + SPINE_SAMPLES or legs.size() < 8:
		return
	for i in range(4, 8):
		_draw_leg(legs[i], true)
	_draw_body()
	for i in range(4):
		_draw_leg(legs[i], false)
	for leg in legs:
		_draw_claws(leg)


func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var ca := _l2c(a)
	var cb := _l2c(b)
	var cc := _l2c(c)
	var cd := _l2c(d)
	_tri(ca, cb, cc, col)
	_tri(ca, cc, cd, col)


## Raw triangle (no triangulation, so degenerate cap tips are simply skipped).
func _tri(a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	if absf((b - a).cross(c - a)) < 0.0005:
		return
	rig_canvas.draw_primitive(PackedVector2Array([a, b, c]), PackedColorArray([col, col, col]), PackedVector2Array())


## Fills the band between height fractions fa..fb over sample indices i0..i1.
## With `taper` the band narrows to its middle line at both ends.
func _strip(i0: int, i1: int, fa: float, fb: float, col: Color, taper: bool) -> void:
	var span := maxf(1.0, float(i1 - i0))
	var mid := (fa + fb) * 0.5
	var half := (fb - fa) * 0.5
	for i in range(i0, i1):
		var e0 := 1.0
		var e1 := 1.0
		if taper:
			e0 = pow(sin(PI * float(i - i0) / span), 0.6)
			e1 = pow(sin(PI * float(i + 1 - i0) / span), 0.6)
		var a0 := _bp(float(i), mid - half * e0)
		var b0 := _bp(float(i), mid + half * e0)
		var a1 := _bp(float(i + 1), mid - half * e1)
		var b1 := _bp(float(i + 1), mid + half * e1)
		_quad(a0, b0, b1, a1, col)


func _line(points: Array, col: Color) -> void:
	var arr := PackedVector2Array()
	for p in points:
		arr.append(_l2c(p))
	rig_canvas.draw_polyline(arr, col, -1.0, false)


func _px(p_local: Vector2, col: Color) -> void:
	var c := _l2c(p_local).floor()
	rig_canvas.draw_rect(Rect2(c, Vector2.ONE), col)


func _draw_body() -> void:
	var last := _sc.size() - 1
	var wet := (1.0 - _curl_e) * (1.0 - dehydrated_amount)

	# 1. Solid silhouette (one continuous strip incl. both caps).
	for i in range(last):
		_quad(_bp(float(i), 1.0), _bp(float(i + 1), 1.0), _bp(float(i + 1), -1.0), _bp(float(i), -1.0), cuticle_base)

	# 2. Soft hue-shifted ventral shading.
	_strip(0, last, -1.05, -0.48, belly_shade, false)
	_strip(1, last - 1, -1.05, -0.84, deep_shade, false)

	# 3. Translucent gut (+ olive/green tint after feeding) and storage cells.
	var gut := gut_base.lerp(Color(gut_tint.r, gut_tint.g, gut_tint.b), clampf(gut_tint.a, 0.0, 1.0) * 0.55)
	gut = gut.lerp(cuticle_base, 0.15 + 0.5 * _curl_e)
	_strip(int(_spine_index(0.85)), int(_spine_index(3.25)), -0.5, 0.12, gut, true)
	if _curl_e < 0.6:
		for cell in STORAGE_CELLS:
			_px(_bp(_spine_index(cell.x), cell.y), storage_cell_color.lerp(gut, 0.45))

	# 4. Dorsal light: one soft "pillow" per segment, the folds stay in base colour.
	for j in range(NODE_COUNT):
		var a := _spine_index(maxf(-0.6, float(j) - 0.42)) if j > 0 else 1.0
		var b := _spine_index(minf(4.6, float(j) + 0.42)) if j < 4 else float(last - 1)
		_strip(int(a), int(b), 0.28, 0.86, cuticle_light, true)

	# 5. Internal buccal apparatus: V-shaped stylets + round pharynx (no eyes!).
	_draw_buccal()

	# 6. Short, soft fold creases on the upper half only (no earthworm rings).
	var crease := cuticle_base.lerp(fold_shadow, 0.8)
	for b2 in range(4):
		var fi := _spine_index(float(b2) + 0.5)
		var low := 0.5 - 0.35 * _curl_e - 0.2 * dehydrated_amount
		_line([_bp(fi, 0.97), _bp(fi + 0.35, 0.75), _bp(fi + 0.7, low)], crease)

	# 7. Wet sheen on the back and the crown of the head.
	if wet > 0.35:
		_line([_bp(_spine_index(1.25), 0.66), _bp(_spine_index(2.3), 0.7)], wet_sheen)

	# 8. Telescopic mouth cone with concentric rim.
	_draw_snout()


func _draw_buccal() -> void:
	var k := body_scale
	var h_idx := CAP_SAMPLES
	var t0 := _st[h_idx]
	var n0 := _sn[h_idx]
	var c0 := _sc[h_idx]
	var pierce_vis := 0.0
	if pierce_timer > 0.0:
		pierce_vis = sin(PI * (1.0 - pierce_timer / pierce_duration))
	var vis := clampf(0.22 + 0.75 * pierce_vis, 0.0, 1.0) * (1.0 - _curl_e)
	var pulse := 0.0
	if pharynx_pulse_timer > 0.0:
		pulse = 0.5 + 0.5 * sin(_time * 22.0)
	# Pharynx bulb at the neck.
	var ph_center := c0 - t0 * (2.2 * k) - n0 * (0.4 * k)
	rig_canvas.draw_circle(_l2c(ph_center), (1.25 + 0.25 * pulse) * k, cuticle_base.lerp(pharynx_color, 0.45 + 0.35 * pulse * (1.0 - _curl_e)))
	if vis < 0.05:
		return
	# Stylets: converge at the mouth, open towards the pharynx. Kept soft inside the
	# head (never a bright dot that could read as an eye); during a pierce the two
	# tips poke out of the mouth as pale "soft" pixels.
	var mouth := c0 + t0 * (_head_cap_len() * 0.78) - n0 * (_srb[h_idx] * 0.12)
	var inner := cuticle_base.lerp(fold_light, 0.35 + 0.4 * vis)
	_line([mouth, ph_center + n0 * (1.2 * k) + t0 * (0.6 * k)], inner)
	_line([mouth, ph_center - n0 * (1.0 * k) + t0 * (0.6 * k)], inner)
	if pierce_vis > 0.3:
		var out_col := stylet_color
		out_col.a = SOFT_ALPHA
		var tip_from := mouth + t0 * ((snout_length + head_telescope) * k + snout_radius * k)
		var c_from := _l2c(tip_from)
		rig_canvas.draw_polyline(PackedVector2Array([c_from, c_from + _fwd * (1.6 * k * pierce_vis)]), out_col, -1.0, false)


func _head_cap_len() -> float:
	var h_idx := CAP_SAMPLES
	return 0.5 * (_srt[h_idx] + _srb[h_idx]) * head_cap_ratio


func _draw_snout() -> void:
	var k := body_scale
	var h_idx := CAP_SAMPLES
	var t0 := _st[h_idx]
	var n0 := _sn[h_idx]
	var base := _sc[h_idx] + t0 * (_head_cap_len() * 0.78) - n0 * (_srb[h_idx] * 0.12)
	var length := maxf(0.2, (snout_length + head_telescope) * k * (1.0 - 0.6 * _curl_e))
	var r := snout_radius * k * (1.0 - 0.3 * _curl_e)
	var tip := base + t0 * length
	# Fleshy oral cone: darker concentric ring, lighter lip, dark opening at the front.
	_capsule_local(base - t0 * (0.6 * k), tip, r + 0.6 * k, r + 0.5 * k, fold_shadow.lerp(cuticle_base, 0.35))
	_capsule_local(base, tip, r, r * 0.9, snout_color)
	var hole := tip + t0 * (r * 0.55)
	_px(hole, outline_color)
	_px(hole + n0 * 1.0 - t0 * 0.8, fold_light)


func _capsule_local(a: Vector2, b: Vector2, ra: float, rb: float, col: Color) -> void:
	_capsule(_l2c(a), _l2c(b), ra, rb, col)


func _capsule(a: Vector2, b: Vector2, ra: float, rb: float, col: Color) -> void:
	var d := b - a
	var perp := Vector2(-d.y, d.x).normalized() if d.length_squared() > 0.0001 else Vector2.UP
	_tri(a + perp * ra, b + perp * rb, b - perp * rb, col)
	_tri(a + perp * ra, b - perp * rb, a - perp * ra, col)
	rig_canvas.draw_circle(a, ra, col)
	rig_canvas.draw_circle(b, rb, col)


## Returns [hip, pad_centre, contact] in canvas space with the reach clamped
## (legs never stretch), or an empty array when the leg is fully retracted.
func _leg_points(leg: Dictionary) -> Array[Vector2]:
	var k := body_scale
	var pair: int = leg["pair"]
	var far: bool = leg["far"]
	var hip := _l2c(_hip_local(pair, far))
	var contact := _w2c(leg["foot"])
	var reach := leg_length * k * (1.0 - smoothstep(0.08, 0.7, curl_amount))
	if reach < 1.2 * k:
		return []
	var d := contact - hip
	if d.length() > reach:
		contact = hip + d.normalized() * reach
	var r_foot := leg_foot_radius * k
	var pad := contact + _up * (r_foot * 0.8)
	return [hip, pad, contact]


func _draw_leg(leg: Dictionary, far: bool) -> void:
	var pts := _leg_points(leg)
	if pts.is_empty():
		return
	var k := body_scale
	var hip := pts[0]
	var pad := pts[1]
	var r_hip := leg_hip_radius * k * (0.92 if int(leg["pair"]) == 3 else 1.0)
	var r_foot := leg_foot_radius * k
	var dir := (pad - hip).normalized() if hip.distance_squared_to(pad) > 0.01 else -_up
	var perp := Vector2(-dir.y, dir.x)
	if perp.dot(_fwd) < 0.0:
		perp = -perp # perp now points to the leg's leading (head-ward) side

	var fill := leg_color
	var tip := leg_tip_color.lerp(leg_color, 0.4)
	var crease := leg_edge
	if far:
		fill = leg_color.lerp(deep_shade, 0.42)
		tip = leg_tip_color.lerp(deep_shade, 0.38)
		crease = leg_edge.lerp(deep_shade, 0.5)
	else:
		# Edge ring only on the lower half so the leg merges into the belly at the hip.
		_capsule(hip.lerp(pad, 0.5), pad, r_hip * 0.8 + 0.75, r_foot + 0.75, leg_edge)

	_capsule(hip, pad, r_hip, r_foot, fill)
	# Wrinkle across the stubby leg.
	var m := hip.lerp(pad, 0.55)
	if not far:
		rig_canvas.draw_polyline(PackedVector2Array([m - perp * (r_hip * 0.7), m + perp * (r_hip * 0.55)]), crease, -1.0, false)
	# Milky-glass foot pad.
	rig_canvas.draw_circle(pad - _up * (r_foot * 0.25), r_foot * 0.55, tip)


func _draw_claws(leg: Dictionary) -> void:
	var pts := _leg_points(leg)
	if pts.is_empty():
		return
	var k := body_scale
	var pair: int = leg["pair"]
	var far: bool = leg["far"]
	var contact := pts[2]
	var r_foot := leg_foot_radius * k
	var col := claw_color if not far else claw_color.lerp(leg_tip_color.lerp(deep_shade, 0.4), 0.55)
	col.a = SOFT_ALPHA
	var dir := -_fwd if pair == 3 else _fwd
	var root_pt := contact + _up * (0.3 * k) + dir * (r_foot * 0.55)
	var cl := claw_length * k
	# Two tiny hooks: forward (backward on the rear anchor pair), curling down at the tip.
	rig_canvas.draw_polyline(PackedVector2Array([root_pt, root_pt + dir * cl + _up * (0.4 * k), root_pt + dir * (cl + 0.8 * k) - _up * (0.3 * k)]), col, -1.0, false)
