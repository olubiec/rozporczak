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
	WeatherManager.start_timelapse(player.get_current_exposure(), duration, force_blow)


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
		GameState.drop_non_gut_items()
		GameState.set_strata(&"thicket")
		player.hydration = maxf(player.hydration, 45.0)
		EventBus.hydration_changed.emit(player.hydration, player.max_hydration)
	elif not WeatherManager.great_drought_active:
		var scene := get_tree().current_scene
		if scene != null and scene.has_method(&"try_spawn_rain_flood"):
			scene.call(&"try_spawn_rain_flood", player)

	if player.is_in_water():
		state_machine.transition_to(&"Swim")
	else:
		state_machine.transition_to(&"Crawl")
