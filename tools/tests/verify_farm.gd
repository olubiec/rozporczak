extends Node2D
## Kepki glonow (SPEC §6). Uruchom: godot --headless --path . res://tools/tests/VerifyFarm.tscn

var passed := 0
var failed := 0
var p: Player
var soft := true


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


# udawany swiat dla sadzenia: plaska podloga z miekkiego torfu
func density_smooth(q: Vector2) -> float:
	return 1.0 if q.y > 0.5 else -1.0


func density_at(q: Vector2) -> float:
	return density_smooth(q)


func material_at(_q: Vector2) -> int:
	return WorldGen.MAT_SOFT if soft else WorldGen.MAT_QUARTZ


func add_patch(q: Vector2) -> AlgaePatch:
	var a := AlgaePatch.new()
	a.planted = true
	a.mass = 1
	a.cap = Tuning.economy.patch_planted_cap
	a.position = q.round()
	add_child(a)
	return a


func _wild(x: float, mass: int) -> AlgaePatch:
	var a := AlgaePatch.new()
	a.position = Vector2(x, 0)
	add_child(a)
	a.cap = mass
	a.mass = mass
	return a


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _new_day() -> void:
	GameState.days += 1
	EventBus.grow_cycle_completed.emit()
	WaterSim.end_day()


## woda przy x (lub nigdzie): siatka 100x8 komorek, podloga w wierszu y = 0
func _water(at_x: float) -> void:
	WaterSim.attach_grid(100, 8, Vector2(-400, -56), func(_i: int, j: int) -> int: return 0 if j >= 7 else -1)
	WaterSim.auto_tick = false
	if is_finite(at_x):
		var c := WaterSim.world_to_cell(Vector2(at_x, -4))
		for di in range(-1, 2):
			WaterSim.set_volume(c + Vector2i(di, 0), 1.0)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	add_to_group(&"terrain_world")
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(900, 20)
	shape.shape = rect
	shape.position = Vector2(0, 10)
	body.add_child(shape)
	add_child(body)
	GameState.reset_run()
	GameState.set_active_shelter(Vector2(5000, 0))
	p = (load("res://src/player/Player.tscn") as PackedScene).instantiate()
	p.position = Vector2(0, 0)
	add_child(p)
	p.brush.process_mode = Node.PROCESS_MODE_DISABLED  # udawany swiat nie ma terenu do kopania
	_water(INF)
	await _frames(20)

	var E: EconomyTuning = Tuning.economy
	var a := AlgaePatch.new()
	a.position = Vector2(300, 0)
	add_child(a)
	check(a.mass >= E.patch_wild_bites_min and a.mass <= E.patch_wild_bites_max, "dzika kepka: %d kesy" % a.mass)

	print("[skubanie]")
	var k := _wild(8, 3)
	await _frames(3)
	Input.action_press(&"interact")
	k.interact(p)
	await _frames(10)
	Input.action_release(&"interact")
	await _frames(3)
	check(k.mass == 3 and GameState.belly.is_empty(), "puszczenie przed koncem kesa nie daje nic (M6-E8)")
	Input.action_press(&"interact")
	k.interact(p)
	await _frames(int(E.bite_time * 60.0) + 4)
	check(k.mass == 2 and GameState.belly.size() == 1, "przytrzymanie: kes do brzucha")
	await _frames(int(E.bite_time * 60.0) + 4)
	check(k.is_seedling() and GameState.belly.size() == 2, "drugi kes odslania zalazek")
	await _frames(90)
	Input.action_release(&"interact")
	check(k.is_seedling(), "trzymanie dalej nie zjada zalazka z rozpedu")

	print("[zalazek]")
	GameState.belly.assign([&"algae", &"algae", &"algae"])
	Input.action_press(&"interact")
	var k2 := _wild(-8, 3)
	k2.interact(p)
	await _frames(40)
	Input.action_release(&"interact")
	check(k2.mass == 3, "pelny brzuch: skubanie sie nie zaczyna (M6-E1)")
	check(k.get_prompt_text().contains("take") and not k.get_prompt_text().contains("eat"), "zalazek ma jedna podpowiedz: zabierz")
	k.interact(p)
	check(bool(GameState.seedling.get("wild", false)) and k.gone, "interakcja zabiera zalazek takze z pelnym brzuchem")
	k2.mass = 1
	GameState.belly.clear()
	k2.on_pierced(p)
	check(GameState.belly.size() == 1 and k2.gone, "drugi zalazek sie nie miesci: dzgniecie to kes (M6-E2)")
	for i in 5:
		_new_day()
	check(k.gone and k.mass == 0, "zabrana dzika kepka nie wraca (M6-E10)")

	print("[sadzenie]")
	k2.queue_free()
	k.queue_free()
	await _frames(20)
	soft = false
	p.try_plant()
	check(not GameState.seedling.is_empty(), "na kwarcu odmowa (M6-E3)")
	soft = true
	var near := _wild(p.global_position.x + 10.0, 2)
	p.try_plant()
	check(not GameState.seedling.is_empty(), "za blisko innej kepki: odmowa")
	near.queue_free()
	await _frames(3)
	GameState.patches.clear()
	p.try_plant()
	var beds := get_tree().get_nodes_in_group(&"patches").filter(func(n): return n.planted)
	check(GameState.seedling.is_empty() and beds.size() == 1 and beds[0].mass == 1, "posadzone: 1 kes")
	var bed: AlgaePatch = beds[0]

	print("[wzrost]")
	check(bed.sown and GameState.deed_count(&"patch_regrown") == 0, "posadzona przez gracza, czyn jeszcze nie")
	_water(bed.global_position.x)
	_new_day()
	check(bed.mass == 2 and bed.cap == E.patch_planted_cap, "wilgotna doba: +1 kes")
	check(GameState.deed_count(&"patch_regrown") == 1, "sama odrosla: czyn zaliczony")
	_water(bed.global_position.x)
	_new_day()
	check(bed.mass == E.patch_planted_cap, "pojemnosc %d" % E.patch_planted_cap)
	for i in 2:
		_water(bed.global_position.x)
		_new_day()
	check(bed.cap == E.patch_planted_cap_max and bed.mass == bed.cap, "po %d wilgotnych dobach: %d" % [E.patch_cap_streak, E.patch_planted_cap_max])
	var saved := GameState.serialize()
	GameState.patches.clear()
	GameState.deserialize(saved)
	check(int(GameState.patches.values()[0].m) == bed.mass, "stan grzadki przezywa zapis")
	_water(INF)
	_new_day()
	check(not bed.dead and bed.dry_days == 1, "jedna sucha doba: jeszcze zyje")
	_new_day()
	check(bed.dead, "dwie suche doby: obumiera")
	_new_day()
	await _frames(3)
	check(not is_instance_valid(bed) and GameState.patches.values().filter(func(d): return d.planted).is_empty(), "slad znika po dobie")

	print("[limit grzadek]")
	_water(INF)
	GameState.set_active_shelter(Vector2(0, 0))
	var near_home: AlgaePatch = add_patch(Vector2(E.home_moist_radius - 1.0, 0))
	var past_home: AlgaePatch = add_patch(Vector2(-E.home_moist_radius - 2.0, 0))
	check(near_home.is_moist() and not past_home.is_moist(), "menisk norki siega tylko %d px (D3)" % int(E.home_moist_radius))
	past_home.queue_free()
	await _frames(2)
	GameState.patches.erase(Vector2i(-int(E.home_moist_radius) - 2, 0))
	var starter_deeds := GameState.deed_count(&"patch_regrown")
	_new_day()
	check(near_home.mass == 2 and GameState.deed_count(&"patch_regrown") == starter_deeds, "kepka nieposadzona przez gracza rosnie, ale to nie czyn")
	var row: Array = [near_home]
	for i in E.bed_limit_base:
		row.append(add_patch(Vector2(-200 - 20 * i, 0)))
	check(GameState.bed_limit() == E.bed_limit_base, "bez beczulek rosnie %d grzadek" % E.bed_limit_base)
	check(GameState.bed_grows(Vector2i(row[5].position)) and not GameState.bed_grows(Vector2i(row[6].position)), "siodma ponad limit nie rosnie")
	GameState.tuns = {1: {"awake": true, "fed": 0, "hungry": false}}
	check(GameState.bed_limit() == E.bed_limit_base + E.bed_limit_per_tun and GameState.bed_grows(Vector2i(row[6].position)), "beczulka daje +%d" % E.bed_limit_per_tun)
	GameState.tuns = {1: {"awake": true}, 2: {"awake": true}, 3: {"awake": true}}
	check(GameState.bed_limit() == E.bed_limit_max, "najwyzej %d" % E.bed_limit_max)
	GameState.tuns.clear()
	var old: AlgaePatch = row[0]
	old.mass = 6
	old.cap = 6
	old._touch()
	_new_day()
	check(old.mass == 6, "stary zapis: nadmiar w kepce zostaje, tylko nie rosnie")
	for b: AlgaePatch in row:
		b.queue_free()
	GameState.patches.clear()
	await _frames(2)

	print("[straznik kepek]")
	GameState.set_active_shelter(Vector2(-100, 0))
	var guard := PatchGuard.new()
	add_child(guard)
	await _frames(2)
	for n in get_tree().get_nodes_in_group(&"patches"):
		n.queue_free()
	await _frames(2)
	GameState.patches.clear()
	check(guard.living() == 0, "wszystko zjedzone")
	guard.check()
	await _frames(2)
	check(guard.living() == 1, "straznik sadzi jedna po deszczu")
	var key: Vector2i = GameState.patches.keys()[0]
	check(bool(GameState.patches[key].guard) and not bool(GameState.patches[key].planted) \
			and Vector2(key).distance_to(GameState.active_shelter_pos) >= E.patch_guard_home_distance, "dzika, daleko od domu")
	for n in get_tree().get_nodes_in_group(&"patches"):
		n.queue_free()
	await _frames(2)
	guard.restore()
	await _frames(2)
	check(guard._node_at(key) != null, "po wczytaniu wraca w to samo miejsce")
	for i in E.patch_guard_min:
		guard.check()
		await _frames(2)
	check(guard.living() == E.patch_guard_min, "dosadza tylko do %d" % E.patch_guard_min)

	print("[odrost]")
	var w1 := _wild(200, 3)
	w1.mass = 1
	w1._touch()
	_water(INF)
	_new_day()
	_new_day()
	check(w1.mass == 1, "sucha dzika po 2 dobach jeszcze nie odrosla")
	_new_day()
	check(w1.mass == 3, "po %d dobach odrasta" % E.wild_regrow_days)
	w1.mass = 1
	w1._touch()
	for i in E.wild_regrow_days - 1:
		_water(w1.global_position.x)
		_new_day()
	check(w1.mass == 3, "przy wodzie odrasta o dobe szybciej")

	print("[pogoda dnia]")
	WeatherManager.weather_seed = 7
	var kinds: Array = []
	var again: Array = []
	var dry := 0
	var worst := 0
	for d in 200:
		kinds.append(WeatherManager.weather_for(d))
		dry = 0 if kinds[d] == &"rain" else dry + 1
		worst = maxi(worst, dry)
	for d in 200:
		again.append(WeatherManager.weather_for(d))
	check(kinds[0] == &"rain" and kinds[1] == &"dew", "doba 1 to deszcz, doba 2 rosa")
	check(worst <= Tuning.world.max_days_without_rain, "najwyzej %d doby bez deszczu" % worst)
	check(kinds == again and kinds.has(&"wind"), "ta sama doba to ta sama pogoda (M8-E1)")
	_water(INF)
	GameState.days = 0
	WeatherManager.begin_day()
	WaterSim.auto_tick = true
	for i in int(Tuning.world.rain_duration_s * 25):
		WaterSim._physics_process(0.05)
	WaterSim.auto_tick = false
	check(WaterSim.total_volume() > 1.0, "deszcz dnia naprawde dolewa wode (%.1f)" % WaterSim.total_volume())
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	check(WaterSim.evaporation_mult > 0.0, "w Wysychaniu paruje")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	check(WaterSim.evaporation_mult == 0.0, "w wilgotnej porze nie paruje")

	print("[mapa]")
	var map := MapScreen.new()
	add_child(map)
	GameState.seen.clear()
	GameState.map_marks.clear()
	map.open()
	check(map.visible and get_tree().paused, "mapa otwiera sie i zatrzymuje czas")
	check(map.is_seen(map.cell_of(p.global_position)) and not map.is_seen(map.cell_of(p.global_position + Vector2(600, 0))), "odkryte tylko wokol niesporczaka")
	for i in Tuning.world.max_markers + 1:
		map._center = Vector2(10 + i * 8, 10)
		map.toggle_mark()
	check(GameState.map_marks.size() == Tuning.world.max_markers and GameState.map_marks[0] == Vector2i(18, 10), "dziewiaty znacznik zastepuje najstarszy (M12-E2)")
	map.close()
	check(not get_tree().paused and not map.visible, "zamkniecie wraca do gry")
	var seen_before := GameState.seen.duplicate()
	var snap := GameState.serialize()
	GameState.seen.clear()
	GameState.deserialize(snap)
	check(GameState.seen == seen_before and not seen_before.is_empty(), "odkrycie mapy jest w zapisie")

	print("verify_farm: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)
