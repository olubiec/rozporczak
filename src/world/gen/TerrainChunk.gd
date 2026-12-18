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

const WATER_SCENE := "res://src/world/WaterZone.tscn"
const SHELTER_SCENE := "res://src/world/ShelterSpot.tscn"
const SPORE_SCENE := "res://src/world/GlowSpore.tscn"
const RESOURCE_SCENE := "res://src/interactables/ResourceNode.tscn"
const EXPOSURE_SCENE := "res://src/world/ExposureZone.tscn"
const WIND_SCENE := "res://src/world/WindDropPoint.tscn"
const GROW_SCENE := "res://src/interactables/GrowSpot.tscn"

var gen: WorldGen
var cx: int = 0
var terrain_material: Material
var stage: int = 0

var _dens := PackedFloat32Array()      # kolizja (bez pni)
var _dens_vis := PackedFloat32Array()  # wizual (z pniami)
var _vis_segs: Array = [] # [p: Vector2, q: Vector2, n: Vector2] w ukladzie lokalnym, po przesunieciu
var _disp: FastNoiseLite
var _entities: Node2D
var _rng := RandomNumberGenerator.new()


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
		0: _sample()
		1: _build_mesh()
		2: _build_details()
		3: _build_entities()
		4: _build_backdrop()
	stage += 1


func _idx(i: int, j: int) -> int:
	return i * (NY + 1) + j


# --------------------------------------------------------------------------------------
# 0. Probkowanie
# --------------------------------------------------------------------------------------

func _sample() -> void:
	_dens.resize((NX + 1) * (NY + 1))
	_dens_vis.resize((NX + 1) * (NY + 1))
	for i in range(NX + 1):
		var x := float(cx * NX + i) * CELL
		var s := gen.surface(x)
		for j in range(NY + 1):
			var y := float(j) * CELL
			var d := gen.density(x, y, s)
			_dens[_idx(i, j)] = d
			_dens_vis[_idx(i, j)] = maxf(d, gen.trunk_density(x, y)) if y < s + 30.0 else d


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


func _build_mesh() -> void:
	_march(_dens_vis, true)
	_march(_dens, false)


## visual = true: siatka + segmenty dla detali; false: tylko segmenty kolizji.
func _march(field: PackedFloat32Array, visual: bool) -> void:
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	var col_segs := PackedVector2Array()
	if visual:
		_vis_segs.clear()

	for i in range(NX):
		for j in range(NY):
			var v := [field[_idx(i, j)], field[_idx(i + 1, j)], field[_idx(i + 1, j + 1)], field[_idx(i, j + 1)]]
			var c := [Vector2i(i, j), Vector2i(i + 1, j), Vector2i(i + 1, j + 1), Vector2i(i, j + 1)]
			var solid := [v[0] > 0.0, v[1] > 0.0, v[2] > 0.0, v[3] > 0.0]
			var n_solid := int(solid[0]) + int(solid[1]) + int(solid[2]) + int(solid[3])
			if n_solid == 0:
				continue
			var pp := PackedVector2Array()
			var pd := PackedFloat32Array()
			if n_solid == 4:
				if not visual:
					continue
				for k in range(4):
					pp.append(_cpos(c[k].x, c[k].y))
					pd.append(_depth(v[k]))
			else:
				var crossings: Array = [] # [raw, visual, leaving_solid]
				for k in range(4):
					var k2 := (k + 1) % 4
					if solid[k]:
						pp.append(_cpos(c[k].x, c[k].y))
						pd.append(_depth(v[k]))
					if solid[k] != solid[k2]:
						var raw := _crossing(field, c[k].x, c[k].y, c[k2].x, c[k2].y)
						var vis := _displace(raw)
						pp.append(vis)
						pd.append(0.0)
						crossings.append([raw, vis, solid[k]])
				var nc := crossings.size()
				for m in range(nc):
					if crossings[m][2]:
						var nx: Array = crossings[(m + 1) % nc]
						var raw_p: Vector2 = crossings[m][0]
						var raw_q: Vector2 = nx[0]
						if raw_p.distance_squared_to(raw_q) > 0.01:
							if not visual:
								col_segs.append(raw_p)
								col_segs.append(raw_q)
								continue
							var vp: Vector2 = crossings[m][1]
							var vq: Vector2 = nx[1]
							var dir := vq - vp
							if dir.length_squared() > 0.01:
								_vis_segs.append([vp, vq, Vector2(dir.y, -dir.x).normalized()])
			if pp.size() < 3 or not visual:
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
			cols.append(Color(cd, 0.0, 0.0, 1.0))
			for k in range(pp.size()):
				verts.append(pp[k])
				cols.append(Color(pd[k], 0.0, 0.0, 1.0))
			for k in range(pp.size()):
				idxs.append(base)
				idxs.append(base + 1 + k)
				idxs.append(base + 1 + (k + 1) % pp.size())

	if visual and verts.size() > 0:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_INDEX] = idxs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mi := MeshInstance2D.new()
		mi.name = "Mass"
		mi.mesh = mesh
		mi.material = terrain_material
		add_child(mi)

	if visual:
		return
	var body := StaticBody2D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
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


# --------------------------------------------------------------------------------------
# 2. Detale krawedzi: linia po ktorej sie chodzi + listki, ryzoidy, kwarc, krople
# --------------------------------------------------------------------------------------

func _build_details() -> void:
	var holder := Node2D.new()
	holder.name = "EdgeDetails"
	add_child(holder)
	var det := TerrainDetailer.new()
	det.detail_root = holder
	var batches := {}
	var rim_v := PackedVector2Array()
	var rim_c := PackedColorArray()
	var rng := RandomNumberGenerator.new()

	for seg in _vis_segs:
		var p: Vector2 = seg[0]
		var q: Vector2 = seg[1]
		var n: Vector2 = seg[2]
		var mid := (p + q) * 0.5
		var wp := mid + position
		var bm := WorldGen.biome_at(wp.x, wp.y)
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
	keys.sort_custom(func(a, b): return batches[a]["order"] < batches[b]["order"])
	for key in keys:
		var b: Dictionary = batches[key]
		var poly := Polygon2D.new()
		poly.polygon = b["pts"]
		poly.polygons = b["polys"]
		poly.color = b["color"]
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
# 3. Woda, schronienia, zarodniki, zasoby
# --------------------------------------------------------------------------------------

func _add_entity(scene_path: String, pos: Vector2) -> Node2D:
	var n := (load(scene_path) as PackedScene).instantiate() as Node2D
	n.position = pos
	_entities.add_child(n)
	return n


func _build_entities() -> void:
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

	# marker, do ktorego wiatr moze zdmuchnac niesporczaka
	var wx := x0 + CHUNK_W * 0.5
	_add_entity(WIND_SCENE, Vector2(CHUNK_W * 0.5, gen.surface(wx) - 22.0))

	# baseny wody: w jaskiniach i krople rosy w zaglebieniach
	var pools := 0
	for _a in range(9):
		if pools >= 2:
			break
		var x := x0 + _rng.randf_range(10.0, CHUNK_W - 10.0)
		var in_cave := true # powierzchnia bez basenow: dolki na sciezce zatrzymywaly niesporczaka
		var y0 := _rng.randf_range(420.0, 715.0) if in_cave else gen.surface(x) - 30.0
		var poly := _find_pool(x, y0, 110.0 if in_cave else 34.0, 26.0 if in_cave else 14.0)
		if poly.size() >= 4:
			var wz := _add_entity(WATER_SCENE, poly[0] - position) as WaterZone
			wz.seed_offset = _rng.randi_range(1, 900)
			var rel := PackedVector2Array()
			for k in range(1, poly.size()):
				rel.append(poly[k] - poly[0])
			wz.control_points = rel
			pools += 1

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
			sp.shelter_label = "Norka"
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
		var sp := _add_entity(SPORE_SCENE, Vector2(x - x0, cy + 6.0 if _rng.randf() < 0.5 else fy - 3.0)) as GlowSpore
		sp.is_amber = _rng.randf() < 0.5
		spores += 1

	# zasoby: pylek na powierzchni, glony w wilgotnych jaskiniach
	var res := 0
	for _a in range(16):
		if res >= 3:
			break
		var x := x0 + _rng.randf_range(8.0, CHUNK_W - 8.0)
		var s := gen.surface(x)
		var surface_pick := _rng.randf() < 0.5
		var y0 := s - 30.0 if surface_pick else _rng.randf_range(s + 30.0, 700.0)
		var fy := gen.floor_below(x, y0)
		if fy < 0.0:
			continue
		var node := _add_entity(RESOURCE_SCENE, Vector2(x - x0, fy - 8.0)) as ResourceNode
		node.resource_type = ResourceNode.ResourceType.POLLEN if surface_pick else ResourceNode.ResourceType.ALGAE
		res += 1

	# miejsce do hodowli (cykl wzrostu), rzadko
	if _rng.randf() < 0.2:
		var x := x0 + _rng.randf_range(20.0, CHUNK_W - 20.0)
		var fy := gen.floor_below(x, gen.surface(x) - 30.0)
		if fy > 0.0:
			_add_entity(GROW_SCENE, Vector2(x - x0, fy - 6.0))


## Basen: plaska powierzchnia na poziomie y_s, dno idzie za rzeczywista podloga.
## Zwraca [pozycja kotwicy, punkty...] w koordynatach swiata albo pusta tablice.
func _find_pool(x: float, y0: float, max_half: float, max_depth: float) -> PackedVector2Array:
	var none := PackedVector2Array()
	if gen.is_solid(x, y0):
		return none
	var fy := gen.floor_below(x, y0)
	if fy < 0.0:
		return none
	var ys := fy - _rng.randf_range(8.0, max_depth)
	if gen.is_solid(x, ys):
		return none
	var xl := x
	var xr := x
	while xl > x - max_half and not gen.is_solid(xl - 3.0, ys):
		xl -= 3.0
	while xr < x + max_half and not gen.is_solid(xr + 3.0, ys):
		xr += 3.0
	if xl <= x - max_half or xr >= x + max_half:
		return none
	xl -= 1.0
	xr += 1.0
	if xr - xl < (28.0 if max_half > 50.0 else 14.0):
		return none
	var bottoms := PackedVector2Array()
	var steps := maxi(3, int((xr - xl) / 8.0))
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
		bottoms.append(Vector2(px, by - 1.0))
	var out := PackedVector2Array()
	# tafla: lekko wypukla (menisk) i zaokraglone rogi zamiast plaskiego prostokata
	var wph := _rng.randf() * TAU
	var tops := 6
	for k in range(tops + 1):
		var u := float(k) / float(tops)
		var edge := 1.0 - absf(u * 2.0 - 1.0) # 0 przy brzegach, 1 w srodku
		var py := ys + 2.0 * (1.0 - minf(1.0, edge * 3.0)) - 1.2 * sin(u * PI) + sin(u * 7.0 + wph) * 0.5
		out.append(Vector2(lerpf(xl, xr, u), py))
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
