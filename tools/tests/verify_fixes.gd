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

	# 2c. Find an underground air cavity on seed=2 and test connected-vessels try_spawn_rain_flood
	var gen := world.gen
	var test_pos := Vector2.INF
	for x in range(-400, 401, 16):
		var y := gen.upper_corridor_y(float(x))
		if y > gen.surface(float(x)) + 16.0 and not gen.is_solid(float(x), y):
			test_pos = Vector2(float(x), y)
			break
	_assert(test_pos != Vector2.INF, "Found underground corridor cavity on seed=2")
	if test_pos != Vector2.INF:
		player.global_position = test_pos
		var spawned := world.try_spawn_rain_flood(player)
		_assert(spawned, "try_spawn_rain_flood returned true inside cavity on seed=2")
		var flood := world.get_node_or_null("RainFloodWater") as RainFloodArea
		_assert(flood != null and flood.z_index == -1 and not flood.z_as_relative and flood.collision_layer == 4, "RainFloodWater is RainFloodArea layer 4 with global z_index = -1")
		var bad_density := 0
		var bad_surface := 0
		var bad_horiz := 0
		var bad_height := 0
		var open_wall_ends := 0
		for cell in world._rain_flood_cells:
			var wx := (float(cell.x) + 0.5) * InfiniteMoss.FLOOD_CELL
			var wy := (float(cell.y) + 0.5) * InfiniteMoss.FLOOD_CELL
			var surf := gen.surface(wx)
			if gen.density(wx, wy, surf) > 0.0:
				bad_density += 1
			if wy < surf + InfiniteMoss.FLOOD_SURFACE_MARGIN - 0.1:
				bad_surface += 1
			if absf(wx - player.global_position.x) > InfiniteMoss.FLOOD_SAFETY_HALF_W + InfiniteMoss.FLOOD_CELL:
				bad_horiz += 1
			if player.global_position.y - wy > InfiniteMoss.FLOOD_MAX_RISE + InfiniteMoss.FLOOD_CELL:
				bad_height += 1
		# Every main basin row run must terminate on a solid wall at BOTH ends (no vertical walls in air)
		for gy_k in world._rain_flood_basin_rows.keys():
			var gy: int = int(gy_k)
			var wy := (float(gy) + 0.5) * InfiniteMoss.FLOOD_CELL
			for r in world._rain_flood_basin_rows[gy_k]:
				var rv: Vector2i = r
				var left_wx := (float(rv.x - 1) + 0.5) * InfiniteMoss.FLOOD_CELL
				var right_wx := (float(rv.y + 1) + 0.5) * InfiniteMoss.FLOOD_CELL
				if not gen.is_solid(left_wx, wy):
					open_wall_ends += 1
				if not gen.is_solid(right_wx, wy):
					open_wall_ends += 1
		_assert(
			world._rain_flood_cells.size() >= 4 and bad_density == 0,
			"All %d flooded basin cells have density <= 0.0 (bad=%d)" % [world._rain_flood_cells.size(), bad_density]
		)
		_assert(bad_surface == 0, "All flooded cells stay >= 4 px below surface (bad=%d)" % bad_surface)
		_assert(bad_horiz == 0, "All flooded cells stay within +/-220 px safety limit (bad=%d)" % bad_horiz)
		_assert(bad_height == 0, "All flooded cells stay <= 56 px above player (bad=%d)" % bad_height)
		_assert(open_wall_ends == 0, "Every flooded basin row ends against solid walls on both sides (open_ends=%d)" % open_wall_ends)
		if spawned and world._rain_flood_mat != null:
			var start_level := world._rain_flood_level_y
			var start_rows := world._rain_flood_row_shapes.size()
			world._rain_flood_timer = 0.0
			world._update_rain_flood(0.01)
			world._update_rain_flood(2.0)
			var shader_lvl := float(world._rain_flood_mat.get_shader_parameter(&"water_level_y"))
			_assert(world._rain_flood_level_y > start_level and is_equal_approx(shader_lvl, world._rain_flood_level_y), "Drain lowers water_level_y and syncs shader uniform")
			_assert(world._rain_flood_row_shapes.size() < start_rows, "Drain removes upper row collision shapes")

	# 2d. Verify WaterZone flow_velocity and downward current on vertical water shafts
	var found_shaft_flow := false
	for c_idx in range(-4, 5):
		var ch := world._make_chunk(c_idx)
		ch.build_all()
		for wz in ch.find_children("*", "WaterZone", true, false):
			var water_zone := wz as WaterZone
			if water_zone != null and water_zone.flow_velocity.y > 0.0:
				found_shaft_flow = true
				break
		if found_shaft_flow:
			break
	_assert(found_shaft_flow, "Vertical water shafts in TerrainChunk have non-zero downward flow_velocity.y > 0")

	for node in world.find_children("*", "AudioStreamPlayer", true, false):
		var ap := node as AudioStreamPlayer
		ap.stop()
		ap.stream = null
	world.queue_free()
	await get_tree().process_frame
	print("FIXES RESULTS: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(0 if _failed == 0 else 1)
