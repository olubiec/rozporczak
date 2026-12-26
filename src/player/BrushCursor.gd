extends Node2D
## Kursor pedzla, ladunek na grzbiecie i animacja pociagniec. Proceduralnie do czasu sprajtow AG-12.
##  - przy trafieniu w powierzchnie: nawias/luk styczny do sciany (zdzieranie cienkich warstw),
##    osobny znacznik miejsca lepienia przed powierzchnia,
##  - liczba i kolory bryl na grzbiecie (1 bryla = carry_cap / LOAD_DOTS); rysuje je BackLoad,
##  - kopanie: obrot ku celowi, ugryzienie (pierce + squash), iskry/krechy zdzierania, okruchy na grzbiet,
##  - lepienie: obrot ku celowi, przysiad + pierce, okruchy z grzbietu do celu i kreg uderzenia.

const COL_OK := Color(0.93, 0.88, 0.70, 0.72)
const COL_DIG_OK := Color(0.93, 0.88, 0.70, 0.78)
const COL_BLOCKED := Color(0.88, 0.42, 0.38, 0.75)
const COL_REFUSED := Color(0.55, 0.55, 0.55, 0.45)
const MAT_COLORS := {
	0: Color("8f7aa0"), # MAT_SOFT (Podloze: humus / indygo)
	1: Color("c8642c"), # MAT_FELT (filc ryzoidow: rdza)
	2: Color("a8cbd8"), # MAT_QUARTZ (kwarc)
	3: Color("6cc455"), # MAT_MOSS (Korona)
	4: Color("b85a86"), # MAT_THICKET (Gestwina: sliwka)
}
const LOAD_DOTS := 8
const CRUMB_TIME := 0.30
const FX_TIME := 0.24
const REFUSE_TIME := 0.18
const SPARK_TIME := 0.28
const KNOCK_TIME := 0.16
const AIM_SHOW := 1.5        # s: tyle podglad widac po ostatnim ruchu celownika albo pociagnieciu
const AIM_FADE := 0.3
const BODY_CLEAR := 17.0     # px od srodka ciala: tu odmowa lepienia nie rysuje pierscienia na niesporczaku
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
var _load_mat := -1
var _aim_t := 0.0            # s od ostatniego celowania
var _aim_mouse := Vector2.INF


func _ready() -> void:
	top_level = true
	z_as_relative = false
	z_index = 20
	_rng.randomize()
	if brush != null:
		brush.stroke_done.connect(_on_stroke)
		brush.carry_changed.connect(func(_m: float, _c: float) -> void: _sync_load())
	EventBus.brush_refused.connect(_on_refused)


## Bryly na grzbiecie rysuje BackLoad w rigu; tu tylko liczymy, ile ich jest i jakich.
func _sync_load() -> void:
	var rig := brush.player.get(&"rig") as TardigradeSprite
	if rig == null:
		return
	var total_mass := brush.carry_mass()
	if total_mass < Brush.MIN_STROKE_MASS:
		rig.set_load([], false)
		return
	var unit := brush.carry_cap / float(LOAD_DOTS)
	var total_dots := clampi(int(roundf(total_mass / unit)), 1, LOAD_DOTS)
	var active_mats: Array[int] = []
	for m in Brush.PILE_MATERIALS:
		if brush.mass_of(m) >= Brush.MIN_STROKE_MASS:
			active_mats.append(m)
	if active_mats.is_empty():
		rig.set_load([MAT_COLORS.get(brush.pile_mat, MAT_COLORS[0])], brush.is_full())
		return
	var counts := {}
	var exact := {}
	var assigned := 0
	if total_dots >= active_mats.size():
		for m in active_mats:
			var e := (brush.mass_of(m) / total_mass) * float(total_dots)
			exact[m] = e
			counts[m] = 1
			assigned += 1
	else:
		var sorted := active_mats.duplicate()
		sorted.sort_custom(func(a: int, b: int) -> bool: return brush.mass_of(a) > brush.mass_of(b))
		for m in active_mats:
			exact[m] = (brush.mass_of(m) / total_mass) * float(total_dots)
			counts[m] = 0
		for i in total_dots:
			counts[sorted[i]] = 1
			assigned += 1
	while assigned < total_dots:
		var best_m := active_mats[0]
		var best_rem := -INF
		for m in active_mats:
			var rem := float(exact[m]) - float(counts[m])
			if rem > best_rem:
				best_rem = rem
				best_m = m
		counts[best_m] = int(counts[best_m]) + 1
		assigned += 1
	var dots: Array[Color] = []
	for m in active_mats:
		var col: Color = MAT_COLORS.get(m, MAT_COLORS[0])
		for _k in int(counts[m]):
			dots.append(col)
	rig.set_load(dots, brush.is_full())


func _back_point() -> Vector2:
	var rig := brush.player.get(&"rig") as TardigradeSprite
	if rig == null or rig.back_load == null:
		return brush.player.global_position + Vector2(0, -17)
	return rig.visual_transform() * rig.back_load.center()


func _on_refused(pos: Vector2, reason: StringName) -> void:
	if brush == null or not brush.enabled:
		return
	_refuse_t = REFUSE_TIME
	if reason == &"full":
		var rig := brush.player.get(&"rig") as TardigradeSprite
		if rig != null and rig.back_load != null:
			rig.back_load.blink = 0.4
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
	var back := _back_point()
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
	var animating := not _crumbs.is_empty() or not _fx.is_empty() or not _sparks.is_empty() or _refuse_t > 0.0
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
	animating = _track_aim(delta) or animating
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
	if not is_equal_approx(mass, _last_mass) or brush.pile_mat != _load_mat:
		_load_mat = brush.pile_mat
		_sync_load()
	_last_mass = mass
	_last_enabled = brush.enabled
	queue_redraw()


## Podglad widac tylko podczas celowania i pracy pedzlem; w samym marszu nie jezdzi po scianach i po ciele.
## Zwraca true, gdy zmienia sie widocznosc.
func _track_aim(delta: float) -> bool:
	var was := _aim_alpha()
	_aim_t += delta
	var mouse := brush.player.get_viewport().get_mouse_position()
	var stick := brush.using_pad and brush.player.controls.vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down").length() > Tuning.feel.pad_aim_deadzone
	if stick or (not brush.using_pad and mouse.distance_to(_aim_mouse) > 0.5) \
			or brush.player.controls.pressed(&"brush_dig") or brush.player.controls.pressed(&"brush_pile"):
		_aim_t = 0.0
	_aim_mouse = mouse
	return _aim_alpha() != was


func _aim_alpha() -> float:
	return 1.0 - clampf((_aim_t - AIM_SHOW) / AIM_FADE, 0.0, 1.0)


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
	var show := _aim_alpha()
	if brush.enabled and show > 0.0:
		# Subtelny podglad kopania: cienki nawias styczny do powierzchni
		if brush.surface_hit:
			var n := brush.surface_normal
			var tang := Vector2(-n.y, n.x)
			var half := (r + (1.0 if digging else 0.0))
			var sp := brush.surface_pos + shake
			var dig_ok := dig_stat == &""
			var dig_blocked := dig_stat != &"" and dig_stat != &"air"
			var d_col := COL_DIG_OK if dig_ok else (COL_BLOCKED if dig_blocked else COL_REFUSED)
			d_col.a *= show
			var p0 := sp - tang * half + n * 0.5
			var p1 := sp + tang * half + n * 0.5
			var t0 := p0 - n * 2.0
			var t1 := p1 - n * 2.0
			draw_line(p0, p1, d_col, 1.0)
			draw_line(p0, t0, d_col, 1.0)
			draw_line(p1, t1, d_col, 1.0)
		# Subtelny podglad lepienia
		var cp := brush.pile_cursor + shake
		var on_body := cp.distance_to(brush.origin()) < BODY_CLEAR
		if pile_stat == &"":
			draw_circle(cp, r * 0.55, Color(pc, 0.28 * show))
			draw_arc(cp, r, 0.0, TAU, 16, Color(pc, 0.70 * show), 1.0)
		elif on_body:
			pass
		elif pile_stat != &"empty_hands":
			_draw_dashed_ring(cp, r, Color(COL_BLOCKED, 0.60 * show), 1.0)
		elif not brush.surface_hit:
			_draw_dashed_ring(cp, r, Color(COL_REFUSED, 0.28 * show), 1.0)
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
