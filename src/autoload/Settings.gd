extends Node
## Ustawienia gracza z menu opcji: glosnosci szyn, pelny ekran, drgania, trudnosc, przypisania klawiszy
## i wybrany slot zapisu. Zapis w user://settings.cfg.

const PATH := "user://settings.cfg"
## Wersja wydajnosci gry. Po wiekszym przyspieszeniu podnies: lekka grafika wlaczona kiedys automatycznie
## wraca do pelnej i gra ocenia komputer od nowa.
const PERF_REV := 3
const BUSES: Array[StringName] = [&"Master", &"Music", &"Effects", &"Ambience"]

var volumes := {&"Master": 1.0, &"Music": 1.0, &"Effects": 1.0, &"Ambience": 1.0}
var screen_shake := true
var vibration := true
var fullscreen := false
## Kamera i postac przesuwaja sie o ulamki piksela (SmoothView).
var smooth_motion := true
## Samouczek i wyjasnienia przy pierwszym spotkaniu.
var tutorial := true
## Limit klatek: 0 = tyle, ile odswieza monitor.
var frame_rate := 0
const FRAME_RATES: Array[int] = [0, 120, 60]
## Szybszy monitor dostaje polowe odswiezania: rowne klatki, a bez zbednej pracy.
const AUTO_LIMIT := 170.0

signal smooth_motion_changed
signal graphics_changed
## Grafika: Auto sama odciaza karte, gdy klatki sa wolne (FrameWatch); Full nigdy; Light od razu najlzej.
enum Graphics { AUTO, FULL, LIGHT }
const GRAPHICS_NAMES: Array[String] = ["Auto", "Full", "Light"]
var graphics := Graphics.AUTO
## Do ktorego kroku zeszlo Auto (0 = wszystko wlaczone).
var auto_level := 0
## Poziom trudnosci (PLAN_MVP 3.9): 0 Spokojny, 1 Zwykly, 2 Surowy.
var difficulty := 1
var save_slot := 1
## "" = jezyk systemu; "en" albo "pl", gdy gracz wybral sam.
var language := ""


## F11 przelacza pelny ekran w kazdej chwili, takze w menu.
func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F11:
		set_fullscreen(not fullscreen)
		save()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	KeyBindings.capture_defaults()
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK:
		for b in BUSES:
			volumes[b] = clampf(float(cfg.get_value("sound", b, 1.0)), 0.0, 1.0)
		screen_shake = bool(cfg.get_value("display", "screen_shake", true))
		vibration = bool(cfg.get_value("input", "vibration", true))
		fullscreen = bool(cfg.get_value("display", "fullscreen", false))
		smooth_motion = bool(cfg.get_value("display", "smooth_motion", true))
		graphics = clampi(int(cfg.get_value("display", "graphics", 0)), 0, 2) as Graphics
		auto_level = saved_auto_level(cfg)
		frame_rate = int(cfg.get_value("display", "frame_rate", 0))
		if not frame_rate in FRAME_RATES:
			frame_rate = 0
		difficulty = clampi(int(cfg.get_value("game", "difficulty", 1)), 0, 2)
		save_slot = clampi(int(cfg.get_value("game", "slot", 1)), 1, SaveGame.SLOTS)
		language = str(cfg.get_value("game", "language", ""))
		tutorial = bool(cfg.get_value("game", "tutorial", true))
		if language in Loc.LANGUAGES:
			TranslationServer.set_locale(language)
		var binds: Variant = cfg.get_value("input", "binds", {})
		if binds is Dictionary:
			KeyBindings.deserialize(binds)
	SaveGame.migrate_legacy()
	SaveGame.select_slot(save_slot)
	for b in BUSES:
		_apply_volume(b)
	if fullscreen:
		_apply_fullscreen()
	_apply_frame_rate()


func set_volume(bus: StringName, v: float) -> void:
	volumes[bus] = clampf(v, 0.0, 1.0)
	_apply_volume(bus)


func set_screen_shake(on: bool) -> void:
	screen_shake = on


func set_vibration(on: bool) -> void:
	vibration = on


func set_difficulty(level: int) -> void:
	difficulty = clampi(level, 0, 2)


func set_language(code: String) -> void:
	language = code
	TranslationServer.set_locale(code)
	save()


func set_save_slot(n: int) -> void:
	save_slot = clampi(n, 1, SaveGame.SLOTS)
	SaveGame.select_slot(save_slot)
	save()


func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_fullscreen()


func set_smooth_motion(on: bool) -> void:
	if smooth_motion != on:
		smooth_motion = on
		smooth_motion_changed.emit()


## Wybor z menu zaczyna Auto od nowa, z pelna grafika.
func set_graphics(mode: int) -> void:
	graphics = clampi(mode, 0, 2) as Graphics
	auto_level = 0
	graphics_changed.emit()


static func saved_auto_level(cfg: ConfigFile) -> int:
	if int(cfg.get_value("display", "perf_rev", 1)) < PERF_REV:
		return 0
	return clampi(int(cfg.get_value("display", "auto_level", 0)), 0, 1)


func set_auto_level(level: int) -> void:
	auto_level = level
	graphics_changed.emit()
	save()


## 0 = pelna grafika, 1 = bez poswiaty i smug. Plynna kamera zostaje zawsze.
func light_level() -> int:
	match graphics:
		Graphics.FULL:
			return 0
		Graphics.LIGHT:
			return 1
	return auto_level


func smooth_now() -> bool:
	return smooth_motion


func set_frame_rate(fps: int) -> void:
	frame_rate = fps
	_apply_frame_rate()


## Limit dla monitora o danym odswiezaniu. Vsync jest wlaczony, wiec 0 (bez limitu) daje samo odswiezanie.
static func frame_cap(wanted: int, refresh: float) -> int:
	if wanted > 0:
		return wanted
	if refresh > AUTO_LIMIT:
		return roundi(refresh * 0.5)
	return 0


func _apply_frame_rate() -> void:
	Engine.max_fps = frame_cap(frame_rate, DisplayServer.screen_get_refresh_rate())


func save() -> void:
	var cfg := ConfigFile.new()
	for b in BUSES:
		cfg.set_value("sound", b, volumes[b])
	cfg.set_value("display", "screen_shake", screen_shake)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "smooth_motion", smooth_motion)
	cfg.set_value("display", "frame_rate", frame_rate)
	cfg.set_value("display", "graphics", int(graphics))
	cfg.set_value("display", "auto_level", auto_level)
	cfg.set_value("display", "perf_rev", PERF_REV)
	cfg.set_value("input", "vibration", vibration)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("game", "slot", save_slot)
	cfg.set_value("game", "language", language)
	cfg.set_value("game", "tutorial", tutorial)
	cfg.set_value("input", "binds", KeyBindings.serialize())
	cfg.save(PATH)


func _apply_volume(bus: StringName) -> void:
	var i := AudioServer.get_bus_index(bus)
	if i < 0:
		return
	AudioServer.set_bus_mute(i, volumes[bus] <= 0.001)
	AudioServer.set_bus_volume_db(i, linear_to_db(maxf(0.001, volumes[bus])))


func _apply_fullscreen() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	_apply_frame_rate() # okno moglo trafic na inny monitor
