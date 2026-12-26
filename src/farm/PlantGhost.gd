class_name PlantGhost
extends Node2D
## Gdy w pyszczku jest sadzonka: na ziemi przed postacia widac, gdzie stanie grzadka i czy ma tam wode,
## a podpowiedz mowi, co nacisnac albo czego temu miejscu brakuje.

const TICK := 0.12
const WHY := {
	"STAND ON PEAT": "Seedling: stand on soft ground to plant it",
	"TOO HARD HERE": "Seedling: this is stone. Find moss or peat",
	"TOO DEEP": "Seedling: too deep. Plant it on the shore",
	"TOO CLOSE": "Seedling: too close to another tuft",
	"TOO MANY BEDS": "Seedling: too many beds. Wake a sleeper first",
}

var line := ""
var ok := false
var wet := false

var _player: Player
var _t := 0.0
var _tick := 0.0


func _init(p: Player) -> void:
	_player = p
	z_index = 20
	top_level = true


func _process(delta: float) -> void:
	_t += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = TICK
		_look()
	visible = ok
	if ok:
		queue_redraw()


func _look() -> void:
	var before := line
	line = ""
	ok = false
	if not GameState.seedlings[_player.slot].is_empty() and _player.state_machine.get_state_name() in [&"Crawl", &"Swim"]:
		var why := _player.plant_block_reason()
		ok = why == "" and not _player.has_interactable()
		if why == "":
			global_position = _player.plant_spot().round()
			wet = WaterSim.was_moist_today(global_position + Vector2(0, 3))
			line = "{interact} plant the seedling here" if wet else "{interact} plant here, but it is dry: no water near"
		else:
			line = WHY.get(why, "")
	if line != before:
		_player.refresh_interact_prompt()


func _draw() -> void:
	var a := 0.75 + 0.25 * sin(_t * 5.0)
	var col := Color(AlgaePatch.SEED_OWN if wet else Color("ff9a6a"), a)
	var ink := Color(0.05, 0.04, 0.05, 0.85)
	# klamra na ziemi, nad nia strzalka i tabliczka z kropla: nad glowa, zeby cialo ich nie zaslanialo
	draw_rect(Rect2(-8, 0, 17, 3), ink)
	draw_rect(Rect2(-7, 1, 15, 1), col)
	var y := -31.0 + roundf(sin(_t * 5.0))
	draw_rect(Rect2(-7, y - 12, 15, 11), ink)
	for k in 3:
		draw_line(Vector2(-3.0 + k, y - 3), Vector2(-5.0 + 2.0 * k, y - 8.0 - (2.0 if k == 1 else 0.0)), AlgaePatch.GREEN_LIGHT, 1.0)
	var drop := Color("7fdcff") if wet else Color("9a8a6a")
	draw_rect(Rect2(4, y - 10, 1, 2), drop)
	draw_rect(Rect2(3, y - 8, 3, 3), drop)
	if not wet:
		draw_line(Vector2(2, y - 10), Vector2(7, y - 4), Color("ff5a3a"), 1.0)
	for i in 4:
		draw_rect(Rect2(-4 + i, y + i, 9 - 2 * i, 1), ink)
	for i in 3:
		draw_rect(Rect2(-2 + i, y + i, 5 - 2 * i, 1), col)
