extends Node
## Czy gra zwalnia z czasem: losowy gracz chodzi i kopie w coraz to innych miejscach, co minute gry wypisuje
## czas klatki, liczbe wezlow, obiektow i pamiec.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/Soak.tscn -- seed=5 min=6


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _run() -> void:
	InfiniteMoss.pending_seed = _arg("seed", 5)
	GameState.reset_run()
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	var p: Player = world.player
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var keys: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"brush_dig"]
	p.brush.using_pad = true
	for m in _arg("min", 6):
		var ms := PackedFloat32Array()
		var last := Time.get_ticks_usec()
		for f in 3600:
			if f % 60 == 0:
				for k in keys:
					if rng.randf() < (0.4 if k == &"brush_dig" else 0.3):
						Input.action_press(k)
					else:
						Input.action_release(k)
				p.brush.carry.clear()
			if f % 900 == 899:
				var x := rng.randf_range(-1200.0, 1200.0)
				p.global_position = Vector2(x, world.gen.surface(x) - 12.0)
				p.velocity = Vector2.ZERO
			p.hydration = p.max_hydration
			await get_tree().process_frame
			var t := Time.get_ticks_usec()
			ms.append((t - last) / 1000.0)
			last = t
		var sum := 0.0
		for v in ms:
			sum += v
		ms.sort()
		print("SOAK min %d  avg %.2f  p95 %.2f  p99 %.2f  max %.1f ms  nodes %d  objects %d  mem %.0f MB  bodies %d" % [m + 1, sum / ms.size(), ms[3420], ms[3564], ms[3599],
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT), OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.PHYSICS_2D_ACTIVE_OBJECTS)])
	get_tree().quit()
