extends Node

const OrganicMassScene := preload("res://src/world/OrganicMass.tscn")
const WaterZoneScene := preload("res://src/world/WaterZone.tscn")
const ExposureZoneScene := preload("res://src/world/ExposureZone.tscn")
const ShelterSpotScene := preload("res://src/world/ShelterSpot.tscn")
const GlowSporeScene := preload("res://src/world/GlowSpore.tscn")
const WindDropPointScene := preload("res://src/world/WindDropPoint.tscn")
const ResourceNodeScene := preload("res://src/interactables/ResourceNode.tscn")
const SoftBarrierScene := preload("res://src/interactables/SoftBarrier.tscn")
const GrowSpotScene := preload("res://src/interactables/GrowSpot.tscn")
const PlayerScene := preload("res://src/player/Player.tscn")
const HUDScene := preload("res://src/ui/HUD.tscn")
const TimelapseOverlayScene := preload("res://src/ui/TimelapseOverlay.tscn")


func _ready() -> void:
	call_deferred("_build")


func _build() -> void:
	var root := Node2D.new()
	root.name = "MossCrossSection"
	root.set_script(load("res://src/world/MossCrossSection.gd"))

	# 0. WorldEnvironment (restrained bloom so amber tardigrade keeps clear shading & outlines)
	var world_env := WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.glow_enabled = true
	env.glow_normalized = false
	env.glow_intensity = 0.35
	env.glow_strength = 0.70
	env.glow_bloom = 0.12
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	world_env.environment = env
	root.add_child(world_env)
	world_env.owner = root

	var cmod := CanvasModulate.new()
	cmod.name = "CanvasModulate"
	cmod.color = Color(0.32, 0.42, 0.42, 1.0)
	root.add_child(cmod)
	cmod.owner = root

	# 1. Layer -3: BackParallax (scale 0.35, z_index -30)
	var back_par := Parallax2D.new()
	back_par.name = "BackParallax"
	back_par.scroll_scale = Vector2(0.35, 0.35)
	back_par.z_index = -30
	root.add_child(back_par)
	back_par.owner = root
	_populate_back_parallax(back_par, root)

	# 2. Layer -2: InaccessibleDepth (z_index -10, non-colliding distant roots/cavities/droplets)
	var depth_layer := Node2D.new()
	depth_layer.name = "InaccessibleDepth"
	depth_layer.z_index = -10
	root.add_child(depth_layer)
	depth_layer.owner = root
	_populate_inaccessible_depth(depth_layer, root)

	# 3. Layer 0: Terrain (OrganicMass colliders)
	var terrain := Node2D.new()
	terrain.name = "Terrain"
	terrain.z_index = 0
	root.add_child(terrain)
	terrain.owner = root
	_populate_playable_terrain(terrain, root)

	# 4. Layer 0: Gameplay (ExposureZones, Natural Burrow GlowSpores, Interactables, Player)
	var gameplay := Node2D.new()
	gameplay.name = "Gameplay"
	gameplay.z_index = 1
	root.add_child(gameplay)
	gameplay.owner = root
	_populate_gameplay(gameplay, root)

	# 5. Layer +1: WaterLayer (z_index 6, curved organic pockets & chimneys)
	var water_layer := Node2D.new()
	water_layer.name = "WaterLayer"
	water_layer.z_index = 6
	root.add_child(water_layer)
	water_layer.owner = root
	_populate_water(water_layer, root)

	# 6. Ambient drifting motes & Canopy pollen particles
	_add_particles(root)

	# 7. Layer +2: ForeParallax (scale 1.2, z_index 20 — framing foreground leaves & stems)
	var fore_par := Parallax2D.new()
	fore_par.name = "ForeParallax"
	fore_par.scroll_scale = Vector2(1.2, 1.15)
	fore_par.z_index = 20
	root.add_child(fore_par)
	fore_par.owner = root
	_populate_fore_parallax(fore_par, root)

	# 8. Atmosphere vignette (CanvasLayer 40)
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
	vmat.set_shader_parameter(&"vignette_color", Color(0.03, 0.055, 0.045, 1.0))
	vmat.set_shader_parameter(&"intensity", 0.30)
	vmat.set_shader_parameter(&"inner_radius", 0.48)
	vmat.set_shader_parameter(&"outer_radius", 0.96)
	vig.material = vmat
	atmo_layer.add_child(vig)
	vig.owner = root

	# 9. HUD & TimelapseOverlay & SenseArrow & Audio
	var hud := HUDScene.instantiate()
	hud.name = "HUD"
	root.add_child(hud)
	hud.owner = root

	var tl := TimelapseOverlayScene.instantiate()
	tl.name = "TimelapseOverlay"
	root.add_child(tl)
	tl.owner = root

	var sense_arrow := Sprite2D.new()
	sense_arrow.name = "SenseArrow"
	sense_arrow.visible = false
	sense_arrow.z_index = 25
	sense_arrow.texture = load("res://assets/sprites/ui/sense_arrow.png")
	root.add_child(sense_arrow)
	sense_arrow.owner = root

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

	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("Failed to pack MossCrossSection: %d" % err)
		get_tree().quit(1)
		return
	err = ResourceSaver.save(packed, "res://src/world/MossCrossSection.tscn")
	if err != OK:
		push_error("Failed to save MossCrossSection.tscn: %d" % err)
		get_tree().quit(1)
		return

	root.free()
	print("Built MossCrossSection.tscn cleanly.")
	get_tree().quit(0)


func _populate_back_parallax(parent: Node, owner: Node) -> void:
	# Full-bleed gradient backdrop covering all camera bounds at 0.35 parallax + margin
	var sky := Polygon2D.new()
	sky.name = "ForestDepthBackdrop"
	sky.polygon = PackedVector2Array([
		Vector2(-500, -350), Vector2(2100, -350),
		Vector2(2100, 120), Vector2(-500, 120),
		Vector2(-500, 420), Vector2(2100, 420),
		Vector2(2100, 1050), Vector2(-500, 1050),
	])
	# Simple quad with custom vertical gradient bands via separate overlapping quads (clean & crisp)
	sky.polygon = PackedVector2Array([
		Vector2(-500, -350), Vector2(2100, -350), Vector2(2100, 1050), Vector2(-500, 1050)
	])
	sky.color = Color(0.035, 0.068, 0.052, 1.0)
	parent.add_child(sky)
	sky.owner = owner

	var sunlit_top := Polygon2D.new()
	sunlit_top.name = "CanopySkyGlow"
	sunlit_top.polygon = PackedVector2Array([
		Vector2(-500, -350), Vector2(2100, -350), Vector2(2100, 175), Vector2(-500, 175)
	])
	sunlit_top.vertex_colors = PackedColorArray([
		Color(0.24, 0.39, 0.25, 1.0),
		Color(0.24, 0.39, 0.25, 1.0),
		Color(0.055, 0.105, 0.080, 1.0),
		Color(0.055, 0.105, 0.080, 1.0),
	])
	parent.add_child(sunlit_top)
	sunlit_top.owner = owner

	# Soft silhouettes of tall distant moss stalks & fronds
	var stalk_specs := [
		{"x": 40.0, "w": 36.0, "h": 540.0, "tilt": 18.0, "col": Color(0.051, 0.110, 0.082, 0.9)},
		{"x": 220.0, "w": 46.0, "h": 620.0, "tilt": -22.0, "col": Color(0.075, 0.155, 0.112, 0.85)},
		{"x": 410.0, "w": 32.0, "h": 560.0, "tilt": 14.0, "col": Color(0.058, 0.125, 0.092, 0.9)},
		{"x": 620.0, "w": 52.0, "h": 660.0, "tilt": -16.0, "col": Color(0.082, 0.172, 0.122, 0.85)},
		{"x": 810.0, "w": 40.0, "h": 580.0, "tilt": 20.0, "col": Color(0.062, 0.130, 0.096, 0.9)},
		{"x": 980.0, "w": 56.0, "h": 690.0, "tilt": -12.0, "col": Color(0.048, 0.102, 0.076, 0.92)},
		{"x": 1160.0, "w": 44.0, "h": 610.0, "tilt": 26.0, "col": Color(0.078, 0.165, 0.118, 0.85)},
		{"x": 1350.0, "w": 38.0, "h": 590.0, "tilt": -18.0, "col": Color(0.056, 0.118, 0.088, 0.9)},
	]
	for idx in range(stalk_specs.size()):
		var sp: Dictionary = stalk_specs[idx]
		var sx: float = sp["x"]
		var sw: float = sp["w"]
		var sh: float = sp["h"]
		var tilt: float = sp["tilt"]
		var stalk := Polygon2D.new()
		stalk.name = "DistantStalk%d" % idx
		stalk.color = sp["col"]
		stalk.polygon = PackedVector2Array([
			Vector2(sx - sw * 0.6, 800),
			Vector2(sx - sw * 0.4 + tilt * 0.5, 800 - sh * 0.55),
			Vector2(sx + tilt, 800 - sh),
			Vector2(sx + sw * 0.35 + tilt * 1.1, 800 - sh + 16),
			Vector2(sx + sw * 0.45 + tilt * 0.5, 800 - sh * 0.55),
			Vector2(sx + sw * 0.6, 800),
		])
		parent.add_child(stalk)
		stalk.owner = owner

	# Warm diagonal sunlight shafts piercing from top canopy
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var beams := [
		[Vector2(80, -140), Vector2(180, -140), Vector2(310, 320), Vector2(150, 320)],
		[Vector2(370, -140), Vector2(465, -140), Vector2(610, 340), Vector2(455, 340)],
		[Vector2(690, -140), Vector2(790, -140), Vector2(930, 360), Vector2(760, 360)],
		[Vector2(1010, -140), Vector2(1130, -140), Vector2(1300, 390), Vector2(1110, 390)],
	]
	for i in range(beams.size()):
		var beam := Polygon2D.new()
		beam.name = "Sunbeam%d" % i
		beam.material = add_mat
		beam.polygon = PackedVector2Array(beams[i])
		beam.vertex_colors = PackedColorArray([
			Color(1.0, 0.953, 0.690, 0.15),
			Color(1.0, 0.953, 0.690, 0.14),
			Color(1.0, 0.953, 0.690, 0.0),
			Color(1.0, 0.953, 0.690, 0.0),
		])
		parent.add_child(beam)
		beam.owner = owner


func _populate_inaccessible_depth(parent: Node, owner: Node) -> void:
	# Non-colliding dark organic walls & blind background cavities showing deep moss sponge
	var bg_tint := Color(0.46, 0.54, 0.49, 1.0)
	var bg_foliage := Color(0.42, 0.52, 0.46, 1.0)

	var bg_masses := [
		{
			"name": "BgMossCurtainWest",
			"seed": 11,
			"pts": PackedVector2Array([
				Vector2(60, 210), Vector2(360, 200), Vector2(560, 225),
				Vector2(540, 445), Vector2(340, 465), Vector2(90, 455)
			]),
		},
		{
			"name": "BgMossCurtainMid",
			"seed": 22,
			"pts": PackedVector2Array([
				Vector2(520, 210), Vector2(1180, 205), Vector2(1540, 340),
				Vector2(1520, 620), Vector2(480, 645)
			]),
		},
		{
			"name": "BgDeepRootBank",
			"seed": 33,
			"pts": PackedVector2Array([
				Vector2(180, 465), Vector2(620, 485), Vector2(1380, 470),
				Vector2(1420, 725), Vector2(160, 725)
			]),
		},
	]
	for bm in bg_masses:
		var m := OrganicMassScene.instantiate()
		m.name = bm["name"]
		m.enable_collision = false
		m.add_edge_foliage = true
		m.seed_offset = bm["seed"]
		m.mass_tint = bg_tint
		m.foliage_tint = bg_foliage
		m.control_points = bm["pts"]
		parent.add_child(m)
		m.owner = owner

	# Tangled inaccessible roots & dark blind micro-fissures in background
	var fissures := [
		PackedVector2Array([Vector2(180, 305), Vector2(260, 294), Vector2(335, 308), Vector2(290, 326), Vector2(205, 324)]),
		PackedVector2Array([Vector2(690, 285), Vector2(780, 274), Vector2(855, 290), Vector2(815, 312), Vector2(710, 308)]),
		PackedVector2Array([Vector2(980, 300), Vector2(1110, 290), Vector2(1165, 314), Vector2(1070, 330), Vector2(970, 322)]),
		PackedVector2Array([Vector2(490, 545), Vector2(620, 535), Vector2(685, 558), Vector2(590, 574), Vector2(480, 566)]),
		PackedVector2Array([Vector2(860, 520), Vector2(990, 505), Vector2(1090, 526), Vector2(1010, 548), Vector2(870, 544)]),
	]
	for i in range(fissures.size()):
		var fis := Polygon2D.new()
		fis.name = "BlindFissure%d" % i
		fis.color = Color(0.039, 0.067, 0.051, 0.88)
		fis.polygon = fissures[i]
		parent.add_child(fis)
		fis.owner = owner

	# Decorative distant water droplets clinging in inaccessible fissures
	var drops := [Vector2(760, 292), Vector2(1065, 312), Vector2(945, 526)]
	for i in range(drops.size()):
		var d := Polygon2D.new()
		d.name = "BgDrop%d" % i
		d.position = drops[i]
		d.color = Color(0.14, 0.36, 0.42, 0.55)
		d.polygon = PackedVector2Array([
			Vector2(-10, -4), Vector2(0, -8), Vector2(11, -3),
			Vector2(14, 4), Vector2(4, 9), Vector2(-8, 7)
		])
		parent.add_child(d)
		d.owner = owner


func _populate_playable_terrain(parent: Node, owner: Node) -> void:
	# 1. Left framing Moss/Root boundary enclosing the Burrow smoothly
	_add_mass(parent, owner, "LeftBoundaryMass", 101, PackedVector2Array([
		Vector2(-70, -40), Vector2(125, -40),
		Vector2(128, 178), Vector2(102, 245),
		Vector2(122, 345), Vector2(118, 424),
		Vector2(148, 465), Vector2(142, 790), Vector2(-70, 790)
	]))

	# 2. BurrowCanopyArch: Western Canopy (walkable y~175..192) & arched ceiling over Burrow (y~318..342)
	_add_mass(parent, owner, "BurrowCanopyArch", 102, PackedVector2Array([
		Vector2(102, 184), Vector2(195, 173), Vector2(290, 178),
		Vector2(345, 190), Vector2(418, 190),
		Vector2(422, 245), Vector2(414, 305),
		Vector2(355, 326), Vector2(265, 316), Vector2(175, 324), Vector2(108, 346),
		Vector2(94, 260)
	]))

	# 3. EastCanopySlopeArch: Central Canopy (x:496..1180) + 2-way walkable East Slope (1180..1492)
	#    Covers Central Thicket tunnel (y~320..340) with a shortcut pinch tooth over x=920 (y=404)
	_add_mass(parent, owner, "EastCanopySlopeArch", 103, PackedVector2Array([
		Vector2(496, 190), Vector2(615, 181), Vector2(745, 175),
		Vector2(880, 186), Vector2(940, 192), Vector2(1005, 180),
		Vector2(1140, 182), Vector2(1245, 215), Vector2(1365, 272),
		Vector2(1488, 340), Vector2(1495, 365),
		Vector2(1410, 355), Vector2(1295, 340), Vector2(1170, 336),
		Vector2(1020, 336), Vector2(950, 378), Vector2(920, 404), Vector2(890, 378),
		Vector2(820, 336), Vector2(675, 332), Vector2(540, 344),
		Vector2(506, 285)
	]))

	# 4. BurrowBaseFloor: Natural burrow floor (x:115..412, y~422..442) stepping down into WaterPoolJunction
	_add_mass(parent, owner, "BurrowBaseFloor", 104, PackedVector2Array([
		Vector2(105, 422), Vector2(185, 422), Vector2(255, 422), Vector2(325, 424),
		Vector2(382, 434), Vector2(414, 480),
		Vector2(422, 540), Vector2(510, 598), Vector2(615, 622),
		Vector2(630, 785), Vector2(105, 785)
	]))

	# 5. CentralThicketBridge: Walkable root island separating Central Thicket (y~438) & Substrate (y~620)
	_add_mass(parent, owner, "CentralThicketBridge", 105, PackedVector2Array([
		Vector2(534, 435), Vector2(665, 438), Vector2(805, 438),
		Vector2(920, 441), Vector2(1055, 444), Vector2(1225, 442),
		Vector2(1345, 438), Vector2(1362, 465),
		Vector2(1352, 515), Vector2(1225, 526),
		Vector2(1060, 528), Vector2(1015, 592), Vector2(970, 528),
		Vector2(820, 524), Vector2(670, 526), Vector2(548, 510),
		Vector2(526, 468)
	]))

	# 6. EastSubstrateIsland: Floor/ledge east of WaterChimneyDeep up into AltShelter/EastBowl
	_add_mass(parent, owner, "EastCavernWall", 106, PackedVector2Array([
		Vector2(1438, 436), Vector2(1498, 435), Vector2(1595, 412),
		Vector2(1605, 315), Vector2(1585, 195), Vector2(1615, -40),
		Vector2(1760, -40), Vector2(1760, 790),
		Vector2(1425, 790), Vector2(1425, 550), Vector2(1432, 465)
	]))

	# 7. SubstrateFloor: Continuous lower peat cavern floor (x:410..1450, y~616..628)
	_add_mass(parent, owner, "SubstrateFloor", 107, PackedVector2Array([
		Vector2(410, 520), Vector2(505, 592), Vector2(640, 620),
		Vector2(790, 626), Vector2(940, 622), Vector2(1015, 625),
		Vector2(1145, 624), Vector2(1305, 618), Vector2(1445, 616),
		Vector2(1465, 785), Vector2(390, 785)
	]))

	# 8. Decorative narrow closed micro-fissures carved visually on lower SubstrateFloor
	var micro_crevices := [
		PackedVector2Array([Vector2(695, 668), Vector2(820, 660), Vector2(885, 672), Vector2(815, 682), Vector2(705, 680)]),
		PackedVector2Array([Vector2(1060, 674), Vector2(1210, 664), Vector2(1285, 676), Vector2(1195, 688), Vector2(1070, 686)]),
	]
	for idx in range(micro_crevices.size()):
		var hole := Polygon2D.new()
		hole.name = "InaccessibleMicroCrevice%d" % idx
		hole.z_index = 2
		hole.color = Color(0.032, 0.055, 0.043, 0.95)
		hole.polygon = micro_crevices[idx]
		parent.add_child(hole)
		hole.owner = owner


func _add_mass(parent: Node, owner: Node, mass_name: String, seed_val: int, pts: PackedVector2Array) -> OrganicMass:
	var m := OrganicMassScene.instantiate() as OrganicMass
	m.name = mass_name
	m.seed_offset = seed_val
	m.enable_collision = true
	m.add_edge_foliage = true
	m.control_points = pts
	parent.add_child(m)
	m.owner = owner
	return m


func _populate_gameplay(parent: Node, owner: Node) -> void:
	# ExposureZones covering Burrow (SHELTERED), Canopy (EXPOSED), Central/East Thicket & Substrate
	_add_exposure_zone(parent, owner, "BurrowShelterZone", Vector2(260, 378), Vector2(300, 125), 0, &"thicket")
	_add_exposure_zone(parent, owner, "CanopyWestExposure", Vector2(265, 130), Vector2(360, 180), 2, &"canopy")
	_add_exposure_zone(parent, owner, "CanopyEastExposure", Vector2(1025, 155), Vector2(1060, 235), 2, &"canopy")
	_add_exposure_zone(parent, owner, "ThicketJunctionPartial", Vector2(465, 360), Vector2(160, 220), 1, &"thicket")
	_add_exposure_zone(parent, owner, "ThicketTunnelPartial", Vector2(845, 395), Vector2(610, 130), 1, &"thicket")
	_add_exposure_zone(parent, owner, "AltShelterZone", Vector2(1245, 390), Vector2(220, 120), 0, &"thicket")
	_add_exposure_zone(parent, owner, "SubstrateShelterZone", Vector2(920, 585), Vector2(1060, 140), 0, &"substrate")

	# Natural Burrow (100% organic under root arch — warm amber GlowSpores, zero wood furniture)
	_add_spore(parent, owner, "BurrowSporeWest", Vector2(150, 420), true, 0.78)
	_add_spore(parent, owner, "BurrowSporeMid", Vector2(222, 420), true, 0.72)
	_add_spore(parent, owner, "BurrowSporeCeiling", Vector2(288, 326), true, 0.60)

	# Thicket & Substrate wild GlowSpores
	_add_spore(parent, owner, "ThicketSpore1", Vector2(610, 434), false, 0.56)
	_add_spore(parent, owner, "ThicketSpore2", Vector2(785, 436), false, 0.52)
	_add_spore(parent, owner, "ThicketSpore3", Vector2(1130, 440), true, 0.55)
	_add_spore(parent, owner, "SubSpore1", Vector2(560, 608), false, 0.62)
	_add_spore(parent, owner, "SubSpore2", Vector2(815, 622), false, 0.65)
	_add_spore(parent, owner, "SubSpore3", Vector2(1210, 620), false, 0.62)

	# Shelters (Starting Natural Burrow + Eastern Hollow)
	var start_shelter := ShelterSpotScene.instantiate() as ShelterSpot
	start_shelter.name = "StartShelter"
	start_shelter.position = Vector2(185, 420)
	start_shelter.is_starting_shelter = true
	start_shelter.shelter_label = "Norka w Korzeniach"
	parent.add_child(start_shelter)
	start_shelter.owner = owner

	var alt_shelter := ShelterSpotScene.instantiate() as ShelterSpot
	alt_shelter.name = "AltShelter"
	alt_shelter.position = Vector2(1240, 440)
	alt_shelter.is_starting_shelter = false
	alt_shelter.shelter_label = "Wschodnia Wneka"
	parent.add_child(alt_shelter)
	alt_shelter.owner = owner

	# Burrow GrowSpots
	var gs1 := GrowSpotScene.instantiate()
	gs1.name = "GrowSpot"
	gs1.position = Vector2(258, 420)
	parent.add_child(gs1)
	gs1.owner = owner

	var gs2 := GrowSpotScene.instantiate()
	gs2.name = "GrowSpot2"
	gs2.position = Vector2(304, 421)
	parent.add_child(gs2)
	gs2.owner = owner

	# SoftBarriers (Shortcut in Central Thicket & Deep Substrate)
	var bar1 := SoftBarrierScene.instantiate()
	bar1.name = "ShortcutBarrier"
	bar1.position = Vector2(920, 441)
	parent.add_child(bar1)
	bar1.owner = owner

	var bar2 := SoftBarrierScene.instantiate()
	bar2.name = "DeepBarrier"
	bar2.position = Vector2(1015, 625)
	parent.add_child(bar2)
	bar2.owner = owner

	# Canopy Pollen ResourceNodes
	_add_resource(parent, owner, "Pollen1", Vector2(252, 174), 1)
	_add_resource(parent, owner, "Pollen2", Vector2(745, 173), 1)
	_add_resource(parent, owner, "Pollen3", Vector2(1140, 180), 1)

	# Substrate Algae ResourceNodes
	_add_resource(parent, owner, "Algae1", Vector2(640, 618), 0)
	_add_resource(parent, owner, "Algae2", Vector2(860, 622), 0)
	_add_resource(parent, owner, "Algae3", Vector2(1145, 622), 0)

	# WindDropPoint on eastern moss basin inside WaterPocketEast
	var drop := WindDropPointScene.instantiate()
	drop.name = "WindDropEast"
	drop.position = Vector2(1532, 378)
	parent.add_child(drop)
	drop.owner = owner

	# Player spawned cleanly on natural burrow moss floor
	var player := PlayerScene.instantiate()
	player.name = "Player"
	player.position = Vector2(215, 418)
	parent.add_child(player)
	player.owner = owner


func _populate_water(parent: Node, owner: Node) -> void:
	# 1. Heart water pocket bridging Burrow, CentralThicketBridge, and Substrate descent
	_add_water_poly(parent, owner, "WaterPoolJunction", 201, PackedVector2Array([
		Vector2(362, 424), Vector2(430, 414), Vector2(546, 424),
		Vector2(562, 476), Vector2(536, 535), Vector2(460, 565),
		Vector2(390, 520), Vector2(362, 466)
	]))

	# 2. Hanging vertical WaterChimneyWest connecting Canopy (y~185) <-> WaterPoolJunction (y~435)
	_add_water_poly(parent, owner, "WaterChimneyWest", 202, PackedVector2Array([
		Vector2(408, 182), Vector2(455, 176), Vector2(506, 182),
		Vector2(512, 295), Vector2(502, 430),
		Vector2(455, 438), Vector2(412, 430), Vector2(404, 295)
	]))

	# 3. CanopyDewWest pocket nestled in western canopy moss dip
	_add_water_poly(parent, owner, "CanopyDewWest", 203, PackedVector2Array([
		Vector2(315, 176), Vector2(345, 170), Vector2(376, 176),
		Vector2(380, 196), Vector2(345, 204), Vector2(310, 195)
	]))

	# 4. CanopyDewEast hanging drop pocket in central canopy
	_add_water_poly(parent, owner, "CanopyDewEast", 204, PackedVector2Array([
		Vector2(905, 178), Vector2(942, 172), Vector2(978, 179),
		Vector2(976, 200), Vector2(940, 207), Vector2(906, 199)
	]))

	# 5. WaterPocketEast bridging East Slope (WindDropEast) and AltShelter tunnel
	_add_water_poly(parent, owner, "WaterPocketEast", 205, PackedVector2Array([
		Vector2(1476, 336), Vector2(1545, 330), Vector2(1598, 355),
		Vector2(1598, 432), Vector2(1532, 452), Vector2(1476, 444),
		Vector2(1480, 386)
	]))

	# 6. WaterChimneyDeep connecting East Central Thicket (y~435) <-> Substrate (y~620)
	_add_water_poly(parent, owner, "WaterChimneyDeep", 206, PackedVector2Array([
		Vector2(1346, 430), Vector2(1395, 424), Vector2(1442, 432),
		Vector2(1444, 535), Vector2(1438, 624),
		Vector2(1392, 632), Vector2(1344, 622), Vector2(1340, 530)
	]))


func _add_water_poly(parent: Node, owner: Node, wname: String, seed_val: int, pts: PackedVector2Array) -> void:
	var wz := WaterZoneScene.instantiate() as WaterZone
	wz.name = wname
	wz.seed_offset = seed_val
	wz.control_points = pts
	parent.add_child(wz)
	wz.owner = owner


func _add_exposure_zone(parent: Node, owner: Node, zname: String, pos: Vector2, sz: Vector2, level: int, strata_name: StringName) -> void:
	var ez := ExposureZoneScene.instantiate() as ExposureZone
	ez.name = zname
	ez.position = pos
	ez.zone_size = sz
	ez.exposure = level
	ez.strata = strata_name
	parent.add_child(ez)
	ez.owner = owner


func _add_spore(parent: Node, owner: Node, sname: String, pos: Vector2, amber: bool, energy: float) -> void:
	var sp := GlowSporeScene.instantiate() as GlowSpore
	sp.name = sname
	sp.position = pos
	sp.is_amber = amber
	sp.base_energy = energy
	parent.add_child(sp)
	sp.owner = owner


func _add_resource(parent: Node, owner: Node, rname: String, pos: Vector2, rtype: int) -> void:
	var rn := ResourceNodeScene.instantiate() as ResourceNode
	rn.name = rname
	rn.position = pos
	rn.resource_type = rtype
	parent.add_child(rn)
	rn.owner = owner


func _add_particles(root: Node) -> void:
	var motes := GPUParticles2D.new()
	motes.name = "ThicketDustParticles"
	motes.position = Vector2(840, 440)
	motes.amount = 65
	motes.lifetime = 8.0
	motes.preprocess = 4.0
	var pm1 := ParticleProcessMaterial.new()
	pm1.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm1.emission_box_extents = Vector3(800, 220, 1)
	pm1.gravity = Vector3(1.5, -2.5, 0)
	pm1.initial_velocity_min = 2.0
	pm1.initial_velocity_max = 6.0
	var ramp1 := Gradient.new()
	ramp1.colors = PackedColorArray([Color(1.0, 0.9, 0.6, 0.0), Color(1.05, 0.94, 0.68, 0.55), Color(1.0, 0.9, 0.6, 0.0)])
	ramp1.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var rtex1 := GradientTexture1D.new()
	rtex1.gradient = ramp1
	pm1.color_ramp = rtex1
	motes.process_material = pm1
	root.add_child(motes)
	motes.owner = root

	var pollen := GPUParticles2D.new()
	pollen.name = "CanopyPollenParticles"
	pollen.position = Vector2(840, 115)
	pollen.amount = 45
	pollen.lifetime = 6.0
	pollen.preprocess = 3.0
	var pm2 := ParticleProcessMaterial.new()
	pm2.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm2.emission_box_extents = Vector3(760, 95, 1)
	pm2.gravity = Vector3(4.0, 7.0, 0)
	pm2.initial_velocity_min = 4.0
	pm2.initial_velocity_max = 10.0
	var ramp2 := Gradient.new()
	ramp2.colors = PackedColorArray([Color(1.0, 0.95, 0.65, 0.0), Color(1.1, 1.0, 0.65, 0.65), Color(1.0, 0.9, 0.55, 0.0)])
	ramp2.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var rtex2 := GradientTexture1D.new()
	rtex2.gradient = ramp2
	pm2.color_ramp = rtex2
	pollen.process_material = pm2
	root.add_child(pollen)
	pollen.owner = root


func _populate_fore_parallax(parent: Node, owner: Node) -> void:
	var fg_col_dark := Color(0.039, 0.075, 0.055, 0.88)
	var fg_col_leaf := Color(0.067, 0.125, 0.086, 0.82)

	var shapes := [
		{"name": "ForeCornerLeftBottom", "col": fg_col_dark, "pts": PackedVector2Array([
			Vector2(-40, 560), Vector2(35, 590), Vector2(85, 675), Vector2(140, 820), Vector2(-60, 820)
		])},
		{"name": "ForeLeafArchWest", "col": fg_col_leaf, "pts": PackedVector2Array([
			Vector2(180, -35), Vector2(245, -35), Vector2(228, 36), Vector2(195, 64), Vector2(170, 22)
		])},
		{"name": "ForeLeafArchMid", "col": fg_col_leaf, "pts": PackedVector2Array([
			Vector2(775, -35), Vector2(850, -35), Vector2(835, 42), Vector2(790, 58), Vector2(760, 18)
		])},
		{"name": "ForeCornerRightBottom", "col": fg_col_dark, "pts": PackedVector2Array([
			Vector2(1580, 620), Vector2(1690, 540), Vector2(1760, 820), Vector2(1510, 820)
		])},
		{"name": "ForeHangingStemEast", "col": fg_col_dark, "pts": PackedVector2Array([
			Vector2(1380, -35), Vector2(1435, -35), Vector2(1420, 48), Vector2(1385, 72), Vector2(1368, 25)
		])},
	]
	for s in shapes:
		var poly := Polygon2D.new()
		poly.name = s["name"]
		poly.color = s["col"]
		poly.polygon = s["pts"]
		parent.add_child(poly)
		poly.owner = owner
