class_name HerbariumPage
extends Control
## Ksiega mchu w menu: zakladki dzialow u gory, po lewej karty dzialu (mieszcza sie bez przewijania),
## po prawej szerokie zdjecie z gry i opis. Gora / dol wybiera karte, lewo / prawo albo LB / RB dzial.
## Nieprzeczytana karta ma kropke na liscie i na zakladce; gasnie, gdy gracz ja otworzy.

const FRAME := preload("res://assets/sprites/ui/kit/win_burrow.png")
const FRAME_RECT := Rect2(0, 10, 320, 168)
const PHOTOS := "res://assets/sprites/ui/codex/"
## Krotkie nazwy na zakladki, w kolejnosci Herbarium.GROUPS.
const TABS := {&"food": "Food", &"life": "Life", &"places": "Places", &"sky": "Sky", &"skill": "Days"}
const TAB_SIZE := Vector2(56, 17)
const TAB_STEP := 59.0
const LIST := Rect2(18, 41, 97, 112)
const ROW := 14.0
const PHOTO := Rect2(121, 40, 176, 50)
const LINE_H := 9.0
const GOLD := Color("ffd77a")
const TEXT := Color("f5e6b8")
const DIM := Color("a58a68")
const FRESH := Color("9cf29a")

var cards: Array[Button] = []
var tabs: Array[Button] = []
var picked := 0
var _groups: Array = Herbarium.GROUPS.keys()
var _photo: TextureRect
var _unknown: Label
var _chapter: Label
var _count: Label
var _name: Label
var _found: Label
var _quote: Label
var _body: Label
var _back: Label
var _marks: Control
## Karta otwarta teraz byla nowa: napis NEW zostaje, dopoki gracz na nia patrzy.
var _was_new := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chapter = _label("", Rect2(20, 28, 70, 10), Color("d99a55"))
	_count = _label("", Rect2(74, 28, 40, 10), DIM)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_photo = TextureRect.new()
	_photo.position = PHOTO.position
	_photo.size = PHOTO.size
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo)
	_unknown = _label("?", Rect2(PHOTO.position + Vector2(0, 20), Vector2(PHOTO.size.x, 10)), DIM)
	_unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_name = _label("", Rect2(PHOTO.position.x - 1, 28, 110, 10), GOLD)
	_found = _label("", Rect2(PHOTO.end.x - 80, 28, 80, 10), DIM)
	_found.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_quote = _label("", Rect2(PHOTO.position.x, 92, PHOTO.size.x, 10), Color("cfe8a0"), true)
	_body = _label("", Rect2(PHOTO.position.x, 103, PHOTO.size.x, 54), TEXT, true)
	var total := _label(Loc.t("Moss Book  %d of %d") % [GameState.herbarium.size(), Herbarium.CARDS.size()], Rect2(182, 171, 130, 9), DIM)
	total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_back = _label("", Rect2(8, 171, 160, 9), DIM)
	_name_back()
	EventBus.input_device_changed.connect(func(_d: int) -> void: _name_back())
	for k in _groups.size():
		var t := Button.new()
		t.text = TABS[_groups[k]]
		t.theme_type_variation = &"TabButton"
		t.toggle_mode = true
		t.focus_mode = Control.FOCUS_NONE # zakladki zmienia lewo / prawo, fokus zostaje na kartach
		t.position = Vector2(13.0 + TAB_STEP * k, 1)
		t.pressed.connect(open_group.bind(k))
		add_child(t)
		t.size = TAB_SIZE
		tabs.append(t)
	_build_list()
	_marks = Control.new()
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	add_child(_marks)
	pick.call_deferred(_first_card())


## Ksiega otwiera sie na pierwszej nowej karcie, a gdy nic nowego nie ma, na pierwszej.
func _first_card() -> int:
	for i in Herbarium.CARDS.size():
		if Herbarium.is_new(Herbarium.CARDS[i][0]):
			return i
	return 0


func _name_back() -> void:
	var pad := InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD
	_back.text = Loc.t("[%s] back   %s chapter") % [InputPrompts.button_name(&"back"), "[LB] [RB]" if pad else "[<] [>]"]


func _process(_delta: float) -> void:
	if GameState.herbarium_new.size() > 0:
		_marks.queue_redraw() # kropki pulsuja


func _input(e: InputEvent) -> void:
	var d := 0
	var pad := e as InputEventJoypadButton
	if e.is_action_pressed(&"ui_left"):
		d = -1
	elif e.is_action_pressed(&"ui_right"):
		d = 1
	elif pad != null and pad.pressed and pad.button_index == JOY_BUTTON_LEFT_SHOULDER:
		d = -1
	elif pad != null and pad.pressed and pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
		d = 1
	if d != 0:
		open_group(posmod(group_of(picked) + d, _groups.size()))
		get_viewport().set_input_as_handled()


func group_of(i: int) -> int:
	return _groups.find(Herbarium.CARDS[i][3])


## Dzial od pierwszej nowej karty, inaczej od gory.
func open_group(k: int) -> void:
	var first := -1
	for i in Herbarium.CARDS.size():
		if group_of(i) != k:
			continue
		if first < 0:
			first = i
		if Herbarium.is_new(Herbarium.CARDS[i][0]):
			first = i
			break
	pick(first)


func pick(i: int) -> void:
	_turn_to(group_of(i))
	if cards[i].has_focus():
		_show(i)
	else:
		cards[i].grab_focus()


func _build_list() -> void:
	var rows := {}
	for i in Herbarium.CARDS.size():
		var c: Array = Herbarium.CARDS[i]
		var known := Herbarium.has(c[0])
		var n: int = rows.get(c[3], 0)
		rows[c[3]] = n + 1
		var b := Button.new()
		b.text = str(c[1]) if known else "? ? ?"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.position = LIST.position + Vector2(0, ROW * n)
		b.add_theme_font_size_override("font_size", 8)
		for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, row_box(st == "focus" or st == "pressed"))
		b.add_theme_color_override("font_color", TEXT if known else Color("7a6350"))
		b.add_theme_color_override("font_focus_color", GOLD if known else DIM)
		b.add_theme_color_override("font_hover_color", GOLD if known else DIM)
		b.focus_entered.connect(_show.bind(i))
		add_child(b)
		b.size = Vector2(LIST.size.x, ROW - 1.0)
		cards.append(b)
	# gora i dol zawijaja sie w dziale, wiec pad nie ucieka z listy
	var from := 0
	for g in _groups:
		var n: int = rows[g]
		for k in n:
			cards[from + k].focus_neighbor_top = cards[from + k].get_path_to(cards[from + posmod(k - 1, n)])
			cards[from + k].focus_neighbor_bottom = cards[from + k].get_path_to(cards[from + (k + 1) % n])
		from += n


func _turn_to(k: int) -> void:
	var found := 0
	var all := 0
	for i in cards.size():
		cards[i].visible = group_of(i) == k
		if cards[i].visible:
			all += 1
			found += int(Herbarium.has(Herbarium.CARDS[i][0]))
	for t in tabs.size():
		tabs[t].set_pressed_no_signal(t == k)
	_chapter.text = Herbarium.GROUPS[_groups[k]]
	_count.text = "%d/%d" % [found, all]


func _show(i: int) -> void:
	picked = i
	var c: Array = Herbarium.CARDS[i]
	var known := Herbarium.has(c[0])
	_was_new = Herbarium.is_new(c[0])
	Herbarium.mark_read(c[0])
	var path := PHOTOS + str(c[0]) + ".png"
	_photo.texture = load(path) if known and ResourceLoader.exists(path) else null
	_unknown.visible = not known
	_name.text = str(c[1]) if known else "Not found yet"
	_found.text = ("NEW" if _was_new else Loc.t("found day %d") % (int(GameState.herbarium[c[0]]) + 1)) if known else ""
	_found.add_theme_color_override("font_color", FRESH if _was_new else DIM)
	_quote.text = str(c[2]) if known else ""
	_body.text = str(c[4]) if known else "Somewhere in the moss there is still something you have not met."
	_body.position.y = _quote.position.y + (LINE_H * _quote.get_line_count() + 2.0 if known else 0.0)
	Sfx.play(&"ui_move", Juice.tone.bind(1.1, -18.0), Tuning.feel.audio_ui_gap_s)
	_marks.queue_redraw()


## Ostatni piksel opisu: musi zmiescic sie w ramie (test).
func text_bottom() -> float:
	return _body.position.y + LINE_H * _body.get_line_count()


## Kropki nowosci: przy kartach otwartego dzialu i na zakladkach.
func _draw_marks() -> void:
	var glow := 0.88 + 0.12 * sin(Time.get_ticks_msec() * 0.006)
	var fresh := {}
	for i in cards.size():
		if not Herbarium.is_new(Herbarium.CARDS[i][0]):
			continue
		fresh[group_of(i)] = true
		if cards[i].visible:
			_dot(cards[i].position + Vector2(LIST.size.x - 7.0, 6), glow)
	for k: int in fresh:
		_dot(tabs[k].position + Vector2(TAB_SIZE.x - 5.0, 4), glow)


func _dot(at: Vector2, glow: float) -> void:
	_marks.draw_rect(Rect2(at - Vector2(2, 3), Vector2(4, 6)), Color("120804"))
	_marks.draw_rect(Rect2(at - Vector2(3, 2), Vector2(6, 4)), Color("120804"))
	_marks.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), FRESH * Color(glow, glow, glow))
	_marks.draw_rect(Rect2(at - Vector2(1, 1), Vector2.ONE), Color("f0ffe0"))


func _draw() -> void:
	var box := StyleBoxTexture.new()
	box.texture = FRAME
	box.texture_margin_left = 100
	box.texture_margin_right = 100
	box.texture_margin_top = 60
	box.texture_margin_bottom = 60
	draw_style_box(box, FRAME_RECT)
	# zdjecie w drewnianej ramce
	draw_rect(PHOTO.grow(2), Color("7e5239"))
	draw_rect(PHOTO.grow(1), Color("0b0709"))
	draw_rect(Rect2(LIST.end.x + 1.0, 30, 1, 124), Color("3a2518"))


func _label(text: String, r: Rect2, col: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.position = r.position
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.size = r.size
	return l


static func row_box(lit: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("4a2f1f") if lit else Color(0, 0, 0, 0)
	s.content_margin_left = 5
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	s.anti_aliasing = false
	return s
