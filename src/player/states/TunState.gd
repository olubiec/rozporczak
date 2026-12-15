class_name TunState
extends PlayerState

var _entry_timer: float = 0.0
var _can_uncurl: bool = false


func enter(_msg: Dictionary = {}) -> void:
	_entry_timer = 0.0
	_can_uncurl = false
	player.set_tun_collision(true)
	player.sprite.scale = Vector2.ONE
	player.play_anim(&"tun_idle")


func exit() -> void:
	player.set_tun_collision(false)
	player.sprite.rotation = 0.0


func physics_update(delta: float) -> void:
	# Protected from air dehydration while in TUN; still regens inside WaterZone
	player.update_hydration(delta, true)

	_entry_timer += delta
	if not Input.is_action_pressed(&"curl") and _entry_timer >= 0.12:
		_can_uncurl = true

	if _can_uncurl and Input.is_action_just_pressed(&"curl"):
		if player.is_in_water():
			state_machine.transition_to(&"Swim")
		else:
			state_machine.transition_to(&"Crawl")
		return

	# Heavier barrel physics: sinks in water, rolls down slopes
	player.velocity.y += player.gravity * player.tun_gravity_scale * delta

	if player.is_on_floor():
		var normal := player.get_floor_normal()
		if absf(normal.x) > 0.05:
			player.velocity.x += normal.x * player.tun_slope_accel * delta
		else:
			player.velocity.x = move_toward(player.velocity.x, 0.0, player.tun_friction * delta)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, player.tun_friction * 0.25 * delta)

	player.velocity.x = clampf(player.velocity.x, -player.tun_max_roll_speed, player.tun_max_roll_speed)
	player.move_and_slide()

	if absf(player.velocity.x) > 2.0:
		player.sprite.rotation += (player.velocity.x * delta) / 6.0
