class_name TerrainDetailer
extends RefCounted
## Drobne wyrostki na blonie pasm: rzeski z koralikami, brodawki, petle, zwisajace nitki sluzu.
## Wszystko trafia do jednej siatki na blok (trojkaty z kolorem), a los pochodzi z haszy punktu,
## wiec wyglad nie zalezy od kolejnosci budowania. Sama tkanke rysuje organic_moss_world.gdshader.

enum { CROWN = 0, THICKET = 1, FELT = 2, SUBSTRATE = 3, QUARTZ = 4 }

## Tony jak w rampach shadera: ciemny, sredni, jasny, szczyt.
const PAL := {
	CROWN: ["17503f", "2b8a55", "6cc455", "d2f07a"],
	THICKET: ["481c48", "86305f", "cb6078", "ffb9a8"],
	FELT: ["3b1019", "6e1f24", "a23d32", "d9745a"],
	SUBSTRATE: ["252848", "474a74", "7e7dab", "cac8ea"],
	QUARTZ: ["57768f", "98bbcb", "d6ecf1", "ffffff"],
}

var verts := PackedVector2Array()
var cols := PackedColorArray()
var idxs := PackedInt32Array()


func is_empty() -> bool:
	return verts.is_empty()


func build_mesh() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Wyrostki dla odcinka konturu: p = srodek, n = normalna na zewnatrz.
func decorate(kind: int, p: Vector2, n: Vector2, rng: RandomNumberGenerator) -> void:
	var c: Array = PAL[kind]
	var roll := rng.randf()
	if kind == QUARTZ:
		return
	if n.y < -0.35:
		# wierzch: rzadko i nisko, zeby linia chodzenia zostala czytelna
		if roll < 0.16:
			_tuft(p, n, rng, c, kind)
		elif roll < 0.34:
			_papilla(p, n, rng.randf_range(1.6, 3.2), c)
	elif n.y > 0.4:
		if roll < 0.20:
			_drip(p, rng, c)
		elif roll < 0.42:
			_hair(p, n.rotated(rng.randf_range(-0.6, 0.6)), rng.randf_range(4.0, 10.0), rng, Color(c[1]), Color(c[1]))
	else:
		if roll < 0.14:
			_loop(p, n, rng, c)
		elif roll < 0.36:
			_hair(p, (n + Vector2(0, -0.5)).normalized().rotated(rng.randf_range(-0.5, 0.5)), rng.randf_range(3.0, 8.0), rng, Color(c[1]), Color(c[2]))


## Mostek a-b: 2-5 nitek rozchodzacych sie przy pasmach i sciagnietych w srodku, czasem z wezlem.
func bridge(kind: int, a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> void:
	var c: Array = PAL[kind]
	var dark := Color(c[0]).lerp(Color("0a1416"), 0.25)
	var mid := Color(c[0]).lerp(Color(c[1]), 0.35)
	var ab := b - a
	var side := Vector2(-ab.y, ab.x).normalized()
	var off := side * rng.randf_range(-7.0, 7.0)
	var n := rng.randi_range(2, 5)
	var waist := rng.randf_range(0.15, 0.5)
	var bow := rng.randf_range(-5.0, 5.0)
	for i in range(n):
		var u := lerpf(-1.0, 1.0, float(i) / float(n - 1)) * rng.randf_range(7.0, 13.0)
		var w := rng.randf_range(1.0, 3.2)
		var prev := a + off + side * u
		for k in range(1, 9):
			var t := float(k) / 8.0
			var pinch := lerpf(1.0, waist, sin(t * PI))
			var q := a + ab * t + off + side * (u * pinch + sin(t * PI) * bow)
			_seg(prev, q, w + absf(t - 0.5) * 2.0, dark)
			if w > 1.6:
				_seg(prev - Vector2(0, w * 0.4), q - Vector2(0, w * 0.4), 1.0, mid)
			prev = q
	if rng.randf() < 0.35:
		_bead((a + b) * 0.5 + off + side * bow, rng.randf_range(2.2, 4.0), dark, mid)


## Pek rzesek; w Koronie konczy sie szklistymi koralikami, w Gestwinie zwija sie w slimaczki.
func _tuft(p: Vector2, n: Vector2, rng: RandomNumberGenerator, c: Array, kind: int) -> void:
	var k := rng.randi_range(2, 4)
	for i in range(k):
		var dir := n.rotated(lerpf(-0.7, 0.7, float(i) / float(k - 1)) + rng.randf_range(-0.15, 0.15))
		var root := p + Vector2(-n.y, n.x) * (float(i) - 0.5 * float(k - 1)) * 1.6 - n
		var tip := _hair(root, dir, rng.randf_range(5.0, 12.0), rng, Color(c[1]), Color(c[2]), 1.0 if kind == THICKET else 0.35)
		if kind == CROWN or rng.randf() < 0.3:
			_bead(tip, rng.randf_range(1.1, 1.7), Color(c[2]), Color(c[3]))


func _papilla(p: Vector2, n: Vector2, r: float, c: Array) -> void:
	_bead(p + n * r * 0.35, r, Color(c[1]), Color(c[3]))


## Petla: nitka wychodzi z blony i do niej wraca.
func _loop(p: Vector2, n: Vector2, rng: RandomNumberGenerator, c: Array) -> void:
	var t := Vector2(-n.y, n.x)
	var w := rng.randf_range(3.0, 6.0)
	var h := rng.randf_range(4.0, 9.0)
	var prev := p - t * w - n
	for k in range(1, 7):
		var u := float(k) / 6.0
		var q := p + t * lerpf(-w, w, u) + n * (sin(u * PI) * h - 1.0)
		_seg(prev, q, 1.0, Color(c[2]) if k < 4 else Color(c[1]))
		prev = q


## Zwisajaca nitka sluzu z kropla.
func _drip(p: Vector2, rng: RandomNumberGenerator, c: Array) -> void:
	var tip := _hair(p - Vector2(0, 1), Vector2(0, 1), rng.randf_range(5.0, 15.0), rng, Color(c[0]), Color(c[1]), 0.15)
	_bead(tip, rng.randf_range(1.0, 1.9), Color(c[1]), Color(c[2]))


func _hair(root: Vector2, dir: Vector2, length: float, rng: RandomNumberGenerator, a: Color, b: Color, curl: float = 0.5) -> Vector2:
	var bend := rng.randf_range(-1.0, 1.0) * curl
	var steps := 5
	var p := root
	var d := dir
	for k in range(steps):
		d = d.rotated(bend * float(k) / float(steps) * 1.6)
		var q := p + d * length / float(steps)
		_seg(p, q, 1.0, a if k < 3 else b)
		p = q
	return p


func _seg(a: Vector2, b: Vector2, w: float, col: Color) -> void:
	var d := b - a
	if d.length_squared() < 0.01:
		return
	var o := Vector2(-d.y, d.x).normalized() * w * 0.5
	var base := verts.size()
	verts.append_array([a + o, b + o, b - o, a - o])
	for _i in 4:
		cols.append(col)
	idxs.append_array([base, base + 1, base + 2, base, base + 2, base + 3])


func _bead(c: Vector2, r: float, body: Color, hi: Color) -> void:
	_disc(c, r, body)
	_disc(c + Vector2(-0.3, -0.4) * r, r * 0.45, hi)


func _disc(c: Vector2, r: float, col: Color) -> void:
	var base := verts.size()
	for k in 7:
		verts.append(c + Vector2.from_angle(TAU * float(k) / 7.0) * r)
		cols.append(col)
	for k in range(1, 6):
		idxs.append_array([base, base + k, base + k + 1])
