extends Node
## Ile wody stoi w startowej norce po pierwszym deszczu i minute pozniej (px nad podloga), dla kilku swiatow.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/FloodTour.tscn -- from=1 n=4


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _depth(at: Vector2) -> float:
	var foot := at
	for i in 40:
		if WaterSim.is_solid_cell(WaterSim.world_to_cell(foot)):
			break
		foot.y += 2.0
	var s := WaterSim.surface_y_at(foot + Vector2(0, -5))
	return maxf(0.0, foot.y - s) if is_finite(s) else 0.0


func _run() -> void:
	WeatherManager.auto_cycle = false
	for s in range(_arg("from", 1), _arg("from", 1) + _arg("n", 4)):
		InfiniteMoss.pending_seed = s
		GameState.reset_run()
		var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
		add_child(world)
		for i in 60:
			await get_tree().physics_frame
		var home := world.player.spawn_position
		if _arg("why", 0) == 1:
			for i in range(-12, 13):
				var x := i * 24.0
				print("  x %4d grunt %4.0f niecka %2.0f wolne %s%s" % [x, world.gen.surface(x), world.gen.basin_depth(x), not world.gen.is_solid(x, world.gen.surface(x) - 26.0), "  <- norka" if absf(home.x - x) < 12.0 else ""])
		var dry := _depth(home)
		WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
		var peak := 0.0
		while WaterSim.is_raining():
			world.player.hydration = 100.0
			await get_tree().physics_frame
			peak = maxf(peak, _depth(home))
		for i in 1200:
			world.player.hydration = 100.0
			await get_tree().physics_frame
		print("FLOOD seed %d: przed %.0f, szczyt %.0f, po 20 s %.0f px" % [s, dry, peak, _depth(home)])
		world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	get_tree().quit()
