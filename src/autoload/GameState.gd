extends Node

var active_shelter_pos: Vector2 = Vector2.ZERO
var discovered_shelters: Array[Vector2] = []
var inventory: Dictionary = {}
var gut_slot: StringName = &""
var gut_color: Color = Color(0.494, 0.659, 0.306, 0.0)
var current_strata: StringName = &"thicket"


func set_active_shelter(pos: Vector2) -> void:
	active_shelter_pos = pos
	if not discovered_shelters.has(pos):
		discovered_shelters.append(pos)
	EventBus.active_shelter_changed.emit(pos)


func add_item(item_id: StringName, amount: int = 1, gut_tint: Color = Color(0.494, 0.659, 0.306, 0.55)) -> void:
	if amount <= 0:
		return
	var current: int = int(inventory.get(item_id, 0))
	inventory[item_id] = current + amount
	gut_slot = item_id
	gut_color = gut_tint
	EventBus.player_gut_color_changed.emit(gut_color)
	EventBus.inventory_updated.emit(inventory.duplicate())


func consume_item(item_id: StringName, amount: int = 1) -> bool:
	var current: int = int(inventory.get(item_id, 0))
	if current < amount or amount <= 0:
		return false
	inventory[item_id] = current - amount
	if int(inventory[item_id]) <= 0:
		inventory.erase(item_id)
	EventBus.inventory_updated.emit(inventory.duplicate())
	return true


func get_item_count(item_id: StringName) -> int:
	return int(inventory.get(item_id, 0))


func drop_non_gut_items() -> void:
	var preserved: Dictionary = {}
	if gut_slot != &"" and int(inventory.get(gut_slot, 0)) > 0:
		preserved[gut_slot] = 1
	inventory = preserved
	EventBus.inventory_updated.emit(inventory.duplicate())


func set_strata(strata_name: StringName) -> void:
	if current_strata == strata_name:
		return
	current_strata = strata_name
	EventBus.strata_changed.emit(strata_name)


func reset_run() -> void:
	inventory.clear()
	gut_slot = &""
	gut_color = Color(0.494, 0.659, 0.306, 0.0)
	current_strata = &"thicket"
	EventBus.player_gut_color_changed.emit(gut_color)
	EventBus.inventory_updated.emit({})
	EventBus.strata_changed.emit(current_strata)
