class_name Residents
extends Node2D
## Obudzone beczulki w domu (SPEC §11). Kazdy domownik je 1 kes na dobe; glodny spi i nie daje bonusu.

var _t := 0.0
## Przesuniecie kazdego domownika wzgledem domu (id -> x, y) i cel spaceru.
var _at: Dictionary = {}
var _goal: Dictionary = {}
## Policzone miejsca na podlodze (slot -> Vector2); szukane raz, nie co klatke.
var _spots: Dictionary = {}
var _seek_t := 0.0
var _water := Vector2.INF
var _greet_t := 0.0
var _was_away := false
## Kto wlasnie idzie do domu (id -> ResidentTrip).
var _trips: Dictionary = {}
var _asleep := false


func _ready() -> void:
	add_to_group(&"residents")
	z_index = 3
	add_child(PatchGuard.new())
	add_child(MorningSurprise.new())
	add_child(Herbarium.new())
	add_child(BurrowDecor.new())
	EventBus.tun_awakened.connect(_on_awakened)


func _process(delta: float) -> void:
	_t += delta
	var home := GameState.active_shelter_pos.round()
	if home != global_position:
		var old := global_position
		global_position = home
		_at.clear()
		_spots.clear()
		_water = Vector2.INF
		_seek_t = 0.0
		# przeprowadzka w trakcie gry: domownicy ida za graczem na wlasnych lapkach
		if _t > 2.0:
			for id: int in Tun.ORDER:
				if bool((GameState.tuns.get(id, {}) as Dictionary).get("awake", false)):
					_go_home(id, old + Vector2(0, -5), 0.4 * id)
	_step_trips(delta)
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p != null:
		greet_check(p.global_position.distance_to(home), delta)
	_seek_t -= delta
	if _seek_t <= 0.0:
		_seek_t = Tuning.extras.water_seek_interval_s
		if GameState.awake_residents() > 0:
			_water = find_water()
	_walk(delta)
	queue_redraw()


signal residents_greeted


## Powrot z daleka: domownicy sie ciesza (raz na powrot).
func greet_check(distance: float, delta: float) -> void:
	var E: ExtrasTuning = Tuning.extras
	_greet_t = maxf(0.0, _greet_t - delta)
	if distance > E.greet_away:
		_was_away = true
	elif distance < E.greet_radius and _was_away:
		_was_away = false
		if GameState.awake_residents() > 0:
			_greet_t = E.greet_s
			residents_greeted.emit()
			Juice.tone(1.5, -16.0)


func _exit_tree() -> void:
	for id: int in _trips:
		(_trips[id] as ResidentTrip).finish()
	_trips.clear()


func _on_awakened(id: int) -> void:
	for n in get_tree().get_nodes_in_group(&"tuns"):
		if (n as Tun).id == id:
			_go_home(id, (n as Tun).global_position + Vector2(0, -5), Tuning.extras.resident_wake_s)


func _go_home(id: int, from: Vector2, wait: float) -> void:
	if _trips.has(id):
		from = (_trips[id] as ResidentTrip).pos
		(_trips[id] as ResidentTrip).finish()
	_trips[id] = ResidentTrip.begin(from, global_position + _home_spot(id - 1), wait)


## Idzie, gdy gracz gra. Kto nie zdazyl do nocy, rano jest juz w domu.
func _step_trips(delta: float) -> void:
	var night := WeatherManager.is_timelapse_active
	if night and not _asleep:
		for id: int in _trips:
			(_trips[id] as ResidentTrip).arrived = true
	_asleep = night
	for id: int in _trips.keys():
		var t: ResidentTrip = _trips[id]
		if not night:
			t.step(delta)
			if t.digging and randf() < delta * 4.0:
				Juice.burst(t.pos, Color("8a6a4a"), 3, 16.0)
		if t.arrived:
			t.finish()
			if not night:
				_at[id] = t.pos - global_position # ostatnie kroki do swojego kata juz zwyklym chodem
			_trips.erase(id)


func trip_of(id: int) -> ResidentTrip:
	return _trips.get(id)


func is_greeting() -> bool:
	return _greet_t > 0.0


## Najblizsza woda na podlodze w poblizu domu (kilkadziesiat probek co pare sekund).
func find_water() -> Vector2:
	var reach: float = Tuning.extras.water_seek_px
	var d := 16.0
	while d <= reach:
		for side: float in [-1.0, 1.0]:
			for y: float in [-3.0, 5.0, 13.0]:
				var at := global_position + Vector2(side * d, y)
				if WaterSim.volume_at(at) >= Tuning.feel.moist_min_volume:
					return at - global_position
		d += 8.0
	return Vector2.INF


func _home_spot(slot: int) -> Vector2:
	return Vector2(-24.0 - 13.0 * slot, -5.0)


## Siadaja przy wodzie (po stronie domu), a bez wody wracaja na swoje miejsca.
func _walk(delta: float) -> void:
	var slot := 0
	for id in Tun.ORDER:
		var d: Dictionary = GameState.tuns.get(id, {})
		if not bool(d.get("awake", false)):
			continue
		if _trips.has(id):
			slot += 1
			continue
		var home := _grounded_spot(slot)
		var goal := home.x
		if _water != Vector2.INF and not bool(d.get("hungry", false)):
			goal = _water.x - signf(_water.x) * (9.0 + 11.0 * slot)
		_goal[id] = goal
		var at: Vector2 = _at.get(id, home)
		if absf(goal - at.x) > 0.5 and not bool(d.get("hungry", false)) and _greet_t <= 0.0:
			var x := move_toward(at.x, goal, Tuning.extras.resident_speed * delta)
			var y := _floor_at(x, at.y)
			# sciana albo dziura: zostaje, gdzie jest
			if not is_nan(y):
				at = Vector2(x, y)
		elif is_nan(_floor_at(at.x, at.y)):
			_spots.erase(slot)  # podloga zniknela spod lapek
			at = _grounded_spot(slot)
		_at[id] = at
		slot += 1


## Miejsce domownika na podlodze: w swojej kolumnie, a gdy tam pusto, coraz blizej domu
## i po drugiej stronie. Bez zadnej podlogi zostaje sztywne miejsce.
func _grounded_spot(slot: int) -> Vector2:
	if not _spots.has(slot):
		_spots[slot] = _search_spot(slot)
	return _spots[slot]


func _search_spot(slot: int) -> Vector2:
	var home := _home_spot(slot)
	# najpierw blisko poziomu domu (gdziekolwiek w bok), dopiero potem polki wyzej i nizej
	var reach: float = Tuning.extras.resident_floor_search_px
	for r: float in [minf(16.0, reach), reach]:
		for side: float in [1.0, -1.0]:
			var x := home.x * side
			while x * side < 0.0:
				var y := _drop_y(x, home.y, r)
				if not is_nan(y) and _spot_free(slot, Vector2(x, y)):
					return Vector2(x, y)
				x += 4.0 * side
	return home


## Czy nikt inny nie siedzi tuz obok (beczulki nie wlaza na siebie).
func _spot_free(slot: int, at: Vector2) -> bool:
	for other: int in _spots:
		var taken: Vector2 = _spots[other]
		if other != slot and absf(taken.x - at.x) < Tuning.extras.resident_spacing_px and absf(taken.y - at.y) < 8.0:
			return false
	return true


## Najblizsza wysokosci y podloga w kolumnie x.
func _drop_y(x: float, y: float, reach: float) -> float:
	var d := 0.0
	while d <= reach:
		for at: float in [y + d, y - d]:
			if not is_nan(_floor_at(x, at)):
				return _floor_at(x, at)
		d += 4.0
	return NAN


## Srodek domownika (5 px nad podloga) w kolumnie x, najwyzej 3 px od poprzedniej wysokosci.
func _floor_at(x: float, y: float) -> float:
	var w := get_tree().get_first_node_in_group(&"terrain_world")
	if w == null:
		return y
	for dy: float in [-3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
		var foot := global_position + Vector2(x, y + dy + 5.0)
		if float(w.density_smooth(foot)) > 0.0 and float(w.density_smooth(foot + Vector2(0, -3))) <= 0.0:
			return y + dy
	return NAN


func _draw() -> void:
	var slot := 0
	for id in Tun.ORDER:
		var d: Dictionary = GameState.tuns.get(id, {})
		if not bool(d.get("awake", false)):
			continue
		var col: Color = [Color("6fa8c4"), Color("7ea84e"), Color("e8b04a")][id - 1]
		if _trips.has(id):
			_draw_walker(_trips[id], col, slot)
			slot += 1
			continue
		var at: Vector2 = (_at.get(id, _grounded_spot(slot)) as Vector2).round()
		if bool(d.get("hungry", false)):
			Tun.draw_barrel(self, at, col.darkened(0.45), 0.8)
			var k := fmod(_t + slot, 2.0)
			draw_rect(Rect2(at + Vector2(4, -6 - k * 3.0), Vector2(1, 1)), Color(1, 1, 1, 1.0 - k * 0.5))
		else:
			var walking := absf(float(_goal.get(id, at.x)) - at.x) > 1.0
			var bob := roundf(sin(_t * (8.0 if walking else 3.0) + slot * 2.0) * 0.6)
			var hop := roundf(absf(sin(_t * 9.0 + slot)) * 3.0) if _greet_t > 0.0 else 0.0
			var body := at + Vector2(0, bob - 1.0 - hop)
			Tun.draw_barrel(self, body, col, 0.85)
			for x: float in [-4.0, -1.0, 2.0, 5.0]:
				draw_rect(Rect2(at + Vector2(x - 0.5, 2 - hop), Vector2(1, 2)), col.darkened(0.4))
			var face := -1.0 if _water != Vector2.INF and _water.x < at.x else 1.0
			draw_rect(Rect2(body + Vector2(4.0 * face, -1.0), Vector2(1, 1)), Color("120c0e"))
			if _greet_t > 0.0:
				_heart(body + Vector2(0, -8.0 - sin(_t * 4.0 + slot)))
		slot += 1


## Domownik w drodze: brzuchem do podloza, takze na scianie i pod sufitem, drobi nozkami.
func _draw_walker(t: ResidentTrip, col: Color, slot: int) -> void:
	draw_set_transform((t.pos - global_position).round(), t.angle, Vector2(t.face, 1.0))
	Tun.draw_barrel(self, Vector2(0, roundf(sin(_t * 9.0 + slot) * 0.6)), col, 0.85)
	for i in 4:
		var step := sin(_t * 12.0 + i * 1.6)
		draw_rect(Rect2(Vector2(-4.5 + 3.0 * i + step, 3.0 - maxf(0.0, step)), Vector2(1, 2)), col.darkened(0.4))
	draw_rect(Rect2(4, -1, 1, 1), Color("120c0e"))
	draw_set_transform(Vector2.ZERO)


func _heart(at: Vector2) -> void:
	var c := Color("ff8a7a")
	draw_rect(Rect2(at + Vector2(-2, -1), Vector2(2, 2)), c)
	draw_rect(Rect2(at + Vector2(1, -1), Vector2(2, 2)), c)
	draw_rect(Rect2(at + Vector2(-1, 0), Vector2(3, 2)), c)
	draw_rect(Rect2(at + Vector2(0, 2), Vector2(1, 1)), c)
