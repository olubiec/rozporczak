class_name InfiniteMoss
extends MossCrossSection
## Nieskonczony swiat z seeda. Chunki 256 px sa generowane wokol gracza i zwalniane za jego plecami.
## Seed: argument `-- seed=123` w linii polecen, klawisz F5 losuje nowy swiat, F6 restartuje ten sam.

const MOSS_WORLD_SHADER := "res://assets/shaders/organic_moss_world.gdshader"
const LOAD_RADIUS := 3
const UNLOAD_RADIUS := 6
const FRAME_BUDGET_USEC := 7000

## Ustawiane przed przeladowaniem sceny (F5/F6). 0 = losowy.
static var pending_seed: int = 0

var world_seed: int = 0
var gen: WorldGen
var chunks := {}
var terrain_material: ShaderMaterial
var _last_chunk_x: int = 99999
var _terrain: Node2D
var _seed_label: Label
var _seed_label_time: float = 6.0


func _ready() -> void:
	_resolve_seed()
	gen = WorldGen.new(world_seed)
	_terrain = $Terrain
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = load(MOSS_WORLD_SHADER) as Shader
	terrain_material.set_shader_parameter(&"by_depth", true)
	terrain_material.set_shader_parameter(&"seed_offset", float(world_seed % 97))

	# start: najpierw teren pod nogami, dopiero potem logika swiata
	var spawn := gen.find_spawn()
	var start_chunk := floori(spawn.x / TerrainChunk.CHUNK_W)
	for c in range(start_chunk - 1, start_chunk + 2):
		_make_chunk(c).build_all()
	_last_chunk_x = start_chunk

	player = $Gameplay/Player
	player.global_position = spawn
	player.spawn_position = spawn
	GameState.set_active_shelter(spawn)
	var shelter := (load("res://src/world/ShelterSpot.tscn") as PackedScene).instantiate() as ShelterSpot
	shelter.is_starting_shelter = true
	shelter.position = spawn + Vector2(0, 12)
	$Gameplay.add_child(shelter)

	_build_far_backdrop()
	super._ready()
	_make_seed_label()
	print("[InfiniteMoss] seed=", world_seed, " spawn=", spawn)


func _resolve_seed() -> void:
	if pending_seed != 0:
		world_seed = pending_seed
		pending_seed = 0
		return
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			world_seed = int(a.substr(5))
	if world_seed == 0:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		world_seed = rng.randi_range(1, 999999999)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F5:
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			pending_seed = rng.randi_range(1, 999999999)
			GameState.reset_run()
			get_tree().reload_current_scene()
			return
		elif event.keycode == KEY_F6:
			pending_seed = world_seed
			GameState.reset_run()
			get_tree().reload_current_scene()
			return
	super._unhandled_input(event)


func _configure_camera_limits() -> void:
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.limit_left = -100000000
		cam.limit_right = 100000000
		cam.limit_top = 0
		cam.limit_bottom = int(WorldGen.WORLD_H)
		cam.limit_smoothed = true
		cam.position_smoothing_enabled = true


func _make_chunk(c: int) -> TerrainChunk:
	if chunks.has(c):
		return chunks[c]
	var ch := TerrainChunk.new()
	ch.setup(gen, c, terrain_material)
	_terrain.add_child(ch)
	chunks[c] = ch
	return ch


func _process(delta: float) -> void:
	super._process(delta)
	if player == null:
		return
	var pc := floori(player.global_position.x / TerrainChunk.CHUNK_W)
	if pc != _last_chunk_x:
		_last_chunk_x = pc
		for c in range(pc - LOAD_RADIUS, pc + LOAD_RADIUS + 1):
			_make_chunk(c)
		for c in chunks.keys():
			if absi(int(c) - pc) > UNLOAD_RADIUS:
				(chunks[c] as TerrainChunk).queue_free()
				chunks.erase(c)
	_stream_chunks(pc)
	_follow_camera()
	if _seed_label != null:
		_seed_label_time -= delta
		if _seed_label_time <= 0.0:
			_seed_label.queue_free()
			_seed_label = null


## Dobudowuje najblizszy niedokonczony chunk, w limicie czasu na klatke.
func _stream_chunks(pc: int) -> void:
	var t0 := Time.get_ticks_usec()
	while Time.get_ticks_usec() - t0 < FRAME_BUDGET_USEC:
		var best: TerrainChunk = null
		var best_d := 1 << 30
		for c in chunks:
			var ch: TerrainChunk = chunks[c]
			if not ch.is_done() and absi(int(c) - pc) < best_d:
				best_d = absi(int(c) - pc)
				best = ch
		if best == null:
			return
		best.advance()


func _follow_camera() -> void:
	var px := player.global_position.x
	if light_shafts != null:
		(light_shafts as Node2D).global_position.x = px - 840.0
	for n in ["ThicketDustParticles", "CanopyPollenParticles"]:
		var p := get_node_or_null(n) as Node2D
		if p != null:
			p.global_position.x = px


func _build_far_backdrop() -> void:
	# dalekie sylwety pedow i duze liscie na pierwszym planie: powtarzane w nieskonczonosc przez Parallax2D
	var bd := MossBackdropGenerator.new()
	bd.name = "FarBackdrop"
	bd.parallax_only = true
	bd.world_rect = Rect2(0.0, 0.0, 900.0, 760.0)
	bd.generator_seed = int(WorldGen.hash2(world_seed, 1, 4107))
	add_child(bd)
	var back := $BackParallax as Parallax2D
	back.repeat_size = Vector2(900.0 * 1.0, 0.0)
	var fore := $ForeParallax as Parallax2D
	fore.repeat_size = Vector2(900.0 * 1.2 + 320.0, 0.0)
	fore.repeat_times = 5


func _make_seed_label() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 70
	add_child(layer)
	_seed_label = Label.new()
	_seed_label.text = "Seed: %d   [F5] nowy swiat" % world_seed
	_seed_label.add_theme_font_size_override("font_size", 8)
	_seed_label.position = Vector2(4, 168)
	layer.add_child(_seed_label)
	_seed_label.tree_exited.connect(func(): layer.queue_free())
