extends CanvasLayer

const VIAL_TOP_Y := 8.0
const VIAL_MAX_H := 18.0

var _hydration_ratio: float = 1.0
var _vial_base_pos: Vector2 = Vector2.ZERO
var _prompt_timer: float = 0.0
var _raw_prompt: String = ""

@onready var dry_vignette: ColorRect = $DryVignette
@onready var vial_panel: NinePatchRect = $VialPanel
@onready var vial_fill: TextureRect = $VialPanel/VialFill
@onready var vial_meniscus: TextureRect = $VialPanel/VialMeniscus
@onready var vial_label: Label = $VialPanel/VialLabel
@onready var weather_panel: NinePatchRect = $WeatherPanel
@onready var weather_icon: TextureRect = $WeatherPanel/WeatherIcon
@onready var weather_label: Label = $WeatherPanel/WeatherLabel
@onready var inv_panel: NinePatchRect = $InventoryPanel
@onready var algae_count: Label = $InventoryPanel/AlgaeCount
@onready var pollen_count: Label = $InventoryPanel/PollenCount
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
	if vial_meniscus != null and vial_meniscus.visible:
		vial_meniscus.flip_h = fmod(sec * 2.2, 2.0) >= 1.0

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

	var fill_h := VIAL_MAX_H * _hydration_ratio
	var fill_y := VIAL_TOP_Y + (VIAL_MAX_H - fill_h)
	vial_fill.size.y = fill_h
	vial_fill.position.y = fill_y

	if vial_meniscus != null:
		vial_meniscus.visible = fill_h >= 2.0
		vial_meniscus.position.y = fill_y - 1.0

	if dry_vignette.material is ShaderMaterial:
		var dryness := clampf((0.25 - _hydration_ratio) / 0.25, 0.0, 1.0)
		(dry_vignette.material as ShaderMaterial).set_shader_parameter("dryness", dryness)


func _on_weather_phase_changed(phase: int) -> void:
	match phase:
		WeatherManager.WeatherPhase.HUMID:
			weather_icon.texture = load("res://assets/sprites/ui/weather_humid.png")
		WeatherManager.WeatherPhase.DRYING_WARNING:
			weather_icon.texture = load("res://assets/sprites/ui/weather_drying.png")
		WeatherManager.WeatherPhase.DROUGHT:
			weather_icon.texture = load("res://assets/sprites/ui/weather_drought.png")
	var label_txt := WeatherManager.get_phase_label()
	weather_label.text = label_txt
	# Keep WeatherPanel snugly fitted to text width (no wasted blank box)
	var text_w := float(label_txt.length()) * 6.5
	var panel_w := clampf(28.0 + text_w, 60.0, 96.0)
	weather_panel.offset_right = -4.0
	weather_panel.offset_left = -panel_w - 4.0
	weather_label.offset_right = panel_w - 4.0


func _on_inventory_updated(items: Dictionary) -> void:
	algae_count.text = str(int(items.get(&"algae", 0)))
	pollen_count.text = str(int(items.get(&"pollen", 0)))
	if _belly_view != null:
		var cap := GameState.belly_capacity()
		inv_panel.offset_right = inv_panel.offset_left + 8.0 + 8.0 * cap
		_belly_view.queue_redraw()


# ---------------------------------------------------------------- petla: brzuch, okno pogody, sezon

var _belly_view: _BellyView = null
var _phase_bar: _PhaseBar = null
var _season_label: Label = null
var _toast: Label = null
var _toast_timer: float = 0.0
var _toast_queue: Array[Array] = []
var _burrow_menu: BurrowMenu = null


func _build_core_loop_hud() -> void:
	for n in [$InventoryPanel/AlgaeIcon, algae_count, $InventoryPanel/PollenIcon, pollen_count]:
		(n as CanvasItem).visible = false
	inv_panel.offset_top = -18.0
	_belly_view = _BellyView.new()
	_belly_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_belly_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inv_panel.add_child(_belly_view)

	_phase_bar = _PhaseBar.new()
	_phase_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	weather_panel.add_child(_phase_bar)

	var font := load("res://assets/fonts/pixel_8px.fnt") as Font
	_season_label = _mk_label(font, Color("F5E6B8"))
	_season_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_season_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_season_label.offset_left = -140.0
	_season_label.offset_right = -6.0
	_season_label.offset_top = 28.0
	_season_label.offset_bottom = 38.0
	add_child(_season_label)

	_toast = _mk_label(font, Color("FFE36E"))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.offset_left = -130.0
	_toast.offset_right = 130.0
	_toast.offset_top = 44.0
	_toast.offset_bottom = 54.0
	_toast.visible = false
	add_child(_toast)

	_burrow_menu = BurrowMenu.new()
	add_child(_burrow_menu)

	EventBus.food_eaten.connect(func(_f, _n, _c): _belly_view.kick(1.0))
	EventBus.belly_full_bumped.connect(func(): _belly_view.kick(-1.0))
	EventBus.belly_lost.connect(func(n): toast("Lost %d food from your belly..." % n, Color("FF9A6A")))
	EventBus.molted.connect(func(_t, _l): _refresh_season())
	EventBus.colony_changed.connect(func(_c, _e): _refresh_season())
	EventBus.rain_counted.connect(_on_rain_counted)
	EventBus.great_drought_started.connect(func(): toast("THE GREAT DROUGHT! Get home and curl up.", Color("FF9A6A"), 4.5))
	EventBus.great_drought_resolved.connect(_on_great_drought_resolved)
	_refresh_season()
	# onboarding: cel widoczny od pierwszej sekundy
	toast("Stab food with [F] to fill your belly", Color("F5E6B8"), 4.0)
	toast("Bring a full belly home to MOLT and grow", Color("FFE36E"), 4.0)
	EventBus.food_eaten.connect(_on_food_eaten_tip)
	EventBus.weather_phase_changed.connect(_on_phase_tip)


var _tip_full_shown: bool = false


func _on_food_eaten_tip(_f: StringName, n: int, cap: int) -> void:
	if n >= cap and not _tip_full_shown:
		_tip_full_shown = true
		toast("Belly full! Head home - [Q] senses the burrow", Color("FFE36E"), 3.5)


func _on_phase_tip(phase: int) -> void:
	if WeatherManager.great_drought_active:
		return
	match phase:
		WeatherManager.WeatherPhase.DRYING_WARNING:
			toast("Drying! Canopy pollen turns GOLD (x2)... risk it?", Color("FFC860"), 3.5)
		WeatherManager.WeatherPhase.DROUGHT:
			toast("Drought! Curl up [Space] in shelter or dry out", Color("FF7A4A"), 3.5)


func _mk_label(font: Font, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0.141, 0.086, 0.055, 1))
	l.add_theme_constant_override("shadow_offset_x", 1)
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _refresh_season() -> void:
	if _season_label == null:
		return
	var rain_txt := "GREAT DROUGHT" if GameState.is_great_drought_next() else "Rain %d/%d" % [GameState.rains, GameState.great_drought_at]
	var col_txt := ""
	if GameState.colony > 0 or GameState.eggs > 0:
		col_txt = "  Colony %d" % GameState.colony
		if GameState.eggs > 0:
			col_txt += "+%d" % GameState.eggs
	_season_label.text = rain_txt + col_txt


func _on_rain_counted(_rains: int, hatched: int, gathered: Dictionary) -> void:
	_refresh_season()
	if hatched > 0:
		toast("%d eggs hatched in your burrow!" % hatched, Color("FFF0C2"))
	var g := 0
	for k in gathered:
		g += int(gathered[k])
	if g > 0:
		toast("Colony gathered +%d food" % g, Color("9CF29A"))
	if GameState.rains_left() == 2:
		toast("2 rains left before the Great Drought", Color("FF9A6A"))


func _on_great_drought_resolved(r: Dictionary) -> void:
	_refresh_season()
	var msg := "SEASON %d SURVIVED - %d young lived" % [int(r["season"]), int(r["survivors"])]
	if int(r["lost"]) > 0:
		msg += ", %d starved" % int(r["lost"])
	toast(msg, Color("FFE36E"), 5.0)
	toast("Score %d  -  next season is harsher" % int(r["score"]), Color("F5E6B8"), 4.0)


func toast(text: String, col: Color = Color("FFE36E"), dur: float = 3.0) -> void:
	_toast_queue.append([text, col, dur])
	if _toast_timer <= 0.0:
		_next_toast()


func _next_toast() -> void:
	if _toast_queue.is_empty():
		_toast.visible = false
		return
	var t: Array = _toast_queue.pop_front()
	_toast.text = t[0]
	_toast.add_theme_color_override("font_color", t[1])
	_toast_timer = t[2]
	_toast.visible = true
	_toast.scale = Vector2(1.0, 0.2)
	_toast.pivot_offset = Vector2(130, 5)
	create_tween().tween_property(_toast, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _tick_core_hud(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_next_toast()
	if _phase_bar != null:
		_phase_bar.position = Vector2(4, weather_panel.size.y - 4)
		_phase_bar.size = Vector2(weather_panel.size.x - 9, 2)
		_phase_bar.queue_redraw()
	if _belly_view != null:
		_belly_view.danger = _hydration_ratio < 0.3 and not GameState.belly.is_empty()


## Sloty brzucha: kolorowe kesy + puste kolka. Pelny brzuch = sygnal powrotu.
class _BellyView extends Control:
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
			var p := Vector2(8.0 + 8.0 * i, 8.0)
			if _kick < 0.0:
				p.x += sin(t * 70.0) * absf(_kick) * 1.5
			elif i == GameState.belly.size() - 1:
				p.y -= _kick * 3.0
			if i < GameState.belly.size():
				var c := GameState.food_color(GameState.belly[i])
				if danger and i > 0:
					c = c.lerp(Color("ff6a4a"), 0.35 + 0.35 * sin(t * 8.0))
				draw_circle(p, 3.0, Color(c.r * 0.3, c.g * 0.3, c.b * 0.3, 1.0))
				draw_circle(p, 2.5, c)
				draw_rect(Rect2(p + Vector2(-1, -2), Vector2(1, 1)), Color(1, 1, 1, 0.85))
				if i == 0:
					# najglebszy kes: przetrwa wypadek
					draw_rect(Rect2(p + Vector2(-2, 4), Vector2(4, 1)), Color(1, 1, 1, 0.5))
			else:
				draw_arc(p, 2.5, 0.0, TAU, 10, Color(0.92, 0.86, 0.72, 0.35 if not full else 0.6), 1.0)
		if full:
			var a := 0.5 + 0.5 * sin(t * 5.0)
			draw_rect(Rect2(Vector2(3, 2), Vector2(8.0 * cap + 2.0, 13)), Color(1.0, 0.9, 0.45, 0.35 * a), false, 1.0)


## Pasek czasu fazy pogody: ile zostalo do suszy (decyzja "jeszcze jeden kes?").
class _PhaseBar extends Control:
	func _draw() -> void:
		var prog := WeatherManager.get_phase_progress()
		var col := Color("7ed0c8")
		match WeatherManager.current_phase:
			WeatherManager.WeatherPhase.DRYING_WARNING:
				col = Color("ffc860")
			WeatherManager.WeatherPhase.DROUGHT:
				col = Color("ff7a4a")
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.1, 0.07, 0.04, 0.9))
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * (1.0 - prog), size.y)), col)


func _on_curl_progress_changed(progress: float) -> void:
	curl_bar.visible = progress > 0.01
	curl_bar.value = progress * 100.0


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
		prompt_label.text = "[right]%s[/right]" % InputPrompts.format_prompt(_raw_prompt)
