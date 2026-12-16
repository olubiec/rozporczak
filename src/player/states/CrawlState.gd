class_name CrawlState
extends PlayerState

var _step_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_step_timer = 0.0
	player.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	if player.rig != null:
		player.rig.set_curl_target(0.0)
	player.play_directional_anim(&"idle")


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
		player.velocity.x = move_toward(player.velocity.x, axis_x * max_spd, player.crawl_accel * delta)
		player.play_directional_anim(&"crawl")
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.36
			if player.crawl_sfx.stream != null:
				player.crawl_sfx.play()
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, player.crawl_friction * delta)
		player.play_directional_anim(&"idle")

	player.apply_gravity(delta)
	player.move_and_slide()

	if player.is_on_floor():
		var slope_angle := player.get_floor_normal().angle() + PI * 0.5
		player.update_slope_tilt(delta, slope_angle, 12.0)
		if player.shadow_sprite != null:
			player.shadow_sprite.visible = true
	else:
		player.update_slope_tilt(delta, 0.0, 8.0)
		if player.shadow_sprite != null:
			player.shadow_sprite.visible = false

	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
