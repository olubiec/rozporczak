class_name CrawlState
extends PlayerState

var _step_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_step_timer = 0.0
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

	var input_vec := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var max_spd := player.crawl_speed * player.get_speed_multiplier()

	if input_vec.length_squared() > 0.01:
		player.set_facing_vector(input_vec)
		player.velocity = player.velocity.move_toward(input_vec * max_spd, player.crawl_accel * delta)
		player.play_directional_anim(&"crawl")
		_step_timer -= delta
		if _step_timer <= 0.0:
			_step_timer = 0.24
			if player.crawl_sfx.stream != null:
				player.crawl_sfx.play()
	else:
		player.velocity = player.velocity.move_toward(Vector2.ZERO, player.crawl_friction * delta)
		player.play_directional_anim(&"idle")

	player.move_and_slide()
	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
