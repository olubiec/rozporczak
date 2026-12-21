extends Node2D
## Kursor pedzla, ladunek na grzbiecie i animacja pociagniec. Proceduralnie do czasu sprajtow AG-12.
##  - przy trafieniu w powierzchnie: nawias/luk styczny do sciany (zdzieranie cienkich warstw),
##    osobny znacznik miejsca lepienia przed powierzchnia,
##  - tobolek na grzbiecie: tyle kulek, ile masy (1 kulka = carry_cap / LOAD_DOTS), kolory wg materialow,
##  - kopanie: obrot ku celowi, ugryzienie (pierce + squash), iskry/krechy zdzierania, okruchy na grzbiet,
##  - lepienie: obrot ku celowi, przysiad + pierce, okruchy z grzbietu do celu i kreg uderzenia.

const COL_OK := Color(0.93, 0.88, 0.70, 0.72)
const COL_DIG_OK := Color(0.93, 0.88, 0.70, 0.78)
const COL_BLOCKED := Color(0.88, 0.42, 0.38, 0.75)
const COL_REFUSED := Color(0.55, 0.55, 0.55, 0.45)
const MAT_COLORS := {
	0: Color("7a5534"), # MAT_SOFT (torf)
	1: Color("b85a2a"), # MAT_FELT (filc ryzoidow)
	2: Color("9a948a"), # MAT_QUARTZ (kwarc)
	3: Color("5da844"), # MAT_MOSS (mech)
	4: Color("8c8634"), # MAT_THICKET (gestwina)
}
const LOAD_DOTS := 8
const CRUMB_TIME := 0.30
const FX_TIME := 0.24
const REFUSE_TIME := 0.18
const SPARK_TIME := 0.28
const KNOCK_TIME := 0.16
const BARREL_CENTER := Vector2(0.0, -6.5)
const BUNDLE_SLOTS: Array[Vector2] = [
	Vector2(-1.4, -3.1),
	Vector2(1.4, -3.1),
	Vector2(-3.8, -2.1),
	Vector2(3.8, -2.1),
	Vector2(0.0, -5.0),
	Vector2(-2.4, -4.5),
	Vector2(2.4, -4.5),
	Vector2(0.0, -6.8),
]
const QUARTZ_CHIP_COLORS: Array[Color] = [
	Color("c8c4bc"),
	Color("9a948a"),
	Color("dfdcd4"),
]
const FELT_CHIP_COLORS: Array[Color] = [
	Color("b85a2a"),
	Color("8f421e"),
	Color("d4844e"),
]

var brush: Brush
var _crumbs: Array[Dictionary] = []   # {from, to, t, col, arc}
var _fx: Array[Dictionary] = []       # {kind, pos, normal, t, col}
var _sparks: Array[Dictionary] = []   # {pos, vel, t, col, size}
var _refuse_t := 0.0
var _refuse_reason: StringName = &""
var _pulse_t := 0.0
var _rng := RandomNumberGenerator.new()

var _last_cursor := Vector2.INF
var _last_pile_cursor := Vector2.INF
var _last_player_pos := Vector2.INF
var _last_player_rot := 0.0
var _last_facing_left := false
var _last_visual_y := 0.0
var _last_hit := false
var _last_digging := false
var _last_pile_mat := -1
var _last_dig_stat: StringName = &""
var _last_pile_stat: StringName = &""
var _last_mass := -1.0
var _last_enabled := false


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 20
	_rng.randomize()
	if brush != null:
		brush.stroke_done.connect(_on_stroke)
	EventBus.brush_refused.connect(_on_refused)


func _body_frame() -> Dictionary:
	var p := brush.player
	var vr: Node2D = p.get(&"visual_root") as Node2D
	var vis_off := vr.position if vr != null else Vector2.ZERO
	var rot := clampf(vr.rotation, deg_to_rad(-48.0), deg_to_rad(48.0)) if vr != null else 0.0
	var is_left := bool(p.get(&"facing_left"))
	var rig = p.get(&"rig")
	var curl := 0.0
	if rig != null and rig.has_method(&"get_curl_amount"):
		curl = float(rig.call(&"get_curl_amount"))
	return {
		"center": p.global_position + vis_off + BARREL_CENTER,
		"rot": rot,
		"facing_sign": 1.0 if is_left else -1.0,
		"curl": curl,
	}


func _on_refused(pos: Vector2, reason: StringName) -> void:
	if brush == null or not brush.enabled:
		return
	_refuse_t = REFUSE_TIME
	_refuse_reason = reason
	if reason == &"quartz" or reason == &"felt_locked":
		var palette: Array[Color] = FELT_CHIP_COLORS if reason == &"felt_locked" else QUARTZ_CHIP_COLORS
		var n := brush.surface_normal if brush.surface_hit else -brush.aim_dir
		var origin_pt := (brush.surface_pos if brush.surface_hit else pos) + n * 1.0
		var base_ang := n.angle()
		var count := 5
		for k in count:
			var a := base_ang + _rng.randf_range(-1.0, 1.0)
			var spd := _rng.randf_range(16.0, 34.0)
			_sparks.append({
				"pos": origin_pt,
				"vel": Vector2.from_angle(a) * spd,
				"t": 0.0,
				"col": palette[k % palette.size()],
				"size": 2 if k < 2 else 1,
			})
		_fx.append({
			"kind": &"knock",
			"pos": origin_pt,
			"normal": n,
			"t": 0.0,
			"col": palette[0],
		})
	queue_redraw()


func _on_stroke(kind: StringName, pos: Vector2, mat: int, mass: float) -> void:
	var col: Color = MAT_COLORS.get(mat, MAT_COLORS[0])
	var n := clampi(int(ceilf(mass * 3.0)), 2, 5)
	var frame := _body_frame()
	var back: Vector2 = (frame["center"] as Vector2) + Vector2(0.0, -3.5).rotated(float(frame["rot"]))
	var aim := pos - brush.origin()
	if absf(aim.x) > 3.0:
		brush.player.set_facing_vector(aim)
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
	_fx.append({
		"kind": kind,
		"pos": pos,
		"normal": brush.surface_normal if brush.surface_hit else -brush.aim_dir,
		"t": 0.0,
		"col": col.lightened(0.25),
	})
	var rig = brush.player.get(&"rig")
	if rig != null:
		if kind == &"dig":
			rig.trigger_pierce(0.26)
			rig.add_squash_impulse(-1.4)
		else:
			rig.trigger_pierce(0.18)
			rig.add_squash_impulse(1.8)
	queue_redraw()


func _process(delta: float) -> void:
	var is_full := brush != null and brush.is_full()
	if is_full:
		_pulse_t += delta
	var animating := is_full or not _crumbs.is_empty() or not _fx.is_empty() or not _sparks.is_empty() or _refuse_t > 0.0
	if _refuse_t > 0.0:
		_refuse_t = maxf(0.0, _refuse_t - delta)
	for k in range(_crumbs.size() - 1, -1, -1):
		_crumbs[k]["t"] = float(_crumbs[k]["t"]) + delta
		if float(_crumbs[k]["t"]) >= CRUMB_TIME:
			_crumbs.remove_at(k)
	for k in range(_fx.size() - 1, -1, -1):
		_fx[k]["t"] = float(_fx[k]["t"]) + delta
		var dur := KNOCK_TIME if _fx[k]["kind"] == &"knock" else FX_TIME
		if float(_fx[k]["t"]) >= dur:
			_fx.remove_at(k)
	for k in range(_sparks.size() - 1, -1, -1):
		_sparks[k]["t"] = float(_sparks[k]["t"]) + delta
		var vel: Vector2 = _sparks[k]["vel"]
		vel.y += 78.0 * delta
		_sparks[k]["vel"] = vel
		_sparks[k]["pos"] = (_sparks[k]["pos"] as Vector2) + vel * delta
		if float(_sparks[k]["t"]) >= SPARK_TIME:
			_sparks.remove_at(k)
	if brush == null or brush.player == null:
		return
	var digging := brush.since_dig < 0.15
	var dig_stat := brush.dig_state
	var pile_stat := brush.pile_state
	var mass := brush.carry_mass()
	var vr: Node2D = brush.player.get(&"visual_root") as Node2D
	var p_rot := vr.rotation if vr != null else 0.0
	var p_vis_y := vr.position.y if vr != null else 0.0
	var p_left := bool(brush.player.get(&"facing_left"))
	var dirty := animating \
		or brush.cursor != _last_cursor \
		or brush.pile_cursor != _last_pile_cursor \
		or brush.player.global_position != _last_player_pos \
		or not is_equal_approx(p_rot, _last_player_rot) \
		or p_left != _last_facing_left \
		or not is_equal_approx(p_vis_y, _last_visual_y) \
		or brush.surface_hit != _last_hit \
		or digging != _last_digging \
		or brush.pile_mat != _last_pile_mat \
		or dig_stat != _last_dig_stat \
		or pile_stat != _last_pile_stat \
		or not is_equal_approx(mass, _last_mass) \
		or brush.enabled != _last_enabled
	if not dirty:
		return
	_last_cursor = brush.cursor
	_last_pile_cursor = brush.pile_cursor
	_last_player_pos = brush.player.global_position
	_last_player_rot = p_rot
	_last_facing_left = p_left
	_last_visual_y = p_vis_y
	_last_hit = brush.surface_hit
	_last_digging = digging
	_last_pile_mat = brush.pile_mat
	_last_dig_stat = dig_stat
	_last_pile_stat = pile_stat
	_last_mass = mass
	_last_enabled = brush.enabled
	queue_redraw()


func _draw_dashed_ring(center: Vector2, radius: float, col: Color, width: float = 1.0) -> void:
	var segs := 6
	var step := TAU / float(segs)
	for k in segs:
		var a0 := step * float(k)
		var a1 := a0 + step * 0.55
		draw_arc(center, radius, a0, a1, 4, col, width)


func _draw() -> void:
	if brush == null or brush.player == null:
		return
	var r := Tuning.feel.brush_radius
	var digging := brush.since_dig < 0.15
	var dig_stat := brush.dig_state
	var pile_stat := brush.pile_state
	var pc: Color = MAT_COLORS.get(brush.pile_mat, MAT_COLORS[0])
	if brush.mass_of(brush.pile_mat) < Brush.MIN_STROKE_MASS:
		pc = COL_REFUSED
	var shake := Vector2.ZERO
	if _refuse_t > 0.0:
		var n_sh := brush.surface_normal if brush.surface_hit else -brush.aim_dir
		var phase := (REFUSE_TIME - _refuse_t) / REFUSE_TIME
		shake = n_sh * (sin(phase * TAU * 2.0) * 1.5 * (1.0 - phase))
	if brush.enabled:
		# Subtelny podglad kopania: cienki nawias styczny do powierzchni
		if brush.surface_hit:
			var n := brush.surface_normal
			var tang := Vector2(-n.y, n.x)
			var half := (r + (1.0 if digging else 0.0))
			var sp := brush.surface_pos + shake
			var dig_ok := dig_stat == &""
			var dig_blocked := dig_stat != &"" and dig_stat != &"air"
			var d_col := COL_DIG_OK if dig_ok else (COL_BLOCKED if dig_blocked else COL_REFUSED)
			var p0 := sp - tang * half + n * 0.5
			var p1 := sp + tang * half + n * 0.5
			var t0 := p0 - n * 2.0
			var t1 := p1 - n * 2.0
			draw_line(p0, p1, d_col, 1.0)
			draw_line(p0, t0, d_col, 1.0)
			draw_line(p1, t1, d_col, 1.0)
		# Subtelny podglad lepienia
		var cp := brush.pile_cursor + shake
		if pile_stat == &"":
			draw_circle(cp, r * 0.55, Color(pc, 0.28))
			draw_arc(cp, r, 0.0, TAU, 16, Color(pc, 0.70), 1.0)
		elif pile_stat != &"empty_hands":
			_draw_dashed_ring(cp, r, Color(COL_BLOCKED, 0.60), 1.0)
		elif not brush.surface_hit:
			_draw_dashed_ring(cp, r, Color(COL_REFUSED, 0.28), 1.0)
	# tobolek: kulki dopasowane do grzbietu i obrotu niesporczaka
	var unit := brush.carry_cap / float(LOAD_DOTS)
	var dots: Array[Color] = []
	for m in Brush.PILE_MATERIALS:
		var n := int(roundf(brush.mass_of(m) / unit))
		for _k in n:
			dots.append(MAT_COLORS.get(m, MAT_COLORS[0]))
	if dots.is_empty() and brush.carry_mass() > 0.05:
		dots.append(MAT_COLORS[0])
	var frame := _body_frame()
	var center: Vector2 = frame["center"]
	var rot: float = float(frame["rot"])
	var facing_sign: float = float(frame["facing_sign"])
	var curl: float = float(frame["curl"])
	var rear_shift := facing_sign * 0.8 * (1.0 - curl)
	var x_comp := lerpf(1.0, 0.72, curl)
	for k in mini(dots.size(), BUNDLE_SLOTS.size()):
		var slot := BUNDLE_SLOTS[k]
		var local_pt := Vector2(slot.x * x_comp + rear_shift, slot.y)
		var q := center + local_pt.rotated(rot)
		q = Vector2(roundf(q.x), roundf(q.y))
		draw_circle(q, 1.85, Color(0.08, 0.06, 0.04, 0.9))
		draw_circle(q, 1.35, dots[k])
		draw_rect(Rect2(q + Vector2(-1.0, -1.0), Vector2(1.0, 1.0)), dots[k].lightened(0.35))
	if brush.is_full():
		var pulse := 0.5 + 0.5 * sin(_pulse_t * 4.5)
		var arc_col := Color(0.98, 0.78, 0.42, lerpf(0.35, 0.92, pulse))
		var arc_w := 1.2
		if _refuse_t > 0.0 and _refuse_reason == &"full":
			var blink := lerpf(0.45, 1.0, absf(sin((REFUSE_TIME - _refuse_t) * 34.0)))
			arc_col = Color(1.0, 0.88, 0.55, blink)
			arc_w = 1.6
		var arc_center := center + Vector2(facing_sign * 0.8, -4.2).rotated(rot)
		draw_arc(arc_center, 6.2, PI * 1.12 + rot, PI * 1.88 + rot, 8, arc_col, arc_w)
	# odpryski odbicia (kwarc / zablokowany filc) w stylu pixel-art
	for spk in _sparks:
		var st := clampf(float(spk["t"]) / SPARK_TIME, 0.0, 1.0)
		var alpha := 1.0 - st
		var scol: Color = spk["col"]
		var spos: Vector2 = spk["pos"]
		var px := Vector2(roundf(spos.x), roundf(spos.y))
		var base_sz := int(spk.get("size", 1))
		if base_sz >= 2 and st < 0.5:
			draw_rect(Rect2(px - Vector2(1.0, 1.0), Vector2(2.0, 2.0)), Color(scol, alpha))
		else:
			draw_rect(Rect2(px, Vector2(1.0, 1.0)), Color(scol, alpha))
	# efekty pociagniec (krechy zdzierania / kreg lepienia / stukniecie)
	for ef in _fx:
		var ep: Vector2 = ef["pos"]
		var ec: Color = ef["col"]
		if ef["kind"] == &"knock":
			var kt := clampf(float(ef["t"]) / KNOCK_TIME, 0.0, 1.0)
			var ka := 1.0 - kt
			var kn: Vector2 = ef["normal"]
			var ktang := Vector2(-kn.y, kn.x)
			var off := lerpf(1.5, 3.5, kt)
			var p_l := ep - ktang * off
			var p_r := ep + ktang * off
			draw_rect(Rect2(Vector2(roundf(p_l.x), roundf(p_l.y)), Vector2(1.0, 1.0)), Color(ec, ka * 0.85))
			draw_rect(Rect2(Vector2(roundf(p_r.x), roundf(p_r.y)), Vector2(1.0, 1.0)), Color(ec, ka * 0.85))
			continue
		var t := clampf(float(ef["t"]) / FX_TIME, 0.0, 1.0)
		var alpha := 1.0 - t
		if ef["kind"] == &"dig":
			var n: Vector2 = ef["normal"]
			var tang := Vector2(-n.y, n.x)
			var spread := lerpf(0.5, 4.5, t)
			draw_line(ep - tang * 2.5 + n * 0.5, ep - tang * 2.5 + n * spread, Color(ec, alpha * 0.65), 1.0)
			draw_line(ep + n * 0.5, ep + n * (spread + 1.0), Color(COL_OK, alpha * 0.65), 1.0)
			draw_line(ep + tang * 2.5 + n * 0.5, ep + tang * 2.5 + n * spread, Color(ec, alpha * 0.65), 1.0)
		else:
			var rad := lerpf(1.5, 5.5, t)
			draw_arc(ep, rad, 0.0, TAU, 12, Color(ec, alpha * 0.55), 1.0)
	# okruchy w locie
	for cr in _crumbs:
		var t := float(cr["t"]) / CRUMB_TIME
		if t < 0.0:
			continue
		var p: Vector2 = (cr["from"] as Vector2).lerp(cr["to"], t) + Vector2(0.0, -sin(t * PI) * float(cr["arc"]))
		draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), cr["col"])
