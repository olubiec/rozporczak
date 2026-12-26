extends Node
## Siec pasm: brak wielkich jam, spojne przeswity, realna wspinaczka i zejscie graczem.
## godot --headless --path . res://tools/tests/VerifyNet.tscn

const PLACES := 12

var _failed := 0
var _passed := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	for sd in ([1, 123, 777] if not OS.get_cmdline_user_args().has("climb") else []):
		_static(sd)
	await _climb(123)
	await _rain()
	print("=== VerifyNet: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


## Najglebszy pion powietrza i udzial najwiekszego polaczonego obszaru (siatka 8 px, 4 sasiadow).
func _static(sd: int) -> void:
	var g := WorldGen.new(sd)
	g.find_spawn()
	var nx := 200
	var ny := 92
	var air := PackedByteArray()
	air.resize(nx * ny)
	var worst := 0
	var under := 0
	for i in nx:
		var x := -800.0 + 8.0 * i
		var s := g.surface(x)
		var run := 0
		for j in ny:
			var y := 8.0 * j
			if g.density(x, y, s) <= 0.0:
				air[i * ny + j] = 1
				if y > s + 12.0:
					run += 8
					under += 1
					worst = maxi(worst, run)
			else:
				run = 0
	var share := float(under) / float(nx * ny)
	_assert(worst <= 200, "seed %d: najwyzsza pustka %d px <= 200" % [sd, worst])
	# zalewanie od gory: ile powietrza pod powierzchnia jest polaczone z niebem
	var q: Array[int] = []
	for i in nx:
		q.append(i * ny)
		air[i * ny] = 2
	var head := 0
	while head < q.size():
		var id := q[head]
		head += 1
		var i := id / ny
		var j := id % ny
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var a := i + o.x
			var b := j + o.y
			if a >= 0 and a < nx and b >= 0 and b < ny and air[a * ny + b] == 1:
				air[a * ny + b] = 2
				q.append(a * ny + b)
	var linked := 0
	for i in nx:
		var s := g.surface(-800.0 + 8.0 * i)
		for j in ny:
			if 8.0 * j > s + 12.0 and air[i * ny + j] == 2:
				linked += 1
	print("seed %d: powietrze %.0f%% kadru, polaczone z powierzchnia %.0f%%" % [sd, share * 100.0, 100.0 * linked / maxf(1.0, under)])
	_assert(float(linked) / maxf(1.0, under) > 0.85, "seed %d: >85%% przeswitow polaczonych z powierzchnia" % sd)


## Gracz w losowych przeswitach: trzyma gore + bok przez 8 s, liczymy wysokosc, ktora zdobyl.
func _climb(sd: int) -> void:
	WeatherManager.auto_cycle = false
	InfiniteMoss.pending_seed = sd
	var w: InfiniteMoss = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(w)
	for i in 4:
		await get_tree().physics_frame
	# sama wspinaczka: bez wody
	WaterSim.detach()
	# 10x szybciej, ale krok fizyki zostaje 1/60 s
	Engine.time_scale = 10.0
	Engine.physics_ticks_per_second = 600
	Engine.max_physics_steps_per_frame = 64
	var p := w.player
	var ups: Array[float] = []
	# przechyl: pod gore przod ciala ma byc wyzej niz tyl (licza sie pomylki dluzsze niz 0,2 s)
	var tilt_frames := 0
	var tilt_wrong := 0
	var tilt_run := 0
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var chunk := floori(p.global_position.x / 256.0)
	for n in PLACES:
		var pos := Vector2.INF
		for k in 200:
			var c := Vector2(float(chunk) * 256.0 + rng.randf_range(-120.0, 380.0), rng.randf_range(400.0, 700.0))
			if c.y > w.gen.surface(c.x) + 60.0 and w._spawn_ok(c):
				pos = c
				break
		p.global_position = pos
		p.velocity = Vector2.ZERO
		p.hydration = p.max_hydration
		p.state_machine.transition_to(&"Crawl")
		for i in 20:
			await get_tree().physics_frame
		var y0 := p.global_position.y
		var best := y0
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		Input.action_press(&"move_up")
		var last := p.global_position
		var seen := -1
		for i in 8 * 60:
			if i % 45 == 0:
				# utknal: gracz sprobowalby w druga strone
				if i > 0 and last.distance_to(p.global_position) < 3.0:
					dir = -dir
				last = p.global_position
				Input.action_release(&"move_left")
				Input.action_release(&"move_right")
				Input.action_press(&"move_right" if dir > 0.0 else &"move_left")
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			best = minf(best, p.global_position.y)
			# cialo rysuje sie w klatkach obrazu: przy obciazonej maszynie na jedna przypada kilka krokow fizyki
			var drawn := Engine.get_process_frames() != seen
			seen = Engine.get_process_frames()
			if drawn and p.velocity.y < -4.0 and p.state_machine.get_state_name() == &"Crawl":
				tilt_frames += 1
				# spine: 0 ogon, 12 pysk
				var nose_down := p.rig.body.spine[12].y > p.rig.body.spine[0].y + 3.0
				tilt_run = tilt_run + 1 if nose_down else 0
				tilt_wrong += int(tilt_run > 12)
		for a in [&"move_up", &"move_left", &"move_right"]:
			Input.action_release(a)
		ups.append(y0 - best)
		print("  miejsce %d: +%d px, %d ms" % [n, int(y0 - best), Time.get_ticks_msec()])
	Engine.time_scale = 1.0
	ups.sort()
	var ok := 0
	for u in ups:
		ok += int(u >= 40.0)
	print("wspinaczka 8 s: ", ups.map(func(v): return int(v)))
	print("przechyl pod gore: %d zlych klatek z %d" % [tilt_wrong, tilt_frames])
	_assert(tilt_wrong <= tilt_frames / 100, "pod gore cialo pochyla sie w strone zbocza (%d zlych z %d)" % [tilt_wrong, tilt_frames])
	_assert(ok >= PLACES / 2, "%d/%d losowych miejsc: prosty bot wspina sie o >= 40 px w 8 s" % [ok, PLACES])


## Deszcz nawadnia na ladzie (bez kaluzy), a bez deszczu na ladzie wilgoc spada.
func _rain() -> void:
	WaterSim.attach_grid(12, 12, Vector2.ZERO, func(_i: int, j: int) -> int: return WorldGen.MAT_SOFT if j == 11 else WaterSim.AIR)
	var p := Player.new()
	p.state_machine = null
	p.max_hydration = 100.0
	p.global_position = Vector2(48, 60)
	p.hydration = 50.0
	p.update_hydration(1.0)
	_assert(p.hydration < 50.0, "na ladzie bez deszczu wilgoc spada (%.1f)" % p.hydration)
	WaterSim.add_rain(0.5, 5.0)
	p.hydration = 50.0
	p.update_hydration(1.0)
	_assert(not p.is_in_water() and is_equal_approx(p.hydration, 50.0 + Tuning.feel.rain_hydration_open), "deszcz nawadnia bez stania w wodzie (%.1f)" % p.hydration)
	WaterSim.attach_grid(12, 12, Vector2.ZERO, func(_i: int, j: int) -> int: return WorldGen.MAT_SOFT if j == 11 or j == 2 else WaterSim.AIR)
	WaterSim.add_rain(0.5, 5.0)
	p.hydration = 50.0
	p.update_hydration(1.0)
	_assert(is_equal_approx(p.hydration, 50.0 + Tuning.feel.rain_hydration_covered), "pod oslona deszcz nawadnia wolniej (%.1f)" % p.hydration)
	p.free()
	WaterSim.detach()
