class_name Residents
extends Node2D
## Obudzone beczulki w domu (SPEC §11). Kazdy domownik je 1 kes na dobe; glodny spi i nie daje bonusu.

var _t := 0.0


func _ready() -> void:
	z_index = 3
	add_child(PatchGuard.new())


func _process(delta: float) -> void:
	_t += delta
	global_position = GameState.active_shelter_pos.round()
	queue_redraw()


func _draw() -> void:
	var slot := 0
	for id in Tun.ORDER:
		var d: Dictionary = GameState.tuns.get(id, {})
		if not bool(d.get("awake", false)):
			continue
		var at := Vector2(-24.0 - 13.0 * slot, -5.0)
		var col: Color = [Color("6fa8c4"), Color("7ea84e"), Color("e8b04a")][id - 1]
		if bool(d.get("hungry", false)):
			Tun.draw_barrel(self, at, col.darkened(0.45), 0.8)
			var k := fmod(_t + slot, 2.0)
			draw_rect(Rect2(at + Vector2(4, -6 - k * 3.0), Vector2(1, 1)), Color(1, 1, 1, 1.0 - k * 0.5))
		else:
			var bob := roundf(sin(_t * 3.0 + slot * 2.0) * 0.6)
			Tun.draw_barrel(self, at + Vector2(0, bob - 1.0), col, 0.85)
			for x: float in [-4.0, -1.0, 2.0, 5.0]:
				draw_rect(Rect2(at + Vector2(x - 0.5, 2), Vector2(1, 2)), col.darkened(0.4))
			draw_rect(Rect2(at + Vector2(4, bob - 3.0), Vector2(1, 1)), Color("120c0e"))
		slot += 1
