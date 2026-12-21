class_name BurrowMenu
extends CanvasLayer
## Norka: spizarnia, kolonia i wybor linienia. Pauzuje swiat (spokojny moment po wyprawie).
## Sterowanie: gora/dol wybiera ceche, [E]/[Space] linieje, [Q]/[Esc] zamyka.

const FONT := "res://assets/fonts/pixel_8px.fnt"
const PANEL := Rect2(34, 16, 252, 150)
const INK := Color("F5E6B8")
const INK_DIM := Color(0.92, 0.86, 0.72, 0.45)
const SHADOW := Color("050e10")
const LINE := Color("4aa581")
const PANEL_TEX := preload("res://assets/sprites/ui/kit/panel.png")
const DIVIDER := preload("res://assets/sprites/ui/kit/divider.png")
const ROW_TEX := preload("res://assets/sprites/ui/kit/button_focus.png")
const ROW_OFF := preload("res://assets/sprites/ui/kit/button_disabled.png")
const POINTER := preload("res://assets/sprites/ui/kit/pointer.png")
const PIP := preload("res://assets/sprites/ui/kit/food_vesicle.png")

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
	var panel := NinePatchRect.new()
	panel.texture = PANEL_TEX
	for side in 4:
		panel.set_patch_margin(side, 8)
	panel.axis_stretch_horizontal = NinePatchRect.AXIS_STRETCH_MODE_TILE
	panel.axis_stretch_vertical = NinePatchRect.AXIS_STRETCH_MODE_TILE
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
	c.draw_texture_rect(DIVIDER, Rect2(x0, y - 2, 48 * 4, 5), true)
	c.draw_texture_rect_region(DIVIDER, Rect2(x0 + 192, y - 2, PANEL.size.x - 16 - 192, 5), Rect2(0, 0, PANEL.size.x - 16 - 192, 5))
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
			_box(c, ROW_TEX if can else ROW_OFF, row.grow_individual(0, 0, 0, 1))
			c.draw_texture(POINTER, Vector2(row.position.x - 6, y + 2).round())
		var food: StringName = d["food"]
		var col := GameState.food_color(food)
		_orb(c, Vector2(row.position.x + 7, y + 6), col)
		_text(c, Vector2(row.position.x + 14, y + 2), str(d["name"]), INK if (can or i == _sel) else INK_DIM)
		# pipsy poziomu
		var pip_x := row.position.x + 92.0
		for k in range(int(d["max"])):
			var r := Rect2(pip_x + 6.0 * k, y + 4, 4, 4)
			c.draw_rect(r, SHADOW)
			c.draw_rect(r.grow(-1.0) if k >= lvl else Rect2(r.position, Vector2(3, 3)), Color("FFE36E") if k < lvl else Color("1d5a4c"))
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


## 9-latka z zestawu UI (margines 7) rysowana na plotnie menu.
func _box(c: Control, tex: Texture2D, r: Rect2) -> void:
	var sb := StyleBoxTexture.new()
	sb.texture = tex
	sb.set_texture_margin_all(7)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	c.draw_style_box(sb, r)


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
	c.draw_texture(PIP, (p - Vector2(5, 4)).round(), col.lightened(0.12))


class _MenuCanvas extends Control:
	var menu: BurrowMenu

	func _draw() -> void:
		if menu != null:
			menu.draw_into(self)
