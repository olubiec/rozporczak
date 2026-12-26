class_name BurrowColony
extends Node2D
## Zycie norki: zrzucone wylinki z jajami i drepczace maluchy.
## Wszystko jest pochodna GameState (eggs, colony, instar), wiec norka "rosnie" na oczach gracza.

const ATLAS := "res://assets/sprites/player/tardigrade_sheet.png"
const FRAME := Vector2(40, 32)
## Mlode maja wlasny rysunek (build_tardigrade_baby.py): 2 klatki bezruchu, 4 chodu.
const BABY := "res://assets/sprites/player/tardigrade_baby.png"
const BABY_FRAME := Vector2(18, 12)
const BABY_IDLE := 2
const BABY_CRAWL := 4
## Na tyle px do przodu sprawdza podloze.
const BABY_LOOK := 4.0
const IDLE_ROW := 0
const MAX_EXUVIAE := 4
const EGGS_SHOWN := 4
const WANDER := 46.0

var _atlas: Texture2D
var _baby_tex: Array[AtlasTexture] = []
var _babies: Array[Dictionary] = []
var _exuviae: Array = []


func _ready() -> void:
	_atlas = load(ATLAS)
	for i in BABY_IDLE + BABY_CRAWL:
		var at := AtlasTexture.new()
		at.atlas = load(BABY)
		at.region = Rect2(Vector2(i, 0) * BABY_FRAME, BABY_FRAME)
		_baby_tex.append(at)
	z_index = -1  # za graczem, przed norka
	EventBus.colony_changed.connect(_on_colony_changed)
	EventBus.molted.connect(func(_t, _l): _spawn_exuvia(true))
	EventBus.tun_awakened.connect(func(_i): _on_colony_changed(GameState.colony, GameState.eggs))
	_rebuild()
	add_child(ColonyPlay.new(self))


func _rebuild() -> void:
	for b in _babies:
		(b["node"] as Node).queue_free()
	_babies.clear()
	for i in range(mini(GameState.colony, ColonyPlay.baby_cap())):
		_add_baby(false)
	for i in range(mini(GameState.instar - 1, MAX_EXUVIAE) - _exuviae.size()):
		_spawn_exuvia(false)
	_sync_eggs()


func _frame_tex(row: int, col: int) -> AtlasTexture:
	var at := AtlasTexture.new()
	at.atlas = _atlas
	at.region = Rect2(Vector2(col, row) * FRAME, FRAME)
	return at


func _add_baby(pop_in: bool) -> void:
	var s := Sprite2D.new()
	s.centered = false
	s.offset = Vector2(-8, -BABY_FRAME.y)
	s.texture = _baby_tex[0]
	var x := randf_range(-WANDER, WANDER)
	s.position = Vector2(roundf(x), 0)
	s.visible = false  # pokaze sie, gdy stanie na podlozu
	add_child(s)
	var b := {"node": s, "x": x, "target": randf_range(-WANDER, WANDER), "wait": randf_range(0.2, 2.0), "phase": randf() * 9.0, "speed": randf_range(5.0, 9.0),
		"spot": (10.0 + 12.0 * (_babies.size() / 2)) * (1.0 if _babies.size() % 2 == 0 else -1.0)}
	_babies.append(b)
	if pop_in:
		# swiezo wyklute: rodzi sie przy graczu i chwile idzie za nim
		b["follow"] = Tuning.world.hatch_follow_s
		var near := _player_x()
		if not is_nan(near):
			x = near
			b["x"] = x
			# na podlodze pod graczem, nie na wysokosci progu: tam bywa sciana i mlode ladowalo gdzie indziej
			var from_y := to_local((get_tree().get_first_node_in_group(&"player") as Node2D).global_position).y
			s.position = Vector2(roundf(x), roundf(from_y))
			for k in 6:
				var y := _ground_y(x, from_y + 8.0 * k)
				if not is_nan(y):
					s.position.y = roundf(y)
					s.visible = true
					break
		var final_scale := s.scale
		s.scale = Vector2.ZERO
		var tw := s.create_tween()
		tw.tween_property(s, "scale", final_scale * 1.4, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(s, "scale", final_scale, 0.15)
		Juice.burst(global_position + Vector2(x, -4), Color("fff0c2"), 6, 22.0)


func _process(delta: float) -> void:
	for e in _exuviae:
		_settle(e)
	for b in _babies:
		var s: Sprite2D = b["node"]
		if not _settle(s):
			continue
		if absf(b["x"] - s.position.x) > 1.0:
			b["x"] = s.position.x
		if float(b.get("follow", 0.0)) > 0.0 and not WeatherManager.is_timelapse_active:
			b["follow"] = float(b["follow"]) - delta
			var px := _player_x()
			if not is_nan(px):
				b["wait"] = 0.0
				b["speed"] = Tuning.world.hatch_follow_speed
				# kazde ma swoje miejsce przy graczu, inaczej piec mlodych wyglada jak jedno
				b["target"] = px + float(b["spot"])
		if b["wait"] > 0.0:
			b["wait"] -= delta
			s.texture = _baby_tex[int(Time.get_ticks_msec() / 700.0 + b["phase"]) % BABY_IDLE]
			continue
		var dx: float = b["target"] - b["x"]
		if absf(dx) < 1.0:
			b["wait"] = randf_range(0.6, 3.0)
			b["target"] = randf_range(-WANDER, WANDER)
			continue
		var ahead := _ground_y(b["x"] + signf(dx) * BABY_LOOK, s.position.y)
		if is_nan(ahead) or absf(ahead - s.position.y) > BABY_LOOK + 1.0:
			# sciana albo przepasc: chwile postoi i zawroci
			b["wait"] = randf_range(0.4, 1.2)
			b["target"] = b["x"] - signf(dx) * randf_range(6.0, 20.0)
			continue
		b["x"] += signf(dx) * b["speed"] * delta
		b["phase"] += delta * b["speed"]
		s.position.x = roundf(b["x"])
		s.flip_h = dx < 0.0
		s.texture = _baby_tex[BABY_IDLE + int(b["phase"]) % BABY_CRAWL]


## Lokalny x gracza, przyciety do zasiegu mlodych; NAN gdy gracz daleko od norki.
func _player_x() -> float:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if p == null:
		return NAN
	var local := to_local(p.global_position)
	var reach: float = Tuning.world.hatch_follow_range
	if absf(local.x) > reach * 1.5 or absf(local.y) > 48.0:
		return NAN
	return clampf(local.x, -reach, reach)


## Wysokosc podloza (lokalnie) pod x, liczac od wysokosci y. NAN: dziura, sciana albo wnetrze mchu.
func _ground_y(x: float, y: float) -> float:
	var from := to_global(Vector2(x, y - BABY_FRAME.y))
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, BABY_FRAME.y * 2.0), 1)
	q.hit_from_inside = true
	var hit := get_world_2d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or (hit["normal"] as Vector2).y > -0.3:
		return NAN
	return to_local(hit["position"]).y


## Losowe miejsce na podlodze norki (nie na dachu). Vector2.INF: na razie nie ma, np. teren sie wczytuje.
func _find_spot() -> Vector2:
	for _i in 6:
		var x := randf_range(-WANDER, WANDER)
		var y := _ground_y(x, -4.0)
		if not is_nan(y):
			return Vector2(roundf(x), roundf(y))
	return Vector2.INF


func _near_spot(at: Vector2) -> Vector2:
	for r in range(1, int(BABY_LOOK * 2.0) + 1):
		for off: Vector2 in [Vector2(-r, 0), Vector2(r, 0), Vector2(0, -r), Vector2(0, r)]:
			var y := _ground_y(at.x + off.x, at.y + off.y)
			if not is_nan(y):
				return Vector2(at.x + off.x, roundf(y))
	return Vector2.INF


## Stawia na podlozu. Gdy ktos je wykopal, szuka nowego miejsca. False: jeszcze nie ma gdzie stanac.
func _settle(s: Node2D) -> bool:
	var y := _ground_y(s.position.x, s.position.y) if s.visible else NAN
	if is_nan(y):
		# najpierw podloga tuz obok: stromy prog nie moze przeniesc mlodego na drugi koniec norki
		var spot := _near_spot(s.position) if s.visible else Vector2.INF
		if spot == Vector2.INF:
			spot = _find_spot()
		s.visible = spot != Vector2.INF
		if s.visible:
			s.position = spot
	else:
		s.position.y = roundf(y)
	return s.visible


## Wylinka: przezroczysty, pusty oskórek. Jaja widac w srodku, dopoki sie nie wyklują.
func _spawn_exuvia(animated: bool) -> void:
	if _exuviae.size() >= MAX_EXUVIAE:
		(_exuviae.pop_front() as Exuvia).queue_free()
	var slot := _exuviae.size()
	var s := Exuvia.new(-1.0 if slot % 2 == 1 else 1.0)
	s.position = Vector2(-30.0 + 20.0 * slot, 5.0)
	s.sag = 1.0
	add_child(s)
	move_child(s, 0)  # za mlodymi
	_exuviae.append(s)
	# starsze wylinki bledna
	for i in _exuviae.size():
		var e := _exuviae[i] as Exuvia
		e.fade = lerpf(0.55, 1.0, float(i + 1) / _exuviae.size())
		e.queue_redraw()
	if animated:
		# pojawia sie, gdy animacja linienia zrzuca skore
		s.modulate.a = 0.0
		s.create_tween().tween_property(s, "modulate:a", 1.0, 0.5).set_delay(3.2)
	_sync_eggs()


func _sync_eggs() -> void:
	# jaja rozdzielone po najnowszych wylinkach (po 2 na wylinke)
	var remaining := GameState.eggs
	for i in range(_exuviae.size() - 1, -1, -1):
		var n := mini(remaining, EGGS_SHOWN)
		(_exuviae[i] as Exuvia).eggs = n
		(_exuviae[i] as Exuvia).tremble = n > 0 and not GameState.is_great_drought_next()
		remaining -= n


func _on_colony_changed(colony: int, _eggs: int) -> void:
	var visible_target := mini(colony, ColonyPlay.baby_cap())
	while _babies.size() < visible_target:
		_add_baby(true)
	while _babies.size() > visible_target:
		var b: Dictionary = _babies.pop_back()
		(b["node"] as Node).queue_free()
	_sync_eggs()
