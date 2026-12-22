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

var stone_offset := Vector2(0.0, STONE_R + 4.0)
var stone_r := STONE_R
var flow_side := 0.0
var _t := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 1
	_t = fmod(position.x * 0.37, 3.0)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var c := stone_offset
	var sr := stone_r
	# poswiata: cos tu jest (zwlaszcza w ciemnej jaskini)
	var pulse := 0.5 + 0.5 * sin(_t * 1.7)
	draw_circle(Vector2(0, 2), 9.0 + pulse * 1.5, Color(GLOW, GLOW.a * (0.7 + 0.3 * pulse)))
	draw_circle(Vector2(0, 2), 4.5, Color(GLOW, GLOW.a * 1.5))
	# mokry polysk na czubku kamienia
	draw_arc(c, sr - 1.0, PI * 1.18, PI * 1.82, 10, WET, 1.0)
	draw_rect(Rect2(c + Vector2(-sr * 0.55, -sr + 2.0), Vector2(2, 1)), GLINT)
	# pekniecie od gory kamienia w dol
	var top := c + Vector2(0.0, -sr + 1.0)
	var pts := PackedVector2Array([top, top + Vector2(1, 3), top + Vector2(-1, 6), top + Vector2(1, 9), top + Vector2(0, minf(12.0, sr * 1.5))])
	draw_polyline(pts, CRACK, 1.0)
	draw_line(top + Vector2(1, 3), top + Vector2(3, 5), CRACK, 1.0)
	draw_line(top + Vector2(-1, 6), top + Vector2(-3, 7), CRACK, 1.0)
	# woda w peknieciu
	draw_line(top, top + Vector2(1, 3), WET, 1.0)
	# wzbieranie wody przy wylocie (2-3 pulsujace luki)
	for k in 2:
		var wt := fmod(_t * 0.9 + float(k) * 0.5, 1.0)
		var wr := lerpf(1.5, 4.5, wt)
		draw_arc(Vector2(0, 1.5), wr, PI * 1.1, PI * 1.9, 6, Color(WET, (1.0 - wt) * 0.58), 1.0)
	# bable w wodzie: tylko gdy wylot jest przykryty woda, rosna od szczeliny do lustra i tam pekaja
	if WaterSim.is_attached():
		var surf_y := WaterSim.surface_y_at(global_position)
		if not is_finite(surf_y):
			surf_y = WaterSim.surface_y_at(global_position + Vector2(0.0, 4.0))
		if is_finite(surf_y):
			var local_surf := surf_y - global_position.y
			if local_surf < 1.5:
				var y_start := 1.5
				var y_end := maxf(local_surf + 0.5, -18.0)
				if y_start - y_end >= 2.0:
					for k in 3:
						var period := 1.3 + float(k) * 0.35
						var ph := fmod(_t / period + float(k) * 0.37, 1.0)
						var base_x := float(k - 1) * 1.2
						if ph < 0.88:
							var u := ph / 0.88
							var by := lerpf(y_start, y_end, u)
							if by <= local_surf:
								continue
							var bx := base_x + sin(_t * 3.5 + float(k) * 2.1 + u * 4.0) * 1.4
							var br := 1.0 if k == 0 else (1.4 if u > 0.35 else 1.0)
							var bp := Vector2(bx, by).round() + Vector2(0.5, 0.5)
							draw_circle(bp, br, Color(0.25, 0.62, 0.70, 0.42))
							draw_arc(bp, br, 0.0, TAU, 8, Color(0.74, 0.93, 0.95, 0.82), 1.0)
							draw_rect(Rect2(bp.floor() + Vector2(-1, -1), Vector2(1, 1)), Color(0.92, 0.99, 1.0, 0.95))
						elif ph < 0.98:
							var bx_end := roundf(base_x + sin(_t * 3.5 + float(k) * 2.1 + 4.0) * 1.4)
							var pop_y := roundf(local_surf)
							var pop_col := Color(0.85, 0.97, 1.0, 0.75)
							draw_rect(Rect2(Vector2(bx_end - 1.0, pop_y), Vector2(1, 1)), pop_col)
							draw_rect(Rect2(Vector2(bx_end + 1.0, pop_y), Vector2(1, 1)), pop_col)
							draw_rect(Rect2(Vector2(bx_end, pop_y - 1.0), Vector2(1, 1)), pop_col)
	# krople splywajace po zboczu od wylotu (zrodlo powierzchniowe) albo po bokach kamienia
	if flow_side != 0.0:
		for k in 2:
			var ph := fmod(_t * 0.85 + float(k) * 0.5, 1.0)
			var p := Vector2(flow_side * (1.0 + ph * 6.0), 1.0 + ph * 3.0)
			draw_rect(Rect2(p.round(), Vector2(1, 1)), Color(WET, (1.0 - ph * 0.5) * 0.8))
	else:
		for k in 2:
			var side := -1.0 if k == 0 else 1.0
			var ph := fmod(_t * 0.6 + float(k) * 0.5, 1.0)
			var a := lerpf(PI * 1.5 + side * 0.25, PI * 1.5 + side * 1.35, ph)
			var p := c + Vector2.from_angle(a) * (sr + 0.5)
			draw_rect(Rect2(p.round() - Vector2(0, 1), Vector2(1, 2)), WET)
