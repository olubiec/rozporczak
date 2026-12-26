extends Node
## Ekonomia z PLAN_MVP 3: sen, noc, spizarnia, bramy linienia, Wielka Susza, trudnosc, symulator.
## Uruchom: godot --headless --path . res://tools/tests/VerifyEconomy.tscn

const Sim := preload("res://tools/sim/EconomySim.gd")

var passed := 0
var failed := 0
var _refused: Array = []
var _night: Array = []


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


func _tun(awake: bool = true) -> Dictionary:
	return {"awake": awake, "fed": 0, "hungry": false}


func _press(state: PlayerState, action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	state.handle_input(ev)


func _run() -> void:
	var E: EconomyTuning = Tuning.economy
	var W: WorldTuning = Tuning.world
	SaveGame.path = "user://verify_economy.dat"
	Settings.difficulty = 1
	WeatherManager.auto_cycle = false
	GameState.reset_run()
	InfiniteMoss.pending_seed = 7
	GameMenu.show_title = false
	var w := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	await _frames(20)
	var p := w.player as Player
	var home := GameState.active_shelter_pos
	EventBus.action_refused.connect(func(_at, why): _refused.append(why))
	EventBus.night_resolved.connect(func(r): _night.append(r))

	print("[sen]")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	check(WeatherManager.sleep_block_reason(home) == &"light", "w dzien: jeszcze jasno")
	p.state_machine.transition_to(&"Tun")
	await _frames(40)
	_press(p.state_machine.current_state, &"interact")
	check(p.state_machine.get_state_name() == &"Tun" and _refused.has(&"light") and not WeatherManager.is_timelapse_active, "odmowa snu za dnia")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	check(WeatherManager.sleep_block_reason(home) == &"", "od Wysychania w norce mozna")
	var field := home + Vector2(300, 0)
	check(WeatherManager.sleep_block_reason(field) == &"no_shelter", "w polu nie")
	GameState.discovered_shelters.append(field)
	check(WeatherManager.sleep_block_reason(field) == &"", "zajeta nisza tez jest do spania")
	GameState.discovered_shelters.erase(field)
	var days := GameState.days
	p.global_position = field
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	await _frames(150)
	check(not WeatherManager.is_timelapse_active and GameState.days == days, "tun w polu w Suszy nie przewija czasu")
	p.global_position = home + Vector2(0, -12)
	p.velocity = Vector2.ZERO
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	p.state_machine.transition_to(&"Tun")
	await _frames(20)
	GameState.pantry = {&"algae": 10}
	_press(p.state_machine.current_state, &"interact")
	check(p.state_machine.get_state_name() == &"Timelapse", "w norce o zmierzchu: sen")
	var evaporated := WaterSim.evaporated_total
	await _frames(int(3.5 * 60.0) + 30)
	check(GameState.days == days + 1 and WeatherManager.current_phase == WeatherManager.WeatherPhase.HUMID, "po snie nowy ranek")
	check(WaterSim.evaporated_total > evaporated, "przespane popoludnie tez paruje (M9-E6)")

	print("[noc]")
	check(GameState.pantry_total() == 10 - E.night_cost_player and not _night.is_empty() and not bool(_night.back().hungry), "noc zjada %d" % E.night_cost_player)
	GameState.tuns = {1: _tun(), 2: _tun()}
	GameState.pantry = {&"algae": 10}
	GameState.on_rain()
	check(GameState.pantry_total() == 10 - E.night_cost_player - 2 * W.resident_food, "plus %d na domownika" % W.resident_food)
	GameState.pantry = {}
	p.hydration = p.max_hydration
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	WeatherManager.cycle_phase()
	check(is_equal_approx(p.hydration, p.max_hydration * E.hungry_wake_hydration) and bool(_night.back().hungry), "pusta spizarnia: pobudka z 60% wilgoci")
	check(bool(GameState.tuns[1].hungry) and bool(GameState.tuns[2].hungry) and bool(GameState.tuns[1].awake), "domownicy zasypiaja, nic nie ginie")
	p.hydration = 20.0
	GameState.pantry = {&"algae": 1}
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	WeatherManager.cycle_phase()
	check(p.hydration <= 20.0 + 0.5, "glodna noc nigdy nie dodaje wilgoci")
	Settings.difficulty = 0
	GameState.pantry = {&"algae": 5}
	var night := GameState.on_rain()
	check(GameState.pantry_total() == 5 and not bool(night.hungry) and not bool(GameState.tuns[1].hungry), "Spokojny: noc za darmo")
	Settings.difficulty = 1
	GameState.tuns.clear()

	print("[trudnosc]")
	var base := WeatherManager.get_drying_multiplier()
	Settings.difficulty = 0
	check(is_equal_approx(WeatherManager.get_drying_multiplier(), base * 0.7), "Spokojny: wysychanie 0,7x")
	Settings.difficulty = 2
	check(is_equal_approx(WeatherManager.get_drying_multiplier(), base * 1.3), "Surowy: wysychanie 1,3x")
	check(GameState.pantry_cap() == int(E.pantry_cap * 0.75), "Surowy: spizarnia -25%")
	Settings.difficulty = 1

	print("[spizarnia]")
	check(GameState.pantry_cap() == E.pantry_cap, "limit %d" % E.pantry_cap)
	GameState.tuns = {1: _tun()}
	check(GameState.pantry_cap() == E.pantry_cap + E.pantry_cap_per_tun, "+%d za beczulke" % E.pantry_cap_per_tun)
	GameState.tuns.clear()
	GameState.pantry = {&"algae": E.pantry_cap - 1}
	GameState.belly.assign([&"gold_pollen", &"algae", &"algae"])
	check(GameState.deposit_belly().size() == 1 and GameState.pantry_total() == E.pantry_cap, "do pelna")
	check(GameState.belly == ([&"gold_pollen", &"algae"] as Array[StringName]) and not GameState.can_deposit(), "nadmiar zostaje w brzuchu")
	p.state_machine.transition_to(&"Crawl")
	_refused.clear()
	p.global_position = home + Vector2(0, -12)
	p.velocity = Vector2.ZERO
	await _frames(100)
	check(_refused.count(&"pantry_full") == 1 and GameState.belly.size() == 2, "norka mowi raz: spizarnia pelna")

	print("[bramy]")
	GameState.reset_run()
	GameState.pantry = {&"algae": 99, &"pollen": 99, &"diatom": 99, &"spore": 99}
	check(GameState.molt_block_reason(&"belly") == GameState.DEED_TEXT[&"patch_regrown"], "II: posadzona kepka sama odrosla")
	GameState.mark_deed(&"patch_regrown")
	check(GameState.can_molt(&"belly") and GameState.molt(&"belly"), "II otwarte czynem i jedzeniem")
	check(GameState.molt_block_reason(&"belly") == "Wake Droplet", "III: obudzona Kropla")
	GameState.tuns[1] = _tun()
	check(GameState.molt(&"belly"), "III")
	check(GameState.molt_block_reason(&"belly") == "Survive a Great Drought", "IV: pierwsza Wielka Susza")
	GameState.season = 2
	check(GameState.molt(&"belly") and GameState.trait_level(&"stylets") == 1, "IV daje sztylety, wiec cyste da sie rozbic (brak pulapki)")
	check(GameState.molt_block_reason(&"glow") == "Wake Mosswife", "V: obudzona Mszarka")
	GameState.tuns[2] = _tun()
	check(GameState.molt_block_reason(&"glow") == "Crack a silica cyst", "V: rozbita cysta")
	GameState.mark_deed(&"cyst_cracked")
	check(GameState.eggs_for_molt(&"glow") == 1 and GameState.molt(&"glow") and GameState.eggs == 1, "V: pierwsze jajo")
	check(GameState.molt_block_reason(&"glow") == "Survive 2 Great Droughts", "VI: druga susza")
	GameState.season = 3
	check(GameState.molt_block_reason(&"glow") == "Wake Glimmer", "VI: Swietlik")
	GameState.tuns[3] = _tun()
	GameState.pantry = {&"algae": 99, &"pollen": 99, &"diatom": 99, &"spore": 99}
	check(GameState.molt(&"glow"), "VI")
	GameState.season = 4
	check(GameState.molt_block_reason(&"cuticle") == "Unclog the Source", "VII: Zrodlo")
	GameState.mark_deed(&"source_unclogged")
	GameState.dried_since_molt = true
	check(GameState.eggs_for_molt(&"cuticle") == int(E.molt_stages[5].eggs), "-1 jajo po odwodnieniu, +1 z zapasem")
	check(GameState.molt(&"cuticle") and GameState.next_stage().is_empty(), "VII: koniec")

	print("[limity kosztow]")
	var need_tuns := 0
	for i in E.molt_stages.size():
		var st: Dictionary = E.molt_stages[i]
		need_tuns = maxi(need_tuns, int(st.get("tun", 0)))
		var food := 0
		for f in st.food:
			food += int(st.food[f])
		var trait_cost := 0
		for t in GameState.TRAIT_ORDER:
			var d: Dictionary = GameState.TRAITS[t]
			# najdrozszy poziom, jaki w ogole mozna kupic przy tym linieniu
			trait_cost = maxi(trait_cost, int(d.base) + int(d.step) * mini(int(d.max) - 1, i))
		for diff in 3:
			Settings.difficulty = diff
			GameState.tuns.clear()
			for id in range(1, need_tuns + 1):
				GameState.tuns[id] = _tun()
			check(food + trait_cost <= GameState.pantry_cap(), "stadium %d, trudnosc %d: %d <= %d" % [i + 2, diff, food + trait_cost, GameState.pantry_cap()])
	Settings.difficulty = 1
	check(W.tun2_food <= E.pantry_cap, "Mszarka miesci sie w spizarni")

	print("[cicha pomoc]")
	GameState.reset_run()
	GameState.instar = 6
	GameState.stall_days = E.catchup_after_days
	var full := GameState.molt_needs(&"belly")
	check(GameState.catchup_factor() == 1.0 and GameState.eased(E.night_cost_player) == E.night_cost_player, "w terminie pelna cena")
	GameState.stall_days += 1
	check(is_equal_approx(GameState.catchup_factor(), 1.0 - E.catchup_step), "potem jeden krok taniej")
	GameState.stall_days = 200
	check(is_equal_approx(GameState.catchup_factor(), E.catchup_floor), "nie nizej niz %.2f" % E.catchup_floor)
	var eased := GameState.molt_needs(&"belly")
	check(eased.keys() == full.keys() and eased.values().all(func(v): return v >= 1) and int(eased[&"algae"]) < int(full[&"algae"]), "linienie tansze, nic za darmo")
	GameState.pantry = {&"algae": 3, &"spore": 9}
	GameState.take_from_pantry(4)
	check(int(GameState.pantry[&"algae"]) == 0 and int(GameState.pantry[&"spore"]) == 8, "noc je najpierw glony, zarodniki zostaja")
	GameState.pantry = {&"algae": 99, &"pollen": 99, &"diatom": 99, &"spore": 99}
	GameState.season = 4
	GameState.tuns = {1: _tun(), 2: _tun(), 3: _tun()}
	GameState.mark_deed(&"source_unclogged")
	var need := GameState.molt_needs(&"belly")
	var before := GameState.pantry.duplicate()
	check(GameState.molt(&"belly") and GameState.stall_days == 0, "linienie zeruje licznik")
	check(need.keys().all(func(f): return int(before[f]) - int(GameState.pantry[f]) == int(need[f])), "placi dokladnie tyle, ile pokazuje norka")
	GameState.on_rain()
	check(GameState.stall_days == 1, "doba dolicza sie do licznika")

	print("[stary zapis]")
	GameState.reset_run()
	var old := GameState.serialize()
	old.erase(&"deeds")
	old.erase(&"drought_beds")
	old[&"pantry"] = {&"algae": 300}
	old[&"instar"] = 5
	old[&"great_drought_at"] = 8
	old[&"broods"] = [[1, 2]]
	old[&"broken"] = {Vector2i(1, 1): true}
	old[&"patches"] = {Vector2i(9, 9): {"planted": true, "m": 6, "cap": 6, "dry": 0, "wet": 4, "gone": false, "dead": false, "day": 0}}
	GameState.deserialize(old)
	check(GameState.pantry_total() == 300 and GameState.pantry_space() == 0 and int(GameState.patches[Vector2i(9, 9)].m) == 6, "nadmiar spizarni i kepek zostaje")
	check(GameState.instar == 5 and GameState.great_drought_at == 8 and GameState.broods.size() == 1, "stadium, susza i mlode wczytane")
	check(GameState.deed_count(&"cyst_cracked") == 1 and GameState.trait_level(&"stylets") == 1, "rozbita cysta i sztylety uzupelnione")
	GameState.on_rain()
	check(GameState.pantry_total() == 300 - E.night_cost_player, "nadmiar tylko nie rosnie")

	print("[wielka susza]")
	GameState.reset_run()
	GameState.set_active_shelter(home)
	var starts: Array = []
	var passed_days := 0
	for i in 5:
		var at := GameState.next_drought_at(passed_days)
		starts.append(passed_days + at + 1)
		passed_days += at + W.great_drought_length
	check(starts == [8, 18, 30, 42, 54], "doby %s" % str(starts))
	var lived := await _drought(p, home, false)
	var slept := await _drought(p, home, true)
	check(lived.result.survivors == slept.result.survivors and lived.pantry == slept.pantry and lived.days == slept.days,
			"przespana rozlicza sie jak przezyta (spizarnia %d / %d)" % [lived.pantry, slept.pantry])
	check(lived.evap == [2.0, 8.0] and lived.kinds == [&"drought", &"drought", &"drought"], "3 doby bez deszczu, parowanie x2")
	check(lived.warned and lived.started == 1, "ostrzezenie dobe wczesniej, jeden poczatek")
	var cost: int = E.drought_cost_player + E.drought_cost_resident + 2 * E.drought_cost_young
	check(lived.result.food_eaten == cost and lived.result.residents_fed == 1 and lived.result.survivors == 2, "gracz 6, domownik 4, mlode 2 (%d)" % lived.result.food_eaten)
	check(lived.result.beds_before == 1 and lived.result.beds_after == 0 and str(lived.result.hint).begins_with("Sealed"), "sucha grzadka uschla, karta mowi dlaczego")
	var card: YearCard = w.find_children("*", "YearCard", true, false)[0]
	card.show_result(lived.result)
	check(card._rows[0][1] == "0 of 1 - 1 dried out" and card._hint != "", "karta roku: co i dlaczego")
	card.close()
	GameState.season = 3
	WeatherManager.great_drought_active = true
	check(is_equal_approx(WeatherManager._evaporation_for(WeatherManager.WeatherPhase.HUMID), 3.0), "trzeci sezon: parowanie x3")
	WeatherManager.great_drought_active = false

	print("[okno norki]")
	GameState.reset_run()
	var menu := BurrowMenu.new()
	add_child(menu)
	for stage in E.molt_stages.size():
		GameState.instar = stage + 1
		menu.open()
		await get_tree().process_frame
		menu._canvas.queue_redraw()
		await get_tree().process_frame
		for g in GameState.stage_gates(GameState.next_stage()):
			check(menu._w(g.text) < 200.0, "czyn stadium %d miesci sie w oknie: %s" % [stage + 2, g.text])
		# powody po kolei: az zabraknie tylko jedzenia, kazde wyjasnienie jest i miesci sie w oknie
		for how: Array in [GameState.molt_how(&"belly")]:
			check(str(how[0]) != "" and maxf(menu._w(how[0]), menu._w(how[1])) < BurrowMenu.INSIDE_R - BurrowMenu.INSIDE_L, "wyjasnienie stadium %d: %s" % [stage + 2, how[0]])
		menu.close()
	for lines: Array in GameState.DEED_HOW.values() + GameState.TUN_HOW.values() + [GameState.DROUGHT_HOW]:
		check(maxf(menu._w(lines[0]), menu._w(lines[1])) < BurrowMenu.INSIDE_R - BurrowMenu.INSIDE_L, "miesci sie: %s" % lines[0])
	GameState.instar = 1
	GameState.mark_deed(&"patch_regrown")
	check(str(GameState.molt_how(&"belly")[0]).begins_with("Bring"), "po czynie mowi juz tylko o jedzeniu")
	GameState.deeds.clear()
	menu.queue_free()

	print("[symulator]")
	var sim: Node = Sim.new()
	add_child(sim)
	for seed_value in [1, 2, 3]:
		var avg: Dictionary = sim.run(&"average", seed_value)
		check(avg.stages.has(5) and avg.stages[5] >= 60.0 and avg.stages[5] <= 80.0, "zwykly (seed %d): V w %d min (60-80)" % [seed_value, int(avg.stages.get(5, -1))])
		check(avg.stages.has(7) and avg.stages[7] >= 130.0 and avg.stages[7] <= 180.0, "zwykly (seed %d): VII w %d min (130-180)" % [seed_value, int(avg.stages.get(7, -1))])
	var opt: Dictionary = sim.run(&"optimizer")
	check(opt.stages.has(7) and opt.stages[7] >= 100.0, "optymalizator: VII w %d min, nie przed 100" % int(opt.stages.get(7, -1)))
	var worst := 0.0
	for seed_value in range(1, 41):
		var newbie: Dictionary = sim.run(&"new", seed_value)
		worst = maxf(worst, float(newbie.stages.get(7, 9999.0)))
	check(worst <= 300.0, "nowy gracz dochodzi do VII w 40 seedach, najgorszy %d min (<= 300)" % int(worst))
	# M11-E2: wszyscy glodni, pusta spizarnia: dzikie glony i jedna wilgotna grzadka wystarczaja
	GameState.tuns = {1: _tun(), 2: _tun(), 3: _tun()}
	for id in GameState.tuns:
		GameState.tuns[id].hungry = true
	sim.add_bed(true)
	sim._wild = {&"algae": 40, &"pollen": 0, &"diatom": 0, &"spore": 0}
	sim.day_step(Sim.PROFILES[&"new"], 0)
	sim.end_day()
	sim.day_step(Sim.PROFILES[&"new"], 0)
	var back: Dictionary = sim.end_day()
	check(int(back.residents_hungry) == 0 and not bool(back.hungry), "po dwoch dobach odbudowa (M11-E2)")
	sim.free()

	print("verify_economy: %d passed, %d failed" % [passed, failed])
	GameState.reset_run()
	SaveGame.delete()
	get_tree().quit(1 if failed > 0 else 0)


## Cala Wielka Susza od poranka doby 7: przespana (sleep) albo przeczekana.
func _drought(p: Player, home: Vector2, sleep: bool) -> Dictionary:
	# grzadki swiata (takze startowa) precz, zeby liczyla sie tylko testowa
	for n in get_tree().get_nodes_in_group(&"patches"):
		if (n as AlgaePatch).planted:
			n.queue_free()
	await get_tree().process_frame
	GameState.reset_run()
	GameState.set_active_shelter(home)
	p.state_machine.transition_to(&"Crawl")
	p.global_position = home + Vector2(300, 0)  # z dala od menisku i odkladania brzucha
	GameState.days = 6
	GameState.rains = 6
	GameState.tuns = {1: _tun()}
	GameState.colony = 2
	GameState.pantry = {&"algae": 50}
	GameState.patches[Vector2i(-900, 40)] = {"planted": true, "m": 2, "cap": 3, "dry": 0, "wet": 0, "gone": false, "dead": false, "day": 0}
	var bed := AlgaePatch.new()
	bed.planted = true
	bed.position = Vector2(-900, 40)
	add_child(bed)
	var out := {"result": {}, "evap": [], "kinds": [], "warned": false, "started": 0, "pantry": 0, "days": 0}
	var on_text := func(_at, text: String, _c): out.warned = out.warned or text.contains("tomorrow")
	var on_start := func(): out.started += 1
	var on_done := func(r: Dictionary): out.result = r
	EventBus.float_text.connect(on_text)
	EventBus.great_drought_started.connect(on_start)
	EventBus.great_drought_resolved.connect(on_done)
	WeatherManager.begin_day()
	while out.result.is_empty() and GameState.days < 20:
		if WeatherManager.great_drought_active:
			out.kinds.append(WeatherManager.weather_kind)
			if out.evap.is_empty():
				out.evap = [WeatherManager._evaporation_for(WeatherManager.WeatherPhase.HUMID)]
				WeatherManager.weather_kind = &"drought"
				out.evap.append(WeatherManager._evaporation_for(WeatherManager.WeatherPhase.DROUGHT))
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
		if sleep:
			WeatherManager.start_timelapse(0, 0.05, 0)
			while WeatherManager.is_timelapse_active:
				await get_tree().process_frame
		else:
			WeatherManager.cycle_phase()
			WeatherManager.cycle_phase()
		var cards := get_tree().root.find_children("*", "YearCard", true, false)
		for c in cards:
			(c as YearCard).close()
		await get_tree().process_frame
	out.pantry = GameState.pantry_total()
	out.days = GameState.days
	EventBus.float_text.disconnect(on_text)
	EventBus.great_drought_started.disconnect(on_start)
	EventBus.great_drought_resolved.disconnect(on_done)
	if is_instance_valid(bed):
		bed.queue_free()
	return out
