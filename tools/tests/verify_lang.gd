extends Node
## Wersja polska: kazdy tekst z kodu ma tlumaczenie, litery sa w czcionce, a zdania mieszcza sie w ramkach.

const FONT := "res://assets/fonts/pixel_8px.fnt"
## Teksty skladane z nazwy: klucz powstaje dopiero w grze.
const BUILT := ["Wake %s", "%s's old chamber", "Felt walls: too tough. Wake %s in the quartz cup first"]

var _fails := 0
var _font: Font


func _ready() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  [%s] %s" % ["ok" if ok else "FAIL", what])
	_fails += int(not ok)


func _w(s: String) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x


func _pl(s: String) -> String:
	return Loc.t(s)


func _known(s: String) -> bool:
	return _keys.has(s)


var _keys := {}


func _sources(dir: String, out: Array[String]) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir + "/" + f)
	for d in DirAccess.get_directories_at(dir):
		_sources(dir + "/" + d, out)


func _run() -> void:
	_font = load(FONT)
	var tr_pl := load("res://assets/i18n/pl.po") as Translation
	for k in tr_pl.get_message_list():
		_keys[String(k)] = true

	print("[jezyk ustawien]")
	Settings.set_language("pl")
	check(Loc.current() == "pl" and Loc.t("Options") == "Opcje", "wybor polskiego dziala od razu")
	var cfg := ConfigFile.new()
	cfg.load(Settings.PATH)
	check(cfg.get_value("game", "language", "") == "pl", "i zostaje zapisany")

	print("[kazdy tekst ma tlumaczenie]")
	var files: Array[String] = []
	_sources("res://src", files)
	var direct := RegEx.create_from_string("(?:Loc\\.t|_label\\(\\w+,|toast|tip\\(&\"\\w+\",|_say|_fail|_toggle|_row)\\(? ?\"((?:[^\"\\\\]|\\\\.)*)\"")
	var floats := RegEx.create_from_string("float_text\\(.*?, \"((?:[^\"\\\\%]|\\\\.)*[A-Za-z]{2}(?:[^\"\\\\%]|\\\\.)*)\"")
	var prompts := RegEx.create_from_string("\"([^\"]*\\{(?:interact|pierce|curl|sense)\\} [^\"]*)\"")
	var missing := {}
	var count := 0
	for path in files:
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("#"):
				continue
			for re: RegEx in [direct, floats, prompts]:
				for m in re.search_all(line):
					var s := m.get_string(1).c_unescape()
					count += 1
					if s != "" and not s.begins_with(", ") and not s in BUILT and not _known(s):
						missing[s] = path.get_file()
	var tables: Array = []
	for c: Array in Herbarium.CARDS:
		tables.append_array([c[1], c[2], c[4]])
	tables.append_array(Herbarium.GROUPS.values() + HerbariumPage.TABS.values())
	for a: Array in KeyBindings.ACTIONS:
		tables.append(a[1])
	for d: Array in GameMenu.DIFFICULTY:
		tables.append_array(d)
	tables.append_array(preload("res://src/ui/HUD.gd").WEATHER_LINES.values() + preload("res://src/feel/FeelDirector.gd").REFUSALS.values() + Tun.REWARDS.values() + Tun.NAMES.values())
	for t: StringName in GameState.TRAITS:
		tables.append_array([GameState.TRAITS[t]["name"], GameState.TRAITS[t]["desc"]])
	for f: StringName in GameState.FOODS:
		tables.append(GameState.FOODS[f]["name"])
	tables.append_array(GameState.FOOD_WHERE.values() + GameState.DEED_TEXT.values() + GameState.DROUGHT_HOW)
	for how: Array in GameState.DEED_HOW.values() + GameState.TUN_HOW.values():
		tables.append_array(how)
	for n: String in Tun.NAMES.values():
		tables.append_array(["Wake " + n, n + "'s old chamber"])
	tables.append(BUILT[2] % Tun.NAMES[1])
	for s: Array in Tutorial.STEPS:
		tables.append_array([s[1], s[2]] if s[2] != "" else [s[1]])
	tables.append_array(Tutorial.NOTES.values())
	for t: Array in GuidePage.TOPICS:
		tables.append_array([t[0]] + t[1])
	for k: String in ["rain", "dew", "wind", "drought", "HUMID", "DRYING", "DROUGHT", "GREAT DROUGHT", "DRY DAY", "DUSK", "Auto", "Full", "Light", "Keyboard"]:
		tables.append(k)
	for s: Variant in tables:
		count += 1
		if not _known(str(s)):
			missing[str(s)] = "tabela"
	for s: String in missing:
		print("    brak: ", missing[s], ": ", s)
	check(count > 350 and missing.is_empty(), "%d tekstow, bez tlumaczenia: %d" % [count, missing.size()])

	print("[litery i wstawki]")
	var bad := {}
	var holes := RegEx.create_from_string("%[-.\\d]*[sdf]|\\{\\w+\\}")
	for k: String in _keys:
		var v := _pl(k)
		for ch in v:
			if ch != "\n" and not _font.has_char(ch.unicode_at(0)):
				bad[ch] = v
		var a := holes.search_all(k).map(func(m: RegExMatch) -> String: return m.get_string())
		var b := holes.search_all(v).map(func(m: RegExMatch) -> String: return m.get_string())
		a.sort()
		b.sort()
		if a != b:
			bad[k] = v
	check(bad.is_empty(), "czcionka ma wszystkie litery, wstawki sie zgadzaja %s" % str(bad))

	print("[szerokosci]")
	var limits := {"slaty menu": [104.0, ["Play", "Continue", "New moss", "Slots", "Options", "Quit", "Restore backup", "Resume", "Moss Book", "Guide",
			"Two players", "Main menu", "Lose moss?", "Same screen", "Host on LAN", "Join on LAN", "Play alone", "Leave"]],
		"zakladki opcji": [48.0, ["Sound", "Controls", "Display", "Game"]],
		"zakladki ksiegi": [44.0, HerbariumPage.TABS.values()],
		"nazwy ustawien": [84.0, ["Everything", "Music", "Effects", "Ambience", "Fullscreen", "Graphics", "Smooth motion", "Frame rate", "Screen shake", "Pad vibration", "Button icons", "Difficulty", "Language"]],
		"czynnosci": [100.0, KeyBindings.ACTIONS.map(func(a: Array) -> String: return a[1])],
		"nazwy kart": [88.0, Herbarium.CARDS.map(func(c: Array) -> String: return c[1])],
		"nazwy cech": [82.0, GameState.TRAITS.values().map(func(t: Dictionary) -> String: return t["name"])],
		"opisy cech i wskazowki": [BurrowMenu.INSIDE_R - BurrowMenu.INSIDE_L, GameState.TRAITS.values().map(func(t: Dictionary) -> String: return t["desc"])
			+ GameState.DROUGHT_HOW + (GameState.DEED_HOW.values() + GameState.TUN_HOW.values()).reduce(func(a: Array, b: Array) -> Array: return a + b, [])]}
	for lang: String in Loc.LANGUAGES:
		TranslationServer.set_locale(lang)
		for what: String in limits:
			var over: Array = (limits[what][1] as Array).filter(func(s: String) -> bool: return _w(_pl(s)) > limits[what][0])
			check(over.is_empty(), "%s: %s %s" % [lang, what, over.map(func(s: String) -> String: return "%s=%d" % [_pl(s), _w(_pl(s))])])
	TranslationServer.set_locale("pl")
	var wide: Array[String] = []
	var pages := Herbarium.CARDS.map(func(c: Array) -> String: return c[4]) + Tutorial.NOTES.values() + Tutorial.STEPS.map(func(s: Array) -> String: return s[1])
	for k: String in _keys:
		if not k in pages and not k.contains("\n") and _w(_pl(k).replace("[%s]", "[Trójkąt]")) > 312.0:
			wide.append("%s=%d" % [_pl(k), _w(_pl(k))])
	check(wide.is_empty(), "zaden komunikat nie jest szerszy od ekranu %s" % str(wide))

	print("[strony ksiegi]")
	for c: Array in Herbarium.CARDS:
		GameState.herbarium[c[0]] = 0
	for lang: String in Loc.LANGUAGES:
		TranslationServer.set_locale(lang)
		var page := HerbariumPage.new()
		add_child(page)
		await get_tree().process_frame
		var low: Array[String] = []
		for i in Herbarium.CARDS.size():
			page.pick(i)
			await get_tree().process_frame
			if page.text_bottom() > 159.0:
				low.append("%s=%d" % [Herbarium.CARDS[i][0], page.text_bottom()])
		check(low.is_empty(), "%s: opisy koncza sie w ramie %s" % [lang, str(low)])
		page.queue_free()

	print("[poradnik i samouczek]")
	for lang: String in Loc.LANGUAGES:
		TranslationServer.set_locale(lang)
		for dev in [InputPrompts.DeviceType.KEYBOARD, InputPrompts.DeviceType.PLAYSTATION]:
			InputPrompts.set_device_type(dev)
			var guide := GuidePage.new()
			add_child(guide)
			await get_tree().process_frame
			var low: Array[String] = []
			for i in GuidePage.TOPICS.size():
				for k in GuidePage.TOPICS[i][1].size():
					guide.show_page(i, k)
					await get_tree().process_frame
					if guide.text_bottom() > 158.0:
						low.append("%s %d=%d" % [GuidePage.TOPICS[i][0], k + 1, guide.text_bottom()])
					if guide._body.text.contains("{"):
						low.append("niewstawione: " + guide._body.text)
			guide.queue_free()
			var pad: bool = dev != InputPrompts.DeviceType.KEYBOARD
			var long := (Tutorial.STEPS.map(func(s: Array) -> String: return s[2] if pad and s[2] != "" else s[1]) + Tutorial.NOTES.values()).filter(func(s: String) -> bool:
				var said := Tutorial.fill(s)
				return said.contains("{") or Tutorial.split_rows(said, _font, Tutorial.BOX.size.x - 10.0).size() > 4)
			check(low.is_empty() and long.is_empty(), "%s, urzadzenie %d: strony mieszcza sie w ramie, kroki w 4 wierszach %s %s" % [lang, dev, low, long])
	InputPrompts.set_device_type(InputPrompts.DeviceType.KEYBOARD)

	print("[powrot]")
	Settings.set_language("en")
	check(Loc.t("Options") == "Options" and Loc.next() == "pl", "angielski wraca, przycisk prowadzi do drugiego jezyka")
	print("VerifyLang: %s" % ("OK" if _fails == 0 else "%d bledow" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
