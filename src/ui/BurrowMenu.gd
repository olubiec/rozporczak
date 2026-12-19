class_name BurrowMenu
extends CanvasLayer
## Norka: spizarnia, kolonia i wybor linienia. Pauzuje swiat (spokojny moment po wyprawie).
## Sterowanie: gora/dol wybiera ceche, [E]/[Space] linieje, [Q]/[Esc] zamyka.

const FONT := "res://assets/fonts/pixel_8px.fnt"
const PANEL := Rect2(34, 16, 252, 150)
const INK := Color("F5E6B8")
const INK_DIM := Color(0.92, 0.86, 0.72, 0.45)
const SHADOW := Color(0.08, 0.05, 0.03, 1)

var is_open: bool = false
var _sel: int = 0
var _font: Font
var _root: Control
var _canvas: _MenuCanvas
var _deny: float = 0.0


func _ready() -> void:
	layer = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = load(FONT)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.03, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var panel := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.13, 0.085, 0.05, 0.96)
	sb.border_color = Color(0.66, 0.49, 0.2, 1.0)
	sb.set_border_width_all(1)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(1, 2)
	panel.add_theme_stylebox_override("panel", sb)
	panel.position = PANEL.position
	panel.size = PANEL.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(panel)
	_canvas = _MenuCanvas.new()
	_canvas.menu = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_canvas)
	visible = false
	EventBus.burrow_menu_requested.connect(open)


func open() -> void:
	if is_open:
		return
	is_open = true
	visible = true
	# zaznacz pierwsza ceche, na ktora stac gracza
	_sel = 0
	for i in range(GameState.TRAIT_ORDER.size()):
		if GameState.can_molt(GameState.TRAIT_ORDER[i]):
			_sel = i
			break
	get_tree().paused = true
	_root.scale = Vector2(1, 0.9)
	_root.pivot_offset = Vector2(160, 90)
	create_tween().tween_property(_root, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Juice.tone(0.8, -10.0)
	_canvas.queue_redraw()


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	get_tree().paused = false


func _process(delta: float) -> void:
	if _deny > 0.0:
		_deny = maxf(0.0, _deny - delta)
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event.is_action_pressed(&"move_up"):
		_sel = (_sel + GameState.TRAIT_ORDER.size() - 1) % GameState.TRAIT_ORDER.size()
		Juice.tone(1.1, -14.0)
	elif event.is_action_pressed(&"move_down"):
		_sel = (_sel + 1) % GameState.TRAIT_ORDER.size()
		Juice.tone(1.1, -14.0)
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"curl") or event.is_action_pressed(&"pierce"):
		_try_molt()
	elif event.is_action_pressed(&"sense") or event.is_action_pressed(&"ui_cancel"):
		close()
	else:
		return
	get_viewport().set_input_as_handled()
	_canvas.queue_redraw()


func _try_molt() -> void:
	var t: StringName = GameState.TRAIT_ORDER[_sel]
	if not GameState.can_molt(t):
		_deny = 0.35
		Juice.tone(0.5, -8.0)
		return
	close()
	GameState.molt(t)


# ------------------------------------------------------------------ rysowanie

func draw_into(c: Control) -> void:
	var x0 := PANEL.position.x + 8.0
	var y := PANEL.position.y + 6.0
	_text(c, Vector2(x0, y), "BURROW", Color("FFE36E"))
	_text(c, Vector2(x0 + 44, y), "Instar %d" % GameState.instar, INK)
	var gd := "GREAT DROUGHT NEXT!" if GameState.is_great_drought_next() else "%d rains to Great Drought" % GameState.rains_left()
	_text_right(c, Vector2(PANEL.end.x - 8, y), gd, Color("FF9A6A") if GameState.rains_left() <= 2 else INK_DIM)
	y += 12.0

	# spizarnia
	_text(c, Vector2(x0, y), "Pantry", INK_DIM)
	var px := x0 + 34.0
	for f in [&"algae", &"pollen", &"diatom", &"spore"]:
		_orb(c, Vector2(px + 3, y + 4), GameState.food_color(f))
		_text(c, Vector2(px + 8, y), str(int(GameState.pantry.get(f, 0))), INK)
		px += 26.0
	_text_right(c, Vector2(PANEL.end.x - 8, y), "Colony %d  Eggs %d" % [GameState.colony, GameState.eggs], Color("FFF0C2"))
	y += 13.0
	c.draw_rect(Rect2(x0, y, PANEL.size.x - 16, 1), Color(0.66, 0.49, 0.2, 0.6))
	y += 4.0

	# cechy
	for i in range(GameState.TRAIT_ORDER.size()):
		var t: StringName = GameState.TRAIT_ORDER[i]
		var d: Dictionary = GameState.TRAITS[t]
		var lvl := GameState.trait_level(t)
		var maxed := GameState.is_trait_maxed(t)
		var can := GameState.can_molt(t)
		var row := Rect2(x0 - 3, y - 1, PANEL.size.x - 10, 16)
		if i == _sel:
			var shake := sin(Time.get_ticks_msec() * 0.08) * 2.0 * (_deny / 0.35)
			row.position.x += shake
			c.draw_rect(row, Color(1.0, 0.85, 0.4, 0.16 if can else 0.07))
			c.draw_rect(row, Color(1.0, 0.85, 0.4, 0.7 if can else 0.3), false, 1.0)
		var food: StringName = d["food"]
		var col := GameState.food_color(food)
		_orb(c, Vector2(row.position.x + 7, y + 6), col)
		_text(c, Vector2(row.position.x + 14, y + 2), str(d["name"]), INK if (can or i == _sel) else INK_DIM)
		# pipsy poziomu
		var pip_x := row.position.x + 92.0
		for k in range(int(d["max"])):
			var r := Rect2(pip_x + 6.0 * k, y + 4, 4, 4)
			c.draw_rect(r, Color("FFE36E") if k < lvl else Color(0.3, 0.22, 0.14, 1.0))
		var cost_txt := "MAX" if maxed else "%d/%d" % [int(GameState.pantry.get(food, 0)), GameState.molt_cost(t)]
		_text_right(c, Vector2(row.end.x - 4, y + 2), cost_txt, Color("9CF29A") if can else (INK_DIM if not maxed else Color("FFE36E")))
		if not maxed:
			_orb(c, Vector2(row.end.x - 4 - _w(cost_txt) - 6, y + 6), col)
		y += 17.0

	# opis wybranej cechy
	var st: StringName = GameState.TRAIT_ORDER[_sel]
	var sd: Dictionary = GameState.TRAITS[st]
	_text(c, Vector2(x0, y + 1), str(sd["desc"]), Color("FFF0C2"))
	y += 12.0
	var hint := "[E] MOLT  -  leaves 2 eggs in the old skin" if GameState.can_molt(st) else "Bring more %s home to molt" % str(GameState.FOODS[sd["food"]]["name"]).to_lower()
	_text(c, Vector2(x0, y + 1), hint, Color("9CF29A") if GameState.can_molt(st) else INK_DIM)
	_text_right(c, Vector2(PANEL.end.x - 8, PANEL.end.y - 11), "[Q] back", INK_DIM)


func _w(s: String) -> float:
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if _font != null else 0.0


func _text(c: Control, pos: Vector2, s: String, col: Color) -> void:
	if _font == null:
		return
	c.draw_string(_font, pos + Vector2(1, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, SHADOW)
	c.draw_string(_font, pos + Vector2(0, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


func _text_right(c: Control, pos: Vector2, s: String, col: Color) -> void:
	_text(c, pos - Vector2(_w(s), 0), s, col)


func _orb(c: Control, p: Vector2, col: Color) -> void:
	c.draw_circle(p, 3.0, Color(col.r * 0.35, col.g * 0.35, col.b * 0.35, 1.0))
	c.draw_circle(p, 2.0, col)
	c.draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), Color(1, 1, 1, 0.9))


class _MenuCanvas extends Control:
	var menu: BurrowMenu

	func _draw() -> void:
		if menu != null:
			menu.draw_into(self)
