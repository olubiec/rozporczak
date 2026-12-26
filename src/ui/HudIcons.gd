class_name HudIcons
extends Control
## Ikony HUD (AG-07): pogoda dnia, powod odmowy, oslabienie po glodnej nocy i czas drogi do domu od
## Wysychania. Przerysowuje sie na zdarzeniach; czas drogi liczony 4 razy na sekunde.

const KIT := "res://assets/sprites/ui/kit/"
const FONT := "res://assets/fonts/pixel_8px.fnt"
const WEATHER := {&"rain": "weather_rain", &"dew": "weather_dew", &"wind": "weather_wind", &"drought": "weather_drought"}
## powod odmowy (brush_refused / action_refused) -> ikona
const REFUSALS := {&"quartz": "no_quartz", &"felt_locked": "no_felt", &"shell": "no_shell", &"self": "no_self",
	&"no_support": "no_support", &"empty_hands": "no_empty", &"belly_empty": "no_empty", &"full": "no_full",
	&"no_room": "no_full", &"pantry_full": "no_full", &"light": "weather_humid", &"no_shelter": "map_home"}
const TICK := 0.25

var weather_kind: StringName = &""
var refusal: StringName = &""
## -1: nie pokazywac
var home_s := -1
var hungry := false
## Ile kart ksiegi czeka na przeczytanie.
var fresh := 0
## Od zmierzchu w norce: jak zasnac (stoi, dopoki gracz nie zasnie albo nie wyjdzie).
var sleep_hint := ""

var _refusal_left := 0.0
var _tick := 0.0
var _font: Font
var _tex := {}


func _ready() -> void:
	name = "Icons"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load(FONT)
	weather_kind = WeatherManager.weather_kind
	EventBus.weather_revealed.connect(func(_d, kind: StringName) -> void:
		weather_kind = kind
		queue_redraw())
	EventBus.brush_refused.connect(_on_refused)
	EventBus.action_refused.connect(_on_refused)


func _on_refused(_pos: Vector2, reason: StringName) -> void:
	# powody z lock_region bez wlasnej ikony pokazuja skorupe
	refusal = reason if REFUSALS.has(reason) else &"shell"
	_refusal_left = Tuning.world.refusal_icon_s
	queue_redraw()


func _process(delta: float) -> void:
	if _refusal_left > 0.0:
		_refusal_left -= delta
		if _refusal_left <= 0.0:
			refusal = &""
			queue_redraw()
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = TICK
	var was := [home_s, hungry, sleep_hint, fresh]
	fresh = GameState.herbarium_new.size()
	sleep_hint = _sleep_line()
	hungry = GameState.hunger_left > 0.0
	home_s = _home_seconds()
	if home_s >= 0:
		get_tree().call_group(&"tutorial", &"tell", &"way")
	if was != [home_s, hungry, sleep_hint, fresh] or hungry:
		queue_redraw()


func _sleep_line() -> String:
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p == null or WeatherManager.is_timelapse_active or WeatherManager.sleep_block_reason(p.global_position) != &"":
		return ""
	return Loc.t("Hold [%s] to sleep") % InputPrompts.button_name(&"curl")


## Czas drogi do norki w linii prostej z zapasem; -1 w dzien i w domu.
func _home_seconds() -> int:
	if WeatherManager.current_phase == WeatherManager.WeatherPhase.HUMID:
		return -1
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	var map := get_tree().get_first_node_in_group(&"map_screen") as MapScreen
	if p == null or map == null or WeatherManager.is_in_shelter(p.global_position):
		return -1
	return map.home_seconds()


func _icon(icon: String) -> Texture2D:
	if not _tex.has(icon):
		_tex[icon] = load(KIT + icon + ".png")
	return _tex[icon]


## Ciemne kolko pod ikona, zeby czytala sie na tle mchu.
func _backing(center: Vector2, t: Texture2D) -> void:
	var r := t.get_size().x * 0.5 + 3.0
	draw_circle(center, r + 1.0, Color("c9a06a"))
	draw_circle(center, r, Color(0.07, 0.05, 0.05, 0.92))


func _draw() -> void:
	# pogoda dnia: pod drzazga pogody, po lewej od napisu dnia
	if WEATHER.has(weather_kind):
		var t := _icon(WEATHER[weather_kind])
		draw_texture(t, Vector2(318.0 - t.get_width(), 45))
	if fresh > 0 and _font != null:
		var tb := _icon("book_new")
		draw_texture(tb, Vector2(317.0 - tb.get_width(), 59))
		Badge.paint(self, Vector2(316.0 - tb.get_width() - Badge.width(fresh, _font), 60), fresh, _font)
	if refusal != &"":
		var t2 := _icon(REFUSALS[refusal])
		var at := Vector2(160, 138) - t2.get_size() * 0.5
		_backing(Vector2(160, 138), t2)
		draw_texture(t2, at.round())
		if not str(REFUSALS[refusal]).begins_with("no_"):
			var end := at + t2.get_size()
			draw_line(at.round(), end.round(), Color("ff6a4a"), 1.0)
	if home_s >= 0:
		var t3 := _icon("map_home")
		draw_texture(t3, Vector2(136, 56))
		if _font != null:
			var s := "~%d s" % home_s
			var col := Color("ff7a4a") if WeatherManager.current_phase == WeatherManager.WeatherPhase.DROUGHT else Color("ffc860")
			draw_string(_font, Vector2(137 + t3.get_width() + 1, 64), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("0b0709"))
			draw_string(_font, Vector2(137 + t3.get_width(), 63), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)
	if sleep_hint != "" and _font != null:
		var w := _font.get_string_size(sleep_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
		draw_rect(Rect2(roundf(155.0 - w * 0.5), 116, w + 10.0, 12), Color(0.04, 0.03, 0.05, 0.72))
		draw_string(_font, Vector2(roundf(160.0 - w * 0.5), 125), sleep_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("ffe36e"))
	if hungry:
		var t4 := _icon("no_empty")
		var blink := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.006)
		_backing(Vector2(34, 6) + t4.get_size() * 0.5, t4)
		draw_texture(t4, Vector2(34, 6), Color(1, 1, 1, blink))
