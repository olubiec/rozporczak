class_name ColonyPlay
extends Node2D
## Mlode sie bawia (ganiaja i podskakuja), a te ponad limit rysowanych stworzen sa liczba.

var _colony: BurrowColony
var _t := 0.0
var _left := 0.0
var _pair: Array[Dictionary] = []
var _speeds: Array[float] = []


func _init(colony: BurrowColony) -> void:
	_colony = colony
	z_index = 4


## Ile mlodych wolno narysowac: razem z domownikami najwyzej max_creatures.
static func baby_cap() -> int:
	return maxi(0, Tuning.extras.max_creatures - GameState.awake_residents())


func _process(delta: float) -> void:
	_t += delta
	var E: ExtrasTuning = Tuning.extras
	# mlode mogly zniknac w trakcie zabawy (susza, przebudzony domownik)
	if _pair.any(func(b: Dictionary) -> bool: return not is_instance_valid(b["node"])):
		_stop()
		_left = 0.0
	if _left > 0.0:
		_left -= delta
		for i in _pair.size():
			var b := _pair[i]
			var s: Sprite2D = b["node"]
			s.offset.y = -BurrowColony.BABY_FRAME.y - roundf(absf(sin(_left * 9.0 + i * 1.6)) * 2.0)
			if i == 1:
				b["target"] = (_pair[0]["node"] as Sprite2D).position.x
				b["wait"] = 0.0
		if _left <= 0.0:
			_stop()
	elif _t >= E.play_interval_s and _colony._babies.size() >= 2:
		_start()
	queue_redraw()


func _start() -> void:
	var E: ExtrasTuning = Tuning.extras
	_t = 0.0
	_left = E.play_s
	var a := randi() % _colony._babies.size()
	var b := (a + 1 + randi() % (_colony._babies.size() - 1)) % _colony._babies.size()
	_pair = [_colony._babies[a], _colony._babies[b]]
	_speeds.clear()
	for p in _pair:
		_speeds.append(float(p["speed"]))
		p["speed"] = float(p["speed"]) * E.play_speed_mult
		p["wait"] = 0.0
	_pair[0]["target"] = randf_range(-BurrowColony.WANDER, BurrowColony.WANDER)


func _stop() -> void:
	for i in _pair.size():
		_pair[i]["speed"] = _speeds[i]
		var s: Variant = _pair[i]["node"]
		if is_instance_valid(s):
			(s as Sprite2D).offset.y = -BurrowColony.BABY_FRAME.y
	_pair.clear()


func hidden_count() -> int:
	return maxi(0, GameState.colony - baby_cap())


func _draw() -> void:
	var n := hidden_count()
	if n > 0:
		var font: Font = load("res://assets/fonts/pixel_8px.fnt")
		draw_string(font, Vector2(27, -13), "+%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("0b0709"))
		draw_string(font, Vector2(26, -14), "+%d" % n, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("fff0c2"))
