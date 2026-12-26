class_name BurrowMenu
extends CanvasLayer
## Norka: spizarnia, kolonia i wybor linienia. Pauzuje swiat (spokojny moment po wyprawie).
## Sterowanie: gora/dol wybiera ceche, [E]/[Space]/A linieje, [Q]/[Esc]/B zamyka.

const FONT := "res://assets/fonts/pixel_8px.fnt"
const PANEL := Rect2(26, 12, 268, 156)
const PANEL_PAD := Vector2(8, 8)  # zapas plotna w teksturze okna (mech, zywica)
const INSIDE_L := 44.0
const INSIDE_R := 276.0
const FOOD_KEYS: Array[StringName] = [&"algae", &"pollen", &"diatom", &"spore"]
const INK := Color("F5E6B8")
const INK_DIM := Color("a58a68")
const GOLD := Color("ffd77a")
const GOOD := Color("b8f08a")
const WARN := Color("FF9A6A")
const SHADOW := Color("0b0709")
const PANEL_TEX := preload("res://assets/sprites/ui/kit/win_burrow.png")
const DIVIDER := preload("res://assets/sprites/ui/kit/divider.png")
const ROW_TEX := preload("res://assets/sprites/ui/kit/row_focus.png")
const ROW_OFF := preload("res://assets/sprites/ui/kit/row_deny.png")
const POINTER := preload("res://assets/sprites/ui/kit/pointer.png")
const ORB := preload("res://assets/sprites/ui/kit/food_orb.png")
const PIP_ON := preload("res://assets/sprites/ui/kit/pip_on.png")
const PIP_OFF := preload("res://assets/sprites/ui/kit/pip_off.png")

var is_open: bool = false
var _sel: int = 0
var _font: Font
var _root: Control
var _canvas: _MenuCanvas
var _deny: float = 0.0
## Gracz nacisnal linienie, a czegos brakuje: zamiast opisu cechy stoi wyjasnienie, jak to zdobyc.
var _how := false
var _stick := StickStepper.new()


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
	var panel := TextureRect.new()
	panel.texture = PANEL_TEX
	panel.position = PANEL.position - PANEL_PAD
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
	_stick = StickStepper.new()
	_how = false
	# zaznacz pierwsza ceche, na ktora stac gracza
	_sel = 0
	for i in range(GameState.TRAIT_ORDER.size()):
		if GameState.can_molt(GameState.TRAIT_ORDER[i]):
			_sel = i
			break
	Coop.set_paused(true)
	_root.scale = Vector2(1, 0.9)
	_root.pivot_offset = Vector2(160, 90)
	create_tween().tween_property(_root, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play(&"menu_open", Juice.tone.bind(0.8, -10.0))
	_canvas.queue_redraw()


func close() -> void:
	if not is_open:
		return
	is_open = false
	Sfx.play(&"menu_close")
	visible = false
	Coop.set_paused(false)


func _process(delta: float) -> void:
	if is_open:
		var s := _stick.step(delta)
		if s.y != 0:
			_move(s.y)
	if _deny > 0.0:
		_deny = maxf(0.0, _deny - delta)
		_canvas.queue_redraw()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if _stick.take(event):
		pass
	elif event.is_action_pressed(&"move_up"):
		_move(-1)
	elif event.is_action_pressed(&"move_down"):
		_move(1)
	# B na padzie to zarazem zwijanie, wiec wyjscie sprawdzamy przed linieniem
	elif event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"sense"):
		close()
	elif event.is_action_pressed(&"interact") or event.is_action_pressed(&"ui_accept"):
		_try_molt()
	else:
		return
	get_viewport().set_input_as_handled()
	_canvas.queue_redraw()


func _move(d: int) -> void:
	_how = false
	_sel = posmod(_sel + d, GameState.TRAIT_ORDER.size())
	Sfx.play(&"ui_move", Juice.tone.bind(1.1, -14.0), Tuning.feel.audio_ui_gap_s)
	_canvas.queue_redraw()


func _try_molt() -> void:
	var t: StringName = GameState.TRAIT_ORDER[_sel]
	if not GameState.can_molt(t):
		_deny = 0.35
		_how = str(GameState.molt_how(t)[0]) != "" and not _how
		Sfx.play(&"refuse", Juice.tone.bind(0.5, -8.0), Tuning.feel.audio_refuse_gap_s)
		return
	Sfx.play(&"ui_click")
	close()
	if Coop.owns_world():
		GameState.molt(t)
	else:
		Coop.lan.ask_own(&"molt", t)


# ------------------------------------------------------------------ rysowanie

func draw_into(c: Control) -> void:
	var y := PANEL.position.y + 12.0
	_text(c, Vector2(INSIDE_L, y), "BURROW", GOLD)
	_text(c, Vector2(INSIDE_L + 46, y), Loc.t("Instar %d") % GameState.instar, INK)
	var left := GameState.rains_left()
	var gd := Loc.t("GREAT DROUGHT %d/%d") % [GameState.drought_day(), Tuning.world.great_drought_length] \
			if GameState.is_great_drought_next() else ("Great Drought tomorrow!" if left == 1 else Loc.t("%d days to Great Drought") % left)
	_text_right(c, Vector2(INSIDE_R, y), gd, WARN if left <= 2 else INK_DIM)
	y += 11.0

	# spizarnia z limitem
	var have := Loc.t("Pantry %d/%d") % [GameState.pantry_total(), GameState.pantry_cap()]
	_text(c, Vector2(INSIDE_L, y), have, WARN if GameState.pantry_space() == 0 else INK_DIM)
	var off := roundi((1.0 - GameState.catchup_factor()) * 100.0)
	if off > 0:
		_text_right(c, Vector2(INSIDE_R, y - 11.0 + 33.0), Loc.t("Moss helps -%d%%") % off, GOOD)
	var px := INSIDE_L + 68.0
	for f in FOOD_KEYS:
		_orb(c, Vector2(px + 4, y + 4), GameState.food_color(f))
		_text(c, Vector2(px + 10, y), str(int(GameState.pantry.get(f, 0))), INK)
		px += 24.0
	if GameState.colony + GameState.eggs > 0:
		var young := Loc.t("Young %d") % GameState.colony
		if GameState.eggs > 0:
			young += "+%d" % GameState.eggs
		_text_right(c, Vector2(INSIDE_R, y), young, INK)
	y += 11.0

	_draw_next_stage(c, y)
	y += 20.0
	c.draw_texture_rect(DIVIDER, Rect2(INSIDE_L, y, 48 * 4, 5), true)
	c.draw_texture_rect_region(DIVIDER, Rect2(INSIDE_L + 192, y, INSIDE_R - INSIDE_L - 192, 5), Rect2(0, 0, INSIDE_R - INSIDE_L - 192, 5))
	y += 5.0

	# cechy
	for i in range(GameState.TRAIT_ORDER.size()):
		var t: StringName = GameState.TRAIT_ORDER[i]
		var d: Dictionary = GameState.TRAITS[t]
		var lvl := GameState.trait_level(t)
		var maxed := GameState.is_trait_maxed(t)
		var can := GameState.can_molt(t)
		var x := INSIDE_L - 3.0
		if i == _sel:
			x += roundf(sin(Time.get_ticks_msec() * 0.08) * 2.0 * (_deny / 0.35))
			c.draw_texture(ROW_TEX if can else ROW_OFF, Vector2(x, y))
			c.draw_texture(POINTER, Vector2(x - 5, y + 4))
		var food: StringName = d["food"]
		var col := GameState.food_color(food)
		_orb(c, Vector2(x + 11, y + 8), col)
		_text(c, Vector2(x + 19, y + 4), str(d["name"]), INK if (can or i == _sel) else INK_DIM)
		# poziom cechy: krople zywicy w dziurkach po korniku
		for k in range(int(d["max"])):
			c.draw_texture(PIP_ON if k < lvl else PIP_OFF, Vector2(x + 104 + 9 * k, y + 5))
		var cost_txt := "MAX" if maxed else "%d/%d" % [int(GameState.pantry.get(food, 0)), int(GameState.molt_needs(t)[food])]
		_text_right(c, Vector2(x + 228, y + 4), cost_txt, GOLD if maxed else (GOOD if can else INK_DIM))
		if not maxed:
			_orb(c, Vector2(x + 228 - _w(cost_txt) - 7, y + 8), col)
		y += 16.0

	# opis wybranej cechy
	var st: StringName = GameState.TRAIT_ORDER[_sel]
	var sd: Dictionary = GameState.TRAITS[st]
	if _how:
		var how := GameState.molt_how(st)
		_text(c, Vector2(INSIDE_L, y + 2), str(how[0]), GOLD)
		_text(c, Vector2(INSIDE_L, y + 12), str(how[1]), GOLD)
		return
	_text(c, Vector2(INSIDE_L, y + 2), Loc.t(str(sd["desc"])).replace("[Q]", "[%s]" % InputPrompts.button_name(&"sense")), INK)
	var hint := GameState.molt_block_reason(st)
	if hint == "":
		var laid := GameState.eggs_for_molt(st)
		hint = Loc.t("[%s] MOLT") % InputPrompts.button_name(&"interact")
		if laid > 0:
			hint += Loc.t(" - %d egg(s)") % laid
	elif str(GameState.molt_how(st)[0]) != "":
		hint = Loc.t("[%s] what is missing?") % InputPrompts.button_name(&"interact")
	_text(c, Vector2(INSIDE_L, y + 12), hint, GOOD if GameState.can_molt(st) else INK_DIM)
	_text_right(c, Vector2(INSIDE_R, y + 12), Loc.t("[%s] back") % InputPrompts.button_name(&"back"), INK_DIM)


## Czyny i jedzenie nastepnego stadium (razem z kosztem wybranej cechy), kazde z ptaszkiem.
func _draw_next_stage(c: Control, y: float) -> void:
	var st := GameState.next_stage()
	if st.is_empty():
		_text(c, Vector2(INSIDE_L, y), "Fully grown", GOLD)
		return
	var x := INSIDE_L
	for g in GameState.stage_gates(st):
		_tick(c, Vector2(x, y), bool(g.done))
		_text(c, Vector2(x + 9, y), str(g.text), GOOD if bool(g.done) else INK)
		x += 9.0 + _w(str(g.text)) + 8.0
	x = INSIDE_L
	y += 10.0
	var need := GameState.molt_needs(GameState.TRAIT_ORDER[_sel])
	for f in FOOD_KEYS:
		if not need.has(f):
			continue
		var got := int(GameState.pantry.get(f, 0))
		var done := got >= int(need[f])
		var s := "%d/%d" % [mini(got, int(need[f])), int(need[f])]
		_tick(c, Vector2(x, y), done)
		_orb(c, Vector2(x + 12, y + 4), GameState.food_color(f))
		_text(c, Vector2(x + 18, y), s, GOOD if done else INK)
		x += 18.0 + _w(s) + 8.0


## Kratka 7x7; spelnione dostaje ptaszka.
func _tick(c: Control, at: Vector2, done: bool) -> void:
	var p := at.round()
	c.draw_rect(Rect2(p + Vector2(0.5, 0.5), Vector2(6, 6)), GOOD if done else INK_DIM, false, 1.0)
	if done:
		c.draw_polyline(PackedVector2Array([p + Vector2(1, 3), p + Vector2(3, 5), p + Vector2(7, 0)]), GOLD, 1.0)


func _w(s: String) -> float:
	s = Loc.t(s)
	return _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x if _font != null else 0.0


func _text(c: Control, pos: Vector2, s: String, col: Color) -> void:
	if _font == null:
		return
	s = Loc.t(s)
	c.draw_string(_font, pos + Vector2(1, 7), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, SHADOW)
	c.draw_string(_font, pos + Vector2(0, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, col)


func _text_right(c: Control, pos: Vector2, s: String, col: Color) -> void:
	_text(c, pos - Vector2(_w(s), 0), s, col)


func _orb(c: Control, p: Vector2, col: Color) -> void:
	c.draw_texture(ORB, (p - Vector2(4, 4)).round(), col.lightened(0.12))


class _MenuCanvas extends Control:
	var menu: BurrowMenu

	func _draw() -> void:
		if menu != null:
			menu.draw_into(self)
