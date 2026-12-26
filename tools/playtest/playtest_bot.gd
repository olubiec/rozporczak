extends Node
## Bot testowy: gra w prawdziwa gre przez akcje wejscia (galki i przyciski), bez teleportow i bez
## podgladania regul. Mierzy ruch, wilgoc, zbiory i koszt klatki. Droge planuje A* po siatce terenu.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/PlaytestBot.tscn -- seed=5 days=3
## Czego NIE mierzy: czy gra jest przyjemna, ani hydrauliki (beczulki i Zrodlo zostaja graczowi).

const CELL := 6.0
const BODY := Vector2(0, -5)
const MAX_NODES := 9000

var world: InfiniteMoss
var p: Player
var days := 3
var _wall := 0
var path: Array[Vector2] = []
var goal: Node2D = null
var goal_pos := Vector2.INF
var mode := &"forage"
var banned := {}
var _held := {}
var _stuck_t := 0.0
var _best_left := INF
var _dig_t := 0.0
var _act_t := 0.0
var _digs := 0
var _goal_t := 0.0
var _t := 0.0
var m := {"frames": 0, "air": 0, "stuck": 0, "digs": 0, "eaten": 0, "trips": 0, "dehydrated": 0, "min_hyd": 100.0,
	"hops": 0, "flips": 0, "dist": 0.0, "moving": 0.0, "give_up": 0, "jumps": 0, "unbury": 0, "thirst": 0}
var refused := {}
var falls: Array[float] = []
var goal_times: Array[float] = []
var spans: Array[int] = []
var phys: Array[float] = []
var proc: Array[float] = []
var _last_pos := Vector2.INF
var _last_step := Vector2.ZERO
var _flip_t := -9.0
var _air_from := INF
var _last_us := 0
var log_lines: Array[String] = []


func _ready() -> void:
	call_deferred("_start")


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _start() -> void:
	seed(1)
	InfiniteMoss.pending_seed = _arg("seed", 5)
	days = _arg("days", 3)
	_wall = _arg("secs", 0) * 1000
	GameState.reset_run()
	world = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	add_child(world)
	p = world.player
	EventBus.brush_refused.connect(func(_at_pos: Vector2, why: StringName) -> void: refused[why] = int(refused.get(why, 0)) + 1)
	EventBus.player_dehydrated.connect(func() -> void:
		m.dehydrated += 1
		_note("DEHYDRATED at %s" % p.global_position.round())
		_drop_goal())
	EventBus.food_eaten.connect(func(f: StringName, n: int, cap: int) -> void:
		m.eaten += 1
		_note("ate %s %d/%d" % [f, n, cap]))
	EventBus.belly_deposited.connect(func(f: Array) -> void:
		m.trips += 1
		_note("stored %d -> %s" % [f.size(), GameState.pantry]))
	EventBus.molted.connect(func(t: StringName, _l: int) -> void: _note("MOLT %s -> instar %d" % [t, GameState.instar]))
	EventBus.night_resolved.connect(func(r: Dictionary) -> void:
		_note("night: hungry=%s pantry=%d" % [r.hungry, GameState.pantry_total()])
		mode = &"forage"
		_drop_goal())
	for _i in 30:
		await get_tree().physics_frame
	p.brush.using_pad = true
	set_physics_process(true)
	_t = 0.0
	_run = true


var _run := false


func _note(s: String) -> void:
	log_lines.append("d%d %5.0fs hyd%3d %s" % [GameState.days + 1, _t, p.hydration, s])


func _press(a: StringName, v: float) -> void:
	if v > 0.05:
		Input.action_press(a, v)
		_held[a] = true
	elif _held.has(a):
		Input.action_release(a)
		_held.erase(a)


func _steer(d: Vector2) -> void:
	_press(&"move_right", maxf(0.0, d.x))
	_press(&"move_left", maxf(0.0, -d.x))
	_press(&"move_down", maxf(0.0, d.y))
	_press(&"move_up", maxf(0.0, -d.y))


func _aim(d: Vector2) -> void:
	_press(&"aim_right", maxf(0.0, d.x))
	_press(&"aim_left", maxf(0.0, -d.x))
	_press(&"aim_down", maxf(0.0, d.y))
	_press(&"aim_up", maxf(0.0, -d.y))


## Przycisk idzie prawdziwym zdarzeniem, bo stany czytaja je z _unhandled_input.
func _tap(a: StringName) -> void:
	for on in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = on
		Input.parse_input_event(e)


func _physics_process(delta: float) -> void:
	if not _run:
		return
	_t += delta
	_measure(delta)
	# secs=N: raport po N sekundach zegara sciennego, zeby dlugi przebieg nigdy nie przepadl
	if GameState.days >= days or (_wall > 0 and Time.get_ticks_msec() > _wall):
		_finish()
		return
	_think(delta)


func _measure(delta: float) -> void:
	m.frames += 1
	phys.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
	proc.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
	var pos := p.global_position
	var st := p.state_machine.get_state_name()
	if _last_pos != Vector2.INF:
		var step := pos - _last_pos
		if step.length() > 6.0:
			m.jumps += 1 # przeskok pozycji, ktorego gracz nie zrobil (poza powrotem do norki)
			_note("jump of %.0f px in %s" % [step.length(), st])
		else:
			m.dist += step.length()
			if not _held.is_empty():
				m.moving += delta
		if st == &"Crawl":
			var grounded := p.is_on_floor() or p.is_wall_climbing
			if not grounded:
				m.air += 1
				if _air_from == INF:
					_air_from = pos.y
			elif _air_from != INF:
				var h := pos.y - _air_from
				if h > 1.5:
					falls.append(h)
				_air_from = INF
			# drzenie: kroki w te i z powrotem czesciej niz 5 razy na sekunde
			if step.length() > 0.2:
				if step.dot(_last_step) < 0.0:
					if _t - _flip_t < 0.2:
						m.flips += 1
					_flip_t = _t
				_last_step = step
	_last_pos = pos
	m.min_hyd = minf(m.min_hyd, p.hydration)


func _think(delta: float) -> void:
	var st := p.state_machine.get_state_name()
	if _arg("trace", 0) > 0 and int(_t * 60.0) % 600 == 0:
		_note("%s %s at %s goal %s path %d" % [mode, st, p.global_position.round(), goal_pos.round(), path.size()])
	_act_t = maxf(0.0, _act_t - delta)
	if st == &"Dehydrated" or st == &"Molt" or st == &"Timelapse":
		_steer(Vector2.ZERO)
		return
	if st == &"Tun" or st == &"Curling":
		_steer(Vector2.ZERO)
		if st == &"Curling":
			_press(&"curl", 1.0)
		elif WeatherManager.sleep_block_reason(p.global_position) == &"" and _act_t <= 0.0:
			_press(&"curl", 0.0)
			_act_t = 0.5
			_tap(&"interact")
		return
	_press(&"curl", 0.0)
	var home := GameState.active_shelter_pos
	var hyd := p.hydration / p.max_hydration
	# decyzje gracza: zmierzch i pelny brzuch do domu, przy 30% do wody
	var dusk := WeatherManager.current_phase != WeatherManager.WeatherPhase.HUMID
	if mode != &"home" and (dusk or GameState.is_belly_full()):
		mode = &"home"
		_drop_goal()
	elif mode == &"forage" and hyd < 0.35:
		mode = &"water"
		m.thirst += 1
		_note("thirsty")
		_drop_goal()
	if mode == &"water" and hyd > 0.9:
		mode = &"forage"
		_drop_goal()
	if mode == &"home" and p.global_position.distance_to(home) < 20.0:
		_steer(Vector2.ZERO)
		_best_left = INF
		if GameState.can_molt_any() and _act_t <= 0.0:
			_act_t = 3.0
			for t in GameState.TRAIT_ORDER:
				if GameState.can_molt(t):
					GameState.molt(t)
					return
		if dusk:
			if _act_t <= 0.0:
				_act_t = 1.0
				_tap(&"curl")
				_press(&"curl", 1.0)
		elif GameState.belly.is_empty() or not GameState.can_deposit():
			if hyd > 0.9:
				mode = &"forage"
				_drop_goal()
		return
	if goal_pos == Vector2.INF:
		_pick_goal(home)
		if goal_pos == Vector2.INF:
			_steer(Vector2.ZERO)
			if mode == &"forage" and hyd < 0.9:
				mode = &"home"
			return
	_goal_t += delta
	if is_instance_valid(goal) and bool(goal.get(&"is_collected")):
		goal_times.append(_goal_t)
		_drop_goal()
		return
	if mode == &"water" and p.is_in_water():
		_steer(Vector2.ZERO)
		return
	var left := p.global_position.distance_to(goal_pos)
	if mode == &"forage" and left < 13.0 and is_instance_valid(goal):
		_steer(Vector2.ZERO)
		if _act_t <= 0.0:
			_act_t = 0.55
			p.set_facing_vector(goal.global_position + Vector2(0, -4) - (p.global_position + BODY))
			_digs += 1
			_tap(&"pierce")
			if _digs > 12:
				_ban()
		return
	_follow(delta)


func _drop_goal() -> void:
	goal = null
	goal_pos = Vector2.INF
	path.clear()
	_goal_t = 0.0
	_digs = 0
	_stuck_t = 0.0
	_best_left = INF
	_press(&"brush_dig", 0.0)
	_aim(Vector2.ZERO)


func _ban() -> void:
	m.give_up += 1
	_note("gave up on %s at %s (me %s)" % [mode, goal_pos.round(), p.global_position.round()])
	banned[Vector2i(goal_pos.round())] = true
	_drop_goal()


func _pick_goal(home: Vector2) -> void:
	var here := p.global_position
	if mode == &"home":
		goal_pos = home
		path = _route(here, [home])
		return
	var cands: Array = []
	if mode == &"water":
		for dx in range(-240, 241, 12):
			for dy in range(-160, 161, 12):
				var at := here + Vector2(dx, dy)
				if WaterSim.volume_at(at) > 0.7 and WaterSim.volume_at(at + Vector2(0, -8)) > 0.4:
					cands.append(at)
		cands.append(home)
	else:
		# szuka tego, czego brakuje do nastepnego linienia; potem czegokolwiek
		var need := GameState.molt_needs(_trait())
		for pass_i in 2:
			for n in get_tree().get_nodes_in_group(&"food"):
				var f := n as Node2D
				if f == null or not world.is_ancestor_of(f) or bool(f.get(&"is_collected")) or banned.has(Vector2i(f.global_position.round())):
					continue
				if f is AlgaePatch and (f as AlgaePatch).planted and (f as AlgaePatch).mass <= 1:
					continue
				var id: StringName = GameState.FOODS[f.call(&"get_food_id")].store_as
				var lack := int(need.get(id, 0)) - int(GameState.pantry.get(id, 0)) - GameState.belly.count(id)
				if (pass_i == 1 or lack > 0) and f.global_position.distance_to(here) < 700.0:
					cands.append(f)
			if not cands.is_empty():
				break
	cands.sort_custom(func(a, b) -> bool: return _at(a).distance_squared_to(here) < _at(b).distance_squared_to(here))
	cands = cands.slice(0, 14)
	if cands.is_empty():
		return
	var pts: Array = cands.map(_at)
	path = _route(here, pts)
	if path.is_empty():
		banned[Vector2i(_at(cands[0]).round())] = true
		m.give_up += 1
		return
	var end := path[path.size() - 1]
	var best := 0
	for i in pts.size():
		if end.distance_to(pts[i]) < end.distance_to(pts[best]):
			best = i
	goal = cands[best] if cands[best] is Node2D else null
	goal_pos = pts[best]


func _at(c: Variant) -> Vector2:
	return (c as Node2D).global_position if c is Node2D else c as Vector2


func _trait() -> StringName:
	var best: StringName = &"belly"
	var cost := 999
	for t in GameState.TRAIT_ORDER:
		if not GameState.is_trait_maxed(t) and GameState.molt_cost(t) < cost:
			best = t
			cost = GameState.molt_cost(t)
	return best


# ---------------------------------------------------------------- droga

func _solid(c: Vector2i) -> bool:
	return world.density_smooth(Vector2(c) * CELL) > 0.0


## A* po komorkach: wolno isc w powietrzu tylko przy podlozu, w wodzie albo w dol. Ziemia kosztuje duzo (kopanie).
func _route(from: Vector2, goals: Array) -> Array[Vector2]:
	var start := Vector2i(((from + BODY) / CELL).round())
	var ends := {}
	for g: Vector2 in goals:
		ends[Vector2i(((g + BODY) / CELL).round())] = true
	var solid := {}
	var near := {}
	var is_solid := func(c: Vector2i) -> bool:
		if not solid.has(c):
			solid[c] = _solid(c)
		return solid[c]
	var held := func(c: Vector2i) -> bool:
		if not near.has(c):
			near[c] = false
			for o: Vector2i in [Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
				if is_solid.call(c + o):
					near[c] = true
					break
			if not near[c] and WaterSim.volume_at(Vector2(c) * CELL) > 0.5:
				near[c] = true
		return near[c]
	var heap: Array = [[0.0, start]]
	var cost := {start: 0.0}
	var prev := {}
	var found := Vector2i.MAX
	var nodes := 0
	while not heap.is_empty() and nodes < MAX_NODES:
		var cur: Vector2i = _pop(heap)
		nodes += 1
		if ends.has(cur) or ends.has(cur + Vector2i.DOWN) or ends.has(cur + Vector2i.UP):
			found = cur
			break
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var n := cur + Vector2i(dx, dy)
				var c := Vector2(dx, dy).length()
				if is_solid.call(n):
					var mat := world.material_at(Vector2(n) * CELL)
					if mat == WorldGen.MAT_QUARTZ or mat == WorldGen.MAT_FELT or world.gen.stamps.covers(Vector2(n) * CELL, 6.0):
						continue
					c *= 9.0
				elif not held.call(n) and dy <= 0:
					continue
				elif is_solid.call(n + Vector2i.LEFT) and is_solid.call(n + Vector2i.RIGHT):
					c *= 4.0 # wezej niz cialo: przecisnie sie albo podkopie
				var nc: float = cost[cur] + c
				if nc < float(cost.get(n, INF)):
					cost[n] = nc
					prev[n] = cur
					var h := INF
					for e: Vector2i in ends:
						h = minf(h, Vector2(e - n).length())
					_push(heap, [nc + h, n])
	var out: Array[Vector2] = []
	if found == Vector2i.MAX:
		return out
	var at := found
	while at != start:
		out.push_front(Vector2(at) * CELL - BODY)
		at = prev[at]
	out.append(Vector2(found) * CELL - BODY)
	return out


func _push(h: Array, v: Array) -> void:
	h.append(v)
	var i := h.size() - 1
	while i > 0 and h[(i - 1) / 2][0] > h[i][0]:
		var t = h[i]
		h[i] = h[(i - 1) / 2]
		h[(i - 1) / 2] = t
		i = (i - 1) / 2


func _pop(h: Array) -> Vector2i:
	var top: Vector2i = h[0][1]
	var last: Array = h.pop_back()
	if h.is_empty():
		return top
	h[0] = last
	var i := 0
	while true:
		var c := i * 2 + 1
		if c >= h.size():
			break
		if c + 1 < h.size() and h[c + 1][0] < h[c][0]:
			c += 1
		if h[i][0] <= h[c][0]:
			break
		var t = h[i]
		h[i] = h[c]
		h[c] = t
		i = c
	return top


func _follow(delta: float) -> void:
	var here := p.global_position
	# najblizszy punkt drogi i kilka krokow do przodu
	while path.size() > 1 and here.distance_to(path[0]) < 9.0:
		path.pop_front()
	for k in mini(6, path.size() - 1):
		if here.distance_to(path[k + 1]) < 7.0:
			path = path.slice(k + 1)
			break
	if path.is_empty():
		path = _route(here, [goal_pos])
		if path.is_empty():
			if mode == &"home":
				path = [goal_pos]
			else:
				_ban()
				return
	var next: Vector2 = path[0]
	var want := next - here
	var left := path.size() * CELL + want.length()
	if left < _best_left - 3.0:
		_best_left = left
		_stuck_t = 0.0
	else:
		_stuck_t += delta
	# kopie, gdy droga idzie przez ziemie
	var ahead: Vector2 = path[mini(1, path.size() - 1)]
	if _stuck_t > 2.5 and here.distance_to(path[0]) > 12.0:
		path = _route(here, [goal_pos])
		if path.is_empty():
			return
		next = path[0]
		ahead = path[mini(1, path.size() - 1)]
	var digging := world.density_smooth(next + BODY) > 0.0 or world.density_smooth(ahead + BODY) > 0.0 or (_stuck_t > 1.6 and fmod(_stuck_t, 3.0) < 2.0)
	if digging:
		# przejscie musi zmiescic cale cialo: celownik omiata sciany po obu stronach drogi
		_aim((ahead - here).normalized().rotated([0.0, 0.7, -0.7][int(_t / 0.35) % 3]))
		_press(&"brush_dig", 1.0)
		m.digs += 1
		if p.brush.is_full():
			p.brush.carry.clear() # gracz wyrzucilby ladunek za siebie
	else:
		_press(&"brush_dig", 0.0)
		_aim(Vector2.ZERO)
	var dir := want.normalized() if want.length() > 1.0 else Vector2.ZERO
	if _stuck_t > 1.6:
		# gracz tez probuje: w bok, w druga strone, z gora
		var tries: Array[Vector2] = [dir, Vector2(signf(dir.x) if dir.x != 0.0 else 1.0, -1.0), Vector2(-signf(dir.x), -0.3), Vector2(signf(dir.x), 0.0), Vector2(0, signf(dir.y))]
		dir = tries[int(_stuck_t / 0.8) % tries.size()].normalized()
	_steer(dir)
	if _stuck_t > 2.0:
		m.stuck += 1
	if _stuck_t > 5.0 and int(_stuck_t * 60.0) % 180 == 0:
		path = _route(here, [goal_pos])
	if _stuck_t > 1.2 and _act_t <= 0.0:
		_act_t = 0.7
		p.set_facing_vector(ahead - here) # blonka w przejsciu: naklucie w strone drogi
		_tap(&"pierce")
	if _stuck_t > 14.0:
		_note("stuck %s path0 %s wall=%s" % [here.round(), next.round(), p.is_wall_climbing])
		_snap(here)
		_stuck_t = 0.0
		_best_left = INF
		if mode == &"home":
			p.reset_to_shelter()
			m.give_up += 1
		else:
			_ban()


## shots=1: zrzut miejsca, w ktorym bot utknal, z narysowana droga (user://stuck_<seed>_<n>.png).
func _snap(here: Vector2) -> void:
	if _arg("shots", 0) == 0:
		return
	var l := Line2D.new()
	l.width = 1.0
	l.default_color = Color.MAGENTA
	l.z_index = 200
	l.points = PackedVector2Array([here + BODY] + path.slice(0, 20).map(func(q: Vector2) -> Vector2: return q + BODY))
	world.add_child(l)
	_shots += 1
	var n := _shots
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("user://stuck_%d_%d.png" % [world.world_seed, n])
	l.queue_free()


var _shots := 0


# ---------------------------------------------------------------- wynik

func _pct(a: Array[float], q: float) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return s[mini(s.size() - 1, int(q * s.size()))]


func _finish() -> void:
	_run = false
	for a: StringName in _held.keys():
		Input.action_release(a)
	for l in log_lines:
		print("  ", l)
	print("RESULT seed=%d days=%d t=%.0fs eaten=%d trips=%d instar=%d pantry=%d" % [world.world_seed, GameState.days, _t, m.eaten, m.trips, GameState.instar, GameState.pantry_total()])
	print("  move: %.1f px/s, air %.1f%%, stuck %.1f%%, give_up %d, flips %d, jumps %d, dig %.1f%%" % [m.dist / maxf(1.0, m.moving), 100.0 * m.air / m.frames, 100.0 * m.stuck / m.frames, m.give_up, m.flips, m.jumps, 100.0 * m.digs / m.frames])
	print("  falls: %d, median %.0f, p95 %.0f px | goal median %.0fs p90 %.0fs" % [falls.size(), _pct(falls, 0.5), _pct(falls, 0.95), _pct(goal_times, 0.5), _pct(goal_times, 0.9)])
	print("  refused: ", refused)
	print("  water: min %.0f, thirsty %d, dehydrated %d" % [m.min_hyd, m.thirst, m.dehydrated])
	print("  cost ms: physics p50 %.1f p99 %.1f max %.1f | process p50 %.1f p99 %.1f max %.1f" % [_pct(phys, 0.5), _pct(phys, 0.99), _pct(phys, 1.0), _pct(proc, 0.5), _pct(proc, 0.99), _pct(proc, 1.0)])
	get_tree().quit()
