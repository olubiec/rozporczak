extends Node
## Dzwiek: bez plikow gra dotychczasowy zapas, dorzucony plik jest brany bez zmian w kodzie.
## godot --headless --path . res://tools/tests/VerifyAudio.tscn
## Pliki testowe powstaja w user://audio_test/, wiec assets/audio/ zostaje nietkniete.

const TMP := "user://audio_test/"
const FIXTURE := "res://tools/tests/fixtures/tone.ogg.bin" # 1 s sinusa, nieimportowany
## Nazwy z AUDIO_SPEC, dla ktorych gra nie ma jeszcze zdarzenia.
const NO_EVENT: Array[StringName] = [&"herbarium_new"]

var _failed := 0
var _passed := 0
var _written: Array[String] = []
var _calls := 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	_run.call_deferred()


func _fallback() -> bool:
	_calls += 1
	return true


func _root(dir: String) -> void:
	Sfx.root = dir
	MusicDirector.root = dir
	Sfx.reload()
	MusicDirector.reload()


func _put(path: String) -> void:
	DirAccess.make_dir_recursive_absolute((TMP + path).get_base_dir())
	var f := FileAccess.open(TMP + path, FileAccess.WRITE)
	f.store_buffer(FileAccess.get_file_as_bytes(FIXTURE))
	f.close()
	_written.append(TMP + path)


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds, true, false, true).timeout


func _sources(dir: String, out: PackedStringArray) -> void:
	for d in DirAccess.get_directories_at(dir):
		_sources(dir.path_join(d), out)
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") and f != "AudioTable.gd":
			out.append(FileAccess.get_file_as_string(dir.path_join(f)))


func _spec_names() -> PackedStringArray:
	var re := RegEx.create_from_string("(?m)^\\| *`([a-z0-9_]+)(?:\\.ogg)?` *\\|")
	var out := PackedStringArray()
	for m in re.search_all(FileAccess.get_file_as_string("res://docs/AUDIO_SPEC.md")):
		out.append(m.get_string(1))
	return out


func _run() -> void:
	WeatherManager.auto_cycle = false
	SaveGame.path = "user://test_audio_save.dat"
	SaveGame.delete()
	_table()
	_no_files()
	await _with_files()
	_cleanup()
	print("verify_audio: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)


func _table() -> void:
	var known := PackedStringArray()
	for n: Variant in AudioTable.SFX + AudioTable.STEMS + [AudioTable.TITLE] + AudioTable.STINGS.keys() + AudioTable.AMBIENCE:
		known.append(String(n))
	var spec := _spec_names()
	var lost := Array(spec).filter(func(n: String) -> bool: return not known.has(n))
	var extra := Array(known).filter(func(n: String) -> bool: return not spec.has(n))
	_assert(spec.size() > 80 and lost.is_empty() and extra.is_empty(), "Table matches AUDIO_SPEC (missing %s, extra %s)" % [lost, extra])
	var code := PackedStringArray()
	_sources("res://src", code)
	var all := "\n".join(code)
	var unused := AudioTable.SFX.filter(func(n: StringName) -> bool: return not NO_EVENT.has(n) and not all.contains("&\"%s\"" % n))
	_assert(unused.is_empty(), "Every sound effect has a playback site (%s)" % str(unused))


func _no_files() -> void:
	_root(TMP + "empty/")
	_assert(not Sfx.has(&"ui_click") and not Sfx.play(&"ui_click"), "No file and no fallback: silence")
	_calls = 0
	_assert(Sfx.play(&"dig_soft", _fallback, 10.0) and Sfx.play(&"dig_soft", _fallback, 10.0) and _calls == 2,
		"No file: the old sound plays, its own throttling untouched")
	_assert(not MusicDirector.is_processing() and not MusicDirector.ambience.is_processing(), "No files: music and ambience sleep")
	_assert(MusicDirector.get_children().filter(func(c: Node) -> bool: return not c.is_queued_for_deletion()).size() == 1, "No files: no music players")
	_assert(not MusicDirector.sting(&"sting_morning", _fallback) and _calls == 3, "No sting file: fallback")
	var bus := AudioServer.get_bus_index(&"Music")
	_assert(bus > 0 and Settings.BUSES.has(&"Music"), "Music bus and its setting exist")
	Settings.set_volume(&"Music", 0.4)
	Settings.save()
	var cfg := ConfigFile.new()
	_assert(cfg.load(Settings.PATH) == OK and is_equal_approx(cfg.get_value("sound", "Music", 1.0), 0.4)
		and absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.4)) < 0.1, "Music volume reaches the bus and is saved")
	Settings.set_volume(&"Music", 1.0)
	Settings.save()


func _with_files() -> void:
	for p: String in ["sfx/ui_click.ogg", "sfx/step_soft_1.ogg", "sfx/step_soft_2.ogg", "sfx/step_soft_3.ogg",
			"sfx/step_moss.ogg", "sfx/step_felt.ogg", "sfx/step_quartz.ogg", "sfx/step_path.ogg",
			"sfx/heartbeat_loop.ogg", "music/mus_base.ogg", "music/mus_home.ogg", "music/mus_explore_a.ogg",
			"music/sting_morning.ogg", "ambience/amb_moss_day.ogg"]:
		_put(p)
	_root(TMP)
	_assert(Sfx.streams(&"ui_click").size() == 1 and Sfx.streams(&"step_soft").size() == 3, "A dropped-in file and numbered variants are found")
	_assert((Sfx.streams(&"heartbeat_loop")[0] as AudioStreamOggVorbis).loop, "*_loop files loop")
	_calls = 0
	_assert(Sfx.play(&"ui_click", _fallback) and _calls == 0, "File present: the old sound stays quiet")
	for i in 5:
		Sfx.play(&"step_soft")
	_assert(Sfx.playing(&"step_soft") == Tuning.feel.audio_max_copies, "At most %d copies at once" % Tuning.feel.audio_max_copies)
	var pitched := true
	for c in Sfx.get_children():
		var p := c as AudioStreamPlayer
		if p != null and p.playing:
			pitched = pitched and p.bus == &"Effects" and absf(p.pitch_scale - 1.0) <= Tuning.feel.audio_pitch_jitter + 0.001
	_assert(pitched, "Files play on Effects, detuned at most 6%")
	_assert(not Sfx.play(&"ui_click", _fallback, 10.0) and _calls == 0, "Gap drops a repeat without falling back")

	_assert(MusicDirector.is_processing() and MusicDirector.ambience.is_processing(), "Music and ambience wake up with files")
	_assert(is_equal_approx(MusicDirector.bar_seconds(), 147000.0 / 44100.0), "A bar is 147000 samples")
	InfiniteMoss.pending_seed = 7
	var w: InfiniteMoss = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	for i in 300:
		await get_tree().physics_frame
		if w.player.is_on_floor():
			break
	Sfx.reload()
	w.player.crawl_sfx.stop()
	w.player.on_footstep()
	var steps := 0
	for n: StringName in [&"step_soft", &"step_moss", &"step_felt", &"step_quartz", &"step_path"]:
		steps += Sfx.playing(n)
	_assert(w.player.is_on_floor() and steps > 0 and not w.player.crawl_sfx.playing, "A footstep uses the material file")
	GameState.set_active_shelter(w.player.global_position)
	await _wait(MusicDirector.bar_seconds() + 0.3)
	_assert(MusicDirector.target_of(&"mus_base") == 1.0 and MusicDirector.target_of(&"mus_home") == 1.0
		and MusicDirector.target_of(&"mus_explore_a") == 0.0, "At home: base and home layer")
	var home := GameState.active_shelter_pos
	GameState.active_shelter_pos = home + Vector2(2000, 0)
	await _wait(MusicDirector.bar_seconds() + 0.3)
	_assert(MusicDirector.target_of(&"mus_home") == 0.0 and MusicDirector.target_of(&"mus_explore_a") == 1.0,
		"Away: the explore layer takes over on a bar line")
	WaterSim.set("_rain_left", 0.0) # pierwszy ranek pada, a amb_rain tu nie ma
	await _wait(0.5)
	_assert(MusicDirector.ambience.wanted() == &"amb_moss_day" and MusicDirector.ambience.covers(), "Day ambience comes from the file")
	_assert((w.get_node("AmbiencePlayer") as AudioStreamPlayer).volume_db < -20.0, "The old moss wav fades under it")
	GameState.active_shelter_pos = w.player.global_position
	await _wait(0.5)
	_assert(not MusicDirector.ambience.covers(), "No burrow file: the old wav stays")
	GameState.active_shelter_pos = home

	_assert(MusicDirector.sting(&"sting_morning", _fallback) and _calls == 0, "Sting file replaces the tone")
	await _wait(0.4)
	_assert(MusicDirector.get("_duck") < -7.0, "Music ducks under a sting")

	var b := Button.new()
	add_child(b)
	Sfx.reload()
	var before := Sfx.playing(&"ui_click")
	b.pressed.emit()
	_assert(Sfx.playing(&"ui_click") > before or before == Tuning.feel.audio_max_copies, "Any button clicks")
	b.queue_free()
	w.free()
	await _frames(3)


func _cleanup() -> void:
	_root(AudioTable.ROOT)
	for p in _written:
		DirAccess.remove_absolute(p)
	for sub: String in ["sfx", "music", "ambience", ""]:
		DirAccess.remove_absolute(TMP + sub)
	_assert(not FileAccess.file_exists(TMP + "sfx/ui_click.ogg"), "Temporary files are gone")
