@tool
class_name ExposureZone
extends Area2D

enum ExposureLevel {
	SHELTERED = 0,
	PARTIAL = 1,
	EXPOSED = 2,
}

@export_enum("SHELTERED", "PARTIAL", "EXPOSED") var exposure: int = ExposureLevel.PARTIAL:
	set(value):
		exposure = value
		queue_redraw()

@export var strata: StringName = &"thicket"

@export var zone_size: Vector2 = Vector2(160, 96):
	set(value):
		zone_size = value
		_sync_shape()
		queue_redraw()

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_sync_shape()
	queue_redraw()


func _sync_shape() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = zone_size
	_collision_shape.shape = rect


func _draw() -> void:
	if not Engine.is_editor_hint():
		return
	var col := Color(0.35, 0.85, 0.55, 0.25)
	if exposure == ExposureLevel.PARTIAL:
		col = Color(0.9, 0.8, 0.3, 0.2)
	elif exposure == ExposureLevel.EXPOSED:
		col = Color(0.95, 0.45, 0.25, 0.22)
	var rect := Rect2(-zone_size * 0.5, zone_size)
	draw_rect(rect, col, false, 1.5)
