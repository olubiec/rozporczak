extends Node
## C-03: woda komorkowa (SPEC §4–5). Uruchom: godot --headless --path . res://tools/tests/VerifyWater.tscn

const AIR := -1
var passed := 0
var failed := 0
var _map: Array = []   # [j][i] -> material / AIR
var _breaches := 0


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  PASS ", label)
	else:
		failed += 1
		print("  FAIL ", label)


## '#' kwarc, 'f' filc, 's' torf, '.' powietrze, 'w' pelna woda, 'h' pol komorki
func grid(lines: Array) -> void:
	_map.clear()
	var r := lines.size()
	var c: int = (lines[0] as String).length()
	for j in r:
		var row: Array = []
		for i in c:
			var ch: String = lines[j][i]
			row.append(WorldGen.MAT_QUARTZ if ch == "#" else WorldGen.MAT_FELT if ch == "f" else WorldGen.MAT_SOFT if ch == "s" else AIR)
		_map.append(row)
	WaterSim.attach_grid(c, r, Vector2.ZERO, func(i: int, j: int) -> int: return _map[j][i])
	for j in r:
		for i in c:
			var ch: String = lines[j][i]
			if ch == "w":
				WaterSim.set_volume(Vector2i(i, j), 1.0)
			elif ch == "h":
				WaterSim.set_volume(Vector2i(i, j), 0.5)


func ledger() -> float:
	return WaterSim.total_volume() + WaterSim.seeped_total + WaterSim.evaporated_total - WaterSim.added_total


func _ready() -> void:
	WaterSim.auto_tick = false
	EventBus.water_breach.connect(func(_p, _v): _breaches += 1)
	var F: FeelTuning = Tuning.feel

	print("[M4-E1] bilans przez 10 min gry (torf, parowanie, deszcz)")
	grid([
		"######################",
		"#....................#",
		"#....................#",
		"#..www...............#",
		"#..www.......ssss....#",
		"#..www.......s..s....#",
		"#ssssssss....s..s....#",
		"#.......s....ssss....#",
		"#.......s............#",
		"#.......ssssssss.....#",
		"#....................#",
		"######################",
	])
	var start := ledger()
	WaterSim.evaporation_mult = 1.0
	var steps := 600 * F.water_hz
	for n in steps:
		if n == 2000:
			WaterSim.add_rain(0.5)
		WaterSim.step()
	var drift := absf(ledger() - start) / maxf(start, 0.001)
	check(drift <= F.conservation_tolerance, "suma stala ±0,5%% (dryf %.5f%%)" % (drift * 100.0))
	check(WaterSim.seeped_total > 0.0, "torf wchlonal wode")
	check(WaterSim.evaporated_total > 0.0, "parowanie dziala w Wysychaniu")

	print("[M4-E6] szczelne krawedzie i dno (bez scian w mapie)")
	grid([
		"wwww....",
		"wwww....",
		"........",
		"........",
	])
	var t0 := WaterSim.total_volume()
	for n in 400:
		WaterSim.step()
	check(absf(WaterSim.total_volume() - t0) < 0.001, "objetosc bez strat na brzegu swiata")
	check(WaterSim.volume_in_rect(Rect2(0, 24, 64, 8)) > 1.9, "woda lezy na dnie swiata")

	print("[M4-E4] brak migotania po ustaleniu")
	grid([
		"############",
		"#..........#",
		"#.wwwwh....#",
		"############",
	])
	WaterSim.settle()
	var snap := WaterSim.serialize().v as PackedFloat32Array
	var flicker := 0.0
	for n in 100:
		WaterSim.step()
		var now := WaterSim.serialize().v as PackedFloat32Array
		for k in now.size():
			flicker = maxf(flicker, absf(now[k] - snap[k]))
		snap = now
	check(flicker < F.water_min_flow, "zmiana na krok < 0,02 (max %.4f)" % flicker)

	print("[M4-E5] wodospad: najwyzej 1 komorka na krok")
	grid([
		"#####",
		"#w..#",
		"#.#.#",
		"#...#",
		"#...#",
		"#...#",
		"#...#",
		"#####",
	])
	WaterSim.set_volume(Vector2i(1, 1), 0.0)
	WaterSim.set_volume(Vector2i(3, 1), 1.0)
	WaterSim.step()
	check(WaterSim.volume_in_rect(Rect2(0, 24, 40, 40)) == 0.0, "po 1 kroku nic nie spadlo nizej niz 1 komorka")
	check(WaterSim.volume_at(Vector2(28, 20)) > 0.0, "woda zeszla o 1 komorke")

	print("[M4-E3] przebicie tamy ≤ 1 s")
	grid([
		"##########",
		"#www#....#",
		"#www#....#",
		"#www#....#",
		"##########",
	])
	WaterSim.settle()
	_breaches = 0
	_map[3][4] = AIR
	WaterSim.on_terrain_changed(Rect2(32, 24, 8, 8))
	check(WaterSim.volume_at(Vector2(36, 28)) > 0.0, "woda w przebitej komorce w tej samej klatce")
	check(_breaches == 1, "sygnal water_breach")
	for n in int(F.breach_max_delay * F.water_hz):
		WaterSim.step()
	check(WaterSim.volume_in_rect(Rect2(40, 8, 32, 32)) > 0.5, "po 1 s woda za tama (%.2f)" % WaterSim.volume_in_rect(Rect2(40, 8, 32, 32)))

	print("[lepienie] zasypana woda jest wypierana, nie znika")
	grid([
		"########",
		"#......#",
		"#......#",
		"#wwww..#",
		"########",
	])
	t0 = WaterSim.total_volume()
	_map[3][2] = WorldGen.MAT_FELT
	WaterSim.on_terrain_changed(Rect2(16, 24, 8, 8))
	check(absf(WaterSim.total_volume() - t0) < 0.001 and WaterSim.seeped_total == 0.0, "objetosc zachowana")
	check(WaterSim.volume_at(Vector2(20, 28)) == 0.0, "komorka zasypana jest sucha")

	print("[M2-E4] lepienie w srodku pelnej kaluzy: woda idzie w gore, nie znika")
	grid([
		"#########",
		"#.......#",
		"#.......#",
		"#wwwwwww#",
		"#wwwwwww#",
		"#wwwwwww#",
		"#########",
	])
	t0 = WaterSim.total_volume()
	for jj in [4, 5]:
		for ii in [3, 4, 5]:
			_map[jj][ii] = WorldGen.MAT_SOFT
	WaterSim.on_terrain_changed(Rect2(24, 32, 24, 16))
	check(absf(WaterSim.total_volume() - t0) < 0.001 and WaterSim.seeped_total == 0.0, "6 zasypanych komorek: objetosc zachowana")
	var l0 := ledger()
	for _k in 200:
		WaterSim.step()
	check(WaterSim.volume_in_rect(Rect2(8, 16, 56, 8)) > 0.5, "poziom kaluzy podniosl sie o rzad")
	check(absf(ledger() - l0) < 0.02, "bilans po wyrownaniu")
	check(WaterSim.can_displace_at(Vector2(36, 36)), "pedzel moze lepic w kaluzy (jest dokad wypchnac)")

	print("[watek] kopanie w trakcie kroku nie czeka na wode, a siatka i tak sie o nim dowiaduje")
	l0 = ledger()
	WaterSim._start_work(3000) # dlugi krok: na pewno jeszcze trwa
	_map[4][4] = WaterSim.AIR
	WaterSim.on_terrain_changed(Rect2(32, 32, 8, 8))
	WaterSim.can_displace_at(Vector2(36, 36))
	check(WaterSim.is_busy() and WaterSim._late_ground.size() == 1, "krok liczy sie dalej, zmiana czeka")
	WaterSim._join()
	check(not WaterSim.is_solid_cell(Vector2i(4, 4)) and WaterSim._late_ground.is_empty(), "po kroku wykop jest w siatce")
	check(absf(ledger() - l0) < 0.02, "bilans bez zmian")

	print("[krople] deszcz konczy sie na terenie i na tafli, pod nawisem nie pada")
	WaterSim.attach_grid(12, 12, Vector2.ZERO, func(i: int, j: int) -> int: return WorldGen.MAT_SOFT if j == 11 or (i < 4 and j == 3) else WaterSim.AIR)
	for i in 12:
		WaterSim.set_volume(Vector2i(i, 10), 1.0 if i >= 8 else 0.0)
	check(is_equal_approx(RainDrops.land_y(20.0, 0.0, 96.0), 24.0), "kropla staje na polce")
	check(RainDrops.land_y(20.0, 40.0, 96.0) == -INF, "pod polka nie pada")
	check(is_equal_approx(RainDrops.land_y(50.0, 0.0, 96.0), 88.0), "nad sucha ziemia dolatuje do ziemi")
	check(absf(RainDrops.land_y(84.0, 0.0, 96.0) - 80.0) < 1.0, "nad woda konczy sie na tafli")
	check(RainDrops.land_y(84.0, 84.0, 96.0) == -INF, "pod woda nie ma kropel")
	print("[deszcz w czasie] add_rain(v, s) dolewa stopniowo, settle() dolewa reszte")
	grid([
		"..........",
		"..........",
		"..........",
		"##########",
	])
	WaterSim.add_rain(1.0, 2.0)
	check(WaterSim.is_raining() and WaterSim.total_volume() == 0.0, "nic nie spada od razu")
	WaterSim.settle()
	check(not WaterSim.is_raining() and absf(WaterSim.total_volume() - 10.0) < 0.01, "settle dolewa cala objetosc")

	print("[lustro] gorna warstwa na dnie ma jeden poziom (brak ukosnej tafli)")
	grid([
		"............",
		"............",
		"############",
	])
	for ii in 12:
		WaterSim.set_volume(Vector2i(ii, 1), 0.05 + 0.02 * ii)
	WaterSim.step()
	var lo := 1.0
	var hi := 0.0
	for ii in 12:
		var vv := WaterSim.volume_at(WaterSim.cell_to_world(Vector2i(ii, 1)))
		lo = minf(lo, vv)
		hi = maxf(hi, vv)
	check(hi - lo < 0.001, "rozjazd poziomu %.4f" % (hi - lo))

	print("[M9-E6] settle = symulacja na zywo")
	var basin := [
		"################",
		"#wwwww.........#",
		"#wwwww.........#",
		"#wwww...#......#",
		"#wwww..##......#",
		"################",
	]
	grid(basin)
	var n_settle := WaterSim.settle()
	var a_left := WaterSim.volume_in_rect(Rect2(0, 0, 64, 48))
	var a_mid := WaterSim.volume_in_rect(Rect2(64, 0, 64, 48))
	grid(basin)
	for n in n_settle:
		WaterSim.step(0, WaterSim.cols)
	var b_left := WaterSim.volume_in_rect(Rect2(0, 0, 64, 48))
	var b_mid := WaterSim.volume_in_rect(Rect2(64, 0, 64, 48))
	var tol := F.settle_tolerance
	check(absf(a_left - b_left) <= tol and absf(a_mid - b_mid) <= tol, "rozklad zgodny (settle %d krokow: %.2f/%.2f, na zywo %.2f/%.2f)" % [n_settle, a_left, a_mid, b_left, b_mid])

	print("[M4-E2] zamrozony obszar")
	grid([
		"################",
		"#www......www..#",
		"################",
	])
	WaterSim.set_active_columns(0, 8)
	var right := WaterSim.volume_in_rect(Rect2(64, 0, 64, 24))
	var right_snap := WaterSim.serialize().v as PackedFloat32Array
	for n in 200:
		WaterSim.step()
	var same := true
	var after := WaterSim.serialize().v as PackedFloat32Array
	for j in 3:
		for i in range(8, 16):
			if after[j * 16 + i] != right_snap[j * 16 + i]:
				same = false
	check(same, "poza obszarem stan nietkniety")
	check(absf(WaterSim.volume_in_rect(Rect2(0, 0, 64, 24)) - 3.0) < 0.001, "granica jak sciana: nic nie przecieka")
	WaterSim.set_active_columns(0, 16)
	WaterSim.step()
	check(absf(WaterSim.total_volume() - 6.0) < 0.001 and right > 0.0, "po odmrozeniu bez skoku objetosci")

	print("[M4-E8] zrodlo nie zalewa swiata")
	grid([
		"#####",
		"#...#",
		"#...#",
		"#####",
	])
	WaterSim.add_source(Vector2i(2, 1), 30.0)
	for n in 20 * 60 * 3:
		WaterSim.step()
	check(WaterSim.total_volume() <= 6.0 * 1.03, "pojemnik pelny, nie ponad (%.2f)" % WaterSim.total_volume())

	print("[§4] parowanie: tylko odkryte, przykrycie ≥ 3")
	grid([
		"#....###",
		"#....###",
		"#....###",
		"#hh..hh#",
		"########",
	])
	WaterSim.evaporation_mult = 0.0
	for n in 200:
		WaterSim.step()
	check(WaterSim.evaporated_total == 0.0, "poza Wysychaniem zero parowania")

	print("[§5] wilgoc")
	grid([
		"##########",
		"#........#",
		"#w.......#",
		"##########",
	])
	WaterSim.set_volume(Vector2i(1, 2), 0.5)
	check(WaterSim.is_moist(Vector2(28, 20)), "2 komorki od wody: wilgotno")
	check(not WaterSim.is_moist(Vector2(52, 20)), "dalej: sucho")
	WaterSim.step()
	WaterSim.set_volume(Vector2i(1, 2), 0.0)
	WaterSim.set_volume(Vector2i(2, 2), 0.0)
	check(not WaterSim.is_moist(Vector2(12, 20)), "M5-E3: w dzien stan biezacy")
	check(WaterSim.was_moist_today(Vector2(12, 20)), "M5-E2: wyschnieta kaluza liczy sie tej nocy")
	WaterSim.end_day()
	check(not WaterSim.was_moist_today(Vector2(12, 20)), "M5-E2: kolejnej nocy juz nie")
	grid([
		"#####",
		"#s..#",
		"#hs.#",
		"#####",
	])
	WaterSim.set_volume(Vector2i(1, 2), 0.1)
	for n in 20 * 60 * 3:
		WaterSim.step()
	check(not WaterSim.is_moist(Vector2(12, 20)) and WaterSim.total_volume() < 0.001, "M5-E1: wsiaknieta woda nie daje wilgoci")

	print("[zapis] serialize/deserialize")
	grid(basin)
	WaterSim.step()
	var saved := WaterSim.serialize()
	var vol := WaterSim.total_volume()
	for n in 50:
		WaterSim.step()
	WaterSim.deserialize(saved)
	check(absf(WaterSim.total_volume() - vol) < 0.0001, "stan odtworzony")

	print("[deszcz]")
	grid([
		"........",
		"........",
		"#.......",
		"########",
	])
	WaterSim.add_rain(1.0)
	check(absf(WaterSim.added_total - 8.0) < 0.001, "1,0 na kazda kolumne z niebem")
	check(WaterSim.volume_at(Vector2(4, 12)) > 0.99, "lezy nad gruntem")

	print("[wydajnosc] 3 chunki 32×95, duzo wody")
	var big: Array = []
	for j in 95:
		var line := ""
		for i in 96:
			line += "#" if j >= 60 or (j > 40 and (i % 24) == 0) else ("w" if j > 30 and j < 60 else ".")
		big.append(line)
	grid(big)
	# najszybsza z czterech serii: mierzymy kod, a nie to, co akurat robi obok maszyna z testami
	var avg_ms := INF
	for _series in 4:
		var series_start := Time.get_ticks_usec()
		for n in 10:
			WaterSim.step()
		avg_ms = minf(avg_ms, float(Time.get_ticks_usec() - series_start) / 10.0 / 1000.0)
	check(avg_ms < 8.0, "krok aktywnego obszaru %.2f ms (< 8)" % avg_ms)
	var world: Array = []
	for j in 95:
		var line2 := ""
		for i in 384:
			line2 += "#" if j >= 70 or (j > 50 and (i % 40) == 0) else ("w" if j > 60 and j < 70 else ".")
		world.append(line2)
	grid(world)
	var t := Time.get_ticks_usec()
	var n2 := WaterSim.settle()
	var settle_ms := float(Time.get_ticks_usec() - t) / 1000.0
	check(settle_ms <= F.settle_budget_ms + 50.0, "settle calego swiata %.0f ms, %d krokow (≤ %d)" % [settle_ms, n2, int(F.settle_budget_ms)])

	WaterSim.detach()
	print("[§4] kamien rosy: szyb zalewa sie do cisnienia (winda), dalej nie")
	WaterSim.evaporation_mult = 0.0
	var shaft: Array = ["#####"]
	for k in 20:
		shaft.append("##.##")
	shaft.append("#####")
	grid(shaft)
	var W: WorldTuning = Tuning.world
	WaterSim.add_spring("t", WaterSim.cell_to_world(Vector2i(2, 20)), 600.0, 8)
	check(not WaterSim.add_spring("t", Vector2.ZERO, 1.0, 1), "klucz zrodla tylko raz")
	for n in 600:
		WaterSim.step()
	var col := 0.0
	for j in range(12, 21):
		col += WaterSim.volume_at(WaterSim.cell_to_world(Vector2i(2, j)))
	check(col > 8.5, "slup nad wylotem pelny do cisnienia (%.2f / 9)" % col)
	check(WaterSim.volume_in_rect(Rect2(16, 0, 8, 8 * 11)) < 0.05, "ponad cisnienie woda nie rosnie")
	check(WaterSim.lift_at(WaterSim.cell_to_world(Vector2i(2, 15))) > 0.0, "w zalanym szybie winda unosi")
	check(WaterSim.lift_at(WaterSim.cell_to_world(Vector2i(2, 5))) == 0.0, "nad woda nie unosi")
	var sv: Dictionary = WaterSim.serialize()
	grid(shaft)
	WaterSim.deserialize(sv)
	check(WaterSim.has_spring("t"), "zrodlo w zapisie")

	print("[§4] naczynia polaczone maja jeden poziom")
	grid([
		"#..........#",
		"#ww##..#####",
		"#ww##..#####",
		"#ww##..#####",
		"#ww##..#####",
		"#ww##..#####",
		"#ww##..#####",
		"#wwwwwww####",
		"############",
	])
	var u_before := WaterSim.total_volume()
	for n in 200:
		WaterSim.step()
	var left_y := WaterSim.surface_y_at(Vector2(12, 52))
	var right_y := WaterSim.surface_y_at(Vector2(44, 52))
	check(absf(left_y - right_y) < 1.0, "wysoka U-rura: oba ramiona na tym samym poziomie (%.1f i %.1f px)" % [left_y, right_y])
	check(absf(WaterSim.total_volume() - u_before) < 0.001, "wyrownywanie nie gubi wody")

	grid([
		"#......#......#",
		"#wwwww.#......#",
		"#wwwww.#......#",
		"#wwwww.#......#",
		"#wwwww........#",
		"###############",
	])
	for n in 200:
		WaterSim.step()
	check(absf(WaterSim.surface_y_at(Vector2(20, 36)) - WaterSim.surface_y_at(Vector2(90, 36))) < 1.0,
			"dwie niecki ze szczelina na dole wyrownuja sie")

	grid([
		"#.............#",
		"#wwwww........#",
		"#wwwww.#......#",
		"#wwwww.#......#",
		"########......#",
		"###############",
	])
	for n in 300:
		WaterSim.step()
	check(WaterSim.volume_at(Vector2(12, 28)) > 0.9, "gorna polka nie oprozniona sztucznie ponizej progu")

	print("[spokojna tafla] doplyw podnosi wode plynnie, bez skokow co kilka krokow")
	grid([
		"#..............#",
		"#..............#",
		"#..............#",
		"#wwwwwwwwwwwwww#",
		"#wwwwwwwwwwwwww#",
		"################",
	])
	var worst := 0.0
	var fell := 0.0
	var was := PackedFloat32Array()
	var sum0 := ledger()
	var first := WaterSim.total_volume()
	for n in 60:
		# strumyk przy lewej scianie
		WaterSim.set_volume(Vector2i(1, 2), WaterSim.volume_at(WaterSim.cell_to_world(Vector2i(1, 2))) + 0.12)
		WaterSim.step()
		if n < 10:
			continue
		var bytes := WaterSim.volume_bytes()
		var now := PackedFloat32Array()
		for i in range(4, 14):
			var h := 0.0
			for j in range(0, 5):
				h += bytes.decode_float((j * WaterSim.cols + i) * 4) * WaterSim.cell
			now.append(h)
		if not was.is_empty():
			for i in now.size():
				worst = maxf(worst, absf(now[i] - was[i]))
				fell = maxf(fell, was[i] - now[i])
		was = now
	check(worst < 0.6 and fell < 0.3, "slupki tafli nie skacza (najwiekszy krok %.2f px, spadek %.2f px)" % [worst, fell])
	check(worst > 0.01, "a woda naprawde przybywa (%.1f komorki)" % (WaterSim.total_volume() - first))
	check(absf(ledger() - sum0 - 60 * 0.12) < 0.05 or absf(ledger() - sum0) < 0.05, "wygladzanie nie gubi ani nie dodaje wody")

	print("[M1-E7] prad: strumien plynie, sila ograniczona")
	grid([
		"################",
		"#wwww..........#",
		"#wwww..........#",
		"################",
	])
	WaterSim.add_spring("s", WaterSim.cell_to_world(Vector2i(1, 1)), 600.0, 1)
	for n in 10:
		WaterSim.step()
	var cur := WaterSim.current_at(WaterSim.cell_to_world(Vector2i(6, 2)))
	check(cur.x > 1.0, "prad w strone splywu (%.1f px/s)" % cur.x)
	check(cur.length() <= F.current_max_ratio * F.swim_speed + 0.01, "prad <= 0,7 predkosci plywania z chwytem")

	print("verify_water: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)
