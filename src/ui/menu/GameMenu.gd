class_name GameMenu
extends CanvasLayer
## Ekran tytulowy, sloty zapisu, pauza i opcje. Zyje w HUD, zatrzymuje swiat, gdy jest otwarty.
## Tytul pokazuje sie nad prawdziwym swiatem, raz po starcie gry (nie po F5/F6 ani w testach).
## Sterowanie: strzalki / WSAD / krzyzak / lewa galka, zatwierdz [E]/[Enter]/A, wstecz [Q]/[Esc]/B, zakladki LB/RB.
## Utrata fokusu i odlaczenie pada w trakcie gry otwieraja pauze.

const KIT := "res://assets/sprites/ui/kit/"
const ATLAS := "res://assets/sprites/player/tardigrade_sheet.png"
const GOLD := Color("ffd77a")
const DIM := Color("a58a68")
const PAD := 8.0  # zapas plotna w teksturach okien (build_ui_kit.py: P)
const SLATS := 5
const SETTLE_FRAMES := 45
## Klawisze menu dokladane do akcji ui_*: [klawisz, przycisk pada]
const EXTRA_KEYS := {&"ui_up": KEY_W, &"ui_down": KEY_S, &"ui_left": KEY_A, &"ui_right": KEY_D, &"ui_accept": KEY_E, &"ui_cancel": KEY_Q}
## Godot nie daje ui_accept ani ui_cancel zadnego przycisku pada.
const EXTRA_BUTTONS := {&"ui_accept": JOY_BUTTON_A, &"ui_cancel": JOY_BUTTON_B}
const PROMPT_MODES: Array[String] = ["Auto", "PlayStation", "Xbox", "Keyboard"]
const DIFFICULTY := [["Calm", "You dry out slower.\nNights cost no food."],
	["Normal", "The moss as it is meant to be."],
	["Harsh", "You dry out faster.\nThe pantry holds less."]]
const ROMAN: Array[String] = ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII"]

static var show_title := true

var page: StringName = &""
var _root: Control
var _tab := 0
var _tab_body: VBoxContainer
var _back_to: StringName = &""
var _tabs: Array[Button] = []
var _stick := StickStepper.new()
## Przypisywanie: akcja, na ktora czeka menu ("" = nie czeka).
var _listening: StringName = &""
var _listen_pad := false
var _bind_rows := {}  # akcja -> Button
var _back_hint: Label
var _lan_games: Control
var _lan_note: Label
var _bind_list: VBoxContainer


func _ready() -> void:
	layer = 95
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: StringName in EXTRA_KEYS:
		var e := InputEventKey.new()
		e.physical_keycode = EXTRA_KEYS[a]
		if not InputMap.action_has_event(a, e):
			InputMap.action_add_event(a, e)
	for a: StringName in EXTRA_BUTTONS:
		var j := InputEventJoypadButton.new()
		j.button_index = EXTRA_BUTTONS[a]
		j.device = -1
		if not InputMap.action_has_event(a, j):
			InputMap.action_add_event(a, j)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	EventBus.input_device_changed.connect(_on_device_changed)
	Coop.lan.found_changed.connect(_fill_lan)
	Coop.lan.failed.connect(_on_lan_failed)
	# nieczytelny zapis zawsze pokazuje tytul z komunikatem, nigdy ciche "New moss"
	if (show_title or _save_unreadable()) and _world() == get_tree().current_scene:
		show_title = false
		open(&"title", false)
		# swiat dostaje chwile na swiatlo, wode i kamere, zanim stanie pod tytulem
		for i in SETTLE_FRAMES:
			await get_tree().process_frame
		if page != &"":
			Coop.set_paused(true)


func _world() -> Node:
	return get_parent().get_parent()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_auto_pause()


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if not connected:
		_stop_listening()
		_auto_pause()


## Pauza, gdy gracz nagle nie moze grac. Inne ekrany (norka, mapa) same juz stoja.
func _auto_pause() -> void:
	if not is_inside_tree() or page != &"" or Coop.is_paused():
		return
	var world := _world() as InfiniteMoss
	if world != null:
		world.save_now()  # przegladarka nie daje znac o zamknieciu karty
	open(&"pause")


func _on_device_changed(_device: int) -> void:
	if page != &"options" or _listening != &"":
		return
	if is_instance_valid(_back_hint):
		_back_hint.text = _back_text()
	if is_instance_valid(_bind_list):
		_fill_binds()


func _back_text() -> String:
	return Loc.t("[%s] back") % InputPrompts.button_name(&"back")


## Galke obslugujemy sami (przed GUI), zeby jedno wychylenie bylo jednym krokiem.
func _input(e: InputEvent) -> void:
	if page == &"":
		return
	if _listening != &"":
		_take_binding(e)
		return
	var pad := e as InputEventJoypadButton
	if _stick.take(e):
		get_viewport().set_input_as_handled()
	elif page == &"options" and pad != null and pad.pressed and (pad.button_index == JOY_BUTTON_LEFT_SHOULDER or pad.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		var d := -1 if pad.button_index == JOY_BUTTON_LEFT_SHOULDER else 1
		_tabs[posmod(_tab + d, _tabs.size())].grab_focus()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if page == &"" or _listening != &"":
		return
	var s := _stick.step(delta)
	if s == Vector2i.ZERO:
		return
	var action: StringName = &"ui_up" if s.y < 0 else &"ui_down" if s.y > 0 else &"ui_left" if s.x < 0 else &"ui_right"
	for pressed in [true, false]:
		var ev := InputEventAction.new()
		ev.action = action
		ev.pressed = pressed
		Input.parse_input_event(ev)


func _unhandled_input(e: InputEvent) -> void:
	if page == &"":
		if e.is_action_pressed(&"pause") and not Coop.is_paused():
			open(&"pause")
			get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed(&"ui_cancel") or e.is_action_pressed(&"pause"):
		back()
	# pod tytulem swiat chwile jeszcze dziala: [E] na "Play" nie moze przy okazji otworzyc norki
	get_viewport().set_input_as_handled()


func back() -> void:
	if page == &"options" or page == &"slots" or page == &"pause":
		Sfx.play(&"ui_back")
		Sfx.mute_for(&"ui_click", 0.1)
	match page:
		&"options":
			Settings.save()
			open(_back_to)
		&"pause":
			close()
		&"herbarium":
			open(_back_to)
			_root.find_children("*", "Button", true, false)[2].grab_focus()
		&"guide":
			open(_back_to)
			for b: Button in _root.find_children("*", "Button", true, false):
				if b.text == "Guide":
					b.grab_focus()
		&"slots":
			open(&"title")
		&"together":
			open(&"pause")
		&"lan":
			Coop.lan.look(false)
			open(&"together")


func open(p: StringName, freeze := true) -> void:
	var fresh := page == &""
	page = p
	visible = true
	_stick = StickStepper.new()
	_listening = &""
	_bind_rows.clear()
	if freeze:
		Coop.set_paused(true)
	_show_hud(p == &"pause")  # inne okna sa szerokie: HUD przebijalby spod nich
	if _root != null:
		_root.queue_free()
	_root = Control.new()
	_root.theme = load("res://assets/ui/moss_theme.tres")
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.025, 0.04, 0.42 if p == &"title" else 0.6 if p != &"slots" else 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	call("_build_" + p)
	Sfx.play(&"menu_open" if fresh else &"ui_click", Juice.tone.bind(0.8, -14.0), 0.1)
	Sfx.mute_for(&"ui_move", 0.1) # sam fokus przy otwarciu nie stuka
	MusicDirector.set_title(p == &"title" or p == &"slots" or _back_to == &"title")


func close() -> void:
	if page != &"":
		Sfx.play(&"menu_close")
	MusicDirector.set_title(false)
	page = &""
	_back_to = &""
	visible = false
	_show_hud(true)
	Coop.set_paused(false)
	if _root != null:
		_root.queue_free()
		_root = null


func _show_hud(on: bool) -> void:
	get_parent().visible = on
	# pedzel czyta mysz wprost, wiec klik w "Play" kopalby pod tytulem
	var player := _world().get_node_or_null("Gameplay/Player") as Player
	if player != null and player.brush != null:
		player.brush.enabled = on


# ------------------------------------------------------------------ ekrany

func _save_unreadable() -> bool:
	var st := SaveGame.status()
	return st == SaveGame.Status.BROKEN or st == SaveGame.Status.NEWER


func _build_title() -> void:
	_back_to = &""
	var logo := _pic("logo", Vector2(34, 6))
	var beam := _pic("title_beam", Vector2(0, 50))
	_root.move_child(logo, beam.get_index())
	_root.add_child(_bear(Vector2(270, 53)))
	var items := []
	if _save_unreadable():
		var why := "is damaged" if SaveGame.status() == SaveGame.Status.BROKEN else "is from a newer game version"
		var warn := _label(_root, Loc.t("Save in slot %d %s. It was not touched.") % [SaveGame.slot, Loc.t(why)],
			Rect2(10, 77, 300, 10), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
		warn.z_index = 1 # nad nitkami, na ktorych wisza drzazgi
		if SaveGame.has_backup():
			items.append(["Restore backup", _restore_backup])
		items.append(["Slots", open.bind(&"slots")])
		items.append(["New moss", _new_run.bind(true)])
	else:
		var saved := SaveGame.exists()
		items.append(["Continue" if saved else "Play", close])
		if saved:
			items.append(["New moss", _new_run.bind(true)])
		items.append(["Slots", open.bind(&"slots")])
	items.append(["Options", _open_options])
	items.append(["Guide", _open_guide])
	if not OS.has_feature("web"):
		items.append(["Quit", func() -> void: get_tree().quit()])
	_slats(items, 87.0, 15.0)


func _build_slots() -> void:
	_label(_root, "SLOTS", Rect2(10, 34, 300, 10), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var items := []
	for n in range(1, SaveGame.SLOTS + 1):
		items.append([slot_text(n), _choose_slot.bind(n)])
	items.append(["Back", back])
	_slats(items, 58.0, 24.0, false)
	_root.find_children("*", "Button", true, false)[SaveGame.slot - 1].grab_focus()
	_label(_root, Loc.t("> current slot     [%s] back") % InputPrompts.button_name(&"back"), Rect2(10, 160, 300, 10), DIM, HORIZONTAL_ALIGNMENT_CENTER)


func slot_text(n: int) -> String:
	var i := SaveGame.info(n)
	var what := "empty"
	match i.status:
		SaveGame.Status.OK:
			what = Loc.t("stage %s, day %d") % [ROMAN[clampi(i.instar, 0, ROMAN.size() - 1)], i.days + 1]
		SaveGame.Status.BROKEN:
			what = "damaged"
		SaveGame.Status.NEWER:
			what = "newer game"
	return "%s%d: %s" % ["> " if n == SaveGame.slot else "", n, Loc.t(what)]


## Inny slot to inny swiat: scena przeladowuje sie i wraca na tytul.
func _choose_slot(n: int) -> void:
	if n == SaveGame.slot:
		back()
		return
	get_tree().paused = true  # stary swiat nie moze juz nic zapisac do nowego slotu
	Settings.set_save_slot(n)
	_restart(true)


func _restore_backup() -> void:
	get_tree().paused = true
	SaveGame.restore_backup()
	_restart(true)


func _build_pause() -> void:
	_pic("win_pause", Vector2(86 - PAD, 17 - PAD))
	_label(_root, "PAUSED", Rect2(86, 32, 148, 10), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var items := [["Resume", close], ["Options", _open_options], ["Moss Book", _open_herbarium], ["Guide", _open_guide], ["Two players", open.bind(&"together")]]
	if Coop.mode != Coop.Mode.GUEST:  # gosc nie rusza swojego zapisu z cudzego swiata
		items.append_array([["New moss", _new_run.bind(false)], ["Main menu", _to_title]])
	_slats(items, 45.0, 15.0, false)
	var fresh := GameState.herbarium_new.size()
	if fresh > 0:
		var book := _root.find_children("*", "Button", true, false)[2] as Button
		var badge := Badge.new(fresh)
		badge.position = book.position + Vector2(book.size.x - 12.0, 0)
		_root.add_child(badge)
	var world := _world() as InfiniteMoss
	if world != null:
		_label(_root, Loc.t("map %d") % world.world_seed, Rect2(10, 166, 300, 10), DIM, HORIZONTAL_ALIGNMENT_CENTER)


## Gra we dwoje: obok siebie (pad) albo w sieci lokalnej.
func _build_together() -> void:
	_label(_root, "TWO PLAYERS", Rect2(10, 34, 300, 10), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	var items := []
	var note := ""
	if Coop.mode == Coop.Mode.SOLO:
		if Coop.partner_pad() >= 0:
			items.append(["Same screen", _join_here])
			note = "Player 2 plays on the last pad connected"
		else:
			note = "Connect a pad to share this screen"
		if not OS.has_feature("web"):  # przegladarka nie ma gniazd UDP
			items.append(["Host on LAN", _host_lan])
			items.append(["Join on LAN", open.bind(&"lan")])
	else:
		note = {Coop.Mode.LOCAL: "Player 2 is here", Coop.Mode.HOST: Loc.t("Waiting for a friend: %s") % _my_address() if Coop.lan.waiting() else "A friend is in your moss",
			Coop.Mode.GUEST: "You are a guest. Your own moss is safe"}[Coop.mode]
		items.append(["Leave" if Coop.mode == Coop.Mode.GUEST else "Play alone", _part_ways])
	items.append(["Back", back])
	_slats(items, 58.0, 22.0, false)
	_label(_root, note, Rect2(10, 160, 300, 10), DIM, HORIZONTAL_ALIGNMENT_CENTER)


func _my_address() -> String:
	for ip in IP.get_local_addresses():
		if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
			return ip
	return "LAN"


func _join_here() -> void:
	close()
	Coop.join_local()


func _host_lan() -> void:
	if Coop.lan.host():
		open(&"together")


func _part_ways() -> void:
	close()
	Coop.leave()


func _build_lan() -> void:
	Coop.lan.look(true)
	_label(_root, "GAMES ON LAN", Rect2(10, 34, 300, 10), GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	_slats([["Back", back]], 134.0, 22.0, false)
	_lan_note = _label(_root, "Looking...", Rect2(10, 160, 300, 10), DIM, HORIZONTAL_ALIGNMENT_CENTER)
	_lan_games = Control.new()
	_root.add_child(_lan_games)


func _fill_lan() -> void:
	if page != &"lan" or not is_instance_valid(_lan_games):
		return
	for c in _lan_games.get_children():
		c.queue_free()
	var y := 58.0
	for ip: String in Coop.lan.found:
		var b := Button.new()
		b.text = Loc.t("%s   map %d") % [ip, int(Coop.lan.found[ip].seed)]
		b.position = Vector2(60, y)
		b.size = Vector2(200, 15)
		b.pressed.connect(func() -> void:
			_lan_note.text = "Joining..."
			Coop.lan.join(ip))
		_lan_games.add_child(b)
		y += 20.0
	_lan_note.text = "Pick a game" if not Coop.lan.found.is_empty() else "Looking..."


func _on_lan_failed(reason: String) -> void:
	if page == &"lan" and is_instance_valid(_lan_note):
		_lan_note.text = reason


func _open_herbarium() -> void:
	_back_to = page
	open(&"herbarium")


func _open_guide() -> void:
	_back_to = page
	open(&"guide")


func _build_guide() -> void:
	_root.add_child(GuidePage.new())


func _build_herbarium() -> void:
	_root.add_child(HerbariumPage.new())


func _open_options() -> void:
	_back_to = page
	open(&"options")


func _build_options() -> void:
	_pic("win_options", Vector2(36 - PAD, 32 - PAD))
	var tabs := HBoxContainer.new()
	tabs.position = Vector2(48, 19)
	tabs.add_theme_constant_override("separation", 6)
	_root.add_child(tabs)
	_tab_body = VBoxContainer.new()
	_tab_body.position = Vector2(56, 50)
	_tab_body.size = Vector2(208, 100)
	_tab_body.add_theme_constant_override("separation", 1)
	_root.add_child(_tab_body)
	var group := ButtonGroup.new()
	_tabs.clear()
	for i in 4:
		var b := Button.new()
		b.text = ["Sound", "Controls", "Display", "Game"][i]
		b.theme_type_variation = &"TabButton"
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(52, 17)
		tabs.add_child(b)
		_tabs.append(b)
		b.focus_entered.connect(_show_tab.bind(i, b))
		b.pressed.connect(_show_tab.bind(i, b))
		if i == _tab:
			b.grab_focus()
	_back_hint = _label(_root, _back_text(), Rect2(190, 168, 74, 10), DIM, HORIZONTAL_ALIGNMENT_RIGHT)


func _show_tab(i: int, b: Button) -> void:
	b.button_pressed = true
	if _tab == i and _tab_body.get_child_count() > 0:
		return
	_tab = i
	for c in _tab_body.get_children():
		c.free()
	match i:
		0:
			for bus in Settings.BUSES:
				var s := HSlider.new()
				s.max_value = 1.0
				s.step = 0.05
				s.value = Settings.volumes[bus]
				s.value_changed.connect(func(v: float) -> void:
					Settings.set_volume(bus, v)
					Sfx.play(&"ui_slider", Juice.tone.bind(0.8 + v * 0.5, -10.0), Tuning.feel.audio_ui_gap_s))
				_row(String(bus) if bus != &"Master" else "Everything", s)
		1:
			_build_controls()
		2:
			_toggle("Fullscreen", Settings.fullscreen, Settings.set_fullscreen)
			var gfx := Button.new()
			gfx.text = Settings.GRAPHICS_NAMES[Settings.graphics]
			gfx.pressed.connect(func() -> void:
				Settings.set_graphics((Settings.graphics + 1) % Settings.GRAPHICS_NAMES.size())
				gfx.text = Settings.GRAPHICS_NAMES[Settings.graphics])
			_row("Graphics", gfx)
			_toggle("Smooth motion", Settings.smooth_motion, Settings.set_smooth_motion)
			var fps := Button.new()
			fps.text = _fps_text()
			fps.pressed.connect(func() -> void:
				var at := Settings.FRAME_RATES.find(Settings.frame_rate)
				Settings.set_frame_rate(Settings.FRAME_RATES[(at + 1) % Settings.FRAME_RATES.size()])
				fps.text = _fps_text())
			_row("Frame rate", fps)
			_toggle("Screen shake", Settings.screen_shake, Settings.set_screen_shake)
			_toggle("Pad vibration", Settings.vibration, Settings.set_vibration)
		3:
			_build_game()


# ------------------------------------------------------------------ sterowanie

func _fps_text() -> String:
	return "%d" % Settings.frame_rate if Settings.frame_rate > 0 else "Monitor"


func _build_controls() -> void:
	var p := Button.new()
	p.text = PROMPT_MODES[int(InputPrompts.override_mode)]
	p.pressed.connect(func() -> void:
		InputPrompts.set_override_mode(((int(InputPrompts.override_mode) + 1) % PROMPT_MODES.size()) as InputPrompts.OverrideMode, false)
		p.text = PROMPT_MODES[int(InputPrompts.override_mode)]
		_fill_binds())
	_row("Button icons", p)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(208, 78)
	scroll.follow_focus = true
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_tab_body.add_child(scroll)
	_bind_list = VBoxContainer.new()
	_bind_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bind_list.add_theme_constant_override("separation", 0)
	scroll.add_child(_bind_list)
	_fill_binds()


## Przypisania dla urzadzenia, ktorym gracz wlasnie gra.
func _fill_binds() -> void:
	var held := get_viewport().gui_get_focus_owner()
	var held_action: Variant = _bind_rows.find_key(held) if held != null else null
	for c in _bind_list.get_children():
		c.free()
	_bind_rows.clear()
	var pad := InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD
	var fixed := [["Move", "L stick / D-pad"], ["Aim brush", "R stick"], ["Pause", "Start"]] \
		if pad else [["Aim brush", "Mouse"], ["Pause", "Esc"]]
	for action in KeyBindings.actions_for(pad):
		var b := _bind_row(_action_label(action), KeyBindings.full_label(action, pad, int(InputPrompts.current_device)))
		b.pressed.connect(_start_listening.bind(action, pad))
		_bind_rows[action] = b
	var reset := Button.new()
	reset.text = "Reset to defaults"
	reset.flat = true
	reset.pressed.connect(func() -> void:
		KeyBindings.reset()
		Settings.save()
		_fill_binds()
		(_bind_list.get_child(0) as Button).grab_focus.call_deferred())
	_bind_list.add_child(reset)
	for f in fixed:
		var h := HBoxContainer.new()
		_label(h, f[0], Rect2(6, 0, 90, 0), DIM)
		_label(h, f[1], Rect2(), DIM)
		_bind_list.add_child(h)
	if held_action != null and _bind_rows.has(held_action):
		(_bind_rows[held_action] as Button).grab_focus()


func _action_label(action: StringName) -> String:
	for a in KeyBindings.ACTIONS:
		if a[0] == action:
			return a[1]
	return String(action)


## Caly wiersz jest przyciskiem: opis po lewej, przypisanie po prawej.
func _bind_row(text: String, value: String) -> Button:
	var b := Button.new()
	b.flat = true
	b.custom_minimum_size = Vector2(196, 13)
	_bind_list.add_child(b)
	var name_label := _label(b, text, Rect2(6, 2, 100, 10), DIM)
	b.focus_entered.connect(name_label.add_theme_color_override.bind("font_color", Color("fff6d8")))
	b.focus_exited.connect(name_label.add_theme_color_override.bind("font_color", DIM))
	_label(b, value, Rect2(106, 2, 86, 10), Color("f5e6b8"), HORIZONTAL_ALIGNMENT_RIGHT).name = "Value"
	return b


func _start_listening(action: StringName, pad: bool) -> void:
	_listening = action
	_listen_pad = pad
	var value := (_bind_rows[action] as Button).get_node("Value") as Label
	value.text = "button? [Start]" if pad else "key? [Esc]"
	value.add_theme_color_override("font_color", GOLD)


## Czekajac na klawisz menu nie reaguje na nic innego; Esc i Start anuluja.
func _take_binding(e: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	var key := e as InputEventKey
	var button := e as InputEventJoypadButton
	if (key != null and key.pressed and key.physical_keycode == KEY_ESCAPE) \
			or (key != null and key.pressed and key.keycode == KEY_ESCAPE) \
			or (button != null and button.pressed and button.button_index == JOY_BUTTON_START):
		_stop_listening()
		return
	var taken := KeyBindings.capture(e, _listen_pad)
	if taken == null:
		return
	KeyBindings.rebind(_listening, taken, _listen_pad)
	Settings.save()
	Sfx.play(&"ui_click", Juice.tone.bind(1.2, -12.0), Tuning.feel.audio_ui_gap_s)
	_stop_listening()


func _stop_listening() -> void:
	if _listening == &"":
		return
	var action := _listening
	_listening = &""
	_stick = StickStepper.new()
	_fill_binds()
	if _bind_rows.has(action):
		(_bind_rows[action] as Button).grab_focus()


# ------------------------------------------------------------------ gra

func _build_game() -> void:
	var b := Button.new()
	b.text = DIFFICULTY[Settings.difficulty][0]
	var about := Label.new()
	about.text = DIFFICULTY[Settings.difficulty][1]
	about.add_theme_color_override("font_color", DIM)
	b.pressed.connect(func() -> void:
		Settings.set_difficulty((Settings.difficulty + 1) % DIFFICULTY.size())
		Settings.save()
		b.text = DIFFICULTY[Settings.difficulty][0]
		about.text = DIFFICULTY[Settings.difficulty][1])
	_row("Difficulty", b)
	_tab_body.add_child(about)
	var lang := Button.new()
	lang.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED # jezyk nazywa sie we wlasnym jezyku
	lang.text = Loc.NAMES[Loc.current()]
	lang.pressed.connect(func() -> void:
		Settings.set_language(Loc.next())
		lang.text = Loc.NAMES[Loc.current()]
		_back_hint.text = _back_text())
	_row("Language", lang)
	_toggle("Tutorial", Settings.tutorial, func(on: bool) -> void:
		Settings.tutorial = on
		if on:
			Tutorial.restart()
		Settings.save())


## Nowa kepka kasuje zapis; z tytulu wraca na tytul nowego swiata, z pauzy od razu w gre.
func _new_run(to_title: bool) -> void:
	SaveGame.delete()
	_restart(to_title)


## Powrot do tytulu: zapisuje, a swiat pod tytulem wczytuje ten zapis.
func _to_title() -> void:
	Coop.leave()  # brzuch kolegi trafia do spizarni przed zapisem
	var world := _world() as InfiniteMoss
	if world != null:
		world.save_now()
	_restart(true)


func _restart(to_title: bool) -> void:
	Coop.leave()
	show_title = to_title
	GameState.reset_run()
	WeatherManager.great_drought_active = false
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	InfiniteMoss.pending_seed = 0
	get_tree().paused = false
	get_tree().reload_current_scene()


# ------------------------------------------------------------------ klocki

func _pic(n: String, at: Vector2) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(KIT + n + ".png")
	t.position = at
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(t)
	return t


func _label(p: Node, text: String, r := Rect2(), col := Color("f5e6b8"), align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = text
	l.position = r.position
	l.custom_minimum_size = r.size
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", col)
	p.add_child(l)
	return l


## Drzazgi jedna pod druga. Te, ktore koncza wyprawe, pytaja drugim nacisnieciem.
func _slats(items: Array, y: float, step: float, hang := true) -> void:
	if hang:
		for i in items.size():
			for q in [-1, 1]:
				_pic("thread", Vector2(158 + q * 26, y - 14 + step * i))
	var list: Array[Button] = []
	for i in items.size():
		var b := Button.new()
		var tex: Texture2D = load(KIT + "slat_%d.png" % (i % SLATS))
		b.text = items[i][0]
		b.position = Vector2(roundf(160 - tex.get_width() * 0.5) + [-2, 3, -1, 2, 0][i % SLATS], y + step * i)
		for st in [["normal", ""], ["hover", "_focus"], ["focus", "_focus"], ["pressed", "_press"]]:
			b.add_theme_stylebox_override(st[0], _slat_box("slat_%d%s" % [i % SLATS, st[1]]))
		b.mouse_entered.connect(b.grab_focus)
		b.focus_entered.connect(func() -> void: Sfx.play(&"ui_move", Juice.tone.bind(1.1, -18.0), Tuning.feel.audio_ui_gap_s))
		var act: Callable = items[i][1]
		if act.get_method() == &"_new_run":
			b.pressed.connect(func() -> void:
				if b.has_meta(&"armed"):
					act.call()
				else:
					b.set_meta(&"armed", true)
					b.text = "Lose moss?")
			b.focus_exited.connect(func() -> void:
				b.remove_meta(&"armed")
				b.text = items[i][0])
		else:
			b.pressed.connect(act)
		_root.add_child(b)
		# dopiero w drzewie znane jest minimum z motywu; wczesniej drzazgi mialy 31 px i nachodzily na siebie
		b.size = Vector2(tex.get_width(), 15)
		list.append(b)
	for i in list.size():
		list[i].focus_neighbor_top = list[i].get_path_to(list[i - 1])
		list[i].focus_neighbor_bottom = list[i].get_path_to(list[(i + 1) % list.size()])
	list[0].grab_focus()


func _slat_box(n: String) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load(KIT + n + ".png")
	s.expand_margin_top = PAD
	s.expand_margin_bottom = 6.0
	s.content_margin_top = 4.0
	return s


func _row(text: String, c: Control) -> void:
	var h := HBoxContainer.new()
	h.custom_minimum_size.y = 17
	_label(h, text, Rect2(0, 0, 84, 0)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	_tab_body.add_child(h)


func _toggle(text: String, on: bool, apply: Callable) -> void:
	var c := CheckButton.new()
	c.button_pressed = on
	c.toggled.connect(apply)
	c.toggled.connect(func(v: bool) -> void:
		Sfx.play(&"ui_toggle_on" if v else &"ui_toggle_off", Juice.tone.bind(1.2 if v else 0.8, -12.0)))
	_row(text, c)


## Niesporczak siedzi na konarze tytulowym.
func _bear(at: Vector2) -> AnimatedSprite2D:
	var sf := SpriteFrames.new()
	sf.set_animation_speed(&"default", 4.0)
	for i in 8:
		var a := AtlasTexture.new()
		a.atlas = load(ATLAS)
		a.region = Rect2(i * 40, 0, 40, 32)
		sf.add_frame(&"default", a)
	var s := AnimatedSprite2D.new()
	s.sprite_frames = sf
	s.flip_h = true
	s.position = at
	s.play()
	return s
