extends Node

var _failed: bool = false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		print("ASSERT FAILED: " + msg)
		_failed = true
	else:
		print("PASS: " + msg)


func _step_physics(frames: int) -> void:
	var tree := get_tree()
	for _i in range(frames):
		await tree.physics_frame


func _release_all() -> void:
	for act in [&"move_left", &"move_right", &"move_up", &"move_down", &"curl"]:
		Input.action_release(act)


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed: PackedScene = load("res://src/world/VerticalSliceMVP.tscn")
	_assert(packed != null, "VerticalSliceMVP.tscn loads")
	if packed == null:
		get_tree().quit(1)
		return

	var world: Node2D = packed.instantiate()
	add_child(world)
	await _step_physics(6)

	var player: Player = world.get_node_or_null("Player")
	var cam: Camera2D = world.get_node_or_null("FollowCamera")
	_assert(player != null, "Player present in VerticalSliceMVP")
	_assert(cam != null and cam.enabled, "FollowCamera present and enabled")
	if player == null:
		get_tree().quit(1)
		return
	if cam != null:
		_assert(cam.global_position.distance_to(player.global_position) < 2.0, "FollowCamera snaps to player at spawn")

	# 1. TileMapLayers & 3 vertical zones
	var world_tiles: TileMapLayer = world.get_node_or_null("WorldTiles")
	var bg_tiles: TileMapLayer = world.get_node_or_null("BackgroundTiles")
	_assert(world_tiles != null and bg_tiles != null, "BackgroundTiles and WorldTiles TileMapLayers present")
	if world_tiles != null:
		_assert(world_tiles.tile_set != null and world_tiles.tile_set.get_physics_layers_count() >= 1, "TileSet has physics layer")
		_assert(world_tiles.get_cell_source_id(Vector2i(14, 29)) != -1, "Middle thicket burrow floor tile present")
		_assert(world_tiles.get_cell_source_id(Vector2i(10, 49)) != -1, "Deep peat floor tile present")
		_assert(world_tiles.get_cell_source_id(Vector2i(10, 12)) != -1, "Sunlit canopy terrace tile present")

	# 2. Microscope Parallax, Lights, Particles, Ocular Overlay
	var p_deep := world.get_node_or_null("ParallaxDeepStems") as Parallax2D
	var p_mid := world.get_node_or_null("ParallaxMidLeaves") as Parallax2D
	var p_fg := world.get_node_or_null("ParallaxForegroundLeaves") as Parallax2D
	_assert(p_deep != null and p_deep.z_index == -30, "ParallaxDeepStems present at Z=-30")
	_assert(p_mid != null and p_mid.z_index == -10, "ParallaxMidLeaves present at Z=-10")
	_assert(p_fg != null and p_fg.z_index == 40, "ParallaxForegroundLeaves present at Z=40")

	var spores := world.get_node_or_null("SporeParticles") as GPUParticles2D
	var ocular := world.get_node_or_null("OcularOverlay") as CanvasLayer
	_assert(spores != null and spores.z_index == 50, "SporeParticles GPUParticles2D present at Z=50")
	_assert(ocular != null and ocular.layer == 5, "OcularOverlay present below HUD")

	var point_lights := 0
	for c in world.get_children():
		if c is PointLight2D:
			point_lights += 1
	_assert(point_lights >= 5, "PointLight2D illumination present (%d lights)" % point_lights)

	# 3. WaterZones with water.gdshader
	var water_group := world.get_node_or_null("WaterZones")
	_assert(water_group != null and water_group.get_child_count() >= 4, "WaterZones has 4 water pockets")
	if water_group != null:
		var wz := water_group.get_node_or_null("WaterBurrowPocket") as WaterZone
		var visual := wz.get_node_or_null("WaterVisual") as ColorRect if wz != null else null
		_assert(visual != null and visual.material is ShaderMaterial, "WaterZone uses water.gdshader ShaderMaterial")

	# 4. ClimbableStems & ExposureZones & WindDropPoint
	var stems := world.get_node_or_null("ClimbableStems")
	_assert(stems != null and stems.get_child_count() >= 6, "ClimbableStems connects all vertical zones")

	var exposures := world.get_node_or_null("ExposureZones")
	var seen_levels := {}
	if exposures != null:
		for ez in exposures.get_children():
			if ez is ExposureZone:
				seen_levels[ez.exposure] = true
	_assert(seen_levels.size() == 3, "ExposureZones covers SHELTERED, PARTIAL and EXPOSED")
	_assert(get_tree().get_nodes_in_group("wind_drop_points").size() >= 1, "WindDropPoint registered in group")

	# 5. Player burrow spawn, crawl, swim & climb
	var burrow_pos := player.global_position
	_assert(burrow_pos.distance_to(Vector2(216, 456)) < 16.0, "Player spawns in Starter Burrow")
	Input.action_press(&"move_right")
	await _step_physics(25)
	Input.action_release(&"move_right")
	_assert(player.global_position.x > burrow_pos.x + 10.0, "Player crawls cleanly on TileMapLayer burrow floor")

	# Test climbing Canopy Center stem
	player.global_position = Vector2(504, 440)
	player.velocity = Vector2.ZERO
	await _step_physics(4)
	Input.action_press(&"move_up")
	await _step_physics(25)
	Input.action_release(&"move_up")
	_assert(player.state_machine.get_state_name() == &"Climb", "Player climbs ClimbableStem inside VerticalSliceMVP")

	# Test swimming in WaterBurrowPocket
	player.global_position = Vector2(384, 484)
	player.velocity = Vector2.ZERO
	await _step_physics(5)
	_assert(player.state_machine.get_state_name() == &"Swim", "Player swims in WaterBurrowPocket")

	# 6. Depth lighting modulation responds to canopy vs deep peat
	var depth_mod := world.get_node("DepthModulate") as CanvasModulate
	player.global_position = Vector2(200, 140)
	for _i in range(6):
		world._process(0.2)
	var canopy_lum := depth_mod.color.get_luminance()

	player.global_position = Vector2(200, 760)
	for _i in range(6):
		world._process(0.2)
	var peat_lum := depth_mod.color.get_luminance()
	_assert(canopy_lum > peat_lum + 0.1, "DepthModulate is brighter in canopy (%.2f) than deep peat (%.2f)" % [canopy_lum, peat_lum])

	# 7. Weather tint shifts on drought
	var humid_ratio := depth_mod.color.r / maxf(0.001, depth_mod.color.b)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	for _i in range(8):
		world._process(0.2)
	var drought_ratio := depth_mod.color.r / maxf(0.001, depth_mod.color.b)
	_assert(depth_mod.color.r > depth_mod.color.b and drought_ratio > humid_ratio + 0.2, "Drought warms DepthModulate tint (R/B %.2f -> %.2f)" % [humid_ratio, drought_ratio])
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)

	_release_all()
	if _failed:
		print("M2 VERIFICATION FAILED")
		get_tree().quit(1)
	else:
		print("ALL M2 VERIFICATION CHECKS PASSED")
		get_tree().quit(0)
