extends Node
## Stemple, filc, Zrodlo (SPEC §10, W7, PLAN_MVP etap 2).
## godot --headless --path . res://tools/tests/VerifyStamps.tscn

const PATH := "user://test_stamps.dat"
const SEEDS := 50
const CLOSED_SEEDS := 20

var passed := 0
var failed := 0
var w: InfiniteMoss


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	WeatherManager.auto_cycle = false
	GameMenu.show_title = false
	SaveGame.path = PATH
	SaveGame.delete()
	_seeds()
	GameState.reset_run()
	get_tree().current_scene = null
	InfiniteMoss.pending_seed = 7
	w = await _load()
	await _shells()
	await _objects()
	await _source_and_saves()
	await _old_save()
	_far_water()
	print("verify_stamps: %d passed, %d failed" % [passed, failed])
	GameState.reset_run()
	SaveGame.delete()
	get_tree().quit(1 if failed > 0 else 0)


func _load() -> InfiniteMoss:
	get_tree().change_scene_to_file("res://src/world/InfiniteMoss.tscn")
	await _frames(20)
	return get_tree().current_scene as InfiniteMoss


# --------------------------------------------------------------------------------------
# 50 seedow: dojscie z domu i szczelnosc komor (sam generator, siatka 8 px)
# --------------------------------------------------------------------------------------

const COLS := 384
const ROWS := 95


func _cell(p: Vector2) -> int:
	return int(p.y / 8.0) * COLS + int((p.x - WorldGen.X_MIN) / 8.0)


## BFS po polach, gdzie miesci sie cialo (2 x 2 probki): kazda probka to powietrze albo cos,
## co da sie wykopac (`max_mat`). Probki liczone leniwie.
func _reach(gen: WorldGen, from: Vector2, max_mat: int, cache: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(COLS * ROWS)
	var queue := PackedInt32Array([_cell(from)])
	seen[queue[0]] = 1
	var head := 0
	while head < queue.size():
		var id := queue[head]
		head += 1
		var i := id % COLS
		var j := id / COLS
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var ni := i + d.x
			var nj := j + d.y
			if ni < 0 or nj < 1 or ni >= COLS - 1 or nj >= ROWS - 1:
				continue
			var n := nj * COLS + ni
			if seen[n] == 0 and _open(gen, ni, nj, max_mat, cache):
				seen[n] = 1
				queue.append(n)
	return seen


## Probka: 1 powietrze, 2 miekkie, 3 filc, 4 kwarc albo zapieczetowane.
func _sample(gen: WorldGen, i: int, j: int, cache: PackedByteArray) -> int:
	var id := j * COLS + i
	if cache[id] == 0:
		var x := WorldGen.X_MIN + i * 8.0
		var y := j * 8.0
		var s := gen.surface(x)
		var v := 1
		if gen.density(x, y, s) > 0.0:
			var m := gen.material_at(x, y, s)
			v = 4 if m == WorldGen.MAT_QUARTZ else (3 if m == WorldGen.MAT_FELT else 2)
		cache[id] = v
	# pieczec zalezy od stanu gry, wiec nie trafia do pamieci
	return 4 if gen.stamps.sealed(Vector2(WorldGen.X_MIN + i * 8.0, j * 8.0)) else cache[id]


func _open(gen: WorldGen, i: int, j: int, max_mat: int, cache: PackedByteArray) -> bool:
	for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var v := _sample(gen, i + o.x, j + o.y, cache)
		if v == 4 or (v == 3 and max_mat < WorldGen.MAT_FELT):
			return false
	return true


func _seen_near(seen: PackedByteArray, p: Vector2) -> bool:
	for dy: float in [-12.0, -8.0, -4.0]:
		for dx: float in [-12.0, -8.0, 0.0, 8.0]:
			if seen[_cell(p + Vector2(dx, dy))] != 0:
				return true
	return false


## Powietrze wewnatrz komory nie laczy sie ze swiatem na zewnatrz skorupy.
func _closed(gen: WorldGen, c: Stamps.Chamber) -> bool:
	var start := Vector2i((c.center - Vector2(WorldGen.X_MIN, 0)) / 8.0)
	var seen := {start: true}
	var queue: Array[Vector2i] = [start]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_back()
		var p := Vector2(WorldGen.X_MIN, 0) + Vector2(at) * 8.0
		if not c.outer.grow(0.5).has_point(p):
			return false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := at + d
			var q := Vector2(WorldGen.X_MIN, 0) + Vector2(n) * 8.0
			if not seen.has(n) and gen.density(q.x, q.y, gen.surface(q.x)) <= 0.0:
				seen[n] = true
				queue.append(n)
	return true


func _seeds() -> void:
	var bad_closed: Array = []
	var bad_reach: Array = []
	var bad_early: Array = []
	var wet_homes := 0
	var t0 := Time.get_ticks_msec()
	for seed_n in range(1, SEEDS + 1):
		GameState.reset_run()
		var gen := WorldGen.new(seed_n * 7919)
		var spawn := gen.find_spawn()
		var st := gen.stamps
		if gen.basin_depth(spawn.x) >= Tuning.world.home_basin_cap_px:
			wet_homes += 1
		if seed_n <= CLOSED_SEEDS:
			for c in st.chambers:
				if not _closed(gen, c):
					bad_closed.append([gen.world_seed, c.id])
		var from := spawn + Vector2(-4, 0)
		# przed przebudzeniem Kropli: komora 1 dostepna przez torf, komory 2 i 3 zamkniete
		var cache := PackedByteArray()
		cache.resize(COLS * ROWS)
		var seen := _reach(gen, from, WorldGen.MAT_SOFT, cache)
		var lid := st.chambers[0]
		if not _seen_near(seen, lid.floor_point()):
			bad_early.append([gen.world_seed, 1])
		for c in [st.chambers[1], st.chambers[2]]:
			if _seen_near(seen, c.floor_point()):
				bad_early.append([gen.world_seed, c.id, "open"])
		# z nagroda i sztyletami: wszystko
		GameState.tuns = {1: {"awake": true, "fed": 0, "hungry": false}}
		GameState.mark_deed(&"source_unclogged")
		seen = _reach(gen, from, WorldGen.MAT_FELT, cache)
		for c in st.chambers:
			if not _seen_near(seen, c.floor_point()):
				bad_reach.append([gen.world_seed, c.id])
		if not _seen_near(seen, st.source + Vector2(0, -2)):
			bad_reach.append([gen.world_seed, "source"])
	print("seedy: %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	check(bad_closed.is_empty(), "%d seedow: kazda komora jest zamknieta %s" % [CLOSED_SEEDS, bad_closed])
	check(wet_homes <= SEEDS / 20, "%d seedow: norka nie lezy w niecce bez odplywu (%d takich)" % [SEEDS, wet_homes])
	check(bad_early.is_empty(), "%d seedow: na starcie tylko komora 1 %s" % [SEEDS, bad_early])
	check(bad_reach.is_empty(), "%d seedow: z domu do kazdej komory i do Zrodla %s" % [SEEDS, bad_reach])


# --------------------------------------------------------------------------------------
# Skorupy w grze
# --------------------------------------------------------------------------------------

func _build(r: Rect2) -> void:
	for c in range(floori(r.position.x / 256.0), floori(r.end.x / 256.0) + 1):
		w._make_chunk(c).build_all()


## Pedzel kopie zewszad w skorupe i przez nia; zwraca liczbe zmienionych probek w srodku obrysu.
func _attack(c: Stamps.Chamber, max_mat: int) -> int:
	_build(c.outer.grow(48.0))
	var samples: Array[Vector2] = []
	for x in range(int(c.outer.position.x), int(c.outer.end.x) + 1, 8):
		for y in range(int(c.outer.position.y), int(c.outer.end.y) + 1, 8):
			samples.append(Vector2(x, y))
	var before: Array = samples.map(func(p): return w.density_at(p))
	var at: Array[Vector2] = []
	for x in range(int(c.outer.position.x) - 8, int(c.outer.end.x) + 9, 8):
		at.append(Vector2(x, c.outer.position.y - 4.0))
		at.append(Vector2(x, c.outer.end.y + 4.0))
	for y in range(int(c.outer.position.y), int(c.outer.end.y) + 1, 8):
		at.append(Vector2(c.outer.position.x - 4.0, y))
		at.append(Vector2(c.outer.end.x + 4.0, y))
	for p in at:
		for _k in 3:
			w.apply_brush(p, 12.0, -20.0, max_mat)
	var changed := 0
	for k in samples.size():
		changed += int(absf(w.density_at(samples[k]) - float(before[k])) > 0.001)
	return changed


func _shells() -> void:
	var p := w.player as Player
	var st := w.gen.stamps
	for n in get_tree().get_nodes_in_group(&"tuns"):
		var c := st.chambers[(n as Tun).id - 1]
		check(c.outer.has_point(n.global_position), "beczulka %d spi w swojej komorze" % c.id)
		check(w.get_node_or_null("Gameplay/ChamberGlow%d" % c.id) != null, "komora %d swieci" % c.id)
	var two := st.chambers[1]
	_build(two.outer)
	var wall := Vector2(two.outer.position.x + 6.0, two.center.y)
	check(w.material_at(wall) == WorldGen.MAT_FELT and w.density_at(wall) > 0.0, "komora 2 ma filcowa skorupe")
	p.brush.felt_unlocked = true
	check(p.brush.dig_status(wall) == &"shell", "bez nagrody pedzel dostaje odmowe &shell")
	for c in [two, st.chambers[2]]:
		check(_attack(c, WorldGen.MAT_FELT) == 0, "komora %d: kopanie wokol nie rusza zapieczetowanej skorupy" % c.id)
	p.brush.felt_unlocked = false
	# komora 1: kwarcowa miska, torfowy dekiel, trzyma wode
	var one := st.chambers[0]
	_build(one.outer)
	var lid := Vector2(one.center.x, one.outer.position.y + 8.0)
	check(w.material_at(lid) == WorldGen.MAT_SOFT, "komora 1 ma torfowy dekiel")
	check(w.material_at(Vector2(one.center.x, one.outer.end.y - 8.0)) == WorldGen.MAT_QUARTZ, "i kwarcowe dno")
	WaterSim.auto_tick = false
	var c0 := WaterSim.world_to_cell(one.floor_point() + Vector2(0, -4))
	WaterSim.set_active_columns(c0.x - 10, c0.x + 10)
	for di in range(-2, 2):
		WaterSim.set_volume(c0 + Vector2i(di, 0), 1.0)
	for _k in 200:
		WaterSim.step()
	var held := WaterSim.volume_in_rect(Rect2(one.center - one.half - Vector2(4, 4), one.half * 2.0 + Vector2(8, 8)))
	check(held > 3.8, "woda zostaje w komorze 1 (%.2f)" % held)
	WaterSim.auto_tick = true
	# po przebudzeniu Kropli filc ustepuje
	GameState.tuns = {1: {"awake": true, "fed": 0, "hungry": false}}
	check(_attack(two, WorldGen.MAT_FELT) > 0, "z nagroda Kropli skorupe 2 da sie przekopac")
	GameState.tuns = {}


# --------------------------------------------------------------------------------------
# Przedmioty opadaja, norka bez lepienia
# --------------------------------------------------------------------------------------

func _dig_under(at: Vector2) -> void:
	_build(Rect2(at - Vector2(40, 0), Vector2(80, 1)))
	for dy in range(2, 34, 6):
		for dx in [-10.0, 0.0, 10.0]:
			w.apply_brush(at + Vector2(dx, dy), 12.0, -40.0, WorldGen.MAT_FELT)


func _grounded(n: Node2D) -> bool:
	for k in range(0, 9):
		for dx: float in [-3.0, 0.0, 3.0]:
			if w.density_smooth(n.global_position + Vector2(dx, k)) > 0.0:
				return true
	return false


func _objects() -> void:
	var p := w.player as Player
	var home: ShelterSpot = null
	for s: ShelterSpot in get_tree().get_nodes_in_group(&"shelters"):
		if s.is_starting_shelter:
			home = s
	var at := home.global_position
	var st := {}
	w.apply_brush(at + Vector2(0, -6), 8.0, 20.0, WorldGen.MAT_SOFT, Rect2(), st)
	check(float(st.get("mass", 0.0)) == 0.0, "przy norce nie da sie lepic")
	_dig_under(at)
	await _frames(90)
	check(home.global_position.y > at.y + 8.0 and _grounded(home), "norka opada na nowe podloze (%.0f px)" % (home.global_position.y - at.y))
	check(home.is_active() and GameState.discovered_shelters.has(home.global_position), "i dalej jest domem")
	check(w.gen.pile_blocked(home.global_position), "strefa bez lepienia idzie z norka")
	var bed := w.add_patch(at + Vector2(60, -40))
	await _frames(2)
	w.settle_objects()
	await _frames(90)
	check(is_instance_valid(bed) and _grounded(bed), "kepka w powietrzu laduje na ziemi")
	var tun: Tun = get_tree().get_nodes_in_group(&"tuns")[1]
	GameState.tuns = {1: {"awake": true, "fed": 0, "hungry": false}}
	var from := tun.global_position
	_dig_under(from)
	await _frames(90)
	check(is_instance_valid(tun) and tun.global_position.y > from.y + 8.0 and _grounded(tun), "beczulka opada, nie wisi")
	GameState.tuns = {}
	p.global_position = home.global_position + Vector2(0, -12)


# --------------------------------------------------------------------------------------
# Zrodlo i zapis w kazdym stanie skorupy
# --------------------------------------------------------------------------------------

func _save_load() -> void:
	w.save_now()
	get_tree().current_scene = null
	var old := w
	GameState.reset_run()
	old.queue_free()
	await _frames(3)
	InfiniteMoss.pending_seed = 0
	w = await _load()


func _state_ok(felt: bool, open: bool, label: String) -> void:
	var st := w.gen.stamps
	_build(st.chambers[1].outer)
	var wall := Vector2(st.chambers[1].outer.position.x + 6.0, st.chambers[1].center.y)
	var plug := st.plug_rect().get_center()
	_build(st.plug_rect())
	check((w.lock_reason(wall, 8.0, true) == &"") == felt, label + ": skorupa 2")
	check((w.density_at(plug) <= 0.0) == open and WaterSim.has_spring("source") == open, label + ": czop i Zrodlo")
	var p := w.player as Player
	check(w.density_smooth(p.global_position + Vector2(0, -5)) <= 0.0, label + ": gracz nie jest w skale")


func _source_and_saves() -> void:
	var p := w.player as Player
	var st := w.gen.stamps
	await _state_ok(false, false, "zamkniete")
	await _save_load()
	await _state_ok(false, false, "zamkniete po wczytaniu")
	GameState.tuns = {1: {"awake": true, "fed": 0, "hungry": false}}
	await _save_load()
	await _state_ok(true, false, "filc otwarty po wczytaniu")
	p = w.player as Player
	st = w.gen.stamps
	_build(st.plug_rect().grow(96.0))
	var plug: SourcePlug = w.get_node("Gameplay/SourcePlug")
	plug.on_pierced(p)
	check(GameState.deed_count(&"source_unclogged") == 0, "bez sztyletow czop trzyma")
	GameState.traits[&"stylets"] = 1
	plug.on_pierced(p)
	plug.on_pierced(p)
	check(GameState.deed_count(&"source_unclogged") == 1, "sztylety odtykaja Zrodlo (czyn raz)")
	await _state_ok(true, true, "otwarte")
	var out := st.source_outlet()
	check(WaterSim.volume_at(out + Vector2(0, -24)) > 0.9, "w rurze stoi slup wody")
	check(WaterSim.lift_at(out + Vector2(0, -16)) > 0.0, "i unosi")
	WaterSim.auto_tick = false
	var c0 := WaterSim.world_to_cell(out)
	WaterSim.set_active_columns(c0.x - 32, c0.x + 32)
	var left := Rect2(st.source + Vector2(-88, -16), Vector2(64, 16))
	var right := Rect2(st.source + Vector2(24, -16), Vector2(48, 16))
	for _k in 600:
		WaterSim.step()
	check(WaterSim.volume_in_rect(left) > 3.0 and WaterSim.volume_in_rect(right) > 2.0,
			"rynny sie napelniaja (%.1f / %.1f)" % [WaterSim.volume_in_rect(left), WaterSim.volume_in_rect(right)])
	# inne kamienie rosy w oknie tez sacza wode: licz samo Zrodlo
	for key in WaterSim._springs.keys():
		if key != "source":
			WaterSim._springs.erase(key)
	for _k in 1200:
		WaterSim.step()
	var total := WaterSim.total_volume()
	for _k in 1200:
		WaterSim.step()
	check(WaterSim.total_volume() - total < 40.0, "Zrodlo nie zalewa swiata (+%.1f na minute)" % (WaterSim.total_volume() - total))
	WaterSim.auto_tick = true
	await _save_load()
	await _state_ok(true, true, "otwarte po wczytaniu")
	check(not (w.get_node("Gameplay/SourcePlug") as SourcePlug).visible, "czop nie wraca")

	var cyst := SilicaCyst.new()
	cyst.position = (w.player as Player).global_position
	w.get_node("Gameplay").add_child(cyst)
	GameState.traits[&"stylets"] = 1
	cyst.on_pierced(w.player)
	check(GameState.deed_count(&"cyst_cracked") == 1, "rozbita cysta to czyn")


## Zapis sprzed stempli: kopanie przez skorupe i gracz w srodku komory.
func _old_save() -> void:
	GameState.reset_run()
	await _save_load()
	var st := w.gen.stamps
	var two := st.chambers[1]
	w.save_now()
	var data := SaveGame.read()
	var cx := floori(two.center.x / 256.0)
	var id := int((two.center.x - cx * 256.0) / 8.0) * (TerrainChunk.NY + 1) + int(two.outer.position.y / 8.0) + 1
	data.terrain.erase("gen")
	data.terrain.chunks = {str(cx): {"e": {str(id): [-8.0, 0]}, "t": {}}}
	data.pos = two.center
	_write_raw(data)
	var old := w
	get_tree().current_scene = null
	GameState.reset_run()
	old.queue_free()
	await _frames(3)
	InfiniteMoss.pending_seed = 0
	w = await _load()
	var p := w.player as Player
	two = w.gen.stamps.chambers[1]
	_build(two.outer)
	check(not two.outer.has_point(p.global_position) and w.density_smooth(p.global_position + Vector2(0, -5)) <= 0.0,
			"stary zapis: gracz nie siedzi w zamknietej komorze")
	check(w.density_at(Vector2(two.center.x, two.outer.position.y + 8.0)) > 0.0, "stary zapis: skorupa cala")


func _write_raw(data: Dictionary) -> void:
	var bytes := var_to_bytes(data)
	var f := FileAccess.open_compressed(PATH, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_32(SaveGame.VERSION)
	f.store_32(hash(bytes))
	f.store_32(bytes.size())
	f.store_buffer(bytes)


# --------------------------------------------------------------------------------------
# Woda daleko od gracza
# --------------------------------------------------------------------------------------

func _far_water() -> void:
	WaterSim.attach_grid(96, 8, Vector2.ZERO, func(i: int, j: int) -> int:
		return WorldGen.MAT_QUARTZ if j == 6 or i % 8 == 0 else WaterSim.AIR)
	WaterSim.auto_tick = false
	var near := Vector2i(3, 5)
	var far := Vector2i(67, 5)
	var covered := Vector2i(75, 5)
	for c: Vector2i in [near, far, covered]:
		WaterSim.set_volume(c, 0.5)
	WaterSim.attach_grid(96, 8, Vector2.ZERO, func(i: int, j: int) -> int:
		return WorldGen.MAT_QUARTZ if j == 6 or i % 8 == 0 or (i == 75 and j < 4) else WaterSim.AIR)
	for c: Vector2i in [near, far, covered]:
		WaterSim.set_volume(c, 0.5)
	WaterSim.set_active_columns(0, 32)
	WaterSim.evaporation_mult = Tuning.world.day_evap_mult
	WaterSim.advance_clock(Tuning.world.phase_drying_s + Tuning.world.phase_drought_s)
	var before := WaterSim.volume_at(WaterSim.cell_to_world(far))
	WaterSim.end_day()
	var after := WaterSim.volume_at(WaterSim.cell_to_world(far))
	check(before == 0.5 and after < 0.3, "odkryta kaluza daleko od gracza paruje przy nocy (%.2f -> %.2f)" % [before, after])
	check(is_equal_approx(WaterSim.volume_at(WaterSim.cell_to_world(near)), 0.5), "kaluza w obszarze aktywnym nie jest liczona drugi raz")
	check(WaterSim.volume_at(WaterSim.cell_to_world(covered)) > 0.49, "przykryta nie paruje")
	check(absf(WaterSim.total_volume() + WaterSim.evaporated_total + WaterSim.seeped_total - 1.5) < 0.01, "bilans wody sie zgadza")
	WaterSim.auto_tick = true
