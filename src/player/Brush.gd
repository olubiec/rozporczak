class_name Brush
extends Node
## Pedzel gracza (C-02, SPEC §2–3): kopanie i lepienie w malym kole pod kursorem.
## Mysz: LPM kopie, PPM lepi, kursor = mysz (zasieg brush_reach).
## Pad: R2 kopie, L2 lepi, prawa galka wybiera jeden z 8 kierunkow tuz przy ciele (brush_reach_pad).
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
##   koszt kopania     /root/Economy: belly_t (int dziesiatych) i spend_belly_t(t) -> bool;
##                     bez autoloadu Economy kopanie jest darmowe (do czasu AG-03)

signal carry_changed(mass: float, cap: float)
signal pile_material_changed(mat: int)
## Dla animacji (BrushCursor): kind = &"dig" / &"pile".
signal stroke_done(kind: StringName, pos: Vector2, mat: int, mass: float)

const BODY_CENTER := Vector2(0.0, -5.0)
## Promien w probkach terenu: male kolo nie zawsze trafia probke siatki 8 px, wiec gestosc zmieniamy
## w kole troche wiekszym. Zasady (wsparcie, blokady) licza sie dla promienia z Tuning.
const DENSITY_PAD := 3.0
const DIG_AMOUNT := 40.0
const PILE_AMOUNT := 40.0
const MIN_STROKE_MASS := 0.02
const PILE_MATERIALS: Array[int] = [WorldGen.MAT_SOFT, WorldGen.MAT_FELT]

var player: Player
var felt_unlocked := false
var carry_cap := 24.0
var carry := {}
var pile_mat := WorldGen.MAT_SOFT
## Pozycja kursora w swiecie (po przycieciu do zasiegu).
var cursor := Vector2.ZERO
var using_pad := false
## Stan dla kursora: ostatnia odmowa (szarzeje) i czas od ostatniego pociagniecia.
var last_refusal: StringName = &""
var refusal_time := 0.0
var since_dig := 99.0
var enabled := true

var _pad_dir := Vector2.RIGHT
var _stroke_timer := 0.0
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
	return carry_mass() >= carry_cap - 0.01


## Nastepny material do lepienia, ktorego cos mamy (Tab / kolko / R3).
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
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		using_pad = false
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_RIGHT_X or jm.axis == JOY_AXIS_RIGHT_Y or jm.axis == JOY_AXIS_TRIGGER_LEFT or jm.axis == JOY_AXIS_TRIGGER_RIGHT) and absf(jm.axis_value) > 0.3:
			using_pad = true
	elif event is InputEventJoypadButton:
		using_pad = true
	if enabled and event.is_action_pressed(&"brush_cycle"):
		cycle_pile_material()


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
	if using_pad:
		# 8 kierunkow w stalej, malej odleglosci: z padem latwo trafic tuz obok siebie
		var stick := Input.get_vector(&"aim_left", &"aim_right", &"aim_up", &"aim_down")
		if stick.length() > 0.35:
			_pad_dir = Vector2.from_angle(snappedf(stick.angle(), PI / 4.0))
		elif absf(_pad_dir.x) > 0.01 and player.facing_left != (_pad_dir.x < 0.0):
			_pad_dir.x = -_pad_dir.x
		cursor = o + _pad_dir * Tuning.feel.brush_reach_pad
		return
	var vp := player.get_viewport()
	var target := player.get_global_mouse_position() if vp != null else o
	var off := target - o
	var reach := Tuning.feel.brush_reach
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
	# co jest w kole (M3-E1)
	var has_soft := false
	var has_felt := false
	var any := false
	for o in _circle_points(r):
		if w.density_smooth(pos + o) > 0.0:
			any = true
			var m: int = w.material_at(pos + o)
			has_soft = has_soft or m == WorldGen.MAT_SOFT
			has_felt = has_felt or m == WorldGen.MAT_FELT
	if not any:
		return false
	if not has_soft and not has_felt:
		return _refuse(pos, &"quartz")
	if not has_soft and not felt_unlocked:
		return _refuse(pos, &"felt_locked")
	if is_full():
		return _refuse(pos, &"full")
	var cost := Tuning.economy.dig_cost_t
	var eco := get_node_or_null(^"/root/Economy")
	if eco != null and int(eco.get(&"belly_t")) < cost:
		return _refuse(pos, &"belly_empty")
	var amount := DIG_AMOUNT
	if not has_soft:
		amount /= Tuning.feel.felt_dig_slowdown
	var max_mat := WorldGen.MAT_FELT if felt_unlocked else WorldGen.MAT_SOFT
	var st := {}
	w.apply_brush(pos, r + DENSITY_PAD, -amount, max_mat, Rect2(), st, WorldGen.MAT_SOFT, carry_cap - carry_mass())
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
	if eco != null and eco.has_method(&"spend_belly_t"):
		eco.call(&"spend_belly_t", cost)
	since_dig = 0.0
	carry_changed.emit(carry_mass(), carry_cap)
	EventBus.brush_dug.emit(pos, main_mat, got)
	stroke_done.emit(&"dig", pos, main_mat, got)
	return true


## Jedno pociagniecie lepienia wybranym materialem. Zwraca true, gdy cos zalepiono.
func pile_stroke(pos: Vector2) -> bool:
	var w := _world_node()
	if w == null:
		return false
	var r := Tuning.feel.brush_radius
	if mass_of(pile_mat) < MIN_STROKE_MASS:
		# wybranego materialu brak: wez inny, jesli jest
		for m in PILE_MATERIALS:
			if mass_of(m) >= MIN_STROKE_MASS:
				pile_mat = m
				pile_material_changed.emit(pile_mat)
				break
	if mass_of(pile_mat) < MIN_STROKE_MASS:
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
	var st := {}
	w.apply_brush(pos, r + DENSITY_PAD, PILE_AMOUNT, WorldGen.MAT_SOFT, body, st, pile_mat, mass_of(pile_mat))
	var used := float(st.get("mass", 0.0))
	if used < 0.001 and int(st.get("changed", 0)) == 0:
		# wszystko w kole juz pelne: nic nie zuzywamy
		return _refuse(pos, &"no_room")
	carry[pile_mat] = maxf(0.0, mass_of(pile_mat) - used)
	if float(carry[pile_mat]) < 0.001:
		carry.erase(pile_mat)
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
