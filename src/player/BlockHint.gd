class_name BlockHint
extends Node2D
## Gdy gracz pcha, a cialo stoi, pokazuje krawedz terenu, ktora zawadza, i na chwile przeswietla
## niesporczaka, ktory ja zaslania. Zolta krawedz da sie wykopac, bialoniebieska nie.

const SOFT := Color("ffe08a")
const HARD := Color("bfe6ff")

var _player: Player
var _push_t := 0.0
var _show := 0.0
var _mark := Vector2.INF
var _edge := PackedVector2Array()
var _color := SOFT


func _init(p: Player = null) -> void:
	_player = p
	name = "BlockHint"
	top_level = true
	z_index = 4
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _physics_process(delta: float) -> void:
	if _player == null or _player.puppet != null:
		return
	var want := _player.controls.vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var state := _player.state_machine.get_state_name()
	var moving := _player.global_position.distance_to(_player._tick_start_pos) > 0.06
	var at := Vector2.INF
	if want.length() > 0.4 and not moving and (state == &"Crawl" or state == &"Swim"):
		at = _contact(want)
	if at.is_finite():
		_push_t += delta
	else:
		_push_t = 0.0
	var on := _push_t >= Tuning.feel.block_hint_delay
	if on and (not _mark.is_finite() or at.distance_to(_mark) > 3.0):
		_mark = at
		_trace(at)
	if _push_t >= Tuning.feel.block_tip_delay and _push_t - delta < Tuning.feel.block_tip_delay:
		EventBus.way_blocked.emit(_color == SOFT)
	_show = move_toward(_show, 1.0 if on else 0.0, delta * 5.0)
	if _show <= 0.0:
		_mark = Vector2.INF
	_player.visual_root.modulate.a = lerpf(1.0, Tuning.feel.block_hint_body_alpha, _show)
	if visible != (_show > 0.0):
		visible = _show > 0.0
	if visible:
		queue_redraw()


## Punkt terenu przed cialem w strone pchania.
func _contact(want: Vector2) -> Vector2:
	var center := _player.global_position + Vector2(0.0, -5.0)
	var dir := want.normalized()
	# "w dol" na zwyklej ziemi to nie przeszkoda, tylko podloga
	if _player.is_on_floor() and dir.y > 0.8 and _player.get_floor_normal().y < -0.7 and _player.is_wedged() == false:
		return Vector2.INF
	var space := _player.get_world_2d().direct_space_state
	for off: Vector2 in [Vector2.ZERO, dir.orthogonal() * 4.0, dir.orthogonal() * -4.0]:
		var q := PhysicsRayQueryParameters2D.create(center + off, center + off + dir * 13.0, Player.TERRAIN_WORLD_MASK, [_player.get_rid()])
		var hit := space.intersect_ray(q)
		if not hit.is_empty() and (hit.normal as Vector2).dot(dir) < -0.3:
			return hit.position
	return Vector2.INF


## Piksele na granicy terenu wokol punktu. Liczone raz na nowe miejsce.
func _trace(at: Vector2) -> void:
	_edge.clear()
	var w := _player._terrain_world() as InfiniteMoss
	if w == null:
		return
	var mat := w.material_at(at + (at - _player.global_position - Vector2(0.0, -5.0)).normalized() * 3.0)
	_color = SOFT if WorldGen.is_soft_mat(mat) or (mat == WorldGen.MAT_FELT and _player.brush.felt_unlocked) else HARD
	var r := int(Tuning.feel.block_hint_radius)
	var c := at.round()
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			var p := c + Vector2(x, y)
			if x * x + y * y > r * r or w.density_smooth(p) <= 0.0:
				continue
			if w.density_smooth(p + Vector2(1, 0)) <= 0.0 or w.density_smooth(p - Vector2(1, 0)) <= 0.0 \
					or w.density_smooth(p + Vector2(0, 1)) <= 0.0 or w.density_smooth(p - Vector2(0, 1)) <= 0.0:
				_edge.append(p)


func _draw() -> void:
	var pulse := 0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.008)
	# ciemna obwodka: jasna kreska musi byc widoczna i na jasnym mchu, i na ciemnym tle
	for p in _edge:
		draw_rect(Rect2(p - Vector2.ONE, Vector2.ONE * 3.0), Color(0.03, 0.02, 0.05, _show * 0.7 * _near(p)))
	for p in _edge:
		draw_rect(Rect2(p, Vector2.ONE), Color(_color, _show * pulse * _near(p)))


## Pelna jasnosc przy punkcie styku, zanik dopiero przy koncu promienia.
func _near(p: Vector2) -> float:
	return clampf(1.6 - 1.4 * p.distance_to(_mark) / Tuning.feel.block_hint_radius, 0.0, 1.0)
