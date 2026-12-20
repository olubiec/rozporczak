extends Node2D
## Kursor pedzla (pierscien 7 px) i grudki na grzbiecie gracza. Rysowane proceduralnie do czasu sprajtow AG-12.

const COL_OK := Color(0.93, 0.88, 0.70, 0.85)
const COL_REFUSED := Color(0.55, 0.55, 0.55, 0.7)
const LUMP_COLORS := {0: Color("7a5534"), 1: Color("6b7a3a"), 2: Color("9a948a")}

var brush: Brush


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 20


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if brush == null or brush.player == null:
		return
	var r := Tuning.feel.brush_radius
	var col := COL_REFUSED if brush.refusal_time < 0.35 else COL_OK
	var digging := brush.since_dig < 0.15
	var c := brush.cursor
	if brush.enabled:
		draw_arc(c, r + (0.5 if digging else 0.0), 0.0, TAU, 20, col, 1.0)
		draw_rect(Rect2(c - Vector2(0.5, 0.5), Vector2(1, 1)), col)
	# grudki na grzbiecie: male kulki nad tulowiem, kolor = material
	var p := brush.player.global_position + Vector2(-float(brush.lumps.size() - 1) * 2.5, -19.0)
	for k in brush.lumps.size():
		var lc: Color = LUMP_COLORS.get(brush.lumps[k], LUMP_COLORS[0])
		var q := p + Vector2(float(k) * 5.0, -float(k % 2))
		draw_circle(q, 2.6, Color(0.08, 0.06, 0.04, 0.9))
		draw_circle(q, 2.0, lc)
		draw_circle(q + Vector2(-0.6, -0.6), 0.8, lc.lightened(0.35))
