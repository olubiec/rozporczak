extends CanvasLayer

var _hide_timer: float = 0.0

@onready var banner: NinePatchRect = $Banner
@onready var title_label: Label = $Banner/TitleLabel
@onready var desc_label: Label = $Banner/DescLabel
@onready var veil: ColorRect = $Veil


func _ready() -> void:
	visible = false
	EventBus.timelapse_requested.connect(_on_timelapse_requested)
	EventBus.timelapse_finished.connect(_on_timelapse_finished)


func _process(delta: float) -> void:
	if _hide_timer > 0.0:
		_hide_timer -= delta
		if _hide_timer <= 0.0:
			visible = false


func _on_timelapse_requested(exposure_level: int) -> void:
	_hide_timer = 0.0
	visible = true
	veil.color = Color(0.18, 0.14, 0.09, 0.38)
	title_label.text = "PRZETRWANIE W BECZULCE (TIMELAPSE)"
	match exposure_level:
		0:
			desc_label.text = "Bezpieczna oslona — wiatr nie siega norki..."
		1:
			desc_label.text = "Czesciowa oslona — podmuchy szarpia mchem..."
		_:
			desc_label.text = "Pelna ekspozycja! Wiatr suszy korone mchu..."


func _on_timelapse_finished(was_blown_away: bool, _target_drop_position: Vector2) -> void:
	visible = true
	if was_blown_away:
		veil.color = Color(0.28, 0.16, 0.08, 0.42)
		title_label.text = "PORWANY PRZEZ WIATR!"
		desc_label.text = "Budzisz sie z dala od norki. Uzyj [Q], by wyczuc baze."
	else:
		veil.color = Color(0.08, 0.16, 0.14, 0.30)
		title_label.text = "POWROT ROSY"
		desc_label.text = "Deszcz nawilzyl kepke. Glony w bazie podrosly."
	_hide_timer = 2.6
