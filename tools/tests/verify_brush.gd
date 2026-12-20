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
	# punkt, w ktorym cale kolo pedzla to jeden material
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
				return p
	return Vector2.INF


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
	print("[zasieg] pad: 8 kierunkow tuz przy ciele")
	brush.using_pad = true
	brush._update_cursor()
	check(absf(brush.cursor.distance_to(brush.origin()) - Tuning.feel.brush_reach_pad) < 0.01, "kursor pada w stalej odleglosci")
	brush.using_pad = false
	brush._update_cursor()
	check(brush.cursor.distance_to(brush.origin()) <= Tuning.feel.brush_reach + 0.01, "kursor myszy w zasiegu")
