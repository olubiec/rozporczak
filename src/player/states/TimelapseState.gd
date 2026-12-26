class_name TimelapseState
extends PlayerState


func enter(msg: Dictionary = {}) -> void:
	player.velocity = Vector2.ZERO
	player.set_tun_shape(true)
	if player.rig != null:
		player.rig.set_curl_target(1.0)
	player.play_anim(&"tun_idle")
	if not EventBus.timelapse_finished.is_connected(_on_timelapse_finished):
		EventBus.timelapse_finished.connect(_on_timelapse_finished)
	var duration := float(msg.get("duration", 3.5))
	var force_blow := int(msg.get("force_blow_away", -1))
	# w norce i zajetej niszy wiatr nikogo nie porywa, nawet gdy strefa oslony jest wezsza niz miejsce do spania
	var exposure := 0 if WeatherManager.is_in_shelter(player.global_position) else player.get_current_exposure()
	if Coop.owns_world():
		WeatherManager.start_timelapse(exposure, duration, force_blow)


func exit() -> void:
	player.set_tun_shape(false)
	if EventBus.timelapse_finished.is_connected(_on_timelapse_finished):
		EventBus.timelapse_finished.disconnect(_on_timelapse_finished)


func physics_update(delta: float) -> void:
	player.velocity.x = 0.0
	if not player.is_in_water():
		player.apply_gravity(delta)
	player.move_and_slide()
	player.update_slope_tilt(delta, 0.0, 10.0)
	player.update_hydration(delta, true)


func _on_timelapse_finished(was_blown_away: bool, target_drop_position: Vector2) -> void:
	if was_blown_away:
		player.global_position = target_drop_position
		player.velocity = Vector2.ZERO
		player.reset_physics_interpolation()
		if player.rig != null:
			player.rig.snap_to_player()
		GameState.acting = player.slot
		GameState.drop_non_gut_items()
		GameState.acting = 0
		GameState.set_strata(&"thicket")
		player.hydration = maxf(player.hydration, 45.0)
		player.tell(&"hydration_changed", [player.hydration, player.max_hydration])
	# wode poranka daje WeatherManager.begin_day wedlug pogody (deszcz, rosa, wiatr), nic ponad to

	if player.is_in_water():
		state_machine.transition_to(&"Swim")
	else:
		state_machine.transition_to(&"Crawl")
