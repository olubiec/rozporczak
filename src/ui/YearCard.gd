class_name YearCard
extends CanvasLayer
## Karta po Wielkiej Suszy (SPEC §9): co przetrwalo ten rok. Czas stoi; dowolny przycisk akcji
## (po krotkiej chwili, zeby nie zamknac jej z rozpedu) zaczyna kolejny sezon.

const PANEL := Rect2(60, 24, 200, 132)
const GOLD := Color("FFE36E")
const TEXT := Color("f5e6b8")
const DIM := Color("c9b79a")

var _canvas: _Card
var _rows: Array = []
var _title := ""
var _t := 0.0
var _font: Font


func _ready() -> void:
	layer = 94
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load("res://assets/fonts/pixel_8px.fnt")
	_canvas = _Card.new()
	_canvas.card = self
	add_child(_canvas)
	EventBus.great_drought_resolved.connect(show_result)


func show_result(r: Dictionary) -> void:
	var beds := 0
	for d in GameState.patches.values():
		beds += int(bool(d.planted) and not bool(d.dead))
	var awake := 0
	for d in GameState.tuns.values():
		awake += int(bool(d.awake))
	_title = "YEAR %d SURVIVED" % int(r["season"])
	_rows = [
		["Growth stage", "%d" % int(r["instar"])],
		["Young that lived", "%d of %d" % [int(r["survivors"]), int(r["colony_before"])]],
		["Food left", "%d" % GameState.pantry_total()],
		["Living beds", "%d" % beds],
		["Residents awake", "%d of %d" % [awake, Tun.ORDER.size()]],
		["Water nearby", "%d" % roundi(WaterSim.total_volume())],
		["Score", "%d" % int(r["score"])],
	]
	_t = 0.0
	visible = true
	get_tree().paused = true
	_canvas.queue_redraw()


func close() -> void:
	visible = false
	get_tree().paused = false


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_canvas.queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	if _t > 1.2 and (e.is_action_pressed(&"interact") or e.is_action_pressed(&"pierce")
			or e.is_action_pressed(&"ui_accept") or e.is_action_pressed(&"pause")):
		close()
	get_viewport().set_input_as_handled()


class _Card extends Node2D:
	var card: YearCard

	func _draw() -> void:
		var c := card
		draw_rect(Rect2(0, 0, 320, 180), Color(0.04, 0.02, 0.03, 0.75))
		draw_rect(PANEL.grow(2), Color("7e5239"))
		draw_rect(PANEL, Color("1e1214"))
		_text(Vector2(PANEL.position.x, PANEL.position.y + 14), c._title, GOLD, PANEL.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		# wiersze wchodza po kolei
		for i in c._rows.size():
			if c._t < 0.15 * (i + 1):
				break
			var y := PANEL.position.y + 32 + 12 * i
			_text(Vector2(PANEL.position.x + 10, y), c._rows[i][0], DIM)
			_text(Vector2(PANEL.position.x, y), c._rows[i][1], TEXT, PANEL.size.x - 10, HORIZONTAL_ALIGNMENT_RIGHT)
		if c._t > 1.2:
			_text(Vector2(PANEL.position.x, PANEL.end.y - 6), "[%s] keep playing" % InputPrompts.button_name(&"interact"),
					GOLD if fmod(c._t, 1.0) < 0.7 else DIM, PANEL.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	func _text(at: Vector2, s: String, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		draw_string(card._font, at, s, align, width, 8, col)
