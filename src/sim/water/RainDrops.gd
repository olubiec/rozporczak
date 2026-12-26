class_name RainDrops
extends Node2D
## Krople deszczu w kadrze. Kazda leci tylko w kolumnie otwartej do nieba i konczy sie na pierwszej
## przeszkodzie: na terenie albo na lustrze wody (tam zostawia rozprysk). Pod woda i pod nawisem jest sucho.
## Sama wode dolewa WaterSim; to tylko rysunek.

const DROP := Color(0.72, 0.9, 0.95, 0.55)
const SPLASH := Color(0.8, 0.95, 1.0, 0.7)

var _x := PackedFloat32Array()
var _y := PackedFloat32Array()
var _end := PackedFloat32Array()
var _speed := PackedFloat32Array()
## s do konca rozprysku; -1: kropla jeszcze leci
var _hit := PackedFloat32Array()


func _init() -> void:
	name = "RainDrops"
	top_level = true
	z_as_relative = false
	z_index = 5
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func count() -> int:
	return _x.size()


## Gdzie konczy lot kropla spadajaca w tej kolumnie z wysokosci `from`: teren albo tafla.
## -INF: kolumna jest wyzej przykryta, wiec tu nie pada.
static func land_y(x: float, from: float, to: float) -> float:
	var c := WaterSim.world_to_cell(Vector2(x, from))
	if c.x < 0 or c.x >= WaterSim.cols:
		return -INF
	if c.y >= 0 and not WaterSim.is_open_to_sky(Vector2(x, from)):
		return -INF
	var last := WaterSim.world_to_cell(Vector2(x, to)).y
	for j in range(maxi(c.y, 0), mini(last, WaterSim.rows - 1) + 1):
		var at := WaterSim.cell_to_world(Vector2i(c.x, j))
		if WaterSim.is_solid_cell(Vector2i(c.x, j)):
			return at.y - WaterSim.cell * 0.5
		var s := WaterSim.surface_y_at(Vector2(x, at.y))
		if is_finite(s):
			# kadr zaczyna sie juz pod woda
			return s if s >= from else -INF
	return to


## frames: kadry swiata, w ktorych ma padac (pusto: dolatuja juz tylko te, ktore leca).
func step(delta: float, frames: Array[Rect2]) -> void:
	var T: WorldTuning = Tuning.world
	for i in range(_x.size() - 1, -1, -1):
		if _hit[i] >= 0.0:
			_hit[i] -= delta
			if _hit[i] < 0.0:
				_drop(i)
			continue
		_y[i] += _speed[i] * delta
		if _y[i] >= _end[i]:
			_y[i] = _end[i]
			_hit[i] = T.rain_splash_s
	for f in frames:
		var want := T.rain_drops_per_s * f.size.x / 320.0 * delta
		var n := int(want) + int(randf() < fposmod(want, 1.0))
		for k in n:
			_spawn(f)
	visible = not _x.is_empty()
	if visible:
		queue_redraw()


func _spawn(f: Rect2) -> void:
	var x := roundf(randf_range(f.position.x, f.end.x))
	var end := land_y(x, f.position.y, f.end.y + 8.0)
	if end <= f.position.y:
		return
	_x.append(x)
	_y.append(f.position.y - randf_range(0.0, 8.0))
	_end.append(end)
	_speed.append(randf_range(Tuning.world.rain_drop_speed.x, Tuning.world.rain_drop_speed.y))
	_hit.append(-1.0)


func _drop(i: int) -> void:
	_x.remove_at(i)
	_y.remove_at(i)
	_end.remove_at(i)
	_speed.remove_at(i)
	_hit.remove_at(i)


func _draw() -> void:
	for i in _x.size():
		var p := Vector2(_x[i], roundf(_y[i]))
		if _hit[i] < 0.0:
			draw_rect(Rect2(p - Vector2(0, 3), Vector2(1, 3)), DROP)
		else:
			var k := 1.0 - _hit[i] / Tuning.world.rain_splash_s
			var off := 1.0 + roundf(k * 2.0)
			var c := Color(SPLASH, SPLASH.a * (1.0 - k))
			draw_rect(Rect2(p + Vector2(-off, -1.0 - roundf(k)), Vector2.ONE), c)
			draw_rect(Rect2(p + Vector2(off, -1.0 - roundf(k)), Vector2.ONE), c)
