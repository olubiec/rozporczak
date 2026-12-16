class_name TunState
extends PlayerState

var _drought_wait: float = 0.0
var _triggered: bool = false


func enter(_msg: Dictionary = {}) -> void:
	_drought_wait = 0.0
	_triggered = false
	player.velocity = Vector2.ZERO
	if player.rig != null:
		player.rig.set_curl_target(1.0)
	player.play_anim(&"tun_idle")


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and not _triggered:
		_triggered = true
		state_machine.transition_to(&"Timelapse")
		return
	if event.is_action_pressed(&"curl") and WeatherManager.current_phase != WeatherManager.WeatherPhase.DROUGHT:
		_uncurl()


func physics_update(delta: float) -> void:
	player.velocity.x = move_toward(player.velocity.x, 0.0, player.crawl_friction * delta)
	if not player.is_in_water():
		player.apply_gravity(delta)
	player.move_and_slide()
	player.update_slope_tilt(delta, 0.0, 10.0)
	player.play_anim(&"tun_idle")
	player.update_hydration(delta, true)

	if WeatherManager.current_phase == WeatherManager.WeatherPhase.DROUGHT and not _triggered:
		_drought_wait += delta
		if _drought_wait >= 0.35:
			_triggered = true
			state_machine.transition_to(&"Timelapse")
			return

	var move_vec := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if move_vec.length_squared() > 0.1 and WeatherManager.current_phase != WeatherManager.WeatherPhase.DROUGHT:
		_uncurl()


func _uncurl() -> void:
	if player.is_in_water():
		state_machine.transition_to(&"Swim")
	else:
		state_machine.transition_to(&"Crawl")
