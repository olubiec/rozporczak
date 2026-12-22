class_name BackLoad
extends Node2D
## Ladunek na grzbiecie: bryly leza w dwoch rzedach na linii plecow, takze gdy cialo wisi na scianie.
## Wezel siedzi w VisualPivot ZA cialem, wiec dolny brzeg bryl zaslania futerko i ladunek jedzie z cialem.

const SLOTS := 8
const ROW_X: Array[float] = [-7.0, -3.5, 0.0, 3.5, 7.0]
const TOP_X: Array[float] = [-3.6, -0.1, 3.4]
const R := 2.1
const SINK := 0.8
const SLOT_SHADE: Array[float] = [-0.07, 0.05, -0.04, 0.08, -0.06, 0.04, -0.05, 0.07]

## Kolory bryl od spodu do gory (kolejnosc = kolejnosc ukladania).
var colors: Array[Color] = []
var full := false
var blink := 0.0
var show_amount := 1.0
var _spots: PackedVector2Array = []
var _t := 0.0


## back(x) -> [punkt grzbietu, kierunek od ciala] w ukladzie pivota; x = px od srodka ciala do przodu.
func update_load(back: Callable, lag: float, delta: float) -> void:
	_t += delta
	blink = maxf(0.0, blink - delta)
	visible = show_amount > 0.02 and not colors.is_empty()
	if not visible:
		return
	_spots.clear()
	for k in mini(colors.size(), SLOTS):
		if k < ROW_X.size():
			# od srodka na boki, zeby maly ladunek lezal na szczycie plecow
			var b: Array = back.call(ROW_X[[2, 1, 3, 0, 4][k]] - 1.0)
			_spots.append(b[0] + b[1] * (R - SINK))
		else:
			var b: Array = back.call(TOP_X[[1, 2, 0][k - ROW_X.size()]] - 1.0 + lag)
			_spots.append(b[0] + b[1] * (R * 2.6 - SINK))
	queue_redraw()


## Punkt, do ktorego leca okruchy (uklad pivota).
func center() -> Vector2:
	return _spots[_spots.size() - 1] if not _spots.is_empty() else Vector2(0, -19)


## Kola bryl (x, y, promien). Film wody owija tez ladunek.
func discs() -> PackedVector3Array:
	var out := PackedVector3Array()
	if visible:
		for s in _spots:
			out.append(Vector3(s.x, s.y, R))
	return out


func _draw() -> void:
	var r := R * show_amount
	var glow := 0.0
	if full:
		glow = 0.35 + 0.35 * sin(_t * 4.5)
	if blink > 0.0:
		glow = absf(sin(blink * 34.0))
	for k in range(mini(_spots.size(), colors.size()) - 1, -1, -1):
		var p := _spots[k].round() + Vector2(0.5, 0.5)
		var c := colors[k]
		if k < SLOT_SHADE.size():
			var sh := SLOT_SHADE[k]
			c = c.lightened(sh) if sh > 0.0 else c.darkened(-sh)
		draw_circle(p, r + 0.7, c.darkened(0.72).lerp(Color("ffd27a"), glow * 0.55))
		draw_circle(p, r, c.darkened(0.28))
		draw_circle(p + Vector2(-0.4, -0.5), r * 0.68, c)
		draw_rect(Rect2(p.floor() + Vector2(-1, -2 if r > 2.0 else -1), Vector2(1, 1)), c.lightened(0.55))
