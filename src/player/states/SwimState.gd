class_name SwimState
extends PlayerState

var _exit_timer: float = -1.0
var _exit_anchor: Vector2 = Vector2.ZERO
var _last_surface_y: float = 100000.0
var _last_water_left: Vector2 = Vector2.INF
var _last_water_right: Vector2 = Vector2.INF
var _flow := Vector2.ZERO        # prad usredniony: symulacja podaje go paczkami, a cialo ma nie drgac
var _rest_pitch: float = 0.0     # nachylenie od scian i dna, liczone od nowa dopiero po ruszeniu
var _rest_at := Vector2.INF
var _partial_film: bool = false


func enter(_msg: Dictionary = {}) -> void:
	_exit_timer = -1.0
	_partial_film = false
	player.cling_hold = false
	_exit_anchor = player.global_position
	_last_surface_y = player.get_water_surface_y()
	_last_water_left = Vector2.INF
	_last_water_right = Vector2.INF
	_flow = Vector2.ZERO
	_rest_at = Vector2.INF
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if player.rig != null:
		player.rig.set_curl_target(0.0)
		player.rig.modulate = Color.WHITE
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = false
	player.set_surface_tension_film(false, Vector2.ZERO, 0.0)
	player.play_directional_anim(&"swim")
	Sfx.play(&"splash_in", func() -> void:
		var splash := load("res://assets/audio/sfx/water_splash.wav")
		if splash != null:
			player.splash_sfx.stream = splash
			player.splash_sfx.play(), 0.15)


func exit() -> void:
	player.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	player.is_water_gripping = false
	_partial_film = false
	player.set_surface_tension_film(false, Vector2.ZERO, 0.0)
	if player.rig != null:
		player.rig.modulate = Color.WHITE


func handle_input(event: InputEvent) -> void:
	if player.controls.just(event, &"curl"):
		state_machine.transition_to(&"Curling")
	elif player.controls.just(event, &"pierce"):
		state_machine.transition_to(&"Pierce")
	elif player.controls.just(event, &"interact"):
		if not player.try_interact():
			state_machine.transition_to(&"Pierce")


func physics_update(delta: float) -> void:
	var buffered := player.take_buffered()
	if buffered != &"":
		var ev := InputEventAction.new()
		ev.action = player.controls.action(buffered)
		ev.pressed = true
		handle_input(ev)
		if state_machine.current_state != self:
			return
	var input_vec := player.controls.vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var tension := 0.0
	if not player.is_in_water(2.0):
		if _exit_timer < 0.0:
			_exit_timer = player.surface_tension_delay
			player.surface_tension_timer = player.surface_tension_delay
			var anchor_y := _last_surface_y if _last_surface_y < 90000.0 else player.global_position.y
			_exit_anchor = Vector2(player.global_position.x, anchor_y)
		_exit_timer -= delta
		tension = clampf(1.0 - (_exit_timer / maxf(0.01, player.surface_tension_delay)), 0.0, 1.0)
		var wl := _last_water_left if _last_water_left.is_finite() else _exit_anchor + Vector2(-16.0, 0.0)
		var wr := _last_water_right if _last_water_right.is_finite() else _exit_anchor + Vector2(16.0, 0.0)
		player.set_surface_tension_film(true, _exit_anchor, tension, true, wl, wr)
		if _exit_timer <= 0.0:
			var exit_dir := input_vec.normalized() if input_vec.length_squared() > 0.01 else (player.global_position - _exit_anchor).normalized()
			if exit_dir.length_squared() < 0.01:
				exit_dir = Vector2.UP
			player.set_surface_tension_film(false, Vector2.ZERO, 0.0, false)
			player.trigger_surface_tension_snap(exit_dir)
			state_machine.transition_to(&"Crawl")
			return
	else:
		_exit_timer = -1.0
		_last_surface_y = player.get_water_surface_y()
		var open_y := WaterSim.open_surface_y(player.global_position + Vector2(0.0, -4.0))
		if is_finite(open_y):
			_last_surface_y = minf(_last_surface_y, open_y)
		_last_water_left = player.get_water_surface_point_at(player.global_position.x - 14.0)
		_last_water_right = player.get_water_surface_point_at(player.global_position.x + 14.0)
		var body_top_y := player.global_position.y - 12.0
		var protrude := _last_surface_y - body_top_y
		var valid_surface := _last_surface_y < 90000.0 and player.open_water_above() and player.global_position.y >= _last_surface_y - 10.0
		if not valid_surface:
			_partial_film = false
		elif protrude > 0.0:
			_partial_film = true
		elif protrude < -1.5:
			_partial_film = false
		if _partial_film:
			player.set_surface_tension_film(
				true,
				Vector2(player.global_position.x, _last_surface_y),
				1.0,
				false,
				_last_water_left,
				_last_water_right
			)
		else:
			player.set_surface_tension_film(false, Vector2.ZERO, 0.0, false)

	var grip := player.detect_submerged_surface()
	var gripping := bool(grip.get("hit", false))
	player.is_water_gripping = gripping
	if gripping:
		player.water_grip_point = grip["position"]
		player.water_grip_normal = grip["normal"]

	var base_spd := player.swim_grip_speed if gripping else player.swim_open_speed
	var accel := player.swim_grip_accel if gripping else player.swim_open_accel
	var drag := player.swim_grip_drag if gripping else player.swim_open_drag
	var max_spd := base_spd * player.get_speed_multiplier()

	# Resultant water current from active zones (resisted when gripping claws onto moss)
	# prad pcha slabiej, gdy pazury trzymaja podloze; w toni pcha mocniej, ale nigdy szybciej niz plyniemy
	_flow = _flow.lerp(player.get_water_flow_velocity(), 1.0 - exp(-Tuning.feel.current_smooth * delta))
	var flow := _flow
	var steering := input_vec.length_squared() > 0.01
	# bez klawiszy pazury trzymaja go w miejscu: prad porywa tylko tego, kto plynie
	var flow_contrib := flow * (0.20 if gripping else 0.5) if steering else Vector2.ZERO
	# winda: slup wody nad kamieniem rosy niesie w gore, gdy trzymasz gore
	var lift_y := 0.0
	if input_vec.y < -0.3 and not player.test_move(player.global_transform, Vector2(0.0, -4.0)):
		lift_y = WaterSim.lift_at(player.global_position + Vector2(0.0, -5.0))

	if steering:
		player.set_facing_vector(input_vec)
		var target_vel := (input_vec * max_spd + flow_contrib).limit_length(max_spd + 6.0)
		target_vel.y -= lift_y
		player.velocity = player.velocity.move_toward(target_vel, accel * delta)
	else:
		player.velocity = player.velocity.move_toward(Vector2.ZERO, drag * delta)
	_hold_at_surface(input_vec, delta)

	# Elastic surface-tension pull back toward water surface while stretching the film
	if tension > 0.0:
		var to_anchor := _exit_anchor - player.global_position
		if to_anchor.length_squared() > 1.0:
			var pull_strength := lerpf(12.0, 34.0, tension)
			player.velocity += to_anchor.normalized() * pull_strength * delta

	# zalana rynna tez niesie
	var sliding := player.slide.step(delta, input_vec.x)
	if sliding:
		player.velocity.x = lerpf(player.velocity.x, player.slide.target_speed(input_vec.x), 1.0 - exp(-Tuning.extras.slide_response * delta))

	var facing_sign := -1.0 if player.facing_left else 1.0
	var swim_dir := input_vec
	if swim_dir.length_squared() <= 0.04:
		swim_dir = Vector2.ZERO if player.velocity.length() < 4.0 else (player.velocity / maxf(1.0, max_spd)).limit_length(1.0)
	var vel_pitch := clampf(swim_dir.y, -1.0, 1.0) * deg_to_rad(36.0) * facing_sign
	if player.global_position.distance_to(_rest_at) > 1.0 or not _rest_at.is_finite():
		_rest_at = player.global_position
		_rest_pitch = player.detect_swim_channel_tilt(swim_dir)
		if gripping and not steering:
			_rest_pitch += clampf(wrapf(player.water_grip_normal.angle() + PI * 0.5, -PI, PI), deg_to_rad(-30.0), deg_to_rad(30.0)) * 0.5
	# prad przechyla cialo o kilka stopni w swoja strone (bez koziolkow)
	var flow_pitch := clampf(flow.x / maxf(0.1, Tuning.feel.current_tilt_speed), -1.0, 1.0) * deg_to_rad(Tuning.feel.current_tilt_deg)
	var pitch := clampf(vel_pitch + _rest_pitch + flow_pitch, deg_to_rad(-48.0), deg_to_rad(48.0))
	if sliding:
		var lim := deg_to_rad(Tuning.extras.slide_tilt_deg)
		pitch = clampf(pitch, -lim, lim)
	player.update_slope_tilt(delta, pitch, 9.0)

	player.play_directional_anim(&"swim")
	player.move_and_slide()
	player.update_hydration(delta, false)


## W gore przy tafli bez brzegu w zasiegu: unosi sie pod powierzchnia. Inaczej wyskakiwalby nad wode,
## spadal i tak w kolko.
func _hold_at_surface(input_vec: Vector2, delta: float) -> void:
	if player.velocity.y >= 0.0:
		return
	var surf := WaterSim.surface_y_at(player.global_position + Vector2(0.0, -Tuning.feel.swim_min_depth - 1.0))
	if not is_finite(surf):
		return
	var room := player.global_position.y - Tuning.feel.swim_min_depth - 0.5 - surf
	if player.velocity.y * delta >= -room:
		return
	if input_vec.y < -0.25 and (bool(player.detect_climbable_wall(input_vec.x).hit) or bool(player.detect_reach_wall(input_vec.x).hit)):
		return
	player.velocity.y = -maxf(0.0, room) / delta if room > 0.0 else 0.0
