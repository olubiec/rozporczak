extends Node
## Nagranie ruchu niesporczaka w prawdziwym swiecie: klatki 30/s z bliska i pomiary plynnosci.
## godot --fixed-fps 60 --path . res://tools/dev/RecordTardigrade.tscn -- <katalog> <ziarno> <miejsca, np. 0,3,5> [sekundy]
## TARDI_WALK=1: tylko chod w bok. TARDI_DUMP=1: wypisuje os ciala, nogi i linie podloza.
## Bot trzyma "w gore" i kierunek. Zapisuje <katalog>/<miejsce>_<klatka>.png i <katalog>/log.csv.

const CROP := Vector2i(160, 90)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var dir_out := args[0]
	var want := Array(args[2].split(",")).map(func(s: String) -> int: return int(s))
	var secs := float(args[3]) if args.size() > 3 else 8.0
	var walk_only := OS.has_environment("TARDI_WALK") # sam chod po ziemi, bez wspinania
	var save := args.size() < 5
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = int(args[1])
	var w: InfiniteMoss = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(w)
	for i in 4:
		await get_tree().physics_frame
	WaterSim.detach()
	for c in w.get_children():
		if c is CanvasLayer and c.name.to_lower().contains("hud"):
			(c as CanvasLayer).visible = false
	var p := w.player
	var log_ := FileAccess.open(dir_out + "/log_%s.csv" % args[2].replace(",", "_"), FileAccess.WRITE)
	log_.store_line("place,frame,kind,anim,speed,over,swinging,jerk,turn,lag,sx,sy,cx,cy,shape,legs")
	for n: int in want:
		var rng := RandomNumberGenerator.new()
		rng.seed = 100 + n
		seed(n)
		var pos := p.global_position
		var home := w.player.spawn_position
		for k in 400:
			var c := Vector2(home.x + rng.randf_range(-250.0, 250.0), home.y + rng.randf_range(0.0, 260.0))
			if c.y > w.gen.surface(c.x) + 30.0 and w._spawn_ok(c):
				pos = c
				break
		p.global_position = pos
		p.velocity = Vector2.ZERO
		p.state_machine.transition_to(&"Crawl")
		p.reset_physics_interpolation()
		p.smooth_camera.sync_to_target()
		for i in 40:
			await get_tree().physics_frame
		var dir := 1.0 if n % 2 == 0 else -1.0
		var last := p.global_position
		var prev := PackedVector2Array()
		var prev_v := PackedVector2Array()
		var prev_a := 0.0
		for i in int(secs * 60.0):
			if i % 50 == 0:
				if i > 0 and last.distance_to(p.global_position) < 3.0:
					dir = -dir
				last = p.global_position
				Input.action_release(&"move_left")
				Input.action_release(&"move_right")
				Input.action_press(&"move_right" if dir > 0.0 else &"move_left")
				if not walk_only:
					Input.action_press(&"move_up")
			await RenderingServer.frame_post_draw
			p.hydration = p.max_hydration
			var kind := "air"
			if p.is_stretching:
				kind = "stretch"
			elif p.is_wall_climbing:
				kind = "ceiling" if p.cling_normal.y > 0.5 else "wall"
			elif p.is_on_floor():
				kind = "ground"
			var b := p.rig.body
			var over := 0
			var swinging := 0
			for k in 8:
				var l: TardigradeSprite.Leg = p.rig._legs[k]
				swinging += int(l.swing >= 0.0)
				if l.swing < 0.0 and (l.pos - p.rig._canvas).distance_to(Vector2(b.legs[k].z, b.legs[k].w)) > 2.3:
					over += 1
			var pts := PackedVector2Array()
			for q in b.spine:
				pts.append(q + p.rig._origin)
			var vel := PackedVector2Array()
			var jerk := 0.0
			if prev.size() == pts.size():
				for k in pts.size():
					vel.append(pts[k] - prev[k])
					if prev_v.size() == pts.size():
						jerk = maxf(jerk, (vel[k] - prev_v[k]).length())
			prev_v = vel
			prev = pts
			var a := (pts[12] - pts[0]).angle()
			if OS.has_environment("TARDI_DUMP") and i % 4 == 0:
				var row := []
				for q in p.rig._path.pts:
					row.append(q - p.global_position)
				print("D|%d|%d|%s|%s|%s" % [n, i, str(row), str(b.spine), str(b.legs)])
			# to, co widac: miejsce ciala na ekranie, kamera i zaokraglony ksztalt osi
			var shown := (get_viewport().get_canvas_transform() * p.rig._canvas).round()
			var cam := p.smooth_camera.global_position
			var shape := PackedVector2Array()
			for q in b.spine:
				shape.append(q.round())
			log_.store_line("%d,%d,%s,%s,%.1f,%d,%d,%.2f,%.1f,%.1f,%d,%d,%d,%d,%d,%d" % [n, i, kind, p.rig.current_anim(), p.velocity.length(), over, swinging, jerk,
				rad_to_deg(absf(angle_difference(prev_a, a))), p.rig._lag,
				shown.x, shown.y, cam.x, cam.y, hash(shape), hash(b.legs)])
			prev_a = a
			if save and i % 2 == 0:
				var im := get_viewport().get_texture().get_image()
				var r := Rect2i((Vector2i(320, 180) - CROP) / 2 + Vector2i(0, 5), CROP) # staly kadr: ruch kamery jak w grze
				var g := im.get_region(r)
				g.convert(Image.FORMAT_RGB8)
				g.save_png("%s/%d_%04d.png" % [dir_out, n, i / 2])
		for act: StringName in [&"move_up", &"move_left", &"move_right"]:
			Input.action_release(act)
	log_.close()
	get_tree().quit()
