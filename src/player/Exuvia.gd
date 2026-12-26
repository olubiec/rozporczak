class_name Exuvia
extends Node2D
## Pusty oskorek po linieniu (_archiwum/plany/MOLT_ANIMATION.md): sam kontur i faldy, rozciecie z przodu, puste
## rurki nog z pazurkami, jaja w srodku. Powstaje z tych samych promieni co zywe cialo.
## Punkt (0, 0) to srodek na ziemi.

const LINE := Color(0.95, 0.89, 0.72)
const FILL := Color(0.95, 0.89, 0.72)
const HALF := 11.0

## 0 = swiezo zrzucony (napiety), 1 = opadniety do ~60% wysokosci i pognieciony.
var sag := 0.0
var fade := 1.0
var facing := 1.0
var eggs := 0:
	set(v):
		eggs = v
		queue_redraw()
## Jaja drgaja w dzien przed wykluciem; _process dziala tylko wtedy.
var tremble := false:
	set(v):
		tremble = v
		set_process(v)
		queue_redraw()
var _t := 0.0


func _ready() -> void:
	set_process(tremble)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


## Przesuniecie i-tego jaja: krotkie serie drgan z przerwami.
func egg_offset(i: int) -> Vector2:
	if not tremble or sin(_t * 2.3 + i * 1.7) < 0.3:
		return Vector2.ZERO
	return Vector2(roundf(sin(_t * 31.0 + i)) * Tuning.world.egg_tremble_px, 0.0)


func _init(dir: float = 1.0) -> void:
	facing = dir


func set_sag(v: float) -> void:
	sag = v
	queue_redraw()


func _outline() -> PackedVector2Array:
	var high := lerpf(1.0, 0.6, sag)
	var back := PackedVector2Array()
	var belly := PackedVector2Array()
	for i in 13:
		var u := i / 12.0
		var x := lerpf(-HALF, HALF, u)
		var k := u * 5.0
		var j := mini(int(k), 4)
		var rb := lerpf(TardigradeBody.R_BACK[j], TardigradeBody.R_BACK[j + 1], k - j)
		var rv := lerpf(TardigradeBody.R_BELLY[j], TardigradeBody.R_BELLY[j + 1], k - j)
		var wrinkle := sag * (1.2 if i % 3 == 1 else 0.0)
		back.append(Vector2(x * facing, -rv * high - (rb - wrinkle) * high))
		belly.append(Vector2(x * facing, -rv * high + rv * high * 0.9))
	# rozciecie z przodu: kontur nie domyka sie przy glowie
	var out := PackedVector2Array()
	out.append(belly[12] + Vector2(-1.0 * facing, -1.0))
	for i in range(12, -1, -1):
		out.append(belly[i])
	out.append_array(back)
	out.append(back[12] + Vector2(1.5 * facing, 2.0))
	return out


func _draw() -> void:
	var a := fade * 0.7
	var line := _outline()
	# ciemny cien pod konturem: skora musi byc czytelna takze na tle zaru w norce
	for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1)]:
		var dark := line.duplicate()
		for i in dark.size():
			dark[i] += o
		draw_polyline(dark, Color(0.16, 0.08, 0.05, a * 0.8), 1.0)
	draw_colored_polygon(line.slice(1, line.size() - 1), Color(FILL, a * lerpf(0.42, 0.24, sag)))
	for k in 4:
		var x := (-9.0 + 5.6 * k) * facing
		var foot := Vector2(x - (1.0 if k == 0 else 0.0) * facing, 1.0)
		draw_line(Vector2(x - 1.0, -2.0), foot + Vector2(-1, 0), Color(LINE, a * 0.7), 1.0)
		draw_line(Vector2(x + 1.5, -2.0), foot + Vector2(1, 0), Color(LINE, a * 0.7), 1.0)
		draw_rect(Rect2(foot + Vector2(-1.5, 0), Vector2(1, 1)), Color(1, 1, 1, fade * 0.8))
		draw_rect(Rect2(foot + Vector2(1.0, 0), Vector2(1, 1)), Color(1, 1, 1, fade * 0.8))
	draw_polyline(line, Color(LINE, a), 1.0)
	var high := lerpf(1.0, 0.6, sag)
	for x: float in [-5.0, 0.0, 5.0]:
		var top := Vector2(x * facing, -9.5 * high)
		draw_polyline(PackedVector2Array([top, top + Vector2(-1.0 * facing, 3.0 * high), top + Vector2(0.5, 5.5 * high)]),
				Color(LINE, a * 0.6), 1.0)
	for i in eggs:
		var p := Vector2(-4.0 + 4.0 * i, -3.0 - (i % 2)) + egg_offset(i)
		draw_circle(p, 1.6, Color(1.0, 0.95, 0.8, 0.95))
		draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), Color.WHITE)
