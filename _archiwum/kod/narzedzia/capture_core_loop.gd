extends Node
## Dev: zrzuty petli (brzuch, HUD, menu norki, linienie, kolonia).
## xvfb-run godot --path . --rendering-driver opengl3 res://tools/dev/CaptureCoreLoop.tscn -- <out_dir>

func _ready() -> void:
	call_deferred("_run")


func _shot(dir: String, name: String) -> void:
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [dir, name])
	print("saved ", name)


func _wait(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _run() -> void:
	var dir := "user://core_shots"
	if OS.get_cmdline_user_args().size() > 0:
		dir = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(dir)
	InfiniteMoss.pending_seed = 12345
	WeatherManager.auto_cycle = false
	var w: Node = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	await _wait(60)
	var player := w.get_node("Gameplay/Player") as Player
	GameState.eat(&"algae")
	GameState.eat(&"gold_pollen")
	GameState.eat(&"diatom")
	player.global_position += Vector2(70, -10)
	await _wait(60)
	_shot(dir, "01_full_belly")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	WeatherManager.phase_timer = 12.0
	await _wait(40)
	_shot(dir, "02_drying_window")
	player.global_position = GameState.active_shelter_pos + Vector2(0, -6)
	await _wait(45)
	_shot(dir, "03_deposit")
	GameState.pantry[&"algae"] = 4
	EventBus.burrow_menu_requested.emit()
	await _wait(10)
	_shot(dir, "04_burrow_menu")
	var menu: BurrowMenu = null
	for ch in w.get_node("HUD").get_children():
		if ch is BurrowMenu:
			menu = ch
	menu._sel = 0
	menu._try_molt()
	await _wait(28)
	_shot(dir, "05_molt_flash")
	await _wait(60)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	WeatherManager.start_timelapse(0, 0.05, 0)
	await _wait(30)
	player.global_position = GameState.active_shelter_pos + Vector2(60, -30)
	await _wait(90)
	_shot(dir, "06_colony")
	GameState.traits[&"glow"] = 1
	player._apply_traits()
	var ev := InputEventAction.new()
	ev.action = &"sense"
	ev.pressed = true
	player._unhandled_input(ev)
	await _wait(40)
	_shot(dir, "07_glow_ping")
	get_tree().quit()
