class_name DehydratedState
extends PlayerState

@export var recovery_delay: float = 2.2
@export var wake_hydration: float = 45.0

var _timer: float = 0.0


func enter(_msg: Dictionary = {}) -> void:
	_timer = 0.0
	player.set_tun_collision(false)
	player.sprite.rotation = 0.0
	player.sprite.scale = Vector2.ONE
	player.velocity.x = 0.0
	player.play_anim(&"dehydrated")
	GameState.drop_non_gut_items()
	EventBus.player_dehydrated.emit()


func physics_update(delta: float) -> void:
	if not player.is_on_floor():
		player.velocity.y += player.gravity * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()

	_timer += delta
	if _timer >= recovery_delay:
		var wake_pos := GameState.active_shelter_pos
		if wake_pos == Vector2.ZERO:
			wake_pos = player.spawn_position
		player.global_position = wake_pos
		player.velocity = Vector2.ZERO
		player.hydration = wake_hydration
		EventBus.hydration_changed.emit(player.hydration, player.max_hydration)
		state_machine.transition_to(&"Crawl")
