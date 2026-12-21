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

	# 2a. Check pure pixel-art viewport mode, no shader on sprites, and all 25 anims across 3 layers
	_assert(str(ProjectSettings.get_setting("display/window/stretch/mode")) == "viewport", "Stretch mode is pure pixel-art viewport")
	var expected_anims := [
		[&"idle", 8],
		[&"crawl", 9],
		[&"swim", 6],
		[&"pierce", 6],
		[&"curl_in", 6],
		[&"tun_idle", 2],
		[&"dehydrated", 3],
		[&"rear_up", 6],
		[&"turn", 3],
		[&"reach", 3],
		[&"rehydrate", 6],
		[&"fall", 4],
		[&"crawl_arch", 9],
		[&"idle_arch", 4],
		[&"crawl_dip", 9],
		[&"idle_dip", 4],
		[&"crawl_up_gentle", 9],
		[&"idle_up_gentle", 4],
		[&"crawl_up", 9],
		[&"idle_up", 4],
		[&"crawl_up_steep", 9],
		[&"idle_up_steep", 4],
		[&"crawl_down_gentle", 9],
		[&"idle_down_gentle", 4],
		[&"crawl_down", 9],
		[&"idle_down", 4],
		[&"crawl_down_steep", 9],
		[&"idle_down_steep", 4],
		[&"tun_roll", 8],
	]
	for layer_info in [["body", rig.body], ["gut", rig.gut], ["ocellus", rig.ocellus]]:
		var lname: String = str(layer_info[0])
		var spr: AnimatedSprite2D = layer_info[1]
		if lname == "ocellus":
			_assert(spr.material == null, "ocellus has no shader material (pure pixel art)")
		else:
			var sm := spr.material as ShaderMaterial
			_assert(
				sm != null and sm.shader != null and sm.shader.resource_path.ends_with("tardigrade_water_tint.gdshader"),
				"%s uses pure color-only tardigrade_water_tint.gdshader" % lname
			)
		var sf: SpriteFrames = spr.sprite_frames
		for spec in expected_anims:
			var aname: StringName = spec[0]
			var expected_n: int = int(spec[1])
			_assert(
				sf != null and sf.has_animation(aname) and sf.get_frame_count(aname) == expected_n,
				"%s has %s (%d frames)" % [lname, String(aname), expected_n]
			)

	# 2a-bis-water: Check tardigrade_water_tint.gdshader source has zero UV deformation & compiles cleanly
	var tint_shader := load("res://assets/shaders/tardigrade_water_tint.gdshader") as Shader
	_assert(tint_shader != null and tint_shader.code.length() > 40, "tardigrade_water_tint.gdshader loads and compiles cleanly")
	_assert(
		tint_shader != null and tint_shader.code.find("UV +=") == -1 and tint_shader.code.find("UV -=") == -1 and tint_shader.code.find("VERTEX +=") == -1,
		"tardigrade_water_tint.gdshader has zero UV/vertex deformation"
	)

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

	# 2a-ter. Check pre-drawn slope pose transitions (axis-aligned, zero GPU rotation) & tun_roll
	rig.snap_to_player()
	rig.set_anim_state(&"crawl_side")
	rig.body.set_frame_and_progress(5, 0.25)
	rig.gut.set_frame_and_progress(5, 0.25)
	rig.ocellus.set_frame_and_progress(5, 0.25)
	player.update_slope_tilt(1.0, deg_to_rad(10.0), 20.0)
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	rig._apply_transform(0.016)
	_assert(rig.body.animation == &"crawl_down_gentle", "Gentle downhill +10 deg selects pre-drawn crawl_down_gentle")
	_assert(
		rig.body.frame == 5 and rig.gut.frame == 5 and rig.ocellus.frame == 5,
		"Slope transition preserves frame=5 across body/gut/ocellus"
	)
	_assert(absf(rig.pivot.global_rotation) < 0.01, "VisualPivot stays strictly axis-aligned (0 deg) on slopes")
	player.update_slope_tilt(1.0, deg_to_rad(24.0), 20.0)
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	_assert(rig.body.animation == &"crawl_down", "Medium downhill +24 deg selects pre-drawn crawl_down")
	player.update_slope_tilt(1.0, deg_to_rad(-10.0), 20.0)
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	_assert(rig.body.animation == &"crawl_up_gentle", "Gentle uphill -10 deg selects pre-drawn crawl_up_gentle")
	player.update_slope_tilt(1.0, deg_to_rad(-24.0), 20.0)
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	_assert(rig.body.animation == &"crawl_up", "Medium uphill -24 deg selects pre-drawn crawl_up")
	player.update_slope_tilt(1.0, deg_to_rad(-40.0), 20.0)
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	_assert(rig.body.animation == &"crawl_up_steep", "Steep uphill -40 deg selects pre-drawn crawl_up_steep")
	player.update_slope_tilt(1.0, 0.0, 20.0)
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	rig._slope_cooldown = 0.0
	rig._update_slope_pose()
	_assert(rig.body.animation == &"crawl", "Flat 0 deg returns to flat crawl")
	rig._curl = 1.0
	rig.set_curl_target(1.0)
	rig.add_roll(10.0)
	rig._apply_transform(0.016)
	_assert(
		rig.body.animation == &"tun_idle" and absf(rig.pivot.rotation) > 0.1,
		"Rolling Tun restores original 8-step rotation about BARREL_CENTER on tun_idle"
	)
	rig.set_curl_target(0.0)
	rig._curl = 0.0

	# 2a-bis. Check flat / arch / dip hysteresis, 0.35 s hold cooldown, and 3-layer frame sync
	rig.snap_to_player()
	rig.set_anim_state(&"crawl_side")
	rig.body.set_frame_and_progress(4, 0.35)
	rig.gut.set_frame_and_progress(4, 0.35)
	rig.ocellus.set_frame_and_progress(4, 0.35)
	rig.set_terrain_conform(0.8, 0.0, 0.0, 0.0)
	_assert(rig.body.animation == &"crawl", "Mild bump spine_bend=0.8 stays flat crawl")
	rig.set_terrain_conform(1.5, 0.0, 0.0, 0.0)
	_assert(rig.body.animation == &"crawl_arch", "spine_bend=1.5 enters crawl_arch")
	_assert(
		rig.body.frame == 4 and rig.gut.frame == 4 and rig.ocellus.frame == 4,
		"Entering crawl_arch preserves frame=4 synchronously across body/gut/ocellus"
	)
	rig.set_terrain_conform(0.0, 0.0, 0.0, 0.0)
	_assert(rig.body.animation == &"crawl_arch", "Immediate drop to 0.0 holds crawl_arch during 0.35s cooldown")
	rig._conform_cooldown = maxf(0.0, rig._conform_cooldown - 0.40)
	rig._update_conform_pose()
	_assert(rig.body.animation == &"crawl", "After 0.40s cooldown elapsed, returns to flat crawl")
	rig._conform_cooldown = maxf(0.0, rig._conform_cooldown - 0.40)
	rig.set_terrain_conform(-1.5, 0.0, 0.0, 0.0)
	_assert(rig.body.animation == &"crawl_dip", "spine_bend=-1.5 enters crawl_dip")
	rig.snap_to_player()
	rig.set_anim_state(&"idle_side")

	# 2b. Check ocellus color & alpha
	GameState.set_strata(&"canopy")
	rig._update_ocellus_modulate()
	_assert(is_equal_approx(rig.ocellus.modulate.a, 0.90), "Ocellus alpha in canopy == 0.90")
	GameState.set_strata(&"thicket")
	rig._update_ocellus_modulate()
	_assert(is_equal_approx(rig.ocellus.modulate.a, 0.72), "Ocellus alpha in thicket == 0.72")
	GameState.set_strata(&"substrate")
	rig._update_ocellus_modulate()
	_assert(is_equal_approx(rig.ocellus.modulate.a, 0.50), "Ocellus alpha in substrate == 0.50")

	# 2c. Deszcz po timelapsie idzie do WaterSim (jedna fizyka wody, bez starej powodzi)
	var spawned := world.try_spawn_rain_flood(player)
	_assert(spawned and WaterSim.is_raining(), "try_spawn_rain_flood starts WaterSim rain")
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
		WaterSim.set_focus(wpos.x)
		var below_before := WaterSim.volume_in_rect(Rect2(wpos + Vector2(-12, 6), Vector2(24, 14)))
		world.apply_brush(wpos + Vector2(0, 12), 10.0, -60.0, WorldGen.MAT_SOFT)
		for _k in 40:
			WaterSim.step()
		var below_after := WaterSim.volume_in_rect(Rect2(wpos + Vector2(-12, 6), Vector2(24, 14)))
		_assert(below_after > below_before + 0.3, "Dug hole under a generated pool fills with water (%.2f -> %.2f)" % [below_before, below_after])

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

	for node in world.find_children("*", "AudioStreamPlayer", true, false):
		var ap := node as AudioStreamPlayer
		ap.stop()
		ap.stream = null
	world.queue_free()
	await get_tree().process_frame
	print("FIXES RESULTS: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
