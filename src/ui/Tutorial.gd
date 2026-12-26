class_name Tutorial
extends Control
## Samouczek: jeden cel naraz, na dole ekranu (gora nalezy do pogody i komunikatow). Krok konczy sie, gdy gracz to zrobi, i wtedy przychodzi nastepny.
## Osobno NOTES: krotkie wyjasnienie przy pierwszym spotkaniu z czyms, czego sam obraz nie tlumaczy.
## Co zrobione, pamieta GameState.tips ("tut_..."), wiec przezywa zapis.

## [id, tekst na klawiature, tekst na pada ("" = ten sam)]
const STEPS := [
	[&"walk", "Walk: {left} and {right}", "Walk: left stick"],
	[&"climb", "Climb: walk to a steep wall and hold {up}", "Climb: at a steep wall push the left stick up"],
	[&"curl", "Hold {curl} to curl up. On a wall it makes you drop", ""],
	[&"eat", "Eat: stand by food, stab it with {pierce} or hold {interact}", ""],
	[&"home", "Carry the food home. {sense} shows the way", ""],
	[&"burrow", "At home press {interact}: pantry and growth", ""],
	[&"dig", "Hold {dig} to dig. Moss gives way, stone does not", ""],
	[&"pile", "Hold {pile} to put down what you dug", ""],
	[&"drink", "Drink: walk into any pool. The left gauge is your water", ""],
	[&"seed", "Eat a green tuft to its last bite, then {interact} takes the seedling", ""],
	[&"plant", "Plant it: stand on soft ground by water and press {interact}", ""],
	[&"sleep", "Sleep: from dusk on, hold {curl} in a burrow", ""],
	[&"goal", "Now grow: fill the pantry, molt, outlive the Great Drought. More in the Guide (pause)", ""],
]
const NOTES := {
	&"drought": "Great Drought: {days} days without rain. Mornings are golden, but time goes on. Eat from the pantry, sleep from dusk",
	&"way": "The number by the little house: seconds you need to get home",
	&"hearts": "Hearts: your residents are glad you are back",
	&"tun1": "Water reached the cup, that is all Droplet needed. You can dig felt now",
	&"tun2": "Mosswife ate her fill. Peat you pile up now holds water",
	&"tun3": "Living algae grew close by, so Glimmer woke. Travel between burrows on the map",
	&"eggs": "+ next to Colony: eggs. They hatch after a night, but never during the Great Drought",
}
## Dolny brzeg stoi, ramka rosnie w gore.
const BOX := Rect2(4, 154, 172, 12)
## Przy zwijaniu ustepuje paskowi pod postacia.
const BOX_CURL := 142.0
const LINE := 9.0
const PREFIX := "tut_"

var step := -1
var note: StringName = &""

var _font: Font
var _text := ""
var _lines := PackedStringArray()
var _t := 0.0
var _flash := 0.0
var _hold := 0.0
var _curling := false
var _from := Vector2.INF
var _notes: Array[StringName] = []


func _ready() -> void:
	name = "Tutorial"
	add_to_group(&"tutorial")
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://assets/fonts/pixel_8px.fnt")
	EventBus.curl_progress_changed.connect(func(k: float) -> void: _curling = k > 0.01)
	EventBus.food_eaten.connect(func(_f, _n, _c) -> void: done(&"eat"))
	EventBus.belly_deposited.connect(func(foods: Array) -> void:
		if not foods.is_empty():
			done(&"home"))
	EventBus.burrow_menu_requested.connect(done.bind(&"burrow"))
	EventBus.brush_dug.connect(func(_p, _m, _n) -> void: done(&"dig"))
	EventBus.brush_piled.connect(func(_p, _m, _n) -> void: done(&"pile"))
	EventBus.patch_planted.connect(func(_i, _p) -> void:
		done(&"seed")
		done(&"plant"))
	EventBus.night_resolved.connect(func(r: Dictionary) -> void:
		if bool(r.get("in_shelter", false)):
			done(&"sleep"))
	var res := get_tree().get_first_node_in_group(&"residents")
	if res != null:
		res.connect(&"residents_greeted", tell.bind(&"hearts"))
	EventBus.great_drought_started.connect(tell.bind(&"drought"))
	EventBus.tun_awakened.connect(func(id: int) -> void: tell(StringName("tun%d" % id)))
	EventBus.colony_changed.connect(func(_c: int, eggs: int) -> void:
		if eggs > 0:
			tell(&"eggs"))


static func is_done(id: StringName) -> bool:
	return GameState.tips.has(StringName(PREFIX + id))


## Od nowa, z opcji: wszystkie kroki i wyjasnienia.
static func restart() -> void:
	for k: StringName in GameState.tips.keys():
		if String(k).begins_with(PREFIX):
			GameState.tips.erase(k)


func done(id: StringName) -> void:
	if is_done(id):
		return
	GameState.tips[StringName(PREFIX + id)] = true
	if step >= 0 and STEPS[step][0] == id and Settings.tutorial:
		_flash = 1.0
		Sfx.play(&"ui_click", Juice.tone.bind(1.5, -12.0), 0.1)


## Wyjasnienie raz na swiat; czeka, az poprzednie zniknie.
func tell(id: StringName) -> void:
	if Settings.tutorial and not is_done(id):
		GameState.tips[StringName(PREFIX + id)] = true
		_notes.append(id)


func _process(delta: float) -> void:
	_flash = move_toward(_flash, 0.0, delta * 1.4)
	var p := Coop.me()
	visible = Settings.tutorial and p != null and not WeatherManager.is_timelapse_active
	if not visible:
		return
	_watch(p, delta)
	# obok "przytrzymaj, by zasnac" milczy: mowi to samo i zaslanialby napis
	var icons := get_parent().get_node_or_null(^"Icons") as HudIcons
	if icons != null and icons.sleep_hint != "":
		step = _current()
		visible = false
		return
	if note != &"":
		_t -= delta
		if _t <= 0.0:
			note = &""
	if note == &"" and not _notes.is_empty():
		note = _notes.pop_front()
		_t = Tuning.extras.tutorial_note_s
	step = _current()
	if step >= 0 and STEPS[step][0] == &"goal" and note == &"":
		_hold += delta
		if _hold >= Tuning.extras.tutorial_note_s:
			done(&"goal")
	var now := text()
	if now != _text:
		_text = now
		_lines = split_rows(now, _font, BOX.size.x - 10.0)
	queue_redraw()


## Pierwszy niezrobiony krok; o zmierzchu wchodzi przed nie sen, bo na niego jest pora.
func _current() -> int:
	var first := -1
	for i in STEPS.size():
		if is_done(STEPS[i][0]):
			continue
		if first < 0:
			first = i
		if STEPS[i][0] == &"sleep" and WeatherManager.current_phase != WeatherManager.WeatherPhase.HUMID:
			return i
	return first


## Kroki poznawane po stanie gry. Kto wczytal starszy zapis, nie uczy sie od zera.
func _watch(p: Player, delta: float) -> void:
	if _from == Vector2.INF:
		_from = p.global_position
	if absf(p.global_position.x - _from.x) > Tuning.extras.tutorial_walk_px:
		done(&"walk")
	if p.is_wall_climbing and not p.is_stretching:
		done(&"climb")
	var st := p.state_machine.get_state_name()
	if st == &"Tun" or st == &"Timelapse":
		done(&"curl")
	if p.is_in_water():
		done(&"drink")
	if not GameState.seedling.is_empty():
		done(&"seed")
	if GameState.instar > 1:
		for id: StringName in [&"eat", &"home", &"burrow", &"seed", &"plant", &"sleep"]:
			done(id)


func text() -> String:
	if note != &"":
		return fill(NOTES[note])
	if step < 0:
		return ""
	var pad := InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD
	return fill(STEPS[step][2] if pad and STEPS[step][2] != "" else STEPS[step][1])


## Tlumaczy i wstawia nazwy przyciskow oraz liczby z Tuning.
static func fill(raw: String) -> String:
	var out := Loc.t(raw)
	for what: StringName in [&"interact", &"pierce", &"curl", &"sense", &"dig", &"pile"]:
		out = out.replace("{%s}" % what, "[%s]" % InputPrompts.button_name(what))
	for way: String in ["left", "right", "up", "down"]:
		if out.contains("{%s}" % way):
			out = out.replace("{%s}" % way, "[%s]" % KeyBindings.label(StringName("move_" + way), false, 0))
	var W: WorldTuning = Tuning.world
	var E: EconomyTuning = Tuning.economy
	return out.format({"days": W.great_drought_length, "first": W.great_drought_days[0], "night": E.night_cost_player, "resident": W.resident_food,
		"dp": E.drought_cost_player, "dr": E.drought_cost_resident, "dy": E.drought_cost_young, "beds": E.bed_limit_base, "bedplus": E.bed_limit_per_tun,
		"cap": E.patch_planted_cap, "capmax": E.patch_planted_cap_max, "dry": E.planted_dry_nights_to_die, "pantry": E.pantry_cap,
		"feed": W.tun2_food, "settle": E.settle_nights, "move": E.move_food, "young": E.juvenile_rains, "gather": E.gather_every})


static func split_rows(s: String, font: Font, width: float) -> PackedStringArray:
	var out := PackedStringArray()
	var row := ""
	for w in s.split(" "):
		var next := w if row == "" else row + " " + w
		if row != "" and font.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x > width:
			out.append(row)
			row = w
		else:
			row = next
	if row != "":
		out.append(row)
	return out


func _draw() -> void:
	if _lines.is_empty():
		return
	var noted := note != &""
	var h := BOX.size.y + LINE * _lines.size()
	var r := Rect2(BOX.position.x, (BOX_CURL if _curling else BOX.position.y) - h, BOX.size.x, h)
	draw_rect(r.grow(1), Color("7e5239").lerp(Color("9cf29a"), _flash))
	draw_rect(r, Color(0.06, 0.04, 0.05, 0.94))
	var head := Loc.t("GOOD TO KNOW") if noted else Loc.t("FIRST STEPS %d/%d") % [step + 1, STEPS.size()]
	draw_string(_font, r.position + Vector2(5, 9), head, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("9fe6ee") if noted else Color("ffd77a"))
	for i in _lines.size():
		draw_string(_font, r.position + Vector2(5, 18 + LINE * i), _lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("f5e6b8"))
	if not noted:
		draw_rect(Rect2(r.position.x, r.end.y - 1.0, roundf(r.size.x * step / float(STEPS.size())), 1), Color("9cf29a"))
