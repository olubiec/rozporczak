extends Node2D
## Niesporczak 2.0 (C-14): stopy bez poslizgu, cialo rownolegle do podloza, sciana, sufit, krawedz,
## puszczanie chwytu, beczulka, ladunek na grzbiecie. Teren: kwadratowa rama i klocek z fizyki.
## Z argumentem -- <plik.png> zapisuje arkusz klatek (bez --headless).

const HALF := 60.0           # wolne wnetrze ramy: 120 x 120 px
var _fails := 0
var _checks := 0
var p: Player
var _shots: Array[Image] = []
var _out := ""


func _ready() -> void:
	_run.call_deferred()


func _assert(ok: bool, what: String) -> void:
	_checks += 1
	if ok:
		print("[PASS] ", what)
	else:
		_fails += 1
		printerr("[FAIL] ", what)


func _box(r: Rect2) -> void:
	var b := StaticBody2D.new()
	var c := CollisionShape2D.new()
	var s := RectangleShape2D.new()
	s.size = r.size
	c.shape = s
	c.position = r.get_center()
	b.add_child(c)
	var v := ColorRect.new()
	v.position = r.position
	v.size = r.size
	v.color = Color("2e4a3a")
	b.add_child(v)
	add_child(b)


func _slope(points: PackedVector2Array) -> void:
	var b := StaticBody2D.new()
	var c := CollisionPolygon2D.new()
	c.polygon = points
	b.add_child(c)
	add_child(b)


func _press(acts: Array) -> void:
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if acts.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


func _place(at: Vector2) -> void:
	_press([])
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.is_wall_climbing = false
	p.state_machine.transition_to(&"Crawl")
	p.reset_physics_interpolation()
	p.rig.snap_to_player()
	for i in 30:
		await get_tree().physics_frame


## Idzie n taktow. Zwraca {slip: najwieksze przesuniecie stojacej stopy na takt, angle: sredni blad kata, dist}.
func _walk(n: int, acts: Array, shot_every: int = 12) -> Dictionary:
	_press(acts)
	var slip := 0.0
	var ang := 0.0
	var cnt := 0
	var dist := 0.0
	var feet := {}
	var gone := 0
	for i in n:
		var a := p.global_position
		await get_tree().physics_frame
		p.hydration = p.max_hydration
		dist += p.global_position.distance_to(a)
		for k in 8:
			var l: TardigradeSprite.Leg = p.rig._legs[k]
			if l.swing < 0.0 and feet.has(k) and p.rig._turn_t >= 1.0:
				slip = maxf(slip, l.pos.distance_to(feet[k]))
			if l.swing < 0.0 and p.rig._turn_t >= 1.0:
				feet[k] = l.pos
			else:
				feet.erase(k)
		if p.is_wall_climbing:
			var dir := (p.rig.line[9] - p.rig.line[3]).normalized() * p.rig._drawn_face
			ang += absf(rad_to_deg(dir.angle_to(SurfacePath.tangent(p.rig.surface_normal()))))
			cnt += 1
		else:
			gone += 1
		if _out != "" and i % shot_every == 0:
			await RenderingServer.frame_post_draw
			var im := get_viewport().get_texture().get_image()
			var sp := get_viewport().get_canvas_transform() * p.global_position
			var r := Rect2i((Vector2i(sp) - Vector2i(36, 35)).clamp(Vector2i.ZERO, Vector2i(320, 180) - Vector2i(72, 60)), Vector2i(72, 60))
			var g := im.get_region(r)
			g.convert(Image.FORMAT_RGB8)
			_shots.append(g)
	return {"slip": slip, "angle": ang / maxf(1.0, cnt), "dist": dist, "gone": gone}



## Polozenie pyska wzgledem ogona wzdluz podloza: przechodzi plynnie przez zero.
func _turn_axis(rig: TardigradeSprite) -> float:
	return (rig.body.spine[12] - rig.body.spine[0]).dot(SurfacePath.tangent(rig.surface_normal()))


func _run() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		_out = OS.get_cmdline_user_args()[0]
	var t := 20.0
	_box(Rect2(-HALF - t, HALF, HALF * 2 + t * 2, t))       # podloga
	_box(Rect2(-HALF - t, -HALF - t, HALF * 2 + t * 2, t))  # sufit
	_box(Rect2(-HALF - t, -HALF, t, HALF * 2))              # lewa
	_box(Rect2(HALF, -HALF, t, HALF * 2))                   # prawa
	_box(Rect2(200, -20, 70, 24))                           # polka w powietrzu
	_box(Rect2(150, 80, 200, 20))
	_box(Rect2(400, 80, 200, 20))                           # sciany zaczynajace sie nad glowa
	_box(Rect2(452, 14, 20, 48))
	_box(Rect2(496, 14, 20, 48))
	p = (load("res://src/player/Player.tscn") as PackedScene).instantiate()
	add_child(p)
	WaterSim.detach()
	p.smooth_camera.limit_left = -10000
	p.smooth_camera.limit_top = -10000
	await get_tree().process_frame

	# 1. ziemia
	await _place(Vector2(-30, HALF))
	var g := await _walk(110, [&"move_right"])
	_assert(g.dist > 25.0, "ziemia: idzie (%.0f px)" % g.dist)
	_assert(g.slip < 0.02, "ziemia: stojaca stopa nie suwa sie (%.3f px/takt)" % g.slip)
	_assert(p.rig.back_load != null and p.rig._back_point(0.0)[0].y < -5.0, "na ziemi grzbiet jest u gory")

	# 2. sciana, kat, sufit na samym klawiszu w gore
	await _place(Vector2(HALF - 9.0, HALF))
	var c := await _walk(260, [&"move_up"])
	_assert(c.slip < 0.02, "sciana: stojaca stopa nie suwa sie (%.3f px/takt)" % c.slip)
	_assert(c.angle < 10.0, "sciana: cialo rownolegle do podloza (blad %.1f st.)" % c.angle)
	var top := await _walk(220, [&"move_up"])
	_assert(p.is_wall_climbing and p.cling_normal.y > 0.8, "w gore przez kat: idzie do gory nogami (normalna %s)" % p.cling_normal)
	_assert(top.angle < 10.0, "sufit: cialo rownolegle do podloza (blad %.1f st.)" % top.angle)
	_assert(p.rig._back_point(0.0)[0].y > 5.0, "pod sufitem grzbiet i ladunek sa u dolu")

	# 3. sufit: trzyma sie bez klawiszy, idzie w bok, puszcza na dol
	await _place(Vector2(HALF - 9.0, HALF))
	await _walk(480, [&"move_up"], 1000)
	var before := p.global_position
	await _walk(60, [], 1000)
	_assert(p.is_wall_climbing and before.distance_to(p.global_position) < 4.0, "pod sufitem bez klawiszy wisi nieruchomo")
	before = p.global_position
	await _walk(60, [&"move_left"])
	_assert(p.is_wall_climbing and p.global_position.x < before.x - 8.0, "pod sufitem idzie w lewo")
	before = p.global_position
	await _walk(60, [&"move_right"])
	_assert(p.is_wall_climbing and p.global_position.x > before.x + 6.0, "pod sufitem zawraca w prawo")
	await _walk(90, [&"move_down"])
	_assert(p.is_on_floor() and absf(p.visual_root.rotation) < 0.3, "w dol: puszcza i laduje na nogach")

	# 4. sciana: puszczenie w bok, zejscie do ziemi
	await _place(Vector2(HALF - 9.0, HALF))
	await _walk(150, [&"move_up"], 1000)
	await _walk(20, [], 1000)
	_assert(p.is_wall_climbing, "na scianie bez klawiszy trzyma sie pazurami")
	before = p.global_position
	await _walk(160, [&"move_down"])
	_assert(p.global_position.y > before.y + 20.0, "na scianie w dol: schodzi")
	_press([])
	await _walk(40, [&"move_left"], 1000)
	_assert(p.is_on_floor() and not p.is_wall_climbing, "z dolu sciany schodzi na ziemie")

	# 5. zejscie za krawedz polki i obejscie jej od spodu
	await _place(Vector2(262, -20))
	p.set_facing_vector(Vector2.RIGHT)
	var under := false
	for i in 40:
		# w dol az do rogu na dole polki, potem w lewo
		await _walk(12, [&"move_down"] if p.global_position.y < 6.0 else [&"move_left"])
		if p.is_wall_climbing and p.cling_normal.y > 0.8:
			under = true
			break
	_assert(under, "krawedz: w dol schodzi po boku polki, potem w lewo idzie od spodu")

	# 6. siegniecie do sciany nad glowa: jeden cel, bez skakania miedzy scianami i bez machania nogami
	await _place(Vector2(484, 80))
	p.set_facing_vector(Vector2.RIGHT)
	_press([&"move_up"])
	var flips := 0
	var reached := false
	var hind := 0
	var jump := 0.0
	var old_face := p.rig.face
	var old_mid := Vector2.INF
	for i in 150:
		await get_tree().physics_frame
		p.hydration = p.max_hydration
		flips += int(p.rig.face != old_face)
		old_face = p.rig.face
		if p.is_stretching and not reached and p.rig._legs[4].pos.distance_to(Vector2(474, 78)) < 4.0:
			hind += 1
		reached = reached or (p.is_wall_climbing and not p.is_stretching)
		if old_mid != Vector2.INF:
			jump = maxf(jump, old_mid.distance_to(p.global_position))
		old_mid = p.global_position
	_assert(reached and p.is_wall_climbing, "siegniecie konczy sie chwytem sciany")
	_assert(flips == 0, "siegniecie: ani jednego zbednego obrotu (%d)" % flips)
	_assert(hind >= 8, "siegniecie: tylna noga zostaje na ziemi (%d taktow)" % hind)
	_assert(jump < 1.5, "siegniecie: ruch bez przeskokow (%.2f px/takt)" % jump)
	await _place(Vector2(484, 80))
	p._reach_block = 0.0
	_press([&"move_up", &"move_left"])
	for i in 60:
		await get_tree().physics_frame
	_assert(p.is_wall_climbing and p.global_position.x < 484.0, "siegniecie w lewo idzie do lewej sciany")

	# 7. dolina i rog: os ciala nigdy nie sklada sie w petle
	var bend := 0.0
	await _place(Vector2(HALF - 25.0, HALF))
	for acts: Array in [[&"move_right"], [&"move_up"], [&"move_up", &"move_left"], [&"move_down"]]:
		_press(acts)
		for i in 90:
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			var sp := p.rig.line
			for k in range(1, 12):
				bend = maxf(bend, absf((sp[k] - sp[k - 1]).angle_to(sp[k + 1] - sp[k])))
	_assert(bend < 0.4, "cialo nie lamie sie w rogu (najwieksze zgiecie %.2f rad)" % bend)

	# 8. fala krokow idzie od tylu do przodu: trzecia para, druga, pierwsza; dalsza noga razem z blizsza
	await _place(Vector2(170, 80))
	_press([&"move_right"])
	for i in 50:
		await get_tree().physics_frame
	var order: Array[int] = []
	var was := {}
	var apart := 0
	for i in 200:
		await get_tree().process_frame
		for k in [1, 2, 3]:
			var on: bool = p.rig._legs[4 + k].swing >= 0.0
			if on and not was.get(k, true):
				order.append(k)
			was[k] = on
			apart += int(on != (p.rig._legs[k].swing >= 0.0))
	var good := order.size() >= 5
	for i in range(1, order.size()):
		good = good and order[i] == order[i - 1] % 3 + 1
	_assert(good, "fala krokow od tylu do przodu (%s)" % str(order))
	_assert(apart <= 6, "pary nog ida razem (%d klatek osobno)" % apart)

	# 9. spokoj: chod nie drga na ekranie, po zatrzymaniu stopy stoja, tulow na rownym sie nie mieni
	var last_x := INF
	var last_d := 0.0
	var shakes := 0
	var shapes := 0
	var old_shape := PackedVector2Array()
	await _place(Vector2(170, 80))
	_press([&"move_right"])
	for i in 60:
		await get_tree().physics_frame
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 2000:
		await get_tree().process_frame
		var x := p.rig._canvas.x - p.smooth_camera._snapped_pos.x
		if last_x != INF and x != last_x:
			shakes += int((x - last_x) * last_d < 0.0)
			last_d = x - last_x
		last_x = x
		shapes += int(p.rig._shape != old_shape)
		old_shape = p.rig._shape.duplicate()
	_assert(shakes <= 3, "chod: postac nie drga na ekranie (%d drgan w 2 s)" % shakes)
	_assert(shapes <= 6, "chod: obrys tulowia stoi (%d zmian w 2 s)" % shapes)
	_press([])
	for i in 60:
		await get_tree().physics_frame
	var still := await _walk(40, [], 1000)
	_assert(still.slip < 0.001, "po zatrzymaniu stopy stoja (%.4f px/takt)" % still.slip)

	# 9b. szczelina wezsza od ciala: przechodzi na druga strone, nie klinuje sie i nie skacze w kolko
	_box(Rect2(900, 0, 80, 60))
	_box(Rect2(994, 0, 80, 60))
	_box(Rect2(900, 60, 174, 20))
	for dir: float in [1.0, -1.0]:
		await _place(Vector2(987 - dir * 40.0, 0))
		_press([&"move_right"] if dir > 0.0 else [&"move_left"])
		var deep := 0.0
		var hop := 0.0
		for i in 600:
			var a := p.global_position
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			deep = maxf(deep, p.global_position.y)
			hop = maxf(hop, a.y - p.global_position.y)
			if (p.global_position.x - 987.0) * dir > 25.0:
				break
		_assert((p.global_position.x - 987.0) * dir > 25.0, "szczelina 14 px: wychodzi po drugiej stronie (x %.0f, y %.0f)" % [p.global_position.x, p.global_position.y])
		_assert(deep < 20.0 and hop < 2.0, "szczelina: przechodzi gora, nie wpada i nie jest wyrzucany (%.0f px, %.1f px/takt)" % [deep, hop])
		# wrzucony na dno tez wychodzi
		await _place(Vector2(987, 58))
		_press([&"move_right"] if dir > 0.0 else [&"move_left"])
		for i in 600:
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			if (p.global_position.x - 987.0) * dir > 25.0:
				break
		_assert((p.global_position.x - 987.0) * dir > 25.0, "szczelina 14 px: z dna wychodzi (x %.0f, y %.0f)" % [p.global_position.x, p.global_position.y])
	_press([])

	# 9c. dolek w ksztalcie V o zboczach do przejscia (53 st.): to nie szczelina, nie lapie sie bokow
	_slope([Vector2(1100, 0), Vector2(1130, 40), Vector2(1100, 40)])
	_slope([Vector2(1160, 0), Vector2(1160, 40), Vector2(1130, 40)])
	for dir: float in [1.0, -1.0]:
		await _place(Vector2(1130 - dir * 6.0, 24))
		_press([&"move_right"] if dir > 0.0 else [&"move_left"])
		var clings := 0
		for i in 120:
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			clings += int(p.is_wall_climbing)
		_assert(clings == 0, "dolek V: idzie po zboczu i nie przerzuca sie miedzy bokami (%d taktow chwytu)" % clings)
	_press([])

	# 9d. ciasne, nierowne zaglebienie: stojacy niesporczak nie kreci sie w kolko
	var pit := PackedVector2Array([Vector2(1300, 0), Vector2(1310, 0)])
	var rng := RandomNumberGenerator.new()
	rng.seed = 28 * 31 + 20
	for i in range(1, 9):
		pit.append(Vector2(1310 + 28.0 * i / 9.0, rng.randf_range(4.0, 20.0)))
	pit.append_array([Vector2(1338, 0), Vector2(1400, 0), Vector2(1400, 60), Vector2(1300, 60)])
	_slope(pit)
	await _place(Vector2(1324, -6))
	var spin := 0.0
	var tilt := 0.0
	var old_axis := 0.0
	var old_tilt := p.visual_root.rotation
	for i in 360:
		if i % 90 == 0:
			_press([&"move_down", &"move_right" if i % 180 == 0 else &"move_left"])
		await get_tree().physics_frame
		await get_tree().process_frame
		p.hydration = p.max_hydration
		var axis := ((p.rig.line[12] - p.rig.line[0]) * p.rig._drawn_face).angle()
		# ostatnie 2 s: kierunek juz sie nie zmienia, wiec cialo powinno lezec spokojnie
		if i > 300:
			spin += absf(angle_difference(old_axis, axis))
			tilt += absf(angle_difference(old_tilt, p.visual_root.rotation))
		old_axis = axis
		old_tilt = p.visual_root.rotation
	_press([])
	_assert(spin < 0.6 and tilt < 0.6, "zaglebienie: bez fikolkow (cialo %.2f rad, pochylenie %.2f rad w 1 s)" % [spin, tilt])

	# 9f. zwrot (C-16): kolejne odcinki od glowy, bez lustra w jednej klatce i bez dlugich nog
	for wall: bool in [false, true]:
		await _place(Vector2(-30 if not wall else HALF - 14.0, HALF))
		await _walk(60 if not wall else 110, [&"move_right"] if not wall else [&"move_right", &"move_up"])
		var leap := 0.0
		var leg_max := 0.0
		var lead := true
		var frames := 0
		var x0 := _turn_axis(p.rig)
		_press([&"move_left"] if not wall else [&"move_down"])
		for i in 60:
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			if p.rig.turning():
				frames += 1
				var yaw := p.rig._yaw
				lead = lead and absf(yaw[12] - p.rig._yaw_goal()) <= absf(yaw[0] - p.rig._yaw_goal()) + 0.001
				for k in 8:
					var lg := p.rig.body.legs[k]
					leg_max = maxf(leg_max, Vector2(lg.x - lg.z, lg.y - lg.w).length() - p.rig._leg_reach(p.rig._legs[k]))
			var x1 := _turn_axis(p.rig)
			leap = maxf(leap, absf(x1 - x0))
			x0 = x1
		var where := "na scianie" if wall else "na ziemi"
		_assert(frames > 8 and frames < 40, "zwrot %s: trwa %d klatek" % [where, frames])
		_assert(lead, "zwrot %s: glowa przed zadem" % where)
		_assert(leap < 7.0, "zwrot %s: pysk nie przeskakuje (%.1f px na klatke z 21)" % [where, leap])
		_assert(leg_max < 0.1, "zwrot %s: noga nie dluzsza niz w chodzie (+%.1f px)" % [where, leg_max])
	# szarpniecie: zmiana zdania po kilku klatkach obraca tylko glowe
	await _place(Vector2(-20, HALF))
	await _walk(60, [&"move_right"])
	var rear := 0.0
	var head := 0.0
	await _walk(6, [&"move_left"])
	_press([&"move_right"])
	for i in 40:
		await get_tree().physics_frame
		rear = maxf(rear, p.rig._yaw[0])
		head = maxf(head, p.rig._yaw[12])
	_assert(head > 0.05 and rear < 0.2 and not p.rig.turning() and p.rig._drawn_face == 1.0,
		"szarpniecie: rusza sie glowa (%.2f), a nie zad (%.2f)" % [head, rear])

	# 9g. losowe gorki (C-16): brzuch przy ziemi, stopy na ziemi, kat bez szarpniec
	var fit := preload("res://tools/playtest/ground_fit.gd")
	var hill_rng := RandomNumberGenerator.new()
	hill_rng.seed = 7
	var hill := fit.hills(hill_rng, 6000.0, 9)
	add_child(fit.body_of(hill))
	await _place(hill[0] + Vector2(20, -1))
	var seen := fit.fresh()
	_press([&"move_right"])
	for i in 420:
		await get_tree().physics_frame
		p.hydration = p.max_hydration
		if p.global_position.x < hill[-1].x - 12.0:
			fit.sample(p.rig, hill, seen)
	_press([])
	var belly := fit.stats(seen.belly)
	var feet := fit.stats(seen.feet)
	var axis_turn := fit.stats(seen.turn)
	_assert(p.global_position.x > hill[0].x + 120.0, "gorki: idzie (%.0f px)" % (p.global_position.x - hill[0].x))
	_assert(belly.y < 2.8, "gorki: brzuch nie wisi (95%% klatek do %.1f px od normy)" % belly.y)
	_assert(feet.y < 1.0, "gorki: stojace stopy na ziemi (95%% do %.1f px)" % feet.y)
	_assert(axis_turn.z < 11.0, "gorki i zalamania: cialo obraca sie plynnie (najwiecej %.1f st. na klatke)" % axis_turn.z)

	# 9e. dolki, w ktorych zejscie za krawedz prowadzilo z powrotem na dno i tak w kolko (tools/playtest/PitSpin)
	for k: int in [65, 103]:
		rng.seed = k
		var x0 := 1400.0 + k * 10.0
		var w := rng.randf_range(20.0, 36.0)
		var hole := PackedVector2Array([Vector2(x0 - 40, 0), Vector2(x0, 0)])
		for i in range(1, 9):
			hole.append(Vector2(x0 + w * i / 9.0, rng.randf_range(4.0, 20.0)))
		hole.append_array([Vector2(x0 + w, 0), Vector2(x0 + w + 40, 0), Vector2(x0 + w + 40, 60), Vector2(x0 - 40, 60)])
		_slope(hole)
		await _place(Vector2(x0 + w * rng.randf_range(0.3, 0.7), -6))
		_press([&"move_down", &"move_right"])
		tilt = 0.0
		for i in 330:
			if i == 90 or i == 180:
				_press([&"move_down", &"move_left" if i == 90 else &"move_right"])
			await get_tree().physics_frame
			p.hydration = p.max_hydration
			if i > 270:
				tilt += absf(angle_difference(old_tilt, p.visual_root.rotation))
			old_tilt = p.visual_root.rotation
		_press([])
		_assert(tilt < 0.6, "dolek %d: po chwili stoi spokojnie (pochylenie %.2f rad w 1 s)" % [k, tilt])

	# 10. beczulka
	await _place(Vector2(0, HALF))
	p.rig.set_curl_target(1.0)
	for i in 60:
		p.rig._process(0.05)
	_assert(p.rig.current_anim() == &"tun_idle" and p.rig.body.tun > 0.99, "beczulka zamknieta")
	_assert(p.rig.body.spine[0].distance_to(p.rig.body.spine[12]) < 8.0, "beczulka krotsza niz cialo")
	_assert(p.rig.body.leg_dir[5].z < 0.05, "nogi schowane")
	p.rig.set_curl_target(0.0)

	if _out != "":
		var cols := 10
		var s := Image.create(72 * cols, 60 * ceili(_shots.size() / float(cols)), false, Image.FORMAT_RGB8)
		for k in _shots.size():
			s.blit_rect(_shots[k], Rect2i(0, 0, 72, 60), Vector2i(k % cols * 72, k / cols * 60))
		s.resize(s.get_width() * 2, s.get_height() * 2, Image.INTERPOLATE_NEAREST)
		s.save_png(_out)
	print("=== VerifyTardigrade: %d/%d passed ===" % [_checks - _fails, _checks])
	get_tree().quit(1 if _fails > 0 else 0)
