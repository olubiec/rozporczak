extends Node
## Dev tool: nagrywa prawdziwe ujecia z gry dla jednego seeda: pasy mapy 1:1 (SubViewport) oraz klipy marszu.
## Usage: xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tools/dev/RecordShowcase.tscn -- <out_dir> <seed> [walk_frames]
## Zapisuje: map_0..2.png (pasy 768x380, kamera x0.5, razem 4608x760 swiata wokol startu), surf_%04d.png (marsz po powierzchni), cave_%04d.png (marsz w jaskini).

const STRIP_W := 1536

func _ready() -> void:
	call_deferred("_run")


func _hide_ui(n: Node) -> void:
	for c in n.get_children():
		if c is CanvasLayer:
			(c as CanvasLayer).visible = false
		else:
			_hide_ui(c)


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var sd: int = int(args[1])
	var nwalk: int = int(args[2]) if args.size() > 2 else 360
	DirAccess.make_dir_recursive_absolute(out)

	# --- pasy mapy: ten sam swiat, kamera 1:1 w duzym SubViewport
	var sv := SubViewport.new()
	sv.size = Vector2i(STRIP_W / 2, 380)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	InfiniteMoss.pending_seed = sd
	var world: Node = load("res://src/world/InfiniteMoss.tscn").instantiate()
	sv.add_child(world)
	var player := world.find_child("Player", true, false) as CharacterBody2D
	var gen: WorldGen = world.gen
	var spawn := player.global_position
	var cam := Camera2D.new()
	sv.add_child(cam)
	cam.zoom = Vector2(0.5, 0.5)
	cam.make_current()
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for k in range(3):
		var cx: float = spawn.x + float(k - 1) * STRIP_W
		player.global_position = Vector2(cx, gen.surface(cx) - 40.0)
		cam.global_position = Vector2(cx, 380.0)
		for _i in range(200):
			await get_tree().process_frame
		_hide_ui(world)
		sv.get_texture().get_image().save_png("%s/map_%d.png" % [out, k])
	print("strips done, spawn=", spawn)

	# --- klipy marszu w prawdziwym widoku gry (320x180)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	cam.queue_free()
	world.queue_free()
	sv.queue_free()
	await get_tree().process_frame
	InfiniteMoss.pending_seed = sd
	var w2: Node = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w2)
	var p2 := w2.find_child("Player", true, false) as CharacterBody2D
	var g2: WorldGen = w2.gen
	for _i in range(120):
		await get_tree().process_frame
	_walk(p2, w2, out + "/surf", nwalk)
	await _walk_done
	# jaskinia
	var found := false
	var cx2 := spawn.x + 200.0
	while not found and cx2 < spawn.x + 6000.0:
		cx2 += 31.0
		for y in range(300, 700, 6):
			if not g2.is_solid(cx2, float(y)):
				var fy := g2.floor_below(cx2, float(y))
				if fy > 0 and g2.ceiling_above(cx2, fy - 4.0, 70.0) > 0 and g2.floor_below(cx2 + 60.0, fy - 20.0) > 0:
					p2.global_position = Vector2(cx2, fy - 12.0)
					p2.velocity = Vector2.ZERO
					found = true
					break
	for _i in range(120):
		await get_tree().process_frame
	_walk(p2, w2, out + "/cave", nwalk)
	await _walk_done
	print("done seed ", sd)
	get_tree().quit()


signal _walk_done

func _walk(p: CharacterBody2D, w: Node, prefix: String, n: int) -> void:
	Engine.time_scale = 2.5
	Input.action_press(&"move_right")
	var k := 0
	for f in range(n):
		await get_tree().process_frame
		if f % 2 == 0:
			get_viewport().get_texture().get_image().save_png("%s_%04d.png" % [prefix, k])
			k += 1
	Input.action_release(&"move_right")
	Engine.time_scale = 1.0
	print(prefix, " frames ", k, " end x=", p.global_position.x)
	_walk_done.emit()
