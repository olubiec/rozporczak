class_name SpringStone
extends Node2D
## Kamien rosy: ziarno kwarcu z peknieciem, z ktorego bez konca saczy sie kondensat (WaterSim.add_spring).
## Sam kamien to teren (kwarc w probkach TerrainChunk); tu tylko nakladka: mokre pekniecie, polysk,
## babel na wylocie i krople splywajace po bokach. Pozycja = wylot wody, kamien lezy ponizej.
## Rysowane proceduralnie do czasu sprajtu (AG-12: spring_stone.png).

const STONE_R := 9.0
const CRACK := Color(0.10, 0.16, 0.20, 0.9)
const WET := Color(0.55, 0.85, 0.92, 0.85)
const GLINT := Color(0.85, 0.97, 1.0, 1.0)
const GLOW := Color(0.45, 0.85, 0.95, 0.12)

var _t := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 1
	_t = fmod(position.x * 0.37, 3.0)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := Vector2(0.0, STONE_R + 4.0)   # srodek kamienia
	# poswiata: cos tu jest (zwlaszcza w ciemnej jaskini)
	var pulse := 0.5 + 0.5 * sin(_t * 1.7)
	draw_circle(Vector2(0, 2), 10.0 + pulse * 2.0, Color(GLOW, GLOW.a * (0.7 + 0.3 * pulse)))
	draw_circle(Vector2(0, 2), 5.0, Color(GLOW, GLOW.a * 1.6))
	# mokry polysk na czubku kamienia
	draw_arc(c, STONE_R - 1.0, PI * 1.18, PI * 1.82, 10, WET, 1.0)
	draw_rect(Rect2(c + Vector2(-5, -STONE_R + 2), Vector2(2, 1)), GLINT)
	# pekniecie od wylotu w dol
	var pts := PackedVector2Array([Vector2(0, 3), Vector2(1, 6), Vector2(-1, 9), Vector2(1, 12), Vector2(0, 15)])
	draw_polyline(pts, CRACK, 1.0)
	draw_line(Vector2(1, 6), Vector2(4, 8), CRACK, 1.0)
	draw_line(Vector2(-1, 9), Vector2(-4, 10), CRACK, 1.0)
	# woda w peknieciu
	draw_line(Vector2(0, 3), Vector2(1, 6), WET, 1.0)
	# babel na wylocie: rosnie i peka co ~1,4 s
	var bt := fmod(_t, 1.4) / 1.4
	var br := lerpf(0.5, 2.5, bt)
	if bt < 0.92:
		draw_arc(Vector2(0, 3.0 - br), br, PI, TAU, 8, GLINT, 1.0)
	else:
		draw_rect(Rect2(Vector2(-3, -1), Vector2(1, 1)), GLINT)
		draw_rect(Rect2(Vector2(2, -2), Vector2(1, 1)), GLINT)
	# krople splywajace po bokach kamienia
	for k in 2:
		var side := -1.0 if k == 0 else 1.0
		var ph := fmod(_t * 0.6 + float(k) * 0.5, 1.0)
		var a := lerpf(PI * 1.5 + side * 0.25, PI * 1.5 + side * 1.35, ph)
		var p := c + Vector2.from_angle(a) * (STONE_R + 0.5)
		draw_rect(Rect2(p.round() - Vector2(0, 1), Vector2(1, 2)), WET)
