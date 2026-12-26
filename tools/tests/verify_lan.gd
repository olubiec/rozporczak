extends Node
## Gra w sieci: dwa prawdziwe procesy na jednym komputerze. Gospodarz (ten test) uruchamia goscia
## z argumentem `-- lan_guest port=... out=...`; gosc dopisuje swoje wyniki do pliku.

const SEED := 5
const GUEST_SEED := 77

var _fails := 0
var _guest := false
var _out := ""
var _lines: PackedStringArray = []
var _step := 0            # ostatni krok ogloszony przez druga strone
var _info: Variant = null
var _world: InfiniteMoss


func check(ok: bool, what: String) -> void:
	var line := ("  ok   " if ok else "  FAIL ") + ("[gosc] " if _guest else "") + what
	print(line)
	_lines.append(line)
	_fails += int(not ok)
	if _guest:
		_write()


func _write() -> void:
	var f := FileAccess.open(_out, FileAccess.WRITE)
	f.store_string("\n".join(_lines))
	f.close()


@rpc("any_peer", "call_remote", "reliable")
func _at(step: int, info: Variant) -> void:
	_step = step
	_info = info


func _tell(step: int, info: Variant = null) -> void:
	_at.rpc(step, info)


## True, gdy warunek spelnil sie w czasie.
func _until(cond: Callable, seconds := 10.0) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return bool(cond.call())


func _load_world(s: int) -> void:
	InfiniteMoss.pending_seed = s
	_world = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(_world)


func _ready() -> void:
	Engine.max_fps = 60
	var port := randi_range(20000, 40000)
	for arg in OS.get_cmdline_user_args():
		_guest = _guest or arg == "lan_guest"
		if arg.begins_with("port="):
			port = int(arg.substr(5))
		elif arg.begins_with("out="):
			_out = arg.substr(4)
	Tuning.coop.port = port
	Tuning.coop.beacon_port = port + 1
	WeatherManager.auto_cycle = false
	if _guest:
		await _play_guest()
	else:
		await _play_host(port)
	print("VerifyLan: %s" % ("OK" if _fails == 0 else "%d bledow" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)


func _dig(at: Vector2) -> void:
	for _i in 6:
		_world.apply_brush(at, Tuning.feel.brush_radius, -8.0, WorldGen.MAT_FELT)


## Miejsce w podlozu blisko gracza.
func _ground(p: Player, dx: float) -> Vector2:
	var at := p.global_position + Vector2(dx, 0)
	for _i in 60:
		at.y += 1.0
		if _world.density_smooth(at) > 2.0:
			break
	return at + Vector2(0, 2)


func _belly_of(slot: int) -> int:
	return (GameState.bellies[slot] as Array).size()


# ---------------------------------------------------------------- gospodarz

func _play_host(port: int) -> void:
	_load_world(SEED)
	var me := _world.player as Player
	await _until(func() -> bool: return false, 0.5)
	var early := _ground(me, 26.0)
	for dx: float in [-26.0, 40.0, -40.0, 54.0, -54.0]:
		if WorldGen.is_soft_mat(_world.material_at(early)):
			break
		early = _ground(me, dx) # kwarcu nie da sie kopac
	early = (early + Vector2(0, 3)).snapped(Vector2.ONE * TerrainChunk.CELL) # probka siatki, nie punkt miedzy probkami
	_dig(early)
	check(_world.density_smooth(early) <= 0.0, "gospodarz kopie, zanim ktos dolaczy")
	check(Coop.lan.host(), "gra otwarta w sieci")
	var out := OS.get_user_data_dir().path_join("lan_guest_%d.txt" % port)
	var pid := OS.create_process(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"),
		"res://tools/tests/VerifyLan.tscn", "--", "lan_guest", "port=%d" % port, "out=%s" % out])
	check(await _until(func() -> bool: return Coop.lan.live(), 40.0), "gosc polaczony")
	check(await _until(func() -> bool: return _step >= 1, 40.0), "gosc wczytal swiat")
	_tell(1, early)

	var b := Coop.partner
	var from := b.global_position
	check(await _until(func() -> bool: return _step >= 2, 20.0), "gosc przeszedl kawalek")
	await _until(func() -> bool: return b.global_position.distance_to(_info) < 1.5, 3.0)
	check(b.global_position.distance_to(_info) < 1.5 and b.global_position.distance_to(from) > 6.0,
		"widze go tam, gdzie jest (blad %.2f px)" % b.global_position.distance_to(_info))
	_tell(2)

	check(await _until(func() -> bool: return _step >= 3, 20.0), "gosc wykopal dolek")
	var hole: Vector2 = _info
	check(await _until(func() -> bool: return _world.density_smooth(hole) <= 0.0, 5.0), "jego dolek jest tez u mnie")
	var mine := _ground(me, -26.0)
	_dig(mine)
	# teren ruszony poza siecia (zgubiona zmiana): kontrola skrotow ma to naprawic
	var lost := Vector2.ZERO
	Coop.lan._acts += 1
	for dx: float in [-44.0, 44.0, -56.0, 56.0, -70.0, 70.0]:
		lost = _ground(me, dx)
		_dig(lost)
		if _world.density_smooth(lost) <= 0.0:
			break
	Coop.lan._acts -= 1
	check(_world.density_smooth(lost) <= 0.0, "teren ruszony poza siecia")
	_tell(3, [mine, lost])

	var bed: AlgaePatch = null
	for n in get_tree().get_nodes_in_group(&"patches"):
		if (n as AlgaePatch).planted:
			bed = n
	var had := bed.mass
	check(await _until(func() -> bool: return _step >= 4, 40.0), "gosc dostal teren")
	_tell(4, bed.global_position)
	check(await _until(func() -> bool: return bed.mass < had and _belly_of(1) > 0, 15.0), "gosc skubie kepke, a zjedzone liczy gospodarz")
	check(_belly_of(0) == 0, "moj brzuch bez zmian")
	check(await _until(func() -> bool: return _step >= 5, 20.0), "gosc widzi swoj brzuch")
	var stored := GameState.pantry_total()
	_tell(5)
	check(await _until(func() -> bool: return GameState.pantry_total() > stored and _belly_of(1) == 0, 15.0), "gosc oddal jedzenie do wspolnej spizarni")
	_tell(6, GameState.pantry_total())

	check(await _until(func() -> bool: return _step >= 7, 20.0), "gosc zna stan spizarni")
	GameState.add_to_pantry(&"algae", 8)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	var day := GameState.days
	me.global_position = GameState.active_shelter_pos + Vector2(0, -6)
	await _until(func() -> bool: return false, 0.5)
	me.state_machine.transition_to(&"Tun")
	(me.state_machine.current_state as TunState)._fall_asleep()
	await _until(func() -> bool: return false, 0.5)
	check(not WeatherManager.is_timelapse_active, "gospodarz czeka ze snem na goscia")
	_tell(8, day)
	check(await _until(func() -> bool: return GameState.days == day + 1, 20.0), "noc minela")
	check(await _until(func() -> bool: return _step >= 9, 20.0), "gosc obudzil sie tego samego ranka")
	WaterSim.add_rain(1.0, 1.0)
	await _until(func() -> bool: return false, 3.0)
	_tell(10, WaterSim.pack_around(Coop.partner.global_position.x))
	check(await _until(func() -> bool: return _step >= 11, 20.0), "gosc porownal wode")
	print("  siec: swiat i woda wyslane %d kB" % (Coop.lan.tx_bytes / 1024))
	Coop.leave()
	check(Coop.players().size() == 1, "koniec: gospodarz zostaje sam")
	check(await _until(func() -> bool: return not OS.is_process_running(pid), 30.0), "gosc skonczyl")
	if OS.is_process_running(pid):
		OS.kill(pid)
	var report := FileAccess.get_file_as_string(out)
	print(report)
	check(report.contains("KONIEC") and not report.contains("FAIL"), "wszystkie sprawdzenia goscia przeszly")
	DirAccess.remove_absolute(out)


# ---------------------------------------------------------------- gosc

func _play_guest() -> void:
	_load_world(GUEST_SEED)
	Coop.open_world = func() -> void:
		_world.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		_load_world(0)
	await get_tree().process_frame
	Coop.lan.look(true)
	check(await _until(func() -> bool: return not Coop.lan.found.is_empty(), 10.0), "gra gospodarza jest na liscie")
	check(Coop.lan.join("127.0.0.1"), "laczenie")
	check(await _until(func() -> bool: return Coop.mode == Coop.Mode.GUEST and not Coop.lan._loading, 40.0), "swiat gospodarza wczytany")
	check(_world.world_seed == SEED, "ten sam seed")
	var me := _world.player as Player
	await _until(func() -> bool: return false, 0.7)
	_tell(1)
	await _until(func() -> bool: return _step >= 1)
	check(_world.density_smooth(_info) <= 0.0, "dolek sprzed dolaczenia jest w moim swiecie")
	check(is_instance_valid(Coop.partner) and Coop.partner.puppet != null, "widze gospodarza")

	Input.action_press(&"move_left")
	await _until(func() -> bool: return false, 1.2)
	Input.action_release(&"move_left")
	await _until(func() -> bool: return false, 0.8)
	_tell(2, me.global_position)
	await _until(func() -> bool: return _step >= 2)

	var hole := _ground(me, 12.0)
	for dx: float in [-12.0, 20.0, -20.0, 28.0, -28.0]:
		if WorldGen.is_soft_mat(_world.material_at(hole)):
			break
		hole = _ground(me, dx) # kwarcu nie da sie kopac
	_dig(hole)
	_tell(3, hole)
	await _until(func() -> bool: return _step >= 3)
	var spots: Array = _info
	check(await _until(func() -> bool: return _world.density_smooth(spots[0]) <= 0.0, 5.0), "kopanie gospodarza jest u mnie")
	check(await _until(func() -> bool: return _world.density_smooth(spots[1]) <= 0.0, 20.0), "zgubiona zmiana terenu sama sie naprawia")
	_tell(4)

	await _until(func() -> bool: return _step >= 4)
	me.global_position = (_info as Vector2) + Vector2(0, -2)
	me.velocity = Vector2.ZERO
	await _until(func() -> bool: return false, 0.8)
	Input.action_press(&"interact")
	me.try_interact()
	check(await _until(func() -> bool: return _belly_of(0) > 0, 15.0), "zjedzone glony sa w moim brzuchu")
	Input.action_release(&"interact")
	_tell(5)
	await _until(func() -> bool: return _step >= 5)
	me.global_position = GameState.active_shelter_pos + Vector2(6, -6)
	me.velocity = Vector2.ZERO
	await _until(func() -> bool: return _step >= 6, 15.0)
	var stored := int(_info)
	check(await _until(func() -> bool: return GameState.pantry_total() == stored and _belly_of(0) == 0, 5.0), "wspolna spizarnia: %d" % stored)
	_tell(7)

	await _until(func() -> bool: return _step >= 8)
	var day := int(_info)
	check(await _until(func() -> bool: return WeatherManager.current_phase == WeatherManager.WeatherPhase.DRYING_WARNING, 5.0), "pora dnia od gospodarza")
	me.state_machine.transition_to(&"Tun")
	(me.state_machine.current_state as TunState)._fall_asleep()
	check(await _until(func() -> bool: return me.state_machine.get_state_name() == &"Timelapse", 10.0), "zasypiamy razem")
	check(await _until(func() -> bool: return GameState.days == day + 1 and me.state_machine.get_state_name() != &"Timelapse", 20.0), "budze sie nastepnego dnia")
	_tell(9)
	await _until(func() -> bool: return _step >= 10, 15.0)
	var part: Dictionary = _info
	var now := WaterSim.pack_around(me.global_position.x)
	var size := (int(part.b) - int(part.a)) * WaterSim.rows
	var theirs := (part.v as PackedByteArray).decompress(size, FileAccess.COMPRESSION_ZSTD)
	var ours := (now.v as PackedByteArray).decompress(size, FileAccess.COMPRESSION_ZSTD)
	var sum := 0.0
	var off := 0.0
	for k in size:
		sum += theirs[k]
		off += absf(float(theirs[k]) - float(ours[k]))
	check(part.a == now.a and off < sum * 0.15, "woda zgodna: roznica %.1f%%" % (100.0 * off / maxf(1.0, sum)))
	_tell(11)
	check(await _until(func() -> bool: return Coop.mode == Coop.Mode.SOLO, 15.0), "gospodarz wyszedl: wracam do gry w pojedynke")
	await _until(func() -> bool: return false, 0.5)
	check(Coop.players().size() == 1 and not WeatherManager.remote, "wlasny swiat dziala dalej")
	_lines.append("KONIEC")
	_write()
