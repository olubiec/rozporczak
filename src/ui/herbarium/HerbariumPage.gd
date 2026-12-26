class_name HerbariumPage
extends Control
## Ksiega mchu w menu: po lewej spis wedlug dzialow, po prawej zdjecie z gry i opis wybranej karty.
## Gora / dol wybiera karte, lewo / prawo przeskakuje dzial. Nieznane karty sa tylko zarysem.

const FRAME := preload("res://assets/sprites/ui/kit/win_options.png")
const FRAME_RECT := Rect2(0, 10, 328, 166)
const PHOTOS := "res://assets/sprites/ui/codex/"
const LIST := Rect2(20, 28, 100, 128)
const ROW := 11.0
const PHOTO := Rect2(130, 30, 96, 56)
const PAGE_X := 130.0
const PAGE_W := 174.0
const LINE_H := 9.0
const GOLD := Color("ffd77a")
const TEXT := Color("f5e6b8")
const DIM := Color("a58a68")

var cards: Array[Button] = []
var _rows: Control
var _photo: TextureRect
var _unknown: Label
var _name: Label
var _found: Label
var _quote: Label
var _body: Label
var _picked := 0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var found := 0
	for c in Herbarium.CARDS:
		found += int(Herbarium.has(c[0]))
	_label("MOSS BOOK", Rect2(8, 2, 120, 10), GOLD)
	_label("%d of %d found" % [found, Herbarium.CARDS.size()], Rect2(190, 2, 122, 10), DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_build_list()
	_photo = TextureRect.new()
	_photo.position = PHOTO.position
	_photo.size = PHOTO.size
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo)
	_unknown = _label("?", Rect2(PHOTO.position + Vector2(0, 23), Vector2(PHOTO.size.x, 10)), DIM)
	_unknown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var side := PHOTO.end.x + 7.0
	_name = _label("", Rect2(side, 31, PAGE_X + PAGE_W - side, 28), GOLD, true)
	_found = _label("", Rect2(side, 64, PAGE_X + PAGE_W - side, 20), DIM, true)
	_quote = _label("", Rect2(PAGE_X, 90, PAGE_W, 10), Color("cfe8a0"), true)
	_body = _label("", Rect2(PAGE_X, 101, PAGE_W, 54), TEXT, true)
	_label("[%s] back" % InputPrompts.button_name(&"back"), Rect2(8, 170, 100, 10), DIM)
	cards[0].grab_focus.call_deferred()


func _build_list() -> void:
	var clip := Control.new()
	clip.position = LIST.position
	clip.size = LIST.size
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(clip)
	_rows = Control.new()
	_rows.mouse_filter = Control.MOUSE_FILTER_PASS
	clip.add_child(_rows)
	var y := 0.0
	var group := &""
	var firsts: Array[int] = []
	for i in Herbarium.CARDS.size():
		var c: Array = Herbarium.CARDS[i]
		if c[3] != group:
			group = c[3]
			firsts.append(i)
			var h := _label(Herbarium.GROUPS[group], Rect2(2, y + (4.0 if i > 0 else 0.0), LIST.size.x, ROW), GOLD, false, _rows)
			h.add_theme_color_override("font_color", Color("c98a4a"))
			y += ROW + (4.0 if i > 0 else 0.0)
		var known := Herbarium.has(c[0])
		var b := Button.new()
		b.text = str(c[1]) if known else "? ? ?"
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.position = Vector2(0, y)
		b.add_theme_font_size_override("font_size", 8)
		for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, _box(st == "focus" or st == "pressed"))
		b.add_theme_color_override("font_color", TEXT if known else Color("6b5644"))
		b.add_theme_color_override("font_focus_color", GOLD if known else DIM)
		b.add_theme_color_override("font_hover_color", GOLD if known else DIM)
		b.focus_entered.connect(_show.bind(i))
		b.mouse_entered.connect(b.grab_focus)
		_rows.add_child(b)
		b.size = Vector2(LIST.size.x, ROW)
		cards.append(b)
		y += ROW
	_rows.size = Vector2(LIST.size.x, y)
	# gora i dol zawijaja sie, lewo i prawo skacze miedzy dzialami, wiec pad nie ucieka z listy
	var n := cards.size()
	for i in n:
		var g := 0
		for k in firsts.size():
			if firsts[k] <= i:
				g = k
		var left := firsts[g] if i != firsts[g] else firsts[posmod(g - 1, firsts.size())]
		cards[i].focus_neighbor_top = cards[i].get_path_to(cards[posmod(i - 1, n)])
		cards[i].focus_neighbor_bottom = cards[i].get_path_to(cards[posmod(i + 1, n)])
		cards[i].focus_neighbor_left = cards[i].get_path_to(cards[left])
		cards[i].focus_neighbor_right = cards[i].get_path_to(cards[firsts[posmod(g + 1, firsts.size())]])


func _show(i: int) -> void:
	_picked = i
	var c: Array = Herbarium.CARDS[i]
	var known := Herbarium.has(c[0])
	var path := PHOTOS + str(c[0]) + ".png"
	_photo.texture = load(path) if known and ResourceLoader.exists(path) else null
	_unknown.visible = not known
	_name.text = str(c[1]) if known else "Not found yet"
	_found.text = "found on\nday %d" % (int(GameState.herbarium[c[0]]) + 1) if known else ""
	_quote.text = str(c[2]) if known else ""
	_body.position.y = _quote.position.y + 11.0 + LINE_H * maxi(0, _quote.get_line_count() - 1)
	_body.text = str(c[4]) if known else "Somewhere in the moss there is still something you have not met."
	# wybrana karta mniej wiecej na srodku listy
	var top := clampf(cards[i].position.y - LIST.size.y * 0.45, 0.0, maxf(0.0, _rows.size.y - LIST.size.y))
	_rows.position.y = -roundf(top) if i > 0 else 0.0
	Sfx.play(&"ui_move", Juice.tone.bind(1.1, -18.0), Tuning.feel.audio_ui_gap_s)
	queue_redraw()


## Ostatni piksel opisu: musi zmiescic sie w ramie (test).
func text_bottom() -> float:
	return _body.position.y + LINE_H * _body.get_line_count()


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
	draw_rect(Rect2(LIST.end.x + 3.0, LIST.position.y, 1, LIST.size.y), Color("4a3020"))
	# ile spisu jest nizej i wyzej
	if _rows != null and _rows.size.y > LIST.size.y:
		var k := LIST.size.y / _rows.size.y
		draw_rect(Rect2(LIST.end.x + 2.0, LIST.position.y - _rows.position.y * k, 3, LIST.size.y * k), Color("ab7a4c"))


func _label(text: String, r: Rect2, col: Color, wrap := false, to: Node = self) -> Label:
	var l := Label.new()
	l.text = text
	l.position = r.position
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	to.add_child(l)
	l.size = r.size
	return l


func _box(lit: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("4a2f1f") if lit else Color(0, 0, 0, 0)
	s.content_margin_left = 6
	s.content_margin_top = 0
	s.content_margin_bottom = 0
	s.anti_aliasing = false
	return s
