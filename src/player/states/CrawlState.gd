class_name CrawlState
extends PlayerState


func enter(_msg: Dictionary = {}) -> void:
	player.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	if player.rig != null:
		player.rig.set_curl_target(0.0)
	player.play_directional_anim(&"idle")


func exit() -> void:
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
	if absf(player.velocity.x) > 2.0:
		player.play_directional_anim(&"crawl")
	else:
		player.play_directional_anim(&"idle")

	player.apply_gravity(delta)
	player.soft_move_and_slide()
	player.update_floor_tilt(delta)
	if player.rig != null:
		player.rig.set_edge_reach(absf(player.velocity.x) <= 2.0 and player.is_edge_ahead())
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = player.is_on_floor()

	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
