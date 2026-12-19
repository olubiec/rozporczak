extends CanvasLayer

var _hide_timer: float = 0.0
var _raw_desc: String = ""
var _flooded_this_cycle: bool = false

@onready var banner: NinePatchRect = $Banner
@onready var title_label: Label = $Banner/TitleLabel
@onready var desc_label: RichTextLabel = $Banner/DescLabel
@onready var veil: ColorRect = $Veil


func _ready() -> void:
	visible = false
	EventBus.timelapse_requested.connect(_on_timelapse_requested)
	EventBus.timelapse_finished.connect(_on_timelapse_finished)
	EventBus.rain_flood_triggered.connect(_on_rain_flood_triggered)
	EventBus.input_device_changed.connect(_on_input_device_changed)


func _process(delta: float) -> void:
	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			visible = false


func _on_timelapse_requested(exposure_level: int) -> void:
	_hide_timer = 0.0
	_flooded_this_cycle = false
	visible = true
	veil.color = Color(0.18, 0.14, 0.09, 0.38)
	title_label.text = "SURVIVING IN TUN"
	match exposure_level:
		0:
			_set_desc("Sheltered - wind cannot reach here.")
		1:
			_set_desc("Partial cover - gusts shake the moss.")
		_:
			_set_desc("Fully exposed - strong winds above!")


func _on_rain_flood_triggered() -> void:
	_flooded_this_cycle = true
	if visible:
		_set_desc("RAINFALL FLOODED THE HOLLOW - swim upward!")


func _on_timelapse_finished(was_blown_away: bool, _target_drop_position: Vector2) -> void:
	visible = true
	if was_blown_away:
		veil.color = Color(0.28, 0.16, 0.08, 0.42)
		title_label.text = "BLOWN AWAY!"
		_set_desc("You wake far from home. Press {sense} to sense burrow.")
	else:
		veil.color = Color(0.08, 0.16, 0.14, 0.30)
		title_label.text = "DEW RETURNS"
		if _flooded_this_cycle:
			_set_desc("RAINFALL FLOODED THE HOLLOW - swim upward!")
		else:
			_set_desc("Moisture soaked the moss. Algae grew.")
	_flooded_this_cycle = false
	_hide_timer = 2.6


func _on_input_device_changed(_device_type: int) -> void:
	if _raw_desc != "":
		desc_label.text = "[center]%s[/center]" % InputPrompts.format_prompt(_raw_desc)


func _set_desc(raw_text: String) -> void:
	_raw_desc = raw_text
	desc_label.text = "[center]%s[/center]" % InputPrompts.format_prompt(_raw_desc)
