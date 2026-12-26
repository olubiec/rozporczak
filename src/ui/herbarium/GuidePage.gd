class_name GuidePage
extends Control
## Poradnik w menu: po lewej tematy, po prawej tekst na 1-2 strony. Gora / dol zmienia temat, lewo / prawo strone.
## W odroznieniu od ksiegi mchu jest caly dostepny od poczatku. Liczby wstawia Tutorial.fill z Tuning.

## [temat, strony]
const TOPICS := [
	["The goal", [
		"You are a water bear in a cushion of moss. Live through the year: eat, store food, grow, and outlive each Great Drought.\n\nEvery molt makes you stronger. The later ones bring eggs, and eggs bring a colony.",
		"A day in short: eat, carry it home, water your beds, be in a burrow by dusk.\n\nNobody dies for good here. If you dry out, you lose what was in your belly and wake up at home."]],
	["Moving", [
		"Your claws hold walls and ceilings. At a wall hold up to climb. Let go of the keys and you just hang there.\n\nHold a direction and you reach over to the next wall, if it is close enough.",
		"To drop: hold down under a ceiling, push away from a wall, or tap {curl} anywhere.\n\nA yellow edge means: too tight, dig it. A pale edge is stone: go around. {sense} shows the way home."]],
	["Water", [
		"The stump at the top left is your water. It drops all day, faster at dusk, very fast in drought. At zero you dry out.\n\nPools, rain and your home burrow fill it. Curled up you lose none.",
		"Water flows into every hole you dig, and it dries up in the open. Deep or covered pools last longest.\n\nA crying stone (dew stone) gives water even with no rain."]],
	["Food", [
		"Stab food with {pierce} or hold {interact} by it. Circles at the bottom left are your belly.\n\nGreen algae by water, yellow pollen up high, glass diatoms on stone, glowing spores deep down.",
		"Carry food home: it goes to the pantry by itself. Only the pantry counts for molting and for the night.\n\nAt dusk pollen turns gold and counts double. A risk, for home is far."]],
	["Home, growth", [
		"Press {interact} at home. You see the pantry, and what the next molt needs: food and often one deed.\n\nWhen all is ticked, choose a trait and molt.",
		"Any burrow gives shelter and sleep. To move in, sleep there {settle} nights in a row and pay {move} food.\n\nThe pantry holds {pantry} food, more with each resident."]],
	["Planting", [
		"1. Eat a green tuft down to its last bite. That is the seedling.\n2. Press {interact} to take it into your mouth.\n3. Go to soft ground by water. When the arrow shows a blue drop, press {interact}.\n4. Do not sleep with it: it dries out.",
		"A bed grows one bite each night, but only if it was wet that day. {dry} dry days kill it. Full bed: {cap} bites, later {capmax}.\n\nLeave the last bite and it grows again. Up to {beds} beds, +{bedplus} per resident."]],
	["Digging", [
		"Hold {dig} to dig, {pile} to put it down. What you dig rides on your back.\n\nMoss and peat are soft. Felt needs Droplet's help. Quartz never gives.",
		"Dig a gutter and rain runs where you want it. Dig a bowl under your beds and they stay wet.\n\nPiled peat leaks, until Mosswife wakes."]],
	["Day and sleep", [
		"The ring at the top right is the day. Drop full: day. Half: dusk, go home. Cracked: drought, water drains fast.\n\nFrom dusk on, hold {curl} in a burrow: you sleep till morning.",
		"A night costs {night} food from the pantry, and {resident} for each resident. With nothing in it you wake up weak and thirsty.\n\nOutside a burrow you cannot sleep the night away."]],
	["Great Drought", [
		"It first comes on day {first} and lasts {days} days: no rain, golden mornings, pools vanish. The counter at the top right shows which day it is.\n\nDays still pass: sleep from dusk, as always.",
		"At its end everyone eats: you {dp}, each resident {dr}, each young {dy}. Whoever gets nothing goes hungry, and young may starve.\n\nThen a card sums up the year and rain returns."]],
	["The sleepers", [
		"Three water bears sleep behind walls. Each needs something else:\nDroplet: water in her cup.\nMosswife: {feed} food from your pantry.\nGlimmer: living, wet algae next to it.",
		"Once awake they live with you, eat a little and teach you something for good.\n\nEggs hatch after a night, but not in drought. Young grow up in {young} days, then bring food from your beds every {gather} days."]],
	["Signs on screen", [
		"House and a number: seconds to get home.\nCrossed icon: why it did not work.\nEmpty bowl: you slept hungry.\nBook and a number: new cards in the Moss Book.",
		"Hearts: residents are glad to see you.\nColony 3+1: three young, one egg.\nDay 2/8: the drought comes on day 8.\nHeartbeat and dark edges: drink now."]],
]
const LIST := Rect2(18, 28, 97, 126)
const ROW := 11.4
const TEXT := Rect2(121, 41, 176, 108)
const LINE_H := 8.0
## Zdjecie z ksiegi mchu pod tekstem, gdy zostaje na nie miejsce.
const PHOTO := Rect2(121, 105, 176, 50)
const PHOTOS: Array[String] = ["you", "curl", "spring", "algae", "home", "bed", "dig", "sleep", "drought", "tun1", "friend"]

var topics: Array[Button] = []
var picked := 0
var leaf := 0
var _photo: TextureRect
var _name: Label
var _count: Label
var _body: Label
var _back: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label("GUIDE", Rect2(20, 3, 100, 10), Color("d99a55"))
	_photo = TextureRect.new()
	_photo.position = PHOTO.position
	_photo.size = PHOTO.size
	_photo.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_photo)
	_name = _label("", Rect2(TEXT.position.x - 1, 28, 130, 10), HerbariumPage.GOLD)
	_count = _label("", Rect2(TEXT.end.x - 60, 28, 60, 10), HerbariumPage.DIM)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_body = _label("", TEXT, HerbariumPage.TEXT)
	_body.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD
	_back = _label("", Rect2(8, 171, 300, 9), HerbariumPage.DIM)
	EventBus.input_device_changed.connect(func(_d: int) -> void: show_page(picked, leaf))
	for i in TOPICS.size():
		var b := Button.new()
		b.text = TOPICS[i][0]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.position = LIST.position + Vector2(0, roundf(ROW * i))
		b.add_theme_font_size_override("font_size", 8)
		for st: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, HerbariumPage.row_box(st == "focus" or st == "pressed"))
		b.add_theme_color_override("font_color", HerbariumPage.TEXT)
		b.add_theme_color_override("font_focus_color", HerbariumPage.GOLD)
		b.add_theme_color_override("font_hover_color", HerbariumPage.GOLD)
		b.focus_entered.connect(show_page.bind(i, 0))
		add_child(b)
		b.size = Vector2(LIST.size.x, 11)
		topics.append(b)
	for i in topics.size():
		topics[i].focus_neighbor_top = topics[i].get_path_to(topics[i - 1])
		topics[i].focus_neighbor_bottom = topics[i].get_path_to(topics[(i + 1) % topics.size()])
	topics[0].grab_focus.call_deferred()


func _input(e: InputEvent) -> void:
	var d := int(e.is_action_pressed(&"ui_right")) - int(e.is_action_pressed(&"ui_left"))
	var pad := e as InputEventJoypadButton
	if pad != null and pad.pressed:
		d += int(pad.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(pad.button_index == JOY_BUTTON_LEFT_SHOULDER)
	var click := e as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and TEXT.has_point(get_local_mouse_position()):
		d = 1
	if d == 0:
		return
	get_viewport().set_input_as_handled()
	turn(d)


## Nastepna strona, a za ostatnia nastepny temat.
func turn(d: int) -> void:
	var n: int = (TOPICS[picked][1] as Array).size()
	if leaf + d >= 0 and leaf + d < n:
		show_page(picked, leaf + d)
		return
	var to := posmod(picked + d, TOPICS.size())
	topics[to].grab_focus()
	if d < 0:
		show_page(to, (TOPICS[to][1] as Array).size() - 1)


func show_page(i: int, k: int) -> void:
	picked = i
	leaf = k
	_name.text = TOPICS[i][0]
	_count.text = Loc.t("page %d/%d") % [k + 1, (TOPICS[i][1] as Array).size()]
	_body.text = Tutorial.fill(TOPICS[i][1][k])
	_fit.call_deferred()
	_photo.texture = load(HerbariumPage.PHOTOS + PHOTOS[i] + ".png")
	var pad := InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD
	_back.text = Loc.t("[%s] back   %s page") % [InputPrompts.button_name(&"back"), "[LB] [RB]" if pad else "[<] [>]"]
	Sfx.play(&"ui_move", Juice.tone.bind(1.1, -18.0), Tuning.feel.audio_ui_gap_s)


func _fit() -> void:
	_photo.visible = text_bottom() <= PHOTO.position.y - 3.0


## Ostatni piksel tekstu: musi zmiescic sie w ramie (test).
func text_bottom() -> float:
	return _body.position.y + LINE_H * _body.get_line_count()


func _draw() -> void:
	var box := StyleBoxTexture.new()
	box.texture = HerbariumPage.FRAME
	box.texture_margin_left = 100
	box.texture_margin_right = 100
	box.texture_margin_top = 60
	box.texture_margin_bottom = 60
	draw_style_box(box, HerbariumPage.FRAME_RECT)
	draw_rect(Rect2(LIST.end.x + 1.0, 30, 1, 124), Color("3a2518"))


func _label(text: String, r: Rect2, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = r.position
	l.add_theme_font_size_override("font_size", 8)
	l.add_theme_color_override("font_color", col)
	l.add_theme_constant_override("line_spacing", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	l.size = r.size
	return l
