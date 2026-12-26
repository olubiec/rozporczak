extends Node
## Zrzuty miejsc i okien z uwag gracza: norka, zielnik, mapa, komory, cysta, deszcz.
##   godot --path . res://tools/dev/FeedbackShots.tscn -- <prefiks> [seed] [co,co]

var _prefix := ""
var _w: InfiniteMoss


func _ready() -> void:
	_run.call_deferred()


func _snap(n: String, frames := 10) -> void:
	for i in frames:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [_prefix, n])


func _go(p: Vector2) -> void:
	_w.player.global_position = p
	_w.player.velocity = Vector2.ZERO
	_w.player.hydration = 100.0
	_w.player.smooth_camera.sync_to_target()
	for i in 30:
		await get_tree().process_frame


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	_prefix = a[0]
	var what := a[2].split(",") if a.size() > 2 else PackedStringArray(["home", "burrow", "herbarium", "map", "chambers", "cyst", "rain"])
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = int(a[1]) if a.size() > 1 else 7
	_w = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(_w)
	_w.refresh_view(true)
	while _w.chunks.values().any(func(c: TerrainChunk) -> bool: return not c.is_done()):
		await get_tree().process_frame
	var map: MapScreen = get_tree().get_first_node_in_group(&"map_screen")
	var menu: GameMenu = _w.get_node("HUD/GameMenu")
	if "home" in what:
		await _snap("home", 30)
	if "burrow" in what:
		GameState.pantry[&"diatom"] = 6
		GameState.pantry[&"algae"] = 3
		EventBus.burrow_menu_requested.emit()
		await _snap("burrow", 20)
		((_w.get_node("HUD").get("_burrow_menu")) as BurrowMenu)._try_molt()
		await _snap("burrow_how", 30)
		(_w.get_node("HUD").get("_burrow_menu") as BurrowMenu).close()
	if "herbarium" in what:
		for c in Herbarium.CARDS:
			GameState.herbarium[c[0]] = 1
		for id: StringName in [&"algae", &"diatom", &"molt", &"rain"]:
			GameState.herbarium_new[id] = true
		await _snap("hud_new", 40)
		menu.open(&"pause")
		await _snap("pause_new", 10)
		menu.open(&"herbarium")
		await _snap("herbarium", 20)
		var page := menu.find_children("*", "HerbariumPage", true, false)[0] as HerbariumPage
		GameState.herbarium.erase(&"cyst")
		page.pick(Herbarium.index_of(&"shelter"))
		await _snap("herbarium_mid", 5)
		GameState.herbarium.erase(&"rain")
		menu.close()
	if "map" in what:
		for k in 60:
			map.reveal(_w.player.global_position + Vector2(k * 9 - 200, sin(k * 0.3) * 60 + k))
		map.open()
		await _snap("map", 20)
		map._zoom = 1
		await _snap("map_mid", 6)
		map._zoom = 0
		await _snap("map_far", 6)
		map.close()
	if "chambers" in what:
		for c in _w.gen.stamps.chambers:
			await _go(c.center + Vector2(0, 4))
			await _snap("chamber%d" % c.id)
	if "cyst" in what:
		for n in get_tree().get_nodes_in_group(&"falls"):
			if n is SilicaCyst:
				await _go((n as Node2D).global_position + Vector2(-14, 0))
				await _snap("cyst")
				break
	if "rain" in what:
		WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
		for id in 1:
			await _go(_w.player.spawn_position)
			await _snap("rain", 90)
		for k: String in WaterSim._springs:
			if k.begins_with("q") and not k.begins_with("qs"):
				var id := int(WaterSim._springs[k].id)
				await _go(WaterSim.cell_to_world(Vector2i(id % WaterSim.cols, id / WaterSim.cols)))
				await _snap("rain_deep", 60)
				break
	get_tree().quit()
