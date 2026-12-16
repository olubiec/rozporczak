class_name ShelterSpot
extends Area2D

@export var is_starting_shelter: bool = false
@export var shelter_label: String = "Norka"

var is_claimed: bool = false

@onready var lamp: CozyLamp = $CozyLamp


func _ready() -> void:
	if is_starting_shelter:
		is_claimed = true
		GameState.set_active_shelter(global_position)
	_sync_lamp()
	EventBus.active_shelter_changed.connect(_on_active_shelter_changed)


func interact(_player: Player) -> void:
	is_claimed = true
	GameState.set_active_shelter(global_position)
	_sync_lamp()
	EventBus.interaction_prompt_changed.emit("Przejeto baze: " + shelter_label)


func get_prompt_text() -> String:
	if GameState.active_shelter_pos.distance_to(global_position) < 8.0:
		return "Aktywna norka (" + shelter_label + ")"
	return "[E] Przejmij norke (" + shelter_label + ")"


func _on_active_shelter_changed(_pos: Vector2) -> void:
	_sync_lamp()


func _sync_lamp() -> void:
	if lamp == null:
		return
	var is_active := GameState.active_shelter_pos.distance_to(global_position) < 8.0
	lamp.is_lit = is_claimed or is_active
