class_name BurrowColony
extends Node2D
## Zycie norki: zrzucone wylinki z jajami i drepczace maluchy.
## Wszystko jest pochodna GameState (eggs, colony, instar), wiec norka "rosnie" na oczach gracza.

const ATLAS := "res://assets/sprites/player/tardigrade_sheet.png"
const FRAME := Vector2(40, 32)
const CRAWL_ROW := 1
const CRAWL_FRAMES := 9
const IDLE_ROW := 0
const MAX_VISIBLE_BABIES := 10
const MAX_EXUVIAE := 4
const WANDER := 26.0

var _atlas: Texture2D
var _babies: Array[Dictionary] = []
var _exuviae: Array[Sprite2D] = []


func _ready() -> void:
	_atlas = load(ATLAS)
	z_index = 2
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
	s.offset = Vector2(-20, -26)
	s.scale = Vector2.ONE * randf_range(0.36, 0.44)
	s.modulate = Color(1.05, 1.05, 0.92, 1.0)
	s.texture = _frame_tex(IDLE_ROW, 0)
	var x := randf_range(-WANDER, WANDER)
	s.position = Vector2(x, 0)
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
	for b in _babies:
		var s: Sprite2D = b["node"]
		if b["wait"] > 0.0:
			b["wait"] -= delta
			s.texture = _frame_tex(IDLE_ROW, int(Time.get_ticks_msec() / 250 + int(b["phase"])) % 8)
			continue
		var dx: float = b["target"] - b["x"]
		if absf(dx) < 1.0:
			b["wait"] = randf_range(0.6, 3.0)
			b["target"] = randf_range(-WANDER, WANDER)
			continue
		b["x"] += signf(dx) * b["speed"] * delta
		b["phase"] += delta * 18.0
		s.position.x = roundf(b["x"])
		s.flip_h = dx < 0.0
		s.texture = _frame_tex(CRAWL_ROW, int(b["phase"]) % CRAWL_FRAMES)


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
	s.z_index = -1
	add_child(s)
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
		var n := mini(remaining, GameState.EGGS_PER_MOLT)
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
