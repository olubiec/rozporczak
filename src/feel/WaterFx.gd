class_name WaterFx
extends Node2D
## Babelki i kolka na tafli wokol gracza (M1-E6). Tylko rysunek, nie dotyka symulacji.

var _player: Player
var _bubbles: Array[Dictionary] = [] # {pos, age, phase}
var _rings: Array[Dictionary] = []   # {pos, age}
var _bubble_t := 0.0
var _ring_t := 0.0
var _was_in := false


func _init(p: Player = null) -> void:
	_player = p
	name = "WaterFx"
	top_level = true
	z_index = 3
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _surface_y(at: Vector2) -> float:
	return WaterSim.surface_y_at(at + Vector2(0, -4))


func _process(delta: float) -> void:
	if _player == null:
		return
	var F: FeelTuning = Tuning.feel
	var pos := _player.global_position
	var in_water := _player.is_in_water()
	var surf := _surface_y(pos)
	if in_water != _was_in:
		_was_in = in_water
		if is_finite(surf):
			_rings.append({"pos": Vector2(pos.x, surf), "age": 0.0})
	var moving := _player.velocity.length() > 3.0
	if in_water:
		_bubble_t -= delta * (2.0 if moving else 1.0)
		if _bubble_t <= 0.0:
			_bubble_t = F.bubble_interval * randf_range(0.7, 1.4)
			var head := pos + Vector2(-9.0 if _player.facing_left else 9.0, -7.0)
			Sfx.play(&"bubble")
			_bubbles.append({"pos": head + Vector2(randf_range(-2, 2), 0), "age": 0.0, "phase": randf() * TAU})
		_ring_t -= delta
		if moving and _ring_t <= 0.0 and is_finite(surf) and pos.y - 12.0 <= surf:
			_ring_t = F.ring_interval
			_rings.append({"pos": Vector2(pos.x, surf), "age": 0.0})
	for i in range(_bubbles.size() - 1, -1, -1):
		var b := _bubbles[i]
		b.age += delta
		b.pos += Vector2(sin(b.phase + b.age * 7.0) * 4.0, -F.bubble_rise_speed) * delta
		# babelek pryska na tafli
		var top := _surface_y(b.pos)
		if b.age > F.bubble_life or not is_finite(top) or b.pos.y <= top + 1.0:
			if is_finite(top) and b.pos.y <= top + 1.0:
				_rings.append({"pos": Vector2(b.pos.x, top), "age": F.ring_life * 0.6})
			_bubbles.remove_at(i)
	for i in range(_rings.size() - 1, -1, -1):
		_rings[i].age += delta
		if _rings[i].age > F.ring_life:
			_rings.remove_at(i)
	queue_redraw()


func _draw() -> void:
	var F: FeelTuning = Tuning.feel
	for b in _bubbles:
		draw_rect(Rect2((b.pos as Vector2).floor(), Vector2.ONE), Color(0.86, 0.97, 1.0, 0.8))
	for r in _rings:
		var k: float = clampf(r.age / F.ring_life, 0.0, 1.0)
		var at: Vector2 = (r.pos as Vector2).floor()
		var w := lerpf(2.0, F.ring_radius, k)
		var col := Color(0.93, 0.99, 1.0, 0.95 * (1.0 - k * k))
		# kolko widziane z boku: dwie zmarszczki NAD tafla (na samym lustrze byly niewidoczne)
		for x: float in [at.x - w, at.x + w - 3.0]:
			draw_rect(Rect2(x, at.y - 1.0, 3, 1), col)
			draw_rect(Rect2(x + 1.0, at.y - 2.0, 1, 1), col)
