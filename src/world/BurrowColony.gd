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
const MAX_VISIBLE_BABIES := 7
const MAX_EXUVIAE := 4
const EGGS_SHOWN := 4
const WANDER := 46.0

var _atlas: Texture2D
var _baby_tex: Array[AtlasTexture] = []
var _babies: Array[Dictionary] = []
var _exuviae: Array[Sprite2D] = []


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
	_rebuild()


func _rebuild() -> void:
	for b in _babies:
		(b["node"] as Node).queue_free()
	_babies.clear()
	for i in range(mini(GameState.colony, MAX_VISIBLE_BABIES)):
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
	var b := {"node": s, "x": x, "target": randf_range(-WANDER, WANDER), "wait": randf_range(0.2, 2.0), "phase": randf() * 9.0, "speed": randf_range(5.0, 9.0)}
	_babies.append(b)
	if pop_in:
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


## Stawia na podlozu. Gdy ktos je wykopal, szuka nowego miejsca. False: jeszcze nie ma gdzie stanac.
func _settle(s: Sprite2D) -> bool:
	var y := _ground_y(s.position.x, s.position.y) if s.visible else NAN
	if is_nan(y):
		var spot := _find_spot()
		s.visible = spot != Vector2.INF
		if s.visible:
			s.position = spot
	else:
		s.position.y = roundf(y)
	return s.visible


## Wylinka: przezroczysty, pusty oskórek. Jaja widac w srodku, dopoki sie nie wyklują.
func _spawn_exuvia(animated: bool) -> void:
	if _exuviae.size() >= MAX_EXUVIAE:
		var old: Sprite2D = _exuviae.pop_front()
		old.queue_free()
	var s := Sprite2D.new()
	s.centered = false
	s.offset = Vector2(-20, -26)
	s.texture = _frame_tex(IDLE_ROW, 0)
	s.self_modulate = Color(1.6, 1.5, 1.3, 0.32)
	var slot := _exuviae.size()
	s.position = Vector2(-30.0 + 20.0 * slot, 1.0)
	s.flip_h = slot % 2 == 1
	s.visible = false
	add_child(s)
	move_child(s, 0)  # za mlodymi
	var eggs := _EggCluster.new()
	eggs.position = Vector2(0, -10)
	s.add_child(eggs)
	_exuviae.append(s)
	if animated:
		s.self_modulate.a = 0.0
		s.create_tween().tween_property(s, "self_modulate:a", 0.32, 0.8).set_delay(0.6)
	_sync_eggs()


func _sync_eggs() -> void:
	# jaja rozdzielone po najnowszych wylinkach (po 2 na wylinke)
	var remaining := GameState.eggs
	for i in range(_exuviae.size() - 1, -1, -1):
		var ec := _exuviae[i].get_child(0) as _EggCluster
		var n := mini(remaining, EGGS_SHOWN)
		ec.count = n
		ec.queue_redraw()
		remaining -= n


func _on_colony_changed(colony: int, _eggs: int) -> void:
	var visible_target := mini(colony, MAX_VISIBLE_BABIES)
	while _babies.size() < visible_target:
		_add_baby(true)
	while _babies.size() > visible_target:
		var b: Dictionary = _babies.pop_back()
		(b["node"] as Node).queue_free()
	_sync_eggs()


class _EggCluster extends Node2D:
	var count: int = 0

	func _draw() -> void:
		for i in range(count):
			var p := Vector2(-3.0 + 4.0 * i, 0.0)
			draw_circle(p, 1.6, Color(1.0, 0.95, 0.8, 0.95))
			draw_rect(Rect2(p + Vector2(-1, -1), Vector2(1, 1)), Color(1, 1, 1, 1))
