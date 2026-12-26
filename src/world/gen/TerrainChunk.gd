class_name TerrainChunk
extends Node2D
## Jeden pas swiata 256 px szerokosci (cala wysokosc 760 px) zbudowany z pola gestosci WorldGen.
## Budowany etapami (advance()), po jednym na klatke, zeby ruch po swiecie nie zacinal:
##   0 probkowanie gestosci   1 siatka (marching squares) + kolizja   2 detale krawedzi
##   3 mostki miedzy pasmami   4 woda, schronienia, zarodniki, zasoby
## Szwy miedzy chunkami nie istnieja: wspolne rogi siatki maja te same wartosci, a punkty
## przeciecia liczone sa zawsze w tej samej kolejnosci.

const CELL := 8.0
const NX := 32
const NY := 95
const CHUNK_W := 256.0
const DEPTH_PX := 17.0
const STAGES := 10
## Na tyle pionowych pasow dzieli sie przeliczenie wody nowego chunka (jeden pas na krok).
const WATER_SLICES := 16
## Tyle moze trwac jeden krok budowy; dluzsze etapy same sie przerywaja (_pause) i wracaja w nastepnym.
const SLICE_USEC := 1200
const TRUNK_ROWS := 6
const POOL_TRIES := 9
const POOLS_MAX := 2
const COLLISION_THICKNESS := 7.0
const BLOCK := 8
const BX := 4   # NX / BLOCK
const BY := 12  # ceil(NY / BLOCK)
const SAMPLE_COLS := 1
## Wokol startowej norki generator nie stawia kaluz ani zrodel (px).
const DRY_HOME := 170.0
const EDIT_CLAMP := 30.0
## Gestosc jednej probki = 1 jednostka masy pedzla (kopanie i lepienie licza tylko czesc 0..MASS_UNIT).
const MASS_UNIT := 10.0

const SHELTER_SCENE := "res://src/world/ShelterSpot.tscn"
const SPORE_SCENE := "res://src/world/GlowSpore.tscn"
const RESOURCE_SCENE := "res://src/interactables/ResourceNode.tscn"
const EXPOSURE_SCENE := "res://src/world/ExposureZone.tscn"
const WIND_SCENE := "res://src/world/WindDropPoint.tscn"
const BARRIER_SCENE := "res://src/interactables/SoftBarrier.tscn"

var gen: WorldGen
var cx: int = 0
var terrain_material: Material
## Pionowe nitki w tle (bez kolizji): ta sama tkanka, przygaszona.
var trunk_material: Material
var stage: int = 0
var _busy := false          # etap przerwany w polowie, czeka na _resume
var _slice_t0 := 0
var _trunk_row := 0
var _trunk_parts: Array[Dictionary] = []
signal _resume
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
var _path_trace: PathTrace
var _water_slice := 0
const TAMPED_BIT := -1
var _pending_edits := {}
var _disp: FastNoiseLite
var _entities: Node2D
var _rng := RandomNumberGenerator.new()
var _mesh_block_idx := 0
var _det_block_idx := 0
var _sample_col := 0
var _food_pos: Array[Vector2] = []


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


## Ten etap wlewa wode albo probkuje dla niej teren.
func touches_water() -> bool:
	return stage >= 3 and stage <= 6


func advance() -> void:
	_slice_t0 = Time.get_ticks_usec()
	if _busy:
		_resume.emit()
		return
	match stage:
		0:
			if not _sample_slice():
				return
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
			_run(_build_bridges)
		4:
			if _resample_water_slice():
				stage += 1
		5:
			_run(_build_waters)
		6:
			_run(_build_dew)
		7:
			_run(_build_shelters)
		8:
			_run(_build_glow)
		9:
			_run(_build_food)


## Etap jako korutyna: przerywa sie w _pause() i konczy w ktoryms z nastepnych advance().
## Kolejnosc losowan zostaje ta sama, wiec swiat z danego seeda sie nie zmienia.
func _run(build: Callable) -> void:
	_busy = true
	@warning_ignore("redundant_await")
	await build.call()
	_busy = false
	stage += 1


func _slice_over() -> bool:
	return Time.get_ticks_usec() - _slice_t0 >= SLICE_USEC


func _pause() -> void:
	if _slice_over():
		await _resume


func _idx(i: int, j: int) -> int:
	return i * (NY + 1) + j


# --------------------------------------------------------------------------------------
# 0. Probkowanie
# --------------------------------------------------------------------------------------

## Probkuje SAMPLE_COLS kolumn na wywolanie. Zwraca true, gdy caly chunk jest gotowy.
func _sample_slice() -> bool:
	if _sample_col == 0:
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
	var end := mini(_sample_col + SAMPLE_COLS, NX + 1)
	for i in range(_sample_col, end):
		var x := float(cx * NX + i) * CELL
		var s := gen.surface(x)
		for j in range(NY + 1):
			var y := float(j) * CELL
			var d := gen.density(x, y, s)
			_dens[_idx(i, j)] = d
			_mat[_idx(i, j)] = gen.material_at(x, y, s) if d > -12.0 else WorldGen.MAT_SOFT
			_dens_trunks[_idx(i, j)] = gen.trunk_density(x, y) if y < s + 30.0 else -99.0
	_sample_col = end
	return _sample_col > NX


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
	while _mesh_block_idx < total:
		_build_block(Vector2i(_mesh_block_idx / BY, _mesh_block_idx % BY), false)
		_mesh_block_idx += 1
		if _slice_over():
			return false
	while _trunk_row < NY:
		_trunk_parts.append(_march_range(_dens_trunks, 0, NX, _trunk_row, mini(_trunk_row + TRUNK_ROWS, NY), true, false, false))
		_trunk_row += TRUNK_ROWS
		if _slice_over():
			return false
	_add_mesh(_join_parts(_trunk_parts), "Trunks", -5, Color.WHITE, self, trunk_material)
	_trunk_parts.clear()
	return true


## Jedna siatka z kawalkow _march_range (jedno wywolanie rysowania zamiast kilkunastu).
func _join_parts(parts: Array[Dictionary]) -> Dictionary:
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	for part in parts:
		var base := verts.size()
		verts.append_array(part["verts"])
		cols.append_array(part["cols"])
		for k: int in part["idxs"]:
			idxs.append(base + k)
	return {"verts": verts, "cols": cols, "idxs": idxs}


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
		return WorldGen.MAT_MOSS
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


func _add_mesh(r: Dictionary, mesh_name: String, z_off: int, mod: Color, parent: Node, mat: Material = null) -> MeshInstance2D:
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
	mi.material = mat if mat != null else terrain_material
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
	# ksztalty wprost w ciele, bez wezla na kazdy odcinek: to bylo 11 tysiecy wezlow, ktore dlawily edytor
	var owner_id := body.create_shape_owner(body)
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
		body.shape_owner_add_shape(owner_id, shape)
	_col_root.add_child(body)
	return body


# --------------------------------------------------------------------------------------
# 2. Detale krawedzi: linia po ktorej sie chodzi + listki, ryzoidy, kwarc, krople
# --------------------------------------------------------------------------------------

func _build_details_slice() -> bool:
	var total := BX * BY
	while _det_block_idx < total:
		var b := Vector2i(_det_block_idx / BY, _det_block_idx % BY)
		if _blocks.has(b):
			_build_block_details(b)
		_det_block_idx += 1
		if _slice_over():
			return false
	return true


func _detail_kind(mat: int) -> int:
	match mat:
		WorldGen.MAT_MOSS:
			return TerrainDetailer.CROWN
		WorldGen.MAT_THICKET:
			return TerrainDetailer.THICKET
		WorldGen.MAT_FELT:
			return TerrainDetailer.FELT
		WorldGen.MAT_QUARTZ:
			return TerrainDetailer.QUARTZ
	return TerrainDetailer.SUBSTRATE


func _build_block_details(b: Vector2i) -> void:
	var entry: Dictionary = _blocks[b]
	var old: Node = entry.get("det")
	if old != null and is_instance_valid(old):
		old.queue_free()
	entry["det"] = null
	var det := TerrainDetailer.new()
	var rng := RandomNumberGenerator.new()
	for seg in entry["segs"]:
		var mid: Vector2 = (seg[0] + seg[1]) * 0.5
		var wp := mid + position
		rng.seed = WorldGen.hash2(int(roundf(wp.x * 2.0)), int(roundf(wp.y * 2.0)), gen.world_seed)
		det.decorate(_detail_kind(int(seg[3])), mid, seg[2], rng)
	if det.is_empty():
		return
	var mi := MeshInstance2D.new()
	mi.name = "Details_%d_%d" % [b.x, b.y]
	mi.mesh = det.build_mesh()
	_det_root.add_child(mi)
	entry["det"] = mi


## Mostki miedzy pasmami: peki nitek za graczem (z = -2), ciemniejsze od blon, bez kolizji.
func _build_bridges() -> void:
	var det := TerrainDetailer.new()
	var rng := RandomNumberGenerator.new()
	var bridges: Array = []
	for row in gen.net_bridge_rows():
		bridges.append_array(gen.net_bridges_in_row(position.x, position.x + CHUNK_W, row))
		await _pause()
	for br: Array in bridges:
		await _pause()
		var a: Vector2 = br[0] - position
		var b: Vector2 = br[1] - position
		rng.seed = int(br[2])
		if rng.randf() < 0.12:
			continue
		var wm: Vector2 = (br[0] + br[1]) * 0.5
		var bm := WorldGen.biome_at(wm.x, wm.y)
		det.bridge(TerrainDetailer.CROWN if bm == 0 else (TerrainDetailer.THICKET if bm == 1 else TerrainDetailer.SUBSTRATE), a, b, rng)
	if det.is_empty():
		return
	var mi := MeshInstance2D.new()
	mi.name = "Bridges"
	mi.mesh = det.build_mesh()
	mi.z_index = -2
	add_child(mi)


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
			if amount > 0.0 and gen.pile_blocked(wpos):
				continue
			var w := 1.0 - dist / radius
			w = w * w * (3.0 - 2.0 * w)
			var id := _idx(i, j)
			var old := _dens[id]
			if gen.stamps != null and gen.stamps.sealed(wpos):
				if amount < 0.0 and old > 0.0:
					blocked[WorldGen.MAT_QUARTZ] = int(blocked.get(WorldGen.MAT_QUARTZ, 0)) + 1
					if has_cells:
						cells_arr.append([wpos, 1])
				continue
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
	if amount < 0.0 and not dry_run:
		var ci0 := maxi(1, i_from - 1)
		var ci1 := mini(NX - 1, i_to + 1)
		var cj0 := maxi(1, j_from - 1)
		var cj1 := mini(NY - 1, j_to + 1)
		var sliver_r := radius + CELL * 0.5
		for i in range(ci0, ci1 + 1):
			for j in range(cj0, cj1 + 1):
				var id := _idx(i, j)
				var cur := _dens[id]
				if cur <= 0.0 or not WorldGen.can_dig(_mat[id], max_mat) \
						or (gen.stamps != null and gen.stamps.sealed(_cpos(i, j) + position)):
					continue
				var is_sliver := _cpos(i, j).distance_to(lc) <= sliver_r and cur < 0.25 * MASS_UNIT
				var is_isolated := (
					_dens[_idx(i - 1, j)] <= 0.0
					and _dens[_idx(i + 1, j)] <= 0.0
					and _dens[_idx(i, j - 1)] <= 0.0
					and _dens[_idx(i, j + 1)] <= 0.0
				)
				if is_sliver or is_isolated:
					_dens[id] = -MASS_UNIT * 0.35
					_mark_dirty(i, j)
					edits[id] = _dens[id]
					tamped[id] = TAMPED_BIT
					flipped += 1
	if not dry_run and _path_trace != null and not tamped.is_empty():
		_path_trace.touch()
	return flipped


func _mark_dirty(i: int, j: int) -> void:
	# probka (i, j) nalezy do komorek i-1..i oraz j-1..j
	for bi in [int(floor(float(i - 1) / BLOCK)), int(floor(float(i) / BLOCK))]:
		for bj in [int(floor(float(j - 1) / BLOCK)), int(floor(float(j) / BLOCK))]:
			if bi >= 0 and bi < BX and bj >= 0 and bj < BY:
				_dirty[Vector2i(bi, bj)] = true


## Otwiera probki w prostokacie (swiat): czop Zrodla po przebiciu. Trafia do edycji (zapis).
func set_air(world_rect: Rect2) -> void:
	if stage < 2:
		return
	for i in NX + 1:
		for j in range(1, NY):
			var wp := _cpos(i, j) + position
			if wp.x < world_rect.position.x or wp.x > world_rect.end.x or wp.y < world_rect.position.y or wp.y > world_rect.end.y:
				continue
			var id := _idx(i, j)
			_dens[id] = Stamps.AIR_D
			_mat[id] = WorldGen.MAT_SOFT
			edits[id] = _dens[id]
			tamped.erase(id)
			_mark_dirty(i, j)
	rebuild_dirty()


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
			if gen.pile_blocked(_cpos(i, j) + position):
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


func has_ground_below(i: int, j: int, reach: int) -> bool:
	for d in range(1, reach + 1):
		if j + d <= NY and _dens[_idx(i, j + d)] > 0.0:
			return true
	return false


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
	if n >= needed and _path_trace != null:
		_path_trace.touch()


## Zapis gry (AG-06): edycje gestosci, materialy edytowanych probek, ubite sciezki.
func serialize_edits() -> Dictionary:
	# wczytane, ale jeszcze nie nalozone edycje (chunk w budowie) nie moga zginac w nastepnym zapisie
	if not _pending_edits.is_empty():
		return _pending_edits.duplicate(true)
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


## Edycje gospodarza zamiast moich: probki, ktorych on nie ruszal, wracaja do generatora.
func replace_edits(d: Dictionary) -> void:
	if stage >= 1:
		var theirs: Dictionary = d.get("e", {})
		for id: int in edits:
			if theirs.has(str(id)):
				continue
			var j := id % (NY + 1)
			var x := float(cx * NX + id / (NY + 1)) * CELL
			var y := float(j) * CELL
			var s := gen.surface(x)
			_dens[id] = gen.density(x, y, s)
			_mat[id] = gen.material_at(x, y, s) if _dens[id] > -12.0 else WorldGen.MAT_SOFT
		edits.clear()
	deserialize_edits(d)


## Skrot ksztaltu edycji, niezalezny od kolejnosci i od zaokraglen: porownuja go komputery w sieci.
func edits_hash() -> int:
	var sum := edits.size()
	for id: int in edits:
		if float(edits[id]) > 0.0:
			sum += hash(id)
	return sum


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


## Podloze pod punktem na gotowej siatce chunka: Vector3(x, y, kat zbocza) albo INF, gdy brak.
func _ground_at(lx: float, ly: float, reach: float = 90.0) -> Vector3:
	if lx < 6.0 or lx > CHUNK_W - 6.0 or density_bilinear(Vector2(lx, ly)) > 0.0:
		return Vector3.INF
	var y := ly
	var end := minf(ly + reach, float(NY) * CELL - 10.0)
	while y < end:
		y += 1.0
		if density_bilinear(Vector2(lx, y)) > 0.0:
			var g := Vector2(
				density_bilinear(Vector2(lx + 5.0, y)) - density_bilinear(Vector2(lx - 5.0, y)),
				density_bilinear(Vector2(lx, y + 5.0)) - density_bilinear(Vector2(lx, y - 5.0)))
			return Vector3(lx, y, atan2(-g.x, maxf(0.001, g.y)))
	return Vector3.INF


## Grupka kesow rozsypana po podlozu: 1-3 sztuki w nierownych odstepach, kazda obrocona do zbocza.
func _scatter_food(lx: float, ly: float, type: int, count: int) -> int:
	var placed := 0
	var x := lx
	var y := ly
	var dir := 1.0 if _rng.randf() < 0.5 else -1.0
	for _k in count:
		await _pause()
		var g := _ground_at(x, y)
		if g != Vector3.INF and absf(g.z) < deg_to_rad(52.0) and _food_free(Vector2(g.x, g.y)):
			if type == ResourceNode.ResourceType.ALGAE:
				var patch := AlgaePatch.new()
				patch.position = Vector2(g.x, g.y)
				patch.rotation = g.z
				_entities.add_child(patch)
			else:
				var n := _add_entity(RESOURCE_SCENE, Vector2(g.x, g.y)) as ResourceNode
				n.rotation = g.z + _rng.randf_range(-0.2, 0.2)
				n.resource_type = type
				n.variant = _rng.randi() % 6
			_food_pos.append(Vector2(g.x, g.y))
			placed += 1
			y = g.y - 12.0
		x += dir * _rng.randf_range(9.0, 26.0)
	return placed


func _food_free(p: Vector2) -> bool:
	for q in _food_pos:
		if q.distance_to(p) < 9.0:
			return false
	return true


## Losuje grupki w pasie [y_min, y_max] az do target sztuk. Zwraca liczbe polozonych kesow.
func _scatter_band(type: int, target: int, y_min: float, y_max: float, min_depth: float) -> int:
	var placed := 0
	for _a in 60:
		if placed >= target:
			break
		var lx := _rng.randf_range(10.0, CHUNK_W - 10.0)
		var top := maxf(y_min, gen.surface(position.x + lx) + min_depth)
		if top >= y_max:
			continue
		var roll := _rng.randf()
		var count := 1 if roll < 0.5 else (2 if roll < 0.82 else 3)
		placed += await _scatter_food(lx, _rng.randf_range(top, y_max), type, mini(count, target - placed))
	return placed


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
		if gen.stamps != null and gen.stamps.covers(position + center, 24.0):
			continue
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
		if gen.spawn_overhang_pos != Vector2.INF and absf(wx - gen.spawn_overhang_pos.x) < DRY_HOME:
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
		if gen.stamps != null and gen.stamps.covers(position + center, 24.0):
			continue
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
	if gen.stamps != null:
		var box := Rect2(world_poly[0], Vector2.ZERO)
		for q in world_poly:
			box = box.expand(q)
		if gen.stamps.overlaps(box):
			return
	water_seeds[key] = world_poly
	if WaterSim.is_attached():
		WaterSim.seed_water(key, world_poly)


## Siatka wody mogla byc probkowana z generatora, zanim chunk mial luki i edycje.
func _resample_water_slice() -> bool:
	if not WaterSim.is_attached():
		return true
	var w := CHUNK_W / float(WATER_SLICES)
	WaterSim.on_terrain_changed(Rect2(position + Vector2(w * _water_slice, 0.0), Vector2(w, NY * CELL)), false)
	_water_slice += 1
	return _water_slice >= WATER_SLICES


func _build_waters() -> void:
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

	# strefy ekspozycji (jak w starym poziomie): Korona odslonieta, Gestwina czesciowo, Podloze schronione
	var bands := [[0.0, WorldGen.CANOPY_Y, 2], [WorldGen.CANOPY_Y, WorldGen.SUBSTRATE_Y, 1], [WorldGen.SUBSTRATE_Y, 760.0, 0]]
	for b in bands:
		var z := _add_entity(EXPOSURE_SCENE, Vector2(CHUNK_W * 0.5, (float(b[0]) + float(b[1])) * 0.5)) as ExposureZone
		z.exposure = int(b[2])
		z.zone_size = Vector2(CHUNK_W + 12.0, float(b[1]) - float(b[0]))
		await _pause()
	await _build_pools()


## Baseny wody w jaskiniach.
func _build_pools() -> void:
	var pools := 0
	for _try in POOL_TRIES:
		if pools >= POOLS_MAX:
			break
		await _pause()
		var x := position.x + _rng.randf_range(10.0, CHUNK_W - 10.0)
		var y0 := _rng.randf_range(420.0, 715.0)
		var poly := await _find_pool(x, y0, 110.0, 26.0)
		if poly.size() >= 4:
			_seed_water("p%d_%d" % [cx, pools], poly)
			pools += 1


func _build_dew() -> void:
	var x0 := position.x
	# kieszenie wodne / krople rosy na powierzchni (1-2 na chunk)
	var first_water_local := Vector2.INF
	var surface_pools_target := _rng.randi_range(1, 2)
	var surface_pools := 0
	for _a in range(8):
		if surface_pools >= surface_pools_target:
			break
		await _pause()
		var sx := x0 + _rng.randf_range(24.0, CHUNK_W - 24.0)
		if gen.spawn_overhang_pos != Vector2.INF and absf(sx - gen.spawn_overhang_pos.x) < DRY_HOME:
			continue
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
		await _pause()
		var poly := await _find_pool(sx, sy0, 34.0, 14.0)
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
		await _pause()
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
	await _pause()
	_add_entity(WIND_SCENE, wind_pos)


func _build_shelters() -> void:
	var x0 := position.x

	# miekka bariera w waskim gardle jaskini
	if _rng.randf() < 0.4:
		for _a in range(12):
			await _pause()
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
			await _pause()
			var x := x0 + _rng.randf_range(14.0, CHUNK_W - 14.0)
			var s := gen.surface(x)
			var y0 := _rng.randf_range(s - 40.0, minf(s + 230.0, 700.0))
			var fy := gen.floor_below(x, y0)
			if fy < 0.0:
				continue
			var cy := gen.ceiling_above(x, fy - 6.0, 80.0)
			if cy < 0.0 or fy - cy < 20.0:
				continue
			if gen.spawn_overhang_pos != Vector2.INF and Vector2(x, fy).distance_to(gen.spawn_overhang_pos) < DRY_HOME:
				continue
			if gen.is_solid(x - 14.0, fy - 8.0) or gen.is_solid(x + 14.0, fy - 8.0):
				continue
			if gen.stamps != null and gen.stamps.covers(Vector2(x, fy), 24.0):
				continue
			await _pause()
			var sp := _add_entity(SHELTER_SCENE, Vector2(x - x0, fy - 2.0)) as ShelterSpot
			sp.shelter_label = "Burrow"
			var ez := _add_entity(EXPOSURE_SCENE, Vector2(x - x0, fy - 22.0)) as ExposureZone
			ez.exposure = 0
			ez.zone_size = Vector2(96.0, 52.0)
			sp.set_meta(&"zone", ez)
			break


func _build_glow() -> void:
	var x0 := position.x
	# swiecace zarodniki grzybni na sufitach i podlodze jaskin
	var spores := 0
	for _a in range(16):
		if spores >= 3:
			break
		await _pause()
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
		spores += 1
		# glebiej grzybnia owocuje: zarodnik do zebrania obok
		if on_floor and fy > WorldGen.THICKET_END_Y - 40.0 and _rng.randf() < 0.75:
			await _scatter_food(x - x0 + 8.0, fy - 12.0, ResourceNode.ResourceType.SPORE, 1 + _rng.randi() % 2)

	# Podloze: krzemionkowe okrzemki na dnie jaskin (budulec Krzemionkowych Sztyletow)
	await _scatter_band(ResourceNode.ResourceType.DIATOM, _rng.randi_range(1, 3), WorldGen.THICKET_END_Y, 715.0, 30.0)


func _build_food() -> void:
	var x0 := position.x
	# rzadka cysta krzemionkowa: widoczny lup, ktory otworza dopiero twarde sztylety
	if _rng.randf() < 0.3:
		for _a in range(14):
			await _pause()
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

	# pylek opada na wierzch kepki, glony trzymaja sie wilgoci w srodku sieci
	var pollen_left := _rng.randi_range(1, 3)
	for _a in 14:
		if pollen_left <= 0:
			break
		var plx := _rng.randf_range(12.0, CHUNK_W - 12.0)
		pollen_left -= await _scatter_food(plx, gen.surface(x0 + plx) - 26.0, ResourceNode.ResourceType.POLLEN, mini(pollen_left, 1 + _rng.randi() % 2))
	await _scatter_band(ResourceNode.ResourceType.ALGAE, _rng.randi_range(2, 3), 0.0, 640.0, 34.0)
	_clear_stamps()
	_path_trace = PathTrace.new()
	_path_trace.chunk = self
	_path_trace.z_index = 1
	add_child(_path_trace)


## Nic z losowego wyposazenia nie laduje w komorach ani przy Zrodle (beczulka, czop, zamknieta skorupa).
func _clear_stamps() -> void:
	if gen.stamps == null:
		return
	for n: Node2D in _entities.get_children():
		if not n is ExposureZone and gen.stamps.covers(position + n.position, 4.0):
			_entities.remove_child(n)
			n.queue_free()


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
		await _pause()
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
