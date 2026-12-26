extends Node
## Etapy 3-4 i AG-07: wyglad Wielkiej Suszy, przejscie nocy, jajo przed wykluciem, mlode za
## graczem, oslabienie po glodnej nocy, ikony HUD.
## Uruchom: godot --headless --path . res://tools/tests/VerifyNight.tscn

var passed := 0
var failed := 0
var w: InfiniteMoss
var p: Player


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


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var W: WorldTuning = Tuning.world
	var E: EconomyTuning = Tuning.economy
	WeatherManager.auto_cycle = false
	GameMenu.show_title = false
	SaveGame.path = "user://verify_night.dat"
	Settings.difficulty = 1
	GameState.reset_run()
	InfiniteMoss.pending_seed = 7
	w = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	await _frames(20)
	p = w.player as Player
	var home := GameState.active_shelter_pos
	var sky: DroughtSky = w.get_node("DroughtSky")
	var hud := w.get_node("HUD")
	var icons: HudIcons = hud.find_children("*", "HudIcons", true, false)[0]
	var overlay := w.find_children("*", "NightPictures", true, false)[0] as NightPictures

	print("[susza: zapowiedz, ziemia, final]")
	check(sky.mode == DroughtSky.Mode.CLEAR and w.dryness_floor == 0.0, "zwykly dzien: czyste niebo")
	GameState.rains = GameState.great_drought_at - 1
	WeatherManager.begin_day(false)
	WeatherManager.begin_day()
	check(sky.mode == DroughtSky.Mode.OMEN and w.dryness_floor == W.omen_dryness, "dzien wczesniej: zolte niebo i schnacy grunt")
	await _wait(1.0)
	check(sky._haze > 0.1 and float(w.terrain_material.get_shader_parameter(&"crack")) > 0.1, "mgielka i pierwsze pekniecia widac")
	GameState.rains = GameState.great_drought_at
	WeatherManager.begin_day()
	await _wait(1.5)
	check(sky.mode == DroughtSky.Mode.DROUGHT and float(w.terrain_material.get_shader_parameter(&"crack")) > W.omen_crack, "w suszy popekana ziemia")
	check(icons.weather_kind == &"drought", "HUD: ikona suszy")
	GameState.rains = 0
	GameState.great_drought_at = 7
	sky.start_finale()
	WeatherManager.begin_day(false)
	check(sky.mode == DroughtSky.Mode.FINALE and w.greening and is_equal_approx(sky.finale_left, W.finale_s), "final: ulewa i zielen przez %d s" % int(W.finale_s))
	await _wait(W.finale_s * 0.5)
	check(sky._bloom > 0.5 and float(w.terrain_material.get_shader_parameter(&"bloom")) > 0.5 and w.dryness < 0.2, "swiat zielenieje")
	await _wait(W.finale_s * 0.5 + 1.5)
	check(sky.mode == DroughtSky.Mode.CLEAR and not w.greening, "final konczy sie sam")

	print("[noc]")
	WeatherManager.great_drought_active = false
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	GameState.pantry = {&"algae": 10}
	p.global_position = home + Vector2(0, -12)
	p.state_machine.transition_to(&"Timelapse", {"duration": 1.0, "force_blow_away": 0})
	check(overlay.visible and overlay.pictures.size() == 3 and overlay.pictures[0] == &"night" \
			and overlay.pictures[1] in [&"bed_grows", &"bed_dries", &"bare"] and overlay.pictures[2] == &"meal",
			"trzy obrazki: %s" % str(overlay.pictures))
	check(overlay.pictures[1] == &"bed_grows", "kepka przy norce urosnie")
	await _wait(0.5)
	check(overlay.visible and overlay.progress > 0.3, "obrazki ida po kolei")
	await _wait(0.8)
	check(not overlay.visible and not WeatherManager.is_timelapse_active, "rano obrazki znikaja")
	check(is_equal_approx(overlay.duration, 1.0), "trwaja tyle, ile sen")
	GameState.pantry = {}
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	p.state_machine.transition_to(&"Timelapse", {"duration": 0.3, "force_blow_away": 0})
	check(overlay.pictures[2] == &"hungry", "pusta spizarnia: obrazek glodu")
	await _wait(0.6)

	print("[glodna noc]")
	check(is_equal_approx(GameState.hunger_left, E.hunger_s) or GameState.hunger_left > E.hunger_s - 2.0, "po glodzie oslabienie")
	var slow := p.get_speed_multiplier()
	var left := GameState.hunger_left
	GameState.hunger_left = 0.0
	check(slow < p.get_speed_multiplier(), "wolniejsze pelzanie")
	GameState.hunger_left = left
	p.state_machine.transition_to(&"Crawl")
	p.global_position = home + Vector2(0, -12)
	p.velocity = Vector2.ZERO
	WaterSim._rain_left = 0.0  # deszcz tez nawadnia, a mierzymy sama norke
	WaterSim._join()
	WaterSim._v.fill(0.0)
	p.hydration = 40.0
	await _frames(60)
	var weak := p.hydration - 40.0
	await _wait(0.3)
	check(weak > 0.0 and weak < 4.0, "norka nawadnia slabo (%.1f na sekunde)" % weak)
	check(icons.hungry, "HUD: ikona glodu")
	GameState.belly.clear()
	left = GameState.hunger_left
	GameState.eat(&"algae")
	check(is_equal_approx(GameState.hunger_left, maxf(0.0, left - E.hunger_bite_relief_s)), "kes skraca oslabienie")
	var saved := GameState.serialize()
	check(saved.has(&"hunger_left") and saved.has(&"stall_days"), "zapis pamieta glod i licznik pomocy")
	GameState.hunger_left = 0.0

	print("[jajo i mlode]")
	var colony: BurrowColony = w.find_children("*", "BurrowColony", true, false)[0]
	GameState.colony = 0
	GameState.instar = 3
	GameState.eggs = 2
	colony._spawn_exuvia(false)
	var skin := colony._exuviae.back() as Exuvia
	check(skin.eggs == 2 and skin.tremble and skin.is_processing(), "jajo drga dzien przed wykluciem")
	var moved := false
	for i in 120:
		await get_tree().process_frame
		moved = moved or skin.egg_offset(0) != Vector2.ZERO
	check(moved, "widac przesuniecie")
	GameState.rains = GameState.great_drought_at
	colony._sync_eggs()
	check(not skin.tremble and not skin.is_processing(), "w Wielka Susze jaja czekaja nieruchomo")
	GameState.rains = 0
	p.global_position = home + Vector2(12, -12)
	p.velocity = Vector2.ZERO
	await _frames(20)
	GameState.eggs = 0
	GameState.colony = 1
	EventBus.colony_changed.emit(1, 0)
	var baby: Dictionary = colony._babies[0]
	check(float(baby.get("follow", 0.0)) == W.hatch_follow_s and absf(float(baby.x) - colony.to_local(p.global_position).x) < 2.0, "wykluwa sie przy graczu")
	await _wait(0.2)
	check(absf(float(baby.x) - colony.to_local(p.global_position).x) < 6.0, "i zostaje przy nim, nie przeskakuje (%.0f px)" % (float(baby.x) - colony.to_local(p.global_position).x))
	# strona, po ktorej mlode ma ciagla podloge
	var x0 := float(baby.x)
	var y0 := (baby.node as Sprite2D).position.y
	var side := 1.0
	for dir: float in [1.0, -1.0]:
		if range(1, 9).all(func(k): return absf(colony._ground_y(x0 + dir * k * 4.0, y0) - y0) <= 3.0):
			side = dir
			break
	# gracz stoi jak wbity: w terenie bywal wypychany na druga strone i mlode slusznie szlo tam za nim
	p.set_physics_process(false)
	p.global_position.x += side * 36.0
	# zajety komputer liczy mniej klatek na sekunde: czekamy na wynik, najwyzej 5 s
	for _i in 20:
		await _wait(0.25)
		if (float(baby.x) - x0) * side > 6.0:
			break
	p.set_physics_process(true)
	check((float(baby.x) - x0) * side > 6.0, "idzie za graczem (%.0f -> %.0f)" % [x0, baby.x])

	print("[ikony HUD]")
	EventBus.action_refused.emit(p.global_position, &"pantry_full")
	check(icons.refusal == &"pantry_full", "ikona powodu odmowy")
	EventBus.brush_refused.emit(p.global_position, &"quartz")
	check(icons.refusal == &"quartz", "odmowa pedzla")
	await _wait(W.refusal_icon_s + 0.3)
	check(icons.refusal == &"", "ikona znika")
	for reason: StringName in HudIcons.REFUSALS:
		check(ResourceLoader.exists(HudIcons.KIT + HudIcons.REFUSALS[reason] + ".png"), "jest ikona dla %s" % reason)
	p.global_position = home + Vector2(300, 0)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	await _wait(0.4)
	check(icons.home_s == -1, "w dzien bez czasu drogi")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	p.global_position = home + Vector2(300, 0)
	await _wait(0.4)
	check(icons.home_s > 5, "od Wysychania: czas drogi do domu (%d s)" % icons.home_s)
	p.global_position = home + Vector2(0, -12)
	await _wait(0.4)
	check(icons.home_s == -1, "w domu znika")

	print("verify_night: %d passed, %d failed" % [passed, failed])
	GameState.reset_run()
	SaveGame.delete()
	get_tree().quit(1 if failed > 0 else 0)
