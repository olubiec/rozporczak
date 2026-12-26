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
