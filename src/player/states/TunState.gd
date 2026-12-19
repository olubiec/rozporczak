class_name TunState
extends PlayerState

var _drought_wait: float = 0.0
var _triggered: bool = false
var _prompt_shown: bool = false


func enter(_msg: Dictionary = {}) -> void:
	_drought_wait = 0.0
	_triggered = false
	_prompt_shown = false
	if player.rig != null:
		player.rig.set_curl_target(1.0)
	player.play_anim(&"tun_idle")
	player.set_tun_shape(true)
	_try_show_tun_prompt()


func exit() -> void:
	player.set_tun_shape(false)
	EventBus.interaction_prompt_changed.emit("")


func _try_show_tun_prompt() -> void:
	if _prompt_shown:
		return
	if player.rig == null or player.rig.get_curl_amount() >= 0.95:
		_prompt_shown = true
		var msg := "{interact} Wait for rain" if player.get_current_exposure() == 0 else "{interact} Wait out weather"
		EventBus.interaction_prompt_changed.emit(msg)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"interact") and not _triggered:
		_triggered = true
		state_machine.transition_to(&"Timelapse")
		return
	if event.is_action_pressed(&"curl") and WeatherManager.current_phase != WeatherManager.WeatherPhase.DROUGHT:
		_uncurl()


func physics_update(delta: float) -> void:
	_roll(delta)
	player.play_anim(&"tun_idle")
	player.update_hydration(delta, true)
	_try_show_tun_prompt()

	if WeatherManager.current_phase == WeatherManager.WeatherPhase.DROUGHT and not _triggered:
		_drought_wait += delta
		if _drought_wait >= 2.0:  # GDD: >2 s in TUN during drought -> timelapse
			_triggered = true
			state_machine.transition_to(&"Timelapse")
			return

	var move_vec := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if move_vec.length_squared() > 0.25 and WeatherManager.current_phase != WeatherManager.WeatherPhase.DROUGHT:
		_uncurl()


func _uncurl() -> void:
	if player.is_in_water():
		state_machine.transition_to(&"Swim")
	else:
		state_machine.transition_to(&"Crawl")


## The barrel rolls down slopes (gravity along the floor tangent) and slows
## on flat ground; the sprite turns about its centre by the distance rolled.
func _roll(delta: float) -> void:
	if player.is_in_water():
		player.velocity = player.velocity.lerp(Vector2.ZERO, 1.0 - exp(-3.0 * delta))
	else:
		player.apply_gravity(delta)
		if player.is_on_floor():
			var n := player.get_floor_normal()
			var tangent := Vector2(-n.y, n.x)
			var along := Vector2.DOWN.dot(tangent) * player.gravity * player.tun_roll_gravity
			player.velocity.x += tangent.x * along * delta
			player.velocity.x = move_toward(player.velocity.x, 0.0, player.tun_roll_friction * delta)
			player.velocity.x = clampf(player.velocity.x, -player.tun_max_roll_speed, player.tun_max_roll_speed)
	var x_before := player.global_position.x
	player.soft_move_and_slide()
	if player.rig != null:
		player.rig.add_roll(player.global_position.x - x_before)
	player.update_slope_tilt(delta, 0.0, 10.0)
