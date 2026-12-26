extends CanvasLayer

const KIT := "res://assets/sprites/ui/kit/"
const SHADOW := Color("0b0709")
const CORES := {0: "core_humid", 1: "core_drying", 2: "core_drought"}
const RING_COLORS := {0: Color("62d0d8"), 1: Color("ffc860"), 2: Color("ff7a3a")}
## lustro wody w dziupli pniaka: y pelnej i pustej (piksele tekstury 50 px)
const WATER_TOP := 18.0
const WATER_BOTTOM := 42.0

var _hydration_ratio: float = 1.0
var _shown_ratio: float = 1.0
var _vial_base_pos: Vector2 = Vector2.ZERO
var _prompt_timer: float = 0.0
var _raw_prompt: String = ""

@onready var dry_vignette: ColorRect = $DryVignette
@onready var vial_panel: Control = $VialPanel
@onready var vial_fill: TextureRect = $VialPanel/VialFill
@onready var vial_crack: TextureRect = $VialPanel/Crack
@onready var vial_label: Label = $VialPanel/VialLabel
@onready var weather_panel: NinePatchRect = $WeatherPanel
@onready var weather_slice: TextureRect = $WeatherPanel/Slice
@onready var weather_ring: TextureRect = $WeatherPanel/Slice/Ring
@onready var weather_icon: TextureRect = $WeatherPanel/Slice/WeatherIcon
@onready var weather_label: Label = $WeatherPanel/WeatherLabel
@onready var inv_panel: NinePatchRect = $InventoryPanel
@onready var curl_bar: ProgressBar = $CurlBar
@onready var prompt_label: RichTextLabel = $PromptLabel


func _ready() -> void:
	_vial_base_pos = vial_panel.position
	curl_bar.visible = false
	prompt_label.text = ""

	EventBus.hydration_changed.connect(_on_hydration_changed)
	EventBus.weather_phase_changed.connect(_on_weather_phase_changed)
	EventBus.inventory_updated.connect(_on_inventory_updated)
	EventBus.curl_progress_changed.connect(_on_curl_progress_changed)
	EventBus.interaction_prompt_changed.connect(_on_prompt_changed)
	EventBus.input_device_changed.connect(_on_input_device_changed)

	_on_weather_phase_changed(int(WeatherManager.current_phase))
	_build_core_loop_hud()
	_on_inventory_updated(GameState.inventory)


func _process(delta: float) -> void:
	var sec := Time.get_ticks_msec() * 0.001
	# poziom plynu dogania stan i lekko faluje
	_shown_ratio = lerpf(_shown_ratio, _hydration_ratio, 1.0 - exp(-7.0 * delta))
	vial_fill.visible = _shown_ratio > 0.01
	(vial_fill.material as ShaderMaterial).set_shader_parameter(&"level", lerpf(WATER_BOTTOM, WATER_TOP, _shown_ratio) / 50.0)
	for k in _pits.size():
		_pits[k].visible = _shown_ratio > 1.0 - 0.25 * float(k + 1)
	vial_crack.visible = _hydration_ratio < 0.3
	_update_wood()

	if _hydration_ratio < 0.25:
		var t := sec * 30.0
		vial_panel.position = _vial_base_pos + Vector2(sin(t) * 1.2, cos(t * 1.4) * 0.8)
		var pulse := 0.5 + 0.5 * sin(sec * 8.0)
		vial_label.modulate = Color(1.0, 0.45 + pulse * 0.35, 0.35 + pulse * 0.35, 1.0)
	else:
		vial_panel.position = _vial_base_pos
		vial_label.modulate = Color(1, 1, 1, 1)

	_tick_core_hud(delta)
	if _prompt_timer > 0.0:
		_prompt_timer -= delta
		if _prompt_timer <= 0.0:
			_raw_prompt = ""
			prompt_label.text = ""


func _on_hydration_changed(current: float, max_value: float) -> void:
	_hydration_ratio = clampf(current / maxf(1.0, max_value), 0.0, 1.0)
	vial_label.text = "%d%%" % int(round(_hydration_ratio * 100.0))

	if dry_vignette.material is ShaderMaterial:
		var dryness := clampf((0.25 - _hydration_ratio) / 0.25, 0.0, 1.0)
		(dry_vignette.material as ShaderMaterial).set_shader_parameter("dryness", dryness)


func _on_weather_phase_changed(phase: int) -> void:
	# w Wielkiej Suszy takze w dzien jest sucho
	var look := maxi(phase, 1) if WeatherManager.great_drought_active else phase
	weather_icon.texture = load(KIT + str(CORES.get(look, "core_humid")) + ".png")
	(weather_ring.material as ShaderMaterial).set_shader_parameter(&"tint", RING_COLORS.get(look, RING_COLORS[0]))
	var label_txt := Loc.t(WeatherManager.get_phase_label())
	weather_label.text = label_txt
	# Keep WeatherPanel snugly fitted to text width (no wasted blank box)
	var text_w := weather_label.get_theme_font(&"font").get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	var panel_w := 26.0 + text_w
	weather_panel.offset_right = -4.0
	weather_panel.offset_left = -panel_w - 4.0
	weather_label.offset_right = panel_w - 4.0
	_place_season()


func _on_inventory_updated(_items: Dictionary) -> void:
	if _belly_view != null:
		var cap := GameState.belly_capacity()
		if cap != _twig_cap:
			_twig_cap = cap
			var n := "belly_%d" % clampi(cap, 3, 7)
			inv_panel.texture = load(KIT + n + ".png")
			(inv_panel.material as ShaderMaterial).set_shader_parameter(&"dry_tex", load(KIT + n + "_dry.png"))
			inv_panel.size = inv_panel.texture.get_size()
		_belly_view.queue_redraw()


# ---------------------------------------------------------------- petla: brzuch, okno pogody, sezon

var _belly_view: _BellyView = null
var _curl_fill: TextureRect = null
var _pits: Array[ColorRect] = []
var _twig_cap := 0
var _game_menu: GameMenu = null
var _season_label: Label = null
var _toast: Label = null
var _toast_timer: float = 0.0
var _toast_queue: Array[Array] = []
var _burrow_menu: BurrowMenu = null
## s: tyle komunikaty czekaja (INF przez cala noc, potem czas porannego banera).
var _toast_hold: float = 0.0


func _build_core_loop_hud() -> void:
	_belly_view = _BellyView.new()
	_belly_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_belly_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_panel.add_child(_belly_view)

	# trzy jamki w pniaku swieca od dolu: 25 / 50 / 75 %
	for k in 3:
		var pit := ColorRect.new()
		pit.color = Color("9fe6ee")
		pit.size = Vector2.ONE
		pit.position = Vector2(22, int(17 + 26 * (k + 1) / 4.0))
		pit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vial_panel.add_child(pit)
		_pits.append(pit)

	var font := load("res://assets/fonts/pixel_8px.fnt") as Font
	add_to_group(&"hud")
	EventBus.timelapse_requested.connect(_on_night_started)
	EventBus.timelapse_finished.connect(_on_night_ended)
	_season_label = _mk_label(font, Color("F5E6B8"))
	_season_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_season_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_season_label.offset_left = -140.0
	_season_label.offset_right = -6.0
	add_child(_season_label)

	_toast = _mk_label(font, Color("FFE36E"))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -130.0
	_toast.offset_right = 130.0
	_toast.offset_top = 44.0
	_toast.offset_bottom = 56.0
	_toast.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast.add_theme_stylebox_override("normal", _backing())
	_toast.visible = false
	add_child(_toast)

	add_child(Tutorial.new()) # pod ikonami odmowy i napisem o spaniu
	add_child(HudIcons.new())
	add_child(PartnerHud.new())

	_burrow_menu = BurrowMenu.new()
	add_child(_burrow_menu)

	_curl_fill = TextureRect.new()
	_curl_fill.texture = AtlasTexture.new()
	(_curl_fill.texture as AtlasTexture).atlas = load(KIT + "curl_fill.png")
	_curl_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curl_bar.add_child(_curl_fill)

	var map := MapScreen.new()
	map.name = "MapScreen"
	_game_menu = GameMenu.new()
	_game_menu.name = "GameMenu"
	add_child(_game_menu)
	add_child(map)  # po menu: dostaje wejscie pierwsza, wiec Esc zamyka mape, a nie otwiera pauzy
	var card := YearCard.new()
	card.name = "YearCard"
	add_child(card)

	EventBus.food_eaten.connect(func(_f, _n, _c): _belly_view.kick(1.0))
	EventBus.belly_full_bumped.connect(func(): _belly_view.kick(-1.0))
	EventBus.belly_lost.connect(func(n): toast(Loc.t("Lost %d food from your belly...") % n, Color("FF9A6A")))
	EventBus.molted.connect(func(_t, _l): _refresh_season())
	EventBus.colony_changed.connect(func(_c, _e): _refresh_season())
	EventBus.weather_revealed.connect(_on_weather_revealed)
	EventBus.rain_counted.connect(_on_rain_counted)
	EventBus.great_drought_started.connect(func(): toast("THE GREAT DROUGHT has begun", Color("FF9A6A"), 4.5))
	EventBus.great_drought_resolved.connect(_on_great_drought_resolved)
	_refresh_season()
	# onboarding: cel widoczny od pierwszej sekundy
	_start_tips.call_deferred()  # po wczytaniu zapisu: kto juz to widzial, nie widzi drugi raz
	EventBus.food_eaten.connect(_on_food_eaten_tip)
	EventBus.weather_phase_changed.connect(_on_phase_tip)
	EventBus.way_blocked.connect(func(soft: bool) -> void:
		if soft:
			tip(&"blocked", Loc.t("Too tight. Dig the yellow edge with [%s]") % InputPrompts.button_name(&"dig"))
		else:
			tip(&"blocked_hard", "Pale edge is too hard. Look for another way", Color("bfe6ff")))
	EventBus.patch_seedling_ready.connect(func(_i: int, _p: Vector2) -> void:
		tip(&"last_bite", Loc.t("One bite left: a seedling. Press [%s] to take it, or let it regrow") % InputPrompts.button_name(&"interact"), Color("9CF29A")))


## Podpowiedz raz na przebieg gry. False, gdy juz byla.
func tip(id: StringName, text: String, col := Color("F5E6B8"), dur := 4.0) -> bool:
	if GameState.tips.has(id):
		return false
	GameState.tips[id] = true
	toast(text, col, dur)
	return true


func _start_tips() -> void:
	if Settings.tutorial:
		return # te same rzeczy, po kolei, mowi Tutorial
	tip(&"food", Loc.t("Stab food with [%s] to fill your belly") % InputPrompts.button_name(&"pierce"))
	tip(&"molt", "Bring food home. The burrow shows how to MOLT", Color("FFE36E"))


func _on_food_eaten_tip(_f: StringName, n: int, cap: int) -> void:
	if not Settings.tutorial:
		tip(&"dig", Loc.t("Hold [%s] to dig, [%s] to build") % [InputPrompts.button_name(&"dig"), InputPrompts.button_name(&"pile")])
	if n >= cap:
		tip(&"full", Loc.t("Belly full! Head home - [%s] senses the burrow") % InputPrompts.button_name(&"sense"), Color("FFE36E"), 3.5)


const WEATHER_LINES := {&"rain": "Morning rain - pools fill up", &"dew": "Morning dew - a little water",
	&"wind": "Windy day - puddles dry faster"}


func _on_weather_revealed(_day: int, kind: StringName) -> void:
	_on_weather_phase_changed(int(WeatherManager.current_phase))
	_refresh_season()
	if _day > 0:  # pierwszego ranka pierwszenstwo maja podpowiedzi
		if GameState.drought_day() > 0:
			toast(Loc.t("Day %d of %d of the Great Drought: no rain") % [GameState.drought_day(), Tuning.world.great_drought_length], Color("FFC860"), 3.0)
		else:
			toast(str(WEATHER_LINES.get(kind, "")), Color("9fe6ee"), 3.0)
		tip(&"map", Loc.t("[%s] opens the map") % KeyBindings.label(&"map", InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD, int(InputPrompts.current_device)))


func _on_phase_tip(phase: int) -> void:
	if WeatherManager.great_drought_active:
		# susza tez ma zmierzch i noc: bez tego nie wiadomo, kiedy mozna spac
		if phase != WeatherManager.WeatherPhase.HUMID:
			toast(Loc.t("Dusk. In a burrow hold [%s] to sleep") % InputPrompts.button_name(&"curl"), Color("FFC860"), 3.0)
		return
	match phase:
		WeatherManager.WeatherPhase.DRYING_WARNING:
			if not tip(&"drying", "Drying! Canopy pollen turns GOLD (x2)... risk it?", Color("FFC860")):
				toast("Dusk - pollen turns gold", Color("FFC860"), 2.0)
			tip(&"sleep", Loc.t("Night comes. In a burrow hold [%s] to sleep") % InputPrompts.button_name(&"curl"), Color("FFE36E"))
		WeatherManager.WeatherPhase.DROUGHT:
			if not tip(&"drought", Loc.t("Drought! Get to a burrow and hold [%s] to sleep") % InputPrompts.button_name(&"curl"), Color("FF7A4A")):
				toast("Drought! Get home", Color("FF7A4A"), 2.0)


## Ciemny podklad pod tekst: czyta sie na jasnym i na ciemnym mchu.
func _backing() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.04, 0.03, 0.05, 0.72)
	s.set_corner_radius_all(2)
	s.anti_aliasing = false
	return s


func _mk_label(font: Font, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", SHADOW)
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Zmiana jezyka: szerokosc drewienka i napis dnia licza sie od nowa.
func _notification(what: int) -> void:
	if what == NOTIFICATION_TRANSLATION_CHANGED and is_node_ready():
		_on_weather_phase_changed(WeatherManager.current_phase)
		_refresh_season()


func _refresh_season() -> void:
	if _season_label == null:
		return
	var rain_txt := Loc.t("Drought %d/%d") % [GameState.drought_day(), Tuning.world.great_drought_length] if GameState.is_great_drought_next() \
			else Loc.t("Day %d/%d %s") % [GameState.rains + 1, GameState.great_drought_at + 1, Loc.t(WeatherManager.weather_kind)]
	var col_txt := ""
	if GameState.colony > 0 or GameState.eggs > 0:
		col_txt = Loc.t("  Colony %d") % GameState.colony
		if GameState.eggs > 0:
			col_txt += "+%d" % GameState.eggs
	_season_label.text = rain_txt + col_txt
	_place_season()


## Napis sezonu stoi tuz pod drzazga pogody; dluzszy schodzi pod plaster galazki.
func _place_season() -> void:
	if _season_label == null:
		return
	var w := _season_label.get_theme_font(&"font").get_string_size(_season_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
	_season_label.offset_top = 25.0 if w < weather_panel.size.x - 9.0 else 34.0
	_season_label.offset_bottom = _season_label.offset_top + 10.0


## Drewno HUD schnie i nasiaka razem z mchem w swiecie.
func _update_wood() -> void:
	var world := get_parent() as MossCrossSection
	var d := world.dryness if world != null else 0.0
	for n: CanvasItem in [$VialPanel/Stump, weather_panel, weather_slice, inv_panel]:
		(n.material as ShaderMaterial).set_shader_parameter(&"dry", smoothstep(0.1, 0.9, d))
	(weather_ring.material as ShaderMaterial).set_shader_parameter(&"left", 1.0 - WeatherManager.get_phase_progress())


func _on_rain_counted(_rains: int, hatched: int, gathered: Dictionary) -> void:
	_refresh_season()
	if hatched > 0:
		toast(Loc.t("%d eggs hatched in your burrow!") % hatched, Color("FFF0C2"))
	var g := 0
	for k in gathered:
		g += int(gathered[k])
	if g > 0:
		toast(Loc.t("Colony gathered +%d food") % g, Color("9CF29A"))
	if GameState.rains_left() == 2:
		toast("2 rains left before the Great Drought", Color("FF9A6A"))


func _on_great_drought_resolved(r: Dictionary) -> void:
	_refresh_season()
	var msg := Loc.t("SEASON %d SURVIVED - %d young lived") % [int(r["season"]), int(r["survivors"])]
	if int(r["lost"]) > 0:
		msg += Loc.t(", %d starved") % int(r["lost"])
	toast(msg, Color("FFE36E"), 5.0)
	toast(Loc.t("Score %d  -  next season is harsher") % int(r["score"]), Color("F5E6B8"), 4.0)


func toast(text: String, col: Color = Color("FFE36E"), dur: float = 3.0) -> void:
	_toast_queue.append([text, col, dur])
	if _toast_timer <= 0.0 and _toast_hold <= 0.0:
		_next_toast()


## Noc: obrazki i poranny baner maja ekran dla siebie, komunikaty ida po nich.
func _on_night_started(_exposure: int) -> void:
	_toast_hold = INF
	_toast_timer = 0.0
	_toast.visible = false


func _on_night_ended(_blown: bool, _pos: Vector2) -> void:
	_toast_hold = Tuning.extras.morning_banner_s


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast.visible = false
		return
	var t: Array = _toast_queue.pop_front()
	_toast.text = Loc.t(t[0])
	# podklad tak szeroki jak tekst
	var half := ceilf(_toast.get_theme_font(&"font").get_string_size(_toast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x * 0.5) + 5.0
	_toast.offset_left = -half
	_toast.offset_right = half
	_toast.add_theme_color_override("font_color", t[1])
	_toast_timer = t[2]
	_toast.visible = true
	_toast.scale = Vector2(1.0, 0.2)
	_toast.pivot_offset = Vector2(half, 6)
	create_tween().tween_property(_toast, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tick_core_hud(delta: float) -> void:
	if _toast_hold > 0.0:
		_toast_hold -= delta
		if _toast_hold <= 0.0:
			_next_toast()
	elif _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_next_toast()
	if _hydration_ratio < 0.4:
		tip(&"thirst", "Drying out! Drink from a pool or rest at home", Color("9fe6ee"))
	if not GameState.seedling.is_empty() and not Settings.tutorial:
		tip(&"plant", Loc.t("Plant the seedling near water with [%s]") % InputPrompts.button_name(&"interact"), Color("9CF29A"))
	if _belly_view != null:
		_belly_view.danger = _hydration_ratio < 0.3 and not GameState.belly.is_empty()


## Sloty brzucha: kolorowe kesy + puste kolka. Pelny brzuch = sygnal powrotu.
class _BellyView extends Control:
	const FULL := preload("res://assets/sprites/ui/kit/food_orb.png")
	var _kick: float = 0.0
	var danger: bool = false

	func kick(v: float) -> void:
		_kick = v

	func _process(delta: float) -> void:
		if absf(_kick) > 0.0 or danger:
			_kick = move_toward(_kick, 0.0, delta * 4.0)
			queue_redraw()

	func _draw() -> void:
		var cap := GameState.belly_capacity()
		var t := Time.get_ticks_msec() * 0.001
		var full := GameState.is_belly_full()
		for i in range(cap):
			var p := Vector2(10.0 + 11.0 * i, 11.0)
			if _kick < 0.0:
				p.x += sin(t * 70.0) * absf(_kick) * 1.5
			elif i == GameState.belly.size() - 1:
				p.y -= _kick * 3.0
			if i < GameState.belly.size():
				var c := GameState.food_color(GameState.belly[i])
				if danger and i > 0:
					c = c.lerp(Color("ff6a4a"), 0.35 + 0.35 * sin(t * 8.0))
				draw_texture(FULL, (p - Vector2(4, 4)).round(), c.lightened(0.12))
				if i == 0:
					# najglebszy kes: przetrwa wypadek
					draw_rect(Rect2(p + Vector2(-1, 5), Vector2(3, 1)), Color("ffd77a"))
		if full:
			var a := 0.5 + 0.5 * sin(t * 5.0)
			for i in range(cap):
				draw_arc(Vector2(10.5 + 11.0 * i, 11.5), 5.0, 0.0, TAU, 12, Color(1.0, 0.85, 0.45, 0.75 * a), 1.0)


func _on_curl_progress_changed(progress: float) -> void:
	curl_bar.visible = progress > 0.01
	curl_bar.value = progress * 100.0
	# zywica rozlewa sie od srodka na boki
	var w := roundf(43.0 * clampf(progress, 0.0, 1.0)) * 2.0
	(_curl_fill.texture as AtlasTexture).region = Rect2(43.0 - w * 0.5, 0, maxf(w, 1.0), 3)
	_curl_fill.size = Vector2(w, 3)
	_curl_fill.position = Vector2(48.0 - w * 0.5, 4)


func _on_prompt_changed(text: String) -> void:
	_raw_prompt = text
	_render_prompt()
	_prompt_timer = 3.0 if text != "" else 0.0


func _on_input_device_changed(_device_type: int) -> void:
	if _raw_prompt != "":
		_render_prompt()


func _render_prompt() -> void:
	if _raw_prompt == "":
		prompt_label.text = ""
	else:
		prompt_label.text = "[right][bgcolor=#0a080db8] %s [/bgcolor][/right]" % InputPrompts.format_prompt(_raw_prompt)
