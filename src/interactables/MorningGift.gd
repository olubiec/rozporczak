class_name MorningGift
extends Area2D
## Prezent po deszczu: unosi sie na kaluzy (albo lezy, gdy wyschla). [E] albo dzgniecie zbiera.

var kind: StringName = &"spore"
var _t := 0.0
var _lift := 0.0
var _lift_t := 0.0


func _ready() -> void:
	add_to_group(&"falls")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	shape.position = Vector2(0, -4)
	add_child(shape)
	z_index = 3


func interact(player: Player) -> void:
	if kind == &"spore":
		if not GameState.eat(&"spore"):
			Juice.float_text(global_position + Vector2(0, -12), "BELLY FULL", Color("FF9A6A"))
			EventBus.action_refused.emit(global_position, &"full")
			return
	else:
		if not GameState.seedling.is_empty():
			Juice.float_text(global_position + Vector2(0, -12), "MOUTH FULL", Color("FF9A6A"))
			EventBus.action_refused.emit(global_position, &"full")
			return
		GameState.seedling = {"wild": true, "tint": 1}
		Herbarium.discover(&"violet")
	GameState.surprise["taken"] = true
	Herbarium.discover(&"surprise")
	Juice.burst(global_position + Vector2(0, -5), _color(), 12, 34.0)
	Juice.tone(1.6, -6.0)
	player.tell(&"interaction_prompt_changed", [""])
	set_deferred(&"monitorable", false)
	queue_free()


func on_pierced(player: Player) -> void:
	interact(player)


func get_prompt_text() -> String:
	return "{interact} Glow spore from the rain" if kind == &"spore" else "{interact} Take the violet seedling"


func _color() -> Color:
	return GameState.food_color(&"spore") if kind == &"spore" else AlgaePatch.VIOLET_LIGHT


func _process(delta: float) -> void:
	_t += delta
	_lift_t -= delta
	if _lift_t <= 0.0:
		_lift_t = 0.25
		var surf := WaterSim.surface_y_at(global_position + Vector2(0, -2))
		_lift = clampf(global_position.y - surf, 0.0, 24.0) if is_finite(surf) else 0.0
	queue_redraw()


func _draw() -> void:
	var col := _color()
	var at := Vector2(0, roundf(-3.0 - _lift + sin(_t * 2.2) * 1.0))
	var pulse := 0.5 + 0.5 * sin(_t * 3.0)
	draw_circle(at, 6.0 + pulse * 3.0, Color(col, 0.22))
	draw_arc(at, 5.0 + pulse * 2.0, 0.0, TAU, 14, Color(1, 1, 1, 0.35 + 0.35 * pulse), 1.0)
	if kind == &"spore":
		draw_circle(at, 2.0, col)
		draw_rect(Rect2(at + Vector2(-1, -1), Vector2(1, 1)), Color.WHITE)
	else:
		draw_line(at + Vector2(0, 2), at + Vector2(-2, -2), AlgaePatch.VIOLET_DARK, 1.0)
		draw_line(at + Vector2(0, 2), at + Vector2(2, -3), AlgaePatch.VIOLET, 1.0)
		draw_rect(Rect2(at + Vector2(-1, -4), Vector2(2, 2)), col)
	# iskra w gore: widac z daleka
	var k := fmod(_t * 0.7, 1.0)
	draw_rect(Rect2(at + Vector2(0, -4.0 - k * 12.0).round(), Vector2(1, 1)), Color(1, 1, 1, 1.0 - k))
