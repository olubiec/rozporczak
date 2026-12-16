class_name CurlingState
extends PlayerState

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	player.velocity = Vector2.ZERO
	player.play_anim(&"curl_in")
	if player.rig != null:
		player.rig.set_curl_target(0.0)
	if player.curl_sfx.stream != null:
		player.curl_sfx.play()
	EventBus.curl_progress_changed.emit(0.0)


func exit() -> void:
	EventBus.curl_progress_changed.emit(0.0)


func physics_update(delta: float) -> void:
	if not Input.is_action_pressed(&"curl"):
		if player.is_in_water():
			state_machine.transition_to(&"Swim")
		else:
			state_machine.transition_to(&"Crawl")
		return

	_elapsed += delta
	var progress := clampf(_elapsed / maxf(0.05, player.curl_duration), 0.0, 1.0)
	if player.rig != null:
		player.rig.set_curl_target(progress)
	EventBus.curl_progress_changed.emit(progress)

	player.velocity.x = move_toward(player.velocity.x, 0.0, player.crawl_friction * delta)
	if not player.is_in_water():
		player.apply_gravity(delta)
	player.move_and_slide()
	player.update_slope_tilt(delta, 0.0, 10.0)

	player.update_hydration(delta, false)
	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
		return

	if _elapsed >= player.curl_duration:
		state_machine.transition_to(&"Tun")
