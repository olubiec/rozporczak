class_name CurlingState
extends PlayerState

var _elapsed: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_elapsed = 0.0
	player.play_anim(&"curl_in")
	Sfx.play(&"curl_tun", func() -> void:
		if player.curl_sfx.stream != null:
			player.curl_sfx.play())
	player.tell(&"curl_progress_changed", [0.0])


func exit() -> void:
	player.tell(&"curl_progress_changed", [0.0])


func physics_update(delta: float) -> void:
	if not player.controls.pressed(&"curl"):
		if player.is_in_water():
			state_machine.transition_to(&"Swim")
		else:
			state_machine.transition_to(&"Crawl")
		return

	_elapsed += delta
	var progress := clampf(_elapsed / maxf(0.05, player.curl_duration), 0.0, 1.0)
	if player.rig != null:
		# ease-in-out: hesitant start, decisive fold, gentle close
		player.rig.set_curl_target(progress * progress * (3.0 - 2.0 * progress))
	player.tell(&"curl_progress_changed", [progress])

	# slide to a stop instead of freezing in place
	player.approach_speed_x(0.0, player.crawl_brake * 0.6, delta)
	if player.is_in_water():
		player.velocity = player.velocity.lerp(Vector2.ZERO, 1.0 - exp(-4.0 * delta))
	else:
		player.apply_gravity(delta)
	player.soft_move_and_slide()

	player.update_hydration(delta, false)
	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
		return

	if _elapsed >= player.curl_duration:
		state_machine.transition_to(&"Tun")
