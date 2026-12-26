extends Node
## Poprawki z _archiwum/plany/AUDYT.md: skroty robocze, wyjscie z kulki, sciezki, zapis przeszkod, tempo wilgoci,
## kamera, podpowiedzi, noc, plynna budowa terenu.
##   godot --headless --path . res://tools/tests/VerifyPolish.tscn

var passed := 0
var failed := 0
var w: InfiniteMoss
var p: Player


func check(ok: bool, label: String) -> void:
	if ok:
		passed += 1
		print("[PASS] ", label)
	else:
		failed += 1
		printerr("[FAIL] ", label)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _key(code: Key, shift := false) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.shift_pressed = shift
	e.pressed = true
	Input.parse_input_event(e)
	await _frames(2)
	var up := e.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await _frames(1)


func _press(action: StringName) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	p.state_machine.current_state.handle_input(ev)


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveGame.path = "user://verify_polish.dat"
	Settings.difficulty = 1
	WeatherManager.auto_cycle = false
	GameState.reset_run()
	InfiniteMoss.pending_seed = 5
	GameMenu.show_title = false
	w = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	p = w.player
	await _frames(20)
	var home := GameState.active_shelter_pos

	print("[skroty robocze]")
	GameState.pantry = {&"algae": 7}
	var days := GameState.days
	for k: Key in [KEY_R, KEY_F1, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9]:
		await _key(k)
	check(GameState.pantry_total() == 7 and GameState.days == days, "R i F1-F9 nie ruszaja przebiegu")
	check(WeatherManager.current_phase == WeatherManager.WeatherPhase.HUMID, "F1 bez Shiftu nie zmienia pory dnia")
	check(not InputMap.has_action(&"debug_reset"), "skrot kasujacy przebieg nie istnieje")

	print("[kulka]")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	var rolled := 0.0
	for dx: float in [0.0, 8.0, 16.0]:
		p.global_position = home + Vector2(dx, -14.0)
		p.velocity = Vector2.ZERO
		await _frames(20)
		p.state_machine.transition_to(&"Tun")
		var at := p.global_position.x
		await _frames(90)
		rolled = maxf(rolled, absf(p.global_position.x - at))
		check(WeatherManager.is_in_shelter(p.global_position), "kulka przy norce zostaje tam, gdzie mozna spac (dx %d, %s od norki)" % [dx, (p.global_position - home).round()])
	check(rolled < 6.0, "kulka przy norce nie toczy sie po zboczu (%.1f px)" % rolled)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	p.global_position = home + Vector2(220, -60)
	p.state_machine.transition_to(&"Tun")
	await _frames(10)
	Input.action_press(&"move_right")
	await _frames(10)
	Input.action_release(&"move_right")
	check(p.state_machine.get_state_name() == &"Tun", "w Suszy sam ruch nie rozwija z oslony")
	_press(&"curl")
	check(p.state_machine.get_state_name() != &"Tun", "w Suszy przycisk zwijania zawsze rozwija")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	await _frames(30)

	print("[wilgoc]")
	WaterSim._rain_left = 0.0
	var full_s := p.max_hydration / (p.air_drain_rate * WeatherManager.get_drying_multiplier())
	check(is_equal_approx(p.air_drain_rate, Tuning.feel.air_drain_rate) and full_s >= 75.0 and full_s <= 100.0, "pelny pasek starcza na %d s dnia (75-100)" % int(full_s))

	print("[sciezki]")
	var spot := p.global_position + Vector2(0, -4)
	for dx in range(0, 400, 16):
		# miejsce, po ktorym nikt w tym tescie jeszcze nie chodzil
		if absf(spot.x + dx - p.global_position.x) > 48.0 and w.chunks.has(floori((spot.x + dx) / 256.0)):
			spot.x += dx
			break
	for d in Tuning.feel.tamped_path_visits:
		check(not w.is_tamped(spot), "dzien %d: jeszcze bez sciezki" % (d + 1))
		GameState.days = days + d
		w.visit_path(spot, p._current_day())
		w.visit_path(spot, p._current_day())
	check(w.is_tamped(spot), "trzy rozne dni ubijaja sciezke")
	GameState.days = days

	print("[przeszkoda w zapisie]")
	var scene := load("res://src/interactables/SoftBarrier.tscn") as PackedScene
	var b := scene.instantiate() as SoftBarrier
	b.position = Vector2(333, 333)
	w.add_child(b)
	for i in b.max_hits:
		b.apply_pierce()
	var saved := GameState.serialize()
	GameState.reset_run()
	check(GameState.barriers.is_empty() and GameState.tips.is_empty(), "nowy przebieg zaczyna od zera")
	GameState.deserialize(saved)
	var again := scene.instantiate() as SoftBarrier
	again.position = Vector2(333, 333)
	w.add_child(again)
	check(again.is_queued_for_deletion(), "przebita przeszkoda nie wraca po wczytaniu")
	check(GameState.deed_count(&"cyst_cracked") == 0, "przeszkoda nie liczy sie jak cysta")

	print("[podpowiedzi]")
	var hud := w.find_child("HUD", true, false)
	GameState.tips.clear()
	check(hud.tip(&"probe", "x") and not hud.tip(&"probe", "x"), "podpowiedz pokazuje sie raz")
	check(GameState.serialize().tips.has(&"probe"), "i zapis o tym pamieta")

	print("[noc]")
	p.reset_to_shelter()
	p.current_exposure_zones.clear()
	check(p.get_current_exposure() > 0, "strefa oslony zgubiona")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	p.state_machine.transition_to(&"Timelapse", {"duration": 0.2})
	check(WeatherManager.get_blow_away_chance(WeatherManager._timelapse_exposure) == 0.0, "z norki wiatr nie porywa")
	await get_tree().create_timer(0.6).timeout
	check(p.global_position.distance_to(home) < 40.0, "pobudka w domu")
	GameState.days = days
	var wet := w.add_patch(home + Vector2(4, 0)) as AlgaePatch
	var pics := NightPictures.new()
	add_child(pics)
	for n in get_tree().get_nodes_in_group(&"patches"):
		if n != wet:
			(n as AlgaePatch).planted = false
	check(wet == null or pics._bed_fate() == &"bed_grows", "sama wilgotna grzadka: rosnie")
	var dry := w.add_patch(home + Vector2(150, -90)) as AlgaePatch
	if dry != null and not dry.is_moist():
		check(pics._bed_fate() == &"bed_dries", "jedna sucha grzadka: obrazek ostrzega")
	pics.queue_free()

	await _camera()
	await _building()
	print("Polish: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


## Kamera wyprzedza ruch, a postac nie drga na ekranie w te i z powrotem.
func _camera() -> void:
	print("[kamera]")
	p.reset_to_shelter()
	p.hydration = p.max_hydration
	await _frames(30)
	var cam := p.smooth_camera as SmoothCamera
	Input.action_press(&"move_right")
	var last := INF
	var last_dir := 0.0
	var flips := 0
	var since := 1000
	var walked := 0.0
	while walked < 4.0:
		await get_tree().process_frame
		walked += get_process_delta_time()
		var x := p.rig._canvas.x - cam._snapped_pos.x
		since += 1
		if last != INF and absf(x - last) >= 1.0:
			var d := signf(x - last)
			if d * last_dir < 0.0 and since < 12:
				flips += 1
			last_dir = d
			since = 0
		last = x
	check(cam._look.x > Tuning.feel.camera_look.x * 0.6, "po 4 s marszu kamera patrzy w przod (%.0f px)" % cam._look.x)
	check(flips <= 1, "postac nie drga na ekranie przy ruchu kamery (%d)" % flips)
	Input.action_release(&"move_right")
	for i in 90:
		await get_tree().physics_frame
	var held := cam._look
	for i in 60:
		await get_tree().physics_frame
	check(cam._look.is_equal_approx(held), "w miejscu kamera nie odjezdza")


## Zaden pojedynczy krok budowy terenu nie moze zabrac calej klatki. Kazdy etap liczy sie z najszybszego
## z 4 chunkow: obciazona maszyna testowa zawyza pojedyncze pomiary.
func _building() -> void:
	print("[budowa terenu]")
	var best := {}
	for c in range(-6, -2):
		var ch := TerrainChunk.new()
		ch.setup(w.gen, c, null)
		add_child(ch)
		var top := {}
		while not ch.is_done():
			var st := ch.stage
			var t := Time.get_ticks_usec()
			ch.advance()
			top[st] = maxi(int(top.get(st, 0)), Time.get_ticks_usec() - t)
		for st: int in top:
			best[st] = mini(int(best.get(st, 1 << 30)), top[st])
		ch.free()
	var worst := 0
	for st: int in best:
		worst = maxi(worst, best[st])
	check(worst < 8333, "najdluzszy krok budowy miesci sie w klatce (%.1f ms)" % (worst / 1000.0))
