extends Node
## Zdjecia do ksiegi mchu, zrobione w samej grze (176x50 px): kazda rzecz stoi tam, gdzie spotka ja gracz.
##   xvfb-run godot --path . --resolution 320x180 res://tools/dev/CodexPhotos.tscn -- <katalog> [seed] [id,id]

const SIZE := Vector2i(176, 50)

var _w: InfiniteMoss
var _p: Player
var _dir := ""
var _only := PackedStringArray()


func _ready() -> void:
	_run.call_deferred()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


## at: srodek kadru w swiecie; who: gdzie stoi niesporczak (INF = poza kadrem).
func _shot(id: String, at: Vector2, who := Vector2.INF, wait := 30) -> void:
	if not _only.is_empty() and not id in _only:
		return
	_p.set_physics_process(who != Vector2.INF)
	_p.visible = who != Vector2.INF
	_p.velocity = Vector2.ZERO
	_p.hydration = _p.max_hydration
	_p.global_position = who if who != Vector2.INF else at
	_p.rig.snap_to_player()
	var cam := _p.smooth_camera
	cam.set_process(false)
	cam.set_physics_process(false)
	for i in wait:
		cam.global_position = at.round()
		cam.reset_smoothing()
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	var mid := Vector2i(im.get_width() / 2, im.get_height() / 2)
	im.get_region(Rect2i(mid - SIZE / 2, SIZE)).save_png("%s/%s.png" % [_dir, id])
	_p.set_physics_process(true)
	_p.visible = true
	print("zdjecie ", id)


func _food(id: StringName, skip := 0) -> Vector2:
	for n in get_tree().get_nodes_in_group(&"food"):
		if n.has_method(&"get_food_id") and n.call(&"get_food_id") == id and not bool(n.get(&"is_collected")) and (n as Node2D).visible:
			if skip == 0:
				return (n as Node2D).global_position
			skip -= 1
	return Vector2.INF


func _want(ids: Array) -> bool:
	return _only.is_empty() or ids.any(func(i: String) -> bool: return i in _only)


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	_dir = a[0]
	_only = a[2].split(",") if a.size() > 2 else PackedStringArray()
	DirAccess.make_dir_recursive_absolute(_dir)
	WeatherManager.auto_cycle = false
	Settings.graphics = Settings.Graphics.FULL
	InfiniteMoss.pending_seed = int(a[1]) if a.size() > 1 else 7
	_w = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(_w)
	_w.refresh_view(false)
	for c in range(WorldGen.CHUNK_MIN, WorldGen.CHUNK_MAX + 1):
		_w._make_chunk(c)
	while _w.chunks.values().any(func(c: TerrainChunk) -> bool: return not c.is_done()):
		await get_tree().process_frame
	_p = _w.player
	_w.get_node("HUD").visible = false
	for l in get_tree().get_nodes_in_group(&"hud"):
		l.set(&"visible", false)
	await _frames(30)
	var home := GameState.active_shelter_pos
	var up := Vector2(0, -12)
	if _want(["rain"]):
		WaterSim.add_rain(Tuning.world.rain_volume, 30.0)
		await _shot("rain", home + Vector2(-44, -40), Vector2.INF, 90)
		WaterSim._rain_left = 0.0
	await _shot("slide", home + Vector2(-90, -14), home + Vector2(-90, -14), 20)
	_dry_home(home)
	await _shot("home", home + Vector2(4, -14), home + Vector2(26, -6), 60)
	await _shot("you", home + Vector2(26, -12), home + Vector2(26, -6), 60)
	for f: StringName in [&"algae", &"pollen", &"diatom", &"spore"]:
		var at := _food(f, 1)
		if at != Vector2.INF:
			await _shot(f, at + Vector2(0, -8))
	if _want(["gold_pollen"]):
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
		await _shot("gold_pollen", _food(&"gold_pollen", 1) if _food(&"gold_pollen", 1) != Vector2.INF else _food(&"pollen", 1), Vector2.INF, 60)
		WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	# grzadki: zalazek, fioletowa i pelna, na ziemi przy domu
	var bed_at := home + Vector2(34, 0)
	bed_at.y = _floor(bed_at)
	for k: Array in [["seedling", 1, 0], ["violet", 5, 1], ["bed", 6, 0]]:
		if not _want([k[0]]):
			continue
		var patch: AlgaePatch = _w.call(&"add_patch", bed_at)
		patch.mass = k[1]
		patch.tint = k[2]
		patch._shown = k[1]
		await _shot(k[0], bed_at + up, bed_at + Vector2(-26, -4) if k[0] == "bed" else Vector2.INF, 40)
		patch.queue_free()
		GameState.patches.erase(patch.key())
		await _frames(2)
	if _want(["molt"]):
		var ex := Exuvia.new(1.0)
		ex.eggs = 2
		_w.add_child(ex)
		ex.global_position = bed_at
		await _shot("molt", bed_at + up, bed_at + Vector2(26, -4), 40)
		ex.queue_free()
	if _want(["hatch"]):
		GameState.colony = 3
		EventBus.colony_changed.emit(3, 0)
		await _shot("hatch", home + Vector2(4, -12), Vector2.INF, 200)
		GameState.colony = 0
		EventBus.colony_changed.emit(0, 0)
	var ch := _w.gen.stamps.chambers
	for c in ch:
		await _shot("chamber%d" % c.id, c.center)
		if _want(["tun%d" % c.id]):
			GameState.tuns = {c.id: {"awake": true, "fed": 0, "hungry": false}}
			EventBus.tun_awakened.emit(c.id)
			await _shot("tun%d" % c.id, home + Vector2(0, -12), Vector2.INF, 200)
			GameState.tuns = {}
	if _want(["friend"]):
		GameState.tuns = {1: {"awake": true, "fed": 0, "hungry": false}, 2: {"awake": true, "fed": 0, "hungry": false}, 3: {"awake": true, "fed": 0, "hungry": false}}
		EventBus.tun_awakened.emit(1)
		await _shot("friend", home + Vector2(0, -12), Vector2.INF, 240)
		GameState.tuns = {}
	await _shot("source", _w.gen.stamps.source + Vector2(0, 14))
	for n in get_tree().get_nodes_in_group(&"falls"):
		if n is SilicaCyst:
			await _shot("cyst", (n as Node2D).global_position + Vector2(0, -6))
			break
	for s in get_tree().get_nodes_in_group(&"shelters"):
		if not (s as ShelterSpot).is_active():
			await _shot("shelter", (s as Node2D).global_position + Vector2(0, -14))
			break
	if _want(["edge"]):
		var y := 420.0
		await _shot("edge", Vector2(WorldGen.X_MIN + 60.0, y))
	if _want(["spring"]):
		for n in _w.find_children("*", "SpringStone", true, false):
			WaterSim.set_focus((n as Node2D).global_position.x)
			await _shot("spring", (n as Node2D).global_position + Vector2(0, 2), Vector2.INF, 200)
			break
	WaterSim.set_focus(home.x)
	if _want(["surprise"]):
		var g := MorningGift.new()
		_w.add_child(g)
		g.global_position = bed_at
		await _shot("surprise", bed_at + up, Vector2.INF, 40)
		g.queue_free()
	await _shot("dew", home + Vector2(-10, -56), Vector2.INF, 30)
	await _shot("wind", home + Vector2(-70, -90), Vector2.INF, 30)
	if _want(["dig"]):
		var d := home + Vector2(60, 4)
		_w.apply_brush(d, 9.0, -40.0, WorldGen.MAT_SOFT)
		_w.apply_brush(d + Vector2(6, 9), 9.0, -40.0, WorldGen.MAT_SOFT)
		await _shot("dig", d + Vector2(0, 0), d + Vector2(-20, -14), 60)
	if _want(["curl", "sleep"]):
		_p.global_position = home + Vector2(26, -6)
		_p.state_machine.transition_to(&"Tun")
		await _shot("curl", home + Vector2(26, -12), home + Vector2(26, -6), 120)
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
		await _shot("sleep", home + Vector2(2, -12), home + Vector2(2, -6), 60)
		_p.state_machine.transition_to(&"Crawl")
	if _want(["drought", "last_drop"]):
		WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
		_w.dryness = 1.0
		_w._apply_ground_dryness(1.0)
		await _shot("drought", home + Vector2(70, -30), Vector2.INF, 60)
		await _shot("last_drop", home + Vector2(60, 12), home + Vector2(60, -12), 40)
	get_tree().quit()


## Na zdjeciach domu ma byc sucho i bez pylku przed wejsciem.
func _dry_home(home: Vector2) -> void:
	var c := WaterSim.world_to_cell(home)
	for j in range(c.y - 12, c.y + 12):
		for i in range(c.x - 40, c.x + 40):
			WaterSim.set_volume(Vector2i(i, j), 0.0)
	for n in get_tree().get_nodes_in_group(&"food"):
		if (n as Node2D).global_position.distance_to(home) < 90.0 and not n is AlgaePatch:
			(n as Node2D).visible = false


func _floor(at: Vector2) -> float:
	for dy in range(-20, 60):
		if _w.density_smooth(at + Vector2(0, dy)) > 0.0:
			return at.y + dy
	return at.y
