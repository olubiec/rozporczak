class_name YearCard
extends CanvasLayer
## Karta po Wielkiej Suszy (SPEC §9): co przetrwalo ten rok. Czas stoi; dowolny przycisk akcji
## (po krotkiej chwili, zeby nie zamknac jej z rozpedu) zaczyna kolejny sezon.

const PANEL := Rect2(40, 14, 240, 152)
const GOLD := Color("FFE36E")
const TEXT := Color("f5e6b8")
const DIM := Color("c9b79a")

var _canvas: _Card
var _rows: Array = []
var _title := ""
var _hint := ""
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


## Co przetrwalo i dlaczego, plus jedna wskazowka (PLAN_MVP 3.6).
func show_result(r: Dictionary) -> void:
	var lost_beds := int(r["beds_before"]) - int(r["beds_after"])
	var beds_why := "none sown" if int(r["beds_before"]) == 0 else (Loc.t("%d dried out") % lost_beds if lost_beds > 0 else "had water")
	var young_why := "pantry ran short" if int(r["lost"]) > 0 else "all fed"
	var res_why := "asleep: hungry" if int(r["residents_fed"]) < int(r["residents"]) else "all fed"
	_title = Loc.t("SEASON %d SURVIVED") % int(r["season"])
	_rows = [
		["Beds", Loc.t("%d of %d - %s") % [int(r["beds_after"]), int(r["beds_before"]), Loc.t(beds_why)]],
		["Young", Loc.t("%d of %d - %s") % [int(r["survivors"]), int(r["colony_before"]), Loc.t(young_why)]],
		["Residents", Loc.t("%d of %d - %s") % [int(r["residents_fed"]), int(r["residents"]), Loc.t(res_why)]],
		["You", "fed" if bool(r["player_fed"]) else "went hungry"],
		["Food left", "%d" % GameState.pantry_total()],
		["Growth stage", "%d" % int(r["instar"])],
		["Score", "%d" % int(r["score"])],
	]
	_hint = str(r["hint"])
	_t = 0.0
	visible = true
	Coop.set_paused(true)
	_canvas.queue_redraw()


func close() -> void:
	visible = false
	Coop.set_paused(false)


func _process(delta: float) -> void:
	if visible:
		_t += delta
		_canvas.queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		return
	# kazdy przycisk: kto nacisnal inny niz podany, zostawal z ciemnym ekranem i myslal, ze dzien nie wstal
	if _t > 1.2 and e.is_pressed() and not e.is_echo() and (e is InputEventKey or e is InputEventJoypadButton or e is InputEventMouseButton or e is InputEventAction):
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
			var y := PANEL.position.y + 30 + 12 * i
			_text(Vector2(PANEL.position.x + 10, y), c._rows[i][0], DIM)
			_text(Vector2(PANEL.position.x, y), c._rows[i][1], TEXT, PANEL.size.x - 10, HORIZONTAL_ALIGNMENT_RIGHT)
		if c._t > 0.15 * (c._rows.size() + 1):
			_text(Vector2(PANEL.position.x, PANEL.end.y - 24), c._hint, Color("9fe6ee"), PANEL.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		if c._t > 1.2:
			_text(Vector2(PANEL.position.x, PANEL.end.y - 6), Loc.t("[%s] a new season begins") % InputPrompts.button_name(&"interact"),
					GOLD if fmod(c._t, 1.0) < 0.7 else DIM, PANEL.size.x, HORIZONTAL_ALIGNMENT_CENTER)

	func _text(at: Vector2, s: String, col: Color, width := -1.0, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
		s = Loc.t(s)
		draw_string(card._font, at, s, align, width, 8, col)
