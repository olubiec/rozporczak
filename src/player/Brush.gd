class_name Brush
extends Node
## Pedzel gracza (C-02, SPEC §2–3): kopanie i lepienie w malym kole pod kursorem.
## Mysz: LPM kopie, PPM lepi, kursor = mysz (zasieg brush_reach).
## Pad: R2 kopie, L2 lepi, prawa galka celuje plynnie, do brush_reach_pad.
## Zmiana materialu do lepienia: Tab / kolko myszy / R3. Wygrywa ostatnio uzyte urzadzenie (M1-E8).
##
## Udzwig to masa (jednostka = jedna probka terenu, ok. 8x8 px), osobno dla kazdego materialu.
## Kopanie przy pelnym udzwigu jest odrzucane (&"full"). Lepienie zuzywa tylko tyle, ile naprawde
## przybylo terenu: probki juz pelne nie biora materialu (TerrainChunk.MASS_UNIT).
##
## Styk z systemami AG (TASKS, kontrakt):
##   felt_unlocked     ustawia system ulepszen (Sztylety II), domyslnie false
##   carry_cap         udzwig w jednostkach masy; beczulka 1 podnosi do Tuning.economy.carry_mass_tun1
##   carry             {material: masa}; carry_mass(), mass_of(mat); zapis serialize()/deserialize()
##   carry_changed     sygnal (masa, udzwig) dla HUD; pile_mat + pile_material_changed dla HUD
##   koszt kopania     brak: kopanie wysusza szybciej (Player.dig_dry_multiplier, PLAN_MVP 3.7)

signal carry_changed(mass: float, cap: float)
signal pile_material_changed(mat: int)
## Dla animacji (BrushCursor): kind = &"dig" / &"pile".
signal stroke_done(kind: StringName, pos: Vector2, mat: int, mass: float)

const BODY_CENTER := Vector2(0.0, -5.0)
const HEAD_OFFSET := Vector2(0.0, -5.0)
## Promien w probkach terenu: male kolo nie zawsze trafia probke siatki 8 px, wiec gestosc zmieniamy
## w kole troche wiekszym. Zasady (wsparcie, blokady) licza sie dla promienia z Tuning.
const DIG_DENSITY_PAD := 2.5
const PILE_DENSITY_PAD := 3.0
const DIG_AMOUNT := 12.0
const PILE_AMOUNT := 22.0
const MIN_STROKE_MASS := 0.02
const PILE_MATERIALS: Array[int] = [WorldGen.MAT_MOSS, WorldGen.MAT_THICKET, WorldGen.MAT_SOFT, WorldGen.MAT_FELT]
const RAY_STEP := 2.0
const DIG_SURFACE_OFFSET := 1.5
const PILE_SURFACE_OFFSET := 3.0

var player: Player
var felt_unlocked := false
var carry_cap := 24.0
var carry := {}
var pile_mat := WorldGen.MAT_SOFT
## Pozycja kursora kopania w swiecie (przycieta do zasiegu i pierwszej powierzchni terenu).
var cursor := Vector2.ZERO
## Pozycja kursora lepienia w swiecie (przed trafiona powierzchnia, nie w srodku sciany).
var pile_cursor := Vector2.ZERO
var surface_hit := false
var surface_pos := Vector2.ZERO
var surface_normal := Vector2.UP
var aim_dir := Vector2.RIGHT
var using_pad := false
## Stan dla kursora: ostatnia odmowa (szarzeje) i czas od ostatniego pociagniecia.
var last_refusal: StringName = &""
var refusal_time := 0.0
var since_dig := 99.0
## Glowny material ostatniego pociagniecia kopania (opor, wysychanie).
var last_dug_mat := WorldGen.MAT_SOFT
var enabled := true
## Cache statusow z dry-runu dla BrushCursor (odswiezany przy zmianie lub co 0.10 s).
var dig_state: StringName = &"air"
var pile_state: StringName = &"empty_hands"

var _pad_dir := Vector2.RIGHT
var _pad_dist := 24.0
var _stroke_timer := 0.0
var _plan_timer := 0.0
var _last_plan_cursor := Vector2.INF
var _last_plan_pile := Vector2.INF
var _last_plan_player := Vector2.INF
var _last_plan_mat := -1
var _last_plan_mass := -1.0
var _plan_dirty := true
var _world: Node = null
var _cursor_node: Node2D


func setup(p: Player) -> void:
	player = p
	carry_cap = Tuning.economy.carry_mass
	_cursor_node = (load("res://src/player/BrushCursor.gd") as GDScript).new()
	_cursor_node.set("brush", self)
	add_child(_cursor_node)


func _world_node() -> Node:
	if not is_instance_valid(_world):
		_world = get_tree().get_first_node_in_group(&"terrain_world")
	return _world


func origin() -> Vector2:
	return player.global_position + BODY_CENTER


func carry_mass() -> float:
	var m := 0.0
	for k in carry:
		m += float(carry[k])
	return m


func mass_of(mat: int) -> float:
	return float(carry.get(mat, 0.0))


func is_full() -> bool:
	return carry_mass() >= carry_cap - MIN_STROKE_MASS


## Nastepny material do lepienia, ktorego cos mamy (Tab / kolko / R3).
## Z nasionami torfowca (beczulka 2) ulepiony torf jest szczelny jak filc.
func _painted_mat() -> int:
	return WorldGen.MAT_FELT if pile_mat == WorldGen.MAT_SOFT and GameState.has_boon(&"seal") else pile_mat


func cycle_pile_material() -> void:
	var k := PILE_MATERIALS.find(pile_mat)
	for step in range(1, PILE_MATERIALS.size() + 1):
		var m: int = PILE_MATERIALS[(k + step) % PILE_MATERIALS.size()]
		if mass_of(m) >= MIN_STROKE_MASS or step == PILE_MATERIALS.size():
			pile_mat = m
			break
	pile_material_changed.emit(pile_mat)


## Mnoznik predkosci od pedzla: kopanie 1/3 (SPEC §2) i ciezar ladunku (do −16% przy pelnym).
func speed_multiplier() -> float:
	var m := 1.0 - Tuning.feel.carry_speed_penalty * clampf(carry_mass() / maxf(carry_cap, 0.01), 0.0, 1.0)
	if since_dig < 0.2:
		m *= Tuning.feel.dig_move_mult
	return maxf(0.1, m)


func _input(event: InputEvent) -> void:
	if not player.controls.owns(event):
		return
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_RIGHT_X or jm.axis == JOY_AXIS_RIGHT_Y or jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT) and absf(jm.axis_value) > 0.3:
			using_pad = true
	elif event is InputEventJoypadButton:
		using_pad = true
	if enabled and player.controls.just(event, &"brush_cycle"):
		cycle_pile_material()


func _physics_process(delta: float) -> void:
	if player == null or player.puppet != null:
		return
	GameState.acting = player.slot
	_tick(delta)
	GameState.acting = 0


func _tick(delta: float) -> void:
	since_dig += delta
	refusal_time += delta
	_update_cursor(delta)
	if enabled:
		_ensure_pile_mat()
		_plan_timer -= delta
		var mass := carry_mass()
		var moved := cursor != _last_plan_cursor \
			or pile_cursor != _last_plan_pile \
			or player.global_position != _last_plan_player \
			or pile_mat != _last_plan_mat \
			or not is_equal_approx(mass, _last_plan_mass)
		if _plan_dirty or moved or _plan_timer <= 0.0:
			dig_state = _dig_plan(cursor, false)["status"]
			pile_state = _pile_plan(pile_cursor, false)["status"]
			_last_plan_cursor = cursor
			_last_plan_pile = pile_cursor
			_last_plan_player = player.global_position
			_last_plan_mat = pile_mat
			_last_plan_mass = mass
			_plan_timer = 0.10
			_plan_dirty = false
	var can_act := enabled and _state_allows()
	var dig := can_act and player.controls.pressed(&"brush_dig")
	var pile := can_act and not dig and player.controls.pressed(&"brush_pile")
	if not dig and not pile:
		_stroke_timer = 0.0
		return
	_stroke_timer -= delta
	if _stroke_timer > 0.0:
		return
	var cadence := Tuning.feel.dig_stroke_time if dig else Tuning.feel.pile_stroke_time
	_stroke_timer = maxf(cadence, 1.0 / Tuning.feel.max_strokes_per_sec)
	if dig:
		if dig_stroke(cursor):
			_stroke_timer *= dig_resistance(last_dug_mat)
	else:
		pile_stroke(pile_cursor)


func _state_allows() -> bool:
	if player.state_machine == null or player.state_machine.current_state == null:
		return false
	var n := player.state_machine.get_state_name()
	return n == &"Crawl" or n == &"Climb" or n == &"Swim"


func _update_cursor(delta: float = 0.016) -> void:
	var o := origin()
	var raw_target := o
	if using_pad:
		# Plynne analogowe celowanie (360°), zasieg jak myszka: z martwa strefa, krzywa i wygładzeniem
		var stick := player.controls.vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
		var mag := stick.length()
		var dz := Tuning.feel.pad_aim_deadzone
		if mag > dz:
			var target_dir := stick / mag
			var t := pow(clampf((mag - dz) / maxf(0.01, 1.0 - dz), 0.0, 1.0), Tuning.feel.pad_aim_curve)
			var target_dist := lerpf(Tuning.feel.brush_min_reach, Tuning.feel.brush_reach_pad, t)
			var alpha := 1.0 - exp(-Tuning.feel.pad_aim_smooth * delta)
			var ang := lerp_angle(_pad_dir.angle(), target_dir.angle(), alpha)
			_pad_dir = Vector2.from_angle(ang)
			_pad_dist = lerpf(_pad_dist, target_dist, alpha)
		elif absf(_pad_dir.x) > 0.01 and player.facing_left != (_pad_dir.x < 0.0):
			_pad_dir.x = -_pad_dir.x
		raw_target = o + _pad_dir * _pad_dist
		aim_dir = _pad_dir
	else:
		var vp := player.get_viewport()
		var target := Coop.mouse_world(player) if vp != null else o
		var off := target - o
		var reach := Tuning.feel.brush_reach
		if off.length() > reach:
			off = off.normalized() * reach
		raw_target = o + off
		if off.length_squared() > 0.25:
			aim_dir = off.normalized()
	_raycast_surface(o, raw_target)


func _raycast_surface(o: Vector2, raw_target: Vector2) -> void:
	var w := _world_node()
	if w == null or o.distance_to(raw_target) < 0.5:
		surface_hit = false
		cursor = raw_target
		pile_cursor = raw_target
		return
	var sources: Array[Vector2] = []
	for cand_src: Vector2 in [o, o + HEAD_OFFSET]:
		if float(w.density_smooth(cand_src)) <= 0.0:
			sources.append(cand_src)
	if sources.is_empty():
		sources.append(o)
	var best_hit := Vector2.ZERO
	var best_dir := Vector2.RIGHT
	var best_d := INF
	for src in sources:
		var diff := raw_target - src
		var dist := diff.length()
		if dist < 0.5:
			surface_hit = false
			cursor = raw_target
			pile_cursor = raw_target
			return
		var dir := diff / dist
		var s := RAY_STEP
		var found := false
		var hit_pt := raw_target
		while s <= dist:
			var pt := src + dir * s
			if float(w.density_smooth(pt)) > 0.0:
				found = true
				hit_pt = pt
				break
			s += RAY_STEP
		if not found:
			surface_hit = false
			cursor = _snap_to_solid(o, raw_target)
			pile_cursor = raw_target
			return
		var d_to_target := hit_pt.distance_to(raw_target)
		if d_to_target < best_d:
			best_d = d_to_target
			best_hit = hit_pt
			best_dir = dir
	surface_hit = true
	surface_pos = best_hit
	var eps := 2.0
	var gx := float(w.density_smooth(best_hit + Vector2(eps, 0.0))) - float(w.density_smooth(best_hit - Vector2(eps, 0.0)))
	var gy := float(w.density_smooth(best_hit + Vector2(0.0, eps))) - float(w.density_smooth(best_hit - Vector2(0.0, eps)))
	var grad := Vector2(-gx, -gy)
	surface_normal = grad.normalized() if grad.length_squared() > 0.0001 else -best_dir
	cursor = best_hit + best_dir * DIG_SURFACE_OFFSET
	pile_cursor = best_hit + surface_normal * PILE_SURFACE_OFFSET
	# Gdy gracz celuje w powierzchnie blisko ciala (ale nie prosto w swoj srodek),
	# wypchnij podglad lepienia delikatnie na zewnatrz po normalnej, zeby latwiej budowac przy sobie.
	var body := _pile_body_rect()
	if o.distance_to(raw_target) >= 9.0 and body.has_point(pile_cursor):
		for push: float in [2.0, 4.0, 6.0]:
			var cand := pile_cursor + surface_normal * push
			if not body.has_point(cand) and cand.distance_to(o) <= Tuning.feel.brush_reach + 2.0:
				pile_cursor = cand
				break


## Cel tuz obok materialu (w zasiegu brush_snap_radius) laduje na nim. Tylko dla kopania.
func _snap_to_solid(o: Vector2, target: Vector2) -> Vector2:
	var w := _world_node()
	var reach := (Tuning.feel.brush_reach_pad if using_pad else Tuning.feel.brush_reach) + DIG_SURFACE_OFFSET
	var r := RAY_STEP
	while r <= Tuning.feel.brush_snap_radius:
		for k in 8:
			var pt := target + Vector2.from_angle(TAU * float(k) / 8.0) * r
			if pt.distance_to(o) <= reach and float(w.density_smooth(pt)) > 0.0:
				return pt
		r += RAY_STEP
	return target


# --------------------------------------------------------------------------------------
# Pociagniecia (publiczne: testy i ewentualne skrypty samouczka)
# --------------------------------------------------------------------------------------

func _ensure_pile_mat() -> void:
	if mass_of(pile_mat) >= MIN_STROKE_MASS:
		return
	for m in PILE_MATERIALS:
		if mass_of(m) >= MIN_STROKE_MASS:
			pile_mat = m
			pile_material_changed.emit(pile_mat)
			return


## Opor materialu: mnoznik odstepu miedzy pociagnieciami.
func dig_resistance(mat: int) -> float:
	var t := Tuning.feel.dig_resistance
	return t[mat] if mat >= 0 and mat < t.size() else 1.0


## Symulacja (dry-run) pociagniecia kopania: jedno zrodlo prawdy dla kursora i dig_stroke.
func _dig_plan(pos: Vector2, want_cells: bool = false) -> Dictionary:
	var w := _world_node()
	if w == null:
		return {"status": &"air", "amount": DIG_AMOUNT, "cells": []}
	var r := Tuning.feel.brush_radius
	var lock := StringName(w.lock_reason(pos, r, true))
	if lock != &"":
		return {"status": lock, "amount": DIG_AMOUNT, "cells": []}
	var max_mat := WorldGen.MAT_FELT if felt_unlocked else WorldGen.MAT_SOFT
	var st := {}
	if want_cells:
		st["cells"] = []
	w.apply_brush(pos, r + DIG_DENSITY_PAD, -DIG_AMOUNT, max_mat, Rect2(), st, WorldGen.MAT_SOFT, INF, true)
	var mats: Dictionary = st.get("mats", {})
	var has_soft := false
	for m in mats:
		if WorldGen.is_soft_mat(int(m)):
			has_soft = true
			break
	var amount := DIG_AMOUNT
	if not has_soft and float(st.get("mass", 0.0)) > 0.0:
		amount = DIG_AMOUNT / Tuning.feel.felt_dig_slowdown
		st = {}
		if want_cells:
			st["cells"] = []
		w.apply_brush(pos, r + DIG_DENSITY_PAD, -amount, max_mat, Rect2(), st, WorldGen.MAT_SOFT, INF, true)
	var cells: Array = st.get("cells", [])
	var mass := float(st.get("mass", 0.0))
	var blocked: Dictionary = st.get("blocked", {})
	if mass < MIN_STROKE_MASS:
		if blocked.has(WorldGen.MAT_FELT) and not felt_unlocked:
			return {"status": &"felt_locked", "amount": amount, "cells": cells}
		if not blocked.is_empty():
			return {"status": &"quartz", "amount": amount, "cells": cells}
		return {"status": &"air", "amount": amount, "cells": cells}
	if is_full():
		return {"status": &"full", "amount": amount, "cells": cells}
	return {"status": &"", "amount": amount, "cells": cells}


## Sprawdza, czy kopanie w `pos` jest dozwolone. Zwraca `&""` gdy OK albo kod odmowy.
func dig_status(pos: Vector2) -> StringName:
	return _dig_plan(pos, false)["status"]


## Jedno pociagniecie kopania w punkcie. Zwraca true, gdy cos wykopano.
func dig_stroke(pos: Vector2) -> bool:
	var plan := _dig_plan(pos, false)
	var status: StringName = plan["status"]
	if status == &"air":
		return false
	if status != &"":
		return _refuse(pos, status)
	var w := _world_node()
	var r := Tuning.feel.brush_radius
	var amount := float(plan["amount"])
	var max_mat := WorldGen.MAT_FELT if felt_unlocked else WorldGen.MAT_SOFT
	var st := {}
	w.apply_brush(pos, r + DIG_DENSITY_PAD, -amount, max_mat, Rect2(), st, WorldGen.MAT_SOFT, carry_cap - carry_mass())
	var got := float(st.get("mass", 0.0))
	if got < MIN_STROKE_MASS:
		return false
	var main_mat := WorldGen.MAT_SOFT
	var best := 0.0
	var mats: Dictionary = st["mats"]
	for m in mats:
		carry[m] = mass_of(m) + float(mats[m])
		if float(mats[m]) > best:
			best = float(mats[m])
			main_mat = m
	last_dug_mat = main_mat
	since_dig = 0.0
	_plan_dirty = true
	carry_changed.emit(carry_mass(), carry_cap)
	EventBus.brush_dug.emit(pos, main_mat, got)
	stroke_done.emit(&"dig", pos, main_mat, got)
	return true


## Prostokat ciala uzywany do blokowania lepienia na sobie:
## rozszerzony w bok i w gore o self_pile_margin, ale nie w dol pod stopy.
func _pile_body_rect() -> Rect2:
	var m := Tuning.feel.self_pile_margin
	var r := player_rect()
	return Rect2(r.position.x - m, r.position.y - m, r.size.x + m * 2.0, r.size.y + m)


## Symulacja (dry-run) pociagniecia lepienia: jedno zrodlo prawdy dla kursora i pile_stroke.
func _pile_plan(pos: Vector2, want_cells: bool = false) -> Dictionary:
	var w := _world_node()
	if w == null:
		return {"status": &"no_room", "cells": []}
	var has_any := false
	for m in PILE_MATERIALS:
		if mass_of(m) >= MIN_STROKE_MASS:
			has_any = true
			break
	if not has_any:
		return {"status": &"empty_hands", "cells": []}
	var r := Tuning.feel.brush_radius
	var lock := StringName(w.lock_reason(pos, r, false))
	if lock != &"":
		return {"status": lock, "cells": []}
	# M2-E3: nie zamurujemy sami siebie
	var body := _pile_body_rect()
	var free_pts := 0
	for o in _circle_points(r):
		if not body.has_point(pos + o):
			free_pts += 1
	if free_pts == 0:
		return {"status": &"self", "cells": []}
	# M2-E9: grudka musi dotykac istniejacego materialu
	var supported := false
	for o in _circle_points(r + 12.0):
		if w.density_smooth(pos + o) > 0.0:
			supported = true
			break
	if not supported:
		return {"status": &"no_support", "cells": []}
	# M2-E4: woda musi miec dokad uciec
	if not WaterSim.can_displace_at(pos):
		return {"status": &"no_room", "cells": []}
	var st := {}
	if want_cells:
		st["cells"] = []
	w.apply_brush(pos, r + PILE_DENSITY_PAD, PILE_AMOUNT, WorldGen.MAT_SOFT, body, st, _painted_mat(), mass_of(pile_mat), true)
	var cells: Array = st.get("cells", [])
	if float(st.get("mass", 0.0)) < 0.001 and int(st.get("changed", 0)) == 0:
		return {"status": &"no_room", "cells": cells}
	return {"status": &"", "cells": cells}


## Sprawdza, czy lepienie w `pos` jest dozwolone. Zwraca `&""` gdy OK albo kod odmowy.
func pile_status(pos: Vector2) -> StringName:
	_ensure_pile_mat()
	return _pile_plan(pos, false)["status"]


## Jedno pociagniecie lepienia wybranym materialem. Zwraca true, gdy cos zalepiono.
func pile_stroke(pos: Vector2) -> bool:
	var w := _world_node()
	if w == null:
		return false
	var r := Tuning.feel.brush_radius
	_ensure_pile_mat()
	var status: StringName = _pile_plan(pos, false)["status"]
	if status != &"":
		return _refuse(pos, status)
	var body := _pile_body_rect()
	var st := {}
	w.apply_brush(pos, r + PILE_DENSITY_PAD, PILE_AMOUNT, WorldGen.MAT_SOFT, body, st, _painted_mat(), mass_of(pile_mat))
	var used := float(st.get("mass", 0.0))
	if used < 0.001 and int(st.get("changed", 0)) == 0:
		# wszystko w kole juz pelne: nic nie zuzywamy
		return _refuse(pos, &"no_room")
	carry[pile_mat] = maxf(0.0, mass_of(pile_mat) - used)
	if float(carry[pile_mat]) < 0.001:
		carry.erase(pile_mat)
	_plan_dirty = true
	carry_changed.emit(carry_mass(), carry_cap)
	EventBus.brush_piled.emit(pos, pile_mat, used)
	stroke_done.emit(&"pile", pos, pile_mat, used)
	return true


## Hitbox gracza w swiecie (kapsula 22,5 x 10 px nad stopami).
func player_rect() -> Rect2:
	return Rect2(player.global_position + Vector2(-11.25, -10.0), Vector2(22.5, 10.0))


func _refuse(pos: Vector2, reason: StringName) -> bool:
	if last_refusal != reason or refusal_time > 0.4:
		EventBus.brush_refused.emit(pos, reason)
	last_refusal = reason
	refusal_time = 0.0
	return false


func _circle_points(r: float) -> Array[Vector2]:
	var pts: Array[Vector2] = [Vector2.ZERO]
	for k in 8:
		var a := TAU * float(k) / 8.0
		pts.append(Vector2(cos(a), sin(a)) * r * 0.7)
	return pts


# --------------------------------------------------------------------------------------
# Zapis (AG-06)
# --------------------------------------------------------------------------------------

func serialize() -> Dictionary:
	var c := {}
	for m in carry:
		c[str(m)] = float(carry[m])
	return {"carry": c, "pile_mat": pile_mat, "felt": felt_unlocked, "cap": carry_cap}


func deserialize(d: Dictionary) -> void:
	carry.clear()
	var c: Dictionary = d.get("carry", {})
	for k in c:
		carry[int(k)] = float(c[k])
	pile_mat = int(d.get("pile_mat", WorldGen.MAT_SOFT))
	felt_unlocked = bool(d.get("felt", false))
	carry_cap = float(d.get("cap", Tuning.economy.carry_mass))
	carry_changed.emit(carry_mass(), carry_cap)
