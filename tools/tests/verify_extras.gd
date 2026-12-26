extends Node
## Etap 5 (PLAN_MVP 5): niespodzianka, splyw, domownicy, wystroj, "na styk", zielnik, mapa.
## godot --headless --path . res://tools/tests/VerifyExtras.tscn

const PATH := "user://test_extras.dat"

var _failed := 0
var _passed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		printerr("[FAIL] " + msg)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		await get_tree().process_frame


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	WeatherManager.auto_cycle = false
	GameMenu.show_title = false
	SaveGame.path = PATH
	SaveGame.delete()
	GameState.reset_run()
	_herbarium()
	_slide_rule()
	_slide_real_water()
	_puddles()
	_bindings()
	get_tree().current_scene = null  # zmiana sceny nie moze usunac testu
	await _world()
	print("verify_extras: %d passed, %d failed" % [_passed, _failed])
	GameState.reset_run()
	SaveGame.delete()
	get_tree().quit(1 if _failed > 0 else 0)


func _herbarium() -> void:
	var ids := {}
	for c in Herbarium.CARDS:
		ids[c[0]] = true
	_assert(ids.size() == Herbarium.CARDS.size(), "Card ids are unique (%d)" % ids.size())
	for f in GameState.FOODS:
		_assert(Herbarium.index_of(f) >= 0, "Every food has a card: %s" % f)
	_assert(Herbarium.discover(&"algae", true) and not Herbarium.discover(&"algae", true), "Discovered once")
	_assert(not Herbarium.discover(&"nothing", true) and GameState.herbarium.size() == 1, "Unknown id is ignored")
	var d := GameState.serialize()
	GameState.reset_run()
	_assert(GameState.herbarium.is_empty(), "New run clears the herbarium")
	GameState.deserialize(d)
	_assert(Herbarium.has(&"algae"), "Herbarium survives save data")
	d.erase(&"herbarium")
	d.erase(&"surprise")
	GameState.reset_run()
	GameState.deserialize(d)
	_assert(GameState.herbarium.is_empty() and GameState.surprise.is_empty(), "Old save without new keys loads")
	GameState.reset_run()


func _slide_rule() -> void:
	var E: ExtrasTuning = Tuning.extras
	var s := WaterSlide.new()
	var dt := 1.0 / 60.0
	_assert(not s.update(dt, 0.5, 10.0), "One tick of current does not grab")
	for i in 20:
		s.update(dt, 0.5, 10.0)
	_assert(s.active and s.dir == 1.0, "Steady current starts the slide")
	s.steer(0.0)
	_assert(not s.riding, "Standing still in the current: claws hold, no ride")
	s.steer(1.0)
	s.steer(0.0)
	_assert(s.riding, "A step along starts the ride and it goes on after letting go")
	s.steer(-1.0)
	_assert(not s.riding, "A step against the current ends the ride")
	_assert(s.target_speed(0.0) == E.slide_speed, "No input: carried at slide speed")
	_assert(s.target_speed(1.0) > E.slide_speed, "Pushing with the current is faster")
	_assert(s.target_speed(-1.0) < 0.0, "Against the current you can still wade upstream")
	_assert(s.update(dt, 0.0, 0.0), "A short gap keeps the slide")
	for i in 40:
		s.update(dt, 0.0, 0.0)
	_assert(not s.active, "Dry gutter ends the slide")
	for i in 60:
		s.update(dt, 0.02, 10.0)
	_assert(not s.active, "A damp film does not carry")
	for i in 60:
		s.update(dt, 0.5, 1.0)
	_assert(not s.active, "Still water does not carry")
	for i in 120:
		s.update(dt, 0.5, 10.0 if i % 2 == 0 else -10.0)
	_assert(not s.active, "Sloshing water does not throw the player around")
	s.free()


## Prawdziwa symulacja: rynna zasilana na jednym koncu i otwarta na drugim ma dosc silny prad.
func _slide_real_water() -> void:
	WaterSim.auto_tick = false
	WaterSim.attach_grid(40, 8, Vector2.ZERO, func(i: int, j: int) -> int:
		if j == 3 and i < 30:
			return WorldGen.MAT_QUARTZ
		if j == 7 or i == 0 or i == 39:
			return WorldGen.MAT_QUARTZ
		return WaterSim.AIR)
	WaterSim.add_source(Vector2i(1, 2), 240.0)
	for i in 200:
		WaterSim.step()
	var hits := 0
	var samples := 0
	var s := WaterSlide.new()
	for i in 120:
		WaterSim.step()
		var feet := Vector2(15 * 8 + 4, 3 * 8)
		var flow := WaterSim.stream_at(feet + Vector2(0, -2))
		s.update(1.0 / 20.0, WaterSim.volume_at(feet + Vector2(0, -2)), flow)
		samples += 1
		hits += int(s.active and s.dir > 0.0)
	_assert(hits > samples * 3 / 4, "Fed gutter carries downstream (%d/%d ticks)" % [hits, samples])
	s.free()
	# zamknieta, stojaca kaluza nie niesie
	WaterSim.attach_grid(20, 8, Vector2.ZERO, func(i: int, j: int) -> int:
		return WorldGen.MAT_QUARTZ if j == 3 or i == 0 or i == 19 else WaterSim.AIR)
	for i in range(1, 19):
		WaterSim.set_volume(Vector2i(i, 2), 0.6)
	for i in 100:
		WaterSim.step()
	_assert(absf(WaterSim.stream_at(Vector2(80, 22))) < Tuning.extras.slide_min_flow, "A still pool has no stream")
	WaterSim.detach()
	WaterSim.auto_tick = true


func _puddles() -> void:
	WaterSim.auto_tick = false
	WaterSim.attach_grid(12, 6, Vector2.ZERO, func(_i: int, j: int) -> int:
		return WorldGen.MAT_QUARTZ if j == 5 else WaterSim.AIR)
	_assert(not MorningSurprise.is_puddle(Vector2i(3, 4)), "Dry floor is not a puddle")
	WaterSim.set_volume(Vector2i(3, 4), 0.8)
	_assert(not MorningSurprise.is_puddle(Vector2i(3, 4)), "A lone drop is not a puddle")
	WaterSim.set_volume(Vector2i(4, 4), 0.8)
	_assert(MorningSurprise.is_puddle(Vector2i(3, 4)), "Water on a floor with a neighbour is a puddle")
	WaterSim.set_volume(Vector2i(3, 3), 0.8)
	_assert(not MorningSurprise.is_puddle(Vector2i(3, 4)), "Deep water is judged at its bottom only when air is above")
	WaterSim.detach()
	WaterSim.auto_tick = true
	var spores := 0
	for day in 30:
		spores += int(MorningSurprise.kind_for(day) == &"spore")
	# ekonomia: najwyzej co drugi prezent to zarodnik (ok. 6 na gre przy ~40% deszczu)
	_assert(spores <= 15, "Gifts alternate, spores stay rare (%d of 30)" % spores)


func _bindings() -> void:
	_assert(KeyBindings.actions_for(true).has(&"map"), "Pad Map button can be rebound")
	_assert(KeyBindings.label(&"map", true, 1) == "Select", "Default pad map button is Select")
	KeyBindings.deserialize({"map": ["k:78"]})
	_assert(KeyBindings.label(&"map", true, 1) == "Select", "Old binds keep the default pad map button")
	KeyBindings.reset()


func _world() -> void:
	InfiniteMoss.pending_seed = 7
	get_tree().change_scene_to_file("res://src/world/InfiniteMoss.tscn")
	await _frames(20)
	var w := get_tree().current_scene as InfiniteMoss
	var p := w.player as Player
	var home := GameState.active_shelter_pos
	var res: Residents = w.find_children("*", "Residents", true, false)[0]

	# mapa: Select otwiera po puszczeniu, przepiety przycisk od razu
	var map := get_tree().get_first_node_in_group(&"map_screen") as MapScreen
	await _pad(JOY_BUTTON_BACK, true)
	_assert(not map.visible, "Holding Select does not open the map")
	await _pad(JOY_BUTTON_BACK, false)
	_assert(map.visible, "Releasing Select opens the map")
	await _pad(JOY_BUTTON_BACK, true)
	await _pad(JOY_BUTTON_BACK, false)
	_assert(not map.visible, "Select closes the map and it stays closed")
	var y := InputEventJoypadButton.new()
	y.button_index = JOY_BUTTON_LEFT_STICK
	y.pressed = true
	KeyBindings.rebind(&"map", KeyBindings.capture(y, true), true)
	await _pad(JOY_BUTTON_BACK, true)
	await _pad(JOY_BUTTON_BACK, false)
	_assert(not map.visible, "After rebinding, Select no longer opens the map")
	await _pad(JOY_BUTTON_LEFT_STICK, true)
	await _pad(JOY_BUTTON_LEFT_STICK, false)
	_assert(map.visible, "The rebound button opens the map")
	_assert(map.source_cell() == map.cell_of(w.gen.stamps.source), "Map knows where the Source is")
	_assert(not map.is_seen(map.source_cell()), "Source marker stays hidden until seen")
	map.reveal(w.gen.stamps.source)
	_assert(map.is_seen(map.source_cell()), "Seen Source gets a marker")
	await _frames(3)
	map.close()
	KeyBindings.reset()

	# zielnik: miejsca z bliska
	var herb: Herbarium = res.find_children("*", "Herbarium", true, false)[0]
	_assert(not Herbarium.has(&"source"), "Source card not found from home")
	var back := p.global_position
	p.global_position = w.gen.stamps.source
	herb.look()
	_assert(Herbarium.has(&"source"), "Standing by the Source finds its card")
	p.global_position = back

	# niespodzianka
	var surprise: MorningSurprise = res.find_children("*", "MorningSurprise", true, false)[0]
	_assert(surprise.gift == null, "No gift on the first morning")
	GameState.days = 2
	WeatherManager.weather_seed = 7
	surprise._on_weather(2, &"dew")
	_assert(surprise._wait < 0.0, "No gift without rain")
	surprise._on_weather(2, &"rain")
	WaterSim.add_rain(Tuning.world.day_rain_volume)
	surprise._wait = 0.01
	var frames := 0
	while surprise.gift == null and frames < 300:
		await _frames(1)
		frames += 1
	_assert(surprise.gift != null, "Rain brings one gift (%d frames)" % frames)
	if surprise.gift != null:
		var g := surprise.gift
		var dx := absf(g.global_position.x - home.x)
		_assert(dx >= Tuning.extras.surprise_min_distance - 8.0 and dx <= Tuning.extras.surprise_max_distance + 8.0,
				"Gift is within a morning walk (%d px)" % int(dx))
		var saved := GameState.serialize()
		_assert(int((saved[&"surprise"] as Dictionary).day) == 2, "Gift is part of the save")
		surprise._on_weather(2, &"rain")
		await _frames(2)
		_assert(surprise.gift != null and surprise._wait < 0.0, "Reload the same day restores, never rerolls")
		GameState.belly.clear()
		GameState.seedling = {"wild": true}
		var kind := surprise.gift.kind
		surprise.gift.kind = &"seedling"
		surprise.gift.interact(p)
		_assert(not bool(GameState.surprise.taken), "Mouth full: the gift waits")
		GameState.seedling.clear()
		surprise.gift.interact(p)
		_assert(bool(GameState.surprise.taken) and int(GameState.seedling.get("tint", 0)) == 1, "Violet seedling taken")
		_assert(kind == MorningSurprise.kind_for(2), "Kind follows the day")
		await _frames(2)
		surprise._on_weather(2, &"rain")
		await _frames(2)
		_assert(surprise.gift == null, "A taken gift does not return")
	var patch := w.add_patch(home + Vector2(40, 0))
	patch.tint = 1
	patch._touch()
	_assert(int(GameState.patches[Vector2i(patch.global_position.round())].tint) == 1, "Violet bed keeps its colour in the save")
	patch.queue_free()
	GameState.patches.erase(Vector2i(patch.position.round()))
	GameState.seedling.clear()

	# domownicy i mlode
	for id in [1, 2, 3]:
		GameState.tuns[id] = {"awake": true, "fed": 0, "hungry": false}
		EventBus.tun_awakened.emit(id)
	GameState.colony = 30
	EventBus.colony_changed.emit(30, 0)
	await _frames(5)
	var colony: BurrowColony = w.find_children("*", "BurrowColony", true, false)[0]
	var play: ColonyPlay = colony.find_children("*", "ColonyPlay", true, false)[0]
	_assert(colony._babies.size() + GameState.awake_residents() <= Tuning.extras.max_creatures,
			"At most %d creatures drawn (%d young + %d)" % [Tuning.extras.max_creatures, colony._babies.size(), GameState.awake_residents()])
	_assert(play.hidden_count() == 30 - colony._babies.size(), "The rest is a number (+%d)" % play.hidden_count())
	play._start()
	await _frames(10)
	play._left = 0.001
	await _frames(3)
	_assert(play._pair.is_empty(), "Play ends and speeds are restored")
	play._start()
	GameState.colony = 0
	EventBus.colony_changed.emit(0, 0)
	await _frames(3)
	_assert(play._pair.is_empty() and play.hidden_count() == 0, "Young vanishing mid-game is safe")
	res.greet_check(20.0, 0.1)
	res.greet_check(500.0, 0.1)
	res.greet_check(20.0, 0.1)
	_assert(res.is_greeting(), "Coming back from far away is greeted")
	res.greet_check(20.0, 10.0)
	res.greet_check(20.0, 0.1)
	_assert(not res.is_greeting(), "Staying home is not greeted again")

	# wystroj
	var decor: BurrowDecor = res.find_children("*", "BurrowDecor", true, false)[0]
	GameState.instar = 1
	GameState.tuns.clear()
	decor.rebuild()
	_assert(decor.items.is_empty(), "A new burrow is bare")
	GameState.instar = 4
	GameState.tuns[1] = {"awake": true, "fed": 0, "hungry": false}
	decor.rebuild()
	var molt_items := decor.items.size()
	_assert(molt_items >= 2 and decor.items.any(func(i: Array) -> bool: return i[0] == &"lantern"),
			"Decor grows with molts and tuns (%d)" % molt_items)

	# na styk
	var last := LastDrop.new()
	add_child(last)
	var relief := [0]
	last.update(0.1, 0.5, false)
	_assert(not last.armed, "No heartbeat with moisture to spare")
	last.update(0.1, 0.09, false)
	_assert(last.armed and last.beat > 0.0, "Heartbeat at the last 10%")
	last.update(0.1, 0.11, false)
	_assert(last.armed, "No flicker just above the threshold")
	last.update(0.1, 0.11, true)
	relief[0] = last.reliefs
	_assert(not last.armed and relief[0] == 1, "Reaching water brings relief once")
	last.update(0.1, 0.9, true)
	_assert(last.reliefs == 1, "Staying in water does not repeat it")
	last.update(0.1, 0.05, false)
	last.update(0.1, 0.65, false)
	_assert(not last.armed and last.reliefs == 1, "Being carried home without water ends it quietly")
	last.queue_free()

	# strona zielnika w menu pauzy
	var menu := get_tree().root.find_children("*", "GameMenu", true, false)[0] as GameMenu
	GameState.herbarium_new.clear()
	menu.open(&"pause")
	menu._open_herbarium()
	await get_tree().process_frame
	await get_tree().process_frame
	var page := menu.find_children("*", "HerbariumPage", true, false)[0] as HerbariumPage
	_assert(page.cards.size() == Herbarium.CARDS.size(), "One card per discovery")
	_assert(page.cards[0].has_focus() and page.picked == 0, "Pad starts on the first card")
	var known := GameState.herbarium.duplicate()
	for i in Herbarium.CARDS.size():
		var c: Array = Herbarium.CARDS[i]
		GameState.herbarium[c[0]] = 0
		page._show(i)
		_assert(Herbarium.GROUPS.has(c[3]) and page._photo.texture != null, "Card has a chapter and a photo: %s" % c[0])
		_assert(page.text_bottom() <= 159.0, "Text fits the page: %s (%d)" % [c[0], int(page.text_bottom())])
	GameState.herbarium = known
	for g: StringName in Herbarium.GROUPS:
		_assert(Herbarium.CARDS.filter(func(c: Array) -> bool: return c[3] == g).size() * HerbariumPage.ROW <= HerbariumPage.LIST.size.y, "Chapter fits without scrolling: %s" % g)
	for b in page.cards:
		_assert(b.size.x <= HerbariumPage.LIST.size.x, "Card name fits the list: %s" % b.text)
	page.pick(Herbarium.index_of(&"chamber3"))
	for i in 2:
		var ev := InputEventAction.new()
		ev.action = &"ui_left" if i == 0 else &"ui_up"
		ev.pressed = true
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame
		_assert(get_viewport().gui_get_focus_owner() in page.cards, "Focus stays on the cards")
		_assert(page.group_of(page.picked) == 1 and get_viewport().gui_get_focus_owner() == page.cards[page.picked], "Left turns the chapter, up stays in it")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER, true)
	await _pad(JOY_BUTTON_RIGHT_SHOULDER, false)
	_assert(page.group_of(page.picked) == 2, "RB turns the chapter")
	menu.back()
	_assert(menu.page == &"pause", "Back returns to pause")
	menu.close()

	# znacznik nowosci: swieci od znalezienia do otwarcia karty, przezywa zapis
	GameState.herbarium.clear()
	GameState.herbarium_new.clear()
	Herbarium.discover(&"home", true)
	_assert(not Herbarium.is_new(&"home"), "Quiet backfill is not news")
	Herbarium.discover(&"diatom")
	Herbarium.discover(&"rain")
	_assert(Herbarium.is_new(&"diatom") and GameState.herbarium_new.size() == 2, "Found cards wait to be read")
	var saved := GameState.serialize()
	GameState.herbarium_new.clear()
	GameState.deserialize(saved)
	_assert(Herbarium.is_new(&"diatom") and Herbarium.is_new(&"rain"), "Unread cards survive the save")
	menu.open(&"pause")
	_assert(menu.find_children("*", "Badge", true, false).any(func(b: Badge) -> bool: return b.count == 2), "Pause menu counts unread cards")
	menu._open_herbarium()
	await get_tree().process_frame
	await get_tree().process_frame
	page = menu.find_children("*", "HerbariumPage", true, false).back() as HerbariumPage
	_assert(page.picked == Herbarium.index_of(&"diatom") and page._found.text == "NEW", "Book opens on the first unread card")
	_assert(not Herbarium.is_new(&"diatom") and Herbarium.is_new(&"rain"), "Only the opened card is read")
	page.open_group(3)
	_assert(page.picked == Herbarium.index_of(&"rain") and GameState.herbarium_new.is_empty(), "A chapter opens on its unread card")
	menu.close()
	GameState.herbarium = known


func _pad(button: JoyButton, pressed: bool) -> void:
	var e := InputEventJoypadButton.new()
	e.button_index = button
	e.pressed = pressed
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
