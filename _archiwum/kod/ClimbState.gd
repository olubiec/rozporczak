class_name ClimbState
extends PlayerState


func enter(_msg: Dictionary = {}) -> void:
	player.set_tun_collision(false)
	player.sprite.rotation = 0.0
	player.sprite.scale = Vector2.ONE
	player.play_anim(&"climb")


func exit() -> void:
	player.sprite.scale = Vector2.ONE


func physics_update(delta: float) -> void:
	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
		return

	if player.is_in_water():
		state_machine.transition_to(&"Swim")
		return

	if player.controls.pressed(&"curl"):
		state_machine.transition_to(&"Curling")
		return

	if not player.can_climb():
		state_machine.transition_to(&"Crawl")
		return

	var input_vec := player.controls.vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var speed := player.climb_speed * player.get_speed_multiplier()
	player.velocity = input_vec * speed

	if absf(input_vec.x) > 0.05:
		player.set_facing(input_vec.x)

	if input_vec.length() > 0.05:
		player.play_anim(&"climb")
	else:
		player.sprite.pause()

	player.move_and_slide()
