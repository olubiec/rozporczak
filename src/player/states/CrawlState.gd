class_name CrawlState
extends PlayerState


func enter(_msg: Dictionary = {}) -> void:
	player.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	if player.rig != null:
		player.rig.set_curl_target(0.0)
	player.play_directional_anim(&"idle")


func exit() -> void:
	player.is_wall_climbing = false
	if player.rig != null:
		player.rig.set_edge_reach(false)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"curl"):
		state_machine.transition_to(&"Curling")
	elif event.is_action_pressed(&"pierce"):
		state_machine.transition_to(&"Pierce")
	elif event.is_action_pressed(&"interact"):
		if not player.try_interact():
			state_machine.transition_to(&"Pierce")


func physics_update(delta: float) -> void:
	if player.is_in_water():
		state_machine.transition_to(&"Swim")
		return

	var axis_x := Input.get_axis(&"move_left", &"move_right")
	var axis_y := Input.get_axis(&"move_up", &"move_down")
	var wall := player.detect_climbable_wall(axis_x)
	var has_wall := bool(wall.get("hit", false))
	var wall_n: Vector2 = wall.get("normal", Vector2.ZERO)
	var hold_up := axis_y < -0.25
	var hold_down := player.is_wall_climbing and axis_y > 0.25
	var want_climb := has_wall and (hold_up or hold_down)

	if want_climb:
		player.is_wall_climbing = true
		var wall_dir_x := -signf(wall_n.x)
		player.set_facing_vector(Vector2(wall_dir_x, 0.0))
		var climb_spd := player.climb_speed * player.get_speed_multiplier()
		if bool(wall.get("crest", false)) and hold_up:
			# Smoothly crest over the top lip onto the ledge above
			player.velocity.y = lerpf(player.velocity.y, -climb_spd * 0.95, 1.0 - exp(-14.0 * delta))
			player.velocity.x = lerpf(player.velocity.x, wall_dir_x * player.crawl_speed * 0.9, 1.0 - exp(-14.0 * delta))
		else:
			var target_vy := climb_spd * 0.85 if hold_down else -climb_spd
			player.velocity.y = lerpf(player.velocity.y, target_vy, 1.0 - exp(-12.0 * delta))
			player.velocity.x = wall_dir_x * 16.0
		player.soft_move_and_slide()
		# glowa zawsze do sciany: przy lekkim przewisie sam kat normalnej przeskakiwal na druga strone
		var wall_tilt := -wall_dir_x * clampf(absf(wrapf(wall_n.angle() + PI * 0.5, -PI, PI)), 0.0, deg_to_rad(55.0))
		player.update_slope_tilt(delta, wall_tilt, 12.0)
		player.play_directional_anim(&"climb")
		if player.rig != null:
			player.rig.set_edge_reach(false)
		if player.shadow_sprite != null:
			player.shadow_sprite.visible = false
		player.update_hydration(delta, false)
		if player.hydration <= 0.0:
			state_machine.transition_to(&"Dehydrated")
		return

	# siegniecie do sciany nad rozwidleniem: z ziemi albo w trakcie wspinaczki
	if hold_up and (player.is_on_floor() or player.is_wall_climbing):
		var reach := player.detect_reach_wall(axis_x)
		if bool(reach.hit):
			_stretch_up(delta, reach.normal)
			return

	player.is_wall_climbing = false
	var max_spd := player.crawl_speed * player.get_speed_multiplier()

	if absf(axis_x) > 0.05:
		player.set_facing_vector(Vector2(axis_x, 0.0))
		# reversing: brake first (soft turn), then ease up to speed
		var response := player.crawl_brake if player.velocity.x * axis_x < -1.0 else player.crawl_response
		var ripple := player.rig.get_gait_speed_factor() if player.rig != null else 1.0
		# once up to speed, follow the ripple closely (a slow response would smooth it away)
		if absf(player.velocity.x) > 0.6 * max_spd and player.velocity.x * axis_x > 0.0:
			response = maxf(response, 24.0)
		player.approach_speed_x(axis_x * max_spd * ripple, response, delta)
	else:
		player.approach_speed_x(0.0, player.crawl_brake, delta)
	# the gait follows the actual speed, not the key press (no moonwalking)
	if absf(player.velocity.x) > 1.2:
		player.play_directional_anim(&"crawl")
	else:
		player.play_directional_anim(&"idle")

	player.apply_gravity(delta)
	player.soft_move_and_slide()
	if player.rig != null:
		player.rig.set_edge_reach(absf(player.velocity.x) <= 1.2 and player.is_edge_ahead())
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = player.is_on_floor()

	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")


func _stretch_up(delta: float, wall_n: Vector2) -> void:
	var dir := -signf(wall_n.x)
	player.is_wall_climbing = true
	player.set_facing_vector(Vector2(dir, 0.0))
	var spd := player.climb_speed * player.get_speed_multiplier()
	player.velocity.y = lerpf(player.velocity.y, -spd, 1.0 - exp(-12.0 * delta))
	player.velocity.x = lerpf(player.velocity.x, dir * 13.0, 1.0 - exp(-12.0 * delta))
	player.floor_snap_length = 0.0
	player.soft_move_and_slide()
	player.floor_snap_length = 6.0
	player.update_slope_tilt(delta, -dir * deg_to_rad(50.0), 9.0)
	player.play_directional_anim(&"climb")
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = false
	player.update_hydration(delta, false)
	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
