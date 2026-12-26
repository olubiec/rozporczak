extends Node

var _passed: int = 0
var _failed: int = 0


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
	# 1. Test InputPrompts persistence
	var had_prefs := FileAccess.file_exists(InputPrompts.PREFS_PATH)
	var orig_mode := InputPrompts.override_mode
	InputPrompts.set_override_mode(InputPrompts.OverrideMode.PLAYSTATION, false)
	_assert(FileAccess.file_exists(InputPrompts.PREFS_PATH), "InputPrompts saves user://input_prefs.cfg")
	InputPrompts.override_mode = InputPrompts.OverrideMode.AUTO
	InputPrompts.current_device = InputPrompts.DeviceType.KEYBOARD
	InputPrompts.load_prefs()
	_assert(
		InputPrompts.override_mode == InputPrompts.OverrideMode.PLAYSTATION
		and InputPrompts.current_device == InputPrompts.DeviceType.PLAYSTATION,
		"InputPrompts restores PLAYSTATION override mode and device from user://input_prefs.cfg"
	)
	if had_prefs:
		InputPrompts.set_override_mode(orig_mode, false)
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(InputPrompts.PREFS_PATH))
		InputPrompts.override_mode = InputPrompts.OverrideMode.AUTO
		InputPrompts.current_device = InputPrompts.DeviceType.KEYBOARD

	# 2. Test InfiniteMoss seed=2 BFS rain flood + 16-anim 4-segment TardigradeSprite
	InfiniteMoss.pending_seed = 2
	var world_ps: PackedScene = load("res://src/world/InfiniteMoss.tscn")
	var world: InfiniteMoss = world_ps.instantiate() as InfiniteMoss
	get_tree().root.add_child(world)
	await get_tree().process_frame
	await get_tree().physics_frame

	_assert(world.world_seed == 2, "InfiniteMoss loaded with seed=2")
	var player: Player = world.player
	var rig: TardigradeSprite = player.rig
	_assert(rig != null, "Player rig exists")

	# 2a. Rysunek w pelnych pikselach: tekstury bez filtra, shader ciala bez wygladzania, tryby panelu testowego
	_assert(str(ProjectSettings.get_setting("display/window/stretch/mode")) == "viewport", "Stretch mode is pure pixel-art viewport")
	var body_mat := rig.body.material as ShaderMaterial
	_assert(body_mat != null and body_mat.shader.resource_path.ends_with("tardigrade_body.gdshader"), "Body uses tardigrade_body.gdshader")
	_assert(body_mat.shader.code.find("floor(UV * SIZE)") != -1, "Body shader works on whole pixels")
	for mode: StringName in TardigradeSprite.MODES:
		rig.debug_play(mode)
		for _i in 6:
			rig._process(0.05)
		var finite := true
		for q in rig.body.spine:
			finite = finite and q.is_finite() and q.length() < 32.0
		for l in rig.body.legs:
			finite = finite and Vector2(l.z, l.w).is_finite() and absf(l.z) < 32.0 and absf(l.w) < 32.0
		_assert(rig.current_anim() == mode and finite, "Pose '%s' is valid and fits the 64 px canvas" % mode)
	rig.debug_play(&"")

	# 2a-bis-cam: Check SmoothCamera pixel snapping and project snap_2d_transforms_to_pixel
	_assert(bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel", false)), "snap_2d_transforms_to_pixel is enabled in project.godot")
	var cam := player.get_node_or_null("Camera2D") as SmoothCamera
	_assert(cam != null and not cam.position_smoothing_enabled and cam.top_level, "Player uses SmoothCamera with top_level=true and native smoothing off")
	if cam != null:
		player.global_position += Vector2(13.37, -6.42)
		cam._process(0.05)
		_assert(
			is_equal_approx(cam.global_position.x, roundf(cam.global_position.x))
			and is_equal_approx(cam.global_position.y, roundf(cam.global_position.y)),
			"SmoothCamera snaps global_position strictly to integer pixels"
		)
		player.reset_to_spawn()

	# 2a-ter. Rysunek stoi prosto na siatce pikseli takze na zboczu; beczulka toczy sie o wlasnych silach
	rig.snap_to_player()
	player.update_slope_tilt(1.0, deg_to_rad(24.0), 20.0)
	rig._process(0.016)
	_assert(absf(wrapf(rig.pivot.global_rotation, -PI, PI)) < 0.01, "VisualPivot stays axis-aligned on slopes")
	player.update_slope_tilt(1.0, 0.0, 20.0)
	rig.set_curl_target(1.0)
	rig._curl = 1.0
	rig._process(0.016)
	var axis0 := rig.body.spine[12] - rig.body.spine[0]
	rig.add_roll(10.0)
	rig._process(0.016)
	_assert(rig.current_anim() == &"tun_idle" and absf(axis0.angle_to(rig.body.spine[12] - rig.body.spine[0])) > 0.5, "Rolling Tun turns the barrel around its centre")
	rig.set_curl_target(0.0)
	rig._curl = 0.0
	rig.snap_to_player()

	# 2b. Oko: widoczne w kazdej strefie, najwyrazniej w Koronie
	var eyes := []
	for zone: StringName in [&"canopy", &"thicket", &"substrate"]:
		GameState.set_strata(zone)
		rig._process(0.016)
		eyes.append(float(body_mat.get_shader_parameter(&"eye")))
	_assert(eyes[0] > eyes[1] and eyes[1] > eyes[2] and eyes[2] > 0.5, "Eye is visible in every zone, brightest light = darkest eye")

	# 2c. Deszcz po timelapsie idzie do WaterSim (jedna fizyka wody, bez starej powodzi)
	WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
	_assert(WaterSim.is_raining(), "add_rain starts WaterSim rain")
	_assert(world.get_node_or_null("RainFloodWater") == null, "No legacy RainFloodWater node")

	# 2d. Woda startowa chunkow jest w WaterSim, nie w statycznych WaterZone
	var seeded := 0
	var zones := 0
	for c_idx in range(-4, 5):
		var ch := world._make_chunk(c_idx)
		ch.build_all()
		seeded += ch.water_seeds.size()
		zones += ch.find_children("*", "WaterZone", true, false).size()
	_assert(seeded > 0 and zones == 0, "Chunk water is seeded into WaterSim (%d seeds, %d WaterZones)" % [seeded, zones])
	_assert(WaterSim.total_volume() > 1.0, "WaterSim holds generated pool water (%.1f)" % WaterSim.total_volume())
	# 2e. Podkopanie basenu z generatora: woda splywa do wykopu (jedna fizyka)
	WaterSim._rain_left = 0.0  # poranny deszcz zaslanialby to, co przeplynelo przez wykop
	WaterSim.settle()
	var pool_cell := Vector2i(-1, -1)
	for j in range(2, WaterSim.rows - 4):
		for i in range(1, WaterSim.cols - 1):
			var w := WaterSim.cell_to_world(Vector2i(i, j))
			var chk = world.chunks.get(floori(w.x / TerrainChunk.CHUNK_W))
			if chk == null or chk.stage < 2:
				continue
			if WaterSim.volume_at(w) > 0.9 and WaterSim.is_solid_cell(Vector2i(i, j + 1)) and WaterSim.is_solid_cell(Vector2i(i, j + 2)) \
					and WorldGen.is_soft_mat(world.material_at(w + Vector2(0, 12))):
				pool_cell = Vector2i(i, j)
				break
		if pool_cell.x >= 0:
			break
	_assert(pool_cell.x >= 0, "Found a generated pool cell over soft peat")
	if pool_cell.x >= 0:
		var wpos := WaterSim.cell_to_world(pool_cell)
		# tylko reczne kroki: z zegarem ich liczba zalezala od obciazenia komputera i test migotal
		WaterSim.auto_tick = false
		WaterSim.set_focus(wpos.x)
		var below_before := WaterSim.volume_in_rect(Rect2(wpos + Vector2(-24, 6), Vector2(48, 90)))
		world.apply_brush(wpos + Vector2(0, 12), 10.0, -60.0, WorldGen.MAT_SOFT)
		for _k in 40:
			WaterSim.step()
		var below_after := WaterSim.volume_in_rect(Rect2(wpos + Vector2(-24, 6), Vector2(48, 90)))
		_assert(below_after > below_before + 0.3, "Dug hole under a generated pool fills with water (%.2f -> %.2f)" % [below_before, below_after])
		WaterSim.auto_tick = true

	# 2f. Zrodla: winda wylaczona dla lift=false, a wyloty powierzchniowe sa w powietrzu blisko terenu
	var test_cell := Vector2i(-1, -1)
	for j in range(10, WaterSim.rows - 4):
		for i in range(4, WaterSim.cols - 4):
			var ok_col := true
			for dj in range(0, 4):
				if WaterSim.is_solid_cell(Vector2i(i, j - dj)):
					ok_col = false
					break
			if ok_col:
				test_cell = Vector2i(i, j)
				break
		if test_cell.x >= 0:
			break
	if test_cell.x >= 0:
		var sp_pos := WaterSim.cell_to_world(test_cell)
		for dj in range(0, 4):
			WaterSim.set_volume(Vector2i(test_cell.x, test_cell.y - dj), 1.0)
		WaterSim.add_spring("test_nolift", sp_pos, 0.0, 4, false)
		_assert(WaterSim.lift_at(sp_pos + Vector2(0, -16)) == 0.0, "Spring with lift=false gives zero lift")
		WaterSim.add_spring("test_lift", sp_pos, 0.0, 4, true)
		_assert(WaterSim.lift_at(sp_pos + Vector2(0, -16)) > 0.0, "Spring with lift=true gives positive lift in flooded column")

	var surf_checked := 0
	var surf_ok := 0
	for c_idx in world.chunks:
		var ch: TerrainChunk = world.chunks[c_idx]
		for k in ch.surface_springs:
			var out: Vector2 = ch.surface_springs[k]
			surf_checked += 1
			var is_air := not WaterSim.is_solid_cell(WaterSim.world_to_cell(out))
			var near_ground := false
			for dy in [4.0, 8.0, 12.0]:
				if world.density_smooth(out + Vector2(0.0, dy)) > 0.0:
					near_ground = true
					break
			if is_air and near_ground:
				surf_ok += 1
	if surf_checked > 0:
		_assert(surf_ok == surf_checked, "Surface spring outlets are AIR and <= 12 px above terrain (%d/%d)" % [surf_ok, surf_checked])

	# 2g. Walled spring shaft fills upwards >= 2 cells above outlet
	WaterSim.attach_grid(12, 20, Vector2.ZERO, func(i: int, j: int) -> int:
		if j == 18 or i == 3 or i == 7:
			return WorldGen.MAT_QUARTZ
		return WaterSim.AIR
	)
	var shaft_out := WaterSim.cell_to_world(Vector2i(5, 17))
	WaterSim.add_spring("test_walled", shaft_out, 60.0, 10, true)
	for _s in 200:
		WaterSim.step()
	var filled_above := 0
	for dy in range(1, 5):
		if WaterSim.volume_at(WaterSim.cell_to_world(Vector2i(5, 17 - dy))) >= 0.9:
			filled_above += 1
	_assert(filled_above >= 2, "Walled spring shaft fills >= 2 cells above outlet (%d filled)" % filled_above)

	# 2h. Blona wynurzania tylko przy prawdziwym lustrze: nie pod sufitem i nie przy bablu pod woda (M4-E11)
	WaterSim.attach_grid(12, 20, Vector2.ZERO, func(i: int, j: int) -> int:
		return WorldGen.MAT_QUARTZ if j == 18 or (j == 6 and i < 5) else WaterSim.AIR)
	for j in range(4, 18):
		for i in 12:
			if not WaterSim.is_solid_cell(Vector2i(i, j)):
				WaterSim.set_volume(Vector2i(i, j), 1.0)
	WaterSim.set_volume(Vector2i(8, 10), 0.2)
	var deep := WaterSim.cell_to_world(Vector2i(8, 14))
	_assert(absf(WaterSim.open_surface_y(deep) - WaterSim.cell * 4.0) < 0.6, "babel pod woda to nie lustro (%.1f)" % WaterSim.open_surface_y(deep))
	_assert(not is_finite(WaterSim.open_surface_y(WaterSim.cell_to_world(Vector2i(2, 14)))), "sufit nad woda to nie lustro")

	for node in world.find_children("*", "AudioStreamPlayer", true, false):
		var ap := node as AudioStreamPlayer
		ap.stop()
		ap.stream = null
	world.queue_free()
	await get_tree().process_frame
	print("FIXES RESULTS: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
