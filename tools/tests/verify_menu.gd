extends Node
## Menu: tytul, pauza, opcje, ustawienia. godot --headless --path . res://tools/tests/VerifyMenu.tscn

var _failed := 0
var _passed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	_run.call_deferred()


func _press(action: StringName) -> void:
	for down in [true, false]:
		var e := InputEventAction.new()
		e.action = action
		e.pressed = down
		Input.parse_input_event(e)
		await get_tree().process_frame
		await get_tree().process_frame


func _buttons(menu: GameMenu) -> Array[Button]:
	var out: Array[Button] = []
	for n in menu.find_children("*", "Button", true, false):
		if not n.is_queued_for_deletion() and not n.get_parent().is_queued_for_deletion():
			out.append(n)
	return out


func _run() -> void:
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = 7
	var w: InfiniteMoss = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	for i in 5:
		await get_tree().process_frame
	var hud := w.get_node("HUD") as CanvasLayer
	var menu := w.get_node("HUD/GameMenu") as GameMenu
	_assert(menu.page == &"" and not get_tree().paused, "World inside another scene starts without the title")

	await _press(&"pause")
	_assert(menu.page == &"pause" and get_tree().paused, "Pause opens and stops the world")
	var phase := WeatherManager.phase_timer
	WeatherManager.auto_cycle = true
	for i in 10:
		await get_tree().process_frame
	WeatherManager.auto_cycle = false
	_assert(is_equal_approx(phase, WeatherManager.phase_timer), "Weather clock stands still in the menu (M8-E4)")
	await _press(&"pause")
	_assert(menu.page == &"" and not get_tree().paused and hud.visible, "Pause closes the menu again")

	await _press(&"pause")
	var b := _buttons(menu)
	_assert(b.size() == 4 and b[0].has_focus(), "Pause has 4 buttons, first one focused")
	b[2].grab_focus()
	b[2].pressed.emit()
	_assert(b[2].text == "Lose this moss?" and get_tree().paused, "Ending a run asks first")
	b[0].grab_focus()
	_assert(b[2].text == "New moss", "Moving away cancels the question")
	b[1].pressed.emit()
	await get_tree().process_frame
	_assert(menu.page == &"options" and hud.visible, "Options open from the pause")
	_assert(menu.find_children("*", "HSlider", true, false).size() == 3, "Three volume sliders")
	await _press(&"ui_cancel")
	_assert(menu.page == &"pause", "Back from options returns to the pause")
	menu.open(&"title")
	_assert(not hud.visible, "Title hides the HUD")
	menu.close()
	_assert(hud.visible and not get_tree().paused, "Play shows the HUD and starts the world")

	EventBus.burrow_menu_requested.emit()
	await _press(&"pause")
	_assert(menu.page == &"", "Escape in the burrow does not open the pause on top")

	var before: float = Settings.volumes[&"Effects"]
	var bus := AudioServer.get_bus_index(&"Effects")
	_assert(bus > 0 and AudioServer.get_bus_index(&"Ambience") > 0, "Effects and Ambience buses exist")
	Settings.set_volume(&"Effects", 0.5)
	_assert(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.1, "Slider value reaches the bus")
	Settings.set_volume(&"Effects", 0.0)
	_assert(AudioServer.is_bus_mute(bus), "Zero mutes the bus")
	Settings.set_volume(&"Effects", before)
	var stray := 0
	for p in w.find_children("*", "AudioStreamPlayer", true, false):
		if (p as AudioStreamPlayer).bus == &"Master":
			stray += 1
	_assert(stray == 0, "Every sound in the world belongs to a slider")

	for cap in range(3, 8):
		GameState.traits[&"belly"] = cap - 3
		EventBus.inventory_updated.emit(GameState.inventory)
		var inv := hud.get_node("InventoryPanel") as NinePatchRect
		_assert(inv.size.x == inv.texture.get_width() and inv.size.x == 9 + 11 * cap, "Belly twig fits %d slots" % cap)
	GameState.traits.clear()
	print("verify_menu: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
