class_name ShelterSpot
extends Area2D

@export var is_starting_shelter: bool = false
@export var shelter_label: String = "Norka"

var is_claimed: bool = false

@onready var glow_spore: GlowSpore = get_node_or_null("GlowSpore")


func _ready() -> void:
	if is_starting_shelter:
		is_claimed = true
		GameState.set_active_shelter(global_position)
	_sync_spore()
	EventBus.active_shelter_changed.connect(_on_active_shelter_changed)


func interact(_player: Player) -> void:
	is_claimed = true
	GameState.set_active_shelter(global_position)
	_sync_spore()
	EventBus.interaction_prompt_changed.emit("Przejeto wneke: " + shelter_label)


func get_prompt_text() -> String:
	if GameState.active_shelter_pos.distance_to(global_position) < 10.0:
		return "Aktywna norka (" + shelter_label + ")"
	return "[E] Przejmij wneke (" + shelter_label + ")"


func _on_active_shelter_changed(_pos: Vector2) -> void:
	_sync_spore()


func _sync_spore() -> void:
	if glow_spore == null:
		return
	var is_active := GameState.active_shelter_pos.distance_to(global_position) < 10.0
	glow_spore.base_energy = 0.72 if (is_claimed or is_active) else 0.16
	if glow_spore.halo != null:
		glow_spore.halo.visible = is_claimed or is_active
