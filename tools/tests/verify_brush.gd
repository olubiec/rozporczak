extends Node
## C-01/C-02/C-04: pedzel (M2-E1…E9), odkopywanie (M1-E3), start nie w materiale, ubite sciezki, zapis terenu.
## godot --headless --path . res://tools/tests/VerifyBrush.tscn

var passed := 0
var failed := 0
var world: InfiniteMoss
var brush: Brush
var refusals: Array[StringName] = []
var dug_events := 0
var eco: Node


func check(cond: bool, label: String) -> void:
	if cond:
		passed += 1
		print("  ok   ", label)
	else:
		failed += 1
		print("  FAIL ", label)


func _ready() -> void:
	# udawana ekonomia (AG-03 dostarczy prawdziwa): belly_t + spend_belly_t
	var src := GDScript.new()
	src.source_code = "extends Node\nvar belly_t := 100\nfunc spend_belly_t(t: int) -> bool:\n\tif belly_t < t:\n\t\treturn false\n\tbelly_t -= t\n\treturn true\n"
	src.reload()
	eco = Node.new()
	eco.set_script(src)
	eco.name = "Economy"
	get_tree().root.add_child.call_deferred(eco)
	await get_tree().process_frame

	world = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	add_child(world)
	for _k in 3:
		await get_tree().physics_frame
	brush = world.player.brush
	EventBus.brush_refused.connect(func(_p, r): refusals.append(r))
	EventBus.brush_dug.connect(func(_p, _m, _n): dug_events += 1)
	for c in world.chunks:
		(world.chunks[c] as TerrainChunk).build_all()

	_spawn_and_unbury()
	_dig_rules()
	_pile_rules()
	_locks()
	_paths_and_save()
	_input_map()

	print("verify_brush: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)


func _find(mat: int, near: Vector2) -> Vector2:
	# punkt, w ktorym cale kolo pedzla to jeden material (preferuj powierzchnie/sciane, nie glebokie wnetrze)
	var fallback := Vector2.INF
	for r in range(0, 400, 8):
		for k in 24:
			var a := TAU * float(k) / 24.0
			var p := near + Vector2(cos(a), sin(a)) * float(r)
			if p.y < 20.0 or p.y > WorldGen.WORLD_H - 20.0:
				continue
			var ok := true
			for o in brush._circle_points(Tuning.feel.brush_radius):
				if world.density_smooth(p + o) <= 0.5 or world.material_at(p + o) != mat:
					ok = false
					break
			if ok:
				if world.density_smooth(p) <= 20.0:
					return p
				if fallback == Vector2.INF:
					fallback = p
	return fallback


func _spawn_and_unbury() -> void:
	print("[start] gracz nie rodzi sie w materiale")
	var p := world.player
	check(not p.is_buried(), "start wolny (seed %d)" % world.world_seed)
	check(world._spawn_ok(p.spawn_position), "punkt startu ma podloze i miejsce")

	print("[M1-E3] zasypanie: wypchniecie do wolnego miejsca w promieniu 24 px")
	var solid := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(0, 30))
	check(solid != Vector2.INF, "znaleziono miekki teren")
	var before := p.global_position
	p._last_safe_pos = before
	p.global_position = solid + Vector2(0, 5)
	check(p.is_buried(), "gracz w materiale wykryty")
	var moved := p.unbury()
	check(moved and not p.is_buried(), "wypchniety")
	check(p.global_position.distance_to(solid + Vector2(0, 5)) <= Tuning.feel.unbury_radius + 0.1 or p.global_position == before, "w promieniu 24 px albo ostatnia bezpieczna pozycja")
	p.global_position = before


func _dig_rules() -> void:
	var p := world.player
	print("[M2] kopanie miekkiego torfu")
	var soft := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(0, 30))
	var d0 := world.density_smooth(soft)
	var belly0: int = eco.belly_t
	check(brush.dig_stroke(soft), "pociagniecie kopie")
	check(world.density_smooth(soft) < d0, "gestosc spadla")
	var got := brush.mass_of(WorldGen.MAT_SOFT)
	check(got > 0.0 and got <= 3.0, "masa torfu w ladunku (%.2f, male kolo)" % got)
	check(eco.belly_t == belly0 - Tuning.economy.dig_cost_t, "koszt 0,2 µg z brzucha")
	check(dug_events == 1, "sygnal brush_dug")
	check(brush.speed_multiplier() < 0.5, "w trakcie kopania 1/3 predkosci")
	for _k in 4:
		brush.dig_stroke(soft)
	check(world.is_tamped(soft), "wykopana komorka jest ubita (M1-E9)")

	print("[M2-E2] pusty brzuch")
	eco.belly_t = 1
	var m0 := brush.carry_mass()
	var soft2 := _find(WorldGen.MAT_SOFT, soft + Vector2(24, 24))
	check(not brush.dig_stroke(soft2) and refusals.back() == &"belly_empty", "odmowa belly_empty")
	check(is_equal_approx(brush.carry_mass(), m0), "bez masy")
	eco.belly_t = 100

	print("[M2-E1] pelny udzwig: kopanie odrzucone, teren nietkniety")
	brush.carry[WorldGen.MAT_SOFT] = brush.carry_cap
	var dig_at := _find(WorldGen.MAT_SOFT, soft + Vector2(-40, 10))
	var dd := world.density_smooth(dig_at)
	check(not brush.dig_stroke(dig_at) and refusals.back() == &"full", "odmowa full")
	check(is_equal_approx(world.density_smooth(dig_at), dd), "teren bez zmian")
	check(abs(brush.speed_multiplier() - (1.0 - Tuning.feel.carry_speed_penalty) * Tuning.feel.dig_move_mult) < 0.01, "pelny ladunek −16% (razem z kopaniem)")
	print("[M2-E1] prawie pelny: kopie tylko do udzwigu")
	brush.carry[WorldGen.MAT_SOFT] = brush.carry_cap - 0.1
	check(brush.dig_stroke(dig_at), "kopie resztke")
	check(brush.carry_mass() <= brush.carry_cap + 0.001, "nie ponad udzwig (%.3f)" % brush.carry_mass())
	brush.carry.clear()

	print("[§2] kwarc i filc")
	var quartz := _find(WorldGen.MAT_QUARTZ, p.global_position)
	if quartz != Vector2.INF:
		var dq := world.density_smooth(quartz)
		check(not brush.dig_stroke(quartz) and refusals.back() == &"quartz", "kwarc: odmowa quartz")
		check(is_equal_approx(world.density_smooth(quartz), dq), "kwarc nietkniety")
	else:
		print("  (brak kwarcu w zasiegu: pomijam)")
	var felt := _find(WorldGen.MAT_FELT, p.global_position)
	if felt != Vector2.INF:
		check(not brush.dig_stroke(felt) and refusals.back() == &"felt_locked", "filc bez Sztyletow II: felt_locked")
		brush.felt_unlocked = true
		var soft_m := brush.mass_of(WorldGen.MAT_SOFT)
		var ok := false
		for _k in 8:
			ok = brush.dig_stroke(felt) or ok
		check(ok, "filc z Sztyletami II (twardy: kilka pociagniec)")
		check(brush.mass_of(WorldGen.MAT_FELT) > 0.0 and brush.mass_of(WorldGen.MAT_SOFT) >= soft_m, "masa filcu osobno (%.2f)" % brush.mass_of(WorldGen.MAT_FELT))
		brush.felt_unlocked = false
		brush.carry.clear()
	else:
		print("  (brak filcu w zasiegu: pomijam)")


func _pile_rules() -> void:
	var p := world.player
	print("[M2] lepienie")
	var air := p.global_position + Vector2(0, -60)
	while world.density_smooth(air) > 0.0 and air.y > 10.0:
		air.y -= 8.0
	check(not brush.pile_stroke(air) and refusals.back() == &"empty_hands", "bez ladunku: empty_hands")
	brush.carry[WorldGen.MAT_SOFT] = 4.0
	# M2-E9: w powietrzu bez kontaktu
	var sky := Vector2(p.global_position.x, 12.0)
	if world.density_smooth(sky) <= 0.0 and world.density_smooth(sky + Vector2(0, 16)) <= 0.0:
		check(not brush.pile_stroke(sky) and refusals.back() == &"no_support", "pac w pustke: no_support")
	# M2-E3: na sobie
	check(not brush.pile_stroke(p.global_position + Vector2(0, -5)) and refusals.back() == &"self", "nie zamurujesz siebie: self")
	check(not p.is_buried(), "gracz dalej wolny")
	brush.carry.clear()
	# kopanie i lepienie w tym samym miejscu: masa wraca do terenu bez strat
	var soft := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(60, 30))
	brush.dig_stroke(soft)
	brush.dig_stroke(soft)
	var m := brush.carry_mass()
	var d := world.density_smooth(soft)
	check(brush.pile_stroke(soft), "lepienie w wykopie")
	var used := m - brush.carry_mass()
	check(world.density_smooth(soft) > d and used > 0.0, "gestosc rosnie, masa zuzyta (%.2f)" % used)
	check(world.material_at(soft) == WorldGen.MAT_SOFT, "lepione = wybrany material (torf)")
	for _k in 6:
		brush.pile_stroke(soft)
	check(brush.carry_mass() < 0.05, "caly wykop zalepiony ladunkiem (zostalo %.3f)" % brush.carry_mass())
	brush.carry[WorldGen.MAT_SOFT] = 4.0
	for _k in 4:
		brush.pile_stroke(soft)
	check(not world.is_tamped(soft), "lepienie kasuje ubicie")
	print("[bez marnowania] lepienie w pelny teren nic nie zuzywa")
	brush.carry[WorldGen.MAT_SOFT] = 3.0
	var deep := Vector2.INF
	for r in range(40, 400, 8):
		for a in 16:
			var q := p.global_position + Vector2.from_angle(TAU * a / 16.0) * float(r)
			var all_deep := true
			for o in brush._circle_points(Tuning.feel.brush_radius + 10.0):
				if world.density_smooth(q + o) < TerrainChunk.MASS_UNIT + 12.0:
					all_deep = false
					break
			if all_deep and world.lock_reason(q, Tuning.feel.brush_radius, false) == &"":
				deep = q
				break
		if deep != Vector2.INF:
			break
	if deep != Vector2.INF:
		brush.pile_stroke(deep)
		check(is_equal_approx(brush.mass_of(WorldGen.MAT_SOFT), 3.0), "pelny teren: masa nietknieta")
	else:
		print("  (brak glebokiego terenu w zasiegu: pomijam)")
	print("[wybor materialu] Tab/R3")
	brush.carry[WorldGen.MAT_FELT] = 2.0
	brush.pile_mat = WorldGen.MAT_SOFT
	brush.cycle_pile_material()
	check(brush.pile_mat == WorldGen.MAT_FELT, "przelaczenie na filc")
	brush.carry.erase(WorldGen.MAT_FELT)
	brush.cycle_pile_material()
	check(brush.pile_mat == WorldGen.MAT_SOFT, "bez filcu wraca do torfu")
	var sv: Dictionary = JSON.parse_string(JSON.stringify(brush.serialize()))
	brush.carry.clear()
	brush.deserialize(sv)
	check(is_equal_approx(brush.mass_of(WorldGen.MAT_SOFT), 3.0), "zapis ladunku")
	brush.carry.clear()


func _locks() -> void:
	var p := world.player
	print("[lock_region] skorupa i kepka")
	var soft := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(-80, 40))
	var id := world.lock_region(Rect2(soft - Vector2(10, 10), Vector2(20, 20)), &"shell")
	check(not brush.dig_stroke(soft) and refusals.back() == &"shell", "skorupa: shell przy kopaniu")
	brush.carry[WorldGen.MAT_SOFT] = 2.0
	check(not brush.pile_stroke(soft) and refusals.back() == &"shell", "skorupa: shell przy lepieniu")
	world.unlock_region(id)
	var id2 := world.lock_region(Rect2(soft - Vector2(10, 10), Vector2(20, 20)), &"patch", true)
	check(not brush.pile_stroke(soft) and refusals.back() == &"patch", "kepka: lepienie odrzucone")
	check(brush.dig_stroke(soft), "kepka: kopanie dozwolone")
	world.unlock_region(id2)
	brush.carry.clear()


func _paths_and_save() -> void:
	var p := world.player
	print("[C-04] ubita sciezka: 3 wizyty w roznych dniach")
	var spot := p.global_position + Vector2(0, -4)
	var ch: TerrainChunk = world.chunks[floori(spot.x / TerrainChunk.CHUNK_W)]
	ch.tamped.clear()
	world.visit_path(spot, 1)
	world.visit_path(spot, 1)
	world.visit_path(spot, 2)
	check(not world.is_tamped(spot), "2 dni: jeszcze nie")
	world.visit_path(spot, 3)
	check(world.is_tamped(spot), "3 dzien: ubita")

	print("[AG-06] zapis terenu")
	var data := world.serialize_terrain()
	var json := JSON.stringify(data)
	var back: Dictionary = JSON.parse_string(json)
	check(back.has("chunks") and (back.chunks as Dictionary).size() > 0, "edycje w JSON")
	var probe := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(100, 40))
	brush.dig_stroke(probe)
	var dug_d := world.density_smooth(probe)
	var data2: Dictionary = JSON.parse_string(JSON.stringify(world.serialize_terrain()))
	var c := floori(probe.x / TerrainChunk.CHUNK_W)
	var fresh := TerrainChunk.new()
	fresh.setup(world.gen, c, world.terrain_material)
	fresh.deserialize_edits(data2.chunks[str(c)])
	while fresh.stage == 0: # probkowanie idzie po kilka kolumn na krok
		fresh.advance()
	check(absf(fresh.density_bilinear(probe - fresh.position) - dug_d) < 0.05, "edycja odtworzona w nowym chunku")
	check(fresh.is_tamped_local(probe - fresh.position) == world.is_tamped(probe), "ubicie odtworzone")
	fresh.free()


func _input_map() -> void:
	print("[pad] akcje pedzla i celowania maja pada")
	for a in [&"brush_dig", &"brush_pile", &"aim_left", &"aim_right", &"aim_up", &"aim_down"]:
		var has_pad := false
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadMotion or e is InputEventJoypadButton:
				has_pad = true
		check(has_pad, "%s na padzie" % a)
	var lmb_pierce := false
	for e in InputMap.action_get_events(&"pierce"):
		if e is InputEventMouseButton:
			lmb_pierce = true
	check(not lmb_pierce, "LPM nie dzga (LPM kopie)")
	var cyc := false
	for e in InputMap.action_get_events(&"brush_cycle"):
		cyc = cyc or e is InputEventJoypadButton
	check(cyc, "brush_cycle na padzie")
	print("[zasieg] pad: plynne analogowe celowanie i raycast powierzchniowy")
	brush.using_pad = true
	brush._pad_dir = Vector2.from_angle(0.37) # kat poza siatka 8 kierunkow
	brush._pad_dist = Tuning.feel.brush_reach_pad
	brush._update_cursor()
	check(absf(brush.aim_dir.angle() - 0.37) < 0.01, "pad nie przeskakuje do 8 kierunkow")
	check(brush.cursor.distance_to(brush.origin()) <= Tuning.feel.brush_reach_pad + 4.0, "kursor pada w zasiegu (z przycieciem do powierzchni)")
	# test blokowania raycastem: w strone pelnego terenu pod stopami kursor nie przechodzi przez sciane
	brush._pad_dir = Vector2.DOWN
	brush._pad_dist = Tuning.feel.brush_reach_pad
	brush._update_cursor()
	check(brush.surface_hit, "raycast trafia w powierzchnie pod graczem")
	check(brush.cursor.distance_to(brush.origin()) < brush._pad_dist, "kursor zatrzymuje sie na powierzchni (nie kopie przez sciane)")
	brush.using_pad = false
	brush._update_cursor()
	check(brush.cursor.distance_to(brush.origin()) <= Tuning.feel.brush_reach + 4.0, "kursor myszy w zasiegu")
	print("[materialy] rozne miekkie materialy")
	check(WorldGen.is_soft_mat(WorldGen.MAT_MOSS) and WorldGen.is_soft_mat(WorldGen.MAT_THICKET) and WorldGen.is_soft_mat(WorldGen.MAT_SOFT), "mech, gestwina i torf to miekkie materialy")
	check(WorldGen.can_dig(WorldGen.MAT_MOSS, WorldGen.MAT_SOFT) and WorldGen.can_dig(WorldGen.MAT_THICKET, WorldGen.MAT_SOFT), "mozna kopac mech i gestwine bez Sztyletow II")

	print("[statusy] pojedyncze zrodlo prawdy dig_status / pile_status")
	var p := world.player
	var soft_st := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(30, 30))
	if soft_st != Vector2.INF:
		check(brush.dig_status(soft_st) == &"", "dig_status == OK na miekkim terenie")
		brush.carry[WorldGen.MAT_SOFT] = brush.carry_cap
		check(brush.dig_status(soft_st) == &"full", "dig_status == full przy pelnym ladunku")
		brush.carry.clear()
	var quartz_st := _find(WorldGen.MAT_QUARTZ, p.global_position)
	if quartz_st != Vector2.INF:
		check(brush.dig_status(quartz_st) == &"quartz", "dig_status == quartz na kwarcu")
	var felt_st := _find(WorldGen.MAT_FELT, p.global_position)
	if felt_st != Vector2.INF:
		brush.felt_unlocked = false
		check(brush.dig_status(felt_st) == &"felt_locked", "dig_status == felt_locked bez Sztyletow II")
	var sky_st := Vector2(p.global_position.x, 12.0)
	if world.density_smooth(sky_st) <= 0.0 and world.density_smooth(sky_st + Vector2(0, 16)) <= 0.0:
		check(brush.dig_status(sky_st) == &"air", "dig_status == air w powietrzu")
		brush.carry[WorldGen.MAT_SOFT] = 4.0
		check(brush.pile_status(sky_st) == &"no_support", "pile_status == no_support bez oparcia")
	else:
		brush.carry[WorldGen.MAT_SOFT] = 4.0
	check(brush.pile_status(p.global_position + Vector2(0, -5)) == &"self", "pile_status == self na ciele gracza")
	var deep_st := Vector2.INF
	for r in range(40, 400, 8):
		for a in 16:
			var q := p.global_position + Vector2.from_angle(TAU * a / 16.0) * float(r)
			var all_deep := true
			for o in brush._circle_points(Tuning.feel.brush_radius + 10.0):
				if world.density_smooth(q + o) < TerrainChunk.MASS_UNIT + 12.0:
					all_deep = false
					break
			if all_deep and world.lock_reason(q, Tuning.feel.brush_radius, false) == &"":
				deep_st = q
				break
		if deep_st != Vector2.INF:
			break
	if deep_st != Vector2.INF:
		check(brush.pile_status(deep_st) == &"no_room", "pile_status == no_room w pelnym terenie")
	# naturalne powietrze przy powierzchni: pierwsze pociagniecie lepienia daje widoczny teren (> 0)
	var edge_pos := Vector2.INF
	for sx in range(int(p.global_position.x - 160), int(p.global_position.x + 160), 8):
		var sy := world.gen.surface(float(sx)) - 6.0
		if sy > 30.0 and world.density_smooth(Vector2(float(sx), sy)) < 0.0:
			var probe := Vector2(float(sx), sy)
			if brush.pile_status(probe) == &"":
				edge_pos = probe
				break
	if edge_pos != Vector2.INF:
		check(brush.pile_status(edge_pos) == &"", "pile_status == OK przy powierzchni")
		check(brush.pile_stroke(edge_pos), "lepienie w naturalnym powietrzu przy powierzchni")
		check(world.density_smooth(edge_pos) > 0.0, "pierwsze pociagniecie lepienia daje widoczny teren")
	brush.carry.clear()

	print("[dry-run] zgodnosc statusu z wynikiem pociagniecia")
	var dr_pos := p.global_position + Vector2(24, 16)
	var d_before := world.density_smooth(dr_pos)
	var dr_st := {}
	world.apply_brush(dr_pos, 10.0, -20.0, WorldGen.MAT_SOFT, Rect2(), dr_st, WorldGen.MAT_SOFT, INF, true)
	check(is_equal_approx(world.density_smooth(dr_pos), d_before), "dry_run nie zmienia gestosci terenu")

	var orig_felt := brush.felt_unlocked
	brush.felt_unlocked = false
	var dig_probes: Array[Vector2] = []
	for sx in range(int(p.global_position.x - 160), int(p.global_position.x + 160), 24):
		var sy := world.gen.surface(float(sx))
		dig_probes.append(Vector2(float(sx), sy + 2.0))
	for sx in range(int(p.global_position.x - 140), int(p.global_position.x + 140), 32):
		dig_probes.append(Vector2(float(sx), 520.0))
		dig_probes.append(Vector2(float(sx), 600.0))
	var dig_mismatch := 0
	var dig_bad_carry := 0
	for q in dig_probes:
		if world.chunks.get(floori(q.x / TerrainChunk.CHUNK_W)) == null:
			continue
		brush.carry.clear()
		var st := brush.dig_status(q)
		var ok := brush.dig_stroke(q)
		if (st == &"") != ok:
			dig_mismatch += 1
		if st != &"" and brush.carry_mass() > 0.001:
			dig_bad_carry += 1
	check(dig_mismatch == 0, "dig: status == wynik w %d punktach (niezgodnosci: %d)" % [dig_probes.size(), dig_mismatch])
	check(dig_bad_carry == 0, "dig: odmowa nie zmienia carry (%d)" % dig_bad_carry)

	var pile_mismatch := 0
	var pile_bad_carry := 0
	for q in dig_probes:
		if world.chunks.get(floori(q.x / TerrainChunk.CHUNK_W)) == null:
			continue
		brush.carry.clear()
		brush.carry[WorldGen.MAT_SOFT] = 20.0
		brush.pile_mat = WorldGen.MAT_SOFT
		var st := brush.pile_status(q)
		var before_m := brush.carry_mass()
		var ok := brush.pile_stroke(q)
		if (st == &"") != ok:
			pile_mismatch += 1
		if st != &"" and absf(brush.carry_mass() - before_m) > 0.001:
			pile_bad_carry += 1
	check(pile_mismatch == 0, "pile: status == wynik w %d punktach (niezgodnosci: %d)" % [dig_probes.size(), pile_mismatch])
	check(pile_bad_carry == 0, "pile: odmowa nie zmienia carry (%d)" % pile_bad_carry)

	var felt_pit := _find(WorldGen.MAT_SOFT, p.global_position + Vector2(-120, 40))
	if felt_pit != Vector2.INF:
		for dx in [-6.0, 0.0, 6.0]:
			for dy in [-6.0, 0.0, 6.0]:
				world.apply_brush(felt_pit + Vector2(dx, dy), 8.0, -40.0, WorldGen.MAT_FELT)
		brush.carry.clear()
		brush.carry[WorldGen.MAT_FELT] = 16.0
		brush.pile_mat = WorldGen.MAT_FELT
		for dx in [-4.0, 0.0, 4.0]:
			for dy in [-4.0, 0.0, 4.0]:
				world.apply_brush(felt_pit + Vector2(dx, dy), 8.0, 40.0, WorldGen.MAT_SOFT, Rect2(), null, WorldGen.MAT_FELT, 16.0)
		brush.carry.clear()
		brush.felt_unlocked = false
		check(brush.dig_status(felt_pit) == &"felt_locked", "regresja filcu: dig_status == felt_locked")
		check(not brush.dig_stroke(felt_pit), "regresja filcu: dig_stroke == false")
	brush.felt_unlocked = orig_felt
	brush.carry.clear()
