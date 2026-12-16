class_name SwimState
extends PlayerState

var _exit_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_exit_timer = 0.0
	player.set_tun_collision(false)
	player.sprite.rotation = 0.0
	player.sprite.scale = Vector2.ONE
	player.play_anim(&"swim")


func exit() -> void:
	_exit_timer = 0.0
	player.sprite.rotation = 0.0
	player.sprite.scale = Vector2.ONE


func physics_update(delta: float) -> void:
	player.update_hydration(delta, false)

	if Input.is_action_pressed(&"curl"):
		state_machine.transition_to(&"Curling")
		return

	var input_vec := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if absf(input_vec.x) > 0.05:
		player.set_facing(input_vec.x)

	player.play_anim(&"swim")

	if player.is_in_water():
		_exit_timer = 0.0
		player.sprite.scale = player.sprite.scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))
		var target_tilt := clampf(player.velocity.y * 0.0025 * player.facing_dir, -0.22, 0.22)
		player.sprite.rotation = lerpf(player.sprite.rotation, target_tilt, minf(1.0, delta * 8.0))
		if input_vec.length() > 0.05:
			var target_vel := input_vec.normalized() * player.swim_speed
			player.velocity = player.velocity.move_toward(target_vel, player.swim_accel * delta)
		else:
			player.velocity = player.velocity.move_toward(Vector2.ZERO, player.swim_drag * delta)
	else:
		# Surface tension resistance at the droplet boundary
		if input_vec.length() > 0.1:
			_exit_timer += delta
			# Slow creep against meniscus while pushing out; never pull back into water while actively pushing
			player.velocity = input_vec.normalized() * 10.0
			var ratio := clampf(_exit_timer / maxf(0.01, player.surface_tension_delay), 0.0, 1.0)
			player.sprite.scale = Vector2(1.0 + 0.14 * ratio, 1.0 - 0.1 * ratio)

			if _exit_timer >= player.surface_tension_delay:
				player.sprite.scale = Vector2.ONE
				player.velocity = input_vec.normalized() * player.surface_exit_pop
				if player.can_climb():
					state_machine.transition_to(&"Climb")
				else:
					state_machine.transition_to(&"Crawl")
				return
		else:
			_exit_timer = 0.0
			player.sprite.scale = Vector2.ONE
			player.velocity = (player.last_in_water_pos - player.global_position) * 8.0

	player.move_and_slide()
