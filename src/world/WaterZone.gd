@tool
class_name WaterZone
extends Area2D

@export var zone_size: Vector2 = Vector2(96, 48):
	set(value):
		zone_size = value
		_sync_visual_and_shape()
		queue_redraw()

@export var fill_color: Color = Color(0.247, 0.592, 0.651, 0.68): # #3F97A6
	set(value):
		fill_color = value
		_sync_shader_params()
		queue_redraw()

@export var deep_color: Color = Color(0.122, 0.357, 0.420, 0.78): # #1F5B6B
	set(value):
		deep_color = value
		_sync_shader_params()

@export var meniscus_color: Color = Color(0.780, 0.969, 0.980, 0.95): # #C7F7FA
	set(value):
		meniscus_color = value
		_sync_shader_params()
		queue_redraw()

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
@onready var _water_visual: ColorRect = get_node_or_null("WaterVisual")
@onready var _water_glow: PointLight2D = get_node_or_null("WaterGlow")


func _ready() -> void:
	_sync_visual_and_shape()
	_sync_shader_params()
	queue_redraw()


func _sync_visual_and_shape() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = zone_size
	_collision_shape.shape = rect
	if _water_visual != null:
		_water_visual.position = -zone_size * 0.5
		_water_visual.size = zone_size
		_sync_shader_params()
	if _water_glow != null:
		_water_glow.texture_scale = maxf(0.8, maxf(zone_size.x, zone_size.y) / 56.0)


func _sync_shader_params() -> void:
	if _water_visual == null:
		return
	var mat := _water_visual.material as ShaderMaterial
	if mat == null:
		return
	mat.set_shader_parameter(&"rect_size", zone_size)
	mat.set_shader_parameter(&"shallow_color", fill_color)
	mat.set_shader_parameter(&"deep_color", deep_color)
	mat.set_shader_parameter(&"meniscus_color", meniscus_color)


func _draw() -> void:
	if _water_visual != null and _water_visual.material is ShaderMaterial:
		return
	var rect := Rect2(-zone_size * 0.5, zone_size)
	draw_rect(rect, fill_color, true)
	draw_rect(rect, meniscus_color, false, 1.5)
	var highlight := Rect2(rect.position + Vector2(3, 3), Vector2(maxf(4.0, zone_size.x - 6.0), 2.0))
	draw_rect(highlight, Color(meniscus_color.r, meniscus_color.g, meniscus_color.b, 0.45), true)
