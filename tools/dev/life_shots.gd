extends Node
## Zycie w norce, czesc, ktorej gracz dlugo nie widzi: zmierzch, sen, obca norka, wylinka klatka po klatce, jaja, mlode.
##   godot --fixed-fps 60 --path . res://tools/dev/LifeShots.tscn -- <prefiks> [seed] [co,co]

var _prefix := ""
var _w: InfiniteMoss
var p: Player


func _ready() -> void:
	_run.call_deferred()


func _wait(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _snap(n: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_prefix, n])


## Stany czytaja klawisz ze zdarzenia, wiec samo action_press nie wystarcza.
func _hold(a: StringName, on: bool) -> void:
	var e := InputEventAction.new()
	e.action = a
	e.pressed = on
	Input.parse_input_event(e)


func _go(at: Vector2) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.hydration = p.max_hydration
	p.reset_physics_interpolation()
	p.smooth_camera.sync_to_target()
	await _wait(40)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	_prefix = a[0]
	var what := a[2].split(",") if a.size() > 2 else PackedStringArray(["dusk", "strange", "molt", "colony"])
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = int(a[1]) if a.size() > 1 else 7
	GameState.reset_run()
	_w = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(_w)
	p = _w.player
	for t: StringName in [&"food", &"molt", &"dig", &"map"]:
		GameState.tips[t] = true
	await _wait(150)
	var home := GameState.active_shelter_pos
	if "plant" in what:
		await _planting(home)
	if "trip" in what:
		await _trips()
	if "dusk" in what:
		GameState.pantry[&"algae"] = 6
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
		await _go(home + Vector2(60, -8))
		await _snap("1dusk_far")
		await _go(home + Vector2(0, -4))
		await _wait(200)
		await _snap("2dusk_home")
		_hold(&"curl", true)
		await _wait(50)
		await _snap("3curl")
		await _wait(60)
		_hold(&"curl", false)
		for k in 400:
			await get_tree().process_frame
			var pics := _w.find_children("*", "NightPictures", true, false)[0] as NightPictures
			if pics.visible and pics.progress > 0.8:
				await _snap("4night")
				break
		await _wait(240)
		await _snap("5morning")
	if "mornings" in what:
		# sen w przeddzien Wielkiej Suszy i kazdej jej nocy: jak wyglada ranek i poludnie
		GameState.pantry[&"algae"] = 20
		WeatherManager.auto_cycle = true
		await _go(home + Vector2(0, -4))
		GameState.rains = GameState.great_drought_at - 1
		WeatherManager.begin_day()
		for d in 4:
			WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
			await _wait(30)
			_hold(&"curl", true)
			for i in 240:
				if WeatherManager.is_timelapse_active:
					break
				await get_tree().physics_frame
			_hold(&"curl", false)
			if not WeatherManager.is_timelapse_active:
				print("MORNING nie zasnal, stan ", p.state_machine.get_state_name())
				break
			while WeatherManager.is_timelapse_active:
				await get_tree().process_frame
			for k in 3:
				for i in [90, 130, 130][k]:
					await get_tree().process_frame
				if get_tree().paused:
					_hold(&"interact", true)
					_hold(&"interact", false)
				await _snap("m%d%d" % [d, k])
				print("MORNING d%d.%d phase=%d gd=%s rains=%d/%d dry=%.2f st=%s" % [d, k, WeatherManager.current_phase, WeatherManager.great_drought_active, GameState.rains, GameState.great_drought_at, _w.dryness, p.state_machine.get_state_name()])
	if "season" in what:
		# ostatnia noc Wielkiej Suszy: sen, karta roku i pierwszy ranek nowego roku
		GameState.pantry[&"algae"] = 6
		WeatherManager.auto_cycle = true
		await _go(home + Vector2(0, -4))
		GameState.rains = GameState.great_drought_at + Tuning.world.great_drought_length - 1
		WeatherManager.begin_day()
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
		await _wait(60)
		_hold(&"curl", true)
		await _wait(110)
		_hold(&"curl", false)
		for k in 14:
			var info := "%d %s paused=%s card=%s tl=%s phase=%d dry=%.2f" % [k, p.state_machine.get_state_name(), get_tree().paused, _w.get_node("HUD").find_child("YearCard", true, false).visible,
				WeatherManager.is_timelapse_active, WeatherManager.current_phase, _w.dryness]
			print("SEASON ", info)
			await _snap("s%02d" % k)
			if k == 7:
				_hold(&"interact", true)
				await get_tree().process_frame
				_hold(&"interact", false)
			for i in 60:
				await get_tree().process_frame
	if "drought" in what:
		await _go(home + Vector2(40, -8))
		GameState.rains = GameState.great_drought_at
		WeatherManager.begin_day()
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
		await _wait(200)
		await _snap("9drought")
	if "strange" in what:
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
		for s in get_tree().get_nodes_in_group(&"shelters") + _w.find_children("*", "ShelterSpot", true, false):
			if not (s as ShelterSpot).is_active():
				await _go((s as ShelterSpot).global_position + Vector2(0, -4))
				await _wait(100)
				await _snap("6strange")
				break
	if "molt" in what:
		WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
		await _go(home + Vector2(0, -4))
		p.state_machine.transition_to(&"Molt", {"trait": &"belly", "level": 1})
		var total := (p.state_machine.current_state as MoltState).total_length()
		for i in 8:
			await _wait(int(total * 60.0 / 8.0))
			await _snap("7molt%d" % i)
	if "colony" in what:
		GameState.instar = 3
		GameState.eggs = 2
		EventBus.colony_changed.emit(0, 2)
		await _go(home + Vector2(10, -4))
		await _wait(60)
		await _snap("8eggs")
		GameState.eggs = 0
		GameState.colony = 5
		EventBus.colony_changed.emit(5, 0)
		await _wait(240)
		for c in _w.find_children("*", "BurrowColony", true, false):
			print("COLONY %s mlode: " % (c as Node2D).global_position.round(), (c as BurrowColony)._babies.map(func(b: Dictionary) -> String: return "%s %s" % [(b.node as Node2D).position, (b.node as Node2D).visible]))
		await _go(home + Vector2(70, -10))
		await _snap("9colony")
	get_tree().quit()


## Kepka z licznikiem kesow, sadzonka w pyszczku i cien grzadki: sucho, mokro, za twardo.
func _planting(home: Vector2) -> void:
	var tuft: AlgaePatch = null
	for n in get_tree().get_nodes_in_group(&"patches"):
		var t := n as AlgaePatch
		if not t.planted and t.mass > 1 and (tuft == null or t.global_position.distance_to(home) < tuft.global_position.distance_to(home)):
			tuft = t
	await _go(tuft.global_position + Vector2(-9, -2))
	await _snap("p1tuft")
	while not tuft.is_seedling():
		tuft._bite(p)
	await _wait(10)
	await _snap("p2last")
	tuft.interact(p)
	var ghosts := {}
	for dx in range(-140, 141, 10):
		var x := home.x + dx
		var y := _w.gen.surface(x)
		await _go(Vector2(x, y - 3.0))
		var g := p.plant_ghost
		var kind := "wet" if g.ok and g.wet else "dry" if g.ok else g.line.get_slice(":", 1).strip_edges().get_slice(" ", 0) + g.line.get_slice(" ", 2)
		if kind != "" and not ghosts.has(kind):
			ghosts[kind] = true
			print("plant ", kind, " | ", g.line)
			await _snap("p3_" + kind)


func _trips() -> void:
	for t in get_tree().get_nodes_in_group(&"tuns"):
		var tun := t as Tun
		tun.awaken()
		var res := get_tree().get_first_node_in_group(&"residents") as Residents
		var time := 0.0
		var dug := 0.0
		var k := 0
		while res.trip_of(tun.id) != null and time < 240.0:
			var trip := res.trip_of(tun.id)
			dug += float(trip.digging) / 60.0
			if fmod(time, 6.0) < 1.0 / 60.0 and k < 4 and DisplayServer.get_name() != "headless":
				await _go(trip.pos + Vector2(0, 5))
				p.velocity = Vector2.ZERO
				time += 40.0 / 60.0
				await _snap("t%d_%d" % [tun.id, k])
				k += 1
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			time += 1.0 / 60.0
		print("trip %d: %.0f px, %.0f s, przez teren %.1f s" % [tun.id, tun.global_position.distance_to(GameState.active_shelter_pos), time, dug])
