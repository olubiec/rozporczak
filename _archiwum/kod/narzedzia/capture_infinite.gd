extends Node
## Dev tool: zrzuty z nieskonczonego swiata. Usage:
## xvfb-run godot --path . res://tools/dev/CaptureInfinite.tscn -- <out_dir> <seed> [walk]
## Zapisuje: start, kilka miejsc po teleporcie, i (z "walk") sekwencje klatek marszu.

func _ready() -> void:
	call_deferred("_run")

func _shot(path: String) -> void:
	get_viewport().get_texture().get_image().save_png(path)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://cap"
	var sd: int = int(args[1]) if args.size() > 1 else 1
	DirAccess.make_dir_recursive_absolute(out_dir)
	InfiniteMoss.pending_seed = sd
	var t0 := Time.get_ticks_msec()
	var world: Node = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(world)
	print("world ready in ms: ", Time.get_ticks_msec() - t0)
	var player := world.find_child("Player", true, false) as CharacterBody2D
	for _i in range(90):
		await get_tree().process_frame
	_shot(out_dir + "/start.png")
	for c in [40, 41, 42]:
		var ch := world._make_chunk(c) as TerrainChunk
		var line := "chunk %d stages ms:" % c
		while not ch.is_done():
			var ts := Time.get_ticks_usec()
			ch.advance()
			line += " %.1f" % (float(Time.get_ticks_usec() - ts) / 1000.0)
		print(line)
	var sx := player.global_position.x
	var worst := 0.0
	var k := 0
	for dx in [900.0, 2200.0, -1500.0, 5200.0]:
		var gen: WorldGen = world.gen
		var x: float = sx + dx
		player.global_position = Vector2(x, gen.surface(x) - 40.0)
		player.velocity = Vector2.ZERO
		for _i in range(120):
			var t := Time.get_ticks_usec()
			await get_tree().process_frame
			worst = maxf(worst, float(Time.get_ticks_usec() - t) / 1000.0)
		_shot("%s/spot_%d.png" % [out_dir, k])
		k += 1
	# podziemia: pierwsza jaskinia z podloga na 480-700 px, kilka miejsc
	var gen2: WorldGen = world.gen
	var found := 0
	var cx := sx + 300.0
	while found < 3 and cx < sx + 6000.0:
		cx += 37.0
		for y in range(480, 700, 6):
			if not gen2.is_solid(cx, float(y)):
				var fy := gen2.floor_below(cx, float(y))
				if fy > 0 and gen2.ceiling_above(cx, fy - 4.0, 70.0) > 0:
					player.global_position = Vector2(cx, fy - 12.0)
					player.velocity = Vector2.ZERO
					for _i in range(100):
						await get_tree().process_frame
					_shot("%s/cave_%d.png" % [out_dir, found])
					found += 1
					cx += 700.0
					break
	print("worst frame ms: ", worst, " chunks: ", world.chunks.size())
	if args.size() > 2 and args[2] == "walk":
		Input.action_press(&"move_right")
		for f in range(240):
			await get_tree().process_frame
			if f % 6 == 0:
				_shot("%s/walk_%03d.png" % [out_dir, f / 6])
		Input.action_release(&"move_right")
	print("player at ", player.global_position)
	get_tree().quit()
