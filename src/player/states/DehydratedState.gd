class_name DehydratedState
extends PlayerState

var _recover_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_recover_timer = 1.8
	player.velocity = Vector2.ZERO
	if player.rig != null:
		player.rig.set_dehydrated(true)
	player.play_anim(&"dehydrated")
	if Coop.owns_world():
		GameState.drop_non_gut_items()
		GameState.dried_since_molt = true
	else:
		Coop.lan.ask_own(&"dried")
	player.tell(&"player_dehydrated")


func exit() -> void:
	if player.rig != null:
		player.rig.set_dehydrated(false)


func physics_update(delta: float) -> void:
	player.velocity.x = 0.0
	if not player.is_in_water():
		player.apply_gravity(delta)
	player.move_and_slide()
	player.update_slope_tilt(delta, 0.0, 10.0)
	_recover_timer -= delta
	if _recover_timer <= 0.0:
		player.reset_to_shelter()
