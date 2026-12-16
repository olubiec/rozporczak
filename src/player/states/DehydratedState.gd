class_name DehydratedState
extends PlayerState

var _recover_timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_recover_timer = 1.8
	player.velocity = Vector2.ZERO
	player.play_anim(&"dehydrated")
	GameState.drop_non_gut_items()
	EventBus.player_dehydrated.emit()


func physics_update(delta: float) -> void:
	player.velocity = Vector2.ZERO
	_recover_timer -= delta
	if _recover_timer <= 0.0:
		player.reset_to_shelter()
