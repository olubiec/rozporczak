class_name Player
extends CharacterBody2D

@export_group("Movement")
## ~2.4x a real tardigrade (0.235 body lengths/s): see NIESPORCZAK_REFERENCJE.md
@export var crawl_speed: float = 22.0
@export var crawl_accel: float = 180.0
@export var crawl_friction: float = 210.0
## Exponential response (1/s): soft, gooey start and stop instead of linear ramps.
@export var crawl_response: float = 6.5
@export var crawl_brake: float = 9.0
@export var climb_speed: float = 18.0
@export var swim_speed: float = 54.0
@export var swim_accel: float = 155.0
@export var swim_drag: float = 80.0
@export var swim_open_speed: float = 11.0
@export var swim_open_accel: float = 38.0
@export var swim_open_drag: float = 24.0
@export var swim_grip_speed: float = 17.0
@export var swim_grip_accel: float = 120.0
@export var swim_grip_drag: float = 95.0
@export var swim_grip_radius: float = 14.0
@export var surface_tension_delay: float = 0.28
@export var surface_tension_speed_mult: float = 0.30
@export var gravity: float = 280.0
@export var max_fall_speed: float = 240.0

@export_group("Tun & Curling")
@export var curl_duration: float = 1.5
@export var tun_roll_gravity: float = 0.55
@export var tun_roll_friction: float = 26.0
@export var tun_max_roll_speed: float = 60.0

@export_group("Biology & Hydration")
@export var max_hydration: float = 100.0
@export var water_regen_rate: float = 25.0
@export var air_drain_rate: float = 1.8
@export var dehydrated_threshold: float = 25.0
@export var dehydrated_speed_multiplier: float = 0.60

const TERRAIN_PROBE_OFFSET_X: float = 10.0
const TERRAIN_PROBE_TOP_Y: float = -10.0
const TERRAIN_PROBE_BOTTOM_Y: float = 14.0
const TERRAIN_WORLD_MASK: int = 1
const TERRAIN_BEND_LIMIT: float = 1.5
const TERRAIN_DROOP_MAX: float = 2.2

var hydration: float = 100.0
var facing_vec: Vector2 = Vector2.RIGHT
var facing_left: bool = false
var facing_cardinal: StringName = &"side"
var spawn_position: Vector2 = Vector2.ZERO
var current_water_zones: Array[Area2D] = []
var current_exposure_zones: Array[Area2D] = []
var current_interactables: Array[Area2D] = []
var surface_tension_timer: float = 0.0
var is_water_gripping: bool = false
var is_wall_climbing: bool = false
var water_grip_normal: Vector2 = Vector2.UP
var water_grip_point: Vector2 = Vector2.ZERO
var smoothed_floor_normal: Vector2 = Vector2.UP
var _was_on_floor: bool = true
var _raw_slope_tilt: float = 0.0
var _visual_y_offset: float = 0.0
var _spine_bend: float = 0.0
var _front_droop: float = 0.0
var _rear_droop: float = 0.0
var _belly_settle: float = 0.0
var _fluid_wave: float = 0.0
var _wet_sheen: float = 0.0
## Pedzel (C-02): kopanie i lepienie, ladunek (masa) na grzbiecie.
var brush: Brush
var _land_lock: float = 0.0
var _tick_start_pos: Vector2 = Vector2.ZERO
var _last_safe_pos: Vector2 = Vector2.INF
var _safe_timer: float = 0.0
var _path_timer: float = 0.0
var _bury_check: float = 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var shadow_sprite: Sprite2D = $VisualRoot/ShadowSprite
@onready var rig: TardigradeSprite = $VisualRoot/TardigradeSprite
@onready var surface_tension_film: SurfaceTensionFilm = get_node_or_null("SurfaceTensionFilm") as SurfaceTensionFilm
@onready var smooth_camera: SmoothCamera = get_node_or_null("Camera2D") as SmoothCamera
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var tun_shape: CollisionShape2D = $TunShape
@onready var water_detector: Area2D = $WaterDetector
@onready var exposure_detector: Area2D = $ExposureDetector
@onready var interact_detector: Area2D = $InteractDetector
@onready var interaction_pivot: Node2D = $InteractionPivot
@onready var pierce_hitbox: Area2D = $InteractionPivot/PierceHitbox
@onready var surface_drops: CPUParticles2D = $SurfaceDrops
@onready var state_machine: StateMachine = $StateMachine
@onready var crawl_sfx: AudioStreamPlayer = $AudioPlayers/CrawlSFX
@onready var splash_sfx: AudioStreamPlayer = $AudioPlayers/SplashSFX
@onready var pierce_sfx: AudioStreamPlayer = $AudioPlayers/PierceSFX
@onready var curl_sfx: AudioStreamPlayer = $AudioPlayers/CurlSFX
@onready var sense_sfx: AudioStreamPlayer = $AudioPlayers/SenseSFX


func _ready() -> void:
	add_to_group(&"player")
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_max_angle = deg_to_rad(62.0)
	floor_snap_length = 6.0
	floor_constant_speed = true
	floor_stop_on_slope = true
	gravity = float(ProjectSettings.get_setting("physics/2d/default_gravity", 280.0))
	_apply_feel_tuning()
	brush = Brush.new()
	brush.name = "Brush"
	add_child(brush)
	brush.setup(self)

	spawn_position = global_position
	if GameState.active_shelter_pos == Vector2.ZERO:
		GameState.set_active_shelter(spawn_position)
	if rig != null:
		rig.setup(self)
		if surface_tension_film != null:
			surface_tension_film.outline_source = rig
	_setup_audio()
	water_detector.area_entered.connect(_on_water_area_entered)
	water_detector.area_exited.connect(_on_water_area_exited)
	exposure_detector.area_entered.connect(_on_exposure_area_entered)
	exposure_detector.area_exited.connect(_on_exposure_area_exited)
	interact_detector.area_entered.connect(_on_interact_area_entered)
	interact_detector.area_exited.connect(_on_interact_area_exited)
	EventBus.player_gut_color_changed.connect(_on_gut_color_changed)
	EventBus.molted.connect(_on_molted)
	_on_gut_color_changed(GameState.gut_color)
	_apply_traits()

	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	state_machine.init(self)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"sense"):
		if sense_sfx.stream != null:
			sense_sfx.play()
		EventBus.shelter_sense_triggered.emit(GameState.active_shelter_pos)
		_glow_ping()
	state_machine.process_input(event)


func _process(delta: float) -> void:
	state_machine.process_frame(delta)
	if visual_root != null:
		visual_root.position = Vector2(0.0, _visual_y_offset)
	if not is_in_water() and _wet_sheen > 0.0:
		_wet_sheen = maxf(0.0, _wet_sheen - delta / 1.5)
	if rig != null:
		rig.set_water_tint(is_in_water(), get_water_surface_y(), _wet_sheen)


## Przesuniecie miedzy pozycja z fizyki a tym, co widac (interpolacja fizyki). Node2D nie udostepnia
## interpolowanej transformacji, a film wody i okruchy musza trafiac w narysowane cialo.
func visual_lag() -> Vector2:
	var d := _tick_start_pos - global_position
	if d.length_squared() > 1024.0:
		return Vector2.ZERO # teleport
	return d * (1.0 - Engine.get_physics_interpolation_fraction())


func _physics_process(delta: float) -> void:
	_tick_start_pos = global_position
	if surface_tension_timer > 0.0:
		surface_tension_timer = maxf(0.0, surface_tension_timer - delta)
	_land_lock = maxf(0.0, _land_lock - delta)
	state_machine.process_physics(delta)
	_update_terrain_and_fluid(delta)
	_update_safety(delta)


## Liczby ruchu z Tuning.feel (SPEC §1). Eksporty w scenie zostaja jako awaryjne domyslne.
func _apply_feel_tuning() -> void:
	var F: FeelTuning = Tuning.feel
	crawl_speed = F.crawl_speed
	climb_speed = F.climb_speed
	swim_speed = F.swim_speed
	swim_open_speed = F.swim_open_speed
	swim_grip_speed = F.swim_speed
	gravity = F.gravity
	max_fall_speed = F.max_fall_speed
	surface_tension_delay = F.surface_tension_delay
	surface_tension_speed_mult = F.water_exit_speed_mult
	floor_max_angle = deg_to_rad(F.climb_max_free_angle_deg)


# --------------------------------------------------------------------------------------
# Bezpieczenstwo: zasypanie (M1-E3), ostatnia bezpieczna pozycja, ubite sciezki (M1-E9)
# --------------------------------------------------------------------------------------

func _terrain_world() -> Node:
	return get_tree().get_first_node_in_group(&"terrain_world")


## Czy cialo jest w materiale: 2 z 3 punktow osi ciala w gestosci > 0.
func is_buried(at: Vector2 = Vector2.INF) -> bool:
	var w := _terrain_world()
	if w == null:
		return false
	var p := global_position if at == Vector2.INF else at
	var n := 0
	for o: Vector2 in [Vector2(0, -5), Vector2(-7, -5), Vector2(7, -5)]:
		if float(w.density_smooth(p + o)) > 0.0:
			n += 1
	return n >= 2


func _is_free(p: Vector2) -> bool:
	var w := _terrain_world()
	if w == null:
		return true
	for o: Vector2 in [Vector2(0, -5), Vector2(-9, -5), Vector2(9, -5), Vector2(0, -9), Vector2(-6, -2), Vector2(6, -2)]:
		if float(w.density_smooth(p + o)) > 0.0:
			return false
	return true


## M1-E3: wypycha gracza do najblizszego wolnego miejsca w promieniu unbury_radius (najpierw w gore),
## inaczej do ostatniej bezpiecznej pozycji, a w ostatecznosci do schronu. force: bez sprawdzania.
func unbury(force: bool = false) -> bool:
	var w := _terrain_world()
	if w == null:
		return false
	if not force and not is_buried():
		return false
	var rad := Tuning.feel.unbury_radius
	var best := Vector2.INF
	var r := 2.0
	while r <= rad and best == Vector2.INF:
		for k in 16:
			# kolejnosc: w gore, skosy w gore, boki, w dol
			var a := -PI * 0.5 + (PI / 8.0) * float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
			var cand := global_position + Vector2(cos(a), sin(a)) * r
			if _is_free(cand):
				best = cand
				break
		r += 2.0
	if best == Vector2.INF and _last_safe_pos != Vector2.INF and _is_free(_last_safe_pos):
		best = _last_safe_pos
	if best == Vector2.INF:
		# ostatecznosc: szukaj w gore az do wolnego miejsca (spawn/schron zasypany na amen)
		var up := global_position
		for _i in 80:
			up.y -= 4.0
			if _is_free(up):
				best = up
				break
	if best == Vector2.INF:
		return false
	global_position = best
	velocity = Vector2.ZERO
	reset_physics_interpolation()
	if smooth_camera != null:
		smooth_camera.sync_to_target()
	return true


func _update_safety(delta: float) -> void:
	_bury_check -= delta
	if _bury_check <= 0.0:
		_bury_check = 0.1
		if is_buried():
			unbury()
	_safe_timer -= delta
	if _safe_timer <= 0.0 and is_on_floor() and not is_in_water():
		_safe_timer = 0.25
		if _is_free(global_position):
			_last_safe_pos = global_position
	_path_timer -= delta
	if _path_timer <= 0.0 and is_on_floor():
		_path_timer = 0.3
		var w := _terrain_world()
		if w != null and w.has_method(&"visit_path"):
			w.visit_path(global_position + Vector2(0, -4), _current_day())


func _current_day() -> int:
	var dc := get_node_or_null(^"/root/DayCycle")
	return int(dc.get(&"day")) if dc != null else 0


func is_on_tamped_path() -> bool:
	var w := _terrain_world()
	return w != null and w.has_method(&"is_tamped") and bool(w.is_tamped(global_position + Vector2(0, -4)))


func apply_gravity(delta: float) -> void:
	velocity.y = minf(max_fall_speed, velocity.y + gravity * delta)


## move_and_slide + soft landing squash + smoothed floor normal for the tilt.
func soft_move_and_slide() -> void:
	var fall_speed := velocity.y
	move_and_slide()
	var on_floor := is_on_floor()
	if on_floor and not _was_on_floor:
		if rig != null:
			rig.notify_landed(fall_speed)
		# M1-E1: twarde ladowanie nie rani, tylko na chwile przyklei
		if fall_speed > Tuning.feel.land_thud_speed:
			_land_lock = Tuning.feel.land_lock_time
			velocity.x = 0.0
	_was_on_floor = on_floor


## Exponential approach: frame-rate independent, eases into the target speed.
func approach_speed_x(target: float, response: float, delta: float) -> void:
	velocity.x = lerpf(velocity.x, target, 1.0 - exp(-response * delta))
	if absf(velocity.x - target) < 0.5:
		velocity.x = target


## 3-point terrain conformation and fluid-wave blending driven per physics tick.
func _update_terrain_and_fluid(delta: float) -> void:
	var state_name := state_machine.get_state_name()
	if state_name == &"Crawl" and is_wall_climbing:
		relax_terrain_conform(delta)
		update_fluid_wave(0.0, delta)
		return
	if state_name == &"Crawl" or state_name == &"Curling":
		_update_terrain_conform(delta)
	elif state_name == &"Swim":
		# SwimState drives relax_terrain_conform() and update_fluid_wave(1.0, delta).
		return
	else:
		relax_terrain_conform(delta)
		update_fluid_wave(0.0, delta)


func _probe_ground_y(offset_x: float) -> Dictionary:
	var space_state := get_world_2d().direct_space_state
	var from := global_position + Vector2(offset_x, TERRAIN_PROBE_TOP_Y)
	var to := global_position + Vector2(offset_x, TERRAIN_PROBE_BOTTOM_Y)
	# strome zbocze: poczatek promienia jest juz w materiale, a promien trafilby w cos pod spodem
	# i odwrocil pochylenie. Podloze jest wtedy co najmniej na wysokosci startu.
	var w := _terrain_world()
	if w != null and offset_x != 0.0 and float(w.density_smooth(from)) > 0.0:
		return {"position": from}
	var query := PhysicsRayQueryParameters2D.create(from, to, TERRAIN_WORLD_MASK, [get_rid()])
	query.collide_with_areas = false
	query.collide_with_bodies = true
	return space_state.intersect_ray(query)


func _update_terrain_conform(delta: float) -> void:
	var facing_dir := -1.0 if facing_left else 1.0
	var hit_rear := _probe_ground_y(-TERRAIN_PROBE_OFFSET_X * facing_dir)
	var hit_mid := _probe_ground_y(0.0)
	var hit_front := _probe_ground_y(TERRAIN_PROBE_OFFSET_X * facing_dir)

	var has_rear := not hit_rear.is_empty()
	var has_mid := not hit_mid.is_empty()
	var has_front := not hit_front.is_empty()

	if is_on_floor() and (has_rear or has_mid or has_front):
		var y_rear: float = float((hit_rear["position"] as Vector2).y) if has_rear else 0.0
		var y_mid: float = float((hit_mid["position"] as Vector2).y) if has_mid else 0.0
		var y_front: float = float((hit_front["position"] as Vector2).y) if has_front else 0.0

		var target_tilt := 0.0
		var target_bend := 0.0
		var target_front_droop := 0.0
		var target_rear_droop := 0.0

		if has_rear and has_mid and has_front:
			# +Y is down, +rotation is clockwise: facing_dir * (y_front - y_rear) / 16
			# gives positive slope when terrain descends to the right regardless of facing.
			target_tilt = atan(facing_dir * (y_front - y_rear) / (2.0 * TERRAIN_PROBE_OFFSET_X))
			# Convex bump: y_mid < 0.5*(y_rear+y_front) -> spine_bend > 0 (ends bend down).
			# Concave dip: y_mid > 0.5*(y_rear+y_front) -> spine_bend < 0 (belly drops in).
			target_bend = clampf((0.5 * (y_rear + y_front) - y_mid) * 0.42, -TERRAIN_BEND_LIMIT, TERRAIN_BEND_LIMIT)
			var excess_front := (y_front - y_mid) - maxf(0.0, y_mid - y_rear)
			var excess_rear := (y_rear - y_mid) - maxf(0.0, y_mid - y_front)
			target_front_droop = clampf((excess_front - 1.0) * 1.0, 0.0, TERRAIN_DROOP_MAX)
			target_rear_droop = clampf((excess_rear - 1.0) * 1.0, 0.0, TERRAIN_DROOP_MAX)
		elif has_rear and has_mid:
			target_tilt = atan(facing_dir * (y_mid - y_rear) / TERRAIN_PROBE_OFFSET_X)
			target_front_droop = TERRAIN_DROOP_MAX
			target_rear_droop = clampf((y_rear - y_mid - 1.0) * 1.0, 0.0, TERRAIN_DROOP_MAX)
		elif has_front and has_mid:
			target_tilt = atan(facing_dir * (y_front - y_mid) / TERRAIN_PROBE_OFFSET_X)
			target_rear_droop = TERRAIN_DROOP_MAX
			target_front_droop = clampf((y_front - y_mid - 1.0) * 1.0, 0.0, TERRAIN_DROOP_MAX)
		elif has_rear and has_front:
			target_tilt = atan(facing_dir * (y_front - y_rear) / (2.0 * TERRAIN_PROBE_OFFSET_X))
			target_bend = -1.2
		elif has_mid:
			target_bend = TERRAIN_BEND_LIMIT * 0.75
			target_front_droop = TERRAIN_DROOP_MAX * 0.75
			target_rear_droop = TERRAIN_DROOP_MAX * 0.75
		elif has_front:
			target_rear_droop = TERRAIN_DROOP_MAX
		elif has_rear:
			target_front_droop = TERRAIN_DROOP_MAX

		var speed_ratio := absf(velocity.x) / maxf(1.0, crawl_speed * 0.6)
		var target_settle := clampf(1.0 - speed_ratio, 0.0, 1.0)

		var open_factor := 1.0 - (clampf(rig.get_curl_amount(), 0.0, 1.0) if rig != null else 0.0)
		target_tilt *= open_factor
		target_bend *= open_factor
		target_front_droop *= open_factor
		target_rear_droop *= open_factor
		target_settle *= open_factor

		update_slope_tilt(delta, target_tilt, 10.0)
		var bend_w := 1.0 - exp(-7.0 * delta)
		_spine_bend = lerpf(_spine_bend, target_bend, bend_w)
		_front_droop = lerpf(_front_droop, target_front_droop, bend_w)
		_rear_droop = lerpf(_rear_droop, target_rear_droop, bend_w)
		var settle_rate := 5.5 if target_settle > _belly_settle else 10.0
		_belly_settle = lerpf(_belly_settle, target_settle, 1.0 - exp(-settle_rate * delta))
		var target_y_off := 0.0
		if has_mid:
			target_y_off = clampf(y_mid - global_position.y, -0.5, 1.5) * open_factor
		_visual_y_offset = lerpf(_visual_y_offset, target_y_off, 1.0 - exp(-10.0 * delta))
		_apply_terrain_conform()
		update_fluid_wave(0.0, delta, 10.0)
	else:
		var open_factor := 1.0 - (clampf(rig.get_curl_amount(), 0.0, 1.0) if rig != null else 0.0)
		update_slope_tilt(delta, 0.0, 7.0)
		_visual_y_offset = lerpf(_visual_y_offset, 0.0, 1.0 - exp(-10.0 * delta))
		relax_terrain_conform(delta, 8.0)
		update_fluid_wave(0.45 * open_factor, delta, 6.0)


func _apply_terrain_conform() -> void:
	if rig != null and rig.has_method(&"set_terrain_conform"):
		rig.call(&"set_terrain_conform", _spine_bend, _front_droop, _rear_droop, _belly_settle)
	if shadow_sprite != null:
		shadow_sprite.scale = Vector2(
			lerpf(1.0, 1.12, _belly_settle),
			lerpf(1.0, 0.88, _belly_settle)
		)
		shadow_sprite.position.y = lerpf(0.0, 0.5, _belly_settle)


func relax_terrain_conform(delta: float, rate: float = 8.0) -> void:
	var w := clampf(rate * delta, 0.0, 1.0)
	_spine_bend = lerpf(_spine_bend, 0.0, w)
	_front_droop = lerpf(_front_droop, 0.0, w)
	_rear_droop = lerpf(_rear_droop, 0.0, w)
	_belly_settle = lerpf(_belly_settle, 0.0, w)
	if absf(_spine_bend) < 0.005:
		_spine_bend = 0.0
	if _front_droop < 0.005:
		_front_droop = 0.0
	if _rear_droop < 0.005:
		_rear_droop = 0.0
	if _belly_settle < 0.005:
		_belly_settle = 0.0
	_apply_terrain_conform()


func update_fluid_wave(target: float, delta: float, rate: float = 8.0) -> void:
	var clamped := clampf(target, 0.0, 0.7)
	_fluid_wave = lerpf(_fluid_wave, clamped, clampf(rate * delta, 0.0, 1.0))
	if absf(_fluid_wave - clamped) < 0.005:
		_fluid_wave = clamped
	if rig != null and rig.has_method(&"set_fluid_wave"):
		rig.call(&"set_fluid_wave", _fluid_wave)


func _reset_terrain_and_fluid() -> void:
	_spine_bend = 0.0
	_front_droop = 0.0
	_rear_droop = 0.0
	_belly_settle = 0.0
	_fluid_wave = 0.0
	_apply_terrain_conform()
	if rig != null and rig.has_method(&"set_fluid_wave"):
		rig.call(&"set_fluid_wave", 0.0)


## Legacy helper retained for compatibility; delegates to 3-point terrain conformation.
func update_floor_tilt(delta: float) -> void:
	_update_terrain_conform(delta)


## TUN: swap the 16x11 crawling capsule for an ~11x11 circle that can roll.
func set_tun_shape(enabled: bool) -> void:
	if tun_shape == null:
		return
	collision_shape.set_deferred(&"disabled", enabled)
	tun_shape.set_deferred(&"disabled", not enabled)


## Called by TardigradeSprite on crawl footfalls (frames 0 and 3).
func on_footstep() -> void:
	if crawl_sfx.stream != null and is_on_floor():
		crawl_sfx.pitch_scale = randf_range(0.92, 1.08)
		crawl_sfx.play()


func update_slope_tilt(delta: float, target_angle: float, weight: float = 10.0) -> void:
	if visual_root == null:
		return
	var clamped := clampf(target_angle, deg_to_rad(-55.0), deg_to_rad(55.0))
	var alpha := 1.0 - exp(-weight * delta)
	_raw_slope_tilt = lerp_angle(_raw_slope_tilt, clamped, alpha)
	visual_root.rotation = _raw_slope_tilt


func detect_climbable_wall(input_x: float = 0.0) -> Dictionary:
	var space_state := get_world_2d().direct_space_state
	var dir_x := 0.0
	if absf(input_x) > 0.1:
		dir_x = signf(input_x)
	elif is_on_wall() and absf(get_wall_normal().x) > 0.35:
		dir_x = -signf(get_wall_normal().x)
	else:
		dir_x = -1.0 if facing_left else 1.0

	var mid_from := global_position + Vector2(0.0, -5.0)
	var mid_to := mid_from + Vector2(dir_x * 11.0, 0.0)
	var mid_q := PhysicsRayQueryParameters2D.create(mid_from, mid_to, TERRAIN_WORLD_MASK, [get_rid()])
	mid_q.collide_with_areas = false
	mid_q.collide_with_bodies = true
	var mid_hit := space_state.intersect_ray(mid_q)

	var top_from := global_position + Vector2(0.0, -11.5)
	var top_to := top_from + Vector2(dir_x * 12.0, 0.0)
	var top_q := PhysicsRayQueryParameters2D.create(top_from, top_to, TERRAIN_WORLD_MASK, [get_rid()])
	top_q.collide_with_areas = false
	top_q.collide_with_bodies = true
	var top_hit := space_state.intersect_ray(top_q)

	if not mid_hit.is_empty():
		var n: Vector2 = mid_hit["normal"]
		var min_nx := 0.78 if (is_on_floor() and not is_wall_climbing) else 0.65
		if absf(n.x) > min_nx and n.y <= 0.25:
			return {"hit": true, "normal": n, "crest": top_hit.is_empty()}
	if is_on_wall():
		var wn := get_wall_normal()
		var min_wnx := 0.78 if (is_on_floor() and not is_wall_climbing) else 0.65
		if absf(wn.x) > min_wnx and wn.y <= 0.25:
			return {"hit": true, "normal": wn, "crest": top_hit.is_empty()}
	return {"hit": false, "normal": Vector2.ZERO, "crest": false}


## Siegniecie: niesporczak staje na tylnych nogach i chwyta sciane, ktora zaczyna sie wyzej
## (rozwidlenie sieci). Zwraca najblizszy chwyt nad graczem w zasiegu Tuning.feel.climb_reach.
## Szuka po stronie wejscia gracza, potem po drugiej; droga pionowa nad cialem musi byc wolna.
func detect_reach_wall(input_x: float = 0.0) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var first := signf(input_x) if absf(input_x) > 0.1 else (-1.0 if facing_left else 1.0)
	var base := global_position + Vector2(0.0, -5.0)
	# najpierw cala strona, w ktora gracz patrzy; druga dopiero, gdy tu nie ma chwytu
	for dir: float in [first, -first]:
		var h := 4.0
		while h <= Tuning.feel.climb_reach:
			var from := base + Vector2(0.0, -h)
			var up_q := PhysicsRayQueryParameters2D.create(base, from + Vector2(0.0, -5.0), TERRAIN_WORLD_MASK, [get_rid()])
			if not space.intersect_ray(up_q).is_empty():
				break
			var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * Tuning.feel.climb_reach_side, 0.0), TERRAIN_WORLD_MASK, [get_rid()])
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var n: Vector2 = hit["normal"]
				if absf(n.x) > 0.65 and n.y <= 0.25:
					return {"hit": true, "normal": n, "height": h}
			h += 4.0
	return {"hit": false}


## Dodatkowe pochylenie ciala w wodzie przy ciasnych przesmykach i szybach.
func detect_swim_channel_tilt(move_dir: Vector2) -> float:
	var space_state := get_world_2d().direct_space_state
	var origin := global_position + Vector2(0.0, -5.0)
	var facing_sign := -1.0 if facing_left else 1.0
	var ray_len := 14.0
	var fwd_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(facing_sign * ray_len, 0.0), TERRAIN_WORLD_MASK, [get_rid()])
	fwd_q.collide_with_areas = false
	var back_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(-facing_sign * ray_len, 0.0), TERRAIN_WORLD_MASK, [get_rid()])
	back_q.collide_with_areas = false
	var up_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0.0, -ray_len), TERRAIN_WORLD_MASK, [get_rid()])
	up_q.collide_with_areas = false
	var down_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0.0, ray_len), TERRAIN_WORLD_MASK, [get_rid()])
	down_q.collide_with_areas = false
	var fwd_hit := not space_state.intersect_ray(fwd_q).is_empty()
	var back_hit := not space_state.intersect_ray(back_q).is_empty()
	var up_hit := not space_state.intersect_ray(up_q).is_empty()
	var down_hit := not space_state.intersect_ray(down_q).is_empty()
	if fwd_hit and back_hit:
		return clampf(move_dir.y, -1.0, 1.0) * deg_to_rad(22.0) * facing_sign
	if fwd_hit and not up_hit and (down_hit or move_dir.y <= 0.1):
		return -deg_to_rad(18.0) * facing_sign
	if fwd_hit and not down_hit and (up_hit or move_dir.y >= -0.1):
		return deg_to_rad(18.0) * facing_sign
	return 0.0


func detect_submerged_surface() -> Dictionary:
	var space_state := get_world_2d().direct_space_state
	var origin := global_position + Vector2(0.0, -6.0)
	var best_dist := INF
	var best_res: Dictionary = {"hit": false}
	for i in range(8):
		var angle := (float(i) / 8.0) * TAU
		var dir := Vector2.from_angle(angle)
		var query := PhysicsRayQueryParameters2D.create(origin, origin + dir * swim_grip_radius, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var d := origin.distance_to(hit["position"])
			if d < best_dist:
				best_dist = d
				best_res = {
					"hit": true,
					"position": hit["position"],
					"normal": hit["normal"],
				}
	return best_res


## W wodzie = woda siega swim_min_depth nad stopy. Plytka, splywajaca woda to brodzenie (Crawl),
## a nie plywanie, ktore szarpie przy kazdym ubytku warstwy.
func is_in_water() -> bool:
	return not current_water_zones.is_empty() or WaterSim.is_submerged(global_position - Vector2(0.0, Tuning.feel.swim_min_depth))


func get_water_surface_y() -> float:
	var sim_y := WaterSim.surface_y_at(global_position + Vector2(0.0, -4.0))
	if not is_finite(sim_y):
		sim_y = WaterSim.surface_y_at(global_position)
	var best_y := minf(100000.0, sim_y)
	if current_water_zones.is_empty():
		return best_y
	for zone in current_water_zones:
		if not is_instance_valid(zone):
			continue
		if zone.has_method(&"get_surface_y_at"):
			best_y = minf(best_y, float(zone.call(&"get_surface_y_at", global_position.x)))
		elif "water_level_y" in zone:
			best_y = minf(best_y, float(zone.get("water_level_y")))
	return best_y


func get_water_surface_point_at(world_x: float) -> Vector2:
	var best_pt := Vector2(world_x, 100000.0)
	var found := false
	for dy in [-4.0, 0.0, 4.0]:
		var sim_y := WaterSim.surface_y_at(Vector2(world_x, global_position.y + dy))
		if is_finite(sim_y):
			best_pt = Vector2(world_x, sim_y)
			found = true
			break
	if current_water_zones.is_empty():
		return best_pt
	for zone in current_water_zones:
		if not is_instance_valid(zone):
			continue
		var pt := Vector2(world_x, 100000.0)
		if zone.has_method(&"get_surface_point_nearest"):
			pt = zone.call(&"get_surface_point_nearest", world_x) as Vector2
		elif "water_level_y" in zone:
			pt = Vector2(world_x, float(zone.get("water_level_y")))
		else:
			continue
		if not found or pt.y < best_pt.y:
			best_pt = pt
			found = true
	return best_pt


## Prad: z symulacji wody (M1-E7) i ze starych stref WaterZone (stara scena).
func get_water_flow_velocity() -> Vector2:
	var sim := WaterSim.current_at(global_position + Vector2(0.0, -5.0))
	if current_water_zones.is_empty():
		return sim
	var total := Vector2.ZERO
	var count := 0
	for zone in current_water_zones:
		if is_instance_valid(zone) and "flow_velocity" in zone:
			total += zone.get("flow_velocity") as Vector2
			count += 1
	return sim + (total / float(count) if count > 0 else Vector2.ZERO)


func set_surface_tension_film(
	active: bool,
	anchor: Vector2,
	tension: float,
	stretching_exit: bool = true,
	water_left: Vector2 = Vector2.INF,
	water_right: Vector2 = Vector2.INF
) -> void:
	if surface_tension_film != null:
		var body_pos := global_position + Vector2(0.0, _visual_y_offset)
		var body_rot := visual_root.rotation if visual_root != null else 0.0
		surface_tension_film.update_film(
			active,
			anchor,
			body_pos,
			tension,
			facing_left,
			stretching_exit,
			water_left,
			water_right,
			body_rot
		)


func get_current_exposure() -> int:
	if current_exposure_zones.is_empty():
		return 1
	var has_sheltered := false
	var highest := 0
	for zone in current_exposure_zones:
		if is_instance_valid(zone) and "exposure" in zone:
			var lvl: int = int(zone.get("exposure"))
			if lvl == 0:
				has_sheltered = true
			if lvl > highest:
				highest = lvl
	if has_sheltered:
		return 0
	return highest


func get_exposure_drain_multiplier() -> float:
	match get_current_exposure():
		0:
			return 0.2
		1:
			return 1.0
		_:
			return 1.8


func get_speed_multiplier() -> float:
	var mult := 1.0
	if hydration < dehydrated_threshold:
		mult *= dehydrated_speed_multiplier
	if surface_tension_timer > 0.0 and not is_in_water():
		mult *= surface_tension_speed_mult
	if rig != null:
		# while the barrel is still unwinding the legs only gradually find grip
		mult *= 1.0 - clampf(rig.get_curl_amount(), 0.0, 1.0)
	if brush != null:
		mult *= brush.speed_multiplier()
	if _land_lock > 0.0:
		mult = 0.0
	elif not is_in_water() and is_on_floor() and is_on_tamped_path():
		mult *= Tuning.feel.tamped_path_mult
	return mult


## True when the ground ends just ahead of the snout (for the edge-reach pose).
func is_edge_ahead(probe_ahead: float = 11.0, probe_depth: float = 10.0) -> bool:
	if not is_on_floor():
		return false
	var dir := -1.0 if facing_left else 1.0
	var from := global_position + Vector2(dir * probe_ahead, -4.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 4.0 + probe_depth), collision_mask, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


func set_facing_vector(dir: Vector2) -> void:
	if dir.length_squared() < 0.002:
		return
	facing_vec = dir.normalized()
	facing_cardinal = &"side"
	if absf(facing_vec.x) > 0.05:
		facing_left = facing_vec.x < 0.0
	if rig != null:
		rig.set_facing(facing_vec)
	interaction_pivot.rotation = facing_vec.angle()


func play_directional_anim(prefix: StringName) -> void:
	var anim_name := StringName("%s_%s" % [prefix, facing_cardinal])
	play_anim(anim_name)


func play_anim(anim_name: StringName) -> void:
	if rig != null:
		rig.set_anim_state(anim_name)


func trigger_surface_tension_exit() -> void:
	surface_tension_timer = surface_tension_delay
	_wet_sheen = 1.0
	if surface_drops != null:
		surface_drops.restart()
		surface_drops.emitting = true
	if splash_sfx.stream != null:
		var tension_stream := load("res://assets/audio/sfx/surface_tension.wav")
		if tension_stream != null:
			splash_sfx.stream = tension_stream
			splash_sfx.play()


func trigger_surface_tension_snap(exit_dir: Vector2 = Vector2.UP) -> void:
	_wet_sheen = 1.0
	if surface_drops != null:
		surface_drops.restart()
		surface_drops.emitting = true
	if splash_sfx.stream != null:
		var tension_stream := load("res://assets/audio/sfx/surface_tension.wav")
		if tension_stream != null:
			splash_sfx.stream = tension_stream
			splash_sfx.play()
	var dir := exit_dir.normalized() if exit_dir.length_squared() > 0.01 else Vector2.UP
	velocity += dir * 22.0
	if dir.y < -0.1 or absf(dir.x) > 0.1:
		velocity.y = minf(velocity.y, -26.0)


func update_hydration(delta: float, is_protected: bool = false) -> void:
	var prev := hydration
	if is_in_water():
		hydration = minf(max_hydration, hydration + water_regen_rate * delta)
	elif WaterSim.is_raining():
		# deszcz moczy: pod golym niebem szybko, pod oslona wolniej (skapuje i paruje w siatce)
		var F: FeelTuning = Tuning.feel
		var rate := F.rain_hydration_open if WaterSim.is_open_to_sky(global_position + Vector2(0.0, -8.0)) else F.rain_hydration_covered
		hydration = minf(max_hydration, hydration + rate * delta)
	elif not is_protected:
		var mult := WeatherManager.get_drying_multiplier() * get_exposure_drain_multiplier() * GameState.drying_multiplier()
		hydration = maxf(0.0, hydration - air_drain_rate * mult * delta)

	if not is_equal_approx(prev, hydration):
		EventBus.hydration_changed.emit(hydration, max_hydration)


func try_interact() -> bool:
	for area in current_interactables:
		if is_instance_valid(area) and area.has_method("interact"):
			area.call("interact", self)
			return true
	return false


func reset_to_shelter() -> void:
	var target := GameState.active_shelter_pos
	if target == Vector2.ZERO:
		target = spawn_position
	global_position = target
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	is_water_gripping = false
	is_wall_climbing = false
	_raw_slope_tilt = 0.0
	_visual_y_offset = 0.0
	_wet_sheen = 0.0
	set_surface_tension_film(false, Vector2.ZERO, 0.0)
	if visual_root != null:
		visual_root.rotation = 0.0
		visual_root.position = Vector2.ZERO
	if rig != null:
		rig.set_water_grip(false)
		rig.set_curl_target(0.0)
		rig.set_dehydrated(false)
		rig.modulate = Color.WHITE
		rig.set_water_tint(false, 100000.0, 0.0)
		rig.snap_to_player()
	set_tun_shape(false)
	smoothed_floor_normal = Vector2.UP
	_reset_terrain_and_fluid()
	reset_physics_interpolation()
	if smooth_camera != null:
		smooth_camera.sync_to_target()
	hydration = maxf(hydration, max_hydration * 0.65)
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	call_deferred(&"unbury")
	state_machine.transition_to(&"Crawl")


func reset_to_spawn() -> void:
	global_position = spawn_position
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	is_water_gripping = false
	is_wall_climbing = false
	_raw_slope_tilt = 0.0
	_visual_y_offset = 0.0
	_wet_sheen = 0.0
	set_surface_tension_film(false, Vector2.ZERO, 0.0)
	if visual_root != null:
		visual_root.rotation = 0.0
		visual_root.position = Vector2.ZERO
	if rig != null:
		rig.set_water_grip(false)
		rig.set_curl_target(0.0)
		rig.set_dehydrated(false)
		rig.modulate = Color.WHITE
		rig.set_water_tint(false, 100000.0, 0.0)
		rig.snap_to_player()
	set_tun_shape(false)
	smoothed_floor_normal = Vector2.UP
	_reset_terrain_and_fluid()
	reset_physics_interpolation()
	if smooth_camera != null:
		smooth_camera.sync_to_target()
	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	EventBus.curl_progress_changed.emit(0.0)
	call_deferred(&"unbury")
	state_machine.transition_to(&"Crawl")


## Biolumen: impuls [Q] rozswietla pobliskie kesy pokarmu (fala od najblizszych).
func _glow_ping() -> void:
	var lvl := GameState.trait_level(&"glow")
	if lvl <= 0:
		return
	var radius := 150.0 + 110.0 * float(lvl - 1)
	var hits: Array = []
	for n in get_tree().get_nodes_in_group(&"food"):
		var r := n as ResourceNode
		if r == null or r.is_collected:
			continue
		var d := r.global_position.distance_to(global_position)
		if d <= radius:
			hits.append(r)
			Juice.ping(r.global_position + Vector2(0, -6), GameState.food_color(r.get_food_id()), d / 260.0)
	EventBus.food_pinged.emit(hits)


## Cechy z linienia przekladaja sie na parametry ciala.
func _apply_traits() -> void:
	max_hydration = 100.0 + 15.0 * GameState.trait_level(&"belly")
	curl_duration = 1.5 * (1.0 - 0.15 * GameState.trait_level(&"cuticle"))
	var glow := GameState.trait_level(&"glow")
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light != null:
		if not has_meta(&"base_light_energy"):
			set_meta(&"base_light_energy", light.energy)
			set_meta(&"base_light_scale", light.texture_scale)
		light.energy = float(get_meta(&"base_light_energy")) + 0.35 * glow
		light.texture_scale = float(get_meta(&"base_light_scale")) * (1.0 + 0.45 * glow)
		if glow > 0:
			light.color = Color("9ff5e0")
	EventBus.hydration_changed.emit(hydration, max_hydration)


func _on_molted(trait_id: StringName, level: int) -> void:
	_apply_traits()
	hydration = max_hydration
	EventBus.hydration_changed.emit(hydration, max_hydration)
	_play_molt_fx(trait_id, level)


const ROMAN := ["", "I", "II", "III", "IV", "V"]

## Linienie: drzenie, rozblysk, stary oskorek zsuwa sie do tylu i zostaje w norce.
func _play_molt_fx(trait_id: StringName, level: int) -> void:
	if rig == null:
		return
	var tw := create_tween()
	# 1. drzenie pod starym oskorkiem
	for i in range(8):
		var a := 1.5 if i % 2 == 0 else -1.5
		tw.tween_property(visual_root, "position:x", a, 0.05)
	tw.tween_property(visual_root, "position:x", 0.0, 0.04)
	# 2. pekniecie: rozblysk, hit-stop, wylinka sie odkleja
	tw.tween_callback(func():
		Juice.hitstop(0.12, 0.08)
		EventBus.camera_shake.emit(3.5, 0.3)
		Juice.burst(global_position + Vector2(0, -8), Color("fff0c2"), 18, 70.0)
		Juice.tone(1.5, -3.0)
		_spawn_peeling_skin()
		rig.add_squash_impulse(1.0)
		rig.modulate = Color(2.2, 2.1, 1.8, 1.0))
	tw.tween_property(rig, "modulate", Color.WHITE, 0.6)
	tw.tween_callback(func():
		var nm := str(GameState.TRAITS[trait_id]["name"]).to_upper()
		Juice.float_text(global_position + Vector2(0, -14), "%s %s" % [nm, ROMAN[clampi(level, 0, 5)]], Color("FFE36E"))
		Juice.tone(2.0, -6.0))


func _spawn_peeling_skin() -> void:
	var ghost := Sprite2D.new()
	var at := AtlasTexture.new()
	at.atlas = load("res://assets/sprites/player/tardigrade_32.png")
	at.region = Rect2(0, 0, 32, 32)
	ghost.texture = at
	ghost.centered = false
	ghost.offset = Vector2(-16, -25)
	ghost.flip_h = facing_left
	ghost.self_modulate = Color(1.8, 1.7, 1.5, 0.7)
	ghost.global_position = global_position
	ghost.z_index = 40
	get_parent().add_child(ghost)
	var back := 10.0 if facing_left else -10.0
	var gt := ghost.create_tween()
	gt.tween_property(ghost, "global_position", global_position + Vector2(back, 1), 0.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	gt.parallel().tween_property(ghost, "self_modulate:a", 0.0, 1.1).set_delay(0.4)
	gt.tween_callback(ghost.queue_free)


func _on_gut_color_changed(tint: Color) -> void:
	if rig != null:
		rig.set_gut_color(tint)


func _on_water_area_entered(area: Area2D) -> void:
	if not current_water_zones.has(area):
		current_water_zones.append(area)


func _on_water_area_exited(area: Area2D) -> void:
	current_water_zones.erase(area)


func _on_exposure_area_entered(area: Area2D) -> void:
	if not current_exposure_zones.has(area):
		current_exposure_zones.append(area)


func _on_exposure_area_exited(area: Area2D) -> void:
	current_exposure_zones.erase(area)


func _on_interact_area_entered(area: Area2D) -> void:
	if not current_interactables.has(area):
		current_interactables.append(area)
	_refresh_interact_prompt()


func _on_interact_area_exited(area: Area2D) -> void:
	current_interactables.erase(area)
	_refresh_interact_prompt()


func _refresh_interact_prompt() -> void:
	for area in current_interactables:
		if is_instance_valid(area) and area.has_method("get_prompt_text"):
			EventBus.interaction_prompt_changed.emit(str(area.call("get_prompt_text")))
			return
	EventBus.interaction_prompt_changed.emit("")


func _setup_audio() -> void:
	var step := load("res://assets/audio/sfx/step_soft.wav")
	var splash := load("res://assets/audio/sfx/water_splash.wav")
	var pierce := load("res://assets/audio/sfx/pierce.wav")
	var curl := load("res://assets/audio/sfx/curl.wav")
	var sense := load("res://assets/audio/sfx/sense_pulse.wav")
	if step:
		crawl_sfx.stream = step
	if splash:
		splash_sfx.stream = splash
	if pierce:
		pierce_sfx.stream = pierce
	if curl:
		curl_sfx.stream = curl
	if sense:
		sense_sfx.stream = sense
