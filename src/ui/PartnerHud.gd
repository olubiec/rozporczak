class_name PartnerHud
extends Control
## Maly wskaznik drugiego gracza (gra we dwoje): wilgoc, brzuch i podpowiedz. Pelny HUD ma pierwszy.

const BAR := Rect2(270, 164, 44, 5)
const BACK := Color(0.04, 0.03, 0.05, 0.72)
const EMPTY := Color(0.36, 0.27, 0.2, 0.9)
const WATER := Color("6fc7e8")
const LOW := Color("ff7a4a")

var _text := ""
var _text_t := 0.0
var _font: Font
var _prompt: RichTextLabel


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font = load("res://assets/fonts/pixel_8px.fnt")
	_prompt = RichTextLabel.new()
	_prompt.bbcode_enabled = true
	_prompt.scroll_active = false
	_prompt.add_theme_font_override("normal_font", _font)
	_prompt.add_theme_font_size_override("normal_font_size", 8)
	_prompt.position = Vector2(164, 150)
	_prompt.size = Vector2(152, 12)
	_prompt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_prompt)
	EventBus.partner_told.connect(_on_told)


func _on_told(what: StringName, args: Array) -> void:
	if what == &"interaction_prompt_changed" and Coop.mode == Coop.Mode.LOCAL:
		_text = str(args[0])
		_text_t = 3.0


func _process(delta: float) -> void:
	visible = is_instance_valid(Coop.partner)
	if not visible:
		_text = ""
		return
	_text_t -= delta
	if _text_t <= 0.0:
		_text = ""
	var shown := "" if _text == "" else "[right][bgcolor=#0a080db8] %s [/bgcolor][/right]" % InputPrompts.format_prompt(_text)
	if _prompt.text != shown:
		_prompt.text = shown
	queue_redraw()


func _draw() -> void:
	var p := Coop.partner
	if not is_instance_valid(p):
		return
	draw_rect(BAR.grow(2.0), BACK)
	draw_rect(Rect2(BAR.position - Vector2(18, 2), Vector2(16, 9)), BACK)
	draw_string(_font, BAR.position + Vector2(-16, 6), "P2", HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Tuning.coop.partner_tint.clamp())
	var k := clampf(p.hydration / maxf(1.0, p.max_hydration), 0.0, 1.0)
	draw_rect(Rect2(BAR.position, Vector2(roundf(BAR.size.x * k), BAR.size.y)), WATER if k > 0.3 else LOW)
	var food: Array = GameState.bellies[1]
	draw_rect(Rect2(BAR.position + Vector2(-1, 8), Vector2(GameState.belly_capacity() * 5.0 + 1.0, 5)), BACK)
	for i in GameState.belly_capacity():
		var at := BAR.position + Vector2(i * 5.0, 9.0)
		draw_rect(Rect2(at, Vector2(4, 3)), GameState.food_color(food[i]) if i < food.size() else EMPTY)
