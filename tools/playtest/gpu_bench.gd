extends Node
## Czas klatki z rysowaniem: ktora warstwa obrazu ile kosztuje. Wymaga okna (nie --headless).
##   godot --path . --disable-vsync res://tools/playtest/GpuBench.tscn -- seed=5

var world: InfiniteMoss
var p: Player


func _ready() -> void:
	call_deferred("_run")


func _measure(label: String, frames: int = 90) -> void:
	for _i in 20:
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	var worst := 0
	var last := t
	for _i in frames:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		worst = maxi(worst, now - last)
		last = now
	print("GPU %-28s avg %6.2f ms  max %6.2f  draw calls %4d  objects %5d" % [label, (last - t) / 1000.0 / frames, worst / 1000.0,
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])


func _run() -> void:
	Engine.max_fps = 0
	# inaczej FrameWatch w trakcie pomiaru sam wylacza ozdoby
	Settings.graphics = Settings.Graphics.FULL
	InfiniteMoss.pending_seed = 5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			InfiniteMoss.pending_seed = int(a.get_slice("=", 1))
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	world = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	p = world.player
	while world.chunks.values().any(func(c: TerrainChunk) -> bool: return not c.is_done()):
		await get_tree().process_frame
	await _measure("old view")
	world.refresh_view(true)
	await _measure("smooth view")
	var env: WorldEnvironment = world.get_node("WorldEnvironment")
	env.environment.glow_enabled = false
	await _measure("  without glow")
	env.environment.glow_enabled = true
	for n: CanvasItem in [world.grade_rect, world.get_node("LightShafts"), world.get_node("Terrain"), world.get_node("WaterCells"), world._backdrops[0], world.get_node("HUD/HUDRoot") if world.has_node("HUD/HUDRoot") else null]:
		if n == null or not n.visible:
			continue
		n.visible = false
		await _measure("  without " + n.name)
		n.visible = true
	get_tree().root.size = Vector2i(1920, 1080)
	await _measure("smooth view 1080p")
	get_tree().quit()
