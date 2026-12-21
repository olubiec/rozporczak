class_name TerrainChunk
extends Node2D
## Jeden pas swiata 256 px szerokosci (cala wysokosc 760 px) zbudowany z pola gestosci WorldGen.
## Budowany etapami (advance()), po jednym na klatke, zeby ruch po swiecie nie zacinal:
##   0 probkowanie gestosci   1 siatka (marching squares) + kolizja   2 detale krawedzi
##   3 woda, schronienia, zarodniki, zasoby   4 tlo (pedy w oddali)
## Szwy miedzy chunkami nie istnieja: wspolne rogi siatki maja te same wartosci, a punkty
## przeciecia liczone sa zawsze w tej samej kolejnosci.

const CELL := 8.0
const NX := 32
const NY := 95
const CHUNK_W := 256.0
const DEPTH_PX := 17.0
const STAGES := 5
const COLLISION_THICKNESS := 7.0
const BLOCK := 8
const BX := 4   # NX / BLOCK
const BY := 12  # ceil(NY / BLOCK)
const BLOCKS_PER_ADVANCE := 8
const EDIT_CLAMP := 30.0
## Gestosc jednej probki = 1 jednostka masy pedzla (kopanie i lepienie licza tylko czesc 0..MASS_UNIT).
const MASS_UNIT := 10.0

const SHELTER_SCENE := "res://src/world/ShelterSpot.tscn"
const SPORE_SCENE := "res://src/world/GlowSpore.tscn"
const RESOURCE_SCENE := "res://src/interactables/ResourceNode.tscn"
const EXPOSURE_SCENE := "res://src/world/ExposureZone.tscn"
const WIND_SCENE := "res://src/world/WindDropPoint.tscn"
const GROW_SCENE := "res://src/interactables/GrowSpot.tscn"
const BARRIER_SCENE := "res://src/interactables/SoftBarrier.tscn"

var gen: WorldGen
var cx: int = 0
var terrain_material: Material
var stage: int = 0
## Woda startowa chunka (klucz -> wielokat w swiecie). Wlewana do WaterSim raz na gre (seed_water).
var water_seeds := {}
## Kamienie rosy chunka (klucz -> wylot w swiecie). Rejestrowane w WaterSim.add_spring.
var springs := {}
var surface_springs := {}
var surface_spring_stones := {}
var surface_spring_sides := {}

var _dens := PackedFloat32Array()        # kolizja (bez pni)
var _dens_trunks := PackedFloat32Array() # tylko pnie (wizualnie z tylu, bez kolizji i bez Rim)
var _mat := PackedByteArray()          # material probki (WorldGen.MAT_*)
var _blocks := {}                      # Vector2i -> {mesh, body, det, segs}
var _dirty := {}                       # Vector2i -> true (bloki do przebudowy po edycji)
var _mass_root: Node2D
var _col_root: Node2D
var _det_root: Node2D
## Edycje pedzla: indeks probki -> gestosc. Do zapisu gry (Etap 2).
var edits := {}
## Ubite sciezki (C-04, M1-E9): indeks probki -> TAMPED_BIT albo licznik wizyt (dzien << 4 | n).
var tamped := {}
const TAMPED_BIT := -1
var _pending_edits := {}
var _disp: FastNoiseLite
var _entities: Node2D
var _rng := RandomNumberGenerator.new()
var _mesh_block_idx := 0
var _det_block_idx := 0


func setup(g: WorldGen, chunk_x: int, mat: Material) -> void:
	gen = g
	cx = chunk_x
	terrain_material = mat
	position = Vector2(float(cx) * CHUNK_W, 0.0)
	name = "Chunk_%d" % cx
	_disp = FastNoiseLite.new()
	_disp.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_disp.fractal_type = FastNoiseLite.FRACTAL_NONE
	_disp.seed = int(WorldGen.hash2(g.world_seed, 4242, 5) & 0x7fffffff)
	_disp.frequency = 0.085
	_rng.seed = WorldGen.hash2(cx, g.world_seed, 991)


func is_done() -> bool:
	return stage >= STAGES


func build_all() -> void:
	while not is_done():
		advance()


func advance() -> void:
	match stage:
		0:
			_sample()
			_place_spring()
			_place_surface_spring()
			_apply_pending_edits()
			_mesh_block_idx = 0
			_det_block_idx = 0
			stage += 1
		1:
			if _build_mesh_slice():
				stage += 1
		2:
			if _build_details_slice():
				stage += 1
		3:
			_build_entities()
			stage += 1
		4:
			_build_backdrop()
			stage += 1


func _idx(i: int, j: int) -> int:
	return i * (NY + 1) + j


# --------------------------------------------------------------------------------------
# 0. Probkowanie
# --------------------------------------------------------------------------------------

func _sample() -> void:
	_dens.resize((NX + 1) * (NY + 1))
	_dens_trunks.resize((NX + 1) * (NY + 1))
	_mat.resize((NX + 1) * (NY + 1))
	_mass_root = Node2D.new()
	_mass_root.name = "Mass"
	add_child(_mass_root)
	_col_root = Node2D.new()
	_col_root.name = "Collision"
	add_child(_col_root)
	_det_root = Node2D.new()
	_det_root.name = "EdgeDetails"
	add_child(_det_root)
	for i in range(NX + 1):
		var x := float(cx * NX + i) * CELL
		var s := gen.surface(x)
		for j in range(NY + 1):
			var y := float(j) * CELL
			var d := gen.density(x, y, s)
			_dens[_idx(i, j)] = d
			_mat[_idx(i, j)] = gen.material_at(x, y, s) if d > -12.0 else WorldGen.MAT_SOFT
			_dens_trunks[_idx(i, j)] = gen.trunk_density(x, y) if y < s + 30.0 else -99.0


# --------------------------------------------------------------------------------------
# 1. Siatka i kolizja
# --------------------------------------------------------------------------------------

func _cpos(i: int, j: int) -> Vector2:
	return Vector2(float(i) * CELL, float(j) * CELL)


func _crossing(f: PackedFloat32Array, i0: int, j0: int, i1: int, j1: int) -> Vector2:
	if i1 < i0 or j1 < j0:
		var ti := i0
		var tj := j0
		i0 = i1
		j0 = j1
		i1 = ti
		j1 = tj
	var va := f[_idx(i0, j0)]
	var vb := f[_idx(i1, j1)]
	var t := clampf(va / (va - vb), 0.04, 0.96)
	return _cpos(i0, j0).lerp(_cpos(i1, j1), t)


func _displace(p: Vector2) -> Vector2:
	var wp := p + position
	return p + Vector2(_disp.get_noise_2d(wp.x, wp.y), _disp.get_noise_2d(wp.x + 311.0, wp.y + 97.0)) * 2.6


func _depth(v: float) -> float:
	return clampf(v / DEPTH_PX, 0.0, 1.0)


## Siatka, kolizja i detale sa w blokach BLOCK x BLOCK komorek (64 px), zeby kopanie
## przebudowywalo tylko male kawalki (kilkadziesiat ksztaltow), a nie caly chunk.
func _build_mesh_slice() -> bool:
	var total := BX * BY
	var end_idx := mini(_mesh_block_idx + BLOCKS_PER_ADVANCE, total)
	while _mesh_block_idx < end_idx:
		var bi := _mesh_block_idx / BY
		var bj := _mesh_block_idx % BY
		_build_block(Vector2i(bi, bj), false)
		_mesh_block_idx += 1
	if _mesh_block_idx >= total:
		var tr := _march_range(_dens_trunks, 0, NX, 0, NY, true, false, false)
		_add_mesh(tr, "Trunks", -5, Color(0.62, 0.68, 0.64, 1.0), self)
		return true
	return false


func _build_block(b: Vector2i, with_details: bool) -> void:
	var old: Dictionary = _blocks.get(b, {})
	for key in ["mesh", "body", "det"]:
		var n: Node = old.get(key)
		if n != null and is_instance_valid(n):
			n.queue_free()
	var i0 := b.x * BLOCK
	var j0 := b.y * BLOCK
	var r := _march_range(_dens, i0, mini(i0 + BLOCK, NX), j0, mini(j0 + BLOCK, NY), true, true, true)
	var entry := {"segs": r["segs"]}
	entry["mesh"] = _add_mesh(r, "Mass_%d_%d" % [b.x, b.y], 0, Color.WHITE, _mass_root)
	entry["body"] = _add_collision(r["col"], b)
	_blocks[b] = entry
	if with_details:
		_build_block_details(b)


## Marching squares na zakresie komorek [i0, i1) x [j0, j1).
## mesh: wielokaty (z przesunieciem krawedzi), col: surowe odcinki konturu, segs: odcinki do detali.
func _march_range(field: PackedFloat32Array, i0: int, i1: int, j0: int, j1: int, want_mesh: bool, want_col: bool, want_segs: bool) -> Dictionary:
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	var col_segs := PackedVector2Array()
	var segs: Array = []
	var use_mat := field == _dens

	for i in range(i0, i1):
		for j in range(j0, j1):
			var v := [field[_idx(i, j)], field[_idx(i + 1, j)], field[_idx(i + 1, j + 1)], field[_idx(i, j + 1)]]
			var c := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var solid := [v[0] > 0.0, v[1] > 0.0, v[2] > 0.0, v[3] > 0.0]
			var n_solid := int(solid[0]) + int(solid[1]) + int(solid[2]) + int(solid[3])
			if n_solid == 0:
				continue
			var pp := PackedVector2Array()
			var pd := PackedFloat32Array()
			var pm := PackedInt32Array()
			if n_solid == 4:
				if not want_mesh:
					continue
				for k in range(4):
					pp.append(_cpos(c[k].x, c[k].y))
					pd.append(_depth(v[k]))
					pm.append(_mat_id(c[k], use_mat))
			else:
				var crossings: Array = [] # [raw, visual, leaving_solid]
				for k in range(4):
					var k2 := (k + 1) % 4
					if solid[k]:
						pp.append(_cpos(c[k].x, c[k].y))
						pd.append(_depth(v[k]))
						pm.append(_mat_id(c[k], use_mat))
					if solid[k] != solid[k2]:
						var raw := _crossing(field, c[k].x, c[k].y, c[k2].x, c[k2].y)
						var vis := _displace(raw)
						pp.append(vis)
						pd.append(0.0)
						pm.append(_mat_id(c[k] if solid[k] else c[k2], use_mat))
						crossings.append([raw, vis, solid[k]])
				var nc := crossings.size()
				for m in range(nc):
					if crossings[m][2]:
						var nx: Array = crossings[(m + 1) % nc]
						var raw_p: Vector2 = crossings[m][0]
						var raw_q: Vector2 = nx[0]
						if raw_p.distance_squared_to(raw_q) > 0.01:
							if want_col:
								col_segs.append(raw_p)
								col_segs.append(raw_q)
							if want_segs:
								var vp: Vector2 = crossings[m][1]
								var vq: Vector2 = nx[1]
								var dir := vq - vp
								if dir.length_squared() > 0.01:
									var seg_mat := _dominant_mat(c, use_mat)
									segs.append([vp, vq, Vector2(dir.y, -dir.x).normalized(), seg_mat])
			if pp.size() < 3 or not want_mesh:
				continue
			var base := verts.size()
			var cen := Vector2.ZERO
			var cd := 0.0
			for k in range(pp.size()):
				cen += pp[k]
				cd += pd[k]
			cen /= float(pp.size())
			cd /= float(pp.size())
			verts.append(cen)
			var cf := 0.0
			var cq := 0.0
			var ca := 0.0
			for k in range(pp.size()):
				var mk := pm[k]
				cf += 1.0 if mk == WorldGen.MAT_FELT else 0.0
				cq += 1.0 if mk == WorldGen.MAT_QUARTZ else 0.0
				ca += _soft_kind(mk)
			var inv_n := 1.0 / float(pp.size())
			cols.append(Color(cd, cf * inv_n, cq * inv_n, ca * inv_n))
			for k in range(pp.size()):
				verts.append(pp[k])
				var mk2 := pm[k]
				cols.append(Color(pd[k], 1.0 if mk2 == WorldGen.MAT_FELT else 0.0, 1.0 if mk2 == WorldGen.MAT_QUARTZ else 0.0, _soft_kind(mk2)))
			for k in range(pp.size()):
				idxs.append(base)
				idxs.append(base + 1 + k)
				idxs.append(base + 1 + (k + 1) % pp.size())
	return {"verts": verts, "cols": cols, "idxs": idxs, "col": col_segs, "segs": segs}


## Material probki: id z WorldGen.MAT_*. W siatce idzie jako:
##   COLOR.g = filc, COLOR.b = kwarc, COLOR.a = rodzaj miekkiego (1.0 mech, 0.5 gestwina, 0.0 torf).
func _mat_id(c: Vector2i, use_mat: bool) -> int:
	if not use_mat:
		return WorldGen.MAT_SOFT
	return int(_mat[_idx(c.x, c.y)])


func _soft_kind(mat: int) -> float:
	if mat == WorldGen.MAT_MOSS:
		return 1.0
	if mat == WorldGen.MAT_THICKET:
		return 0.5
	return 0.0


func _dominant_mat(corners: Array, use_mat: bool) -> int:
	if not use_mat:
		return WorldGen.MAT_SOFT
	var best := WorldGen.MAT_SOFT
	for cc in corners:
		var m := int(_mat[_idx(cc.x, cc.y)])
		if m == WorldGen.MAT_QUARTZ:
			return WorldGen.MAT_QUARTZ
		if m == WorldGen.MAT_FELT:
			best = WorldGen.MAT_FELT
		elif best == WorldGen.MAT_SOFT and m != WorldGen.MAT_SOFT:
			best = m
	return best


func _add_mesh(r: Dictionary, mesh_name: String, z_off: int, mod: Color, parent: Node) -> MeshInstance2D:
	var verts: PackedVector2Array = r["verts"]
	if verts.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_COLOR] = r["cols"]
	arrays[Mesh.ARRAY_INDEX] = r["idxs"]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance2D.new()
	mi.name = mesh_name
	mi.mesh = mesh
	mi.material = terrain_material
	mi.z_index = z_off
	mi.modulate = mod
	parent.add_child(mi)
	return mi


func _add_collision(col_segs: PackedVector2Array, b: Vector2i) -> StaticBody2D:
	if col_segs.is_empty():
		return null
	var body := StaticBody2D.new()
	body.name = "Collision_%d_%d" % [b.x, b.y]
	body.collision_layer = 1
	body.collision_mask = 0
	_col_root.add_child(body)
	# kolizja: kazdy odcinek konturu to grube (7 px) wypukle czworokaty, a nie nieskonczenie cienkie
	# odcinki. Cienkie odcinki dawaly drgania o 1 px na zboczach (niesporczak "wisial" na wierzcholkach).
	var k := 0
	while k + 1 < col_segs.size():
		var p := col_segs[k]
		var q := col_segs[k + 1]
		k += 2
		var dir := q - p
		var inward := Vector2(-dir.y, dir.x).normalized() * COLLISION_THICKNESS
		var shape := ConvexPolygonShape2D.new()
		shape.points = PackedVector2Array([p, q, q + inward, p + inward])
		var cs := CollisionShape2D.new()
		cs.shape = shape
		body.add_child(cs)
	return body


# --------------------------------------------------------------------------------------
# 2. Detale krawedzi: linia po ktorej sie chodzi + listki, ryzoidy, kwarc, krople
# --------------------------------------------------------------------------------------

func _build_details_slice() -> bool:
	var total := BX * BY
	var end_idx := mini(_det_block_idx + BLOCKS_PER_ADVANCE, total)
	while _det_block_idx < end_idx:
		var bi := _det_block_idx / BY
		var bj := _det_block_idx % BY
		var b := Vector2i(bi, bj)
		if _blocks.has(b):
			_build_block_details(b)
		_det_block_idx += 1
	return _det_block_idx >= total


## Paleta detali wg materialu bloku (zachowana niezaleznie od wysokosci polozenia).
func _detail_palette(_wp: Vector2, mat: int) -> int:
	if mat == WorldGen.MAT_MOSS:
		return 0
	if mat == WorldGen.MAT_THICKET:
		return 1
	if mat == WorldGen.MAT_FELT:
		return 2
	return 3


func _build_block_details(b: Vector2i) -> void:
	var entry: Dictionary = _blocks[b]
	var old: Node = entry.get("det")
	if old != null and is_instance_valid(old):
		old.queue_free()
	var segs: Array = entry["segs"]
	if segs.is_empty():
		entry["det"] = null
		return
	var holder := Node2D.new()
	holder.name = "Details_%d_%d" % [b.x, b.y]
	_det_root.add_child(holder)
	entry["det"] = holder
	var det := TerrainDetailer.new()
	det.detail_root = holder
	var batches := {}
	var rim_v := PackedVector2Array()
	var rim_c := PackedColorArray()
	var rng := RandomNumberGenerator.new()

	for seg in segs:
		var p: Vector2 = seg[0]
		var q: Vector2 = seg[1]
		var n: Vector2 = seg[2]
		var mid := (p + q) * 0.5
		var wp := mid + position
		var bm := _detail_palette(wp, int(seg[3]))
		det.material_type = bm
		det.seed_offset = cx
		rng.seed = WorldGen.hash2(int(roundf(wp.x * 2.0)), int(roundf(wp.y * 2.0)), gen.world_seed)

		if n.y < -0.45:
			var rim := Color(TerrainDetailer.EDGE_PAL[bm]["rim"])
			rim_v.append(p + n * 0.5)
			rim_v.append(q + n * 0.5)
			rim_c.append(rim)
			rim_c.append(rim)
		if n.y < -0.3:
			if rng.randf() < 0.5:
				det._spawn_top_detail(batches, mid, n, rng)
		elif n.y > 0.4:
			if rng.randf() < 0.42:
				det._spawn_ceiling_detail(batches, mid, n, rng)
		else:
			if rng.randf() < 0.33:
				det._spawn_wall_detail(batches, mid, n, rng)

	var keys := batches.keys()
	keys.sort_custom(func(a, bb): return batches[a]["order"] < batches[bb]["order"])
	for key in keys:
		var bt: Dictionary = batches[key]
		var poly := Polygon2D.new()
		poly.polygon = bt["pts"]
		poly.polygons = bt["polys"]
		poly.color = bt["color"]
		poly.antialiased = false
		holder.add_child(poly)

	if rim_v.size() > 0:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = rim_v
		arrays[Mesh.ARRAY_COLOR] = rim_c
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
		var mi := MeshInstance2D.new()
		mi.name = "Rim"
		mi.mesh = mesh
		holder.add_child(mi)


# --------------------------------------------------------------------------------------
# Edycja terenu (pedzel): kopanie i lepienie
# --------------------------------------------------------------------------------------

## Zmienia gestosc w kole (wspolrzedne swiata). amount < 0 kopie, > 0 lepi.
## Kopanie omija probki twardsze niz max_mat. Lepienie zapisuje miekki material.
## Zwraca liczbe probek (komorek 8x8 px), ktore zmienily stan: + wykopane, - zalepione.
## Probki na brzegu chunka sa wspolne z sasiadem — swiat wola to dla obu chunkow, a ta sama
## formula daje te same wartosci, wiec szwu nie ma.
func apply_brush(world_center: Vector2, radius: float, amount: float, max_mat: int, exclude: Rect2 = Rect2(), stats: Variant = null, pile_mat: int = WorldGen.MAT_SOFT, budget: float = INF, dry_run: bool = false) -> int:
	if stage < 2:
		return 0
	var lc := world_center - position
	var i_from := maxi(0, int(floorf((lc.x - radius) / CELL)))
	var i_to := mini(NX, int(ceilf((lc.x + radius) / CELL)))
	var j_from := maxi(1, int(floorf((lc.y - radius) / CELL)))
	var j_to := mini(NY - 1, int(ceilf((lc.y + radius) / CELL)))
	var st: Dictionary = stats if stats is Dictionary else {}
	if not st.has("mass"):
		st["mass"] = 0.0
		st["mats"] = {}
	if not st.has("blocked"):
		st["blocked"] = {}
	var has_cells := st.has("cells")
	var cells_arr: Array = st["cells"] if has_cells else []
	var blocked: Dictionary = st["blocked"]
	var flipped := 0
	for i in range(i_from, i_to + 1):
		for j in range(j_from, j_to + 1):
			var lp := _cpos(i, j)
			var dist := lp.distance_to(lc)
			if dist > radius:
				continue
			var wpos := lp + position
			if amount > 0.0 and exclude.has_area() and exclude.has_point(wpos):
				if has_cells:
					cells_arr.append([wpos, 1])
				continue
			var w := 1.0 - dist / radius
			w = w * w * (3.0 - 2.0 * w)
			var id := _idx(i, j)
			var old := _dens[id]
			var left: float = budget - float(st["mass"])
			if left <= 0.0:
				break
			var nv := old
			var mat := _mat[id]
			if amount < 0.0:
				if old <= 0.0 and old < -EDIT_CLAMP + 1.0:
					continue
				if not WorldGen.can_dig(mat, max_mat):
					if old > 0.0:
						blocked[mat] = int(blocked.get(mat, 0)) + 1
						if has_cells:
							cells_arr.append([wpos, 1])
					continue
				# kopanie konczy sie tuz pod zerem i zaczyna od MASS_UNIT, zeby gleboki teren od razu dawal mase
				var dbase := minf(old, MASS_UNIT) if old > 0.0 else old
				nv = maxf(dbase + amount * w, minf(old, -MASS_UNIT * 0.5))
				if nv >= old:
					continue
				# masa = ubytek dodatniej czesci gestosci (do MASS_UNIT na probke)
				var got := (clampf(old, 0.0, MASS_UNIT) - clampf(nv, 0.0, MASS_UNIT)) / MASS_UNIT
				if got > left:
					nv = clampf(old, 0.0, MASS_UNIT) - left * MASS_UNIT
					got = left
				if got > 0.0:
					st["mass"] = float(st["mass"]) + got
					var mats: Dictionary = st["mats"]
					mats[mat] = float(mats.get(mat, 0.0)) + got
					if has_cells:
						cells_arr.append([wpos, 0])
				if old > 0.0 and nv <= 0.0:
					flipped += 1
			else:
				if old >= MASS_UNIT - 0.05:
					if has_cells:
						cells_arr.append([wpos, 2])
				# lepienie dociaga probke najwyzej do MASS_UNIT: material nie idzie w to, co juz jest pelne
				var base := maxf(old, -MASS_UNIT * 0.5) if old < 0.0 else old
				nv = minf(base + amount * w, maxf(old, MASS_UNIT))
				var cost := (clampf(nv, 0.0, MASS_UNIT) - clampf(old, 0.0, MASS_UNIT)) / MASS_UNIT
				if cost > left:
					nv = clampf(old, 0.0, MASS_UNIT) + left * MASS_UNIT
					cost = left
				if nv <= old:
					continue
				st["mass"] = float(st["mass"]) + cost
				st["changed"] = int(st.get("changed", 0)) + 1
				if has_cells:
					cells_arr.append([wpos, 0])
				if old <= 0.0:
					if not dry_run:
						_mat[id] = pile_mat
					if nv > 0.0:
						flipped -= 1
			if dry_run:
				continue
			_dens[id] = nv
			_mark_dirty(i, j)
			edits[id] = _dens[id]
			if amount > 0.0:
				tamped.erase(id)
			elif _dens[id] <= 0.0:
				tamped[id] = TAMPED_BIT
	return flipped


func _mark_dirty(i: int, j: int) -> void:
	# probka (i, j) nalezy do komorek i-1..i oraz j-1..j
	for bi in [int(floor(float(i - 1) / BLOCK)), int(floor(float(i) / BLOCK))]:
		for bj in [int(floor(float(j - 1) / BLOCK)), int(floor(float(j) / BLOCK))]:
			if bi >= 0 and bi < BX and bj >= 0 and bj < BY:
				_dirty[Vector2i(bi, bj)] = true


## Czy w kole lepienia jest choc jedna probka poza exclude, ktora nie jest jeszcze pelna.
func has_pile_room(world_center: Vector2, radius: float, exclude: Rect2 = Rect2()) -> bool:
	if stage < 2:
		return false
	var lc := world_center - position
	var i_from := maxi(0, int(floorf((lc.x - radius) / CELL)))
	var i_to := mini(NX, int(ceilf((lc.x + radius) / CELL)))
	var j_from := maxi(1, int(floorf((lc.y - radius) / CELL)))
	var j_to := mini(NY - 1, int(ceilf((lc.y + radius) / CELL)))
	for i in range(i_from, i_to + 1):
		for j in range(j_from, j_to + 1):
			if _cpos(i, j).distance_to(lc) > radius:
				continue
			if exclude.has_area() and exclude.has_point(_cpos(i, j) + position):
				continue
			if _dens[_idx(i, j)] < MASS_UNIT - 0.05:
				return true
	return false


## Przebudowuje tylko bloki zmienione pedzlem. Zwraca liczbe przebudowanych blokow.
func rebuild_dirty() -> int:
	var n := _dirty.size()
	for b in _dirty.keys():
		_build_block(b, true)
	_dirty.clear()
	return n


func density_local(lp: Vector2) -> float:
	var i := clampi(int(roundf(lp.x / CELL)), 0, NX)
	var j := clampi(int(roundf(lp.y / CELL)), 0, NY)
	return _dens[_idx(i, j)]


## Gestosc interpolowana miedzy 4 rogami komorki (kontur 0 = krawedz terenu, jak w siatce).
func density_bilinear(lp: Vector2) -> float:
	var fx := clampf(lp.x / CELL, 0.0, float(NX) - 0.001)
	var fy := clampf(lp.y / CELL, 0.0, float(NY) - 0.001)
	var i := int(fx)
	var j := int(fy)
	var tx := fx - float(i)
	var ty := fy - float(j)
	var a := lerpf(_dens[_idx(i, j)], _dens[_idx(i + 1, j)], tx)
	var b := lerpf(_dens[_idx(i, j + 1)], _dens[_idx(i + 1, j + 1)], tx)
	return lerpf(a, b, ty)


## Ubita sciezka pod punktem (najblizsza probka).
func is_tamped_local(lp: Vector2) -> bool:
	var i := clampi(int(roundf(lp.x / CELL)), 0, NX)
	var j := clampi(int(roundf(lp.y / CELL)), 0, NY)
	return int(tamped.get(_idx(i, j), 0)) == TAMPED_BIT


## Wizyta gracza w probce: 3 wizyty w roznych dniach ubijaja sciezke.
func visit_local(lp: Vector2, day: int, needed: int) -> void:
	var i := clampi(int(roundf(lp.x / CELL)), 0, NX)
	var j := clampi(int(roundf(lp.y / CELL)), 0, NY)
	var id := _idx(i, j)
	if _dens[id] > 0.0:
		return
	var cur := int(tamped.get(id, 0))
	if cur == TAMPED_BIT:
		return
	var last_day := cur >> 4
	var n := cur & 15
	if n > 0 and last_day == day:
		return
	n += 1
	tamped[id] = TAMPED_BIT if n >= needed else ((day << 4) | n)


## Zapis gry (AG-06): edycje gestosci, materialy edytowanych probek, ubite sciezki.
func serialize_edits() -> Dictionary:
	var e := {}
	for id in edits:
		e[str(id)] = [snappedf(float(edits[id]), 0.01), int(_mat[id])]
	var t := {}
	for id in tamped:
		t[str(id)] = int(tamped[id])
	return {"e": e, "t": t}


## Odtworzenie edycji przed zbudowaniem siatki (stage 0) albo po (przebudowa calego chunka).
func deserialize_edits(d: Dictionary) -> void:
	_pending_edits = d
	if stage >= 1:
		_apply_pending_edits()
		if stage >= 2:
			for bx in BX:
				for by in BY:
					_dirty[Vector2i(bx, by)] = true
			rebuild_dirty()


func _apply_pending_edits() -> void:
	if _pending_edits.is_empty():
		return
	var e: Dictionary = _pending_edits.get("e", {})
	for k in e:
		var id := int(k)
		var pair: Array = e[k]
		if id >= 0 and id < _dens.size():
			_dens[id] = float(pair[0])
			_mat[id] = int(pair[1])
			edits[id] = _dens[id]
	tamped.clear()
	var t: Dictionary = _pending_edits.get("t", {})
	for k in t:
		tamped[int(k)] = int(t[k])
	_pending_edits = {}


func material_local(lp: Vector2) -> int:
	var i := clampi(int(roundf(lp.x / CELL)), 0, NX)
	var j := clampi(int(roundf(lp.y / CELL)), 0, NY)
	return _mat[_idx(i, j)]


# --------------------------------------------------------------------------------------
# 3. Woda, schronienia, zarodniki, zasoby
# --------------------------------------------------------------------------------------

func _add_entity(scene_path: String, pos: Vector2) -> Node2D:
	var n := (load(scene_path) as PackedScene).instantiate() as Node2D
	n.position = pos
	_entities.add_child(n)
	return n


## Pilnuje, aby wylot zrodla trafil w komorke powietrza (suma 4 rogow <= 0.0).
func _ensure_air_outlet(local_pos: Vector2) -> Vector2:
	var p := local_pos
	for _k in 3:
		var i := clampi(floori(p.x / CELL), 0, NX - 1)
		var j := clampi(floori(p.y / CELL), 1, NY - 1)
		var sum := _dens[_idx(i, j)] + _dens[_idx(i + 1, j)] + _dens[_idx(i, j + 1)] + _dens[_idx(i + 1, j + 1)]
		if sum <= 0.0:
			break
		p.y -= CELL
	return p


## Kamien rosy: niezniszczalny ziarno kwarcu na dnie jaskini, z ktorego bez konca saczy sie woda
## (kondensat). Rzadki i gleboko (Tuning.world.spring_chance / spring_min_y). Wbijany w probki przed siatka.
func _place_spring() -> void:
	var W: WorldTuning = Tuning.world
	var r := RandomNumberGenerator.new()
	r.seed = WorldGen.hash2(cx, gen.world_seed, 4517)
	if r.randf() > W.spring_chance:
		return
	for _a in 24:
		var lx := r.randf_range(40.0, CHUNK_W - 40.0)
		var ly := r.randf_range(maxf(W.spring_min_y, 60.0), float(NY) * CELL - 40.0)
		if density_bilinear(Vector2(lx, ly)) > -3.0 or density_bilinear(Vector2(lx, ly - 18.0)) > -3.0:
			continue
		# dno pod punktem
		var fy := ly
		while fy < ly + 40.0 and density_bilinear(Vector2(lx, fy)) <= 0.0:
			fy += 2.0
		if fy >= ly + 40.0:
			continue
		var center := Vector2(lx, fy + 1.0)
		var rad := 9.0
		for i in range(NX + 1):
			for j in range(NY + 1):
				var dist := _cpos(i, j).distance_to(center)
				if dist > rad + 10.0:
					continue
				var d := (rad - dist) * 2.0
				var id := _idx(i, j)
				if d > _dens[id]:
					_dens[id] = d
				if dist <= rad + 3.0 and _dens[id] > -6.0:
					_mat[id] = WorldGen.MAT_QUARTZ
		springs["q%d" % cx] = position + _ensure_air_outlet(center + Vector2(0.0, -rad - 4.0))
		return


## Zrodlo na powierzchni: mniejsze ziarno kwarcu na zboczu, z ktorego woda wyplywa i splywa w dol.
func _place_surface_spring() -> void:
	var W: WorldTuning = Tuning.world
	var r := RandomNumberGenerator.new()
	r.seed = WorldGen.hash2(cx, gen.world_seed, 8821)
	if r.randf() > W.surface_spring_chance:
		return
	for _a in 16:
		var lx := r.randf_range(36.0, CHUNK_W - 36.0)
		var wx := position.x + lx
		if gen.spawn_overhang_pos != Vector2.INF and absf(wx - gen.spawn_overhang_pos.x) < 75.0:
			continue
		var near_passage := false
		for p in gen.passages_in_chunk(cx):
			if absf(wx - float(p["x_top"])) < 36.0:
				near_passage = true
				break
		if near_passage:
			continue
		var fy := gen.floor_below(wx, gen.surface(wx) - 24.0)
		if fy <= 20.0 or fy > WorldGen.THICKET_END_Y:
			continue
		var center := Vector2(lx, fy + 2.0)
		var rad := 7.0
		for i in range(NX + 1):
			for j in range(NY + 1):
				var dist := _cpos(i, j).distance_to(center)
				if dist > rad + 8.0:
					continue
				var d := (rad - dist) * 2.0
				var id := _idx(i, j)
				if d > _dens[id]:
					_dens[id] = d
				if dist <= rad + 2.5 and _dens[id] > -6.0:
					_mat[id] = WorldGen.MAT_QUARTZ
		var key := "qs%d" % cx
		var side := 1.0 if gen.surface(wx + 16.0) > gen.surface(wx - 16.0) else -1.0
		var ox := center.x + side * (rad + 4.0)
		var outlet_local := center + Vector2(0.0, -rad - 4.0)
		var sy := center.y - rad - 8.0
		while sy < center.y + 40.0 and density_bilinear(Vector2(ox, sy)) <= 0.0:
			sy += 2.0
		if sy < center.y + 40.0:
			var cand := Vector2(ox, sy - 4.0)
			if density_bilinear(cand) < 0.0:
				outlet_local = cand
		surface_springs[key] = position + _ensure_air_outlet(outlet_local)
		surface_spring_stones[key] = position + center
		surface_spring_sides[key] = side
		return


func _register_springs() -> void:
	if not WaterSim.is_attached():
		return
	for k in springs:
		WaterSim.add_spring(k, springs[k], Tuning.world.spring_rate, Tuning.world.spring_head, true)
	for k in surface_springs:
		WaterSim.add_spring(k, surface_springs[k], Tuning.world.surface_spring_rate, Tuning.world.surface_spring_head, true)


func _seed_water(key: String, world_poly: PackedVector2Array) -> void:
	water_seeds[key] = world_poly
	if WaterSim.is_attached():
		WaterSim.seed_water(key, world_poly)


func _build_entities() -> void:
	# siatka wody mogla byc probkowana z generatora, zanim chunk mial luki i edycje
	if WaterSim.is_attached():
		WaterSim.on_terrain_changed(Rect2(position, Vector2(CHUNK_W, NY * CELL)))
	_register_springs()
	for k in springs:
		var stone := SpringStone.new()
		stone.name = "SpringStone"
		stone.position = (springs[k] as Vector2) - position
		add_child(stone)
	for k in surface_springs:
		var sstone := SpringStone.new()
		sstone.name = "SurfaceSpringStone"
		var outlet: Vector2 = surface_springs[k]
		sstone.position = outlet - position
		sstone.stone_r = 7.0
		if surface_spring_stones.has(k):
			sstone.stone_offset = (surface_spring_stones[k] as Vector2) - outlet
		if surface_spring_sides.has(k):
			sstone.flow_side = float(surface_spring_sides[k])
		add_child(sstone)
	_entities = Node2D.new()
	_entities.name = "Entities"
	add_child(_entities)
	var x0 := position.x

	# strefy ekspozycji (jak w starym poziomie): Korona odslonieta, Gestwina czesciowo, Podloze schronione
	var bands := [[0.0, WorldGen.CANOPY_Y, 2], [WorldGen.CANOPY_Y, WorldGen.SUBSTRATE_Y, 1], [WorldGen.SUBSTRATE_Y, 760.0, 0]]
	for b in bands:
		var z := _add_entity(EXPOSURE_SCENE, Vector2(CHUNK_W * 0.5, (float(b[0]) + float(b[1])) * 0.5)) as ExposureZone
		z.exposure = int(b[2])
		z.zone_size = Vector2(CHUNK_W + 12.0, float(b[1]) - float(b[0]))

	# baseny wody w jaskiniach
	var pools := 0
	for _a in range(9):
		if pools >= 2:
			break
		var x := x0 + _rng.randf_range(10.0, CHUNK_W - 10.0)
		var y0 := _rng.randf_range(420.0, 715.0)
		var poly := _find_pool(x, y0, 110.0, 26.0)
		if poly.size() >= 4:
			_seed_water("p%d_%d" % [cx, pools], poly)
			pools += 1

	# kieszenie wodne / krople rosy na powierzchni (1-2 na chunk)
	var first_water_local := Vector2.INF
	var surface_pools_target := _rng.randi_range(1, 2)
	var surface_pools := 0
	for _a in range(8):
		if surface_pools >= surface_pools_target:
			break
		var sx := x0 + _rng.randf_range(24.0, CHUNK_W - 24.0)
		var near_passage := false
		for p in gen.passages_in_chunk(cx):
			if absf(sx - float(p["x_top"])) < 28.0:
				near_passage = true
				break
		if near_passage:
			continue
		var sy0 := gen.surface(sx) - 30.0
		var fy := gen.floor_below(sx, sy0)
		if fy <= 0.0:
			continue
		var poly := _find_pool(sx, sy0, 34.0, 14.0)
		if poly.size() >= 4:
			_seed_water("s%d_%d" % [cx, surface_pools], poly)
			if first_water_local == Vector2.INF:
				first_water_local = Vector2(sx - x0, fy - 6.0)
		else:
			var hw := _rng.randf_range(13.0, 21.0)
			var hh := _rng.randf_range(14.0, 20.0)
			_seed_water("s%d_%d" % [cx, surface_pools], PackedVector2Array([
				Vector2(sx - hw, fy - hh), Vector2(sx + hw, fy - hh), Vector2(sx + hw, fy + 4.0), Vector2(sx - hw, fy + 4.0)]))
			if first_water_local == Vector2.INF:
				first_water_local = Vector2(sx - x0, fy - 3.0)
		surface_pools += 1

	# guaranteed vertical capillary water shafts carved by WorldGen
	for p in gen.passages_in_chunk(cx):
		var p_x_top: float = float(p["x_top"])
		if str(p["type"]) == "shaft":
			var pts: PackedVector2Array = p["pts"]
			if pts.size() >= 2:
				var half_w := float(p["radius"]) + 5.5
				var y_top := gen.surface(p_x_top) - 4.0
				var y_bot := pts[pts.size() - 1].y + 8.0
				var anchor := Vector2(p_x_top, y_top)
				var rel := PackedVector2Array()
				# Left wall top -> bottom
				for k in range(pts.size()):
					var pt := pts[k]
					var py := y_top if k == 0 else (y_bot if k == pts.size() - 1 else pt.y)
					rel.append(Vector2(pt.x - half_w, py) - anchor)
				# Bottom cap center
				var last_pt := pts[pts.size() - 1]
				rel.append(Vector2(last_pt.x, y_bot + 3.0) - anchor)
				# Right wall bottom -> top
				for k in range(pts.size() - 1, -1, -1):
					var pt := pts[k]
					var py := y_top if k == 0 else (y_bot if k == pts.size() - 1 else pt.y)
					rel.append(Vector2(pt.x + half_w, py) - anchor)
				# Arched meniscus top center
				rel.append(Vector2(pts[0].x, y_top - 3.0) - anchor)
				var wpoly := PackedVector2Array()
				for q in rel:
					wpoly.append(q + anchor)
				_seed_water("v%d_%d" % [cx, int(roundf(p_x_top))], wpoly)
				if first_water_local == Vector2.INF:
					first_water_local = Vector2(p_x_top - x0, y_top + 12.0)

	# marker, do ktorego wiatr moze zdmuchnac niesporczaka (w kieszeni wodnej jesli istnieje)
	var wx := x0 + CHUNK_W * 0.5
	var wind_pos := first_water_local if first_water_local != Vector2.INF else Vector2(CHUNK_W * 0.5, gen.surface(wx) - 22.0)
	_add_entity(WIND_SCENE, wind_pos)

	# miekka bariera w waskim gardle jaskini
	if _rng.randf() < 0.4:
		for _a in range(12):
			var kx := x0 + _rng.randf_range(16.0, CHUNK_W - 16.0)
			var ks := gen.surface(kx)
			var ky0 := _rng.randf_range(ks + 30.0, 680.0)
			var kfy := gen.floor_below(kx, ky0)
			if kfy <= ks + 30.0:
				continue
			var kcy := gen.ceiling_above(kx, kfy - 4.0, 46.0)
			if kcy > 0.0 and kfy - kcy >= 24.0 and kfy - kcy <= 44.0:
				_add_entity(BARRIER_SCENE, Vector2(kx - x0, kfy))
				break

	# norka: miejsce pod nawisem / w jaskini, gdzie jest dach nad glowa
	if _rng.randf() < 0.7:
		for _a in range(14):
			var x := x0 + _rng.randf_range(14.0, CHUNK_W - 14.0)
			var s := gen.surface(x)
			var y0 := _rng.randf_range(s - 40.0, minf(s + 230.0, 700.0))
			var fy := gen.floor_below(x, y0)
			if fy < 0.0:
				continue
			var cy := gen.ceiling_above(x, fy - 6.0, 80.0)
			if cy < 0.0 or fy - cy < 26.0:
				continue
			if gen.is_solid(x - 14.0, fy - 8.0) or gen.is_solid(x + 14.0, fy - 8.0):
				continue
			var sp := _add_entity(SHELTER_SCENE, Vector2(x - x0, fy - 2.0)) as ShelterSpot
			sp.shelter_label = "Burrow"
			var ez := _add_entity(EXPOSURE_SCENE, Vector2(x - x0, fy - 22.0)) as ExposureZone
			ez.exposure = 0
			ez.zone_size = Vector2(96.0, 52.0)
			break

	# swiecace zarodniki grzybni na sufitach i podlodze jaskin
	var spores := 0
	for _a in range(16):
		if spores >= 3:
			break
		var x := x0 + _rng.randf_range(8.0, CHUNK_W - 8.0)
		var s := gen.surface(x)
		var y0 := _rng.randf_range(s + 20.0, 700.0)
		var fy := gen.floor_below(x, y0)
		if fy < 0.0:
			continue
		var cy := gen.ceiling_above(x, fy - 4.0, 90.0)
		if cy < 0.0:
			continue
		var on_floor := _rng.randf() >= 0.5
		var sp := _add_entity(SPORE_SCENE, Vector2(x - x0, fy - 3.0 if on_floor else cy + 6.0)) as GlowSpore
		sp.is_amber = _rng.randf() < 0.5
		spores += 1
		# glebiej grzybnia owocuje: zarodnik do zebrania obok
		if on_floor and fy > WorldGen.THICKET_END_Y - 40.0 and _rng.randf() < 0.75:
			var sx := clampf(x + (10.0 if _rng.randf() < 0.5 else -10.0), x0 + 8.0, x0 + CHUNK_W - 8.0)
			var sfy := gen.floor_below(sx, fy - 12.0)
			if sfy > 0.0 and absf(sfy - fy) < 10.0:
				var spore_node := _add_entity(RESOURCE_SCENE, Vector2(sx - x0, sfy - 8.0)) as ResourceNode
				spore_node.resource_type = ResourceNode.ResourceType.SPORE

	# Podloze: krzemionkowe okrzemki na dnie jaskin (budulec Krzemionkowych Sztyletow)
	var diatoms := 0
	var diatom_target := _rng.randi_range(1, 2)
	for _a in range(18):
		if diatoms >= diatom_target:
			break
		var x := x0 + _rng.randf_range(10.0, CHUNK_W - 10.0)
		var y0 := _rng.randf_range(WorldGen.THICKET_END_Y, 715.0)
		if gen.is_solid(x, y0):
			continue
		var fy := gen.floor_below(x, y0)
		if fy < WorldGen.THICKET_END_Y or fy > WorldGen.WORLD_H - 14.0:
			continue
		var cy := gen.ceiling_above(x, fy - 4.0, 60.0)
		if cy > 0.0 and fy - cy < 18.0:
			continue
		var d_node := _add_entity(RESOURCE_SCENE, Vector2(x - x0, fy - 8.0)) as ResourceNode
		d_node.resource_type = ResourceNode.ResourceType.DIATOM
		diatoms += 1

	# rzadka cysta krzemionkowa: widoczny lup, ktory otworza dopiero twarde sztylety
	if _rng.randf() < 0.3:
		for _a in range(14):
			var x := x0 + _rng.randf_range(16.0, CHUNK_W - 16.0)
			var y0 := _rng.randf_range(WorldGen.CANOPY_Y + 60.0, 700.0)
			if gen.is_solid(x, y0):
				continue
			var fy := gen.floor_below(x, y0)
			if fy < WorldGen.CANOPY_Y + 60.0 or fy > WorldGen.WORLD_H - 14.0:
				continue
			var cy := gen.ceiling_above(x, fy - 4.0, 60.0)
			if cy > 0.0 and fy - cy < 22.0:
				continue
			var cyst := SilicaCyst.new()
			cyst.position = Vector2(x - x0, fy - 1.0)
			_entities.add_child(cyst)
			break

	# resources: 1-2 surface POLLEN
	var pollen_target := _rng.randi_range(1, 2)
	var pollen_xs: Array[float] = []
	for _a in range(10):
		if pollen_xs.size() >= pollen_target:
			break
		var x := x0 + _rng.randf_range(12.0, CHUNK_W - 12.0)
		var too_close := false
		for px_prev in pollen_xs:
			if absf(x - px_prev) < 24.0:
				too_close = true
				break
		if too_close:
			continue
		var fy := gen.floor_below(x, gen.surface(x) - 30.0)
		if fy > 0.0:
			var p_node := _add_entity(RESOURCE_SCENE, Vector2(x - x0, fy - 8.0)) as ResourceNode
			p_node.resource_type = ResourceNode.ResourceType.POLLEN
			pollen_xs.append(x)

	# resources: 2-3 guaranteed underground / water-side ALGAE
	var algae_target := _rng.randi_range(2, 3)
	var algae_xs: Array[float] = []
	var algae_candidates: Array[Vector2] = []
	for p in gen.passages_in_chunk(cx):
		var pts: PackedVector2Array = p["pts"]
		if pts.size() >= 2:
			var last_pt := pts[pts.size() - 1]
			algae_candidates.append(Vector2(clampf(last_pt.x - 14.0, x0 + 8.0, x0 + CHUNK_W - 8.0), last_pt.y - 6.0))
			algae_candidates.append(Vector2(clampf(last_pt.x + 14.0, x0 + 8.0, x0 + CHUNK_W - 8.0), last_pt.y - 6.0))
			var mid_pt := pts[pts.size() / 2]
			algae_candidates.append(Vector2(clampf(mid_pt.x, x0 + 8.0, x0 + CHUNK_W - 8.0), mid_pt.y - 4.0))
	for k in range(4):
		var u := (float(k) + _rng.randf_range(0.15, 0.85)) / 4.0
		var ax := x0 + lerpf(16.0, CHUNK_W - 16.0, u)
		algae_candidates.append(Vector2(ax, gen.upper_corridor_y(ax)))
		algae_candidates.append(Vector2(ax, gen.lower_corridor_y(ax)))
	for _a in range(24):
		var ax := x0 + _rng.randf_range(12.0, CHUNK_W - 12.0)
		var ay := gen.upper_corridor_y(ax) if _rng.randf() < 0.5 else gen.lower_corridor_y(ax)
		algae_candidates.append(Vector2(ax, ay))

	for cand in algae_candidates:
		if algae_xs.size() >= algae_target:
			break
		var ax := cand.x
		if ax < x0 + 8.0 or ax > x0 + CHUNK_W - 8.0:
			continue
		var too_close := false
		for ax_prev in algae_xs:
			if absf(ax - ax_prev) < 28.0:
				too_close = true
				break
		if too_close:
			continue
		var y0 := cand.y
		if gen.is_solid(ax, y0):
			if not gen.is_solid(ax, y0 - 6.0):
				y0 -= 6.0
			elif not gen.is_solid(ax, y0 + 6.0):
				y0 += 6.0
			else:
				continue
		var fy := gen.floor_below(ax, y0)
		if fy > 0.0 and fy < WorldGen.WORLD_H - 12.0:
			var a_node := _add_entity(RESOURCE_SCENE, Vector2(ax - x0, fy - 8.0)) as ResourceNode
			a_node.resource_type = ResourceNode.ResourceType.ALGAE
			algae_xs.append(ax)

	# miejsce do hodowli (cykl wzrostu), rzadko
	if _rng.randf() < 0.2:
		var x := x0 + _rng.randf_range(20.0, CHUNK_W - 20.0)
		var fy := gen.floor_below(x, gen.surface(x) - 30.0)
		if fy > 0.0:
			_add_entity(GROW_SCENE, Vector2(x - x0, fy - 6.0))


## Basen: powierzchnia dopasowana do nizszego brzegu zaglebienia, gladki mikro-menisk.
## Zwraca [pozycja kotwicy, punkty...] w koordynatach swiata albo pusta tablice.
func _find_pool(x: float, y0: float, max_half: float, max_depth: float) -> PackedVector2Array:
	var none := PackedVector2Array()
	if gen.is_solid(x, y0):
		return none
	var fy := gen.floor_below(x, y0)
	if fy < 0.0:
		return none

	# Znajdz najwyzszy poziom wody, na ktorym oba brzegi sa zamkniete lita sciana (nizszy brzeg = prog przelewu)
	var desired_ys := fy - _rng.randf_range(8.0, max_depth)
	var min_possible_ys := fy - max_depth
	var best_ys := -1.0
	var best_xl := x
	var best_xr := x
	var y_scan := fy - 4.0
	while y_scan >= min_possible_ys:
		if gen.is_solid(x, y_scan):
			break
		var xl_t := x
		var xr_t := x
		while xl_t > x - max_half and not gen.is_solid(xl_t - 3.0, y_scan):
			xl_t -= 3.0
		while xr_t < x + max_half and not gen.is_solid(xr_t + 3.0, y_scan):
			xr_t += 3.0
		if xl_t <= x - max_half or xr_t >= x + max_half:
			break
		best_ys = y_scan
		best_xl = xl_t
		best_xr = xr_t
		y_scan -= 3.0

	if best_ys < 0.0:
		return none

	# Dopasuj poziom lustra do nizszego z dwoch brzegow (ys >= max(left_rim_y, right_rim_y) + 1.0)
	var left_rim_y := best_ys
	while left_rim_y > best_ys - 18.0 and gen.is_solid(best_xl - 3.0, left_rim_y - 2.0):
		left_rim_y -= 2.0
	var right_rim_y := best_ys
	while right_rim_y > best_ys - 18.0 and gen.is_solid(best_xr + 3.0, right_rim_y - 2.0):
		right_rim_y -= 2.0
	var lower_rim_y := maxf(left_rim_y, right_rim_y)
	var ys := maxf(desired_ys, maxf(best_ys, lower_rim_y + 1.0))
	if ys >= fy - 4.0 or gen.is_solid(x, ys):
		return none

	var xl_air := x
	var xr_air := x
	while xl_air > x - max_half and not gen.is_solid(xl_air - 3.0, ys):
		xl_air -= 3.0
	while xr_air < x + max_half and not gen.is_solid(xr_air + 3.0, ys):
		xr_air += 3.0
	if xl_air <= x - max_half or xr_air >= x + max_half:
		return none
	var air_span := xr_air - xl_air
	if air_span < (28.0 if max_half > 50.0 else 14.0):
		return none

	# Bleed 5.5 px into solid moss walls & floor (WaterZone renders at z_index=-1 behind terrain z_index=0)
	# so marching-squares + noise displacement never leaves an air gap at the shore.
	const WALL_BLEED := 5.5
	var xl := xl_air - WALL_BLEED
	var xr := xr_air + WALL_BLEED
	var span := xr - xl

	var bottoms := PackedVector2Array()
	var steps := maxi(3, int(span / 8.0))
	for k in range(steps + 1):
		var px := lerpf(xl, xr, float(k) / float(steps))
		var by := ys
		var found := false
		while by < ys + 70.0:
			by += 3.0
			if gen.is_solid(px, by):
				found = true
				break
		if not found:
			return none
		bottoms.append(Vector2(px, by + WALL_BLEED))

	var out := PackedVector2Array()
	# Gladki, symetryczny mikro-menisk (0.5 mm):
	# - male kieszenie/krople: lekko wypukly domek napiecia powierzchniowego (+2..+3.5 px w srodku)
	# - szersze baseny w jaskiniach: lekko wklesly przy hydrofilowych scianach mchu (+2.5 px na brzegach), spokojny srodek
	var tops := 8
	var is_small_pocket := max_half <= 50.0 or air_span < 50.0
	var dome_h := clampf(air_span * 0.08, 2.0, 3.5)
	for k in range(tops + 1):
		var u := float(k) / float(tops)
		var px := lerpf(xl, xr, u)
		var u_air := clampf((px - xl_air) / maxf(1.0, air_span), 0.0, 1.0)
		var py := ys
		if is_small_pocket:
			py = ys - dome_h * sin(u_air * PI)
		else:
			var edge_t := absf(u_air * 2.0 - 1.0)
			py = ys - 2.5 * edge_t * edge_t * edge_t
		out.append(Vector2(px, py))
	for k in range(bottoms.size() - 1, -1, -1):
		out.append(bottoms[k])
	if Geometry2D.triangulate_polygon(out).is_empty():
		return none
	return out


# --------------------------------------------------------------------------------------
# 4. Tlo (pedy w oddali) - ten sam generator co w starym poziomie, ale per chunk
# --------------------------------------------------------------------------------------

func _build_backdrop() -> void:
	var bd := MossBackdropGenerator.new()
	bd.name = "Backdrop"
	bd.back_parallax_path = NodePath("../__none__")
	bd.fore_parallax_path = NodePath("../__none__")
	bd.world_rect = Rect2(0.0, 0.0, CHUNK_W, 760.0)
	bd.generator_seed = int(WorldGen.hash2(cx, gen.world_seed, 4107))
	bd.deep_shoot_spacing = 70.0
	bd.near_shoot_spacing = 170.0
	add_child(bd)
	move_child(bd, 0)
