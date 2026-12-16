extends SceneTree

const TILE_SIZE := Vector2i(16, 16)

func _initialize() -> void:
	# Ensure smooth radial gradient texture is saved cleanly in Godot format
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(1, 1, 1, 1),
		Color(1, 1, 1, 0.52),
		Color(1, 1, 1, 0),
	])
	var rtex := GradientTexture2D.new()
	rtex.gradient = grad
	rtex.width = 128
	rtex.height = 128
	rtex.fill = GradientTexture2D.FILL_RADIAL
	rtex.fill_from = Vector2(0.5, 0.5)
	rtex.fill_to = Vector2(0.5, 0.0)
	ResourceSaver.save(rtex, "res://assets/sprites/vfx/radial_light_grad.tres")

	var tileset := _build_tileset()
	ResourceSaver.save(tileset, "res://assets/sprites/tiles/tileset_3_4.tres")
	_build_world_scene(tileset)
	print("Built tileset_3_4.tres and organic WorldMVP.tscn")
	quit(0)


func _build_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = TILE_SIZE
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1) # Layer 1: WorldSolid
	ts.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = load("res://assets/sprites/tiles/tileset_3_4.png")
	source.texture_region_size = TILE_SIZE
	ts.add_source(source, 0)

	var half := float(TILE_SIZE.x) * 0.5
	var full_poly := PackedVector2Array([
		Vector2(-half, -half),
		Vector2(half, -half),
		Vector2(half, half),
		Vector2(-half, half),
	])

	var floor_probs := {
		0: 0.38,
		1: 0.37,
		2: 0.08,
		3: 0.09,
		4: 0.08,
	}

	for y in range(3):
		for x in range(8):
			var coords := Vector2i(x, y)
			source.create_tile(coords)
			var td := source.get_tile_data(coords, 0)
			if y == 0 and floor_probs.has(x):
				td.probability = float(floor_probs[x])
			if y == 1 or (y == 2 and (x == 0 or x == 4)):
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, full_poly)
				if y == 1 and x <= 4:
					td.y_sort_origin = 6

	return ts


func _hash2(x: int, y: int) -> int:
	return ((x * 73 + y * 139) ^ (x * y * 17 + x * 11)) & 31


func _pick_thicket_floor(x: int, y: int, near_water: bool) -> Vector2i:
	var h := _hash2(x, y)
	if near_water and h < 12:
		return Vector2i(5, 0) # Damp mossy earth rim near pockets
	if h < 12:
		return Vector2i(0, 0) # Uniform quiet peat A
	elif h < 24:
		return Vector2i(1, 0) # Uniform quiet peat B
	elif h < 27:
		return Vector2i(2, 0) # Curving rootlet
	elif h < 30:
		return Vector2i(3, 0) # Small moss tuft
	return Vector2i(4, 0)     # Tiny earth pebbles


func _carve_disk(open: Dictionary, cx: float, cy: float, rx: float, ry: float, mode: String = "peat") -> void:
	var x0 := int(floor(cx - rx))
	var x1 := int(ceil(cx + rx))
	var y0 := int(floor(cy - ry))
	var y1 := int(ceil(cy + ry))
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var dx := (float(x) - cx) / rx
			var dy := (float(y) - cy) / ry
			if dx * dx + dy * dy <= 1.0:
				open[Vector2i(x, y)] = mode


func _carve_box(open: Dictionary, x0: int, y0: int, x1: int, y1: int, mode: String = "peat") -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			open[Vector2i(x, y)] = mode


func _build_world_scene(tileset: TileSet) -> void:
	var root := Node2D.new()
	root.name = "WorldMVP"
	root.set_script(load("res://src/world/WorldMVP.gd"))

	# WorldEnvironment with subtle softlight Bloom (GLOW)
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.65
	env.glow_strength = 0.85
	env.glow_bloom = 0.25
	env.glow_hdr_threshold = 0.85
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	world_env.environment = env
	root.add_child(world_env)
	world_env.owner = root

	# Cool emerald-forest twilight CanvasModulate (#304547)
	var canvas_mod := CanvasModulate.new()
	canvas_mod.name = "CanvasModulate"
	canvas_mod.color = Color(0.188, 0.271, 0.278, 1.0)
	root.add_child(canvas_mod)
	canvas_mod.owner = root

	var floor_layer := TileMapLayer.new()
	floor_layer.name = "FloorLayer"
	floor_layer.z_index = -20
	floor_layer.tile_set = tileset
	root.add_child(floor_layer)
	floor_layer.owner = root

	var ysort := Node2D.new()
	ysort.name = "YSort"
	ysort.y_sort_enabled = true
	ysort.z_index = 0
	root.add_child(ysort)
	ysort.owner = root

	var wall_layer := TileMapLayer.new()
	wall_layer.name = "WallLayer"
	wall_layer.y_sort_enabled = true
	wall_layer.tile_set = tileset
	ysort.add_child(wall_layer)
	wall_layer.owner = root

	var overhang_layer := TileMapLayer.new()
	overhang_layer.name = "OverhangLayer"
	overhang_layer.z_index = 10
	overhang_layer.tile_set = tileset
	root.add_child(overhang_layer)
	overhang_layer.owner = root

	# Carve organic, rounded, variable-width Thicket caverns & winding tunnels (58 x 34 tiles)
	var tw := 58
	var th := 34
	var open := {} # Vector2i -> String ("burrow" | "peat" | "wet")

	# 1. Rounded organic starting burrow lined with dark irregular aged bark (around x:4..11, y:11..16)
	_carve_disk(open, 7.5, 13.5, 4.3, 3.3, "burrow")
	_carve_box(open, 5, 11, 10, 15, "burrow")

	# 2. East winding tunnel pinching from 2-tile throat (y:12..13) into rounded chambers
	_carve_box(open, 10, 12, 16, 13, "peat")
	_carve_disk(open, 14.5, 11.8, 1.8, 1.5, "peat")
	# Pocket around Water #1 (center ~20.75, 13.5 -> world 332, 216)
	_carve_disk(open, 20.5, 13.5, 3.8, 3.1, "wet")
	_carve_box(open, 18, 12, 24, 15, "wet")

	# 3. Winding organic passage north to Canopy (center ~26.75, 5.25 -> world 428, 84)
	_carve_box(open, 25, 9, 27, 13, "peat")
	_carve_box(open, 26, 4, 28, 10, "peat")
	_carve_disk(open, 26.8, 6.2, 2.5, 2.2, "wet")

	# 4. Mid-east pinch & undulating gallery -> rounded WaterPocket2 chamber (center ~49.5, 20 -> world 792, 320)
	_carve_box(open, 24, 13, 34, 14, "peat")
	_carve_disk(open, 32.5, 14.0, 2.2, 1.8, "peat")
	_carve_box(open, 34, 14, 46, 15, "peat")
	_carve_disk(open, 41.0, 13.8, 2.0, 1.6, "peat")
	_carve_disk(open, 48.8, 19.8, 4.2, 4.2, "wet")
	_carve_box(open, 46, 14, 52, 24, "wet")
	_carve_disk(open, 48.0, 14.8, 3.0, 2.2, "peat")

	# 5. Rounded alternative shelter alcove lined with dark bark (around 832, 188 -> x:50..54, y:10..13)
	_carve_disk(open, 52.0, 11.6, 2.8, 2.2, "burrow")
	_carve_box(open, 50, 11, 53, 13, "burrow")

	# 6. Lower shortcut tunnel (preserves unobstructed straight walk at x:7..8, y:16..24 turning right at y:23..24 -> barrier x=23)
	_carve_box(open, 7, 15, 8, 24, "peat")
	_carve_box(open, 7, 23, 24, 24, "peat")
	_carve_box(open, 23, 22, 49, 24, "peat")
	# Soft organic alcoves along lower tunnel so it reads as natural caves
	_carve_disk(open, 14.5, 23.0, 2.2, 1.6, "peat")
	_carve_disk(open, 31.5, 23.2, 2.6, 1.7, "peat")
	_carve_disk(open, 41.0, 22.8, 2.4, 1.8, "peat")
	_carve_disk(open, 8.2, 19.2, 1.5, 1.5, "peat")

	# Fill Thicket Floor, WallLayer, and OverhangLayer without any checkerboard
	for y in range(th):
		for x in range(tw):
			var p := Vector2i(x, y)
			if open.has(p):
				var mode: String = open[p]
				var atlas := Vector2i(0, 0)
				if mode == "burrow":
					var edge := not open.has(Vector2i(x - 1, y)) or not open.has(Vector2i(x + 1, y)) or not open.has(Vector2i(x, y - 1)) or not open.has(Vector2i(x, y + 1))
					if edge:
						atlas = Vector2i(7, 2) # Moss-rimmed bark edge blending naturally into earth
					else:
						atlas = Vector2i(5 if (_hash2(x, y) < 18) else 6, 2) # Dark irregular bark
				else:
					atlas = _pick_thicket_floor(x, y, mode == "wet")
				floor_layer.set_cell(p, 0, atlas)

				if y > 0 and not open.has(Vector2i(x, y - 1)):
					var is_burrow := (mode == "burrow")
					var front_coord := Vector2i(3, 1) if is_burrow else Vector2i(_hash2(x, y) % 3, 1)
					wall_layer.set_cell(Vector2i(x, y - 1), 0, front_coord)
					if not is_burrow:
						overhang_layer.set_cell(Vector2i(x, y - 1), 0, Vector2i(1 + (_hash2(x + 3, y) % 3), 2))
			else:
				var below_open := open.has(Vector2i(x, y + 1))
				if not below_open:
					var near_open := _has_open_neighbor(open, p)
					if near_open:
						wall_layer.set_cell(p, 0, Vector2i(5 if (_hash2(x, y) < 22) else 6, 1))
					else:
						wall_layer.set_cell(p, 0, Vector2i(0 if (_hash2(x, y) < 22) else 4, 2))

	# Carve rounded sunlit Canopy clearing around x = 128..152, y = 6..20 (seamless lush moss)
	var canopy_open := {}
	_carve_disk(canopy_open, 140.0, 13.0, 12.2, 7.2, "canopy")
	_carve_box(canopy_open, 130, 8, 150, 18, "canopy")
	for y in range(4, 23):
		for x in range(126, 155):
			var p := Vector2i(x, y)
			if canopy_open.has(p):
				floor_layer.set_cell(p, 0, Vector2i(6 if (_hash2(x, y) < 20) else 7, 0))
				if not canopy_open.has(Vector2i(x, y - 1)):
					wall_layer.set_cell(Vector2i(x, y - 1), 0, Vector2i(4, 1))
			else:
				if not canopy_open.has(Vector2i(x, y + 1)):
					wall_layer.set_cell(p, 0, Vector2i(7, 1))

	# Instantiate Player inside cozy starting burrow
	var player := _add_inst(ysort, root, "res://src/player/Player.tscn", "Player", Vector2(128, 216))
	var cam := Camera2D.new()
	cam.name = "Camera2D"
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.0
	player.add_child(cam)
	cam.owner = root

	# Cozy organic bark burrow furnishings & ShelterSpot + GrowSpot
	var start_shelter := _add_inst(ysort, root, "res://src/world/ShelterSpot.tscn", "StartShelter", Vector2(104, 196))
	start_shelter.set("is_starting_shelter", true)
	start_shelter.set("shelter_label", "Stara Norka")

	_add_inst(ysort, root, "res://src/world/CozyLamp.tscn", "BurrowLamp1", Vector2(78, 192))
	_add_inst(ysort, root, "res://src/world/CozyLamp.tscn", "BurrowLamp2", Vector2(170, 196))
	_add_inst(ysort, root, "res://src/interactables/GrowSpot.tscn", "GrowSpot", Vector2(156, 224))

	_add_prop(ysort, root, "res://assets/sprites/props/moss_rug.png", "MossRug", Vector2(128, 224), -5)
	_add_prop(ysort, root, "res://assets/sprites/props/bark_shelf.png", "BarkShelf", Vector2(142, 176), 2)
	_add_prop(ysort, root, "res://assets/sprites/props/timber_beam.png", "TimberBeam", Vector2(128, 170), 12)
	_add_prop(ysort, root, "res://assets/sprites/props/timber_beam.png", "TimberBeam2", Vector2(92, 170), 12)
	_add_prop(ysort, root, "res://assets/sprites/props/bark_arch.png", "BurrowArch", Vector2(178, 196), 8)
	_add_prop(ysort, root, "res://assets/sprites/props/seed_chest.png", "SeedChest", Vector2(76, 224), 0)
	_add_prop(ysort, root, "res://assets/sprites/props/shell_jars.png", "ShellJars", Vector2(170, 228), 0)

	# Alternative shelter alcove
	var alt_shelter := _add_inst(ysort, root, "res://src/world/ShelterSpot.tscn", "AltShelter", Vector2(832, 188))
	alt_shelter.set("is_starting_shelter", false)
	alt_shelter.set("shelter_label", "Wschodni Zaulek")
	_add_inst(ysort, root, "res://src/world/CozyLamp.tscn", "AltLamp", Vector2(812, 180))
	_add_prop(ysort, root, "res://assets/sprites/props/moss_rug.png", "AltMossRug", Vector2(832, 200), -5)
	_add_prop(ysort, root, "res://assets/sprites/props/shell_jars.png", "AltShellJars", Vector2(856, 186), 0)

	# Grid-breaking organic floor/wall props scattered in YSort along Thicket edges
	var tuft_coords := [
		Vector2(210, 194), Vector2(276, 218), Vector2(368, 184), Vector2(408, 126),
		Vector2(486, 222), Vector2(610, 232), Vector2(728, 286), Vector2(812, 362),
		Vector2(228, 368), Vector2(512, 364), Vector2(656, 366), Vector2(146, 304),
	]
	for i in range(tuft_coords.size()):
		_add_prop(ysort, root, "res://assets/sprites/props/moss_tuft.png", "MossTuft%d" % (i + 1), tuft_coords[i], -2)

	var root_coords := [
		Vector2(240, 190), Vector2(320, 174), Vector2(420, 166), Vector2(548, 222),
		Vector2(688, 212), Vector2(764, 256), Vector2(184, 366), Vector2(464, 364),
	]
	for i in range(root_coords.size()):
		_add_prop(ysort, root, "res://assets/sprites/props/hanging_roots.png", "HangingRoots%d" % (i + 1), root_coords[i], 4)

	var pebble_coords := [
		Vector2(248, 210), Vector2(384, 224), Vector2(520, 236), Vector2(636, 230),
		Vector2(744, 336), Vector2(280, 386), Vector2(584, 382),
	]
	for i in range(pebble_coords.size()):
		_add_prop(ysort, root, "res://assets/sprites/props/pebble_cluster.png", "PebbleCluster%d" % (i + 1), pebble_coords[i], -4)

	# 6 Decorative bioluminescent glowing mushrooms / spores along Thicket walls
	var spore_specs := [
		{"pos": Vector2(228, 196), "amber": false},
		{"pos": Vector2(344, 180), "amber": true},
		{"pos": Vector2(444, 140), "amber": false},
		{"pos": Vector2(582, 224), "amber": true},
		{"pos": Vector2(746, 286), "amber": false},
		{"pos": Vector2(292, 370), "amber": false},
	]
	for i in range(spore_specs.size()):
		var spec: Dictionary = spore_specs[i]
		var sp := _add_inst(ysort, root, "res://src/world/GlowSpore.tscn", "GlowSpore%d" % (i + 1), spec["pos"])
		sp.set("is_amber", spec["amber"])

	# WaterZones (translucent turquoise puddles)
	var wz1 := _add_inst(root, root, "res://src/world/WaterZone.tscn", "WaterPocket1", Vector2(332, 216))
	wz1.set("zone_size", Vector2(68, 44))
	var wz2 := _add_inst(root, root, "res://src/world/WaterZone.tscn", "WaterPocket2", Vector2(792, 320))
	wz2.set("zone_size", Vector2(76, 56))
	var wz_canopy := _add_inst(root, root, "res://src/world/WaterZone.tscn", "CanopyDew", Vector2(2310, 192))
	wz_canopy.set("zone_size", Vector2(56, 36))

	# WindDropPoint on distant water pocket
	_add_inst(root, root, "res://src/world/WindDropPoint.tscn", "WindDropEast", Vector2(792, 320))

	# ExposureZones
	var ez_burrow := _add_inst(root, root, "res://src/world/ExposureZone.tscn", "ExposureBurrow", Vector2(128, 216))
	ez_burrow.set("exposure", 0)
	ez_burrow.set("zone_size", Vector2(140, 110))

	var ez_alt := _add_inst(root, root, "res://src/world/ExposureZone.tscn", "ExposureAlt", Vector2(832, 188))
	ez_alt.set("exposure", 0)
	ez_alt.set("zone_size", Vector2(80, 64))

	var ez_thicket := _add_inst(root, root, "res://src/world/ExposureZone.tscn", "ExposureThicket", Vector2(480, 272))
	ez_thicket.set("exposure", 1)
	ez_thicket.set("zone_size", Vector2(900, 500))

	var ez_canopy := _add_inst(root, root, "res://src/world/ExposureZone.tscn", "ExposureCanopy", Vector2(2240, 208))
	ez_canopy.set("exposure", 2)
	ez_canopy.set("strata", &"canopy")
	ez_canopy.set("zone_size", Vector2(420, 260))

	# StrataPassages
	var pass_up := _add_inst(ysort, root, "res://src/world/StrataPassage.tscn", "PassageToCanopy", Vector2(428, 84))
	pass_up.set("target_position", Vector2(2140, 256))
	pass_up.set("target_strata", &"canopy")

	var pass_down := _add_inst(ysort, root, "res://src/world/StrataPassage.tscn", "PassageToThicket", Vector2(2140, 292))
	pass_down.set("target_position", Vector2(428, 116))
	pass_down.set("target_strata", &"thicket")

	# SoftBarrier blocking lower shortcut
	_add_inst(ysort, root, "res://src/interactables/SoftBarrier.tscn", "ShortcutBarrier", Vector2(368, 384))

	# ResourceNodes: Algae in Thicket, Pollen in Canopy
	var a1 := _add_inst(ysort, root, "res://src/interactables/ResourceNode.tscn", "Algae1", Vector2(292, 212))
	a1.set("resource_type", 0)
	var a2 := _add_inst(ysort, root, "res://src/interactables/ResourceNode.tscn", "Algae2", Vector2(760, 240))
	a2.set("resource_type", 0)

	for i in range(4):
		var p_node := _add_inst(ysort, root, "res://src/interactables/ResourceNode.tscn", "Pollen%d" % (i + 1), Vector2(2160 + i * 72, 148 + (i % 2) * 64))
		p_node.set("resource_type", 1)

	# Diagonal Light Shafts (Polygon2D, additive blend, downward gradient fade #FFF3B0)
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	var shaft_specs := [
		{"name": "ThicketSunbeam1", "pos": Vector2(428, 84), "w_top": 18.0, "w_bot": 48.0, "h": 92.0, "alpha": 0.16},
		{"name": "ThicketSunbeam2", "pos": Vector2(332, 168), "w_top": 14.0, "w_bot": 42.0, "h": 84.0, "alpha": 0.12},
		{"name": "ThicketSunbeam3", "pos": Vector2(786, 260), "w_top": 16.0, "w_bot": 46.0, "h": 90.0, "alpha": 0.12},
		{"name": "CanopySunbeam1", "pos": Vector2(2140, 128), "w_top": 24.0, "w_bot": 68.0, "h": 130.0, "alpha": 0.16},
		{"name": "CanopySunbeam2", "pos": Vector2(2255, 134), "w_top": 22.0, "w_bot": 62.0, "h": 124.0, "alpha": 0.14},
		{"name": "CanopySunbeam3", "pos": Vector2(2365, 126), "w_top": 26.0, "w_bot": 70.0, "h": 132.0, "alpha": 0.15},
	]
	for spec in shaft_specs:
		var poly := Polygon2D.new()
		poly.name = spec["name"]
		poly.position = spec["pos"]
		poly.z_index = 16
		poly.material = add_mat
		var wt: float = spec["w_top"] * 0.5
		var wb: float = spec["w_bot"] * 0.5
		var h: float = spec["h"]
		var al: float = spec["alpha"]
		# Slanted diagonal shaft falling down-right
		poly.polygon = PackedVector2Array([
			Vector2(-wt - 12.0, -h * 0.4),
			Vector2(wt - 12.0, -h * 0.4),
			Vector2(wb + 18.0, h * 0.6),
			Vector2(-wb + 18.0, h * 0.6),
		])
		poly.vertex_colors = PackedColorArray([
			Color(1.0, 0.953, 0.690, al),
			Color(1.0, 0.953, 0.690, al * 0.85),
			Color(1.0, 0.953, 0.690, 0.0),
			Color(1.0, 0.953, 0.690, 0.0),
		])
		root.add_child(poly)
		poly.owner = root

	var radial_tex: Texture2D = load("res://assets/sprites/vfx/radial_light_grad.tres")
	if radial_tex != null:
		var plight := PointLight2D.new()
		plight.name = "PassageSunLight"
		plight.position = Vector2(428, 84)
		plight.color = Color(1.0, 0.953, 0.690, 1.0)
		plight.energy = 0.72
		plight.texture = radial_tex
		plight.texture_scale = 1.65
		root.add_child(plight)
		plight.owner = root

	# Floating Dust & Pollen GPUParticles2D with smooth ColorRamp fade & subtle HDR bloom catch
	var dust_grad := Gradient.new()
	dust_grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	dust_grad.colors = PackedColorArray([
		Color(1.15, 1.08, 0.78, 0.0),
		Color(1.15, 1.08, 0.78, 0.55),
		Color(1.15, 1.08, 0.78, 0.55),
		Color(1.15, 1.08, 0.78, 0.0),
	])
	var dust_ramp := GradientTexture1D.new()
	dust_ramp.gradient = dust_grad

	var dust_vfx := GPUParticles2D.new()
	dust_vfx.name = "ThicketDustParticles"
	dust_vfx.position = Vector2(460, 240)
	dust_vfx.z_index = 15
	dust_vfx.amount = 48
	dust_vfx.lifetime = 6.0
	dust_vfx.texture = load("res://assets/sprites/vfx/spore_particle.png")
	var dmat := ParticleProcessMaterial.new()
	dmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	dmat.emission_box_extents = Vector3(440, 220, 1)
	dmat.gravity = Vector3(1.5, -2.0, 0)
	dmat.initial_velocity_min = 2.0
	dmat.initial_velocity_max = 6.5
	dmat.scale_min = 0.6
	dmat.scale_max = 1.0
	dmat.color_ramp = dust_ramp
	dust_vfx.process_material = dmat
	root.add_child(dust_vfx)
	dust_vfx.owner = root

	var pollen_vfx := GPUParticles2D.new()
	pollen_vfx.name = "CanopyPollenParticles"
	pollen_vfx.position = Vector2(2240, 190)
	pollen_vfx.z_index = 15
	pollen_vfx.amount = 34
	pollen_vfx.lifetime = 4.5
	pollen_vfx.texture = load("res://assets/sprites/vfx/spore_particle.png")
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(190, 110, 1)
	pmat.gravity = Vector3(3.5, 2.5, 0)
	pmat.initial_velocity_min = 4.0
	pmat.initial_velocity_max = 11.0
	pmat.scale_min = 0.7
	pmat.scale_max = 1.2
	pmat.color = Color(1.22, 1.12, 0.75, 0.85)
	pmat.color_ramp = dust_ramp
	pollen_vfx.process_material = pmat
	root.add_child(pollen_vfx)
	pollen_vfx.owner = root

	# SenseArrow
	var sense_arrow := Sprite2D.new()
	sense_arrow.name = "SenseArrow"
	sense_arrow.z_index = 30
	sense_arrow.visible = false
	sense_arrow.texture = load("res://assets/sprites/ui/sense_arrow.png")
	root.add_child(sense_arrow)
	sense_arrow.owner = root

	# Microscope-style subtle Ambient Vignette on CanvasLayer
	var atmo_layer := CanvasLayer.new()
	atmo_layer.name = "AtmosphereLayer"
	atmo_layer.layer = 40
	root.add_child(atmo_layer)
	atmo_layer.owner = root
	var vig := ColorRect.new()
	vig.name = "AmbientVignette"
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vmat := ShaderMaterial.new()
	vmat.shader = load("res://assets/shaders/ambient_vignette.gdshader")
	vig.material = vmat
	atmo_layer.add_child(vig)
	vig.owner = root

	# TransitionLayer
	var trans_layer := CanvasLayer.new()
	trans_layer.name = "TransitionLayer"
	trans_layer.layer = 70
	root.add_child(trans_layer)
	trans_layer.owner = root
	var trans_rect := ColorRect.new()
	trans_rect.name = "TransitionFade"
	trans_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	trans_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trans_rect.color = Color(0.05, 0.07, 0.06, 0.0)
	trans_layer.add_child(trans_rect)
	trans_rect.owner = root

	# AudioPlayers
	var amb := AudioStreamPlayer.new()
	amb.name = "AmbiencePlayer"
	amb.volume_db = -14.0
	root.add_child(amb)
	amb.owner = root

	var wnd := AudioStreamPlayer.new()
	wnd.name = "WindPlayer"
	wnd.volume_db = -48.0
	root.add_child(wnd)
	wnd.owner = root

	# HUD & TimelapseOverlay
	_add_inst(root, root, "res://src/ui/HUD.tscn", "HUD", Vector2.ZERO)
	_add_inst(root, root, "res://src/ui/TimelapseOverlay.tscn", "TimelapseOverlay", Vector2.ZERO)

	var packed := PackedScene.new()
	packed.pack(root)
	ResourceSaver.save(packed, "res://src/world/WorldMVP.tscn")


func _has_open_neighbor(open: Dictionary, p: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if dx == 0 and dy == 0:
				continue
			if open.has(Vector2i(p.x + dx, p.y + dy)):
				return true
	return false


func _add_inst(parent: Node, owner: Node, scene_path: String, node_name: String, pos: Vector2) -> Node:
	var ps: PackedScene = load(scene_path)
	var inst := ps.instantiate()
	inst.name = node_name
	if inst is Node2D:
		(inst as Node2D).position = pos
	parent.add_child(inst)
	inst.owner = owner
	return inst


func _add_prop(parent: Node, owner: Node, tex_path: String, node_name: String, pos: Vector2, z_off: int) -> void:
	var sp := Sprite2D.new()
	sp.name = node_name
	sp.texture = load(tex_path)
	sp.position = pos
	sp.z_index = z_off
	parent.add_child(sp)
	sp.owner = owner
