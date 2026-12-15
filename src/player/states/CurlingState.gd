class_name CurlingState
extends PlayerState

var _curl_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_curl_timer = 0.0
	player.sprite.rotation = 0.0
	player.sprite.scale = Vector2.ONE
	player.play_anim(&"curl_in")
	EventBus.curl_progress_changed.emit(0.0)


func exit() -> void:
	EventBus.curl_progress_changed.emit(0.0)


func physics_update(delta: float) -> void:
	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
		return

	if not Input.is_action_pressed(&"curl"):
		if player.is_in_water():
			state_machine.transition_to(&"Swim")
		elif player.can_climb():
			state_machine.transition_to(&"Climb")
		else:
			state_machine.transition_to(&"Crawl")
		return

	player.velocity.x = move_toward(player.velocity.x, 0.0, player.crawl_friction * delta)
	if not player.is_in_water():
		player.velocity.y += player.gravity * delta
	else:
		player.velocity.y = move_toward(player.velocity.y, 0.0, player.swim_drag * delta)
	player.move_and_slide()

	_curl_timer += delta
	var progress := clampf(_curl_timer / maxf(0.05, player.curl_duration), 0.0, 1.0)
	EventBus.curl_progress_changed.emit(progress)

	if _curl_timer >= player.curl_duration:
		state_machine.transition_to(&"Tun")
