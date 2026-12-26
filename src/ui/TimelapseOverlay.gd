extends CanvasLayer

var _hide_timer: float = 0.0
var _raw_desc: String = ""
var _flooded_this_cycle: bool = false
var _report: Dictionary = {}
var _night: NightPictures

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
	EventBus.night_resolved.connect(func(r: Dictionary) -> void: _report = r)
	_night = NightPictures.new()
	add_child(_night)


func _process(delta: float) -> void:
	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			visible = false


## Sen (etap 4): lampka gasnie, trzy obrazki nocy, ranek. Baner dopiero na koncu.
func _on_timelapse_requested(_exposure_level: int) -> void:
	_hide_timer = 0.0
	_flooded_this_cycle = false
	visible = true
	veil.color = Color(0.03, 0.04, 0.09, 0.0)
	banner.visible = false
	_night.start(WeatherManager._timelapse_remaining, veil)


func _on_rain_flood_triggered() -> void:
	_flooded_this_cycle = true
	if visible:
		_set_desc("RAINFALL FLOODED THE HOLLOW - swim upward!")


func _on_timelapse_finished(was_blown_away: bool, _target_drop_position: Vector2) -> void:
	visible = true
	banner.visible = true
	_night.stop()
	if was_blown_away:
		veil.color = Color(0.28, 0.16, 0.08, 0.42)
		title_label.text = "BLOWN AWAY!"
		_set_desc("You wake far from home. Press {sense} to sense burrow.")
	else:
		veil.color = Color(0.08, 0.16, 0.14, 0.30)
		title_label.text = "MORNING"
		if _flooded_this_cycle:
			_set_desc("RAINFALL FLOODED THE HOLLOW - swim upward!")
		else:
			_set_desc(night_text(_report))
	_flooded_this_cycle = false
	_hide_timer = Tuning.extras.morning_banner_s


## Co sie stalo w nocy: koszt, odrost, pogoda rano.
func night_text(r: Dictionary) -> String:
	var food := "The night was kind - no food eaten."
	if bool(r.get("hungry", false)):
		food = "Empty pantry - you wake parched."
	elif int(r.get("paid", 0)) > 0:
		food = Loc.t("Night meal: %d from the pantry.") % (int(r["paid"]) + int(r["residents"]) - int(r["residents_hungry"]))
	var morning := "Beds regrew." if int(r.get("regrown", 0)) > 0 else ""
	if GameState.is_great_drought_next():
		morning = Loc.t("Drought: day %d of %d.") % [GameState.drought_day(), Tuning.world.great_drought_length]
	elif GameState.rains_left() == 1:
		morning = "Great Drought tomorrow!"
	return food if morning == "" else "%s %s" % [Loc.t(food), Loc.t(morning)]


func _on_input_device_changed(_device_type: int) -> void:
	if _raw_desc != "":
		desc_label.text = "[center]%s[/center]" % InputPrompts.format_prompt(_raw_desc)


func _set_desc(raw_text: String) -> void:
	_raw_desc = raw_text
	desc_label.text = "[center]%s[/center]" % InputPrompts.format_prompt(_raw_desc)
