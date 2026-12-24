extends Node
## Wielka Susza w prawdziwym terenie (PLAN_MVP 3.6, etap 3): nieosloniete grzadki w wiekszosci
## gina, szczelna misa z filcu ratuje te obok siebie, a woda daleko od gracza schnie takze w snie.
## Uruchom: godot --headless --path . res://tools/tests/VerifyDrought.tscn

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
	SaveGame.path = "user://verify_drought.dat"
	Settings.difficulty = 1
	for seed_value in [11, 23, 5]:
		await _exam(seed_value)
	_far_water_in_sleep()
	print("verify_drought: %d passed, %d failed" % [passed, failed])
	GameState.reset_run()
	SaveGame.delete()
	get_tree().quit(1 if failed > 0 else 0)


## Wolna polka przy x (powietrze nad podloga): wysokosc podlogi albo -1.
func _flat(x: float, y_from: float) -> float:
	var fy := w.gen.floor_below(x, y_from)
	if fy < 60.0 or w.density_smooth(Vector2(x, fy - 8.0)) > 0.0:
		return -1.0
	for dx: float in [-8.0, 8.0]:
		if absf(w.gen.floor_below(x + dx, fy - 14.0) - fy) > 8.0:
			return -1.0
	return fy


func _spots(home: Vector2, count: int, taken: Array) -> Array:
	var out: Array = []
	for off in range(48, 400, 8):
		for side: float in [1.0, -1.0]:
			var x := home.x + side * off
			var fy := _flat(x, home.y - 60.0)
			if fy < 0.0 or out.size() >= count:
				continue
			var at := Vector2(x, fy)
			# z dala od wody swiata i od juz zajetych miejsc
			if WaterSim.is_moist(at + Vector2(0, -4)) or (taken + out).any(func(o: Vector2) -> bool: return absf(o.x - x) < 56.0):
				continue
			out.append(at)
	return out


func _bed(at: Vector2) -> AlgaePatch:
	var b := w.add_patch(at)
	b.mass = 3
	b._touch()
	return b


## Misa z filcu (nie przesiaka), napelniona woda: wnetrze 3 komorki szerokosci i 5 wysokosci.
## Rzezbiona w rogach siatki (promien 1 px = jeden rog): scianki z filcu, reszta to powietrze.
func _basin(at: Vector2) -> Rect2:
	var cell := WaterSim.world_to_cell(at)
	var floor_j := cell.y + 1
	var i0 := cell.x - 1
	# najpierw cale kopanie, potem cale lepienie (inaczej porzadki po kopaniu zjadaja cienka scianke)
	for amount: float in [-60.0, 60.0]:
		for j in range(floor_j - 5, floor_j + 2):
			for i in range(i0 - 2, i0 + 6):
				var wall := i < i0 or i > i0 + 3 or j >= floor_j
				if amount < 0.0 or wall:
					var c := Vector2(i, j) * WaterSim.cell + WaterSim.origin
					w.apply_brush(c, 1.0, amount, WorldGen.MAT_FELT, Rect2(), null, WorldGen.MAT_FELT)
	for j in range(floor_j - 5, floor_j):
		for i in range(i0, i0 + 3):
			if not WaterSim.is_solid_cell(Vector2i(i, j)):
				WaterSim.set_volume(Vector2i(i, j), 1.0)
	return Rect2(Vector2(i0, floor_j - 6) * WaterSim.cell + WaterSim.origin, Vector2(24, 48))


func _night() -> void:
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	WeatherManager.start_timelapse(0, 0.05, 0)
	while WeatherManager.is_timelapse_active:
		await get_tree().process_frame
	for c in get_tree().root.find_children("*", "YearCard", true, false):
		(c as YearCard).close()
	await get_tree().process_frame


func _exam(seed_value: int) -> void:
	GameState.reset_run()
	InfiniteMoss.pending_seed = seed_value
	w = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	await _frames(20)
	var home := GameState.active_shelter_pos
	WaterSim.auto_tick = false
	for _i in 12:
		WaterSim.settle(1500.0)
	var open_spots := _spots(home, 3, [])
	var basin_spot: Array = _spots(home, 1, open_spots)
	check(open_spots.size() >= 2 and basin_spot.size() == 1, "seed %d: jest miejsce na grzadki i mise (%d/%d)" % [seed_value, open_spots.size(), basin_spot.size()])
	if basin_spot.is_empty():
		w.queue_free()
		await _frames(3)
		return
	for n in get_tree().get_nodes_in_group(&"patches"):
		(n as Node).queue_free()
	GameState.patches.clear()
	await _frames(2)
	GameState.days = 5
	GameState.rains = 5
	GameState.great_drought_at = 7
	GameState.pantry = {&"algae": 30}
	var rect := _basin(basin_spot[0])
	var at: Vector2 = basin_spot[0]
	var sealed: Array = [_bed(at + Vector2(-22, 0)), _bed(at + Vector2(22, 0))]
	var open: Array = []
	for s in open_spots:
		open.append(_bed(s))
	var water_before := WaterSim.volume_in_rect(rect)
	# dwie zwykle doby z deszczem, potem trzy doby suszy
	var results: Array = []
	var last_morning := 0.0
	EventBus.great_drought_resolved.connect(func(r): results.append(r), CONNECT_ONE_SHOT)
	for d in 6:
		if results.size() > 0:
			break
		if not GameState.is_great_drought_next():
			WaterSim.add_rain(Tuning.world.day_rain_volume)
		WaterSim.settle(1500.0)
		last_morning = WaterSim.volume_in_rect(rect)
		await _night()
	var dead_open := open.filter(func(b) -> bool: return not is_instance_valid(b) or b.dead).size()
	var alive_sealed := sealed.filter(func(b) -> bool: return is_instance_valid(b) and not b.dead).size()
	var total := open.size() + sealed.size()
	var alive := total - dead_open - (sealed.size() - alive_sealed)
	print("    seed %d: misa %.1f, ostatni ranek suszy %.1f komorek; suche padly %d/%d, przy misie zyje %d/%d" % [seed_value, water_before, last_morning, dead_open, open.size(), alive_sealed, sealed.size()])
	check(results.size() == 1, "seed %d: susza rozliczona" % seed_value)
	check(water_before >= 6.0 and last_morning >= 1.0, "seed %d: szczelna misa trzyma wode" % seed_value)
	check(dead_open * 3 >= open.size() * 2, "seed %d: grzadki bez wody w wiekszosci padly (%d z %d)" % [seed_value, dead_open, open.size()])
	check(alive_sealed == sealed.size(), "seed %d: grzadki przy misie przezyly" % seed_value)
	check(float(alive) / total >= 0.3 and float(alive) / total <= 0.7, "seed %d: z jedna misa przezywa ok. polowy (%d z %d)" % [seed_value, alive, total])
	w.queue_free()
	await _frames(3)
	WaterSim.auto_tick = true


## Przespana doba suszy suszy tez kaluze poza obszarem aktywnym.
func _far_water_in_sleep() -> void:
	WaterSim.attach_grid(96, 8, Vector2.ZERO, func(i: int, j: int) -> int:
		return WorldGen.MAT_QUARTZ if j == 6 or i % 8 == 0 else WaterSim.AIR)
	WaterSim.auto_tick = false
	var far := Vector2i(67, 5)
	WaterSim.set_volume(far, 1.0)
	WaterSim.set_active_columns(0, 32)
	WeatherManager.great_drought_active = true
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	WeatherManager.phase_timer = 0.0
	WeatherManager._evaporate_skipped()
	WaterSim.end_day()
	var left := WaterSim.volume_at(WaterSim.cell_to_world(far))
	check(left < 0.3, "przespana doba suszy: daleka kaluza wyschla (%.2f)" % left)
	WeatherManager.great_drought_active = false
	WaterSim.auto_tick = true
	WaterSim.detach()
