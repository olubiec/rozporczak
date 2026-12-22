class_name SurfacePath
extends RefCounted
## Linia podloza pod cialem, takze na scianach, w katach i pod spodem galazek.
## Marsz po powierzchni promieniami fizyki: krok w przod, w kat wklesly albo za krawedz.
## Kierunek dodatni: styczna (-n.y, n.x), czyli w prawo na ziemi i w gore na prawej scianie.

const STEP := 2.5
const REACH := 20.0
const PROBE := 2.5
const FIND := 15.0
const MASK := 1

var hit := false
## Punkty od tylu do przodu, wygladzone, z normalnymi i dlugoscia luku (0 = pod srodkiem ciala).
var pts := PackedVector2Array()
var nrm := PackedVector2Array()
var arc := PackedFloat32Array()


static func tangent(n: Vector2) -> Vector2:
	return Vector2(-n.y, n.x)


## center: srodek ciala, n: ostatnia znana normalna podloza.
func trace(space: PhysicsDirectSpaceState2D, exclude: Array[RID], center: Vector2, n: Vector2) -> bool:
	hit = false
	var h := _ray(space, exclude, center, center - n * FIND)
	if h.is_empty():
		# srodek ciala wystaje za krawedz: najblizszy punkt podloza z wachlarza promieni
		var best := FIND
		for a: float in [0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6]:
			var k := _ray(space, exclude, center, center - n.rotated(a) * FIND)
			if not k.is_empty() and center.distance_to(k.position) < best:
				best = center.distance_to(k.position)
				h = k
	if h.is_empty():
		return false
	var p0: Vector2 = h.position
	var n0: Vector2 = h.normal
	if n0.length_squared() < 0.5:
		return false
	hit = true
	var back := _march(space, exclude, p0, n0, -1.0)
	var front := _march(space, exclude, p0, n0, 1.0)
	back.reverse()
	back.append(p0)
	back.append_array(front)
	_build(back, front.size())
	return true


## Prosta linia przez p (powietrze, podglad bez gracza).
func flat(p: Vector2, n: Vector2) -> void:
	hit = false
	var t := tangent(n)
	var raw := PackedVector2Array()
	for i in range(-8, 9):
		raw.append(p + t * float(i) * STEP)
	_build(raw, 8)


func _march(space: PhysicsDirectSpaceState2D, exclude: Array[RID], p: Vector2, n: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var len_ := 0.0
	for _i in 12:
		if len_ >= REACH:
			break
		var t := tangent(n) * s
		var up := p + n * PROBE
		var h := _ray(space, exclude, up, up + t * (STEP + 0.8))  # kat wklesly
		if h.is_empty():
			h = _ray(space, exclude, up + t * STEP, p + t * STEP - n * PROBE)  # dalej po powierzchni
		if h.is_empty():
			h = _ray(space, exclude, p + t * STEP - n * PROBE, p - t * STEP - n * PROBE)  # za krawedzia
		var q := p + t * STEP
		if not h.is_empty() and (h.normal as Vector2).length_squared() > 0.5:
			q = h.position
			n = h.normal
		len_ += maxf(0.5, p.distance_to(q))
		p = q
		out.append(p)
	return out


func _build(raw: PackedVector2Array, front_n: int) -> void:
	var c := raw.size() - 1 - front_n
	for _pass in 2:
		var prev := raw.duplicate()
		for i in range(1, raw.size() - 1):
			raw[i] = prev[i] * 0.5 + (prev[i - 1] + prev[i + 1]) * 0.25
	pts = raw
	nrm.resize(raw.size())
	arc.resize(raw.size())
	for i in raw.size():
		var d := raw[mini(i + 1, raw.size() - 1)] - raw[maxi(i - 1, 0)]
		d = d.normalized() if d.length_squared() > 1e-6 else Vector2.RIGHT
		nrm[i] = Vector2(d.y, -d.x)
	arc[c] = 0.0
	for i in range(c + 1, raw.size()):
		arc[i] = arc[i - 1] + raw[i].distance_to(raw[i - 1])
	for i in range(c - 1, -1, -1):
		arc[i] = arc[i + 1] - raw[i].distance_to(raw[i + 1])


func _seg(s: float) -> int:
	var i := 0
	while i < arc.size() - 2 and arc[i + 1] < s:
		i += 1
	return i


func at(s: float) -> Vector2:
	var i := _seg(s)
	return pts[i].lerp(pts[i + 1], (s - arc[i]) / maxf(0.01, arc[i + 1] - arc[i]))


func normal_at(s: float) -> Vector2:
	var i := _seg(s)
	var n := nrm[i].lerp(nrm[i + 1], clampf((s - arc[i]) / maxf(0.01, arc[i + 1] - arc[i]), 0.0, 1.0))
	return n.normalized() if n.length_squared() > 1e-4 else nrm[i]


## Miejsce na luku najblizsze punktowi p.
func nearest(p: Vector2) -> float:
	var best := INF
	var s := 0.0
	for i in pts.size() - 1:
		var d := pts[i + 1] - pts[i]
		var t := clampf((p - pts[i]).dot(d) / maxf(0.001, d.length_squared()), 0.0, 1.0)
		var e := p.distance_squared_to(pts[i] + d * t)
		if e < best:
			best = e
			s = lerpf(arc[i], arc[i + 1], t)
	return s


static func _ray(space: PhysicsDirectSpaceState2D, exclude: Array[RID], a: Vector2, b: Vector2) -> Dictionary:
	var q := PhysicsRayQueryParameters2D.create(a, b, MASK, exclude)
	q.collide_with_areas = false
	return space.intersect_ray(q)
