extends Node
## Zapis gry i tempo progresji. godot --headless --path . res://tools/tests/VerifySave.tscn

const DIR := "user://test_slots"
const PATH := "user://test_save.dat"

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
	_run.call_deferred()


func _load_world() -> InfiniteMoss:
	get_tree().change_scene_to_file("res://src/world/InfiniteMoss.tscn")
	for i in 20:
		await get_tree().physics_frame
	return get_tree().current_scene as InfiniteMoss


func _stages() -> void:
	GameState.reset_run()
	var eggs: Array[int] = []
	var molts := 0
	for t: StringName in [&"belly", &"belly", &"cuticle", &"cuticle", &"stylets", &"glow"]:
		GameState.season = 4
		# czyny potrzebne do wszystkich stadiow (PLAN_MVP 3.4)
		for d: StringName in [&"patch_regrown", &"cyst_cracked", &"source_unclogged"]:
			GameState.mark_deed(d)
		for id in Tun.ORDER:
			GameState.tuns[id] = {"awake": true, "fed": 0, "hungry": false}
		for f in [&"algae", &"pollen", &"diatom", &"spore"]:
			GameState.pantry[f] = int(GameState.molt_needs(t).get(f, 0))
		var before := GameState.eggs
		molts += int(GameState.molt(t))
		eggs.append(GameState.eggs - before)
	_assert(molts == 6 and GameState.instar == 7, "Six molts to the last instar (%d)" % molts)
	_assert(eggs == [0, 0, 0, 1, 2, 3], "Eggs only from maturity, more later (%s)" % str(eggs))
	_assert(not GameState.can_molt_any() and GameState.molt_block_reason(&"glow") == "Fully grown", "No seventh molt")
	GameState.reset_run()
	GameState.instar = 6
	for f in [&"algae", &"pollen", &"diatom", &"spore"]:
		GameState.pantry[f] = 100
	GameState.tuns[3] = {"awake": true, "fed": 0, "hungry": false}
	_assert(GameState.molt_block_reason(&"glow").begins_with("Survive"), "Late instars need a Great Drought survived")
	GameState.season = 4
	_assert(GameState.eggs_for_molt(&"glow") == 4, "Full pantry adds an egg")
	GameState.dried_since_molt = true
	_assert(GameState.eggs_for_molt(&"glow") == 3, "Drying out costs an egg")
	GameState.reset_run()


func _wipe(p: String) -> void:
	for suffix: String in ["", ".bak", ".broken", ".tmp"]:
		if FileAccess.file_exists(p + suffix):
			DirAccess.remove_absolute(p + suffix)


func _garbage(p: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	f.store_string("broken")
	f.close()


func _sample(seed_value: int) -> Dictionary:
	return {"seed": seed_value, "game": {&"instar": 3, &"days": 4}, "phase": 0, "phase_timer": 0.0,
		"great_drought": false, "pos": Vector2.ZERO, "hydration": 1.0, "brush": {}, "terrain": {}, "water": {}}


## Kopie, uszkodzenia, sloty i migracja: bez swiata, na samych plikach.
func _files() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	SaveGame.dir = DIR
	SaveGame.legacy_path = DIR + "/save_0.dat"
	for n in range(1, SaveGame.SLOTS + 1):
		_wipe(SaveGame.slot_path(n))
	_wipe(SaveGame.legacy_path)

	SaveGame.select_slot(1)
	_assert(SaveGame.status() == SaveGame.Status.EMPTY and not SaveGame.has_backup(), "A new slot is empty")
	SaveGame.write_data(_sample(1))
	SaveGame.write_data(_sample(2))
	_assert(int(SaveGame.read().seed) == 2 and int(SaveGame.read(SaveGame.path + ".bak").seed) == 1, "Overwriting keeps the previous save as .bak")
	_assert(not FileAccess.file_exists(SaveGame.path + ".tmp"), "No temporary file left (M14-E1)")

	_garbage(SaveGame.path)
	_assert(SaveGame.status() == SaveGame.Status.BROKEN and SaveGame.has_backup(), "A damaged save is reported, the copy survives")
	_assert(not SaveGame.write_data(_sample(9)) and FileAccess.get_file_as_string(SaveGame.path) == "broken", "A damaged save is never overwritten")
	_assert(SaveGame.restore_backup() and int(SaveGame.read().seed) == 1, "Backup restores the previous save")
	_assert(FileAccess.file_exists(SaveGame.path + ".broken"), "The damaged file is kept next to it")

	var f := FileAccess.open_compressed(SaveGame.path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_32(SaveGame.VERSION + 1)
	f.store_64(0)
	f.close()
	_assert(SaveGame.status() == SaveGame.Status.NEWER and not SaveGame.write_data(_sample(9)), "A save from a newer game is left alone (M14-E2)")
	SaveGame.delete()
	_assert(SaveGame.status() == SaveGame.Status.EMPTY and FileAccess.file_exists(SaveGame.path + ".broken"), "New moss puts the unreadable file aside")
	SaveGame.write_data(_sample(3))
	SaveGame.delete()
	_assert(int(SaveGame.read(SaveGame.path + ".bak").seed) == 3, "New moss keeps a copy of the old one")

	SaveGame.select_slot(2)
	SaveGame.write_data(_sample(5))
	_assert(int(SaveGame.info(2).instar) == 3 and SaveGame.info(3).status == SaveGame.Status.EMPTY, "Slots are separate")

	_wipe(SaveGame.slot_path(1))
	SaveGame.select_slot(1)
	SaveGame.write_data(_sample(7))
	DirAccess.rename_absolute(SaveGame.path, SaveGame.legacy_path)
	_assert(SaveGame.migrate_legacy() and int(SaveGame.read().seed) == 7 and not FileAccess.file_exists(SaveGame.legacy_path), "The old single save becomes slot 1")
	_garbage(SaveGame.legacy_path)
	_assert(not SaveGame.migrate_legacy() and int(SaveGame.read().seed) == 7, "Migration never replaces slot 1")
	_wipe(SaveGame.legacy_path)
	SaveGame.path = PATH


func _run() -> void:
	WeatherManager.auto_cycle = false
	_stages()
	_files()
	WaterSim.process_mode = Node.PROCESS_MODE_DISABLED # woda stoi, zeby porownac zapis z wczytaniem
	SaveGame.path = PATH
	_wipe(PATH)
	get_tree().current_scene = null
	InfiniteMoss.pending_seed = 7
	GameMenu.show_title = false
	var w := await _load_world()
	var p := w.player as Player
	var food: ResourceNode = null
	for n in get_tree().get_nodes_in_group(&"food"):
		if n is ResourceNode:
			food = n
			break
	var food_pos := food.global_position
	GameState.belly.clear()
	food.on_pierced(p)
	var dig := p.global_position + Vector2(0, 8)
	w.apply_brush(dig, 6.0, -20.0, WorldGen.MAT_QUARTZ)
	var dens := w.density_at(dig)
	GameState.pantry[&"diatom"] = 7
	GameState.days = 2
	GameState.instar = 3
	GameState.traits[&"belly"] = 2
	p.hydration = 61.0
	# poza norka, inaczej po wczytaniu brzuch od razu strawi sie do spizarni
	GameState.set_active_shelter(Vector2(99999.0, 0.0))
	for i in 40:
		await get_tree().physics_frame
	p.hydration = 61.0
	var water := WaterSim.total_volume()
	var pos := p.global_position
	w.save_now()
	_assert(SaveGame.exists(), "Saving writes a readable file")
	var size := FileAccess.get_file_as_bytes(PATH).size()
	_assert(size < 2 * 1024 * 1024, "Save is small (%d kB, M14-E4 for a little-dug world)" % (size / 1024))

	GameState.reset_run()
	InfiniteMoss.pending_seed = 0
	w = await _load_world()
	p = w.player as Player
	_assert(w.world_seed == 7, "Same moss after loading")
	_assert(int(GameState.pantry.get(&"diatom", 0)) == 7 and GameState.instar == 3 and GameState.days == 2 and GameState.trait_level(&"belly") == 2, "Progress is restored")
	_assert(GameState.belly.size() == 1, "Belly is restored")
	_assert(p.global_position.distance_to(pos) < 3.0 and absf(p.hydration - 61.0) < 3.0, "Player stands where the game was saved")
	_assert(absf(w.density_at(dig) - dens) < 0.02, "Dug terrain stays dug (M14-E3)")
	_assert(absf(WaterSim.total_volume() - water) < maxf(1.0, water * 0.02), "Water is restored (%.1f / %.1f)" % [WaterSim.total_volume(), water])
	var eaten: ResourceNode = null
	for n in get_tree().get_nodes_in_group(&"food"):
		if n is ResourceNode and (n as ResourceNode).global_position.distance_to(food_pos) < 1.0:
			eaten = n
	_assert(eaten != null and eaten.is_collected, "Eaten food stays eaten after loading")
	GameState.days += Tuning.economy.wild_regrow_days
	EventBus.grow_cycle_completed.emit()
	_assert(not eaten.is_collected, "Wild food grows back after a few days")

	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("broken")
	f.close()
	_assert(SaveGame.read().is_empty(), "A damaged save is ignored, not a crash (M14-E2)")
	w.save_now()
	_assert(FileAccess.get_file_as_string(PATH) == "broken", "The running game does not write over it")
	_wipe(PATH)
	print("verify_save: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
