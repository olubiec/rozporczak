extends Node
## Jazda probna: losowy gracz (kierunek trzymany 0,4-1,6 s, potem inny) chodzi po prawdziwym swiecie.
## Liczy to, co czuc w rekach: szarpniecia kamery, spadki bez puszczenia sie, ruch pod prad klawisza,
## szybkie obroty rysunku i chwyty na odleglosc.
##   godot --headless --fixed-fps 120 --path . res://tools/playtest/RideProbe.tscn -- seed=5 time=90 [log=1]

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(0, 0)]
const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down"]

var _frames: Array[Dictionary] = []


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _keys(d: Vector2i) -> void:
	for a in ACTIONS:
		Input.action_release(a)
	if d.x != 0:
		Input.action_press(&"move_right" if d.x > 0 else &"move_left")
	if d.y != 0:
		Input.action_press(&"move_down" if d.y > 0 else &"move_up")


func _run() -> void:
	seed(1)
	InfiniteMoss.pending_seed = _arg("seed", 5)
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	world.refresh_view(true)
	var p: Player = world.player
	var cam := p.smooth_camera
	for i in 30:
		await get_tree().process_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = _arg("seed", 5) * 7 + 1
	var log_on := _arg("log", 0) > 0
	var want := Vector2i.ZERO
	var left := 0.0
	var last_cam := cam.global_position
	var last_v := Vector2.ZERO
	var last_axis := 0.0
	var jerk := Vector2.ZERO
	var jerk_max := 0.0
	var kicks := 0
	var path := Vector2.ZERO
	var hero_path := 0.0
	var spin := 0.0
	var snaps := 0
	var falls := 0
	var fall_from := Vector2.INF
	var fall_why := ""
	var was := "floor"
	var wrong := 0
	var reaches: Array[float] = []
	var reaching := false
	var hist: Array[Vector2] = []
	var trail: Array[String] = []
	var off := PackedFloat32Array()
	var dt := get_process_delta_time()
	var n := int(_arg("time", 90) / dt)
	var home := p.global_position
	for f in n:
		left -= dt
		if left <= 0.0:
			want = DIRS[rng.randi() % DIRS.size()]
			left = rng.randf_range(0.4, 1.6)
			_keys(want)
			hist.clear()
		if f % int(30.0 / dt) == int(30.0 / dt) - 1:
			# co pol minuty inne miejsce, zeby nie krecic sie wokol domu
			var at := _spot(world, rng, home)
			p.global_position = at
			p.velocity = Vector2.ZERO
			p.state_machine.transition_to(&"Crawl")
			p.reset_physics_interpolation()
			cam.sync_to_target()
			for i in 30:
				await get_tree().process_frame
			last_cam = cam.global_position
			last_v = Vector2.ZERO
			fall_from = Vector2.INF
			hist.clear()
		p.hydration = p.max_hydration
		await get_tree().process_frame
		# kamera
		var v := (cam.global_position - last_cam) / dt
		last_cam = cam.global_position
		var a := (v - last_v).abs()
		last_v = v
		jerk += a * a
		jerk_max = maxf(jerk_max, maxf(a.x, a.y))
		kicks += int(maxf(a.x, a.y) > 4.0)
		path += v.abs() * dt
		hero_path += p.velocity.length() * dt
		# obroty rysunku; zwrot (glowa pierwsza) liczy sie osobno
		var body := p.rig.body
		var ax := (body.spine[12] - body.spine[0]).angle()
		if not p.rig.turning() and p.state_machine.get_state_name() == &"Crawl":
			var d := absf(angle_difference(last_axis, ax))
			if d < PI * 0.75:
				spin += d
				if d > deg_to_rad(9.0):
					snaps += 1
			if p.is_on_floor() or (p.is_wall_climbing and not p.is_stretching):
				off.append(absf(rad_to_deg((body.up_at(0.5)).angle_to(p.rig.surface_normal()))))
		last_axis = ax
		# spadki
		var st := p.state_machine.get_state_name()
		var now := "swim" if st != &"Crawl" else "reach" if p.is_stretching else "wall" if p.is_wall_climbing else "floor" if p.is_on_floor() else "air"
		if now == "air" and was != "air":
			fall_from = p.global_position
			fall_why = "%s %s n=%s" % [was, want, p.cling_normal.snapped(Vector2(0.1, 0.1))]
		elif now != "air" and was == "air" and fall_from.is_finite():
			var h := p.global_position.y - fall_from.y
			if h > 10.0:
				falls += 1
				if log_on:
					print("  fall %.0f px from %s (%s)" % [h, fall_from.round(), fall_why])
					for k in range(0, trail.size(), 4):
						print(trail[k])
		if now == "reach" and not reaching:
			reaches.append((p.reach_hold - p.global_position - Vector2(0, -5)).length())
		reaching = now == "reach"
		was = now
		if _arg("log", 0) == 2:
			var cs := p.state_machine.current_state
			trail.append("    %s %s v%s n%s fl%s edge %s try %d at %s drop %s" % [now, p.global_position.snapped(Vector2(0.1, 0.1)), p.velocity.round(), p.cling_normal.snapped(Vector2(0.1, 0.1)), p.get_floor_normal().snapped(Vector2(0.1, 0.1)), p._cling_edge, p._edge_n, cs.get("_at_edge"), p.is_drop_ahead(signf(want.x)) if want.x != 0 else false])
			if trail.size() > 90:
				trail.pop_front()
		# pod prad klawisza
		hist.append(p.global_position)
		if hist.size() > 60:
			hist.pop_front()
			if want != Vector2i.ZERO and st == &"Crawl" and (now == "wall" or now == "floor"):
				var go := hist[-1] - hist[0]
				if go.dot(Vector2(want).normalized()) < -4.0:
					wrong += 1
					if log_on:
						print("  wrong way %s want %s at %s n=%s %s" % [go.round(), want, p.global_position.round(), p.cling_normal.snapped(Vector2(0.1, 0.1)), now])
					hist.clear()
	_keys(Vector2i.ZERO)
	off.sort()
	print("RIDE seed=%d  cam rms %.2f/%.2f max %.1f kicks %d  path %.0f/%.0f (hero %.0f)  falls %d  wrong %d  reach %d avg %.0f  spin %.0f deg/s snaps %d  lean p50 %.0f p95 %.0f" % [
		_arg("seed", 5), sqrt(jerk.x / n), sqrt(jerk.y / n), jerk_max, kicks, path.x, path.y, hero_path, falls, wrong,
		reaches.size(), reaches.reduce(func(s: float, x: float) -> float: return s + x, 0.0) / maxf(1.0, reaches.size()),
		rad_to_deg(spin) / (n * dt), snaps, off[off.size() / 2] if off.size() > 0 else 0.0, off[int(off.size() * 0.95)] if off.size() > 0 else 0.0])
	get_tree().quit()


func _spot(world: InfiniteMoss, rng: RandomNumberGenerator, home: Vector2) -> Vector2:
	var p: Player = world.player
	for i in 4000:
		var at := home + Vector2(rng.randf_range(-330, 330), rng.randf_range(-200, 260))
		if at.y > 180.0 and at.y < 700.0 and p._is_free(at) and world.density_smooth(at + Vector2(0, 6)) > 0.0 \
				and not world.gen.stamps.covers(at, 24.0) and not WaterSim.is_submerged(at):
			return at
	return home
