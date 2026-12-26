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
	SaveGame.path = "user://test_menu_save.dat"
	SaveGame.delete()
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
	_assert(b.size() == 6 and b[0].has_focus(), "Pause has 6 buttons, first one focused")
	b[4].grab_focus()
	b[4].pressed.emit()
	_assert(b[4].text == "Lose this moss?" and get_tree().paused, "Ending a run asks first")
	b[0].grab_focus()
	_assert(b[4].text == "New moss", "Moving away cancels the question")
	b[1].pressed.emit()
	await get_tree().process_frame
	_assert(menu.page == &"options" and not hud.visible, "Options open from the pause and cover the HUD")
	_assert(menu.find_children("*", "HSlider", true, false).size() == 4, "Four volume sliders")
	await _press(&"ui_cancel")
	_assert(menu.page == &"pause", "Back from options returns to the pause")
	_buttons(menu)[3].pressed.emit()
	await get_tree().process_frame
	_assert(menu.page == &"together" and Coop.mode == Coop.Mode.SOLO, "Two players opens its own page")
	await _press(&"ui_cancel")
	_assert(menu.page == &"pause", "Back from two players returns to the pause")
	menu.open(&"title")
	_assert(not hud.visible, "Title hides the HUD")
	menu.close()
	_assert(hud.visible and not get_tree().paused, "Play shows the HUD and starts the world")

	EventBus.burrow_menu_requested.emit()
	await _press(&"pause")
	_assert(menu.page == &"", "Escape in the burrow does not open the pause on top")

	var burrow_menu: BurrowMenu = hud.get("_burrow_menu")
	var sel: int = burrow_menu._sel
	# drgajaca galka to jeden krok, nie kilka
	for v: float in [0.7, 0.9, 0.75, 1.0, 0.8]:
		await _stick_to(v)
	_assert(posmod(burrow_menu._sel - sel, GameState.TRAIT_ORDER.size()) == 1, "Stick pushed once moves one row")
	await _stick_to(0.0)
	await _stick_to(-0.9)
	_assert(burrow_menu._sel == sel, "Stick back and up moves one row up")
	await _stick_to(0.0)
	var instar := GameState.instar
	await _pad(JOY_BUTTON_B)
	_assert(not burrow_menu.is_open and GameState.instar == instar and not get_tree().paused, "Pad B leaves the burrow without molting")

	await _pad(JOY_BUTTON_START)
	await _stick_to(0.8)
	await _stick_to(0.95)
	await _stick_to(0.0)
	_assert(_buttons(menu)[1].has_focus(), "Stick moves the pause menu by one button")
	await _pad(JOY_BUTTON_A)
	_assert(menu.page == &"options", "Pad A presses the focused button")
	await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	_assert(menu._tabs[1].has_focus() and menu._tab == 1, "RB switches the options tab")
	await _pad(JOY_BUTTON_B)
	_assert(menu.page == &"pause", "Pad B goes back")
	await _pad(JOY_BUTTON_START)
	_assert(menu.page == &"", "Start closes the pause")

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
	await _rebinding(menu)
	await _game_options(menu)
	await _interruptions(menu)
	w.free()
	await _title_start()
	await _slots_and_broken()
	print("verify_menu: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _codes(action: StringName) -> Array:
	return InputMap.action_get_events(action).map(func(e: InputEvent) -> String: return e.as_text())


## Sam pad: opcje, wiersz akcji, A, nowy przycisk.
func _rebinding(menu: GameMenu) -> void:
	InputPrompts.set_override_mode(InputPrompts.OverrideMode.PLAYSTATION, false)
	var interact := _codes(&"interact")
	var curl := _codes(&"curl")
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_assert(menu.page == &"options" and menu._tab == 1, "Pad alone opens the controls tab")
	var reached := false
	for i in 8:
		if menu._bind_rows[&"interact"].has_focus():
			reached = true
			break
		await _pad(JOY_BUTTON_DPAD_DOWN)
	_assert(reached, "D-pad walks down to the action rows")
	await _pad(JOY_BUTTON_A)
	_assert(menu._listening == &"interact", "A starts waiting for a new button")
	await _pad(JOY_BUTTON_START)
	_assert(menu._listening == &"" and menu.page == &"options" and _codes(&"interact") == interact, "Start cancels, nothing changes")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_Y)
	_assert(menu._listening == &"" and InputPrompts.button_name(&"interact") == "Triangle", "Interact moves to Triangle")
	_assert(InputPrompts.button_name(&"sense") == "Cross", "The action that had it gets the old button")
	_assert(menu._bind_rows[&"interact"].has_focus(), "Focus stays on the changed row")
	_assert(not KeyBindings.is_default(&"interact", true) and KeyBindings.is_default(&"interact", false), "Keyboard binding is untouched")
	var saved := KeyBindings.serialize()
	var cfg := ConfigFile.new()
	_assert(cfg.load(Settings.PATH) == OK and cfg.get_value("input", "binds", {}) == saved, "Binding is written to settings.cfg")
	KeyBindings.reset()
	_assert(_codes(&"interact") == interact and _codes(&"curl") == curl, "Reset restores the defaults")
	KeyBindings.deserialize(saved)
	_assert(InputPrompts.button_name(&"interact") == "Triangle", "Saved binding is applied on the next start")

	KeyBindings.reset()
	InputPrompts.set_override_mode(InputPrompts.OverrideMode.KEYBOARD, false)
	var move_pad := InputMap.action_get_events(&"move_left").size()
	var e := InputEventKey.new()
	e.physical_keycode = KEY_J
	e.pressed = true
	KeyBindings.rebind(&"move_left", KeyBindings.capture(e, false), false)
	_assert(InputPrompts.button_name(&"interact") == "E" and KeyBindings.label(&"move_left", false, 0) == "J", "Keyboard movement can be rebound")
	_assert(InputMap.action_get_events(&"move_left").size() == move_pad - 1, "Stick and D-pad stay on movement")
	e.physical_keycode = KEY_ESCAPE
	_assert(KeyBindings.capture(e, false) == null, "Escape cannot be taken")
	e.physical_keycode = KEY_F1
	_assert(KeyBindings.capture(e, false) == null, "Debug keys cannot be taken")
	e.physical_keycode = KEY_R
	_assert(KeyBindings.capture(e, false) != null, "R is an ordinary key: it no longer wipes the run")
	var b := InputEventJoypadButton.new()
	b.pressed = true
	for reserved: JoyButton in [JOY_BUTTON_START, JOY_BUTTON_GUIDE, JOY_BUTTON_DPAD_UP]:
		b.button_index = reserved
		_assert(KeyBindings.capture(b, true) == null, "Pad button %d is reserved" % reserved)
	KeyBindings.reset()
	Settings.save()
	menu.close()
	InputPrompts.set_override_mode(InputPrompts.OverrideMode.AUTO, false)


func _game_options(menu: GameMenu) -> void:
	Settings.set_difficulty(1)
	await _pad(JOY_BUTTON_START)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	for i in 3 - menu._tab:
		await _pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	_assert(menu._tab == 3 and Settings.difficulty == 2, "Pad switches difficulty to Harsh")
	await _pad(JOY_BUTTON_A)
	_assert(Settings.difficulty == 0, "And round to Calm")
	Settings.set_difficulty(1)
	Settings.save()
	menu.close()


func _interruptions(menu: GameMenu) -> void:
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert(menu.page == &"pause" and get_tree().paused, "Losing focus pauses the game")
	menu.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_assert(menu.page == &"pause", "A second focus loss changes nothing")
	menu.close()
	InputPrompts.set_device_type(InputPrompts.DeviceType.PLAYSTATION)
	Input.joy_connection_changed.emit(0, false)
	await get_tree().process_frame
	_assert(menu.page == &"pause" and get_tree().paused, "Unplugging the pad pauses the game")
	_assert(InputPrompts.current_device == InputPrompts.DeviceType.KEYBOARD, "Prompts switch back to the keyboard")
	menu.close()


func _title_world() -> GameMenu:
	for i in 70:
		await get_tree().physics_frame
	return get_tree().current_scene.get_node("HUD/GameMenu") as GameMenu


func _slots_and_broken() -> void:
	SaveGame.dir = "user://test_menu_slots"
	DirAccess.make_dir_recursive_absolute(SaveGame.dir)
	for n in range(1, 4):
		for suffix: String in ["", ".bak", ".broken"]:
			DirAccess.remove_absolute(SaveGame.slot_path(n) + suffix)
	Settings.set_save_slot(1)
	var f := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	GameMenu.show_title = false  # nawet restart bez tytulu musi powiedziec o zapisie
	InfiniteMoss.pending_seed = 7
	get_tree().change_scene_to_file("res://src/world/InfiniteMoss.tscn")
	var menu := await _title_world()
	var texts := _buttons(menu).map(func(b: Button) -> String: return b.text)
	_assert(menu.page == &"title" and not texts.has("Play") and not texts.has("Continue"), "A damaged save never just starts a new moss (%s)" % str(texts))
	_assert(menu.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text.contains("damaged")), "The title says the save is damaged")
	(get_tree().current_scene as InfiniteMoss).save_now()
	_assert(FileAccess.get_file_as_string(SaveGame.path) == "broken", "Closing the game keeps the damaged file")

	_buttons(menu)[texts.find("Slots")].pressed.emit()
	await get_tree().process_frame
	var slots := _buttons(menu)
	_assert(menu.page == &"slots" and slots.size() == 4 and slots[0].text == "> 1: damaged" and slots[1].text == "2: empty", "Slot list shows what is in each")
	await _pad(JOY_BUTTON_DPAD_DOWN)
	await _pad(JOY_BUTTON_A)
	menu = await _title_world()
	texts = _buttons(menu).map(func(b: Button) -> String: return b.text)
	_assert(SaveGame.slot == 2 and Settings.save_slot == 2 and texts.has("Play") and menu.page == &"title", "Pad picks slot 2, it starts on the title")
	_assert(FileAccess.get_file_as_string(SaveGame.slot_path(1)) == "broken", "Switching slots leaves slot 1 alone")


func _key(k: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = k
		e.keycode = k
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await get_tree().process_frame


func _pad(button: JoyButton) -> void:
	for down in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = button
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await get_tree().process_frame


func _stick_to(v: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.axis = JOY_AXIS_LEFT_Y
	e.axis_value = v
	Input.parse_input_event(e)
	for i in 3:
		await get_tree().process_frame


func _click(at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.global_position = at
	Input.parse_input_event(m)
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)
		for i in 3:
			await get_tree().process_frame


## Prawdziwy start gry: tytul nad swiatem, "Play" klawiszem i mysza, zaraz po starcie i po chwili.
func _title_start() -> void:
	Engine.max_fps = 60  # jak w grze: swiat pod tytulem dziala jeszcze ~0,75 s i niesporczak zdazy dotknac norki
	get_tree().current_scene = null  # test przezywa zmiane sceny
	for wait: int in [10, 60]:
		for how: String in ["E", "Enter", "Space", "mouse"]:
			GameMenu.show_title = true
			InfiniteMoss.pending_seed = 7
			SaveGame.delete()
			get_tree().change_scene_to_file("res://src/world/InfiniteMoss.tscn")
			for i in wait:
				await get_tree().physics_frame
			var w := get_tree().current_scene as InfiniteMoss
			var menu := w.get_node("HUD/GameMenu") as GameMenu
			var b := _buttons(menu)
			if how == "E" and wait == 10:
				_assert(menu.page == &"title" and not w.player.brush.enabled, "Game starts on the title, brush is off")
				_assert(b[0].get_global_rect().end.y <= b[1].get_global_rect().position.y, "Title buttons do not overlap")
			match how:
				"E": await _key(KEY_E)
				"Enter": await _key(KEY_ENTER)
				"Space": await _key(KEY_SPACE)
				"mouse": await _click(b[0].get_global_rect().get_center())
			for i in 20:
				await get_tree().process_frame
			var burrow: BurrowMenu = w.get_node("HUD").get("_burrow_menu")
			_assert(menu.page == &"" and not menu.visible and not burrow.is_open and not get_tree().paused \
				and w.get_node("HUD").visible and w.player.brush.enabled and w.player.state_machine.get_state_name() == &"Crawl",
				"Play with %s after %d frames goes straight into the game" % [how, wait])
