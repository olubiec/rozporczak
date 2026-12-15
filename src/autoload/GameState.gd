extends Node

var active_shelter_pos: Vector2 = Vector2.ZERO
var discovered_shelters: Array[Vector2] = []
var inventory: Dictionary = {}
var gut_slot: StringName = &""


func set_active_shelter(pos: Vector2) -> void:
	active_shelter_pos = pos
	if not discovered_shelters.has(pos):
		discovered_shelters.append(pos)
	EventBus.active_shelter_changed.emit(pos)


func add_item(item_id: StringName, amount: int = 1) -> void:
	if amount <= 0:
		return
	var current: int = int(inventory.get(item_id, 0))
	inventory[item_id] = current + amount
	if gut_slot == &"":
		gut_slot = item_id
	EventBus.inventory_updated.emit(inventory.duplicate())


func drop_non_gut_items() -> void:
	var preserved: Dictionary = {}
	if gut_slot != &"" and int(inventory.get(gut_slot, 0)) > 0:
		preserved[gut_slot] = 1
	inventory = preserved
	EventBus.inventory_updated.emit(inventory.duplicate())
