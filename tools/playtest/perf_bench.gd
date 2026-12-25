extends Node
## Koszt CPU jednej klatki (fizyka + proces, bez GPU) w typowych sytuacjach. Z --fixed-fps silnik nie
## czeka na zegar, wiec czas miedzy klatkami to czysta praca. Budzet na 60 kl./s to 16,7 ms.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/PerfBench.tscn -- seed=5

var world: InfiniteMoss
var p: Player


func _ready() -> void:
	call_deferred("_run")


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _measure(label: String, frames: int, each: Callable = Callable()) -> void:
	var t: Array[int] = []
	await get_tree().process_frame
	var last := Time.get_ticks_usec()
	for i in frames:
		if each.is_valid():
			each.call(i)
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		t.append(now - last)
		last = now
	t.sort()
	var sum := 0
	for v in t:
		sum += v
	var late := t.filter(func(v: int) -> bool: return v > 16667).size()
	print("PERF %-22s avg %5.2f  p50 %5.2f  p95 %5.2f  p99 %5.2f  max %6.2f ms  >16.7ms: %d/%d" % [label, sum / 1000.0 / frames, t[frames / 2] / 1000.0, t[int(frames * 0.95)] / 1000.0, t[int(frames * 0.99)] / 1000.0, t[-1] / 1000.0, late, frames])


func _run() -> void:
	InfiniteMoss.pending_seed = _arg("seed", 5)
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var t0 := Time.get_ticks_msec()
	world = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	p = world.player
	print("PERF load %d ms" % (Time.get_ticks_msec() - t0))
	await _measure("first 5 s", 300)
	await _measure("streaming rest", 600)
	await _measure("idle at home", 400)
	Input.action_press(&"move_right")
	await _measure("walk right", 900, func(i: int) -> void:
		p.hydration = p.max_hydration
		if i % 90 == 60:
			Input.action_press(&"move_up")
		elif i % 90 == 89:
			Input.action_release(&"move_up"))
	Input.action_release(&"move_right")
	Input.action_release(&"move_up")
	p.brush.using_pad = true
	Input.action_press(&"aim_down", 1.0)
	Input.action_press(&"brush_dig")
	await _measure("dig", 300, func(_i: int) -> void:
		p.hydration = p.max_hydration
		p.brush.carry.clear())
	Input.action_release(&"brush_dig")
	Input.action_release(&"aim_down")
	WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
	await _measure("downpour", 700)
	for id in 3:
		GameState.tuns[id + 1] = {"awake": true, "fed": 0, "hungry": false}
		EventBus.tun_awakened.emit(id + 1)
	GameState.colony = 12
	EventBus.colony_changed.emit(12, 0)
	var spots := 0
	for k in 40:
		var x := world.player.spawn_position.x - 200.0 + 10.0 * k
		var y := world.gen.floor_below(x, world.player.spawn_position.y - 10.0)
		if y > 0.0 and spots < 12:
			world.add_patch(Vector2(x, y))
			spots += 1
	GameState.mark_deed(&"source_unclogged")
	world._on_source_unclogged()
	p.reset_to_shelter()
	await _measure("late game, Source open", 600)
	world._configure_camera_limits()
	var ts := Time.get_ticks_usec()
	for _i in 20:
		WaterSim.step()
	print("PERF WaterSim.step %.2f ms" % ((Time.get_ticks_usec() - ts) / 20000.0))
	ts = Time.get_ticks_usec()
	SaveGame.path = "user://perf_bench.dat"
	var saved := SaveGame.write(world)
	print("PERF save %.1f ms (%s)" % [(Time.get_ticks_usec() - ts) / 1000.0, saved])
	SaveGame.delete()
	get_tree().quit()
