class_name KeyBindings
extends RefCounted
## Przypisywanie klawiszy i przyciskow pada (AG-14). Kazda akcja ma osobno "klawiature z mysza"
## i "pada"; zmiana jednej klasy nie rusza drugiej. Zajety klawisz przechodzi na nowa akcje,
## a poprzednia dostaje stary (nic nie zostaje bez przypisania).
## Na stale: Esc i Start (pauza), krzyzak i lewa galka (ruch), F1-F12. Mape na padzie (domyslnie
## Select) da sie przepiac; Select trzymany z przyciskiem zostaje skrotem debug wody.

## [akcja, opis w menu]
const ACTIONS := [
	[&"move_left", "Move left"], [&"move_right", "Move right"], [&"move_up", "Move up"], [&"move_down", "Move down"],
	[&"interact", "Interact"], [&"pierce", "Stab food"], [&"curl", "Curl up"], [&"sense", "Sense home"],
	[&"map", "Map"], [&"brush_dig", "Dig"], [&"brush_pile", "Pile"], [&"brush_cycle", "Next material"],
]
## Tych na padzie nie da sie zmienic.
const PAD_FIXED: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]
const PAD_RESERVED: Array[int] = [JOY_BUTTON_GUIDE, JOY_BUTTON_START,
	JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
const TRIGGER_PRESS := 0.6

static var _defaults := {}  # akcja -> Array[String]


## Wolac raz, zanim cokolwiek zmieni InputMap.
static func capture_defaults() -> void:
	if not _defaults.is_empty():
		return
	for a in ACTIONS:
		_defaults[a[0]] = _codes(a[0])


static func actions_for(pad: bool) -> Array[StringName]:
	var out: Array[StringName] = []
	for a in ACTIONS:
		if not (pad and PAD_FIXED.has(a[0])):
			out.append(a[0])
	return out


## Zdarzenie, ktore da sie przypisac (do tego zamienione na czysta postac); null dla pozostalych.
static func capture(e: InputEvent, pad: bool) -> InputEvent:
	if pad:
		var b := e as InputEventJoypadButton
		if b != null and b.pressed and not PAD_RESERVED.has(int(b.button_index)):
			return _from_code("b:%d" % b.button_index)
		var m := e as InputEventJoypadMotion
		if m != null and (m.axis == JOY_AXIS_TRIGGER_LEFT or m.axis == JOY_AXIS_TRIGGER_RIGHT) and m.axis_value > TRIGGER_PRESS:
			return _from_code("a:%d:1" % m.axis)
		return null
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo:
		var code := k.physical_keycode if k.physical_keycode != 0 else k.keycode
		if code == 0 or code == KEY_ESCAPE or (code >= KEY_F1 and code <= KEY_F12) or _is_debug_key(code):
			return null
		return _from_code("k:%d" % code)
	var mb := e as InputEventMouseButton
	if mb != null and mb.pressed:
		return _from_code("m:%d" % mb.button_index)
	return null


static func rebind(action: StringName, event: InputEvent, pad: bool) -> void:
	var code := _code(event)
	var old := _device_codes(action, pad)
	for other in actions_for(pad):
		if other == action:
			continue
		var codes := _device_codes(other, pad)
		if codes.has(code):
			codes.erase(code)
			_apply(other, pad, codes if not codes.is_empty() else old)
	_apply(action, pad, [code] as Array[String])


static func reset() -> void:
	for a: StringName in _defaults:
		_set_codes(a, _defaults[a])


static func is_default(action: StringName, pad: bool) -> bool:
	if not _defaults.has(action):
		return true
	var was := (_defaults[action] as Array[String]).filter(func(c: String) -> bool: return _is_pad(c) == pad)
	return was == _device_codes(action, pad)


## Tylko akcje zmienione wzgledem domyslnych.
static func serialize() -> Dictionary:
	var out := {}
	for a: StringName in _defaults:
		var codes := _codes(a)
		if codes != _defaults[a]:
			out[String(a)] = codes
	return out


static func deserialize(d: Dictionary) -> void:
	reset()
	for a: StringName in _defaults:
		var codes: Array[String] = []
		for c: Variant in d.get(String(a), []):
			if _from_code(str(c)) != null:
				codes.append(str(c))
		if not codes.is_empty():
			# zapis sprzed przepinania mapy na padzie nie ma jej przycisku: zostaje domyslny
			if not codes.any(_is_pad):
				codes.append_array((_defaults[a] as Array[String]).filter(_is_pad))
			_set_codes(a, codes)


## Krotka nazwa pierwszego przypisania, np. "E", "LMB", "Cross", "R2".
static func label(action: StringName, pad: bool, device: int) -> String:
	var codes := _device_codes(action, pad)
	if codes.is_empty():
		return "-"
	var parts := codes[0].split(":")
	var n := int(parts[1])
	match parts[0]:
		"k":
			return Loc.t(OS.get_keycode_string(n))
		"m":
			return Loc.t({1: "LMB", 2: "RMB", 3: "MMB", 4: "Wheel up", 5: "Wheel down"}.get(n, "")) if n in [1, 2, 3, 4, 5] else Loc.t("Mouse %d") % n
		"a":
			return ["L2", "R2"][n - JOY_AXIS_TRIGGER_LEFT] if device != 2 else ["LT", "RT"][n - JOY_AXIS_TRIGGER_LEFT]
	var xbox := device == 2
	var names := {4: "View" if xbox else "Select", 0: "A" if xbox else "Cross", 1: "B" if xbox else "Circle", 2: "X" if xbox else "Square",
		3: "Y" if xbox else "Triangle", 7: "L3", 8: "R3", 9: "LB" if xbox else "L1", 10: "RB" if xbox else "R1"}
	return Loc.t(names[n]) if names.has(n) else Loc.t("Button %d") % n


## Wszystkie przypisania danej klasy sklejone do listy w menu ("A / Left").
static func full_label(action: StringName, pad: bool, device: int) -> String:
	var codes := _device_codes(action, pad)
	if pad or codes.size() < 2:
		return label(action, pad, device)
	return " / ".join(PackedStringArray(codes.map(func(c: String) -> String:
		var p := c.split(":")
		return Loc.t(OS.get_keycode_string(int(p[1]))) if p[0] == "k" else Loc.t("Mouse %s") % p[1])))


# ------------------------------------------------------------------ zapis zdarzen jako tekst

static func _is_pad(code: String) -> bool:
	return code.begins_with("b:") or code.begins_with("a:")


static func _is_debug_key(code: int) -> bool:
	for a in InputMap.get_actions():
		if String(a).begins_with("debug_"):
			for e in InputMap.action_get_events(a):
				if e is InputEventKey and (e as InputEventKey).physical_keycode == code:
					return true
	return false


static func _code(e: InputEvent) -> String:
	if e is InputEventKey:
		var k := e as InputEventKey
		return "k:%d" % (k.physical_keycode if k.physical_keycode != 0 else k.keycode)
	if e is InputEventMouseButton:
		return "m:%d" % (e as InputEventMouseButton).button_index
	if e is InputEventJoypadButton:
		return "b:%d" % (e as InputEventJoypadButton).button_index
	if e is InputEventJoypadMotion:
		var m := e as InputEventJoypadMotion
		return "a:%d:%d" % [m.axis, int(signf(m.axis_value))]
	return ""


static func _from_code(code: String) -> InputEvent:
	var p := code.split(":")
	if p.size() < 2 or int(p[1]) < 0:
		return null
	var e: InputEvent = null
	match p[0]:
		"k":
			var k := InputEventKey.new()
			k.physical_keycode = int(p[1]) as Key
			e = k
		"m":
			var mb := InputEventMouseButton.new()
			mb.button_index = int(p[1]) as MouseButton
			e = mb
		"b":
			var b := InputEventJoypadButton.new()
			b.button_index = int(p[1]) as JoyButton
			e = b
		"a":
			var m := InputEventJoypadMotion.new()
			m.axis = int(p[1]) as JoyAxis
			m.axis_value = float(p[2]) if p.size() > 2 else 1.0
			e = m
	if e != null:
		e.device = -1
	return e


static func _codes(action: StringName) -> Array[String]:
	var out: Array[String] = []
	for e in InputMap.action_get_events(action):
		out.append(_code(e))
	return out


static func _device_codes(action: StringName, pad: bool) -> Array[String]:
	return _codes(action).filter(func(c: String) -> bool: return _is_pad(c) == pad)


## Podmienia przypisania jednej klasy, druga zostaje.
static func _apply(action: StringName, pad: bool, codes: Array[String]) -> void:
	var keep := _codes(action).filter(func(c: String) -> bool: return _is_pad(c) != pad)
	keep.append_array(codes)
	_set_codes(action, keep)


static func _set_codes(action: StringName, codes: Array[String]) -> void:
	InputMap.action_erase_events(action)
	for c in codes:
		var e := _from_code(c)
		if e != null:
			InputMap.action_add_event(action, e)
