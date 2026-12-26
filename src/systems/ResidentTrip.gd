class_name ResidentTrip
extends RefCounted
## Droga domownika przez kepke: od miejsca, w ktorym sie obudzil (albo od starego domu), do domu.
## Idzie po scianach jak niesporczak. Droge liczy watek na kopii siatki wody, wiec obraz nie staje.

const DIG := 9
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var pos := Vector2.ZERO
var angle := 0.0          # obrot ciala: brzuchem do podloza
var face := 1.0
var digging := false      # przeciska sie przez miekkie (nie bylo wolnej drogi)
var arrived := false

var _wait := 0.0
var _task := -1
var _out: Array = []      # [punkty, normalne, czy w terenie]
var _d := 0.0


static func begin(from: Vector2, to: Vector2, wait: float) -> ResidentTrip:
	var t := ResidentTrip.new()
	t.pos = from
	t._wait = wait
	if not WaterSim.is_attached():
		t.arrived = true
		return t
	var a := WaterSim.world_to_cell(from)
	var b := WaterSim.world_to_cell(to)
	var solid := WaterSim.solid_copy()
	var size := Vector2i(WaterSim.cols, WaterSim.rows)
	t._task = WorkerThreadPool.add_task(func() -> void: t._out = find(solid, size, a, b), false, "ResidentTrip")
	return t


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func step(delta: float) -> void:
	_wait -= delta
	if arrived or _wait > 0.0 or (_task >= 0 and not WorkerThreadPool.is_task_completed(_task)):
		return
	finish()
	if _out.is_empty():
		arrived = true
		return
	var pts: PackedVector2Array = _out[0]
	_d += delta * Tuning.extras.resident_trip_speed / WaterSim.cell
	if _d >= pts.size() - 1:
		arrived = true
		return
	var i := int(_d)
	var f := _d - i
	var at := WaterSim.origin + pts[i].lerp(pts[i + 1], f) * WaterSim.cell
	var n: Vector2 = (_out[1] as PackedVector2Array)[i].lerp((_out[1] as PackedVector2Array)[i + 1], f)
	if n.length_squared() > 0.01:
		angle = lerp_angle(angle, n.angle() + PI * 0.5, 1.0 - exp(-8.0 * delta))
	var along := (at - pos).dot(Vector2.RIGHT.rotated(angle))
	if absf(along) > 0.02:
		face = signf(along)
	pos = pos.move_toward(at, Tuning.extras.resident_trip_speed * delta * 2.0)
	digging = (_out[2] as PackedByteArray)[i] == 1


## Najkrotsza droga po komorkach: najpierw tylko przy scianach, potem takze przez puste i wode,
## a gdy komora jest zamknieta, takze przez teren, ale jak najmniej (komorka terenu kosztuje DIG). Pusta tablica: nie ma drogi.
static func find(solid: PackedInt32Array, size: Vector2i, a: Vector2i, b: Vector2i) -> Array:
	for how in 3:
		var path := _search(solid, size, _free_near(solid, size, a), _free_near(solid, size, b), how)
		if path.is_empty():
			continue
		var pts := PackedVector2Array()
		var ups := PackedVector2Array()
		var inside := PackedByteArray()
		for i in path.size():
			var p := Vector2.ZERO
			var n := Vector2.ZERO
			# srednia z sasiadow wygladza schodki siatki
			for k in range(-2, 3):
				var id := path[clampi(i + k, 0, path.size() - 1)]
				p += Vector2(id % size.x, id / size.x) + Vector2(0.5, 0.5)
				n += _away(solid, size, id)
			pts.append(p / 5.0)
			ups.append(n.normalized() if n.length_squared() > 0.01 else Vector2.UP)
			inside.append(int(solid[path[i]] != WaterSim.AIR))
		return [pts, ups, inside]
	return []


static func _free_near(solid: PackedInt32Array, size: Vector2i, c: Vector2i) -> int:
	for r in 5:
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var q := (c + Vector2i(x, y)).clamp(Vector2i.ZERO, size - Vector2i.ONE)
				if solid[q.y * size.x + q.x] == WaterSim.AIR:
					return q.y * size.x + q.x
	c = c.clamp(Vector2i.ZERO, size - Vector2i.ONE)
	return c.y * size.x + c.x


## Kierunek od najblizszych scian.
static func _away(solid: PackedInt32Array, size: Vector2i, id: int) -> Vector2:
	var out := Vector2.ZERO
	var x := id % size.x
	var y := id / size.x
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if x + dx >= 0 and x + dx < size.x and y + dy >= 0 and y + dy < size.y and solid[id + dy * size.x + dx] != WaterSim.AIR:
				out -= Vector2(dx, dy)
	return out


static func _search(solid: PackedInt32Array, size: Vector2i, from: int, to: int, how: int) -> PackedInt32Array:
	var came := PackedInt32Array()
	came.resize(solid.size())
	came.fill(-1)
	came[from] = from
	# kolejka wedlug kosztu: komorki terenu czekaja DIG krokow dalej
	var waves: Array[PackedInt32Array] = [PackedInt32Array([from])]
	var from_dug := {}   # komorka terenu -> skad, dopoki nie przyjdzie jej kolej
	var cost := 0
	var head := 0
	while came[to] < 0:
		if head >= waves[cost].size():
			cost += 1
			head = 0
			if cost >= waves.size():
				break
			continue
		var id := waves[cost][head]
		head += 1
		if from_dug.has(id):
			came[id] = from_dug[id]
			from_dug.erase(id)
		var x := id % size.x
		for s in SIDES:
			var n := id + s.y * size.x + s.x
			if n < 0 or n >= solid.size() or x + s.x < 0 or x + s.x >= size.x or came[n] >= 0 or from_dug.has(n):
				continue
			if how < 2 and solid[n] != WaterSim.AIR:
				continue
			if how == 0 and n != to and not _by_wall(solid, size, n):
				continue
			var later := cost + (DIG if solid[n] != WaterSim.AIR else 1)
			while waves.size() <= later:
				waves.append(PackedInt32Array())
			waves[later].append(n)
			if solid[n] != WaterSim.AIR:
				from_dug[n] = id
			else:
				came[n] = id
	var path := PackedInt32Array()
	if came[to] < 0:
		return path
	var at := to
	while at != from:
		path.append(at)
		at = came[at]
	path.append(from)
	path.reverse()
	return path


static func _by_wall(solid: PackedInt32Array, size: Vector2i, id: int) -> bool:
	var x := id % size.x
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := id + dy * size.x + dx
			if n >= 0 and n < solid.size() and x + dx >= 0 and x + dx < size.x and solid[n] != WaterSim.AIR:
				return true
	return false
