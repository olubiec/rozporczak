class_name RainFloodArea
extends Area2D

var flow_velocity: Vector2 = Vector2.ZERO
var water_level_y: float = -100000.0


func get_surface_y_at(_world_x: float) -> float:
	return water_level_y

