class_name CrawlState
extends PlayerState

var _wobble_time: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_wobble_time = 0.0
	player.set_tun_collision(false)
	player.sprite.rotation = 0.0
	player.sprite.scale = Vector2.ONE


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

	if Input.is_action_pressed(&"curl"):
		state_machine.transition_to(&"Curling")
		return

	var vert_input := Input.get_axis(&"move_up", &"move_down")
	if player.can_climb() and absf(vert_input) > 0.1:
		state_machine.transition_to(&"Climb")
		return

	var dir_x := Input.get_axis(&"move_left", &"move_right")
	var max_speed := player.crawl_speed * player.get_speed_multiplier()

	if absf(dir_x) > 0.05:
		player.set_facing(dir_x)
		player.velocity.x = move_toward(player.velocity.x, dir_x * max_speed, player.crawl_accel * delta)
		player.play_anim(&"crawl")
		_wobble_time += delta * 9.0
		var stretch := sin(_wobble_time) * 0.025
		player.sprite.scale = Vector2(1.0 + stretch, 1.0 - stretch)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, player.crawl_friction * delta)
		player.play_anim(&"idle")
		player.sprite.scale = player.sprite.scale.lerp(Vector2.ONE, minf(1.0, delta * 12.0))

	if not player.is_on_floor():
		player.velocity.y += player.gravity * delta
	else:
		player.velocity.y = 0.0

	player.move_and_slide()
