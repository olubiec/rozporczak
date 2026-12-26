extends Node2D
## C-11 (PLAN_MVP 4): ciasna szczelina (M1-E2), upadek, wybaczanie wejscia, wagi efektow, seria kesow.

var _fails := 0
var _checks := 0
var p: Player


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
	add_child(b)


func _press(acts: Array) -> void:
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if acts.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame
		p.hydration = p.max_hydration


func _place(at: Vector2) -> void:
	_press([])
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.is_wall_climbing = false
	p._apex_y = at.y
	p.state_machine.transition_to(&"Crawl")
	p.reset_physics_interpolation()
	p.rig.snap_to_player()
	await _frames(30)


## Czy obecny ksztalt kolizji siedzi w terenie (lekko uniesiony, zeby nie liczyc dotyku podlogi).
func _clipped() -> bool:
	var q := PhysicsShapeQueryParameters2D.new()
	# odrobine mniejszy, zeby oparcie sie o kant nie liczylo sie jako wejscie w teren
	var body := (p.collision_shape.shape as CapsuleShape2D).duplicate() as CapsuleShape2D
	body.radius -= 0.6
	body.height -= 1.2
	q.shape = body
	q.transform = p.collision_shape.global_transform.translated(Vector2(0, -0.5))
	q.collision_mask = 1
	q.exclude = [p.get_rid()]
	return not p.get_world_2d().direct_space_state.intersect_shape(q, 1).is_empty()


## Tunel: podloga na y=0, strop od x0 do x0+40 na wysokosci gap. Idzie w strone dir.
func _gap(x0: float, gap: float) -> void:
	_box(Rect2(x0 - 100, 0, 240, 20))
	_box(Rect2(x0, -40, 40, 40 - gap))


func _run() -> void:
	_gap(0.0, 8.0)
	_gap(400.0, 7.0)
	_gap(800.0, 5.0)
	_box(Rect2(1150, 100, 200, 20))
	p = (load("res://src/player/Player.tscn") as PackedScene).instantiate()
	add_child(p)
	WaterSim.detach()
	await get_tree().process_frame

	# M1-E2: cialo sie nie splaszcza. Przed szczelina nizsza od ciala staje i da sie odejsc
	for gap_case: Array in [[0.0, 8.0], [400.0, 7.0]]:
		for dir: float in [1.0, -1.0]:
			var x0: float = gap_case[0]
			await _place(Vector2(x0 - 30.0 if dir > 0.0 else x0 + 70.0, 0))
			_press([&"move_right" if dir > 0.0 else &"move_left"])
			var clipped := 0
			var thin := INF
			for i in 200:
				await _frames(1)
				clipped += int(_clipped())
				thin = minf(thin, p.rig.body.puff)
			var short_of := (x0 - p.global_position.x) if dir > 0.0 else (p.global_position.x - x0 - 40.0)
			_assert(short_of > 0.0 and clipped == 0, "M1-E2: szczelina %d px w strone %d: staje przed nia, nigdy w terenie (%.0f px, %d taktow)" % [gap_case[1], dir, short_of, clipped])
			_assert(thin > 0.99, "M1-E2: cialo zachowuje grubosc (%.2f)" % thin)

	await _place(Vector2(770, 0))
	_press([&"move_right"])
	await _frames(150)
	_assert(p.global_position.x < 796.0 and not _clipped(), "M1-E2: szczelina 5 px nieprzechodnia (x %.0f)" % p.global_position.x)
	_press([&"move_left"])
	var at := p.global_position.x
	await _frames(90)
	_assert(p.global_position.x < at - 15.0, "M1-E2: spod niskiej szczeliny daje sie odejsc")

	# upadek: im wyzej, tym glebiej uginaja sie nogi, a cialo zachowuje grubosc
	var squash: Array[float] = []
	for h: float in [4.0, 30.0, 90.0]:
		await _place(Vector2(1250, 100))
		p.global_position.y = 100.0 - h
		p._apex_y = p.global_position.y
		p._was_on_floor = false
		p.reset_physics_interpolation()
		var low := 0.0
		for i in 120:
			await get_tree().physics_frame
			await get_tree().process_frame
			low = minf(low, p.rig._sq_v)
		squash.append(low)
	_assert(squash[0] > -0.01 and squash[1] < -0.05 and squash[2] < squash[1], "ugiecie nog zalezy od wysokosci (%s)" % str(squash))

	# bufor 120 ms
	await _place(Vector2(1250, 100))
	p._buffered = &"pierce"
	p._buffered_t = 0.05
	await _frames(1)
	_assert(p.state_machine.get_state_name() == &"Pierce", "bufor: swiezy przycisk wykonany po powrocie do pelzania")
	await _frames(40)
	p._buffered = &"pierce"
	p._buffered_t = 0.5
	await _frames(2)
	_assert(p.state_machine.get_state_name() == &"Crawl", "bufor: stary przycisk przepada")

	# laska przy krawedzi
	p._off_floor_t = Tuning.feel.edge_grace_s * 0.5
	var grace := p.floor_recently()
	p.global_position.y -= 40.0
	await _frames(12)
	_assert(grace and not p.floor_recently(), "laska krawedzi trwa %.2f s" % Tuning.feel.edge_grace_s)

	# duzy efekt najwyzej raz na kilka minut
	FeelDirector._large_at = -1.0e12
	_assert(FeelDirector.take_large() and not FeelDirector.take_large(), "duzy efekt ma limit")
	_assert(FeelDirector.effect(FeelDirector.Weight.LARGE, Vector2.ZERO, Color.WHITE) == FeelDirector.Weight.MEDIUM, "duzy ponad limit schodzi do sredniego")

	# trzeci kes z rzedu
	FeelDirector._bite_at = -1.0e12
	for i in 3:
		EventBus.patch_bitten.emit(1, Vector2.ZERO, 1, 3)
	_assert(FeelDirector._streak == 3 and p.rig._orbs.flash > 0.0, "trzeci kes: mlask i blysk brzucha")

	# ubita sciezka i przebicie (cisza wraca)
	_assert(is_equal_approx(Tuning.feel.tamped_path_mult, 1.25), "ubita sciezka o 25% szybsza")
	var muted := AudioServer.is_bus_mute(0)
	FeelDirector._set_silence(true)
	FeelDirector._set_silence(false)
	_assert(AudioServer.is_bus_mute(0) == muted, "cisza przy przebiciu przywraca glosnosc gracza")

	await _walls_and_hint()
	await _grip()
	await _moments()

	_press([])
	print("verify_feel: %d sprawdzen, %d bledow" % [_checks, _fails])
	get_tree().quit(1 if _fails > 0 else 0)


## C-12 i C-06: pierwszy odrost dostaje chwile raz, kepka kurczy sie plynnie; M1-E6: tafla puszcza stopniowo.
func _moments() -> void:
	await _place(Vector2(1250, 100))
	GameState.tips.clear()
	GameState.deeds.clear()
	var m := Moments.new(p)
	add_child(m)
	var bed := AlgaePatch.new()
	bed.planted = true
	bed.sown = true
	bed.mass = 3
	bed.wet_streak = 1
	bed.position = p.global_position + Vector2(30, 0)
	add_child(bed)
	EventBus.night_resolved.emit({})
	await _frames(3)
	_assert(not GameState.tips.has(&"first_regrowth"), "noc bez odrostu to jeszcze nie chwila")
	GameState.mark_deed(&"patch_regrown")
	EventBus.night_resolved.emit({})
	await _frames(20)
	_assert(GameState.tips.has(&"first_regrowth") and p.smooth_camera.zoom.x > 1.0, "pierwszy odrost: kamera podchodzi")
	await _frames(int(60.0 * (Tuning.feel.moment_in_s + Tuning.feel.moment_hold_s + Tuning.feel.moment_out_s)) + 20)
	_assert(is_equal_approx(p.smooth_camera.zoom.x, 1.0), "kamera wraca")
	GameState.mark_deed(&"patch_regrown")
	EventBus.night_resolved.emit({})
	await _frames(20)
	_assert(is_equal_approx(p.smooth_camera.zoom.x, 1.0), "drugi odrost juz bez zblizenia")
	bed.mass = 1
	await get_tree().process_frame
	_assert(bed._shown > 1.0, "kepka kurczy sie plynnie, nie skokiem")
	await _frames(40)
	_assert(is_equal_approx(bed._shown, 1.0), "i dochodzi do prawdziwej masy")
	p.hydration = p.max_hydration
	GameState.hunger_left = 0.0
	p.surface_tension_timer = 0.0
	var free := p.get_speed_multiplier()
	p.surface_tension_timer = p.surface_tension_delay
	var held := p.get_speed_multiplier()
	p.surface_tension_timer = p.surface_tension_delay * 0.5
	var half := p.get_speed_multiplier()
	p.surface_tension_timer = 0.0
	_assert(held < free * 0.35 and half > held and half < free, "M1-E6: tafla puszcza stopniowo (%.2f, %.2f, %.2f)" % [held, half, free])

## Trzymanie sie (M1-E10): spada tylko ten, kto naprawde pcha od sciany.
func _grip() -> void:
	var x := 9000.0
	_box(Rect2(x, 0, 200, 150))        # wysoki blok, pod nim daleko ziemia
	_box(Rect2(x - 200, 400, 600, 20))
	await _place(Vector2(x + 180, 0))
	_press([&"move_right"])
	var air := 0
	for i in 200:
		await _frames(1)
		air += int(not p.is_on_floor() and not p.is_wall_climbing)
	_assert(air == 0 and p.is_wall_climbing and p.global_position.y > 15.0, "krawedz: idzie dalej w dol po scianie, nie spada (%d taktow w powietrzu, y %.0f)" % [air, p.global_position.y])
	_press([])
	await _frames(10)
	_press([&"move_right"])
	await _frames(int(60.0 * Tuning.feel.cling_release_s * 0.5))
	_press([])
	await _frames(10)
	_assert(p.is_wall_climbing, "musniecie klawisza od sciany nie puszcza pazurow")
	_press([&"move_right"])
	await _frames(int(60.0 * Tuning.feel.cling_release_s) + 8)
	_assert(not p.is_wall_climbing, "przytrzymany kierunek od sciany puszcza")
	_press([])
	# stopien do edge_drop schodzi zwyklym krokiem
	_box(Rect2(x + 1000, 0, 60, 60))
	_box(Rect2(x + 1060, 12, 100, 48))
	await _place(Vector2(x + 1040, 0))
	_press([&"move_right"])
	var cling := 0
	for i in 120:
		await _frames(1)
		cling += int(p.is_wall_climbing)
	_assert(cling == 0 and p.global_position.x > x + 1070.0, "niski stopien: zwykly krok, bez wspinania (%d)" % cling)
	# przerwane siegniecie wraca na swoja sciane
	_box(Rect2(x + 1980, -300, 20, 320))
	_box(Rect2(x + 2030, -300, 20, 320))
	_box(Rect2(x + 1900, 0, 240, 20))
	await _place(Vector2(x + 2007, 0))
	_press([&"move_up", &"move_left"])
	await _frames(110)
	var y0 := p.global_position.y
	_press([&"move_right"])
	for i in 60:
		await _frames(1)
		if p.is_stretching:
			break
	await _frames(8)
	_press([&"move_left"])
	await _frames(60)
	_assert(p.is_wall_climbing and not p.is_stretching and p.cling_normal.x > 0.5 and p.global_position.y < y0 + 6.0, "przerwane siegniecie wraca na sciane (y %.0f -> %.0f)" % [y0, p.global_position.y])
	_press([])


## Przejscie ze sciany na sciane bez trzymania gory i podpowiedz, co zawadza.
func _walls_and_hint() -> void:
	var x := 6000.0
	_box(Rect2(x - 20, -200, 20, 220))
	_box(Rect2(x + 30, -200, 20, 220))
	_box(Rect2(x - 100, 0, 240, 20))
	await _place(Vector2(x + 7, 0))
	_press([&"move_up", &"move_left"])
	await _frames(70)
	_assert(p.is_wall_climbing and p.cling_normal.x > 0.5 and p.global_position.y < -20.0, "wspina sie po lewej scianie (y %.0f)" % p.global_position.y)
	var y0 := p.global_position.y
	_press([&"move_right"])
	await _frames(70)
	_assert(p.is_wall_climbing and p.cling_normal.x < -0.5, "przytrzymany kierunek przenosi na przeciwna sciane 30 px dalej")
	_assert(p.global_position.y < y0 + 12.0, "i nie spada przy tym na dno (%.0f -> %.0f)" % [y0, p.global_position.y])
	_box(Rect2(x + 290, -200, 20, 220))
	_box(Rect2(x + 240, -200, 20, 220))
	_box(Rect2(x + 200, 0, 140, 20))
	await _place(Vector2(x + 275, 0))
	_press([&"move_right"])
	await _frames(int(60.0 * Tuning.feel.block_hint_delay) + 70)
	var hint: BlockHint = p.get_node("BlockHint")
	_assert(hint.visible and p.visual_root.modulate.a < 0.7, "pchanie w sciane odslania teren (krycie ciala %.2f)" % p.visual_root.modulate.a)
	_press([])
	await _frames(30)
	_assert(not hint.visible and is_equal_approx(p.visual_root.modulate.a, 1.0), "po puszczeniu cialo znow jest pelne")
	_press([&"move_down"])
	await _frames(int(60.0 * Tuning.feel.block_hint_delay) + 40)
	_assert(not hint.visible, "samo w dol na plaskiej ziemi to nie przeszkoda")
	_press([])
