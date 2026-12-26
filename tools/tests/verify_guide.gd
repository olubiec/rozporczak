extends Node
## Samouczek, susza czytelna dla gracza i przewrot z sufitu (zgloszenia z szostego przegladu).

var _fails := 0
var w: InfiniteMoss
var p: Player


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])
	_fails += int(not ok)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	WeatherManager.auto_cycle = false
	Settings.tutorial = true
	InfiniteMoss.pending_seed = 7
	GameState.reset_run()
	w = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	p = w.player
	await _frames(20)
	var hud := w.get_node("HUD")
	var tut := hud.find_child("Tutorial", true, false) as Tutorial

	print("[samouczek]")
	check(tut.visible and tut.step == 0 and tut.text().contains("[A]"), "zaczyna sie od chodzenia, z nazwa klawisza: %s" % tut.text())
	check(not GameState.tips.has(&"food") and not GameState.tips.has(&"molt"), "nie mowi tego samego drugi raz komunikatem")
	for id: StringName in [&"walk", &"climb", &"curl"]:
		tut.done(id)
	await _frames(2)
	check(Tutorial.STEPS[tut.step][0] == &"eat", "po zrobieniu kroku przychodzi nastepny")
	EventBus.food_eaten.emit(&"algae", 1, 3)
	await _frames(2)
	check(Tutorial.STEPS[tut.step][0] == &"home", "zjedzenie konczy krok jedzenia")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	await _frames(2)
	check(Tutorial.STEPS[tut.step][0] == &"sleep", "o zmierzchu najpierw sen")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	EventBus.patch_planted.emit(1, Vector2.ZERO)
	check(Tutorial.is_done(&"seed") and Tutorial.is_done(&"plant"), "posadzenie konczy oba kroki grzadki")
	EventBus.tun_awakened.emit(1)
	await _frames(2)
	check(tut.note == &"tun1" and tut.text().contains("Water"), "po przebudzeniu mowi, dlaczego sie obudzil")
	Settings.tutorial = false
	await _frames(2)
	check(not tut.visible, "w opcjach da sie go wylaczyc")
	Settings.tutorial = true
	Tutorial.restart()
	check(not Tutorial.is_done(&"walk"), "i zaczac od nowa")

	print("[Wielka Susza]")
	GameState.rains = GameState.great_drought_at
	WeatherManager.begin_day()
	await _frames(3)
	check(hud._season_label.text.contains("1/%d" % Tuning.world.great_drought_length), "licznik mowi, ktory to dzien suszy: %s" % hud._season_label.text)
	check(WeatherManager.get_phase_label() == "DRY DAY", "za dnia nie pisze, ze jest wilgotno")
	check(w.dryness_floor == Tuning.world.drought_day_dryness, "dzien suszy jest jasny")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	check(w.dryness_floor == Tuning.world.drought_dryness, "zmierzch suszy ciemny")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	var card := hud.find_child("YearCard", true, false) as YearCard
	card.show_result({"season": 1, "beds_before": 0, "beds_after": 0, "survivors": 0, "lost": 0, "colony_before": 0, "residents_fed": 0, "residents": 0,
		"player_fed": true, "instar": 1, "score": 0, "hint": "Your water held. Dig deeper next"})
	check(get_tree().paused, "karta roku zatrzymuje czas")
	card._t = 2.0
	var circle := InputEventJoypadButton.new()
	circle.button_index = JOY_BUTTON_B
	circle.pressed = true
	Input.parse_input_event(circle)
	await _frames(3)
	check(not card.visible and not get_tree().paused, "karte zamyka kazdy przycisk, takze kolko")

	print("[sadzonka]")
	GameState.seedling = {"wild": true}
	await _frames(2)
	check(Tutorial.STEPS[tut._current()][0] == &"plant", "z sadzonka w pyszczku samouczek uczy sadzenia")
	var g := p.plant_ghost
	var good := false
	var lines := {}
	for dx in range(-160, 161, 10):
		p.global_position = Vector2(GameState.active_shelter_pos.x + dx, w.gen.surface(GameState.active_shelter_pos.x + dx) - 3.0)
		p.velocity = Vector2.ZERO
		p.hydration = p.max_hydration
		for i in 16:
			await get_tree().physics_frame
		await _frames(1)
		g._look()
		lines[g.line] = true
		if g.ok and not good:
			good = true
			var spot := p.plant_spot()
			check(g.line.contains("plant") and _hud(w)._raw_prompt == g.line, "podpowiedz mowi, ze tu mozna sadzic: %s" % g.line)
			p.try_interact()
			var beds := get_tree().get_nodes_in_group(&"patches").filter(func(n: Node) -> bool: return (n as AlgaePatch).planted and (n as AlgaePatch).global_position.distance_to(spot) < 2.0)
			check(beds.size() == 1 and GameState.seedling.is_empty(), "grzadka staje dokladnie tam, gdzie pokazala strzalka")
			g._look()
			check(not g.ok and g.line == "", "po posadzeniu strzalka znika")
			GameState.seedling = {"wild": true}
	check(good and not lines.has(""), "w kazdym miejscu gra mowi, czy da sie sadzic albo dlaczego nie: %s" % [lines.keys()])
	GameState.seedling = {}

	print("[obudzony idzie do domu]")
	var res := get_tree().get_first_node_in_group(&"residents") as Residents
	for n in get_tree().get_nodes_in_group(&"tuns"):
		var tun := n as Tun
		if tun.id != 2:
			continue
		tun.awaken()
		check(res.trip_of(2) != null and res.trip_of(2).pos.distance_to(tun.global_position) < 8.0, "rusza z miejsca, w ktorym spal")
		var last := res.trip_of(2).pos
		var jump := 0.0
		for i in 60 * 90:
			var trip := res.trip_of(2)
			if trip == null:
				break
			jump = maxf(jump, trip.pos.distance_to(last))
			last = trip.pos
			trip.step(1.0 / 30.0)
			if i % 40 == 0:
				await get_tree().process_frame
		check(res.trip_of(2) == null and jump < 4.0 and last.distance_to(GameState.active_shelter_pos) < 60.0, "dochodzi pod dom bez przeskokow (najwiekszy krok %.1f px)" % jump)

	print("[slizg]")
	p.slide.riding = true
	p.rig._glide = 0.0
	var phase := p.rig._phase
	p.rig.set_anim_state(&"crawl_right")
	for i in 30:
		p.slide.riding = true
		p.rig._speed = 46.0
		p.rig._process(1.0 / 60.0)
		if i == 12:
			phase = p.rig._phase
	check(p.rig._glide == 1.0 and p.rig._phase == phase and p.rig._legs.all(func(l) -> bool: return l.swing < 0.0), "z pradem jedzie na stojaco, nogi nie biegna")
	p.slide.stop()

	print("[przewrot z sufitu]")
	# osobna pusta scena: doczytywany teren swiata wypychal postac spod sztucznego sufitu
	w.queue_free()
	await _frames(3)
	WaterSim.detach()
	p = (load("res://src/player/Player.tscn") as PackedScene).instantiate() as Player
	p.position = Vector2(9100, -24)
	add_child(p)
	for r: Rect2 in [Rect2(9000, 0, 200, 40), Rect2(9000, -80, 200, 46)]:
		var b := StaticBody2D.new()
		var c := CollisionShape2D.new()
		c.shape = RectangleShape2D.new()
		(c.shape as RectangleShape2D).size = r.size
		b.position = r.get_center()
		b.add_child(c)
		add_child(b)
	for i in 10:
		await get_tree().physics_frame
	for way: float in [-1.0, 1.0]:
		p.global_position = Vector2(9100, -24)
		p.velocity = Vector2.ZERO
		p.reset_physics_interpolation()
		p.state_machine.transition_to(&"Crawl")
		p.start_cling(Vector2.DOWN, 0.0)
		p._raw_slope_tilt = PI - 0.05
		p.rig.snap_to_player()
		for i in 30:
			p.hydration = p.max_hydration
			await get_tree().physics_frame
		p.rig.set_face(way)
		for i in 40:
			await get_tree().physics_frame
		var clung := p.is_wall_climbing and absf(p._raw_slope_tilt) > 2.5
		var looked := p.rig.heading() * cos(p._raw_slope_tilt)
		Input.action_press(&"move_down")
		var swings := 0
		var last := p._raw_slope_tilt
		var dir := 0.0
		var ticks := 0
		for i in 90:
			await get_tree().physics_frame
			var d := angle_difference(last, p._raw_slope_tilt)
			last = p._raw_slope_tilt
			if absf(d) > 0.02:
				ticks += 1
				if dir != 0.0 and signf(d) != dir and absf(p._raw_slope_tilt) > 0.4:
					swings += 1
				dir = signf(d)
		Input.action_release(&"move_down")
		if not (clung and p.is_on_floor()):
			print("    chwyt=%s ziemia=%s stan=%s y=%.1f pochylenie=%.2f" % [clung, p.is_on_floor(), p.state_machine.get_state_name(), p.global_position.y, p._raw_slope_tilt])
		check(clung and p.is_on_floor() and absf(p._raw_slope_tilt) < 0.2, "spada z sufitu na nogi")
		check(swings == 0 and ticks <= int(Tuning.feel.flip_time_max * 60.0) + 8, "jeden obrot bez kiwania, %d taktow, zmian kierunku %d" % [ticks, swings])
		check(p.rig.heading() == signf(looked), "dalej patrzy tam, dokad szedl")

	print("VerifyGuide: %s" % ("OK" if _fails == 0 else "%d bledow" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)


func _hud(w: Node) -> Node:
	return w.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n.has_method("_render_prompt"))[0]
