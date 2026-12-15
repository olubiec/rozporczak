extends CanvasLayer

@onready var hydration_bar: ProgressBar = $MarginContainer/VBoxContainer/HydrationRow/HydrationBar
@onready var hydration_label: Label = $MarginContainer/VBoxContainer/HydrationRow/HydrationLabel
@onready var state_label: Label = $MarginContainer/VBoxContainer/StatusRow/StateLabel
@onready var weather_label: Label = $MarginContainer/VBoxContainer/StatusRow/WeatherLabel
@onready var curl_bar: ProgressBar = $MarginContainer/VBoxContainer/CurlBar
@onready var dry_vignette: ColorRect = $DryVignette
@onready var shock_banner: Label = $ShockBanner

var _shock_timer: float = 0.0


func _ready() -> void:
	EventBus.hydration_changed.connect(_on_hydration_changed)
	EventBus.player_state_changed.connect(_on_player_state_changed)
	EventBus.weather_phase_changed.connect(_on_weather_phase_changed)
	EventBus.curl_progress_changed.connect(_on_curl_progress_changed)
	EventBus.player_dehydrated.connect(_on_player_dehydrated)

	curl_bar.visible = false
	shock_banner.visible = false
	dry_vignette.modulate.a = 0.0
	_on_weather_phase_changed(int(WeatherManager.current_phase))


func _process(delta: float) -> void:
	if _shock_timer > 0.0:
		_shock_timer -= delta
		if _shock_timer <= 0.0:
			shock_banner.visible = false


func _on_hydration_changed(current: float, max_value: float) -> void:
	hydration_bar.max_value = max_value
	hydration_bar.value = current
	hydration_label.text = "%d%%" % int(round(current))

	if current < 25.0:
		hydration_bar.modulate = Color(0.95, 0.58, 0.25)
		var dryness := clampf((25.0 - current) / 25.0, 0.0, 1.0)
		dry_vignette.modulate.a = dryness * 0.25
	else:
		hydration_bar.modulate = Color(0.35, 0.80, 0.85)
		dry_vignette.modulate.a = 0.0


func _on_player_state_changed(new_state_name: StringName) -> void:
	state_label.text = "State: %s" % String(new_state_name)


func _on_weather_phase_changed(_phase: int) -> void:
	weather_label.text = "Weather: %s" % WeatherManager.get_phase_label()
	match WeatherManager.current_phase:
		WeatherManager.WeatherPhase.HUMID:
			weather_label.modulate = Color(0.78, 0.95, 0.96)
		WeatherManager.WeatherPhase.DRYING_WARNING:
			weather_label.modulate = Color(0.97, 0.86, 0.45)
		WeatherManager.WeatherPhase.DROUGHT:
			weather_label.modulate = Color(0.95, 0.48, 0.28)


func _on_curl_progress_changed(progress: float) -> void:
	if progress > 0.0 and progress < 1.0:
		curl_bar.visible = true
		curl_bar.value = progress
	else:
		curl_bar.visible = false
		curl_bar.value = 0.0


func _on_player_dehydrated() -> void:
	shock_banner.visible = true
	_shock_timer = 2.2
