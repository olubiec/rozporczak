class_name SwimState
extends PlayerState

var _exit_timer: float = -1.0
var _drift_time: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_exit_timer = -1.0
	_drift_time = 0.0
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	if player.rig != null:
		player.rig.set_curl_target(0.0)
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = false
	player.play_directional_anim(&"swim")
	var splash := load("res://assets/audio/sfx/water_splash.wav")
	if splash != null:
		player.splash_sfx.stream = splash
		player.splash_sfx.play()


func exit() -> void:
	player.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	player.is_water_gripping = false
	if player.rig != null:
		player.rig.set_water_grip(false)


func handle_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"curl"):
		state_machine.transition_to(&"Curling")
	elif event.is_action_pressed(&"pierce"):
		state_machine.transition_to(&"Pierce")
	elif event.is_action_pressed(&"interact"):
		if not player.try_interact():
			state_machine.transition_to(&"Pierce")


func physics_update(delta: float) -> void:
	var input_vec := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	if not player.is_in_water():
		if _exit_timer < 0.0:
			_exit_timer = player.surface_tension_delay
			player.trigger_surface_tension_exit()
			# Gentle shore-crest lift when exiting top/edges of water pocket onto moss
			if input_vec.y < -0.1 or absf(input_vec.x) > 0.1:
				player.velocity.y = minf(player.velocity.y, -26.0)
		_exit_timer -= delta
		if _exit_timer <= 0.0:
			state_machine.transition_to(&"Crawl")
			return
	else:
		_exit_timer = -1.0

	_drift_time += delta
	var grip := player.detect_submerged_surface()
	var gripping := bool(grip.get("hit", false))
	player.is_water_gripping = gripping
	if gripping:
		player.water_grip_point = grip["position"]
		player.water_grip_normal = grip["normal"]
	if player.rig != null:
		player.rig.set_water_grip(gripping, player.water_grip_point, player.water_grip_normal)

	var base_spd := player.swim_grip_speed if gripping else player.swim_open_speed
	var accel := player.swim_grip_accel if gripping else player.swim_open_accel
	var drag := player.swim_grip_drag if gripping else player.swim_open_drag
	var max_spd := base_spd * player.get_speed_multiplier()

	if input_vec.length_squared() > 0.01:
		player.set_facing_vector(input_vec)
		player.velocity = player.velocity.move_toward(input_vec * max_spd, accel * delta)
	else:
		player.velocity = player.velocity.move_toward(Vector2.ZERO, drag * delta)
		if not gripping:
			# Subtle weightless micro-buoyancy drift when unanchored in open water
			player.velocity.y += sin(_drift_time * 2.1) * 4.5 * delta

	var pitch := clampf(player.velocity.y * 0.004 * (-1.0 if player.facing_left else 1.0), -0.42, 0.42)
	player.update_slope_tilt(delta, pitch, 8.0)

	player.play_directional_anim(&"swim")
	player.move_and_slide()
	player.update_hydration(delta, false)
