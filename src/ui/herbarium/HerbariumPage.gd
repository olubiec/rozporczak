class_name HerbariumPage
extends Control
## Strona zielnika w menu: siatka kart (krzyzak / galka), pod spodem nazwa i zdanie wybranej.

const COLS := 8
const CARD := Vector2(30, 28)
const STEP := Vector2(34, 32)
const ORIGIN := Vector2(26, 30)
const GOLD := Color("ffd77a")
const TEXT := Color("f5e6b8")
const DIM := Color("a58a68")

var cards: Array[Button] = []
var _name: Label
var _line: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var found := 0
	for c in Herbarium.CARDS:
		found += int(Herbarium.has(c[0]))
	_label("HERBARIUM  %d/%d" % [found, Herbarium.CARDS.size()], 14, GOLD)
	for i in Herbarium.CARDS.size():
		var b := Button.new()
		b.position = ORIGIN + Vector2(i % COLS, i / COLS) * STEP
		b.custom_minimum_size = CARD
		b.size = CARD
		for st: String in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(st, _box(st == "focus" or st == "pressed"))
		var icon := _Icon.new()
		icon.id = Herbarium.CARDS[i][0]
		icon.position = CARD * 0.5
		b.add_child(icon)
		b.focus_entered.connect(_show.bind(i))
		b.mouse_entered.connect(b.grab_focus)
		add_child(b)
		cards.append(b)
	# krawedzie zawijaja sie, wiec pad nigdy nie ucieka z siatki
	var n := cards.size()
	for i in n:
		var row := i / COLS
		var first := row * COLS
		var len_ := mini(COLS, n - first)
		var col := i - first
		cards[i].focus_neighbor_left = cards[i].get_path_to(cards[first + posmod(col - 1, len_)])
		cards[i].focus_neighbor_right = cards[i].get_path_to(cards[first + posmod(col + 1, len_)])
		var rows := ceili(float(n) / COLS)
		cards[i].focus_neighbor_top = cards[i].get_path_to(cards[mini(n - 1, posmod(row - 1, rows) * COLS + col)])
		cards[i].focus_neighbor_bottom = cards[i].get_path_to(cards[mini(n - 1, posmod(row + 1, rows) * COLS + col)])
	_name = _label("", 130, TEXT)
	_line = _label("", 143, DIM)
	_label("[%s] back" % InputPrompts.button_name(&"back"), 162, DIM)
	cards[0].grab_focus.call_deferred()


func _show(i: int) -> void:
	var c: Array = Herbarium.CARDS[i]
	var known := Herbarium.has(c[0])
	_name.text = "%s - day %d" % [c[1], int(GameState.herbarium[c[0]]) + 1] if known else "???"
	_line.text = c[2] if known else "Not found yet"
	Juice.tone(1.1, -18.0)


func _label(text: String, y: float, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(10, y)
	l.custom_minimum_size = Vector2(300, 10)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_color_override("font_color", col)
	add_child(l)
	return l


func _box(lit: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("2a1c1d")
	s.border_color = GOLD if lit else Color("7e5239")
	s.set_border_width_all(1)
	s.anti_aliasing = false
	return s


class _Icon extends Node2D:
	var id: StringName

	func _draw() -> void:
		HerbariumArt.draw(self, id, Herbarium.has(id))
