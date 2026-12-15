extends Node

const MAP_COLS := 72
const MAP_ROWS := 54
const TILE_SIZE := 16

const TILESET_PNG := "res://assets/sprites/tiles/moss_tileset.png"
const TILESET_RES := "res://assets/sprites/tiles/moss_tileset.tres"
const OUTPUT_SCENE := "res://src/world/VerticalSliceMVP.tscn"

# Atlas coordinates (col, row)
const T_PEAT_TOP      := Vector2i(0, 0)
const T_PEAT_FILL     := Vector2i(1, 0)
const T_PEAT_LEFT     := Vector2i(2, 0)
const T_PEAT_RIGHT    := Vector2i(3, 0)
const T_PEAT_UNDER    := Vector2i(4, 0)
const T_PEAT_ROOT     := Vector2i(5, 0)
const T_PEAT_MOSS_TOP := Vector2i(6, 0)
const T_PEAT_BG       := Vector2i(7, 0)

const T_MOSS_TOP      := Vector2i(0, 1)
const T_MOSS_FILL     := Vector2i(1, 1)
const T_MOSS_LEFT     := Vector2i(2, 1)
const T_MOSS_RIGHT    := Vector2i(3, 1)
const T_MOSS_UNDER    := Vector2i(4, 1)
const T_BURROW_BG     := Vector2i(5, 1)
const T_MOSS_CAP_L    := Vector2i(6, 1)
const T_MOSS_CAP_R    := Vector2i(7, 1)

const T_CANOPY_TOP    := Vector2i(0, 2)
const T_CANOPY_FILL   := Vector2i(1, 2)
const T_CANOPY_LEFT   := Vector2i(2, 2)
const T_CANOPY_RIGHT  := Vector2i(3, 2)
const T_CANOPY_UNDER  := Vector2i(4, 2)
const T_CANOPY_BRIDGE := Vector2i(5, 2)
const T_CANOPY_TIP_L  := Vector2i(6, 2)
const T_CANOPY_TIP_R  := Vector2i(7, 2)

const T_PROP_TUFT     := Vector2i(3, 3)
const T_PROP_POLLEN   := Vector2i(4, 3)
const T_PROP_ALGAE    := Vector2i(5, 3)
const T_PROP_BUD      := Vector2i(6, 3)
const T_PROP_DEW      := Vector2i(7, 3)


func _ready() -> void:
	var tileset := _create_and_save_tileset()
	_build_and_save_scene(tileset)
	print("Built VerticalSliceMVP.tscn and moss_tileset.tres successfully.")
	get_tree().quit()


func _create_and_save_tileset() -> TileSet:
	var ts := TileSet.new()
	ts.tile_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_physics_layer(0)
	ts.set_physics_layer_collision_layer(0, 1) # WorldSolid
	ts.set_physics_layer_collision_mask(0, 0)

	var source := TileSetAtlasSource.new()
	source.texture = load(TILESET_PNG) as Texture2D
	source.texture_region_size = Vector2i(TILE_SIZE, TILE_SIZE)
	ts.add_source(source, 0)

	var full_poly := PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, 8), Vector2(-8, 8)
	])

	for row in range(4):
		for col in range(8):
			var coords := Vector2i(col, row)
			source.create_tile(coords)
			var is_non_solid := (row == 3) or (coords == T_PEAT_BG) or (coords == T_BURROW_BG)
			if not is_non_solid:
				var td := source.get_tile_data(coords, 0)
				td.add_collision_polygon(0)
				td.set_collision_polygon_points(0, 0, full_poly)

	var err := ResourceSaver.save(ts, TILESET_RES)
	assert(err == OK, "Failed saving moss_tileset.tres")
	return load(TILESET_RES) as TileSet


func _build_and_save_scene(tileset: TileSet) -> void:
	var root := Node2D.new()
	root.name = "VerticalSliceMVP"
	root.set_script(load("res://src/world/VerticalSliceMVP.gd"))

	# Depth CanvasModulate
	var depth_mod := CanvasModulate.new()
	depth_mod.name = "DepthModulate"
	depth_mod.color = Color(0.549, 0.639, 0.569, 1.0)
	root.add_child(depth_mod)

	# Deep background gradient spanning whole map
	var bg_grad := TextureRect.new()
	bg_grad.name = "BackdropGradient"
	bg_grad.z_index = -40
	bg_grad.position = Vector2.ZERO
	bg_grad.size = Vector2(MAP_COLS * TILE_SIZE, MAP_ROWS * TILE_SIZE)
	bg_grad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.36, 0.72, 1.0])
	grad.colors = PackedColorArray([
		Color(0.184, 0.286, 0.169, 1.0), # Sunlit green glow top
		Color(0.098, 0.169, 0.125, 1.0), # Dense moss middle
		Color(0.055, 0.086, 0.067, 1.0), # Deep damp shadow
		Color(0.039, 0.051, 0.043, 1.0), # Dark peat bottom
	])
	var grad_tex := GradientTexture2D.new()
	grad_tex.gradient = grad
	grad_tex.fill_from = Vector2(0.5, 0.0)
	grad_tex.fill_to = Vector2(0.5, 1.0)
	grad_tex.width = 64
	grad_tex.height = 256
	bg_grad.texture = grad_tex
	bg_grad.stretch_mode = TextureRect.STRETCH_SCALE
	root.add_child(bg_grad)

	# Layer 1: Parallax Deep Stems (Z = -30)
	var p_deep := _make_parallax_sprite(
		"ParallaxDeepStems", -30, Vector2(0.3, 0.3), Vector2(480, 270), 3,
		"res://assets/sprites/vfx/bg_deep_stems.png", 3.2, Color(0.85, 0.92, 0.85, 0.9)
	)
	root.add_child(p_deep)

	# Layer 2: Parallax Mid Leaves (Z = -10)
	var p_mid := _make_parallax_sprite(
		"ParallaxMidLeaves", -10, Vector2(0.65, 0.65), Vector2(480, 270), 3,
		"res://assets/sprites/vfx/bg_mid_leaves.png", 1.4, Color(0.95, 1.0, 0.95, 0.88)
	)
	root.add_child(p_mid)

	# Additive Sunbeams streaming from Canopy
	var sunbeams := Node2D.new()
	sunbeams.name = "Sunbeams"
	sunbeams.z_index = -5
	root.add_child(sunbeams)
	var beam_tex := load("res://assets/sprites/vfx/light_beam.png") as Texture2D
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	for beam_cfg in [
		{"pos": Vector2(180, 128), "scale": Vector2(1.4, 1.35), "rot": 0.14},
		{"pos": Vector2(450, 120), "scale": Vector2(1.6, 1.45), "rot": 0.12},
		{"pos": Vector2(730, 126), "scale": Vector2(1.5, 1.35), "rot": 0.15},
		{"pos": Vector2(960, 134), "scale": Vector2(1.3, 1.25), "rot": 0.12},
	]:
		var b := Sprite2D.new()
		b.texture = beam_tex
		b.material = add_mat
		b.position = beam_cfg["pos"]
		b.scale = beam_cfg["scale"]
		b.rotation = beam_cfg["rot"]
		b.modulate = Color(1.0, 0.96, 0.78, 0.52)
		sunbeams.add_child(b)

	# TileMapLayers
	var bg_tiles := TileMapLayer.new()
	bg_tiles.name = "BackgroundTiles"
	bg_tiles.z_index = -2
	bg_tiles.tile_set = tileset
	root.add_child(bg_tiles)

	var prop_tiles := TileMapLayer.new()
	prop_tiles.name = "PropTiles"
	prop_tiles.z_index = -1
	prop_tiles.tile_set = tileset
	root.add_child(prop_tiles)

	var world_tiles := TileMapLayer.new()
	world_tiles.name = "WorldTiles"
	world_tiles.z_index = 0
	world_tiles.tile_set = tileset
	root.add_child(world_tiles)

	_populate_map_tiles(world_tiles, bg_tiles, prop_tiles)

	# Climbable Stems
	var stems_group := Node2D.new()
	stems_group.name = "ClimbableStems"
	root.add_child(stems_group)
	var stem_scene := load("res://src/world/ClimbableStem.tscn") as PackedScene
	for s_cfg in [
		# Mid-Right shelf stem (y=24 -> y=29)
		{"name": "StemThicketRight", "pos": Vector2(568, 420), "size": Vector2(16, 108)},
		# Canopy Left stem (y=12 -> y=19)
		{"name": "StemCanopyLeft", "pos": Vector2(312, 248), "size": Vector2(16, 136)},
		# Canopy Center stem (y=12 -> y=29)
		{"name": "StemCanopyCenter", "pos": Vector2(504, 326), "size": Vector2(16, 296)},
		# Canopy Right stem (y=14 -> y=24)
		{"name": "StemCanopyRight", "pos": Vector2(856, 304), "size": Vector2(16, 184)},
		# Deep Peat Left shaft (y=29 -> y=49)
		{"name": "StemPeatLeft", "pos": Vector2(464, 624), "size": Vector2(16, 344)},
		# Deep Peat Right shaft (y=24 -> y=49)
		{"name": "StemPeatRight", "pos": Vector2(912, 584), "size": Vector2(16, 424)},
	]:
		var stem := stem_scene.instantiate() as ClimbableStem
		stem.name = s_cfg["name"]
		stem.position = s_cfg["pos"]
		stem.stem_size = s_cfg["size"]
		stems_group.add_child(stem)

	# Water Zones (Burrow pocket, Mid-right hanging droplet, Canopy wind drop pocket, Peat mineral puddle)
	var waters_group := Node2D.new()
	waters_group.name = "WaterZones"
	root.add_child(waters_group)
	var water_scene := load("res://src/world/WaterZone.tscn") as PackedScene
	for w_cfg in [
		{"name": "WaterBurrowPocket", "pos": Vector2(384, 484), "size": Vector2(96, 52)},
		{"name": "WaterMidDroplet", "pos": Vector2(680, 404), "size": Vector2(80, 52)},
		{"name": "WaterCanopyDew", "pos": Vector2(960, 244), "size": Vector2(96, 52)},
		{"name": "WaterPeatPuddle", "pos": Vector2(288, 796), "size": Vector2(112, 44)},
	]:
		var wz := water_scene.instantiate() as WaterZone
		wz.name = w_cfg["name"]
		wz.position = w_cfg["pos"]
		wz.zone_size = w_cfg["size"]
		waters_group.add_child(wz)

	# Exposure Zones (SHELTERED / PARTIAL / EXPOSED)
	var exposures_group := Node2D.new()
	exposures_group.name = "ExposureZones"
	root.add_child(exposures_group)
	var exp_scene := load("res://src/world/ExposureZone.tscn") as PackedScene
	for e_cfg in [
		{"name": "ExposureCanopy", "pos": Vector2(576, 144), "size": Vector2(1120, 280), "level": ExposureZone.ExposureLevel.EXPOSED},
		{"name": "ExposureThicket", "pos": Vector2(576, 432), "size": Vector2(1120, 288), "level": ExposureZone.ExposureLevel.PARTIAL},
		{"name": "ExposureBurrow", "pos": Vector2(224, 424), "size": Vector2(192, 96), "level": ExposureZone.ExposureLevel.SHELTERED},
		{"name": "ExposureDeepPeat", "pos": Vector2(576, 720), "size": Vector2(1120, 288), "level": ExposureZone.ExposureLevel.SHELTERED},
	]:
		var ez := exp_scene.instantiate() as ExposureZone
		ez.name = e_cfg["name"]
		ez.position = e_cfg["pos"]
		ez.zone_size = e_cfg["size"]
		ez.exposure = e_cfg["level"]
		exposures_group.add_child(ez)

	# Markers (Starter Shelter + Wind Drop Point)
	var shelter_marker := Marker2D.new()
	shelter_marker.name = "ShelterMarker"
	shelter_marker.position = Vector2(216, 456)
	root.add_child(shelter_marker)

	var wind_drop := Marker2D.new()
	wind_drop.name = "WindDropPointRight"
	wind_drop.position = Vector2(960, 236)
	wind_drop.add_to_group("wind_drop_points", true)
	root.add_child(wind_drop)

	# PointLight2Ds
	var light_tex := load("res://assets/sprites/vfx/radial_light.png") as Texture2D
	for l_cfg in [
		{"name": "CanopyLight1", "pos": Vector2(210, 88), "scale": 3.8, "col": Color(1.0, 0.957, 0.761, 1.0), "energy": 1.05},
		{"name": "CanopyLight2", "pos": Vector2(560, 72), "scale": 4.2, "col": Color(1.0, 0.957, 0.761, 1.0), "energy": 1.05},
		{"name": "CanopyLight3", "pos": Vector2(950, 88), "scale": 3.8, "col": Color(1.0, 0.957, 0.761, 1.0), "energy": 1.05},
		{"name": "BurrowLight", "pos": Vector2(216, 432), "scale": 2.1, "col": Color(1.0, 0.894, 0.659, 1.0), "energy": 1.25},
		{"name": "PeatGlowLeft", "pos": Vector2(200, 760), "scale": 2.4, "col": Color(0.486, 0.769, 0.345, 1.0), "energy": 0.95},
		{"name": "PeatGlowRight", "pos": Vector2(780, 760), "scale": 2.2, "col": Color(0.486, 0.769, 0.345, 1.0), "energy": 0.85},
	]:
		var pl := PointLight2D.new()
		pl.name = l_cfg["name"]
		pl.position = l_cfg["pos"]
		pl.texture = light_tex
		pl.texture_scale = l_cfg["scale"]
		pl.color = l_cfg["col"]
		pl.energy = l_cfg["energy"]
		root.add_child(pl)

	# Layer 6: Parallax Foreground Ocular Leaves (Z = 40)
	var p_fg := _make_parallax_sprite(
		"ParallaxForegroundLeaves", 40, Vector2(1.25, 0.0), Vector2(480, 0), 3,
		"res://assets/sprites/vfx/fg_ocular_leaves.png", 3.5, Color(1.0, 1.0, 1.0, 0.78)
	)
	root.add_child(p_fg)

	# Layer 7: Floating Micro-Spores GPUParticles2D (Z = 50)
	var spores := GPUParticles2D.new()
	spores.name = "SporeParticles"
	spores.z_index = 50
	spores.position = Vector2(576, 432)
	spores.amount = 54
	spores.lifetime = 6.5
	spores.preprocess = 3.0
	spores.texture = load("res://assets/sprites/vfx/spore_particle.png") as Texture2D
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(560, 410, 1)
	pmat.gravity = Vector3(2.5, -5.5, 0)
	pmat.initial_velocity_min = 2.0
	pmat.initial_velocity_max = 8.0
	pmat.scale_min = 0.6
	pmat.scale_max = 1.25
	pmat.color = Color(0.98, 0.95, 0.72, 0.55)
	spores.process_material = pmat
	root.add_child(spores)

	# Player + FollowCamera (owned directly by VerticalSliceMVP so PackedScene saves it cleanly)
	var player_scene := load("res://src/player/Player.tscn") as PackedScene
	var player := player_scene.instantiate() as Player
	player.name = "Player"
	player.position = Vector2(216, 456)
	root.add_child(player)

	var cam := Camera2D.new()
	cam.name = "FollowCamera"
	cam.position = Vector2(216, 456)
	cam.enabled = true
	cam.limit_left = 0
	cam.limit_top = 0
	cam.limit_right = MAP_COLS * TILE_SIZE
	cam.limit_bottom = MAP_ROWS * TILE_SIZE
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 6.0
	root.add_child(cam)

	# Microscope Ocular Vignette (layer 5, under HUD layer 10)
	var ocular_layer := CanvasLayer.new()
	ocular_layer.name = "OcularOverlay"
	ocular_layer.layer = 5
	var ocular_rect := ColorRect.new()
	ocular_rect.name = "VignetteRect"
	ocular_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	ocular_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vig_mat := ShaderMaterial.new()
	vig_mat.shader = load("res://assets/shaders/ocular_vignette.gdshader") as Shader
	ocular_rect.material = vig_mat
	ocular_layer.add_child(ocular_rect)
	root.add_child(ocular_layer)

	# HUD
	var hud_scene := load("res://src/ui/HUD.tscn") as PackedScene
	var hud := hud_scene.instantiate()
	hud.name = "HUD"
	root.add_child(hud)

	# Set owner recursively so PackedScene serializes everything cleanly
	_set_owner_recursive(root, root)

	var packed := PackedScene.new()
	var pack_err := packed.pack(root)
	assert(pack_err == OK, "Failed packing VerticalSliceMVP")
	var save_err := ResourceSaver.save(packed, OUTPUT_SCENE)
	assert(save_err == OK, "Failed saving VerticalSliceMVP.tscn")
	root.free()


func _make_parallax_sprite(
	node_name: String, z_val: int, scroll: Vector2, repeat_sz: Vector2,
	repeats: int, tex_path: String, blur_px: float, tint: Color
) -> Parallax2D:
	var p := Parallax2D.new()
	p.name = node_name
	p.z_index = z_val
	p.scroll_scale = scroll
	p.repeat_size = repeat_sz
	p.repeat_times = repeats
	var sp := Sprite2D.new()
	sp.name = "LayerSprite"
	sp.centered = false
	sp.texture = load(tex_path) as Texture2D
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/blur_layer.gdshader") as Shader
	mat.set_shader_parameter(&"blur_radius", blur_px)
	mat.set_shader_parameter(&"tint_color", tint)
	sp.material = mat
	p.add_child(sp)
	return p


func _set_owner_recursive(node: Node, owner_root: Node) -> void:
	for child in node.get_children():
		child.owner = owner_root
		# Keep instantiated scene internals owned by their PackedScene, not duplicated
		if child.scene_file_path.is_empty():
			_set_owner_recursive(child, owner_root)


func _fill_rect(layer: TileMapLayer, x0: int, y0: int, x1: int, y1: int, atlas: Vector2i) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			layer.set_cell(Vector2i(x, y), 0, atlas)


func _populate_map_tiles(world: TileMapLayer, bg: TileMapLayer, props: TileMapLayer) -> void:
	# Outer containment walls (left/right/bottom + upper sky rim)
	_fill_rect(world, 0, 0, 1, 35, T_MOSS_FILL)
	_fill_rect(world, 0, 36, 1, 53, T_PEAT_FILL)
	_fill_rect(world, 70, 0, 71, 35, T_MOSS_FILL)
	_fill_rect(world, 70, 36, 71, 53, T_PEAT_FILL)
	_fill_rect(world, 0, 52, 71, 53, T_PEAT_FILL)
	_fill_rect(world, 0, 0, 71, 0, T_CANOPY_UNDER) # Top frame cap

	# =========================================================
	# ZONE 3: DEEP PEAT & RHIZOIDS (rows 36..53)
	# =========================================================
	_fill_rect(bg, 2, 36, 69, 51, T_PEAT_BG)
	# Peat ceiling dividing Thicket and Deep Peat (with 2 shafts at x=28..29 and x=56..57)
	_fill_rect(world, 2, 36, 27, 36, T_PEAT_MOSS_TOP)
	_fill_rect(world, 2, 37, 27, 38, T_PEAT_FILL)
	_fill_rect(world, 2, 39, 27, 39, T_PEAT_UNDER)

	_fill_rect(world, 30, 36, 55, 36, T_PEAT_MOSS_TOP)
	_fill_rect(world, 30, 37, 55, 38, T_PEAT_FILL)
	_fill_rect(world, 30, 39, 55, 39, T_PEAT_UNDER)

	_fill_rect(world, 58, 36, 69, 36, T_PEAT_MOSS_TOP)
	_fill_rect(world, 58, 37, 69, 38, T_PEAT_FILL)
	_fill_rect(world, 58, 39, 69, 39, T_PEAT_UNDER)

	# Peat floor at y=49, with recessed mineral puddle basin at x=15..20 (floor y=51)
	_fill_rect(world, 2, 49, 14, 49, T_PEAT_TOP)
	_fill_rect(world, 2, 50, 14, 51, T_PEAT_FILL)
	_fill_rect(world, 15, 51, 20, 51, T_PEAT_TOP)
	_fill_rect(world, 21, 49, 69, 49, T_PEAT_TOP)
	_fill_rect(world, 21, 50, 69, 51, T_PEAT_FILL)
	# Rootlet accents in peat
	for rx in [4, 9, 24, 34, 44, 53, 64]:
		world.set_cell(Vector2i(rx, 50), 0, T_PEAT_ROOT)
		world.set_cell(Vector2i(rx, 37), 0, T_PEAT_ROOT)
	# Peat alcove shelf for exploration
	_fill_rect(world, 36, 44, 45, 44, T_PEAT_TOP)
	_fill_rect(world, 36, 45, 45, 45, T_PEAT_UNDER)
	# Glowing algae/spore props on peat floor
	for ax in [8, 12, 38, 42, 51, 61]:
		props.set_cell(Vector2i(ax, 48), 0, T_PROP_ALGAE)

	# =========================================================
	# ZONE 2: DENSE MOSS THICKET (rows 18..35)
	# =========================================================
	# Starter Burrow (x=7..20, floor y=29, roof y=22..23, left wall x=7)
	_fill_rect(bg, 8, 24, 20, 28, T_BURROW_BG)
	_fill_rect(world, 7, 22, 7, 29, T_MOSS_RIGHT)
	_fill_rect(world, 8, 22, 19, 22, T_MOSS_TOP)
	_fill_rect(world, 8, 23, 19, 23, T_MOSS_UNDER)
	_fill_rect(world, 8, 29, 20, 29, T_MOSS_TOP)
	_fill_rect(world, 8, 30, 20, 31, T_MOSS_FILL)
	props.set_cell(Vector2i(11, 28), 0, T_PROP_BUD)
	props.set_cell(Vector2i(16, 28), 0, T_PROP_BUD)
	props.set_cell(Vector2i(14, 28), 0, T_PROP_DEW)

	# Water Pocket 1 (Burrow Oasis: basin x=21..26 floor at y=32)
	_fill_rect(world, 21, 32, 26, 33, T_MOSS_TOP)
	_fill_rect(world, 21, 34, 26, 35, T_MOSS_FILL)

	# Central Thicket Terrace (x=27, gap x=28..29 for PeatLeft shaft, then x=30..35 at y=29)
	world.set_cell(Vector2i(27, 29), 0, T_MOSS_TOP)
	_fill_rect(world, 27, 30, 27, 32, T_MOSS_FILL)
	_fill_rect(world, 30, 29, 35, 29, T_MOSS_TOP)
	_fill_rect(world, 30, 30, 35, 31, T_MOSS_FILL)
	props.set_cell(Vector2i(33, 28), 0, T_PROP_TUFT)

	# Upper-Mid Thicket Corridor + Cupped Water Pocket 2 (Mid-Right Hanging Droplet)
	_fill_rect(world, 36, 24, 39, 24, T_MOSS_TOP)
	_fill_rect(world, 36, 25, 39, 27, T_MOSS_FILL)
	# Droplet basin x=40..44 floor at y=27
	_fill_rect(world, 40, 27, 44, 27, T_MOSS_TOP)
	_fill_rect(world, 40, 28, 44, 28, T_MOSS_UNDER)
	# Right corridor x=45..55 at y=24, gap x=56..57 for PeatRight shaft, x=58..65 at y=24
	_fill_rect(world, 45, 24, 55, 24, T_MOSS_TOP)
	_fill_rect(world, 45, 25, 45, 27, T_MOSS_FILL)
	_fill_rect(world, 46, 25, 55, 25, T_MOSS_UNDER)
	_fill_rect(world, 58, 24, 65, 24, T_MOSS_TOP)
	_fill_rect(world, 58, 25, 65, 25, T_MOSS_UNDER)
	props.set_cell(Vector2i(48, 23), 0, T_PROP_TUFT)
	props.set_cell(Vector2i(62, 23), 0, T_PROP_DEW)

	# Lower Left Moss Ledge above Peat (x=4..14, y=33)
	_fill_rect(world, 4, 33, 14, 33, T_MOSS_TOP)
	world.set_cell(Vector2i(15, 33), 0, T_MOSS_CAP_R)
	props.set_cell(Vector2i(7, 32), 0, T_PROP_TUFT)

	# =========================================================
	# ZONE 1: SUNLIT CANOPY (rows 1..17)
	# =========================================================
	# Mid-Canopy stepping branches (y=19) connecting Center Stem & Left Stem
	_fill_rect(world, 20, 19, 30, 19, T_CANOPY_BRIDGE)
	_fill_rect(world, 32, 19, 41, 19, T_CANOPY_BRIDGE)
	world.set_cell(Vector2i(19, 19), 0, T_CANOPY_TIP_L)
	world.set_cell(Vector2i(42, 19), 0, T_CANOPY_TIP_R)
	props.set_cell(Vector2i(25, 18), 0, T_PROP_DEW)

	# High Left Canopy Terrace (y=12, x=5..18)
	world.set_cell(Vector2i(5, 12), 0, T_CANOPY_TIP_L)
	_fill_rect(world, 6, 12, 18, 12, T_CANOPY_TOP)
	_fill_rect(world, 6, 13, 18, 13, T_CANOPY_UNDER)
	props.set_cell(Vector2i(9, 11), 0, T_PROP_POLLEN)
	props.set_cell(Vector2i(14, 11), 0, T_PROP_POLLEN)

	# High Central Canopy Arch (y=12, x=21..30 and x=32..43)
	_fill_rect(world, 21, 12, 30, 12, T_CANOPY_TOP)
	_fill_rect(world, 21, 13, 30, 13, T_CANOPY_UNDER)
	_fill_rect(world, 32, 12, 43, 12, T_CANOPY_TOP)
	_fill_rect(world, 32, 13, 43, 13, T_CANOPY_UNDER)
	world.set_cell(Vector2i(44, 12), 0, T_CANOPY_TIP_R)
	props.set_cell(Vector2i(26, 11), 0, T_PROP_POLLEN)
	props.set_cell(Vector2i(37, 11), 0, T_PROP_POLLEN)
	props.set_cell(Vector2i(40, 11), 0, T_PROP_TUFT)

	# Connecting leaf bridge from Central Arch down-right toward Right Canopy Stem (y=15, x=45..52)
	_fill_rect(world, 45, 15, 52, 15, T_CANOPY_BRIDGE)
	world.set_cell(Vector2i(44, 15), 0, T_CANOPY_TIP_L)

	# Far-Right Canopy & Wind Drop Basin (y=14, x=54..56; basin x=57..62 floor y=17; x=63..69 y=14)
	_fill_rect(world, 54, 14, 56, 14, T_CANOPY_TOP)
	_fill_rect(world, 54, 15, 56, 17, T_CANOPY_FILL)
	_fill_rect(world, 57, 17, 62, 17, T_CANOPY_TOP)
	_fill_rect(world, 57, 18, 62, 18, T_CANOPY_UNDER)
	_fill_rect(world, 63, 14, 69, 14, T_CANOPY_TOP)
	_fill_rect(world, 63, 15, 69, 17, T_CANOPY_FILL)
	# Small sheltered canopy side nook overhang (x=66..69, roof y=9)
	_fill_rect(world, 65, 9, 69, 9, T_CANOPY_TOP)
	_fill_rect(world, 65, 10, 69, 10, T_CANOPY_UNDER)
	props.set_cell(Vector2i(67, 13), 0, T_PROP_BUD)
	props.set_cell(Vector2i(64, 13), 0, T_PROP_POLLEN)
