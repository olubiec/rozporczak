class_name Badge
extends Control
## Zielona plytka z liczba: tyle nowych rzeczy czeka (ksiega mchu w pauzie i na HUD).

const FONT := "res://assets/fonts/pixel_8px.fnt"
const FILL := Color("9cf29a")
const INK := Color("120804")
const HEIGHT := 11.0

var count := 0


func _init(n: int = 0) -> void:
	count = n
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	paint(self, Vector2.ZERO, count, load(FONT))


static func width(n: int, font: Font) -> float:
	return maxf(HEIGHT, ceilf(font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x) + 6.0)


static func paint(on: CanvasItem, at: Vector2, n: int, font: Font) -> void:
	var w := width(n, font)
	# rogi sciete o piksel, ciemny obrys
	on.draw_rect(Rect2(at + Vector2(1, 0), Vector2(w - 2.0, HEIGHT)), INK)
	on.draw_rect(Rect2(at + Vector2(0, 1), Vector2(w, HEIGHT - 2.0)), INK)
	on.draw_rect(Rect2(at + Vector2.ONE, Vector2(w - 2.0, HEIGHT - 2.0)), FILL)
	var text_w := font.get_string_size(str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	on.draw_string(font, (at + Vector2((w - text_w) * 0.5, 9)).round(), str(n), HORIZONTAL_ALIGNMENT_LEFT, -1, 8, INK)
