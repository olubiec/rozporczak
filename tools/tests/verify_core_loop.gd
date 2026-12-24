extends Node
## Test petli: brzuch -> spizarnia -> linienie -> jaja -> deszcz -> kolonia -> Wielka Susza.
## godot --headless --path . res://tools/tests/VerifyCoreLoop.tscn

var _failed: int = 0
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
		await get_tree().physics_frame


func _run() -> void:
	WeatherManager.auto_cycle = false
	var world: Node = (load("res://src/world/MossCrossSection.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(world)
	await _frames(3)
	var player: Player = world.get_node("Gameplay/Player")
	GameState.reset_run()

	# 1. brzuch: ograniczona pojemnosc
	_assert(GameState.belly_capacity() == 3, "Belly starts with 3 slots")
	_assert(GameState.eat(&"algae") and GameState.eat(&"algae") and GameState.eat(&"pollen"), "Eating fills belly slots")
	_assert(GameState.is_belly_full() and not GameState.eat(&"algae"), "Full belly refuses more food")
	_assert(player.rig._orbs != null and player.rig._orbs.colors.size() == 3, "Belly orbs are visible inside the sprite")

	# 2. pelny brzuch odbija kes w swiecie
	var algae1: ResourceNode = world.get_node("Gameplay/Algae1")
	algae1.on_pierced(player)
	_assert(not algae1.is_collected, "Food node bounces when belly is full")

	# 3. wypadek: zostaje tylko najglebszy kes
	GameState.drop_non_gut_items()
	_assert(GameState.belly.size() == 1 and GameState.belly[0] == &"algae", "Mishap keeps only the deepest (first) bite")

	# 4. zloty pylek w oknie suszy jest wart 2
	var pollen: ResourceNode = null
	for n in get_tree().get_nodes_in_group(&"food"):
		if (n as ResourceNode).resource_type == ResourceNode.ResourceType.POLLEN:
			pollen = n
			break
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	_assert(pollen != null and pollen.is_ripe() and pollen.get_food_id() == &"gold_pollen", "Pollen ripens to gold when drying starts")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)

	# 5. powrot do norki: trawienie do spizarni
	GameState.belly.clear()
	GameState.eat(&"algae")
	GameState.eat(&"algae")
	GameState.eat(&"gold_pollen")
	var home: ShelterSpot = null
	for s in get_tree().get_nodes_in_group(&"shelters"):
		if (s as ShelterSpot).is_active():
			home = s
	_assert(home != null, "Active home burrow exists")
	player.hydration = 40.0
	player.global_position = home.global_position + Vector2(0, -4)
	await _frames(4)
	_assert(GameState.belly.is_empty(), "Entering home burrow empties the belly")
	_assert(int(GameState.pantry.get(&"algae", 0)) == 2 and int(GameState.pantry.get(&"pollen", 0)) == 2, "Pantry stores food (gold pollen counts double)")
	_assert(player.hydration > 40.0, "Home burrow slowly rehydrates")

	# 6. linienie
	GameState.pantry = {&"algae": 11}
	_assert(not GameState.can_molt(&"belly"), "First molt needs a sown bed to regrow")
	GameState.days = 50
	_assert(not GameState.can_molt(&"belly"), "Days alone do not open a molt")
	GameState.mark_deed(&"patch_regrown")
	GameState.pantry[&"algae"] = 10
	_assert(not GameState.can_molt(&"belly"), "Cannot molt with 10/11 algae")
	GameState.pantry[&"algae"] = 11
	_assert(GameState.can_molt(&"belly") and GameState.can_molt_any(), "Molt unlocks at deed + stage + trait cost")
	GameState.days = 0
	var menu: BurrowMenu = world.get_node("HUD").find_child("*", false, false) as BurrowMenu
	for ch in world.get_node("HUD").get_children():
		if ch is BurrowMenu:
			menu = ch
	_assert(menu != null, "HUD hosts the BurrowMenu")
	home.interact(player)
	_assert(menu.is_open and get_tree().paused, "Interacting with home opens burrow menu and pauses")
	var ev := InputEventAction.new()
	ev.action = &"interact"
	ev.pressed = true
	menu._sel = 0
	menu._input(ev)
	_assert(not menu.is_open and not get_tree().paused, "Molting closes the menu")
	_assert(GameState.trait_level(&"belly") == 1 and GameState.belly_capacity() == 4, "Big Belly I gives a 4th slot")
	_assert(GameState.instar == 2 and GameState.eggs == 0, "Young instar molts without laying eggs")
	_assert(is_equal_approx(player.max_hydration, 115.0), "Big Belly raises max moisture")
	_assert(GameState.molt_cost(&"belly") == 5, "Next Big Belly costs more (5)")

	# 7. deszcz: noc kosztuje, jaja sie wykluwaja, dorosle zbieraja z grzadek
	var E: EconomyTuning = Tuning.economy
	GameState.pantry = {&"algae": 10}
	GameState.eggs = 2
	WeatherManager.start_timelapse(0, 0.05, 0)
	await _frames(8)
	_assert(GameState.colony == 2 and GameState.eggs == 0, "Rain hatches eggs into colony")
	_assert(GameState.pantry_total() == 10 - E.night_cost_player, "The night costs food; hatchlings do not gather")
	_assert(GameState.rains == 1, "Rain counter advances")
	await _frames(2)
	var colony_node := home.get_node_or_null("Colony") as BurrowColony
	_assert(colony_node != null and colony_node._babies.size() == 2, "Hatchlings wander in the burrow")
	var bed := AlgaePatch.new()
	bed.planted = true
	bed.cap = 6
	bed.mass = 6
	world.get_node("Gameplay").add_child(bed)
	bed.global_position = home.global_position + Vector2(8, 0)  # menisk: nie usycha
	for i in E.juvenile_rains - 1:
		GameState.on_rain()
	_assert(GameState.young_count() == 2 and bed.mass == 6, "Young gather nothing for %d days" % E.juvenile_rains)
	GameState.days = 9
	GameState.pantry = {&"algae": 10}
	var night := GameState.on_rain()
	_assert(int((night.gathered as Dictionary).get(&"algae", 0)) == 2 and GameState.pantry_total() == 10 - E.night_cost_player + 2 and bed.mass == 4,
			"Grown young take 1 bite each from your beds")
	night = GameState.on_rain()
	_assert((night.gathered as Dictionary).is_empty(), "Only every %d days" % E.gather_every)
	GameState.colony = 9
	GameState.days = 11
	bed.mass = 6
	night = GameState.on_rain()
	_assert(int((night.gathered as Dictionary)[&"algae"]) == E.gather_max, "At most %d gatherers" % E.gather_max)
	bed.queue_free()
	await _frames(2)
	GameState.days = 13
	night = GameState.on_rain()
	_assert((night.gathered as Dictionary).is_empty(), "No farm, nothing gathered")

	# 8. cechy: oskorek i sztylety
	GameState.traits[&"cuticle"] = 2
	_assert(GameState.drying_multiplier() < 0.6, "Thick Cuticle slows drying")
	var cyst := SilicaCyst.new()
	world.get_node("Gameplay").add_child(cyst)
	cyst.global_position = player.global_position + Vector2(40, 0)
	await _frames(1)
	cyst.on_pierced(player)
	_assert(not cyst.is_broken, "Silica cyst resists soft stylets")
	GameState.traits[&"stylets"] = 1
	cyst.on_pierced(player)
	_assert(cyst.is_broken, "Silica Stylets crack the cyst")
	await _frames(2)
	var loot := 0
	for n in get_tree().get_nodes_in_group(&"food"):
		if (n as ResourceNode).one_shot:
			loot += 1
	_assert(loot >= 3, "Cracked cyst spills one-shot food")

	# 9. naturalny koniec suszy tez jest deszczem
	var r0 := GameState.rains
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	WeatherManager.cycle_phase()
	_assert(GameState.rains == r0 + 1 and WeatherManager.current_phase == WeatherManager.WeatherPhase.HUMID, "Drought ending naturally counts as rain")

	# 10. Wielka Susza: 3 doby bez deszczu, koszt na osobnika
	GameState.rains = GameState.great_drought_at
	GameState.days = 9
	GameState.colony = 3
	GameState.broods.clear()
	GameState.stall_days = -99  # ten test liczy pelne ceny (cicha pomoc ma osobny w VerifyEconomy)
	GameState.pantry = {&"algae": 40}
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	WeatherManager.cycle_phase()
	_assert(WeatherManager.great_drought_active and WeatherManager.get_phase_label() == "GREAT DROUGHT", "Great Drought arrives on its day")
	var res := [null]
	EventBus.great_drought_resolved.connect(func(r): res[0] = r)
	WeatherManager.cycle_phase()
	_assert(res[0] == null and WeatherManager.great_drought_active and WeatherManager.weather_kind == &"drought", "It goes on after the first night, without rain")
	_assert(GameState.drought_day() == 2, "Second drought day")
	for i in Tuning.world.great_drought_length - 1:
		if i == Tuning.world.great_drought_length - 2:
			# na ostatnia noc: tyle, by po nocy starczylo na gracza i jednego mlodego
			GameState.pantry = {&"algae": E.night_cost_player + E.drought_cost_player + E.drought_cost_young + 1}
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
		WeatherManager.cycle_phase()
	_assert(res[0] != null and int(res[0]["survivors"]) == 1 and int(res[0]["lost"]) == 2, "Great Drought: only fed colony members survive")
	_assert(bool(res[0]["player_fed"]) and str(res[0]["hint"]) != "", "The year card gets a reason and a hint")
	_assert(GameState.season == 2 and GameState.rains == 0 and GameState.days + GameState.great_drought_at + 1 == Tuning.world.great_drought_days[1], "Next one starts on day %d" % Tuning.world.great_drought_days[1])
	_assert(not WeatherManager.great_drought_active and WeatherManager.weather_kind == &"rain", "Great Drought ends with rain")

	# 11. Biolumen pinguje kesy
	GameState.traits[&"glow"] = 1
	var pinged := [[]]
	EventBus.food_pinged.connect(func(h): pinged[0] = h)
	player.global_position = algae1.global_position + Vector2(-20, 0)
	await _frames(1)
	var sense_ev := InputEventAction.new()
	sense_ev.action = &"sense"
	sense_ev.pressed = true
	player._unhandled_input(sense_ev)
	_assert(pinged[0].size() > 0, "Biolumen [Q] pings nearby food")

	print("CORE LOOP RESULTS: %d passed, %d failed" % [_passed, _failed])
	GameState.reset_run()
	world.queue_free()
	await get_tree().process_frame
	get_tree().quit(1 if _failed > 0 else 0)
