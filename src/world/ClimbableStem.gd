@tool
class_name ClimbableStem
extends Area2D

const TILESET_TEXTURE_PATH := "res://assets/sprites/tiles/moss_tileset.png"
const SRC_TOP := Rect2(0, 48, 16, 16)
const SRC_MID := Rect2(16, 48, 16, 16)
const SRC_BOT := Rect2(32, 48, 16, 16)

@export var stem_size: Vector2 = Vector2(16, 128):
	set(value):
		stem_size = value
		_sync_shape()
		queue_redraw()

@export var stem_color: Color = Color(0.208, 0.388, 0.263, 1.0) # #356343
@export var rib_color: Color = Color(0.357, 0.580, 0.333, 1.0)  # #5B9455
@export var outline_color: Color = Color(0.122, 0.231, 0.173, 1.0) # #1F3B2C

@onready var _collision_shape: CollisionShape2D = $CollisionShape2D
var _tileset_tex: Texture2D


func _ready() -> void:
	if ResourceLoader.exists(TILESET_TEXTURE_PATH):
		_tileset_tex = load(TILESET_TEXTURE_PATH) as Texture2D
	_sync_shape()
	queue_redraw()


func _sync_shape() -> void:
	if not is_node_ready():
		return
	var rect := RectangleShape2D.new()
	rect.size = stem_size
	_collision_shape.shape = rect


func _draw() -> void:
	var rect := Rect2(-stem_size * 0.5, stem_size)
	if _tileset_tex != null:
		var seg_h := 16.0
		var x := rect.position.x
		var w := stem_size.x
		var total_h := stem_size.y
		if total_h <= seg_h:
			draw_texture_rect_region(_tileset_tex, rect, SRC_MID)
			return
		# Top cap
		draw_texture_rect_region(_tileset_tex, Rect2(x, rect.position.y, w, seg_h), SRC_TOP)
		# Middle segments
		var y := rect.position.y + seg_h
		var bottom_cap_y := rect.end.y - seg_h
		while y < bottom_cap_y - 0.5:
			var slice_h := minf(seg_h, bottom_cap_y - y)
			var src := Rect2(SRC_MID.position.x, SRC_MID.position.y, SRC_MID.size.x, slice_h)
			draw_texture_rect_region(_tileset_tex, Rect2(x, y, w, slice_h), src)
			y += slice_h
		# Bottom root
		draw_texture_rect_region(_tileset_tex, Rect2(x, bottom_cap_y, w, seg_h), SRC_BOT)
		return

	# Fallback procedural draw
	draw_rect(rect, stem_color, true)
	draw_rect(rect, outline_color, false, 1.0)

	var center_rect := Rect2(Vector2(-1.0, rect.position.y + 1.0), Vector2(2.0, stem_size.y - 2.0))
	draw_rect(center_rect, rib_color, true)

	var step_y := 12.0
	var py := rect.position.y + 6.0
	while py < rect.end.y - 4.0:
		draw_line(
			Vector2(rect.position.x + 2.0, py),
			Vector2(rect.end.x - 2.0, py),
			rib_color,
			1.0
		)
		py += step_y
