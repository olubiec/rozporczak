extends Node
## Dwoch graczy na jednym urzadzeniu: sterowanie, brzuchy, ekran wspolny i dzielony, woda w dwoch miejscach, noc.

var _fails := 0


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	_fails += int(not ok)


func _frames(n: int) -> void:
	for _i in n:
		await get_tree().physics_frame
	await get_tree().process_frame


func _ready() -> void:
	InfiniteMoss.pending_seed = 5
	var w := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	await _frames(30)
	WeatherManager.auto_cycle = false
	var a := w.player as Player
	check(Coop.mode == Coop.Mode.SOLO and Coop.players().size() == 1, "gra zaczyna sie w pojedynke")
	check(not Coop.join_local(), "bez pada drugi gracz nie dolaczy")
	Coop._enter(Coop.Mode.LOCAL)
	await _frames(10)
	var b := Coop.partner
	check(Coop.players() == ([a, b] as Array[Player]), "dwoch graczy, pierwszy ma slot 0")
	check(b.global_position.distance_to(a.global_position) < 24.0, "drugi staje obok pierwszego")

	print("[sterowanie]")
	var xa := a.global_position.x
	var xb := b.global_position.x
	Input.action_press(&"p2_move_right")
	await _frames(90)
	Input.action_release(&"p2_move_right")
	check(absf(b.global_position.x - xb) > 6.0, "p2 idzie: %.1f px" % (b.global_position.x - xb))
	check(absf(a.global_position.x - xa) < 1.0, "p1 stoi")
	Input.action_press(&"move_right")
	xb = b.global_position.x
	await _frames(40)
	Input.action_release(&"move_right")
	check(absf(b.global_position.x - xb) < 3.0, "wspolna akcja nie rusza drugiego gracza")

	print("[brzuch]")
	check(GameState.night_cost() == 2 * GameState.eased(Tuning.economy.night_cost_player), "noc kosztuje za dwoch")
	var bed := w.add_patch(b.global_position + Vector2(0, 0))
	bed.mass = 3
	bed.cap = 3
	await _frames(3)
	GameState.acting = 1
	bed.interact(b)
	GameState.acting = 0
	Input.action_press(&"p2_interact")
	for _i in 200:
		await get_tree().process_frame
		if not GameState.bellies[1].is_empty():
			break
	Input.action_release(&"p2_interact")
	check(GameState.bellies[1].size() >= 1 and GameState.bellies[0].is_empty(), "kes trafia do brzucha tego, kto skubie")
	await _frames(3)
	var stored := GameState.pantry_total()
	b.global_position = GameState.active_shelter_pos + Vector2(0, -6)
	b.velocity = Vector2.ZERO
	await _frames(90)
	check(GameState.bellies[1].is_empty() and GameState.pantry_total() > stored, "drugi gracz odnosi jedzenie do wspolnej spizarni")

	print("[ekran]")
	check(w.view != null and w.view.views.size() == 1, "blisko siebie: jeden kadr")
	var home := a.global_position
	b.global_position = home + Vector2(800, 0) # zawsze co najmniej 3 chunki dalej
	b.unbury(true)
	await _frames(20)
	check(w.view.views.size() == 2, "daleko: ekran podzielony")
	var f := w.view.frames()
	await _frames(120)
	f = w.view.frames()
	check(f.size() == 2 and f[0].grow(4).has_point(a.global_position) and f[1].grow(4).has_point(b.global_position), "kazdy widzi siebie w swoim kadrze")
	check(w.view.views[0].rect.position.x < w.view.views[1].rect.position.x, "ten z lewej ma lewa polowe")
	var mid: Vector2 = w.view.to_world(b, w.view.views[1].rect.get_center())
	check(mid.distance_to(b.smooth_camera.global_position) < 1.0, "celownik liczy sie w kadrze swojego gracza")

	print("[swiat w dwoch miejscach]")
	check(w.chunks.has(floori(b.global_position.x / TerrainChunk.CHUNK_W) + 1), "teren buduje sie tez wokol drugiego gracza")
	WaterSim._join()
	var at_b := WaterSim.world_to_cell(b.global_position).x
	var near_b := func(r: Vector2i) -> bool: return at_b >= r.x and at_b < r.y
	check(near_b.call(Vector2i(WaterSim._active_from, WaterSim._active_to)) or near_b.call(WaterSim._second), "woda liczy sie tez przy drugim graczu")
	WaterSim.set_foci(a.global_position.x, a.global_position.x + 256.0 * (2 * Tuning.feel.water_active_chunks + 2))
	check(WaterSim._second.y > WaterSim._second.x and WaterSim._active_to <= WaterSim._second.x, "bardzo daleko: woda liczy sie w dwoch osobnych obszarach")
	WaterSim.set_foci(a.global_position.x, b.global_position.x)
	await _water_falls(b)

	print("[noc]")
	a.global_position = GameState.active_shelter_pos + Vector2(-4, -6)
	b.global_position = GameState.active_shelter_pos + Vector2(4, -6)
	await _frames(60)
	check(w.view.views.size() == 1, "znow razem: ekran sie laczy")
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	var day := GameState.days
	a.state_machine.transition_to(&"Tun")
	(a.state_machine.current_state as TunState)._fall_asleep()
	await _frames(20)
	check(not WeatherManager.is_timelapse_active and a.wants_sleep, "jeden spiacy czeka na drugiego")
	b.state_machine.transition_to(&"Tun")
	(b.state_machine.current_state as TunState)._fall_asleep()
	for _i in 600:
		await get_tree().physics_frame
		if GameState.days > day and not WeatherManager.is_timelapse_active:
			break
	await _frames(5)
	check(GameState.days == day + 1, "noc minela raz")
	check(a.state_machine.get_state_name() != &"Timelapse" and b.state_machine.get_state_name() != &"Timelapse", "obaj wstali")

	print("[koniec]")
	Coop.leave()
	await _frames(5)
	check(Coop.players().size() == 1 and a.controls.prefix == "", "zostaje jeden gracz ze zwyklym sterowaniem")
	check(not InputMap.has_action(&"p2_interact"), "akcje drugiego gracza znikaja")
	check(WaterSim._second == Vector2i.ZERO, "drugi obszar wody znika")
	print("VerifyCoop: %s" % ("OK" if _fails == 0 else "%d bledow" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)


## Woda nalana przy drugim graczu spada: jego obszar naprawde jest krokowany.
func _water_falls(b: Player) -> void:
	var c := WaterSim.world_to_cell(b.global_position + Vector2(0, -20))
	# powietrze nad powietrzem, nie kaluza: pelna woda nie ma dokad splynac
	while c.y > 2 and (WaterSim.is_solid_cell(c) or WaterSim.is_solid_cell(c + Vector2i(0, 1))
			or WaterSim.volume_at(WaterSim.cell_to_world(c + Vector2i(0, 1))) > 0.1):
		c.y -= 1
	WaterSim.set_volume(c, 1.0)
	await _frames(30)
	check(WaterSim.volume_at(WaterSim.cell_to_world(c)) < 0.9, "woda przy drugim graczu plynie")
