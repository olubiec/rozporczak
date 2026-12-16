class_name ResourceNode
extends Area2D

enum ResourceType {
	ALGAE = 0,
	POLLEN = 1,
}

@export_enum("Algae", "Pollen") var resource_type: int = ResourceType.ALGAE:
	set(value):
		resource_type = value
		_sync_visual()

var is_collected: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var pickup_sfx: AudioStreamPlayer = $PickupSFX


func _ready() -> void:
	_sync_visual()
	var s := load("res://assets/audio/sfx/pickup.wav")
	if s != null:
		pickup_sfx.stream = s
	EventBus.grow_cycle_completed.connect(_on_grow_cycle_completed)


func on_pierced(_player: Player) -> void:
	if is_collected:
		return
	is_collected = true
	if resource_type == ResourceType.ALGAE:
		GameState.add_item(&"algae", 1, Color(0.494, 0.659, 0.306, 0.65))
	else:
		GameState.add_item(&"pollen", 1, Color(1.0, 0.89, 0.43, 0.72))

	if pickup_sfx.stream != null:
		pickup_sfx.play()
	visible = false
	collision_shape.set_deferred("disabled", true)


func _on_grow_cycle_completed() -> void:
	is_collected = false
	visible = true
	collision_shape.set_deferred("disabled", false)


func _sync_visual() -> void:
	if not is_node_ready() or sprite == null:
		return
	if resource_type == ResourceType.ALGAE:
		sprite.texture = load("res://assets/sprites/props/algae_cluster.png")
	else:
		sprite.texture = load("res://assets/sprites/props/pollen_grain.png")
