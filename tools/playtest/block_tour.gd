extends Node
## Co widzi gracz, gdy pcha i stoi: losowe miejsca, 8 kierunkow. Liczy, ile postojow ma podpowiedz krawedzi,
## a ile nie mowi nic. Z podgladem (bez --headless) zapisuje zrzuty.
##   godot --path . --fixed-fps 60 res://tools/playtest/BlockTour.tscn -- seed=5 spots=12 out=/tmp/x

const DIRS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]
const HOLD := 100

var _a := {"seed": "5", "spots": "12", "out": "", "shots": "9"}


func _ready() -> void:
	for s in OS.get_cmdline_user_args():
		_a[s.get_slice("=", 0)] = s.get_slice("=", 1)
	_run.call_deferred()


func _keys(d: Vector2) -> void:
	for a: Array in [[&"move_left", -d.x], [&"move_right", d.x], [&"move_up", -d.y], [&"move_down", d.y]]:
		if a[1] > 0.0:
			Input.action_press(a[0])
		else:
			Input.action_release(a[0])


func _run() -> void:
	InfiniteMoss.pending_seed = int(_a.seed)
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	var p: Player = world.player
	for c in range(-3, 4):
		var ch := world._make_chunk(c)
		if ch != null:
			ch.build_all()
	await get_tree().physics_frame
	var hint: BlockHint = p.find_children("*", "BlockHint", true, false)[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = world.world_seed + 77
	var stops := {}
	var shots := 0
	var done := 0
	while done < int(_a.spots):
		var at := Vector2(rng.randf_range(-600, 600), rng.randf_range(200, 650))
		if not p._is_free(at) or world.density_smooth(at + Vector2(0, 6)) <= 0.0 or world.gen.stamps.covers(at, 24.0):
			continue
		done += 1
		for d in DIRS:
			_keys(Vector2.ZERO)
			p.global_position = at
			p.velocity = Vector2.ZERO
			p.hydration = p.max_hydration
			p.state_machine.transition_to(&"Crawl")
			p.reset_physics_interpolation()
			p.smooth_camera.sync_to_target()
			for _i in 10:
				await get_tree().physics_frame
			_keys(d)
			var last := p.global_position
			var still := 0
			for _i in HOLD:
				await get_tree().physics_frame
				still = still + 1 if p.global_position.distance_to(last) < 0.06 else 0
				last = p.global_position
			var st := String(p.state_machine.get_state_name())
			var key := "moves"
			if still > 30:
				key = ("hint " if hint.visible else "SILENT ") + ("wall " if p.is_wall_climbing else "floor ") + st + " " + ("down" if d.y > 0.0 and d.x == 0.0 else ("up" if d.y < 0.0 and d.x == 0.0 else "side"))
				if key.begins_with("SILENT"):
					print("  silent at %s dir %s -> %s n %s" % [at.round(), d, last.round(), p.cling_normal.snapped(Vector2(0.1, 0.1))])
				if _a.out != "" and shots < int(_a.shots) and (key.begins_with(_a.get("only", ""))) and d.y >= -1.0:
					shots += 1
					await RenderingServer.frame_post_draw
					var img := get_viewport().get_texture().get_image()
					img.save_png("%s_%02d.png" % [_a.out, shots])
					print("shot %d: %s dir %s at %s" % [shots, key, d, last.round()])
			stops[key] = int(stops.get(key, 0)) + 1
	_keys(Vector2.ZERO)
	print("BLOCK seed=%s %s" % [_a.seed, stops])
	get_tree().quit()
