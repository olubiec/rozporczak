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
