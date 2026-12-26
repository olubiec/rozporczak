class_name TunState
extends PlayerState

var _drought_wait: float = 0.0
var _triggered: bool = false
var _prompt: String = ""
## Kto dotrzymal zwiniecie w norce od zmierzchu, zasypia bez drugiego przycisku (raz na zwiniecie).
var _dozed: bool = false


func enter(_msg: Dictionary = {}) -> void:
	_drought_wait = 0.0
	_triggered = false
	_prompt = ""
	_dozed = false
	if player.rig != null:
		player.rig.set_curl_target(1.0)
	player.play_anim(&"tun_idle")
	player.set_tun_shape(true)
	_try_show_tun_prompt()


func exit() -> void:
	player.set_tun_shape(false)
	player.wants_sleep = false
	player.tell(&"interaction_prompt_changed", [""])


## Podpowiedz mowi, czy mozna spac, a jesli nie, to czego brakuje.
func _try_show_tun_prompt() -> void:
	if player.rig != null and player.rig.get_curl_amount() < 0.95:
		return
	var msg := ""
	match WeatherManager.sleep_block_reason(player.global_position):
		&"":
			msg = "{interact} Sleep till morning"
		&"light":
			msg = "Still light - sleep from dusk"
		_:
			msg = "{curl} Uncurl - sleep only in a burrow"
	if msg != _prompt:
		_prompt = msg
		player.tell(&"interaction_prompt_changed", [msg])


func handle_input(event: InputEvent) -> void:
	if player.controls.just(event, &"interact") and not _triggered:
		var why := WeatherManager.sleep_block_reason(player.global_position)
		if why == &"":
			_fall_asleep()
		else:
			_refuse(why)
		return
	# rozwinac sie mozna zawsze; w Suszy tylko przyciskiem, zeby sam ruch nie wyrzucil z oslony
	if player.controls.just(event, &"curl"):
		_uncurl()


## Zwiniecie w polu chroni, ale nie przewija czasu.
func _refuse(why: StringName) -> void:
	Juice.float_text(player.global_position + Vector2(0, -16), "STILL LIGHT" if why == &"light" else "NO BURROW HERE", Color("FF9A6A"))
	Sfx.play(&"refuse", Juice.tone.bind(0.55, -10.0), Tuning.feel.audio_refuse_gap_s)
	EventBus.action_refused.emit(player.global_position, why)


## Noc mija wszystkim naraz, wiec we dwoje zasypia sie dopiero, gdy obaj zwina sie w norce i chca spac.
func _fall_asleep() -> void:
	if not Coop.all_want_sleep(player):
		if not player.wants_sleep:
			player.wants_sleep = true
			Juice.float_text(player.global_position + Vector2(0, -16), "WAITING FOR A FRIEND", Color("9fe6ee"))
		return
	_triggered = true
	state_machine.transition_to(&"Timelapse")


func physics_update(delta: float) -> void:
	if player.wants_sleep and not _triggered:
		_fall_asleep()
		if _triggered:
			return
	if not _dozed and not _triggered and player.rig != null and player.rig.get_curl_amount() >= 0.95:
		_dozed = true
		if WeatherManager.sleep_block_reason(player.global_position) == &"":
			_fall_asleep()
			if _triggered:
				return
	_roll(delta)
	player.play_anim(&"tun_idle")
	player.update_hydration(delta, true)
	_try_show_tun_prompt()

	if WeatherManager.current_phase == WeatherManager.WeatherPhase.DROUGHT and not _triggered \
			and WeatherManager.sleep_block_reason(player.global_position) == &"":
		_drought_wait += delta
		if _drought_wait >= 2.0:  # GDD: >2 s in TUN during drought -> timelapse
			_fall_asleep()
			return

	var move_vec := player.controls.vector(&"move_left", &"move_right", &"move_up", &"move_down")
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
			# przy norce kulka lezy w dolku: nie stoczy sie poza miejsce do spania
			if WeatherManager.is_in_shelter(player.global_position):
				along = 0.0
				player.velocity.x = 0.0
			player.velocity.x += tangent.x * along * delta
			player.velocity.x = move_toward(player.velocity.x, 0.0, player.tun_roll_friction * delta)
			player.velocity.x = clampf(player.velocity.x, -player.tun_max_roll_speed, player.tun_max_roll_speed)
	var x_before := player.global_position.x
	player.soft_move_and_slide()
	if player.rig != null:
		player.rig.add_roll(player.global_position.x - x_before)
	player.update_slope_tilt(delta, 0.0, 10.0)
