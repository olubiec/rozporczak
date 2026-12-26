extends Node

enum DeviceType {
	KEYBOARD = 0,
	PLAYSTATION = 1,
	XBOX = 2,
}

enum OverrideMode {
	AUTO = 0,
	PLAYSTATION = 1,
	XBOX = 2,
	KEYBOARD = 3,
}

const PROMPT_BASE := "res://assets/sprites/ui/prompts/"
const PREFS_PATH := "user://input_prefs.cfg"
const PREFS_SECTION := "input"
const PREFS_KEY := "override_mode"
const PS_KEYWORDS := ["ps3", "ps4", "ps5", "playstation", "dualshock", "dualsense", "sony", "sixaxis"]

const ICON_MAP := {
	DeviceType.KEYBOARD: {
		"{interact}": "kb_e.png",
		"{pierce}": "kb_f.png",
		"{curl}": "kb_space.png",
		"{sense}": "kb_q.png",
	},
	DeviceType.PLAYSTATION: {
		"{interact}": "ps_cross.png",
		"{pierce}": "ps_square.png",
		"{curl}": "ps_circle.png",
		"{sense}": "ps_triangle.png",
	},
	DeviceType.XBOX: {
		"{interact}": "xb_a.png",
		"{pierce}": "xb_x.png",
		"{curl}": "xb_b.png",
		"{sense}": "xb_y.png",
	},
}

## Nazwy przyciskow do tekstow rysowanych czcionka pikselowa: [klawiatura, PlayStation, Xbox].
const BUTTON_NAMES := {
	&"interact": ["E", "Cross", "A"],
	&"pierce": ["F", "Square", "X"],
	&"curl": ["Space", "Circle", "B"],
	&"sense": ["Q", "Triangle", "Y"],
	&"back": ["Q", "Circle", "B"],
	&"dig": ["LMB", "R2", "RT"],
	&"pile": ["RMB", "L2", "LT"],
	&"cycle": ["Tab", "R3", "R3"],
	&"pause": ["Esc", "Options", "Menu"],
}

## Nazwa przycisku -> akcja, ktorej przypisanie gracz moze zmienic.
const PROMPT_ACTIONS := {&"interact": &"interact", &"pierce": &"pierce", &"curl": &"curl", &"sense": &"sense",
	&"dig": &"brush_dig", &"pile": &"brush_pile", &"cycle": &"brush_cycle"}

var current_device: DeviceType = DeviceType.KEYBOARD
var override_mode: OverrideMode = OverrideMode.AUTO


func _ready() -> void:
	# podpowiedzi maja sie przelaczac takze w menu i na pauzie
	process_mode = Node.PROCESS_MODE_ALWAYS
	load_prefs()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)


## Odlaczony pad: podpowiedzi wracaja na klawiature (albo na drugiego pada).
func _on_joy_connection_changed(_device: int, _connected: bool) -> void:
	if override_mode == OverrideMode.AUTO:
		_apply_override_mode(false)


func save_prefs() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(PREFS_SECTION, PREFS_KEY, int(override_mode))
	cfg.save(PREFS_PATH)


func load_prefs() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PREFS_PATH) != OK:
		return
	var saved := int(cfg.get_value(PREFS_SECTION, PREFS_KEY, int(OverrideMode.AUTO)))
	override_mode = clampi(saved, int(OverrideMode.AUTO), int(OverrideMode.KEYBOARD)) as OverrideMode
	_apply_override_mode(false)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		cycle_override()
		return

	if override_mode != OverrideMode.AUTO:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		set_device_type(DeviceType.KEYBOARD)
	elif event is InputEventMouseButton and event.pressed:
		set_device_type(DeviceType.KEYBOARD)
	elif event is InputEventJoypadButton and event.pressed:
		set_device_type(detect_joypad_type(event.device))
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.35:
		set_device_type(detect_joypad_type(event.device))


func cycle_override() -> void:
	var next_mode := ((int(override_mode) + 1) % 4) as OverrideMode
	set_override_mode(next_mode, true)


func set_override_mode(mode: OverrideMode, emit_toast: bool = true) -> void:
	override_mode = mode
	_apply_override_mode(emit_toast)
	save_prefs()


func _apply_override_mode(emit_toast: bool) -> void:
	var label := "Auto"
	match override_mode:
		OverrideMode.AUTO:
			label = "Auto"
			var joy_ids := Input.get_connected_joypads()
			if not joy_ids.is_empty():
				set_device_type(detect_joypad_type(joy_ids[0]))
			else:
				set_device_type(DeviceType.KEYBOARD)
		OverrideMode.PLAYSTATION:
			label = "PlayStation"
			set_device_type(DeviceType.PLAYSTATION)
		OverrideMode.XBOX:
			label = "Xbox"
			set_device_type(DeviceType.XBOX)
		OverrideMode.KEYBOARD:
			label = "Keyboard"
			set_device_type(DeviceType.KEYBOARD)
	if emit_toast:
		EventBus.interaction_prompt_changed.emit(Loc.t("Prompts: %s") % Loc.t(label))


func detect_joypad_type(device_id: int) -> DeviceType:
	var joy_name := Input.get_joy_name(device_id).to_lower()
	for kw in PS_KEYWORDS:
		if joy_name.contains(kw):
			return DeviceType.PLAYSTATION
	return DeviceType.XBOX


func set_device_type(dev: DeviceType) -> void:
	if current_device == dev:
		return
	current_device = dev
	EventBus.input_device_changed.emit(int(current_device))


func button_name(what: StringName) -> String:
	return _rebound_name(what, int(current_device), Loc.t(str(BUTTON_NAMES[what][int(current_device)])))


## Domyslne przypisanie ma swoja nazwe z tabeli, zmienione czytane jest z InputMap.
func _rebound_name(what: StringName, dev: int, fallback: String) -> String:
	var action: StringName = PROMPT_ACTIONS.get(what, &"")
	var pad := dev != int(DeviceType.KEYBOARD)
	if action == &"" or KeyBindings.is_default(action, pad):
		return fallback
	return KeyBindings.label(action, pad, dev)


func format_prompt(raw_text: String, dev: int = -1) -> String:
	var use_dev: int = int(current_device) if dev < 0 else dev
	var table: Dictionary = ICON_MAP.get(use_dev, ICON_MAP[DeviceType.KEYBOARD])
	var out := Loc.t(raw_text)
	for token in table.keys():
		var path := PROMPT_BASE + str(table[token])
		var what := StringName(str(token).trim_prefix("{").trim_suffix("}"))
		# obrazek pasuje tylko do domyslnego przycisku
		var rebound := _rebound_name(what, use_dev, "")
		var bb := "(%s)" % rebound if rebound != "" else "[img=9x9]%s[/img]" % path
		out = out.replace(str(token), bb)
	return out
