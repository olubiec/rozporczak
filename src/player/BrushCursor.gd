extends Node2D
## Kursor pedzla, ladunek na grzbiecie i animacja pociagniec. Proceduralnie do czasu sprajtow AG-12.
##  - pierscien kursora; srodek w kolorze materialu do lepienia (szary po odmowie),
##  - tobolek na grzbiecie: tyle kulek, ile masy (1 kulka = carry_cap / LOAD_DOTS), kolory wg materialow,
##  - kopanie: okruchy leca z miejsca kopania na grzbiet + ugryzienie (animacja pierce),
##  - lepienie: okruchy leca z grzbietu do kursora + przysiad.

const COL_OK := Color(0.93, 0.88, 0.70, 0.85)
const COL_REFUSED := Color(0.55, 0.55, 0.55, 0.7)
const MAT_COLORS := {0: Color("7a5534"), 1: Color("6b7a3a"), 2: Color("9a948a")}
const LOAD_DOTS := 8
const CRUMB_TIME := 0.22
const BACK := Vector2(0.0, -19.0)

var brush: Brush
var _crumbs: Array[Dictionary] = []   # {from, to, t, col, arc}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 20
	_rng.randomize()
	if brush != null:
		brush.stroke_done.connect(_on_stroke)


func _on_stroke(kind: StringName, pos: Vector2, mat: int, mass: float) -> void:
	var col: Color = MAT_COLORS.get(mat, MAT_COLORS[0])
	var n := clampi(int(ceilf(mass * 3.0)), 2, 5)
	var back := brush.player.global_position + BACK
	for k in n:
		var jitter := Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-3.0, 3.0))
		var c := {"t": -float(k) * 0.03, "col": col.lightened(_rng.randf_range(-0.1, 0.2)), "arc": _rng.randf_range(6.0, 12.0)}
		if kind == &"dig":
			c["from"] = pos + jitter
			c["to"] = back + Vector2(_rng.randf_range(-4.0, 4.0), 0.0)
		else:
			c["from"] = back + Vector2(_rng.randf_range(-4.0, 4.0), 0.0)
			c["to"] = pos + jitter
		_crumbs.append(c)
	var rig = brush.player.get(&"rig")
	if rig != null:
		if kind == &"dig":
			rig.trigger_pierce(0.18)
			rig.add_squash_impulse(-0.5)
		else:
			rig.add_squash_impulse(0.7)


func _process(delta: float) -> void:
	for k in range(_crumbs.size() - 1, -1, -1):
		_crumbs[k]["t"] = float(_crumbs[k]["t"]) + delta
		if float(_crumbs[k]["t"]) >= CRUMB_TIME:
			_crumbs.remove_at(k)
	queue_redraw()


func _draw() -> void:
	if brush == null or brush.player == null:
		return
	var r := Tuning.feel.brush_radius
	var refused := brush.refusal_time < 0.35
	var col := COL_REFUSED if refused else COL_OK
	var digging := brush.since_dig < 0.15
	var c := brush.cursor
	if brush.enabled:
		draw_arc(c, r + (0.5 if digging else 0.0), 0.0, TAU, 16, col, 1.0)
		var pc: Color = MAT_COLORS.get(brush.pile_mat, MAT_COLORS[0])
		if brush.mass_of(brush.pile_mat) < Brush.MIN_STROKE_MASS:
			pc = COL_REFUSED
		draw_rect(Rect2(c - Vector2(1, 1), Vector2(2, 2)), pc)
	# tobolek: kulki w dwoch rzedach nad grzbietem
	var unit := brush.carry_cap / float(LOAD_DOTS)
	var dots: Array[Color] = []
	for m in Brush.PILE_MATERIALS:
		var n := int(roundf(brush.mass_of(m) / unit))
		for _k in n:
			dots.append(MAT_COLORS.get(m, MAT_COLORS[0]))
	if dots.is_empty() and brush.carry_mass() > 0.05:
		dots.append(MAT_COLORS[0])
	var base := brush.player.global_position + BACK
	for k in dots.size():
		var row := k / 4
		var col_i := k % 4
		var q := base + Vector2((float(col_i) - 1.5) * 4.0 + float(row) * 2.0, -float(row) * 3.5)
		draw_circle(q, 2.4, Color(0.08, 0.06, 0.04, 0.9))
		draw_circle(q, 1.8, dots[k])
		draw_circle(q + Vector2(-0.5, -0.5), 0.7, dots[k].lightened(0.35))
	if brush.is_full():
		draw_arc(base + Vector2(0, -2), 9.0, PI * 1.1, PI * 1.9, 8, Color(0.95, 0.75, 0.4, 0.8), 1.0)
	# okruchy w locie
	for cr in _crumbs:
		var t := float(cr["t"]) / CRUMB_TIME
		if t < 0.0:
			continue
		var p: Vector2 = (cr["from"] as Vector2).lerp(cr["to"], t) + Vector2(0.0, -sin(t * PI) * float(cr["arc"]))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), cr["col"])
