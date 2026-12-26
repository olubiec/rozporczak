class_name InfiniteMoss
extends MossCrossSection
## Nieskonczony swiat z seeda. Chunki 256 px sa generowane wokol gracza i zwalniane za jego plecami.
## Seed: argument `-- seed=123` w linii polecen, w edytorze Shift+F5 losuje nowy swiat, Shift+F6 restartuje ten sam (oba kasuja zapis). Numer mapy stoi w pauzie.

const MOSS_WORLD_SHADER := "res://assets/shaders/organic_moss_world.gdshader"
const PORE_DEPTH_SHADER := "res://assets/shaders/pore_depth.gdshader"
const LOAD_RADIUS := 3
const UNLOAD_RADIUS := 6
## Kroki budowy trwaja ok. TerrainChunk.SLICE_USEC, wiec klatka dostaje najwyzej budzet + jeden krok.
const FRAME_BUDGET_USEC := 1500

## Ustawiane przed przeladowaniem sceny (F5/F6). 0 = losowy.
static var pending_seed: int = 0

var world_seed: int = 0
var gen: WorldGen
var chunks := {}
var terrain_material: ShaderMaterial
var _trunk_material: ShaderMaterial
var _backdrops: Array[Polygon2D] = []  # po jednym na kadr
var moments: Moments
var view: SmoothView         # null = rysowanie po staremu, na calych pikselach
var _last_chunk_x := [99999, 99999]  # osobno dla kazdego gracza
var _terrain: Node2D
var _locks := {}            # id -> {rect, reason, pile_only}
var _next_lock := 1
var _saved_chunk_edits := {}  # chunk x -> dane z deserialize_terrain() dla chunkow jeszcze nie zbudowanych
var _select_combo := false
var _select_down := false     # wcisniecie Select widziane w grze (nie to, ktorym zamknieto mape)
var _loaded := {}           # wczytany zapis (pusty przy nowej grze)
var _save_queued := false
var _shell_hint_at := -1e9
## Wersja generatora, od ktorej sa stemple. Biezaca wersja: WorldGen.LATEST.
const TERRAIN_GEN := 2
const GLOW_TEXTURE := "res://assets/sprites/vfx/radial_light.png"



func _ready() -> void:
	add_to_group(&"terrain_world")
	# zapis czyta i pisze tylko prawdziwa gra (swiat jako glowna scena), nie testy i narzedzia
	if get_tree().current_scene == self and pending_seed == 0 and not _seed_from_args():
		_loaded = SaveGame.read()
	if not Coop.incoming.is_empty():
		_loaded = Coop.incoming  # swiat gospodarza; moj zapis zostaje w slocie
		Coop.incoming = {}
	if not _loaded.is_empty():
		pending_seed = int(_loaded.seed)
		GameState.deserialize(_loaded.game)
		for k in (_loaded.terrain as Dictionary).get("chunks", {}):
			_saved_chunk_edits[int(k)] = _loaded.terrain.chunks[k]
	var old_gen := not _loaded.is_empty() and int((_loaded.terrain as Dictionary).get("gen", 1)) < TERRAIN_GEN
	var saved_shelter := GameState.active_shelter_pos
	_resolve_seed()
	gen = WorldGen.new(world_seed)
	if not _loaded.is_empty():
		# zapisany swiat zostaje przy swojej wersji: norka nie moze przeskoczyc w inne miejsce
		gen.generation = maxi(TERRAIN_GEN, int((_loaded.terrain as Dictionary).get("gen", 1)))
	_terrain = $Terrain
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = load(MOSS_WORLD_SHADER) as Shader
	terrain_material.set_shader_parameter(&"seed_offset", float(world_seed % 97))
	_trunk_material = terrain_material.duplicate() as ShaderMaterial
	_trunk_material.set_shader_parameter(&"detail_strength", 0.0)

	# start: najpierw teren pod nogami, dopiero potem logika swiata
	var spawn := gen.find_spawn()
	if old_gen:
		_drop_edits_in_stamps()
	var start_chunk := floori(spawn.x / TerrainChunk.CHUNK_W)
	for c in range(start_chunk - 1, start_chunk + 2):
		var sc := _make_chunk(c)
		if sc != null:
			sc.build_all()
	_last_chunk_x[0] = start_chunk
	# start liczony z samego generatora: kopanie przy domu nie przenosi go po wczytaniu
	spawn = _settle_spawn(spawn, true)

	player = $Gameplay/Player
	# Player._ready zdazyl zapisac jako norke swoje miejsce ze sceny: to nie jest norka
	GameState.discovered_shelters.erase(player.global_position)
	player.global_position = spawn
	player.spawn_position = spawn
	GameState.set_active_shelter(spawn)
	var shelter := (load("res://src/world/ShelterSpot.tscn") as PackedScene).instantiate() as ShelterSpot
	shelter.is_starting_shelter = true
	shelter.position = spawn + Vector2(0, 12)
	$Gameplay.add_child(shelter)
	# dom ma jeden wpis: ten od niszy, nie drugi 12 px wyzej
	if GameState.discovered_shelters.has(shelter.global_position):
		GameState.discovered_shelters.erase(spawn)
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
		var bed := _starter_bed_spot(spawn)
		if bed != Vector2.INF:
			var home := add_patch(bed)
			home.cap = Tuning.economy.patch_planted_cap
			home.mass = home.cap
			home._touch()

	start_ez.name = "HomeExposure"
	shelter.set_meta(&"zone", start_ez)
	for id in Tun.ORDER:
		var tun := Tun.new()
		tun.id = id
		tun.name = "Tun%d" % id
		tun.position = gen.stamps.chambers[id - 1].floor_point()
		$Gameplay.add_child(tun)
	_build_stamp_nodes()
	$Gameplay.add_child(Residents.new())
	var sky := DroughtSky.new()
	sky.name = "DroughtSky"
	add_child(sky)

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
	if _loaded.is_empty():
		var t0 := Time.get_ticks_msec()
		var n := WaterSim.settle_view(Tuning.feel.water_start_ms)
		print("[Water] start: %d krokow, %d ms" % [n, Time.get_ticks_msec() - t0])
	var water_renderer := WaterRenderer.new()
	water_renderer.name = "WaterCells"
	add_child(water_renderer)
	tree_exiting.connect(WaterSim.detach)

	_build_depth_backdrop()
	super._ready()
	WeatherManager.weather_seed = world_seed
	if not _loaded.is_empty():
		_restore(saved_shelter, old_gen)
	if Stamps.is_source_open():
		_start_source()
	for c in chunks:
		var ch: TerrainChunk = chunks[c]
		if ch.is_done():
			_on_chunk_ready(ch)
	_register_burrow(shelter)
	settle_objects()
	EventBus.brush_refused.connect(_on_brush_refused)
	if get_tree().current_scene == self:
		Settings.smooth_motion_changed.connect(refresh_view)
		refresh_view()
	# nowa gra zaczyna sie porannym deszczem; po wczytaniu woda juz jest w zapisie
	WeatherManager.begin_day(_loaded.is_empty())
	EventBus.rain_counted.connect(func(_r, _h, _g): request_save())
	EventBus.molted.connect(func(_t, _l): request_save())
	EventBus.belly_deposited.connect(func(_f): request_save())
	EventBus.tun_awakened.connect(func(_i): request_save())
	EventBus.night_resolved.connect(func(_r): request_save())
	add_child(FrameWatch.new(self))
	moments = Moments.new(player as Player)
	add_child(moments)
	Coop.on_world_ready(self)
	print("[InfiniteMoss] seed=", world_seed, " spawn=", spawn)


## Podloga na grzadke obok norki: kolejne przesuniecia i wysokosci startu, az cos sie znajdzie.
func _starter_bed_spot(spawn: Vector2) -> Vector2:
	for dx: float in Tuning.world.starter_bed_offsets:
		for up: float in [14.0, 8.0, 22.0]:
			var y := gen.floor_below(spawn.x + dx, spawn.y - up)
			var at := Vector2(spawn.x + dx, y)
			if y > 0.0 and absf(y - spawn.y) <= Tuning.world.starter_bed_max_step and not gen.stamps.covers(at, 8.0):
				return at
	push_warning("[InfiniteMoss] brak miejsca na startowa grzadke przy %s" % spawn)
	return Vector2.INF


## Posadzona kepka w punkcie p (stan z GameState.patches, jesli jest).
func add_patch(p: Vector2) -> AlgaePatch:
	var patch := AlgaePatch.new()
	patch.planted = true
	patch.mass = 1
	patch.cap = Tuning.economy.patch_planted_cap
	patch.position = p.round()
	$Gameplay.add_child(patch)
	return patch


## find_spawn() liczy start przed lukiem nad norka (spawn_overhang_pos), ktory potrafi go zasypac.
## Tu sprawdzamy gotowy teren: najblizsze wolne miejsce z podlozem w promieniu 64 px.
func _settle_spawn(spawn: Vector2, pristine: bool = false) -> Vector2:
	if _spawn_ok(spawn, pristine):
		return spawn
	var best := spawn
	var best_d := INF
	for dy in range(-64, 65, 4):
		for dx in range(-64, 65, 4):
			var c := spawn + Vector2(dx, dy)
			var d := Vector2(dx, dy * 1.5).length()
			if d < best_d and _spawn_ok(c, pristine):
				best_d = d
				best = c
	if best_d == INF:
		push_warning("[InfiniteMoss] brak wolnego startu przy %s" % spawn)
	return best


func _spawn_ok(p: Vector2, pristine: bool = false) -> bool:
	var dens: Callable = _gen_smooth if pristine else density_smooth
	for o: Vector2 in [Vector2(0, -5), Vector2(-10, -5), Vector2(10, -5), Vector2(0, -10), Vector2(-8, -1), Vector2(8, -1)]:
		if float(dens.call(p + o)) > 0.0:
			return false
	# podloze w zasiegu 16 px pod stopami
	for k in range(1, 5):
		if float(dens.call(p + Vector2(0, 4.0 * k))) > 0.0:
			return true
	return false


## To samo co density_smooth na swiezo zbudowanym chunku (bez edycji gracza).
func _gen_smooth(p: Vector2) -> float:
	var g := (p / TerrainChunk.CELL).floor()
	var t := p / TerrainChunk.CELL - g
	var v: Array[float] = []
	for o: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
		var q := (g + o) * TerrainChunk.CELL
		v.append(gen.density(q.x, q.y, gen.surface(q.x)))
	return lerpf(lerpf(v[0], v[1], t.x), lerpf(v[2], v[3], t.x), t.y)


func _restore(shelter_pos: Vector2, old_gen: bool) -> void:
	var p := player as Player
	p.global_position = _safe_position(_loaded.pos, old_gen)
	if old_gen and gen.stamps.covers(shelter_pos, 8.0):
		shelter_pos = p.spawn_position
	if old_gen:
		var keep := GameState.discovered_shelters.filter(func(s: Vector2) -> bool: return not gen.stamps.covers(s, 8.0))
		GameState.discovered_shelters.assign(keep)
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


## Stary zapis albo zmieniony swiat: gracz nie moze wstac w skale ani w zamknietej komorze.
func _safe_position(pos: Vector2, old_gen: bool) -> Vector2:
	var c0 := floori(pos.x / TerrainChunk.CHUNK_W)
	for c in range(c0 - 1, c0 + 2):
		var ch := _make_chunk(c)
		if ch != null:
			ch.build_all()
	var home: Vector2 = player.spawn_position
	if old_gen and gen.stamps.covers(pos, 12.0):
		return home
	if density_smooth(pos + Vector2(0, -5)) <= 0.0:
		return pos
	var free := _settle_spawn(pos)  # z edycjami gracza
	return free if _spawn_ok(free) else home


## Edycje sprzed stempli nie moga dziurawic skorup ani stawiac ziemi w komorach.
func _drop_edits_in_stamps() -> void:
	for c: int in _saved_chunk_edits:
		var d: Dictionary = _saved_chunk_edits[c]
		for part: String in ["e", "t"]:
			var cells: Dictionary = d.get(part, {})
			for k in cells.keys():
				var id := int(k)
				var at := Vector2(c * TerrainChunk.CHUNK_W + float(id / (TerrainChunk.NY + 1)) * TerrainChunk.CELL,
						float(id % (TerrainChunk.NY + 1)) * TerrainChunk.CELL)
				if gen.stamps.covers(at, 8.0):
					cells.erase(k)


# --------------------------------------------------------------------------------------
# Stemple: poswiata komor, kamien rosy i czop Zrodla
# --------------------------------------------------------------------------------------

func _build_stamp_nodes() -> void:
	var st := gen.stamps
	for c in st.chambers:
		_make_glow("ChamberGlow%d" % c.id, c.center, Color(1.0, 0.72, 0.28))
		_dim_if_awake(c.id)
	# metoda, nie lambda: polaczenie znika razem ze swiatem
	EventBus.tun_awakened.connect(_dim_if_awake)
	_make_glow("SourceGlow", st.source, Color(0.45, 0.85, 0.95))
	var stone := SpringStone.new()
	stone.name = "SourceStone"
	stone.position = st.source_outlet()
	$Gameplay.add_child(stone)
	var plug := SourcePlug.new()
	plug.name = "SourcePlug"
	plug.position = st.plug_rect().get_center() + Vector2(0, -8)
	plug.unclogged.connect(_on_source_unclogged)
	$Gameplay.add_child(plug)


## Poswiata nad terenem (z = 20), wiec przebija przez filc i widac ja z daleka. Bez logiki na klatke.
func _make_glow(node_name: String, at: Vector2, col: Color) -> void:
	var glow := Sprite2D.new()
	glow.name = node_name
	glow.texture = load(GLOW_TEXTURE)
	glow.position = at
	glow.z_index = 20
	glow.scale = Vector2.ONE * (Tuning.world.chamber_glow_px / glow.texture.get_width())
	glow.modulate = Color(col, Tuning.world.chamber_glow_alpha)
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	glow.material = m
	$Gameplay.add_child(glow)
	var tw := glow.create_tween().set_loops()
	tw.tween_property(glow, "self_modulate:a", 0.55, 1.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(glow, "self_modulate:a", 1.0, 1.8).set_trans(Tween.TRANS_SINE)


func _dim_if_awake(id: int) -> void:
	var glow := get_node_or_null("Gameplay/ChamberGlow%d" % id) as Sprite2D
	if glow != null and bool((GameState.tuns.get(id, {}) as Dictionary).get("awake", false)):
		glow.modulate.a = Tuning.world.chamber_glow_alpha * 0.35


func _on_source_unclogged() -> void:
	open_source()
	request_save()


## Czop pekl (tu albo u gospodarza): rura pusta, zrodlo bije.
func open_source() -> void:
	var r := gen.stamps.plug_rect()
	for c in range(floori(r.position.x / TerrainChunk.CHUNK_W), floori(r.end.x / TerrainChunk.CHUNK_W) + 1):
		var ch: TerrainChunk = chunks.get(c)
		if ch != null:
			ch.set_air(r)
	WaterSim.on_terrain_changed(r.grow(8.0))
	_start_source()
	# slup wody stoi od razu, rynny napelniaja sie same
	var out := WaterSim.world_to_cell(gen.stamps.source_outlet())
	for k in Tuning.world.source_head:
		for di in range(-1, 1):
			var cell_at := out + Vector2i(di, -k)
			if not WaterSim.is_solid_cell(cell_at):
				WaterSim.added_total += 1.0 - WaterSim.volume_at(WaterSim.cell_to_world(cell_at))
				WaterSim.set_volume(cell_at, 1.0)


func _start_source() -> void:
	WaterSim.add_spring("source", gen.stamps.source_outlet(), Tuning.world.source_rate, Tuning.world.source_head, true)


func _on_brush_refused(pos: Vector2, reason: StringName) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if reason != &"shell" or now - _shell_hint_at < Tuning.world.shell_hint_cooldown_s:
		return
	_shell_hint_at = now
	var hit := gen.stamps.seal_hit(pos, Tuning.feel.brush_radius)
	var text := "Plugged tight - something sharp could break it" if hit == 4 else "A sealed shell - your claws cannot cut felt yet"
	EventBus.float_text.emit(pos + Vector2(0, -12), text, Color("c9b79a"))


# --------------------------------------------------------------------------------------
# Przedmioty na ziemi: opadaja, gdy wykopie sie im podloze; przy norce nie da sie lepic
# --------------------------------------------------------------------------------------

func _on_chunk_ready(ch: TerrainChunk) -> void:
	var ent := ch.get_node_or_null(^"Entities")
	if ent == null:
		return
	for n in ent.get_children():
		if n is ShelterSpot:
			_register_burrow(n)
	settle_objects(Rect2(ch.position, Vector2(TerrainChunk.CHUNK_W, TerrainChunk.NY * TerrainChunk.CELL)))


func _register_burrow(s: ShelterSpot) -> void:
	var size: Vector2 = Tuning.world.burrow_nopile_size
	gen.no_pile[s.get_instance_id()] = Rect2(s.global_position + Vector2(-size.x * 0.5, 4.0 - size.y), size)


## Sprawdza przedmioty w obszarze (pusty = wszystkie). Wolane po kopaniu i po budowie chunka,
## nie co klatke.
func settle_objects(area: Rect2 = Rect2()) -> void:
	var seen := {}
	for group: StringName in [&"tuns", &"shelters", &"patches", &"food", &"falls"]:
		for n: Node2D in get_tree().get_nodes_in_group(group):
			if seen.has(n) or not is_ancestor_of(n) or n.is_queued_for_deletion():
				continue
			seen[n] = true
			var at: Vector2 = n.get_meta(&"fall_to", n.global_position)
			if not area.has_area() or area.has_point(at):
				_settle_object(n)


func _ground_under(p: Vector2, depth: int) -> bool:
	for dx: float in [-3.0, 0.0, 3.0]:
		if density_smooth(p + Vector2(dx, depth)) > 0.0:
			return true
	return false


func _settle_object(n: Node2D) -> void:
	var from := n.global_position
	for k in range(0, 7):
		if _ground_under(from, k):
			_end_fall(n)
			return
	var drop := 7
	while from.y + drop < WorldGen.WORLD_H - 2.0 and not _ground_under(from, drop):
		drop += 1
	var to := from + Vector2(0, drop - 1.5)
	if n.has_meta(&"fall_tween"):
		if (n.get_meta(&"fall_to") as Vector2).is_equal_approx(to):
			return
		(n.get_meta(&"fall_tween") as Tween).kill()
	if n is ShelterSpot:
		_move_burrow(n, n.get_meta(&"fall_to", from), to)
	var tw := n.create_tween()
	tw.tween_property(n, "global_position", to, sqrt(2.0 * (to.y - from.y) / Tuning.world.object_fall_gravity)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_end_fall.bind(n))
	n.set_meta(&"fall_tween", tw)
	n.set_meta(&"fall_to", to)


func _end_fall(n: Node2D) -> void:
	if not n.has_meta(&"fall_tween"):
		return
	(n.get_meta(&"fall_tween") as Tween).kill()
	n.remove_meta(&"fall_tween")
	n.remove_meta(&"fall_to")
	if n is ShelterSpot:
		_register_burrow(n)
		EventBus.active_shelter_changed.emit(GameState.active_shelter_pos)


## Zapamietane pozycje norki ida razem z nia (raz, na poczatku upadku).
func _move_burrow(s: ShelterSpot, from: Vector2, to: Vector2) -> void:
	for i in GameState.discovered_shelters.size():
		if GameState.discovered_shelters[i].distance_to(from) < 4.0:
			GameState.discovered_shelters[i] = to
	if GameState.active_shelter_pos.distance_to(from) < 4.0:
		GameState.active_shelter_pos = to
	# po wczytaniu norka startowa dopisuje swoje miejsce jeszcze raz: bez duplikatow
	for i in range(GameState.discovered_shelters.size() - 1, -1, -1):
		if GameState.discovered_shelters.find(GameState.discovered_shelters[i]) != i:
			GameState.discovered_shelters.remove_at(i)
	# po wczytaniu norka powstaje w miejscu z generatora i opada tam, gdzie ja zapisano
	for known in GameState.discovered_shelters:
		if known.distance_to(to) < 4.0:
			s.is_claimed = true
	if s.has_meta(&"zone"):
		(s.get_meta(&"zone") as Node2D).global_position += to - from


## Autozapis na koncu klatki (kilka zdarzen naraz = jeden zapis).
func request_save() -> void:
	if _save_queued or get_tree().current_scene != self:
		return
	_save_queued = true
	(func() -> void:
		_save_queued = false
		save_now()).call_deferred()


func save_now() -> void:
	if get_tree().current_scene == self and Coop.owns_world():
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
				_select_down = true
			elif _select_down and not _select_combo and InputMap.action_has_event(&"map", jb):
				# Select otwiera mape dopiero po puszczeniu (inaczej nie byloby skrotow); inne
				# przypisane przyciski obsluguje MapScreen od razu
				var map := get_tree().get_first_node_in_group(&"map_screen") as MapScreen
				if map != null:
					map.open()
			if not jb.pressed:
				_select_down = false
			get_viewport().set_input_as_handled()
			return
		if jb.pressed and Input.is_joy_button_pressed(jb.device, JOY_BUTTON_BACK):
			_select_combo = true
			if jb.button_index == JOY_BUTTON_B:
				_debug_unstuck()  # ratunek dla gracza, ktory utknal
			get_viewport().set_input_as_handled()
			return
	if debug_keys_on(event) and event.pressed and not event.echo:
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
	for p: Node in [player, Coop.partner]:
		if is_instance_valid(p):
			_limit_camera(p.get_node_or_null("Camera2D") as Camera2D)


func _limit_camera(cam: Camera2D) -> void:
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
	var xs: Array[float] = [player.global_position.x]
	if is_instance_valid(Coop.partner) and Coop.owns_world():
		xs.append(Coop.partner.global_position.x)
	var near: Array[int] = []
	for i in xs.size():
		var pc := floori(xs[i] / TerrainChunk.CHUNK_W)
		near.append(pc)
		if pc != _last_chunk_x[i]:
			_last_chunk_x[i] = pc
			# kepka jest skonczona (12 chunkow): chunki raz zbudowane zostaja w pamieci razem z edycjami
			for c in range(pc - LOAD_RADIUS, pc + LOAD_RADIUS + 1):
				_make_chunk(c)
	_stream_chunks(near)
	WaterSim.set_foci(xs[0], xs[-1])
	_follow_camera()
	_update_depth_backdrop()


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
		Coop.lan.brushed([world_pos, radius, amount, max_mat, exclude, pile_mat, budget])
		if amount < 0.0:
			settle_objects(Rect2(world_pos, Vector2.ZERO).grow(radius + 24.0))
	return flipped


## Edycje chunka od gospodarza (gosc mial inny teren).
func replace_edits(c: int, d: Dictionary) -> void:
	var ch: TerrainChunk = chunks.get(c)
	if ch == null:
		_saved_chunk_edits[c] = d
		return
	ch.replace_edits(d)
	WaterSim.on_terrain_changed(Rect2(ch.position, Vector2(TerrainChunk.CHUNK_W, WorldGen.WORLD_H)))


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
	if gen != null and gen.stamps != null and gen.stamps.seal_hit(center, radius) != 0:
		return &"shell"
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
	return {"seed": world_seed, "gen": gen.generation, "chunks": json}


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


func _stream_chunks(near: Array[int]) -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < FRAME_BUDGET_USEC:
		var best: TerrainChunk = null
		var best_d := 1 << 30
		for c in chunks:
			var ch: TerrainChunk = chunks[c]
			if ch.is_done():
				continue
			for pc in near:
				if absi(int(c) - pc) < best_d:
					best_d = absi(int(c) - pc)
					best = ch
		if best == null:
			return
		if best.touches_water() and WaterSim.is_busy():
			return # nastepna klatka: czekanie na krok wody zacieloby obraz
		best.advance()
		if best.is_done():
			_on_chunk_ready(best)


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


## Wlacza albo wylacza plynny obraz (Settings.smooth_motion). Testy i narzedzia wolaja to same.
func refresh_view(force_on: bool = false) -> void:
	# podzielony ekran istnieje tylko w SmoothView; bez plynnego ruchu sklada sie na calych pikselach
	var on := Settings.smooth_now() or force_on or Coop.mode == Coop.Mode.LOCAL
	var fine := Settings.smooth_now() or force_on
	var players := Coop.players()
	for p in players:
		p.smooth_camera.sub_pixel = fine
	if not on:
		if view != null:
			remove_child(view)
			view.queue_free()
			view = null
			(player as Player).smooth_camera.partner = null
			(player as Player).smooth_camera.view_size = Vector2.ZERO
		return
	if view == null:
		view = SmoothView.new(self)
		add_child(view)
	view.smooth = fine
	view.set_players(players, Coop.mode == Coop.Mode.LOCAL)


## Gracz doszedl albo odszedl.
func on_players_changed() -> void:
	var cam := (player as Player).smooth_camera
	_configure_camera_limits()
	moments.zoom_allowed = Coop.mode == Coop.Mode.SOLO
	cam.zoom = Vector2.ONE if not moments.zoom_allowed else cam.zoom
	_last_chunk_x[1] = 99999
	refresh_view(view != null and view.smooth)
	cam.sync_to_target()


## Glebia za siecia: prostokat za kamera, warstwy splotu i paralakse liczy shader.
func _build_depth_backdrop() -> void:
	$BackParallax.visible = false
	$ForeParallax.visible = false
	for i in 2:
		var b := Polygon2D.new()
		b.name = "PoreDepth%d" % i
		b.z_index = -30
		b.visible = i == 0
		b.polygon = PackedVector2Array([Vector2(-240, -150), Vector2(240, -150), Vector2(240, 150), Vector2(-240, 150)])
		b.set_meta(&"view_bits", SmoothView.backdrop_bit(i))
		var m := ShaderMaterial.new()
		m.shader = load(PORE_DEPTH_SHADER) as Shader
		m.set_shader_parameter(&"seed_offset", float(world_seed % 97))
		b.material = m
		add_child(b)
		_backdrops.append(b)


## Mapa robi zdjecie swiata: tlo za kamera nie moze na nim byc.
func show_backdrop(on: bool) -> void:
	for b in _backdrops:
		b.modulate.a = 1.0 if on else 0.0


func _update_depth_backdrop() -> void:
	var centers: Array[Vector2] = []
	if view != null:
		for f in view.frames():
			centers.append(f.get_center())
	else:
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			centers.append(cam.get_screen_center_position())
	for i in _backdrops.size():
		_backdrops[i].visible = i < centers.size()
		if i < centers.size():
			var c := centers[i].round()
			_backdrops[i].global_position = c
			(_backdrops[i].material as ShaderMaterial).set_shader_parameter(&"cam", c)
