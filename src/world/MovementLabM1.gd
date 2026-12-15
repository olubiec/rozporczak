extends Node2D

@onready var player: Player = $Player
@onready var shelter_marker: Marker2D = $ShelterMarker


func _ready() -> void:
	if shelter_marker != null:
		GameState.set_active_shelter(shelter_marker.global_position)
		player.spawn_position = shelter_marker.global_position


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"debug_weather"):
		WeatherManager.cycle_phase()
	elif event.is_action_pressed(&"debug_reset"):
		player.reset_to_spawn()
