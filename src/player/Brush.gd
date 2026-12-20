class_name Brush
extends Node
## Pedzel gracza (C-02, SPEC §2–3): kopanie i lepienie w kole pod kursorem.
## Mysz: LPM kopie, PPM lepi, kursor = mysz. Pad: R2 kopie, L2 lepi, prawa galka celuje.
## Wygrywa ostatnio uzyte urzadzenie (M1-E8). Kursor nie wychodzi poza zasieg (brush_reach).
##
## Styk z systemami AG (TASKS, kontrakt):
##   felt_unlocked     ustawia system ulepszen (Sztylety II), domyslnie false
##   carry_cap         udzwig w grudkach; beczulka 1 podnosi do Tuning.economy.carry_lumps_tun1
##   lumps             materialy niesionych grudek (zapis: serialize()/deserialize())
##   koszt kopania     /root/Economy: belly_t (int dziesiatych) i spend_belly_t(t) -> bool;
##                     bez autoloadu Economy kopanie jest darmowe (do czasu AG-03)
##   dzien             /root/DayCycle.day (ubite sciezki); bez autoloadu dzien = 0

signal lumps_changed(count: int, cap: int)

const BODY_CENTER := Vector2(0.0, -5.0)
## Promien w probkach terenu: koło 7 px nie zawsze trafia probke siatki 8 px, wiec gestosc
## zmieniamy w kole o pol komorki wiekszym. Zasady (wsparcie, blokady) licza sie dla promienia z SPEC.
const DENSITY_PAD := 4.0
const DIG_AMOUNT := 40.0
const PILE_AMOUNT := 40.0
const SPILL_SEARCH := 64.0

var player: Player
var felt_unlocked := false
var carry_cap := 4
var lumps: Array[int] = []
## Pozycja kursora w swiecie (po przycieciu do zasiegu).
var cursor := Vector2.ZERO
var using_pad := false
## Stan dla kursora: ostatnia odmowa (szarzeje) i czas od ostatniego pociagniecia.
var last_refusal: StringName = &""
var refusal_time := 0.0
var since_dig := 99.0
var enabled := true

var _pad_offset := Vector2(14.0, 4.0)
var _stroke_timer := 0.0
var _felt_strokes := 0
var _world: Node = null
var _cursor_node: Node2D


func setup(p: Player) -> void:
	player = p
	carry_cap = Tuning.economy.carry_lumps
	_cursor_node = (load("res://src/player/BrushCursor.gd") as GDScript).new()
	_cursor_node.set("brush", self)
	add_child(_cursor_node)


func _world_node() -> Node:
	if not is_instance_valid(_world):
		_world = get_tree().get_first_node_in_group(&"terrain_world")
	return _world


func origin() -> Vector2:
	return player.global_position + BODY_CENTER


func is_full() -> bool:
	return lumps.size() >= carry_cap


## Mnoznik predkosci od pedzla: kopanie 1/3 (SPEC §2) i ciezar grudek (−4% kazda, SPEC §1).
func speed_multiplier() -> float:
	var m := 1.0 - Tuning.feel.lump_speed_penalty * float(lumps.size())
	if since_dig < 0.2:
		m *= Tuning.feel.dig_move_mult
	return maxf(0.1, m)


func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_RIGHT_X or jm.axis == JOY_AXIS_RIGHT_Y or jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT) and absf(jm.axis_value) > 0.3:
			using_pad = true
	elif event is InputEventJoypadButton:
		using_pad = true


func _physics_process(delta: float) -> void:
	if player == null:
		return
	since_dig += delta
	refusal_time += delta
	_update_cursor()
	var can_act := enabled and _state_allows()
	var dig := can_act and Input.is_action_pressed(&"brush_dig")
	var pile := can_act and not dig and Input.is_action_pressed(&"brush_pile")
	if not dig and not pile:
		_stroke_timer = 0.0
		return
	_stroke_timer -= delta
	if _stroke_timer > 0.0:
		return
	_stroke_timer = maxf(Tuning.feel.stroke_time, 1.0 / Tuning.feel.max_strokes_per_sec)
	if dig:
		dig_stroke(cursor)
	else:
		pile_stroke(cursor)


func _state_allows() -> bool:
	if player.state_machine == null or player.state_machine.current_state == null:
		return false
	var n := player.state_machine.get_state_name()
	return n == &"Crawl" or n == &"Climb" or n == &"Swim"


func _update_cursor() -> void:
	var o := origin()
	var reach := Tuning.feel.brush_reach
	var target: Vector2
	if using_pad:
		var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
		if stick.length() > 0.2:
			_pad_offset = stick.normalized() * reach * clampf(stick.length(), 0.35, 1.0)
		elif player.facing_left != (_pad_offset.x < 0.0):
			_pad_offset.x = -_pad_offset.x
		target = o + _pad_offset
	else:
		var vp := player.get_viewport()
		target = player.get_global_mouse_position() if vp != null else o
	var off := target - o
	if off.length() > reach:
		off = off.normalized() * reach
	cursor = o + off


# --------------------------------------------------------------------------------------
# Pociagniecia (publiczne: testy i ewentualne skrypty samouczka)
# --------------------------------------------------------------------------------------

## Jedno pociagniecie kopania w punkcie. Zwraca true, gdy cos wykopano.
func dig_stroke(pos: Vector2) -> bool:
	var w := _world_node()
	if w == null:
		return false
	var r := Tuning.feel.brush_radius
	var lock := StringName(w.lock_reason(pos, r, true))
	if lock != &"":
		return _refuse(pos, lock)
	# co jest w kole: najgestsza probka decyduje o materiale (M3-E1)
	var best_d := 0.0
	var mat := -1
	var has_soft := false
	var has_felt := false
	for o in _circle_points(r):
		var d: float = w.density_smooth(pos + o)
		if d > 0.0:
			var m: int = w.material_at(pos + o)
			has_soft = has_soft or m == WorldGen.MAT_SOFT
			has_felt = has_felt or m == WorldGen.MAT_FELT
			if d > best_d:
				best_d = d
				mat = m
	if mat < 0:
		return false
	if not has_soft and not has_felt:
		return _refuse(pos, &"quartz")
	if not has_soft and not felt_unlocked:
		return _refuse(pos, &"felt_locked")
	var cost := Tuning.economy.dig_cost_t
	var eco := get_node_or_null(^"/root/Economy")
	if eco != null and int(eco.get(&"belly_t")) < cost:
		return _refuse(pos, &"belly_empty")
	var dig_mat := WorldGen.MAT_SOFT if has_soft else WorldGen.MAT_FELT
	var amount := DIG_AMOUNT
	if dig_mat == WorldGen.MAT_FELT:
		amount /= float(Tuning.feel.felt_strokes_per_lump)
	var max_mat := WorldGen.MAT_FELT if felt_unlocked else WorldGen.MAT_SOFT
	w.apply_brush(pos, r + DENSITY_PAD, -amount, max_mat)
	if eco != null and eco.has_method(&"spend_belly_t"):
		eco.call(&"spend_belly_t", cost)
	since_dig = 0.0
	var got_lump := true
	if dig_mat == WorldGen.MAT_FELT:
		_felt_strokes += 1
		got_lump = _felt_strokes % Tuning.feel.felt_strokes_per_lump == 0
	if got_lump:
		if is_full():
			_spill_below(pos)
		else:
			lumps.append(dig_mat)
			lumps_changed.emit(lumps.size(), carry_cap)
	EventBus.brush_dug.emit(pos, dig_mat, lumps.size())
	return true


## Jedno pociagniecie lepienia. Zwraca true, gdy cos zalepiono.
func pile_stroke(pos: Vector2) -> bool:
	var w := _world_node()
	if w == null:
		return false
	var r := Tuning.feel.brush_radius
	if lumps.is_empty():
		return _refuse(pos, &"empty_hands")
	var lock := StringName(w.lock_reason(pos, r, false))
	if lock != &"":
		return _refuse(pos, lock)
	# M2-E3: nie zamurujemy sami siebie
	var body := player_rect().grow(Tuning.feel.self_pile_margin + DENSITY_PAD)
	var free_pts := 0
	for o in _circle_points(r):
		if not body.has_point(pos + o):
			free_pts += 1
	if free_pts == 0:
		return _refuse(pos, &"self")
	# M2-E9: grudka musi dotykac istniejacego materialu
	var supported := false
	for o in _circle_points(r + 8.0):
		if w.density_smooth(pos + o) > 0.0:
			supported = true
			break
	if not supported:
		return _refuse(pos, &"no_support")
	# M2-E4: woda musi miec dokad uciec
	if not WaterSim.can_displace_at(pos):
		return _refuse(pos, &"no_room")
	w.apply_brush(pos, r + DENSITY_PAD, PILE_AMOUNT, WorldGen.MAT_SOFT, body)
	lumps.pop_back()
	lumps_changed.emit(lumps.size(), carry_cap)
	EventBus.brush_piled.emit(pos, lumps.size())
	return true


## Hitbox gracza w swiecie (kapsula 22,5 x 10 px nad stopami).
func player_rect() -> Rect2:
	return Rect2(player.global_position + Vector2(-11.25, -10.0), Vector2(22.5, 10.0))


## M2-E1: pelny udzwig. Material wypada miekkim kopczykiem w najblizszym wolnym miejscu ponizej.
func _spill_below(pos: Vector2) -> void:
	var w := _world_node()
	var y := pos.y + Tuning.feel.brush_radius
	var end_y := pos.y + SPILL_SEARCH
	while y < end_y:
		if w.density_smooth(Vector2(pos.x, y + 4.0)) > 0.0 and w.density_smooth(Vector2(pos.x, y)) <= 0.0:
			break
		y += 4.0
	var at := Vector2(pos.x, minf(y, end_y))
	var body := player_rect().grow(Tuning.feel.self_pile_margin + DENSITY_PAD)
	w.apply_brush(at, Tuning.feel.brush_radius, PILE_AMOUNT * 0.6, WorldGen.MAT_SOFT, body)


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
	return {"lumps": Array(lumps), "felt": felt_unlocked, "cap": carry_cap}


func deserialize(d: Dictionary) -> void:
	lumps.clear()
	for m in d.get("lumps", []):
		lumps.append(int(m))
	felt_unlocked = bool(d.get("felt", false))
	carry_cap = int(d.get("cap", Tuning.economy.carry_lumps))
	lumps_changed.emit(lumps.size(), carry_cap)
