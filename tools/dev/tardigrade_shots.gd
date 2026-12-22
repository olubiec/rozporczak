extends Node
## Niesporczak w ruchu w prawdziwym swiecie: zrzuty co kilka klatek i pomiar poslizgu stop.
## godot --path . res://tools/dev/TardigradeShots.tscn -- <prefiks> [miejsca] [co_ile_klatek]
## Bot trzyma "w gore" i kierunek; arkusz pokazuje kolejne klatki, wydruk podaje poslizg i kat ciala.

const CROP := Vector2i(72, 60)
const COLS := 8


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var places := int(args[1]) if args.size() > 1 else 6
	var every := int(args[2]) if args.size() > 2 else 6
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = 123
	var w: InfiniteMoss = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(w)
	for i in 4:
		await get_tree().physics_frame
	WaterSim.detach()
	var p := w.player
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var chunk := floori(p.global_position.x / 256.0)
	var stats := {}
	for n in places:
		var pos := p.global_position
		for k in 200:
			var c := Vector2(float(chunk) * 256.0 + rng.randf_range(-120.0, 380.0), rng.randf_range(400.0, 700.0))
			if c.y > w.gen.surface(c.x) + 60.0 and w._spawn_ok(c):
				pos = c
				break
		p.global_position = pos
		p.velocity = Vector2.ZERO
		p.state_machine.transition_to(&"Crawl")
		p.reset_physics_interpolation()
		p.smooth_camera.sync_to_target()
		for i in 20:
			await get_tree().physics_frame
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		Input.action_press(&"move_up")
		var last := p.global_position
		var shots: Array[Image] = []
		var feet := {}
		for i in 420:
			if i % 45 == 0:
				if i > 0 and last.distance_to(p.global_position) < 3.0:
					dir = -dir
				last = p.global_position
				Input.action_release(&"move_left")
				Input.action_release(&"move_right")
				Input.action_press(&"move_right" if dir > 0.0 else &"move_left")
			var a := p.global_position
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			var kind := "powietrze"
			if p.is_wall_climbing and not p.is_stretching:
				kind = "sufit" if p.cling_normal.y > 0.5 else "sciana"
			elif p.is_on_floor():
				kind = "ziemia"
			if not stats.has(kind):
				stats[kind] = [0, 0.0, 0.0, 0, 0.0]
			var v := (p.global_position - a).length()
			stats[kind][0] += 1
			stats[kind][1] += v
			for k in range(4, 8):
				var l: TardigradeSprite.Leg = p.rig._legs[k]
				var planted := l.swing < 0.0 and p.rig._turn_t >= 1.0 and p.rig.has_surface()
				if planted and feet.has(k):
					stats[kind][2] += (l.pos - (feet[k] as Vector2)).length()
					stats[kind][3] += 1
				if planted:
					feet[k] = l.pos
				else:
					feet.erase(k)
			stats[kind][4] += absf(rad_to_deg(wrapf(p.visual_root.rotation - (p.rig.surface_normal().angle() + PI * 0.5), -PI, PI)))
			if i % every == 0 and shots.size() < COLS * 13:
				await RenderingServer.frame_post_draw
				var im := get_viewport().get_texture().get_image()
				var sp := get_viewport().get_canvas_transform() * p.global_position
				var r := Rect2i((Vector2i(sp) - CROP / 2 - Vector2i(0, 5)).clamp(Vector2i.ZERO, Vector2i(320, 180) - CROP), CROP)
				var g := im.get_region(r)
				g.convert(Image.FORMAT_RGB8)
				shots.append(g)
		for act in [&"move_up", &"move_left", &"move_right"]:
			Input.action_release(act)
		var sheet := Image.create(CROP.x * COLS, CROP.y * ceili(shots.size() / float(COLS)), false, Image.FORMAT_RGB8)
		for k in shots.size():
			sheet.blit_rect(shots[k], Rect2i(Vector2i.ZERO, CROP), Vector2i((k % COLS) * CROP.x, k / COLS * CROP.y))
		sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
		sheet.save_png("%s_%d.png" % [args[0], n])
	for k: String in stats:
		var s: Array = stats[k]
		print("%s: %d klatek, cialo %.1f px/s, stojaca stopa %.2f px/s, blad kata %.0f st." % [
			k, s[0], s[1] / s[0] * 60.0, s[2] / maxf(1.0, s[3]) * 60.0, s[4] / s[0]])
	get_tree().quit()
