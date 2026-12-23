class_name InfiniteMoss
extends MossCrossSection
## Nieskonczony swiat z seeda. Chunki 256 px sa generowane wokol gracza i zwalniane za jego plecami.
## Seed: argument `-- seed=123` w linii polecen, Shift+F5 losuje nowy swiat, Shift+F6 restartuje ten sam (oba kasuja zapis).

const MOSS_WORLD_SHADER := "res://assets/shaders/organic_moss_world.gdshader"
const PORE_DEPTH_SHADER := "res://assets/shaders/pore_depth.gdshader"
const LOAD_RADIUS := 3
const UNLOAD_RADIUS := 6
const FRAME_BUDGET_USEC := 4500

## Ustawiane przed przeladowaniem sceny (F5/F6). 0 = losowy.
static var pending_seed: int = 0

var world_seed: int = 0
var gen: WorldGen
var chunks := {}
var terrain_material: ShaderMaterial
var _trunk_material: ShaderMaterial
var _depth_backdrop: Polygon2D
var _last_chunk_x: int = 99999
var _terrain: Node2D
var _seed_label: Label
var _seed_label_time: float = 6.0
var _locks := {}            # id -> {rect, reason, pile_only}
var _next_lock := 1
var _saved_chunk_edits := {}  # chunk x -> dane z deserialize_terrain() dla chunkow jeszcze nie zbudowanych
var _select_combo := false
var _loaded := {}           # wczytany zapis (pusty przy nowej grze)
var _save_queued := false



func _ready() -> void:
	add_to_group(&"terrain_world")
	# zapis czyta i pisze tylko prawdziwa gra (swiat jako glowna scena), nie testy i narzedzia
	if get_tree().current_scene == self and pending_seed == 0 and not _seed_from_args():
		_loaded = SaveGame.read()
	if not _loaded.is_empty():
		pending_seed = int(_loaded.seed)
		GameState.deserialize(_loaded.game)
		for k in (_loaded.terrain as Dictionary).get("chunks", {}):
			_saved_chunk_edits[int(k)] = _loaded.terrain.chunks[k]
	var saved_shelter := GameState.active_shelter_pos
	_resolve_seed()
	gen = WorldGen.new(world_seed)
	_terrain = $Terrain
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = load(MOSS_WORLD_SHADER) as Shader
	terrain_material.set_shader_parameter(&"seed_offset", float(world_seed % 97))
	_trunk_material = terrain_material.duplicate() as ShaderMaterial
	_trunk_material.set_shader_parameter(&"detail_strength", 0.0)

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
	# posadzone kepki stoja od razu (takze w chunkach jeszcze nie zbudowanych)
	for key: Vector2i in GameState.patches:
		if bool(GameState.patches[key].planted):
			add_patch(Vector2(key))
	# nowa gra: jedna wlasna kepka przy norce, ktora menisk trzyma przy zyciu
	if _loaded.is_empty() and GameState.patches.is_empty():
		var grow_x := spawn.x + 22.0
		var grow_fy := gen.floor_below(grow_x, spawn.y - 14.0)
		if grow_fy > 0.0 and absf(grow_fy - spawn.y) < 16.0:
			var home := add_patch(Vector2(grow_x, grow_fy))
			home.cap = Tuning.economy.patch_planted_cap
			home.mass = home.cap
			home._touch()

	for id in Tun.ORDER:
		var tun := Tun.new()
		tun.id = id
		tun.name = "Tun%d" % id
		tun.position = find_hollow(spawn + Tuning.world.tun_offsets[id - 1])
		$Gameplay.add_child(tun)
	$Gameplay.add_child(Residents.new())

	# woda komorkowa (C-03): cala kepka, teren probkowany leniwie
	WaterSim.attach_terrain(self, WorldGen.X_MIN, WorldGen.X_MAX, TerrainChunk.NY)
	if not _loaded.is_empty():
		WaterSim.deserialize(_loaded.water)
	WaterSim.set_focus(spawn.x)
	# woda startowa z generatora trafia do symulacji (jedna fizyka dla calej wody)
	for c in chunks:
		var ch: TerrainChunk = chunks[c]
		for k in ch.water_seeds:
			WaterSim.seed_water(k, ch.water_seeds[k])
		ch._register_springs()
	# wczytana woda juz sie ulozyla; dodatkowe kroki zmienialyby ja przy kazdym wczytaniu
	for _n in (120 if _loaded.is_empty() else 0):
		WaterSim.step()
		if WaterSim.last_max_flow < 0.001:
			break
	var water_renderer := WaterRenderer.new()
	water_renderer.name = "WaterCells"
	add_child(water_renderer)
	tree_exiting.connect(WaterSim.detach)

	_build_depth_backdrop()
	super._ready()
	_make_seed_label()
	WeatherManager.weather_seed = world_seed
	if not _loaded.is_empty():
		_restore(saved_shelter)
	# nowa gra zaczyna sie porannym deszczem; po wczytaniu woda juz jest w zapisie
	WeatherManager.begin_day(_loaded.is_empty())
	EventBus.rain_counted.connect(func(_r, _h, _g): request_save())
	EventBus.molted.connect(func(_t, _l): request_save())
	EventBus.belly_deposited.connect(func(_f): request_save())
	print("[InfiniteMoss] seed=", world_seed, " spawn=", spawn)


## Posadzona kepka w punkcie p (stan z GameState.patches, jesli jest).
func add_patch(p: Vector2) -> AlgaePatch:
	var patch := AlgaePatch.new()
	patch.planted = true
	patch.mass = 1
	patch.cap = Tuning.economy.patch_planted_cap
	patch.position = p.round()
	$Gameplay.add_child(patch)
	return patch


## Najblizsze `near` sucha komora z podloga i sufitem (deszcz nie pada prosto do srodka).
## Szuka po generatorze, wiec dziala tez w chunkach jeszcze nie zbudowanych i daje to samo po wczytaniu.
func find_hollow(near: Vector2) -> Vector2:
	var best := near
	for ring in 40:
		for k in maxi(1, ring * 8):
			var a := TAU * k / float(maxi(1, ring * 8))
			var p := (near + Vector2.from_angle(a) * ring * 8.0).round()
			p.x = clampf(p.x, WorldGen.X_MIN + 40.0, WorldGen.X_MAX - 40.0)
			p.y = clampf(p.y, 80.0, WorldGen.WORLD_H - 40.0)
			if _is_hollow(p):
				return p
	return best


func _is_hollow(p: Vector2) -> bool:
	var s := gen.surface(p.x)
	if p.y < s + 24.0:
		return false
	for o: Vector2 in [Vector2(0, -3), Vector2(-6, -4), Vector2(6, -4), Vector2(0, -10)]:
		if gen.density(p.x + o.x, p.y + o.y, s) > 0.0:
			return false
	if gen.density(p.x, p.y + 4.0, s) <= 0.0:
		return false
	for k in range(2, 7):
		if gen.density(p.x, p.y - 8.0 * k, s) > 0.0:
			return true
	return false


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


func _restore(shelter_pos: Vector2) -> void:
	var p := player as Player
	p.global_position = _loaded.pos
	p.hydration = float(_loaded.hydration)
	p.brush.deserialize(_loaded.brush)
	p._apply_boons()
	p.reset_physics_interpolation()
	if p.smooth_camera != null:
		p.smooth_camera.sync_to_target()
	if shelter_pos != Vector2.ZERO:
		GameState.set_active_shelter(shelter_pos)
	WeatherManager.great_drought_active = bool(_loaded.great_drought)
	WeatherManager.set_phase(int(_loaded.phase) as WeatherManager.WeatherPhase)
	WeatherManager.phase_timer = float(_loaded.phase_timer)


## Autozapis na koncu klatki (kilka zdarzen naraz = jeden zapis).
func request_save() -> void:
	if _save_queued or get_tree().current_scene != self:
		return
	_save_queued = true
	(func() -> void:
		_save_queued = false
		save_now()).call_deferred()


func save_now() -> void:
	if get_tree().current_scene == self:
		SaveGame.write(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_now()


func _seed_from_args() -> bool:
	return Array(OS.get_cmdline_user_args()).any(func(a: String) -> bool: return a.begins_with("seed="))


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
	# Select sam = mapa; Select trzymany + przycisk = debug wody
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.button_index == JOY_BUTTON_BACK:
			if jb.pressed:
				_select_combo = false
			elif not _select_combo:
				var map := get_tree().get_first_node_in_group(&"map_screen") as MapScreen
				if map != null:
					map.open()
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
		if event.keycode == KEY_F5 and event.shift_pressed:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			pending_seed = rng.randi_range(1, 999999999)
			SaveGame.delete()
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
		elif event.keycode == KEY_F6 and event.shift_pressed:
			pending_seed = world_seed
			SaveGame.delete()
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
	ch.trunk_material = _trunk_material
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
	_update_depth_backdrop()
	if _seed_label != null:
		_seed_label_time -= delta
		if _seed_label_time <= 0.0:
			_seed_label.queue_free()
			_seed_label = null


## Pedzel terenu w swiecie: dotyka wszystkich chunkow w zasiegu (probki na szwach sa wspolne).
## amount < 0 kopie, > 0 lepi. exclude: probki w tym prostokacie nie sa lepione (M2-E3: gracz).
## Zwraca liczbe komorek, ktore zmienily stan (+ wykopane, - zalepione).
## Systemy nie wolaja tego wprost: pedzel gracza (Brush.gd) pilnuje zasad SPEC §2.
## stats (opcjonalny Dictionary): wynik {"mass": jednostki, "mats": {material: jednostki}} dla kopania
## albo zuzyta masa dla lepienia. budget: najwiecej masy na to pociagniecie (udzwig / zapas).
func apply_brush(world_pos: Vector2, radius: float, amount: float, max_mat: int, exclude: Rect2 = Rect2(), stats: Variant = null, pile_mat: int = WorldGen.MAT_SOFT, budget: float = INF, dry_run: bool = false) -> int:
	var flipped := 0
	var st: Dictionary = stats if stats is Dictionary else {}
	var c0 := floori((world_pos.x - radius) / TerrainChunk.CHUNK_W)
	var c1 := floori((world_pos.x + radius) / TerrainChunk.CHUNK_W)
	for c in range(c0, c1 + 1):
		var ch: TerrainChunk = chunks.get(c)
		if ch != null:
			flipped += ch.apply_brush(world_pos, radius, amount, max_mat, exclude, st, pile_mat, budget, dry_run)
	if dry_run:
		return flipped
	for c in range(c0, c1 + 1):
		var ch: TerrainChunk = chunks.get(c)
		if ch != null:
			ch.rebuild_dirty()
	if flipped != 0 or float(st.get("mass", 0.0)) > 0.0:
		WaterSim.on_terrain_changed(Rect2(world_pos - Vector2(radius, radius), Vector2(radius, radius) * 2.0))
	return flipped


## Czy w kole lepienia w ktorymkolwiek nachodzacym chunku jest wolna pojemnosc (probka < MASS_UNIT).
func has_pile_room(world_pos: Vector2, radius: float, exclude: Rect2 = Rect2()) -> bool:
	var c0 := floori((world_pos.x - radius) / TerrainChunk.CHUNK_W)
	var c1 := floori((world_pos.x + radius) / TerrainChunk.CHUNK_W)
	for c in range(c0, c1 + 1):
		var ch: TerrainChunk = chunks.get(c)
		if ch != null and ch.has_pile_room(world_pos, radius, exclude):
			return true
	return false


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


## Deszcz po timelapsie (TimelapseState): woda spada do symulacji jak kazdy deszcz.
func try_spawn_rain_flood(_target_player: Player) -> bool:
	if not WaterSim.is_attached():
		return false
	WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
	return true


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


func _apply_ground_dryness(d: float) -> void:
	terrain_material.set_shader_parameter(&"dryness", d)


func _follow_camera() -> void:
	var px := player.global_position.x
	if light_shafts != null:
		(light_shafts as Node2D).global_position.x = px - 840.0
	for n in ["ThicketDustParticles", "CanopyPollenParticles"]:
		var p := get_node_or_null(n) as Node2D
		if p != null:
			p.global_position.x = px


## Glebia za siecia: jeden prostokat za kamera, warstwy splotu i paralakse liczy shader.
func _build_depth_backdrop() -> void:
	$BackParallax.visible = false
	$ForeParallax.visible = false
	_depth_backdrop = Polygon2D.new()
	_depth_backdrop.name = "PoreDepth"
	_depth_backdrop.z_index = -30
	_depth_backdrop.polygon = PackedVector2Array([Vector2(-240, -150), Vector2(240, -150), Vector2(240, 150), Vector2(-240, 150)])
	var m := ShaderMaterial.new()
	m.shader = load(PORE_DEPTH_SHADER) as Shader
	m.set_shader_parameter(&"seed_offset", float(world_seed % 97))
	_depth_backdrop.material = m
	add_child(_depth_backdrop)


func _update_depth_backdrop() -> void:
	var cam := get_viewport().get_camera_2d()
	if cam == null or _depth_backdrop == null:
		return
	var c := cam.get_screen_center_position().round()
	_depth_backdrop.global_position = c
	(_depth_backdrop.material as ShaderMaterial).set_shader_parameter(&"cam", c)


func show_seed(on: bool) -> void:
	if _seed_label != null:
		_seed_label.visible = on


func _make_seed_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	_seed_label = Label.new()
	_seed_label.text = "Seed: %d" % world_seed
	_seed_label.add_theme_font_size_override("font_size", 8)
	_seed_label.add_theme_font_override("font", load("res://assets/fonts/pixel_8px.fnt"))
	_seed_label.modulate = Color(1, 1, 1, 0.6)
	_seed_label.position = Vector2(36, 3)
	layer.add_child(_seed_label)
	_seed_label.tree_exited.connect(func(): layer.queue_free())
