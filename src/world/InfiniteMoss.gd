class_name InfiniteMoss
extends MossCrossSection
## Nieskonczony swiat z seeda. Chunki 256 px sa generowane wokol gracza i zwalniane za jego plecami.
## Seed: argument `-- seed=123` w linii polecen, klawisz F5 losuje nowy swiat, F6 restartuje ten sam.

const MOSS_WORLD_SHADER := "res://assets/shaders/organic_moss_world.gdshader"
const LOAD_RADIUS := 3
const UNLOAD_RADIUS := 6
const FRAME_BUDGET_USEC := 7000

## Ustawiane przed przeladowaniem sceny (F5/F6). 0 = losowy.
static var pending_seed: int = 0

var world_seed: int = 0
var gen: WorldGen
var chunks := {}
var terrain_material: ShaderMaterial
var _last_chunk_x: int = 99999
var _terrain: Node2D
var _seed_label: Label
var _seed_label_time: float = 6.0
var _locks := {}            # id -> {rect, reason, pile_only}
var _next_lock := 1
var _saved_chunk_edits := {}  # chunk x -> dane z deserialize_terrain() dla chunkow jeszcze nie zbudowanych
var _select_combo := false
const FLOOD_CELL := 4.0
const FLOOD_SAFETY_HALF_W := 220.0
const FLOOD_MAX_RISE := 52.0
const FLOOD_SURFACE_MARGIN := 4.0
const WATER_SHADER := "res://assets/shaders/water.gdshader"

var _rain_flood_node: RainFloodArea = null
var _rain_flood_mat: ShaderMaterial = null
var _rain_flood_meniscus: Node2D = null
var _rain_flood_row_shapes: Dictionary = {}
var _rain_flood_row_runs: Dictionary = {}
var _rain_flood_basin_rows: Dictionary = {}
var _rain_flood_air_above: Dictionary = {}
var _rain_flood_cells: Array[Vector2i] = []
var _rain_flood_stream_cells: Dictionary = {}
var _rain_flood_has_spill: bool = false
var _rain_flood_spill_pos: Vector2 = Vector2.ZERO
var _rain_flood_basin_width: float = 0.0
var _rain_flood_top_y: float = 0.0
var _rain_flood_bottom_y: float = 0.0
var _rain_flood_level_y: float = 0.0
var _rain_flood_timer: float = 0.0
var _rain_flood_draining: bool = false
var _rain_flood_drain_elapsed: float = 0.0


func _ready() -> void:
	add_to_group(&"terrain_world")
	_resolve_seed()
	gen = WorldGen.new(world_seed)
	_terrain = $Terrain
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = load(MOSS_WORLD_SHADER) as Shader
	terrain_material.set_shader_parameter(&"by_depth", true)
	terrain_material.set_shader_parameter(&"seed_offset", float(world_seed % 97))

	# start: najpierw teren pod nogami, dopiero potem logika swiata
	var spawn := gen.find_spawn()
	var start_chunk := floori(spawn.x / TerrainChunk.CHUNK_W)
	for c in range(start_chunk - 1, start_chunk + 2):
		var sc := _make_chunk(c)
		if sc != null:
			sc.build_all()
	_last_chunk_x = start_chunk
	spawn = _settle_spawn(spawn)

	player = $Gameplay/Player
	player.global_position = spawn
	player.spawn_position = spawn
	GameState.set_active_shelter(spawn)
	var shelter := (load("res://src/world/ShelterSpot.tscn") as PackedScene).instantiate() as ShelterSpot
	shelter.is_starting_shelter = true
	shelter.position = spawn + Vector2(0, 12)
	$Gameplay.add_child(shelter)
	var start_ez := (load("res://src/world/ExposureZone.tscn") as PackedScene).instantiate() as ExposureZone
	start_ez.exposure = 0
	start_ez.zone_size = Vector2(96.0, 56.0)
	start_ez.position = spawn + Vector2(0, -10)
	$Gameplay.add_child(start_ez)
	# grzadka glonow w norce startowej: wlasne, bezpieczne zrodlo wilgoci i glonow
	var grow_x := spawn.x + 22.0
	var grow_fy := gen.floor_below(grow_x, spawn.y - 14.0)
	if grow_fy > 0.0 and absf(grow_fy - spawn.y) < 16.0:
		var grow := (load("res://src/interactables/GrowSpot.tscn") as PackedScene).instantiate() as Node2D
		grow.position = Vector2(grow_x, grow_fy - 6.0)
		$Gameplay.add_child(grow)

	# woda komorkowa (C-03): cala kepka, teren probkowany leniwie
	WaterSim.attach_terrain(self, WorldGen.X_MIN, WorldGen.X_MAX, TerrainChunk.NY)
	WaterSim.set_focus(spawn.x)
	var water_renderer := WaterRenderer.new()
	water_renderer.name = "WaterCells"
	add_child(water_renderer)
	tree_exiting.connect(WaterSim.detach)

	_build_far_backdrop()
	super._ready()
	_make_seed_label()
	print("[InfiniteMoss] seed=", world_seed, " spawn=", spawn)


## find_spawn() liczy start przed lukiem nad norka (spawn_overhang_pos), ktory potrafi go zasypac.
## Tu sprawdzamy gotowy teren: najblizsze wolne miejsce z podlozem w promieniu 64 px.
func _settle_spawn(spawn: Vector2) -> Vector2:
	if _spawn_ok(spawn):
		return spawn
	var best := spawn
	var best_d := INF
	for dy in range(-64, 65, 4):
		for dx in range(-64, 65, 4):
			var c := spawn + Vector2(dx, dy)
			var d := Vector2(dx, dy * 1.5).length()
			if d < best_d and _spawn_ok(c):
				best_d = d
				best = c
	if best_d == INF:
		push_warning("[InfiniteMoss] brak wolnego startu przy %s" % spawn)
	return best


func _spawn_ok(p: Vector2) -> bool:
	for o: Vector2 in [Vector2(0, -5), Vector2(-10, -5), Vector2(10, -5), Vector2(0, -10), Vector2(-8, -1), Vector2(8, -1)]:
		if density_smooth(p + o) > 0.0:
			return false
	# podloze w zasiegu 16 px pod stopami
	for k in range(1, 5):
		if density_smooth(p + Vector2(0, 4.0 * k)) > 0.0:
			return true
	return false


func _resolve_seed() -> void:
	if pending_seed != 0:
		world_seed = pending_seed
		pending_seed = 0
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			world_seed = int(a.substr(5))
	if world_seed == 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		world_seed = rng.randi_range(1, 999999999)


func _unhandled_input(event: InputEvent) -> void:
	# debug wody na padzie: Select trzymany + przycisk (Select sam = zmiana pogody, jak F11)
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_BACK:
			if jb.pressed:
				_select_combo = false
			elif not _select_combo:
				WeatherManager.cycle_phase()
			get_viewport().set_input_as_handled()
			return
		if jb.pressed and Input.is_joy_button_pressed(jb.device, JOY_BUTTON_BACK):
			_select_combo = true
			match jb.button_index:
				JOY_BUTTON_A: _debug_rain()       # krzyzyk
				JOY_BUTTON_X: _debug_settle()     # kwadrat
				JOY_BUTTON_Y: _debug_evap()       # trojkat
				JOY_BUTTON_B: _debug_unstuck()    # kolko
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			pending_seed = rng.randi_range(1, 999999999)
			GameState.reset_run()
			get_tree().reload_current_scene()
			return
		elif event.keycode == KEY_F7:
			_debug_rain()
			return
		elif event.keycode == KEY_F8:
			_debug_settle()
			return
		elif event.keycode == KEY_F9:
			_debug_evap()
			return
		elif event.keycode == KEY_F6:
			pending_seed = world_seed
			GameState.reset_run()
			get_tree().reload_current_scene()
			return
	super._unhandled_input(event)


func _debug_rain() -> void:
	# debug (C-03): deszcz na cala kepke, pada stopniowo
	WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
	print("[Water] deszcz: %.1f na kolumne przez %.0f s" % [Tuning.world.rain_volume, Tuning.world.rain_duration_s])


func _debug_settle() -> void:
	# debug (C-03): rownowaga jak przy snie
	var t0 := Time.get_ticks_msec()
	var n := WaterSim.settle()
	print("[Water] settle: %d krokow, %d ms" % [n, Time.get_ticks_msec() - t0])


func _debug_evap() -> void:
	# debug (C-03): parowanie wl./wyl. (normalnie steruje nim faza Wysychania)
	WaterSim.evaporation_mult = 0.0 if WaterSim.evaporation_mult > 0.0 else 1.0
	print("[Water] parowanie: ", WaterSim.evaporation_mult)


func _debug_unstuck() -> void:
	if player != null:
		player.unbury(true)


func _configure_camera_limits() -> void:
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = int(WorldGen.X_MIN)
		cam.limit_right = int(WorldGen.X_MAX)
		cam.limit_top = 0
		cam.limit_bottom = int(WorldGen.WORLD_H)
		cam.limit_smoothed = true
		if cam is SmoothCamera:
			cam.position_smoothing_enabled = false
			(cam as SmoothCamera).sync_to_target()
		else:
			cam.position_smoothing_enabled = true


func _make_chunk(c: int) -> TerrainChunk:
	if chunks.has(c):
		return chunks[c]
	if c < WorldGen.CHUNK_MIN or c > WorldGen.CHUNK_MAX:
		return null
	var ch := TerrainChunk.new()
	ch.setup(gen, c, terrain_material)
	if _saved_chunk_edits.has(c):
		ch.deserialize_edits(_saved_chunk_edits[c])
		_saved_chunk_edits.erase(c)
	_terrain.add_child(ch)
	chunks[c] = ch
	return ch


func _process(delta: float) -> void:
	super._process(delta)
	if player == null:
		return
	var pc := floori(player.global_position.x / TerrainChunk.CHUNK_W)
	if pc != _last_chunk_x:
		_last_chunk_x = pc
		# kepka jest skonczona (12 chunkow): chunki raz zbudowane zostaja w pamieci razem z edycjami
		for c in range(pc - LOAD_RADIUS, pc + LOAD_RADIUS + 1):
			_make_chunk(c)
	_stream_chunks(pc)
	WaterSim.set_focus(player.global_position.x)
	_follow_camera()
	if _seed_label != null:
		_seed_label_time -= delta
		if _seed_label_time <= 0.0:
			_seed_label.queue_free()
			_seed_label = null
	_update_rain_flood(delta)


## Pedzel terenu w swiecie: dotyka wszystkich chunkow w zasiegu (probki na szwach sa wspolne).
## amount < 0 kopie, > 0 lepi. exclude: probki w tym prostokacie nie sa lepione (M2-E3: gracz).
## Zwraca liczbe komorek, ktore zmienily stan (+ wykopane, - zalepione).
## Systemy nie wolaja tego wprost: pedzel gracza (Brush.gd) pilnuje zasad SPEC §2.
func apply_brush(world_pos: Vector2, radius: float, amount: float, max_mat: int, exclude: Rect2 = Rect2()) -> int:
	var flipped := 0
	var c0 := floori((world_pos.x - radius) / TerrainChunk.CHUNK_W)
	var c1 := floori((world_pos.x + radius) / TerrainChunk.CHUNK_W)
	for c in range(c0, c1 + 1):
		var ch: TerrainChunk = chunks.get(c)
		if ch != null:
			flipped += ch.apply_brush(world_pos, radius, amount, max_mat, exclude)
	for c in range(c0, c1 + 1):
		var ch: TerrainChunk = chunks.get(c)
		if ch != null:
			ch.rebuild_dirty()
	if flipped != 0:
		WaterSim.on_terrain_changed(Rect2(world_pos - Vector2(radius, radius), Vector2(radius, radius) * 2.0))
	return flipped


# --------------------------------------------------------------------------------------
# Blokady (skorupy stempli AG-09, kepki glonow AG-02)
# --------------------------------------------------------------------------------------

## Blokuje pedzel w prostokacie. pile_only = true: blokuje tylko lepienie (kepka glonow, M2-E6).
## reason trafia do EventBus.brush_refused (np. &"shell"). Zwraca id do unlock_region().
func lock_region(rect: Rect2, reason: StringName = &"shell", pile_only: bool = false) -> int:
	var id := _next_lock
	_next_lock += 1
	_locks[id] = {"rect": rect, "reason": reason, "pile_only": pile_only}
	return id


func unlock_region(id: int) -> void:
	_locks.erase(id)


## Powod blokady dla kola pedzla albo &"" gdy wolno.
func lock_reason(center: Vector2, radius: float, digging: bool) -> StringName:
	for id in _locks:
		var l: Dictionary = _locks[id]
		if digging and bool(l.pile_only):
			continue
		var r: Rect2 = l.rect
		var q := Vector2(clampf(center.x, r.position.x, r.end.x), clampf(center.y, r.position.y, r.end.y))
		if q.distance_to(center) <= radius:
			return l.reason
	return &""


# --------------------------------------------------------------------------------------
# Ubite sciezki (C-04) i zapis terenu (dla AG-06)
# --------------------------------------------------------------------------------------

func is_tamped(p: Vector2) -> bool:
	var ch: TerrainChunk = chunks.get(floori(p.x / TerrainChunk.CHUNK_W))
	return ch != null and ch.stage >= 1 and ch.is_tamped_local(p - ch.position)


func visit_path(p: Vector2, day: int) -> void:
	var ch: TerrainChunk = chunks.get(floori(p.x / TerrainChunk.CHUNK_W))
	if ch != null and ch.stage >= 1:
		ch.visit_local(p - ch.position, day, Tuning.feel.tamped_path_visits)


## Edycje terenu calej kepki (pedzel + ubite sciezki) do zapisu gry. JSON-owalne.
func serialize_terrain() -> Dictionary:
	var out := _saved_chunk_edits.duplicate(true)
	for c in chunks:
		var ch: TerrainChunk = chunks[c]
		var d := ch.serialize_edits()
		if not (d.e as Dictionary).is_empty() or not (d.t as Dictionary).is_empty():
			out[c] = d
	var json := {}
	for c in out:
		json[str(c)] = out[c]
	return {"seed": world_seed, "chunks": json}


## Odtwarza edycje (wolac po wczytaniu sceny z tym samym seedem). Nie zbudowane chunki dostana je przy budowie.
func deserialize_terrain(d: Dictionary) -> void:
	var cs: Dictionary = d.get("chunks", {})
	for k in cs:
		var c := int(k)
		var ch: TerrainChunk = chunks.get(c)
		if ch != null:
			ch.deserialize_edits(cs[k])
		else:
			_saved_chunk_edits[c] = cs[k]
	WaterSim.on_terrain_changed(Rect2(WorldGen.X_MIN, 0.0, WorldGen.X_MAX - WorldGen.X_MIN, WorldGen.WORLD_H))


## Gestosc z uwzglednieniem edycji (dla wody, rozmieszczania, testow).
func density_at(p: Vector2) -> float:
	var ch: TerrainChunk = chunks.get(floori(p.x / TerrainChunk.CHUNK_W))
	if ch != null and ch.stage >= 1:
		return ch.density_local(p - ch.position)
	return gen.density(p.x, p.y, gen.surface(p.x))


## Gestosc gladka (interpolacja rogow): do pytan "czy tu jest material" z dokladnoscia do piksela.
func density_smooth(p: Vector2) -> float:
	var ch: TerrainChunk = chunks.get(floori(p.x / TerrainChunk.CHUNK_W))
	if ch != null and ch.stage >= 1:
		return ch.density_bilinear(p - ch.position)
	return gen.density(p.x, p.y, gen.surface(p.x))


func material_at(p: Vector2) -> int:
	var ch: TerrainChunk = chunks.get(floori(p.x / TerrainChunk.CHUNK_W))
	if ch != null and ch.stage >= 1:
		return ch.material_local(p - ch.position)
	return gen.material_at(p.x, p.y, gen.surface(p.x))


func try_spawn_rain_flood(target_player: Player) -> bool:
	if gen == null or target_player == null:
		return false
	var px := target_player.global_position.x
	var py := target_player.global_position.y
	var surf_y := gen.surface(px)
	var is_underground := py > surf_y + 12.0
	var y_check := py - 18.0
	var wall_left := false
	var wall_right := false
	for step_x in range(8, 65, 8):
		if gen.is_solid(px - float(step_x), y_check):
			wall_left = true
		if gen.is_solid(px + float(step_x), y_check):
			wall_right = true
	var in_hollow := wall_left and wall_right
	if not is_underground and not in_hollow:
		return false

	var gx_limit_min := floori((px - FLOOD_SAFETY_HALF_W) / FLOOD_CELL)
	var gx_limit_max := floori((px + FLOOD_SAFETY_HALF_W) / FLOOD_CELL)
	var gy_world_max := floori((WorldGen.WORLD_H - FLOOD_CELL * 2.0) / FLOOD_CELL)

	var surf_cache := {}
	var get_surf := func(gx: int) -> float:
		if surf_cache.has(gx):
			return float(surf_cache[gx])
		var wx := (float(gx) + 0.5) * FLOOD_CELL
		var s := gen.surface(wx)
		surf_cache[gx] = s
		return s

	var air_cache := {}
	var is_raw_air := func(gx: int, gy: int) -> bool:
		if gy < 0 or gy > gy_world_max:
			return false
		var key := Vector2i(gx, gy)
		if air_cache.has(key):
			return bool(air_cache[key])
		var wx := (float(gx) + 0.5) * FLOOD_CELL
		var wy := (float(gy) + 0.5) * FLOOD_CELL
		var s: float = float(get_surf.call(gx))
		var ok := gen.density(wx, wy, s) <= 0.0
		air_cache[key] = ok
		return ok

	# 1. Find nearest raw air cell within 12 px radius (3 cells) of player
	var base_gx := floori(px / FLOOD_CELL)
	var base_gy := floori((py - 2.0) / FLOOD_CELL)
	var seed_gx := base_gx
	var seed_gy := base_gy
	var found_seed := false
	if bool(is_raw_air.call(base_gx, base_gy)):
		found_seed = true
	else:
		var best_seed_dist_sq := 1 << 30
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				if dx * dx + dy * dy > 9:
					continue
				var cgx := base_gx + dx
				var cgy := base_gy + dy
				if cgx < gx_limit_min or cgx > gx_limit_max:
					continue
				if bool(is_raw_air.call(cgx, cgy)):
					var dsq := dx * dx + dy * dy
					if dsq < best_seed_dist_sq:
						best_seed_dist_sq = dsq
						seed_gx = cgx
						seed_gy = cgy
						found_seed = true

	if not found_seed:
		return false

	# 2. Find the best enclosed floor trough reachable by gravity (left/right/down) within safety bounds
	var max_drop_gy := mini(gy_world_max, base_gy + 40)
	var down_visited := {}
	var down_queue: Array[Vector2i] = []
	var start_c := Vector2i(seed_gx, seed_gy)
	down_visited[start_c] = true
	down_queue.append(start_c)
	var dhead := 0
	var down_dirs: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]
	while dhead < down_queue.size():
		var cur := down_queue[dhead]
		dhead += 1
		for d in down_dirs:
			var nx := cur.x + d.x
			var ny := cur.y + d.y
			if nx < gx_limit_min + 1 or nx > gx_limit_max - 1 or ny > max_drop_gy:
				continue
			var nkey := Vector2i(nx, ny)
			if down_visited.has(nkey):
				continue
			if bool(is_raw_air.call(nx, ny)):
				down_visited[nkey] = true
				down_queue.append(nkey)

	# Among all reachable floor cells (air with solid directly beneath), pick the enclosed trough closest to player
	var trough_gx := seed_gx
	var trough_gy := seed_gy
	var found_trough := false
	var best_trough_score := 1e9
	var tested_trough_runs := {}
	for cell in down_queue:
		if bool(is_raw_air.call(cell.x, cell.y + 1)):
			continue
		var lx := cell.x
		while lx - 1 >= gx_limit_min and bool(is_raw_air.call(lx - 1, cell.y)):
			lx -= 1
		var rx := cell.x
		while rx + 1 <= gx_limit_max and bool(is_raw_air.call(rx + 1, cell.y)):
			rx += 1
		var run_key := Vector3i(lx, rx, cell.y)
		if tested_trough_runs.has(run_key):
			continue
		tested_trough_runs[run_key] = true
		if bool(is_raw_air.call(lx - 1, cell.y)) or bool(is_raw_air.call(rx + 1, cell.y)):
			continue
		var solid_floor := true
		for gx in range(lx, rx + 1):
			if bool(is_raw_air.call(gx, cell.y + 1)):
				solid_floor = false
				break
		if not solid_floor:
			continue
		var mid_x := (lx + rx) * 0.5
		var score := absf(mid_x - float(seed_gx)) * 2.0 + absf(float(cell.y - base_gy)) * 0.5
		if score < best_trough_score:
			best_trough_score = score
			trough_gx = int(roundf(mid_x))
			trough_gy = cell.y
			found_trough = true

	if not found_trough:
		return false

	var hard_top_y := py - FLOOD_MAX_RISE
	var gy_hard_top := floori(hard_top_y / FLOOD_CELL)

	# 3. Connected-vessels row-by-row upward fill from trough_gy up to gy_hard_top.
	# Every accepted row is guaranteed to be enclosed by solid walls on both sides,
	# below surface + FLOOD_SURFACE_MARGIN, and resting on solid or already-filled water.
	var basin_cells := {}
	var basin_rows := {}
	var has_spill := false
	var spill_is_dropoff := false
	var spill_gx := trough_gx
	var spill_gy := trough_gy
	var spill_dir := 0

	for gy in range(trough_gy, gy_hard_top - 1, -1):
		var wy := (float(gy) + 0.5) * FLOOD_CELL
		var row_seeds: Array[int] = []
		if gy == trough_gy:
			if bool(is_raw_air.call(trough_gx, gy)):
				row_seeds.append(trough_gx)
		else:
			if basin_rows.has(gy + 1):
				for r in basin_rows[gy + 1]:
					var rv: Vector2i = r
					for gx in range(rv.x, rv.y + 1):
						if bool(is_raw_air.call(gx, gy)):
							row_seeds.append(gx)
		if row_seeds.is_empty():
			break

		var row_visited := {}
		var row_runs: Array[Vector2i] = []
		var extra_dimple_cells: Array[Vector2i] = []
		var row_spills := false

		for sgx in row_seeds:
			if row_visited.has(sgx):
				continue
			var lx := sgx
			while lx - 1 >= gx_limit_min and bool(is_raw_air.call(lx - 1, gy)):
				lx -= 1
			var rx := sgx
			while rx + 1 <= gx_limit_max and bool(is_raw_air.call(rx + 1, gy)):
				rx += 1
			for gx in range(lx, rx + 1):
				row_visited[gx] = true

			# Check solid walls on both ends of the run
			if bool(is_raw_air.call(lx - 1, gy)):
				row_spills = true
				spill_gx = lx
				spill_gy = gy
				spill_dir = -1
				break
			if bool(is_raw_air.call(rx + 1, gy)):
				row_spills = true
				spill_gx = rx
				spill_gy = gy
				spill_dir = 1
				break

			# Check surface margin & lower-rim drop-offs across the run
			for gx in range(lx, rx + 1):
				var s_gx: float = float(get_surf.call(gx))
				if wy < s_gx + FLOOD_SURFACE_MARGIN:
					row_spills = true
					spill_gx = gx
					spill_gy = gy
					spill_dir = -1 if gx < seed_gx else 1
					break
				if not basin_cells.has(Vector2i(gx, gy + 1)) and bool(is_raw_air.call(gx, gy + 1)):
					# Check if this is a tiny 1-cell sealed floor dimple or a real lower-rim drop-off
					var is_small_dimple := not bool(is_raw_air.call(gx, gy + 2))
					if is_small_dimple:
						var dlx := gx
						while dlx - 1 >= gx_limit_min and bool(is_raw_air.call(dlx - 1, gy + 1)):
							dlx -= 1
							if bool(is_raw_air.call(dlx, gy + 2)) or (gx - dlx) > 4:
								is_small_dimple = false
								break
						var drx := gx
						while is_small_dimple and drx + 1 <= gx_limit_max and bool(is_raw_air.call(drx + 1, gy + 1)):
							drx += 1
							if bool(is_raw_air.call(drx, gy + 2)) or (drx - gx) > 4:
								is_small_dimple = false
								break
						if is_small_dimple and (bool(is_raw_air.call(dlx - 1, gy + 1)) or bool(is_raw_air.call(drx + 1, gy + 1))):
							is_small_dimple = false
						if is_small_dimple:
							for dgx in range(dlx, drx + 1):
								extra_dimple_cells.append(Vector2i(dgx, gy + 1))
					if not is_small_dimple:
						row_spills = true
						spill_is_dropoff = true
						spill_gx = gx
						spill_gy = gy
						spill_dir = -1 if gx < seed_gx else 1
						break
			if row_spills:
				break
			row_runs.append(Vector2i(lx, rx))

		if row_spills:
			has_spill = true
			break

		# Commit enclosed dimple cells (if any) on gy + 1
		for dc in extra_dimple_cells:
			if not basin_cells.has(dc):
				basin_cells[dc] = true
				if not basin_rows.has(dc.y):
					basin_rows[dc.y] = []

		# Commit enclosed runs on row gy
		row_runs.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x)
		basin_rows[gy] = row_runs
		for rv in row_runs:
			for gx in range(rv.x, rv.y + 1):
				basin_cells[Vector2i(gx, gy)] = true

	if basin_cells.size() < 4:
		return false

	# Rebuild clean sorted runs for basin_rows (including any committed dimple cells)
	var clean_basin_rows := {}
	var min_gy := gy_world_max
	var max_gy := 0
	var min_gx := gx_limit_max
	var max_gx := gx_limit_min
	for cell_key in basin_cells.keys():
		var c: Vector2i = cell_key
		min_gy = mini(min_gy, c.y)
		max_gy = maxi(max_gy, c.y)
		min_gx = mini(min_gx, c.x)
		max_gx = maxi(max_gx, c.x)
		if not clean_basin_rows.has(c.y):
			clean_basin_rows[c.y] = []
		(clean_basin_rows[c.y] as Array).append(c.x)
	for gy_k in clean_basin_rows.keys():
		var xs: Array = clean_basin_rows[gy_k]
		xs.sort()
		var runs: Array[Vector2i] = []
		var r0: int = int(xs[0])
		var r1: int = r0
		for i in range(1, xs.size() + 1):
			if i < xs.size() and int(xs[i]) == r1 + 1:
				r1 = int(xs[i])
			else:
				runs.append(Vector2i(r0, r1))
				if i < xs.size():
					r0 = int(xs[i])
					r1 = r0
		clean_basin_rows[gy_k] = runs

	var basin_width_px := float(max_gx - min_gx + 1) * FLOOD_CELL
	var spill_y := (float(spill_gy) + 0.5) * FLOOD_CELL
	var water_top_y := maxf(hard_top_y, float(min_gy) * FLOOD_CELL)
	if has_spill:
		water_top_y = maxf(water_top_y, spill_y + 2.0)

	# 4. Optional narrow organic overflow stream spilling over the detected lower rim (8-12 px wide)
	var all_cells := basin_cells.duplicate()
	var stream_cells := {}
	if has_spill and spill_is_dropoff and spill_dir != 0:
		var sx := spill_gx
		var sy := spill_gy + 1
		for _st in range(14):
			if sx < gx_limit_min + 1 or sx > gx_limit_max - 1 or sy > gy_world_max:
				break
			var wy_s := (float(sy) + 0.5) * FLOOD_CELL
			if wy_s < float(get_surf.call(sx)) + FLOOD_SURFACE_MARGIN:
				break
			if not bool(is_raw_air.call(sx, sy)):
				break
			# Stream width 2-3 cells (8-12 px)
			for w_off: int in [0, spill_dir]:
				var cgx: int = sx + w_off
				if cgx >= gx_limit_min and cgx <= gx_limit_max and bool(is_raw_air.call(cgx, sy)):
					var ckey := Vector2i(cgx, sy)
					if not all_cells.has(ckey):
						all_cells[ckey] = true
						stream_cells[ckey] = true
			if bool(is_raw_air.call(sx, sy + 1)):
				sy += 1
			elif bool(is_raw_air.call(sx + spill_dir, sy)):
				sx += spill_dir
			else:
				break

	var queue: Array[Vector2i] = []
	for cell_key in all_cells.keys():
		var c: Vector2i = cell_key
		queue.append(c)
		max_gy = maxi(max_gy, c.y)

	var actual_top_y := water_top_y

	_clear_rain_flood()

	var flood := RainFloodArea.new()
	flood.name = "RainFloodWater"
	flood.position = Vector2.ZERO
	flood.collision_layer = 4
	flood.collision_mask = 0
	flood.monitoring = false
	flood.monitorable = true
	flood.z_as_relative = false
	flood.z_index = -1
	flood.water_level_y = actual_top_y
	if has_spill and spill_dir != 0:
		flood.flow_velocity = Vector2(float(spill_dir) * 6.5, 2.5 if spill_is_dropoff else 0.0)
	else:
		flood.flow_velocity = Vector2.ZERO

	# Build a single coherent ArrayMesh with 6 px bleed into solid walls/floor (z_index=-1 behind terrain)
	# so displaced marching-squares terrain never leaves a visual gap at the shore.
	const WALL_BLEED := 6.0
	var verts := PackedVector2Array()
	var idxs := PackedInt32Array()
	verts.resize(queue.size() * 4)
	idxs.resize(queue.size() * 6)
	var rows := {}
	var air_above := {}
	var v_i := 0
	var idx_i := 0
	for cell in queue:
		var gx := cell.x
		var gy := cell.y
		var left_pad := WALL_BLEED if not bool(is_raw_air.call(gx - 1, gy)) else 0.0
		var right_pad := WALL_BLEED if not bool(is_raw_air.call(gx + 1, gy)) else 0.0
		var above_air: bool = bool(is_raw_air.call(gx, gy - 1))
		air_above[cell] = above_air
		var top_pad := WALL_BLEED if not above_air else 0.0
		var bot_pad := WALL_BLEED if not bool(is_raw_air.call(gx, gy + 1)) else 0.0

		var x0 := float(gx) * FLOOD_CELL - left_pad
		var x1 := float(gx + 1) * FLOOD_CELL + right_pad
		var y0 := maxf(actual_top_y, float(gy) * FLOOD_CELL) - top_pad
		var y1 := float(gy + 1) * FLOOD_CELL + bot_pad

		verts[v_i] = Vector2(x0, y0)
		verts[v_i + 1] = Vector2(x1, y0)
		verts[v_i + 2] = Vector2(x1, y1)
		verts[v_i + 3] = Vector2(x0, y1)
		idxs[idx_i] = v_i
		idxs[idx_i + 1] = v_i + 1
		idxs[idx_i + 2] = v_i + 2
		idxs[idx_i + 3] = v_i
		idxs[idx_i + 4] = v_i + 2
		idxs[idx_i + 5] = v_i + 3
		v_i += 4
		idx_i += 6

		if not rows.has(gy):
			rows[gy] = []
		(rows[gy] as Array).append(gx)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idxs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat := ShaderMaterial.new()
	mat.shader = load(WATER_SHADER) as Shader
	mat.set_shader_parameter(&"shallow_color", Color(0.24, 0.72, 0.78, 0.56))
	mat.set_shader_parameter(&"deep_color", Color(0.12, 0.44, 0.52, 0.66))
	mat.set_shader_parameter(&"meniscus_color", Color("#BCEEF2"))
	mat.set_shader_parameter(&"water_level_y", actual_top_y)
	mat.set_shader_parameter(&"flow_dir", flood.flow_velocity)

	var mesh_inst := MeshInstance2D.new()
	mesh_inst.name = "WaterMesh"
	mesh_inst.mesh = mesh
	mesh_inst.material = mat
	flood.add_child(mesh_inst)

	# Run-length RectangleShape2D collision strips per flooded row
	var row_runs := {}
	var row_shapes := {}
	for gy_key in rows.keys():
		var gy: int = int(gy_key)
		var xs: Array = rows[gy]
		xs.sort()
		var runs: Array[Vector2i] = []
		var shapes: Array[CollisionShape2D] = []
		var run_start: int = int(xs[0])
		var run_end: int = run_start
		for i in range(1, xs.size() + 1):
			if i < xs.size() and int(xs[i]) == run_end + 1:
				run_end = int(xs[i])
			else:
				runs.append(Vector2i(run_start, run_end))
				var rect := RectangleShape2D.new()
				rect.size = Vector2(float(run_end - run_start + 1) * FLOOD_CELL, FLOOD_CELL)
				var cs := CollisionShape2D.new()
				cs.shape = rect
				cs.position = Vector2(float(run_start + run_end + 1) * 0.5 * FLOOD_CELL, (float(gy) + 0.5) * FLOOD_CELL)
				flood.add_child(cs)
				shapes.append(cs)
				if i < xs.size():
					run_start = int(xs[i])
					run_end = run_start
		row_runs[gy] = runs
		row_shapes[gy] = shapes

	var meniscus := Node2D.new()
	meniscus.name = "MeniscusContainer"
	flood.add_child(meniscus)

	add_child(flood)

	_rain_flood_node = flood
	_rain_flood_mat = mat
	_rain_flood_meniscus = meniscus
	_rain_flood_row_runs = row_runs
	_rain_flood_basin_rows = clean_basin_rows
	_rain_flood_row_shapes = row_shapes
	_rain_flood_air_above = air_above
	_rain_flood_cells = queue
	_rain_flood_stream_cells = stream_cells
	_rain_flood_has_spill = has_spill
	_rain_flood_spill_pos = Vector2((float(spill_gx) + 0.5) * FLOOD_CELL, spill_y)
	_rain_flood_basin_width = basin_width_px
	_rain_flood_top_y = actual_top_y
	_rain_flood_bottom_y = float(max_gy + 1) * FLOOD_CELL
	_rain_flood_level_y = actual_top_y
	_rain_flood_timer = 28.0
	_rain_flood_draining = false
	_rain_flood_drain_elapsed = 0.0
	_rebuild_rain_flood_meniscus(actual_top_y)
	EventBus.rain_flood_triggered.emit()
	return true


func _clear_rain_flood() -> void:
	if _rain_flood_node != null and is_instance_valid(_rain_flood_node):
		_rain_flood_node.queue_free()
	_rain_flood_node = null
	_rain_flood_mat = null
	_rain_flood_meniscus = null
	_rain_flood_row_shapes.clear()
	_rain_flood_row_runs.clear()
	_rain_flood_basin_rows.clear()
	_rain_flood_air_above.clear()
	_rain_flood_cells.clear()
	_rain_flood_stream_cells.clear()
	_rain_flood_has_spill = false
	_rain_flood_basin_width = 0.0


func _rebuild_rain_flood_meniscus(level_y: float) -> void:
	if _rain_flood_meniscus == null or not is_instance_valid(_rain_flood_meniscus):
		return
	for ch in _rain_flood_meniscus.get_children():
		_rain_flood_meniscus.remove_child(ch)
		ch.queue_free()
	var gy := floori(level_y / FLOOD_CELL)
	if not _rain_flood_row_runs.has(gy):
		if _rain_flood_row_runs.has(gy + 1):
			gy = gy + 1
		else:
			return
	var runs: Array = _rain_flood_row_runs[gy]
	var men_col := Color("#BCEEF2")
	for r in runs:
		var rv: Vector2i = r
		# Emit line segments only where cell above is air (free water-air surface)
		var sub_start := -1
		for gx in range(rv.x, rv.y + 2):
			var is_free := false
			if gx <= rv.y:
				is_free = bool(_rain_flood_air_above.get(Vector2i(gx, gy), false))
			if is_free and sub_start == -1:
				sub_start = gx
			elif not is_free and sub_start != -1:
				var sub_end := gx - 1
				_emit_flood_meniscus_segment(sub_start, sub_end, level_y, men_col)
				sub_start = -1


func _emit_flood_meniscus_segment(gx0: int, gx1: int, level_y: float, col: Color) -> void:
	var x0 := float(gx0) * FLOOD_CELL - 3.0
	var x1 := float(gx1 + 1) * FLOOD_CELL + 3.0
	var span := x1 - x0
	var steps := maxi(4, int(roundf(span / FLOOD_CELL)))
	var pts := PackedVector2Array()
	var is_narrow := span < 90.0
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var px := lerpf(x0, x1, u)
		var y_off := 0.0
		if is_narrow:
			# Subtle convex capillary bulge (+2 px) in narrow cavity
			y_off = -2.0 * sin(u * PI)
		else:
			# Concave meniscus at hydrophilic moss walls (+2.2 px at walls, flat calm center)
			var edge_t := absf(u * 2.0 - 1.0)
			y_off = -2.2 * edge_t * edge_t * edge_t
		pts.append(Vector2(px, level_y + y_off))
	var line := Line2D.new()
	line.points = pts
	line.default_color = col
	line.width = 1.0
	line.antialiased = false
	_rain_flood_meniscus.add_child(line)


func _update_rain_flood(delta: float) -> void:
	if _rain_flood_node == null or not is_instance_valid(_rain_flood_node):
		_rain_flood_node = null
		return
	if not _rain_flood_draining:
		_rain_flood_timer -= delta
		if _rain_flood_timer <= 0.0:
			_rain_flood_draining = true
			_rain_flood_drain_elapsed = 0.0
	else:
		_rain_flood_drain_elapsed += delta
		var t := clampf(_rain_flood_drain_elapsed / 4.0, 0.0, 1.0)
		_rain_flood_level_y = lerpf(_rain_flood_top_y, _rain_flood_bottom_y, t)
		_rain_flood_node.water_level_y = _rain_flood_level_y
		if _rain_flood_mat != null:
			_rain_flood_mat.set_shader_parameter(&"water_level_y", _rain_flood_level_y)
		var to_erase: Array[int] = []
		for gy_key in _rain_flood_row_shapes.keys():
			var gy: int = int(gy_key)
			if float(gy + 1) * FLOOD_CELL <= _rain_flood_level_y:
				for cs in _rain_flood_row_shapes[gy]:
					if is_instance_valid(cs):
						(cs as Node).queue_free()
				to_erase.append(gy)
		for gy in to_erase:
			_rain_flood_row_shapes.erase(gy)
		_rebuild_rain_flood_meniscus(_rain_flood_level_y)
		if t >= 1.0:
			_clear_rain_flood()


## Dobudowuje najblizszy niedokonczony chunk, w limicie czasu na klatke.
func _stream_chunks(pc: int) -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < FRAME_BUDGET_USEC:
		var best: TerrainChunk = null
		var best_d := 1 << 30
		for c in chunks:
			var ch: TerrainChunk = chunks[c]
			if not ch.is_done() and absi(int(c) - pc) < best_d:
				best_d = absi(int(c) - pc)
				best = ch
		if best == null:
			return
		best.advance()


func _follow_camera() -> void:
	var px := player.global_position.x
	if light_shafts != null:
		(light_shafts as Node2D).global_position.x = px - 840.0
	for n in ["ThicketDustParticles", "CanopyPollenParticles"]:
		var p := get_node_or_null(n) as Node2D
		if p != null:
			p.global_position.x = px


func _build_far_backdrop() -> void:
	# dalekie sylwety pedow i duze liscie na pierwszym planie: powtarzane w nieskonczonosc przez Parallax2D
	var bd := MossBackdropGenerator.new()
	bd.name = "FarBackdrop"
	bd.parallax_only = true
	bd.world_rect = Rect2(0.0, 0.0, 900.0, 760.0)
	bd.generator_seed = int(WorldGen.hash2(world_seed, 1, 4107))
	add_child(bd)
	var back := $BackParallax as Parallax2D
	back.repeat_size = Vector2(900.0 * 1.0, 0.0)
	var fore := $ForeParallax as Parallax2D
	fore.repeat_size = Vector2(900.0 * 1.2 + 320.0, 0.0)
	fore.repeat_times = 5


func _make_seed_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	_seed_label = Label.new()
	_seed_label.text = "Seed: %d  [F5] new world" % world_seed
	_seed_label.add_theme_font_size_override("font_size", 8)
	_seed_label.position = Vector2(30, 4)
	layer.add_child(_seed_label)
	_seed_label.tree_exited.connect(func(): layer.queue_free())
