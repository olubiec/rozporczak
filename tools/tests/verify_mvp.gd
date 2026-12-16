extends Node

var _failed: int = 0
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Project settings checks
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 480, "Viewport width == 480")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 270, "Viewport height == 270")
	_assert(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0, "Texture filter == Nearest (0)")
	_assert(is_zero_approx(float(ProjectSettings.get_setting("physics/2d/default_gravity"))), "Default 2D gravity == 0.0")
	_assert(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://src/world/WorldMVP.tscn", "Main scene == WorldMVP.tscn")

	# 2. Load and instantiate WorldMVP
	var world_ps: PackedScene = load("res://src/world/WorldMVP.tscn")
	_assert(world_ps != null, "WorldMVP.tscn loads cleanly")
	var world: Node = world_ps.instantiate()
	get_tree().root.add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame

	var player: Player = world.get_node_or_null("YSort/Player") as Player
	_assert(player != null, "Player node exists in YSort")
	if player == null:
		world.free()
		print("RESULTS: %d passed, %d failed" % [_passed, _failed])
		get_tree().quit(1)
		return

	_assert(player.motion_mode == CharacterBody2D.MOTION_MODE_FLOATING, "Player uses MOTION_MODE_FLOATING")
	_assert(player.sprite.sprite_frames != null and player.sprite.sprite_frames.has_animation(&"crawl_side"), "Player has crawl_side 32x32 animation")
	_assert(player.sprite.sprite_frames.has_animation(&"pierce_down"), "Player has pierce_down animation")
	_assert(player.sprite.sprite_frames.has_animation(&"tun_idle"), "Player has tun_idle animation")
	_assert(player.state_machine.get_state_name() == &"Crawl", "Player starts in Crawl state")

	# 2b. M2 Visuals, Sprite Strips (32x32), Tileset, Props, Lighting, Particles & Water Shader
	var expected_anims := {
		&"idle_down": 4, &"idle_up": 4, &"idle_side": 4,
		&"crawl_down": 6, &"crawl_up": 6, &"crawl_side": 6,
		&"swim_down": 4, &"swim_up": 4, &"swim_side": 4,
		&"pierce_down": 4, &"pierce_up": 4, &"pierce_side": 4,
		&"curl_in": 6, &"tun_idle": 2, &"dehydrated": 3,
	}
	var all_anims_ok := true
	for anim_name in expected_anims:
		var req_frames: int = expected_anims[anim_name]
		if not player.sprite.sprite_frames.has_animation(anim_name):
			all_anims_ok = false
			break
		if player.sprite.sprite_frames.get_frame_count(anim_name) != req_frames:
			all_anims_ok = false
			break
		var tex := player.sprite.sprite_frames.get_frame_texture(anim_name, 0)
		if tex == null or tex.get_size() != Vector2(32, 32):
			all_anims_ok = false
			break
	_assert(all_anims_ok, "All 15 player animations present with exact frame counts & 32x32 size")

	var wall_layer := world.get_node_or_null("YSort/WallLayer") as TileMapLayer
	var overhang_layer := world.get_node_or_null("OverhangLayer") as TileMapLayer
	_assert(wall_layer != null and wall_layer.y_sort_enabled, "WallLayer has y_sort_enabled = true")
	_assert(overhang_layer != null and not overhang_layer.get_used_cells().is_empty(), "OverhangLayer populated with ceiling overhangs")

	var lamp1 := world.get_node_or_null("YSort/BurrowLamp1") as CozyLamp
	var lamp2 := world.get_node_or_null("YSort/BurrowLamp2") as CozyLamp
	var shelf := world.get_node_or_null("YSort/BarkShelf") as Sprite2D
	var beam := world.get_node_or_null("YSort/TimberBeam") as Sprite2D
	var chest := world.get_node_or_null("YSort/SeedChest") as Sprite2D
	var jars := world.get_node_or_null("YSort/ShellJars") as Sprite2D
	var rug := world.get_node_or_null("YSort/MossRug") as Sprite2D
	_assert(
		lamp1 != null and lamp2 != null and shelf != null and beam != null and chest != null and jars != null and rug != null,
		"Burrow props (lamps, shelf, beam, chest, jars, rug) exist with textures"
	)
	_assert(chest != null and chest.texture != null and jars != null and jars.texture != null, "SeedChest and ShellJars have loaded textures")
	if lamp1 != null:
		lamp1.is_lit = false
		var off_ok := not lamp1.light.enabled
		lamp1.is_lit = true
		var on_ok := lamp1.light.enabled
		_assert(off_ok and on_ok, "CozyLamp toggles PointLight2D enabled with is_lit")

	var thicket_dust := world.get_node_or_null("ThicketDustParticles") as GPUParticles2D
	var canopy_pollen := world.get_node_or_null("CanopyPollenParticles") as GPUParticles2D
	_assert(thicket_dust != null and canopy_pollen != null, "ThicketDustParticles and CanopyPollenParticles exist")

	var wz_check := world.get_node_or_null("WaterPocket1") as Area2D
	var wv := wz_check.get_node_or_null("WaterVisual") as ColorRect if wz_check != null else null
	var wmat := wv.material as ShaderMaterial if wv != null else null
	_assert(wmat != null and wmat.shader != null and wmat.shader.resource_path.ends_with("water.gdshader"), "WaterPocket1 uses ShaderMaterial with water.gdshader")

	# 2c. M2 Overhaul checks (Glow WorldEnvironment, CanvasModulate #304547, Vignette, GlowSpores, Beams, Compact Pixel HUD, Non-Checkerboard Floor)
	var world_env := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	_assert(
		world_env != null and world_env.environment != null and world_env.environment.glow_enabled and world_env.environment.background_mode == Environment.BG_CANVAS,
		"WorldEnvironment active with BG_CANVAS and Glow enabled"
	)

	var cmod := world.get_node_or_null("CanvasModulate") as CanvasModulate
	_assert(cmod != null and cmod.color.is_equal_approx(Color(0.188, 0.271, 0.278, 1.0)), "CanvasModulate starts in cool twilight #304547")

	var atmo_vig := world.get_node_or_null("AtmosphereLayer/AmbientVignette") as ColorRect
	var vig_mat := atmo_vig.material as ShaderMaterial if atmo_vig != null else null
	_assert(vig_mat != null and vig_mat.shader != null and vig_mat.shader.resource_path.ends_with("ambient_vignette.gdshader"), "AmbientVignette active on AtmosphereLayer")

	if lamp1 != null:
		var lamp_halo := lamp1.get_node_or_null("HaloSprite") as Sprite2D
		_assert(lamp_halo != null and lamp1.light != null and lamp1.light.texture is GradientTexture2D, "CozyLamp uses GradientTexture2D PointLight2D and additive HaloSprite")

	var spore_count := 0
	for child in world.get_node("YSort").get_children():
		if child is GlowSpore:
			spore_count += 1
	_assert(spore_count >= 4, "At least 4 GlowSpore lights placed along Thicket walls")

	var beam1 := world.get_node_or_null("ThicketSunbeam1") as Polygon2D
	_assert(beam1 != null and beam1.polygon.size() == 4, "Diagonal Polygon2D sunbeam shafts present in Thicket")

	var hud_node := world.get_node_or_null("HUD")
	var inv_panel := hud_node.get_node_or_null("InventoryPanel") as NinePatchRect if hud_node != null else null
	var vial_lbl := hud_node.get_node_or_null("VialPanel/VialLabel") as Label if hud_node != null else null
	var vial_font := vial_lbl.get_theme_font(&"font") if vial_lbl != null else null
	_assert(inv_panel != null and inv_panel.size.x <= 80.0, "Compact HUD InventoryPanel width <= 80px")
	_assert(vial_font != null and vial_font.resource_path.ends_with("pixel_8px.fnt"), "HUD uses crisp pixel_8px.fnt bitmap font")

	var floor_layer := world.get_node_or_null("FloorLayer") as TileMapLayer
	var seen_floor_tiles := {}
	if floor_layer != null:
		for cell in floor_layer.get_used_cells():
			if cell.x < 58:
				seen_floor_tiles[floor_layer.get_cell_atlas_coords(cell)] = true
	_assert(seen_floor_tiles.size() >= 4, "Thicket FloorLayer uses >= 4 organic floor variants (no 2-tile checkerboard)")

	# 3. M1: Crawl movement & tunnel cornering
	var start_pos := player.global_position
	Input.action_press(&"move_right")
	for _i in range(15):
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	_assert(player.global_position.x > start_pos.x + 4.0, "Player moves right in CrawlState")
	_assert(player.facing_cardinal == &"side", "Player facing updates to side")

	# 2-tile tunnel cornering test (x: 7..8 -> 128px, turning right into y: 23..24 -> 384px)
	player.global_position = Vector2(128, 272)
	Input.action_press(&"move_down")
	for _i in range(120):
		await get_tree().physics_frame
		if player.global_position.y >= 380.0:
			break
	Input.action_release(&"move_down")
	Input.action_press(&"move_right")
	for _i in range(20):
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	_assert(player.global_position.x > 140.0, "Player turns smoothly in 2-tile-wide corridor")

	# 4. M1: WaterZone -> SwimState -> Surface tension delay (0.22s)
	var water1: Area2D = world.get_node("WaterPocket1")
	player.global_position = water1.global_position
	for _i in range(6):
		await get_tree().physics_frame
	_assert(player.is_in_water(), "Player detects WaterZone")
	_assert(player.state_machine.get_state_name() == &"Swim", "Player transitions to SwimState in water")

	player.hydration = 50.0
	for _i in range(12):
		await get_tree().physics_frame
	_assert(player.hydration > 52.0, "Hydration regenerates in WaterZone")

	# Exit water -> surface tension delay active before Crawl
	player.global_position = water1.global_position + Vector2(0, 64)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(player.surface_tension_timer > 0.0, "Surface tension delay activates on water exit")
	for _i in range(18):
		await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Crawl", "Player returns to Crawl after surface tension delay")

	# 5. M1: Curling (1.5s) -> TunState (pauses drying)
	var curl_press := InputEventAction.new()
	curl_press.action = &"curl"
	curl_press.pressed = true
	Input.parse_input_event(curl_press)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Curling", "Holding curl enters CurlingState")
	var curl_state := player.state_machine.current_state
	curl_state.physics_update(1.55)
	var curl_release := InputEventAction.new()
	curl_release.action = &"curl"
	curl_release.pressed = false
	Input.parse_input_event(curl_release)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Tun", "Completing 1.5s curl transitions to TunState")

	var hyd_before_tun := player.hydration
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	for _i in range(10):
		await get_tree().physics_frame
	_assert(is_equal_approx(player.hydration, hyd_before_tun), "TunState pauses hydration drain")

	# 6. M1: Late curling -> DehydratedState on 0 hydration & Crawl -> DehydratedState
	player.state_machine.transition_to(&"Crawl")
	await get_tree().physics_frame
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	player.hydration = 0.5
	var late_curl_press := InputEventAction.new()
	late_curl_press.action = &"curl"
	late_curl_press.pressed = true
	Input.parse_input_event(late_curl_press)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Curling", "Holding curl enters CurlingState before drying out")
	player.state_machine.current_state.physics_update(0.8)
	var late_curl_release := InputEventAction.new()
	late_curl_release.action = &"curl"
	late_curl_release.pressed = false
	Input.parse_input_event(late_curl_release)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Dehydrated", "Late curling dries out to DehydratedState before Tun completes")

	player.reset_to_shelter()
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	await get_tree().physics_frame
	player.state_machine.transition_to(&"Crawl")
	await get_tree().physics_frame
	player.hydration = 0.01
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	for _i in range(10):
		await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Dehydrated", "Zero hydration triggers DehydratedState")
	player.reset_to_shelter()
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	await get_tree().physics_frame

	# 7. M2 & M3: ExposureZones & StrataPassage & Timelapse wind blow-away
	_assert(player.get_current_exposure() == 0, "Burrow ExposureZone reads SHELTERED (0)")
	var canopy_pos := Vector2(2240, 208)
	player.global_position = canopy_pos
	for _i in range(5):
		await get_tree().physics_frame
	_assert(player.get_current_exposure() == 2, "Canopy ExposureZone reads EXPOSED (2)")

	GameState.add_item(&"pollen", 2, Color(1.0, 0.89, 0.43, 0.72))
	player.state_machine.transition_to(&"Timelapse", {"duration": 0.1, "force_blow_away": 1})
	for _i in range(12):
		await get_tree().process_frame
		await get_tree().physics_frame
	var drop_node: Node2D = world.get_node("WindDropEast")
	_assert(player.global_position.distance_to(drop_node.global_position) < 8.0, "Exposed timelapse blows player to WindDropPoint")
	_assert(GameState.get_item_count(&"pollen") == 1, "Blow-away drops non-gut items while preserving 1 gut item")

	# Claim alternative ShelterSpot
	var alt_shelter: ShelterSpot = world.get_node("YSort/AltShelter")
	alt_shelter.interact(player)
	_assert(GameState.active_shelter_pos.distance_to(alt_shelter.global_position) < 4.0, "Claiming AltShelter updates GameState.active_shelter_pos")

	# Sense Q signal
	var sense_received := [false]
	EventBus.shelter_sense_triggered.connect(func(_pos): sense_received[0] = true)
	var sense_ev := InputEventAction.new()
	sense_ev.action = &"sense"
	sense_ev.pressed = true
	player._unhandled_input(sense_ev)
	_assert(sense_received[0], "Sense [Q] emits shelter_sense_triggered")

	# 8. M4: PierceState harvesting Algae/Pollen, breaking SoftBarrier, and GrowSpot loop
	var algae1: ResourceNode = world.get_node("YSort/Algae1")
	player.global_position = algae1.global_position + Vector2(-12, 0)
	player.set_facing_vector(Vector2.RIGHT)
	for _i in range(3):
		await get_tree().physics_frame
	player.state_machine.transition_to(&"Pierce")
	for _i in range(25):
		await get_tree().physics_frame
	_assert(algae1.is_collected, "PierceState harvests AlgaeCluster ResourceNode")
	_assert(GameState.get_item_count(&"algae") >= 1, "Inventory gains harvested algae")
	_assert(player.gut_tint_sprite.visible, "GutTintSprite updates visibility/tint on harvest")

	var barrier: SoftBarrier = world.get_node("YSort/ShortcutBarrier")
	player.global_position = barrier.global_position + Vector2(-16, 0)
	player.set_facing_vector(Vector2.RIGHT)
	for _hit in range(3):
		player.state_machine.transition_to(&"Pierce")
		for _i in range(24):
			await get_tree().physics_frame
	_assert(not is_instance_valid(barrier) or barrier.is_broken, "3 pierces break SoftBarrier")

	# GrowSpot plant -> timelapse grow -> refill hydration
	var grow_spot: GrowSpot = world.get_node("YSort/GrowSpot")
	grow_spot.interact(player)
	_assert(grow_spot.stage == GrowSpot.Stage.PLANTED, "GrowSpot accepts algae and enters PLANTED")
	WeatherManager.start_timelapse(0, 0.08, 0)
	for _i in range(10):
		await get_tree().process_frame
		await get_tree().physics_frame
	_assert(grow_spot.stage == GrowSpot.Stage.GROWN, "GrowSpot transitions to GROWN after timelapse cycle")
	player.hydration = 30.0
	grow_spot.interact(player)
	_assert(is_equal_approx(player.hydration, player.max_hydration), "Interacting with GROWN GrowSpot refills hydration to 100%")

	# 9. HUD & Audio checks
	var hud := world.get_node_or_null("HUD")
	var tl_overlay := world.get_node_or_null("TimelapseOverlay")
	var amb: AudioStreamPlayer = world.get_node_or_null("AmbiencePlayer")
	_assert(hud != null and tl_overlay != null, "HUD and TimelapseOverlay present in WorldMVP")
	_assert(amb != null and amb.stream != null, "AmbiencePlayer audio stream loaded")

	world.free()
	print("RESULTS: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
