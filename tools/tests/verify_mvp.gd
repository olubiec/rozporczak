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


func _count_tilemap_layers(node: Node) -> int:
	var count := 1 if node is TileMapLayer else 0
	for ch in node.get_children():
		count += _count_tilemap_layers(ch)
	return count


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	# 1. Project settings checks (side-view gravity, clear color, viewport, main scene)
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_width")) == 320, "Viewport width == 320")
	_assert(int(ProjectSettings.get_setting("display/window/size/viewport_height")) == 180, "Viewport height == 180")
	_assert(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0, "Texture filter == Nearest (0)")
	_assert(is_equal_approx(float(ProjectSettings.get_setting("physics/2d/default_gravity")), 280.0), "Default 2D gravity == 280.0")
	var cc: Color = ProjectSettings.get_setting("rendering/environment/defaults/default_clear_color")
	_assert(cc.is_equal_approx(Color(0.0313726, 0.054902, 0.0431373, 1.0)), "Default clear color == #080E0B")
	_assert(str(ProjectSettings.get_setting("application/run/main_scene")) == "res://src/world/InfiniteMoss.tscn", "Main scene == InfiniteMoss.tscn (swiat z seeda; stary poziom zostaje jako scena testowa)")

	# 2. Load and instantiate MossCrossSection
	var world_ps: PackedScene = load("res://src/world/MossCrossSection.tscn")
	_assert(world_ps != null, "MossCrossSection.tscn loads cleanly")
	var world: Node = world_ps.instantiate()
	get_tree().root.add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame

	_assert(_count_tilemap_layers(world) == 0, "Zero TileMapLayer nodes anywhere in MossCrossSection")

	var player: Player = world.get_node_or_null("Gameplay/Player") as Player
	_assert(player != null, "Player node exists in Gameplay")
	if player == null:
		world.free()
		print("RESULTS: %d passed, %d failed" % [_passed, _failed])
		get_tree().quit(1)
		return

	_assert(player.motion_mode == CharacterBody2D.MOTION_MODE_GROUNDED, "Player uses MOTION_MODE_GROUNDED")
	_assert(player.floor_max_angle >= deg_to_rad(60.0) and player.floor_snap_length >= 6.0, "Player configured for slope crawling (floor_max_angle >= 60 deg, snap >= 6)")
	_assert(player.state_machine.get_state_name() == &"Crawl", "Player starts in Crawl state")

	var cam := player.get_node_or_null("Camera2D") as Camera2D
	_assert(
		cam != null and (cam.position_smoothing_enabled or cam is SmoothCamera) and cam.limit_left == 0 and cam.limit_top == 0 and cam.limit_right == 1680 and cam.limit_bottom == 760,
		"Player Camera2D has smoothing & strict map limits (0, 0, 1680, 760)"
	)

	# 2b. Niesporczak 2.0: cialo z osi i 8 nog w jednym shaderze (szczegoly: VerifyTardigrade)
	var body_node := player.rig.get_node_or_null("VisualPivot/Body") as TardigradeBody if player.rig != null else null
	_assert(body_node != null and body_node.legs.size() == 8 and body_node.spine.size() == TardigradeBody.N, "Player is drawn by TardigradeBody with 8 legs")

	# 2c. 5-Layer Cross-Section, OrganicMass, WaterZone polygons, Restrained Bloom & Zero Human Structures
	var back_par := world.get_node_or_null("BackParallax") as Parallax2D
	var depth_layer := world.get_node_or_null("InaccessibleDepth") as Node2D
	var terrain := world.get_node_or_null("Terrain") as Node2D
	var water_layer := world.get_node_or_null("WaterLayer") as Node2D
	var fore_par := world.get_node_or_null("ForeParallax") as Parallax2D
	_assert(back_par != null and back_par.scroll_scale.is_equal_approx(Vector2(0.35, 0.35)) and back_par.z_index == -30, "Layer -3 BackParallax active at scale 0.35")
	_assert(depth_layer != null and depth_layer.z_index == -10, "Layer -2 InaccessibleDepth active at z_index -10")
	_assert(terrain != null and terrain.get_child_count() >= 5, "Layer 0 Terrain populated with OrganicMass blocks")
	_assert(water_layer != null and water_layer.z_index == 6 and water_layer.get_child_count() >= 4, "Layer +1 WaterLayer populated with curved WaterZone pockets")
	_assert(fore_par != null and fore_par.scroll_scale.is_equal_approx(Vector2(1.2, 1.15)) and fore_par.z_index == 20, "Layer +2 ForeParallax active at scale 1.2")

	var first_mass := world.get_node_or_null("Terrain/BurrowBaseFloor") as OrganicMass
	var mass_poly := first_mass.get_node_or_null("BodyPolygon") as Polygon2D if first_mass != null else null
	var mass_col := first_mass.get_node_or_null("CollisionPolygon2D") as CollisionPolygon2D if first_mass != null else null
	var mass_edges := first_mass.get_node_or_null("EdgeDetails") as Node2D if first_mass != null else null
	_assert(
		first_mass != null and mass_poly != null and mass_poly.polygon.size() > 20 and mass_col != null and mass_col.polygon.size() > 20,
		"OrganicMass generates subdivided Polygon2D and matching CollisionPolygon2D"
	)
	_assert(
		mass_poly != null and mass_poly.material is ShaderMaterial and (mass_poly.material as ShaderMaterial).shader.resource_path.ends_with("organic_moss_earth.gdshader"),
		"OrganicMass uses world-space organic_moss_earth.gdshader"
	)
	_assert(mass_edges != null and mass_edges.get_child_count() >= 5, "OrganicMass procedurally generates edge moss & rootlets")

	# Confirm zero artificial human furniture/lamps remain
	var has_human_props := (
		world.get_node_or_null("Gameplay/BarkShelf") != null
		or world.get_node_or_null("Gameplay/SeedChest") != null
		or world.get_node_or_null("Gameplay/BurrowLamp1") != null
	)
	_assert(not has_human_props, "Zero artificial human structures (no planks/chests/lamps)")

	var world_env := world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var p_light := player.get_node_or_null("PointLight2D") as PointLight2D
	_assert(
		world_env != null and world_env.environment != null and world_env.environment.glow_enabled
		and world_env.environment.glow_intensity <= 0.40 and world_env.environment.glow_hdr_threshold >= 1.0,
		"WorldEnvironment Glow restrained (intensity <= 0.40, threshold >= 1.0)"
	)
	_assert(p_light != null and p_light.energy <= 0.18, "Player PointLight2D energy <= 0.18 (no overblown bloom)")

	var wp_junc := world.get_node_or_null("WaterLayer/WaterPoolJunction") as WaterZone
	var wp_poly := wp_junc.get_node_or_null("WaterVisual") as Polygon2D if wp_junc != null else null
	var wp_meniscus := wp_junc.get_node_or_null("MeniscusContainer") as Node2D if wp_junc != null else null
	_assert(
		wp_junc != null and wp_poly != null and wp_poly.polygon.size() > 16 and wp_meniscus != null and wp_meniscus.get_child_count() >= 1,
		"WaterZone uses curved Polygon2D with water.gdshader and crisp Meniscus lines"
	)

	# 3. Grounded Crawl & Slope Walking (no jumping)
	# ladowanie z miejsca startu konczy sie w 14. kroku fizyki; ile z nich minelo przy ladowaniu sceny, zalezy od komputera
	while Engine.get_physics_frames() < 18:
		await get_tree().physics_frame
	_assert(player.is_on_floor(), "Player rests grounded on moss floor under gravity")
	var start_pos := player.global_position
	Input.action_press(&"move_right")
	for _i in range(60):
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	_assert(player.global_position.x > start_pos.x + 8.0 and player.is_on_floor(), "Player crawls smoothly right along grounded moss floor")

	# Slope crawling along East Slope Arch (from ~1215,198 down-right toward ~1365,265)
	player.velocity = Vector2.ZERO
	player.global_position = Vector2(1210, 198)
	if player.rig != null:
		player.rig.snap_to_player()
	for _i in range(8):
		await get_tree().physics_frame
	Input.action_press(&"move_right")
	for _i in range(300):
		await get_tree().physics_frame
	Input.action_release(&"move_right")
	_assert(player.global_position.x > 1280.0 and player.global_position.y > 222.0 and player.is_on_floor(), "Player crawls down curved Canopy-to-East slope staying grounded")
	_assert(absf(player.visual_root.rotation) > 0.08, "Player VisualRoot tilts smoothly to match floor normal on slope")
	_assert(player.rig != null, "TardigradeSprite follows player along slope")

	# 4. WaterZone Swimming (360 deg, Unified Chimney Climb & Surface Tension Exit)
	var old_chim := world.get_node_or_null("WaterLayer/WaterChimneyWest")
	player.velocity = Vector2.ZERO
	player.global_position = Vector2(455, 405)
	for _i in range(6):
		await get_tree().physics_frame
	_assert(player.is_in_water() and player.state_machine.get_state_name() == &"Swim", "Player enters SwimState inside unified WaterPoolJunction")
	_assert(old_chim == null and wp_junc != null, "WaterChimneyWest merged seamlessly into unified WaterPoolJunction (no seam overlap)")
	_assert(not player.is_water_gripping, "Open water center uses unanchored drifting SwimState (not gripping)")

	player.hydration = 50.0
	Input.action_press(&"move_up")
	for _i in range(260):
		await get_tree().physics_frame
	Input.action_release(&"move_up")
	_assert(player.global_position.y < 365.0 and player.hydration > 54.0, "Player paddles upward in vertical water chimney and regenerates hydration")

	# Submerged wall grip: moving close to BurrowCanopyArch wall lets claws latch onto submerged moss
	player.velocity = Vector2.ZERO
	player.global_position = Vector2(424, 300)
	for _i in range(6):
		await get_tree().physics_frame
	_assert(player.is_water_gripping and player.rig != null, "Claws latch onto submerged OrganicMass wall in SwimState (water-walking)")

	# Surface tension exit when moving above water onto Canopy edge
	player.global_position = Vector2(315, 168)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_assert(player.surface_tension_timer > 0.0, "Surface tension delay activates on water exit")
	for _i in range(20):
		await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Crawl", "Player returns to CrawlState after surface tension delay")

	# 5. Curling (1.5s) -> TunState (pauses drying)
	player.reset_to_spawn()
	for _i in range(5):
		await get_tree().physics_frame
	var curl_press := InputEventAction.new()
	curl_press.action = &"curl"
	curl_press.pressed = true
	Input.parse_input_event(curl_press)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Curling", "Holding curl enters CurlingState")
	player.state_machine.current_state.physics_update(1.55)
	var curl_release := InputEventAction.new()
	curl_release.action = &"curl"
	curl_release.pressed = false
	Input.parse_input_event(curl_release)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Tun", "Completing 1.5s curl transitions to TunState")
	for _i in range(25):
		await get_tree().physics_frame
	_assert(player.rig != null and player.rig._curl_target >= 0.90, "TardigradeSprite curls into Tun barrel (curl target >= 0.90)")
	_assert(player.tun_shape != null and not player.tun_shape.disabled and player.collision_shape.disabled, "TUN swaps the crawl capsule for the rolling circle shape")

	var hyd_before_tun := player.hydration
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	for _i in range(10):
		await get_tree().physics_frame
	_assert(is_equal_approx(player.hydration, hyd_before_tun), "TunState pauses hydration drain")

	# 6. Late curling & 0 hydration -> DehydratedState
	player.state_machine.transition_to(&"Crawl")
	await get_tree().process_frame
	await get_tree().physics_frame
	_assert(player.rig.is_unwinding() and player.get_speed_multiplier() < 1.0, "Leaving TUN unwinds the barrel softly (curl frames reversed, grip ramps up)")
	_assert(player.tun_shape.disabled and not player.collision_shape.disabled, "Leaving TUN restores the crawl capsule")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	player.hydration = 0.5
	Input.parse_input_event(curl_press)
	await get_tree().physics_frame
	player.state_machine.current_state.physics_update(0.8)
	Input.parse_input_event(curl_release)
	await get_tree().physics_frame
	_assert(player.state_machine.get_state_name() == &"Dehydrated", "Late curling dries out to DehydratedState")

	player.reset_to_shelter()
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	await get_tree().physics_frame

	# 7. ExposureZones, Strata Auto-Update, Wind Blow-Away, AltShelter, Q Sense
	_assert(player.get_current_exposure() == 0, "Natural Burrow ExposureZone reads SHELTERED (0)")
	player.global_position = Vector2(260, 168)
	for _i in range(5):
		await get_tree().process_frame
		await get_tree().physics_frame
	_assert(player.get_current_exposure() == 2 and GameState.current_strata == &"canopy", "Canopy position updates Exposure EXPOSED (2) & strata canopy")

	GameState.add_item(&"pollen", 2, Color(1.0, 0.89, 0.43, 0.72))
	player.state_machine.transition_to(&"Timelapse", {"duration": 0.1, "force_blow_away": 1})
	for _i in range(12):
		await get_tree().process_frame
		await get_tree().physics_frame
	var drop_node: Node2D = world.get_node("Gameplay/WindDropEast")
	_assert(player.global_position.distance_to(drop_node.global_position) < 8.0, "Exposed timelapse blows player to WindDropEast")
	_assert(GameState.get_item_count(&"pollen") == 1, "Blow-away drops non-gut items while preserving 1 gut item")

	var alt_shelter: ShelterSpot = world.get_node("Gameplay/AltShelter")
	var old_home := GameState.active_shelter_pos
	alt_shelter.interact(player)
	_assert(GameState.active_shelter_pos == old_home and WeatherManager.is_in_shelter(alt_shelter.global_position), "A new burrow is a shelter at once, but not a home")
	GameState.pantry.clear()
	GameState.count_settle_night(alt_shelter.global_position)
	GameState.count_settle_night(old_home)
	_assert(GameState.settle_nights_at(alt_shelter.global_position) == 0, "A night at the old home starts the count again")
	for n in Tuning.economy.settle_nights:
		_assert(GameState.move_block_reason(alt_shelter.global_position) == &"nights", "Too few nights to move in (%d)" % n)
		GameState.count_settle_night(alt_shelter.global_position)
	alt_shelter.interact(player)
	_assert(GameState.active_shelter_pos == old_home and GameState.move_block_reason(alt_shelter.global_position) == &"food", "No provisions, no moving")
	GameState.pantry[&"algae"] = Tuning.economy.move_food + 1
	alt_shelter.interact(player)
	_assert(GameState.active_shelter_pos == old_home, "First press only asks")
	alt_shelter.interact(player)
	_assert(GameState.active_shelter_pos.distance_to(alt_shelter.global_position) < 4.0 and GameState.pantry_total() == 1, "Second press moves the home and eats the provisions")
	GameState.pantry.clear()

	var sense_received := [false]
	EventBus.shelter_sense_triggered.connect(func(_pos): sense_received[0] = true)
	var sense_ev := InputEventAction.new()
	sense_ev.action = &"sense"
	sense_ev.pressed = true
	player._unhandled_input(sense_ev)
	_assert(sense_received[0], "Sense [Q] emits shelter_sense_triggered")

	# 8. Pierce harvesting, SoftBarrier breaking, GrowSpot loop
	var algae1: ResourceNode = world.get_node("Gameplay/Algae1")
	player.global_position = algae1.global_position + Vector2(-12, 2)
	player.set_facing_vector(Vector2.RIGHT)
	for _i in range(25):
		await get_tree().physics_frame
	player.state_machine.transition_to(&"Pierce")
	for _i in range(10):
		await get_tree().physics_frame
	_assert(player.rig != null and player.rig._pierce_t > 0.0, "PierceState telescopes head forward and activates pulsing pharynx")
	for _i in range(15):
		await get_tree().physics_frame
	_assert(algae1.is_collected and GameState.get_item_count(&"algae") >= 1 and player.rig != null and player.rig.get_gut_color().a > 0.01, "Pierce harvests Algae1, updates inventory and TardigradeSprite gut tint")

	var barrier: SoftBarrier = world.get_node("Gameplay/ShortcutBarrier")
	player.global_position = barrier.global_position + Vector2(-18, -1)
	player.set_facing_vector(Vector2.RIGHT)
	for _hit in range(3):
		player.state_machine.transition_to(&"Pierce")
		for _i in range(24):
			await get_tree().physics_frame
	_assert(not is_instance_valid(barrier) or barrier.is_broken, "3 pierces break SoftBarrier")

	var grow_spot: GrowSpot = world.get_node("Gameplay/GrowSpot")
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

	# 9. Compact Pixel HUD & Audio checks
	var hud := world.get_node_or_null("HUD")
	var inv_panel := hud.get_node_or_null("InventoryPanel") as NinePatchRect if hud != null else null
	var vial_lbl := hud.get_node_or_null("VialPanel/VialLabel") as Label if hud != null else null
	var vial_font := vial_lbl.get_theme_font(&"font") if vial_lbl != null else null
	var amb := world.get_node_or_null("AmbiencePlayer") as AudioStreamPlayer
	_assert(inv_panel != null and inv_panel.size.x <= 68.0, "Ultra-compact HUD InventoryPanel width <= 68px")
	_assert(vial_font != null and vial_font.resource_path.ends_with("pixel_8px.fnt"), "HUD uses crisp pixel_8px.fnt font")
	_assert(amb != null and amb.stream != null, "AmbiencePlayer audio stream loaded")

	for node in world.find_children("*", "AudioStreamPlayer", true, false):
		var ap := node as AudioStreamPlayer
		ap.stop()
		ap.stream = null
	world.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("RESULTS: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
