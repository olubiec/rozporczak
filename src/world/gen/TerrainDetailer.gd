class_name TerrainDetailer
extends RefCounted
## Detale krawedzi terenu (listki, ryzoidy, kwarc, krople) tworzone z haszy komorek swiata,
## wiec sa identyczne niezaleznie od tego, ktory chunk je buduje. Skopiowane z OrganicMass
## (ta sama paleta "Aura" i te same ksztalty), ale material jest per-punkt, nie per-bryla.

var material_type: int = 1
var seed_offset: int = 0
var detail_root: Node2D

func _pal(key: String) -> Color:
	return Color(EDGE_PAL.get(material_type, EDGE_PAL[1])[key])


# Paleta "Aura" detali krawedzi (ART_BIBLE §2b). Najjasniejsze tony tylko na powierzchniach do chodzenia.
const EDGE_PAL := {
	0: {"body": "2f6b3a", "lit": "4f9a45", "rim": "8ccb52", "refl": "c8ec7a", "shade": "1e4a2e"},
	1: {"body": "6b6a2a", "lit": "a8862e", "rim": "e0b85a", "refl": "f2d58a", "shade": "3e4a22"},
	2: {"body": "5a2a14", "lit": "8a3f1a", "rim": "c26a2e", "refl": "e08a48", "shade": "2e1a10"},
	3: {"body": "4a3022", "lit": "6b4a2e", "rim": "b9c4b4", "refl": "eaf2de", "shade": "2e2019"},
}
const C_RHIZOID := ["8a3f1a", "c26a2e", "5a2a14"]
const C_HYPHA := "dfe9d2"
const C_DEW := "2b8ca0"
const C_DEW_HI := "d6fbff"
const C_QUARTZ := ["7e8c86", "b9c4b4", "eaf2de", "4e5a55"]



func _add_shape(batches: Dictionary, color: Color, shape: PackedVector2Array) -> void:
	var key := color.to_html(true)
	if not batches.has(key):
		batches[key] = {"color": color, "pts": PackedVector2Array(), "polys": [], "order": batches.size()}
	var b: Dictionary = batches[key]
	var pts: PackedVector2Array = b["pts"]
	var base := pts.size()
	pts.append_array(shape)
	b["pts"] = pts
	var idx := PackedInt32Array()
	for k in range(shape.size()):
		idx.append(base + k)
	(b["polys"] as Array).append(idx)


## Lancetowaty listek: blaszka + jasniejsza polowa od strony swiatla + zeberko.
func _leaf_blade(batches: Dictionary, root: Vector2, dir: Vector2, length: float, half_w: float, body: Color, lit: Color, rib: Color) -> void:
	var perp := Vector2(-dir.y, dir.x)
	var up_side := -perp if perp.y > 0.0 else perp
	var a := PackedVector2Array()
	var b := PackedVector2Array()
	var l := PackedVector2Array()
	for k in range(7):
		var t := float(k) / 6.0
		var w := half_w * sin(PI * pow(t, 0.7)) * (1.0 - t * 0.2)
		var c := root + dir * length * t
		a.append(c + up_side * w)
		b.append(c - up_side * w)
		l.append(c + up_side * w * 0.15)
	var full := a.duplicate()
	var rb := b.duplicate()
	rb.reverse()
	full.append_array(rb)
	_add_shape(batches, body, full)
	var half := a.duplicate()
	var rl := l.duplicate()
	rl.reverse()
	half.append_array(rl)
	_add_shape(batches, lit, half)
	if length > 12.0:
		var rib_poly := PackedVector2Array([root, root + dir * length * 0.75 + up_side * 0.4, root + dir * length * 0.75 - up_side * 0.6])
		_add_shape(batches, rib, rib_poly)


func _quartz(batches: Dictionary, c: Vector2, r: float, rng: RandomNumberGenerator) -> void:
	# otoczak: nieregularna, obla bryla (kilka harmonicznych), bez ostrych krawedzi
	var p1 := rng.randf() * TAU
	var p2 := rng.randf() * TAU
	var p3 := rng.randf() * TAU
	var squash := rng.randf_range(0.6, 0.9)
	var n := 16
	var body := PackedVector2Array()
	var shade := PackedVector2Array()
	var lit := PackedVector2Array()
	var hi := PackedVector2Array()
	for k in range(n):
		var a := TAU * float(k) / float(n)
		var rr := r * (1.0 + 0.18 * sin(a * 2.0 + p1) + 0.12 * sin(a * 3.0 + p2) + 0.06 * sin(a * 5.0 + p3))
		var pt := c + Vector2(cos(a), sin(a) * squash) * rr
		body.append(pt)
		var facing := Vector2(cos(a), sin(a)).dot(Vector2(-0.6, -0.8))
		if facing > -0.1:
			lit.append(pt)
		if facing > 0.45:
			hi.append(c + (pt - c) * 0.8)
	_add_shape(batches, Color(C_QUARTZ[3]), body)
	if lit.size() >= 2:
		lit.append(c + Vector2(r * 0.25, r * 0.15))
		_add_shape(batches, Color(C_QUARTZ[0]), lit)
	if hi.size() >= 2:
		hi.append(c + Vector2(-r * 0.1, -r * 0.1))
		_add_shape(batches, Color(C_QUARTZ[1]), hi)


func _spawn_top_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	match material_type:
		0:
			# zywe listki Korony: dachowkowo zachodza na siebie, pochylone w jedna strone (jak dywan mchu)
			var lean := 1.0 if sin(p.x * 0.013 + float(seed_offset)) > 0.0 else -1.0
			var count := 1 if rng.randf() < 0.7 else 2
			var d := Vector2.UP
			var length := 0.0
			for _c in range(count):
				if rng.randf() < 0.15:
					lean = -lean
				d = (nrm + Vector2(lean * rng.randf_range(0.3, 1.6), -0.2)).normalized()
				length = rng.randf_range(7.0, 21.0)
				var root := p - nrm * 2.0 + Vector2(rng.randf_range(-3.0, 3.0), 0.0)
				_leaf_blade(batches, root, d, length, length * rng.randf_range(0.22, 0.32), _pal("body"), _pal("lit"), _pal("rim"))
			if rng.randf() < 0.035:
				var tip := p - nrm * 2.0 + d * length
				_add_shape(batches, Color(C_DEW), _circle(tip + Vector2(0, 1.5), 2.4))
				_add_shape(batches, Color(C_DEW_HI), _circle(tip + Vector2(-0.8, 0.6), 0.8))
		1:
			# zolknace liscie Gestwiny: luzno opadaja na boki, wiekszosc lezy na powierzchni
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			var d := Vector2(side, rng.randf_range(-0.45, -0.1)).normalized()
			var length := rng.randf_range(10.0, 17.0)
			_leaf_blade(batches, p - nrm * 1.5, d, length, length * 0.26, _pal("body"), _pal("lit"), _pal("shade"))
		2:
			# petelki ryzoidow wystajace z filcu
			_add_rhizoid(p, Vector2(0, -1).rotated(rng.randf_range(-1.2, 1.2)), rng.randf_range(4.0, 10.0), rng)
		_:
			# Podloze: ziarna kwarcu do polowy w torfie, czasem plaski martwy listek
			if rng.randf() < 0.55:
				_quartz(batches, p - nrm * rng.randf_range(0.5, 2.0), rng.randf_range(3.0, 7.0), rng)
			else:
				var d := Vector2(1, 0).rotated(rng.randf_range(-0.3, 0.3)) * (1.0 if rng.randf() < 0.5 else -1.0)
				_leaf_blade(batches, p - nrm * 1.0, d, rng.randf_range(10.0, 18.0), 2.2, _pal("body"), _pal("lit"), _pal("shade"))


func _spawn_wall_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	if material_type == 3:
		if rng.randf() < 0.5:
			_quartz(batches, p - nrm * 1.5, rng.randf_range(2.5, 5.0), rng)
		return
	if material_type == 2:
		_add_rhizoid(p, (nrm + Vector2(0, 0.6)).normalized(), rng.randf_range(5.0, 14.0), rng)
		return
	var d := (nrm + Vector2(0, -0.35)).normalized().rotated(rng.randf_range(-0.5, 0.5))
	var length := rng.randf_range(7.0, 14.0)
	_leaf_blade(batches, p - nrm * 1.5, d, length, length * 0.2, _pal("shade"), _pal("body"), _pal("shade"))


func _spawn_ceiling_detail(batches: Dictionary, p: Vector2, nrm: Vector2, rng: RandomNumberGenerator) -> void:
	var roll := rng.randf()
	if material_type == 0 and roll < 0.55:
		# spody listkow zwisaja w tunel; na czubku czasem kropla
		var d := Vector2(0, 1).rotated(rng.randf_range(-0.7, 0.7))
		var length := rng.randf_range(6.0, 13.0)
		_leaf_blade(batches, p - nrm * 1.5, d, length, length * 0.2, _pal("shade"), _pal("body"), _pal("shade"))
		if rng.randf() < 0.18:
			var tip := p + d * length
			_add_shape(batches, Color(C_DEW), _circle(tip + Vector2(0, 1.5), 1.8))
			_add_shape(batches, Color(C_DEW_HI), _circle(tip + Vector2(-0.5, 1.0), 0.6))
		return
	if roll < 0.12:
		# biala strzepka grzybni: dluga, prosta nitka
		_add_thread(p, Vector2(0, 1).rotated(rng.randf_range(-0.5, 0.5)), rng.randf_range(10.0, 26.0), Color(C_HYPHA, 0.75), rng)
	else:
		_add_rhizoid(p, Vector2(nrm.x * 0.4, 1.0).normalized(), rng.randf_range(4.0, 16.0), rng)


func _add_rhizoid(p: Vector2, dir: Vector2, length: float, rng: RandomNumberGenerator) -> void:
	_add_thread(p, dir, length, Color(C_RHIZOID[rng.randi() % C_RHIZOID.size()]), rng)


func _add_thread(p: Vector2, dir: Vector2, length: float, col: Color, rng: RandomNumberGenerator) -> void:
	var line := Line2D.new()
	var lp := PackedVector2Array()
	var ph := rng.randf() * TAU
	var sway := rng.randf_range(0.6, 2.2)
	var perp := Vector2(-dir.y, dir.x)
	for k in range(5):
		var t := float(k) / 4.0
		lp.append(p + dir * length * t + perp * sin(ph + t * 4.2) * sway * t)
	line.points = lp
	line.width = 1.0
	line.antialiased = false
	line.default_color = col
	detail_root.add_child(line)


func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in range(8):
		var a := TAU * float(k) / 8.0
		out.append(c + Vector2(cos(a), sin(a)) * r)
	return out

