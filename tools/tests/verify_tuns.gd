extends Node
## Beczulki i domownicy (SPEC §10-11). Uruchom: godot --headless --path . res://tools/tests/VerifyTuns.tscn

var passed := 0
var failed := 0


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


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	GameState.reset_run()
	InfiniteMoss.pending_seed = 7
	GameMenu.show_title = false
	var w := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	await _frames(10)
	var p := w.player as Player
	var tuns := {}
	for n in get_tree().get_nodes_in_group(&"tuns"):
		tuns[(n as Tun).id] = n
	check(tuns.size() == 3, "trzy beczulki w swiecie")
	var far := tuns[1].global_position.distance_to(p.global_position) as float
	check(far > 80.0 and far < 400.0, "pierwsza blisko domu (%.0f px)" % far)
	for id in tuns:
		var t: Tun = tuns[id]
		check(w.gen.density(t.position.x, t.position.y - 4.0, w.gen.surface(t.position.x)) <= 0.0, "beczulka %d lezy w wolnej komorze" % id)
	check(not GameState.has_boon(&"felt") and not p.brush.felt_unlocked, "na starcie filcu nie da sie kopac")

	# 1: woda obok przez 3 s
	var one: Tun = tuns[1]
	WaterSim.auto_tick = false
	var c := WaterSim.world_to_cell(one.global_position + Vector2(0, -4))
	WaterSim.set_active_columns(c.x - 8, c.x + 8)
	for di in range(-2, 2):
		WaterSim.set_volume(c + Vector2i(di, 0), 1.0)
	await _frames(int(Tuning.world.tun1_hold_s * 60.0) - 30)
	check(not one.is_awake(), "przed uplywem czasu spi")
	await _frames(60)
	check(one.is_awake() and p.brush.felt_unlocked, "woda budzi Krople: kopanie filcu odblokowane")
	check(p.brush.carry_cap == Tuning.economy.carry_mass_tun1, "udzwig wiekszy")

	# 2: karmienie na raty
	var two: Tun = tuns[2]
	two.interact(p)
	check(two.fed() == 0, "pusta spizarnia: nic nie wplacone")
	GameState.pantry = {&"algae": 8, &"pollen": 4}
	two.interact(p)
	check(two.fed() == 12 and GameState.pantry_total() == 0 and not two.is_awake(), "wplata czesciowa sie kumuluje (M10-E2)")
	GameState.pantry = {&"algae": 30}
	two.interact(p)
	check(two.is_awake() and int(GameState.pantry[&"algae"]) == 22 and GameState.has_boon(&"seal"), "Mszarka obudzona, reszta zostaje")
	check(p.brush._painted_mat() == WorldGen.MAT_FELT, "lepiony torf jest szczelny")

	# 3: zywa zielen obok
	var three: Tun = tuns[3]
	await _frames(20)
	check(not three.is_awake(), "bez zieleni spi")
	var bed := w.add_patch(three.global_position + Vector2(18, 0))
	bed.mass = 3
	var cb := WaterSim.world_to_cell(bed.global_position + Vector2(0, -3))
	WaterSim.set_active_columns(cb.x - 8, cb.x + 8)
	WaterSim.set_volume(cb, 1.0)
	await _frames(int(Tuning.world.tun1_hold_s * 60.0) + 30)
	check(three.is_awake() and GameState.has_boon(&"travel"), "wilgotna kepka budzi Swietlika")

	# domownicy
	GameState.pantry = {&"algae": 2}
	GameState.feed_residents()
	check(GameState.pantry_total() == 0 and not bool(GameState.tuns[1].hungry) and not bool(GameState.tuns[2].hungry) and bool(GameState.tuns[3].hungry),
			"jedza po kolei, ostatni glodny zasypia (M7-E3)")
	check(GameState.has_boon(&"travel") and not GameState.has_boon(&"light"), "nagroda zostaje, bonus spi (M10-E5)")
	GameState.pantry = {}
	GameState.feed_residents()
	check(one.is_awake() and p.brush.felt_unlocked, "glodni nie odchodza (M11-E1)")
	GameState.pantry = {&"algae": 3}
	GameState.feed_residents()
	check(not bool(GameState.tuns[3].hungry), "nakarmiony sie budzi")

	var snap := GameState.serialize()
	GameState.tuns.clear()
	GameState.deserialize(snap)
	check(GameState.has_boon(&"felt") and GameState.has_boon(&"travel"), "beczulki sa w zapisie")

	# linienie
	var molt := p.state_machine.get_node("Molt") as MoltState
	GameState.pantry = {}
	GameState.mark_deed(&"patch_regrown")
	GameState.season = 3
	for need in GameState.molt_needs(&"belly"):
		GameState.pantry[need] = GameState.molt_needs(&"belly")[need]
	p.velocity = Vector2.ZERO
	var from := p.global_position
	check(GameState.molt(&"belly"), "linienie oplacone")
	check(p.state_machine.get_state_name() == &"Molt", "zaczyna sie animacja linienia")
	await _frames(int(molt.total_length() * 60.0) - 20)
	check(p.state_machine.get_state_name() == &"Molt", "trwa ok. %.1f s" % molt.total_length())
	var at := p.global_position
	await _frames(90)
	check(p.state_machine.get_state_name() == &"Crawl" and p.visual_root.position.x == 0.0, "konczy w pelzaniu, bez przesuniec")
	check(at.distance_to(p.global_position) < 4.0, "po wyjsciu ze skory stoi")
	check(absf(p.global_position.y - from.y) < 16.0 and p.is_on_floor(), "nie spadl z progu norki (%.0f px)" % (p.global_position.y - from.y))
	check(absf(p.global_position.x - from.x) <= Tuning.feel.molt_crawl_px + 4.0, "wyszedl obok starej skory (%.0f px)" % (p.global_position.x - from.x))
	var colony: Node = w.find_children("*", "BurrowColony", true, false)[0]
	check(colony.get_children().any(func(n): return n is Exuvia), "pusta wylinka zostaje w norce")
	GameState.instar = 3
	for need in GameState.molt_needs(&"glow"):
		GameState.pantry[need] = GameState.molt_needs(&"glow")[need]
	check(GameState.molt(&"glow"), "drugie linienie")
	if p.state_machine.get_state_name() == &"Molt":
		Input.action_press(&"interact")
		await _frames(int(Tuning.feel.molt_skip_hold_s * 60.0) + 8)
		Input.action_release(&"interact")
		check(p.state_machine.get_state_name() == &"Crawl" and GameState.trait_level(&"glow") == 1, "przytrzymanie pomija, cecha zostaje")

	# karta roku
	var card: YearCard = w.find_children("*", "YearCard", true, false)[0]
	GameState.resolve_great_drought()
	check(card.visible and get_tree().paused, "po Wielkiej Suszy karta roku zatrzymuje gre")
	card.close()
	check(not get_tree().paused, "i mozna grac dalej")

	print("verify_tuns: %d passed, %d failed" % [passed, failed])
	GameState.reset_run()
	get_tree().quit(1 if failed > 0 else 0)
