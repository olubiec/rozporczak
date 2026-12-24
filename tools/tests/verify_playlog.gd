extends Node
## Dziennik rozgrywki. godot --headless --path . res://tools/tests/VerifyPlayLog.tscn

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
	PlayLog.path = "user://test_playlog"
	DirAccess.remove_absolute(PlayLog.path)
	GameState.reset_run()
	GameState.days = 6
	GameState.play_time = 750.0
	GameState.instar = 2
	EventBus.molted.emit(&"belly", 1)
	EventBus.great_drought_resolved.emit({"season": 1, "lost": 0})
	EventBus.player_dehydrated.emit()
	EventBus.night_started.emit(true)
	var lines := FileAccess.get_file_as_string(PlayLog.path).strip_edges().split("\n")
	_assert(lines.size() == 4, "One line per event, appended (%d)" % lines.size())
	var events := Array(lines).map(func(l: String) -> String: return l.split("\t")[6])
	_assert(events == ["stage", "great_drought", "dehydrated", "sleep"], "Stages, droughts, dehydrations and sleeps (%s)" % str(events))
	_assert(Array(lines).all(func(l: String) -> bool: return l.contains("\tmin=12.5\t") and l.contains("\tday=6\t")), "Every line has the minute and the day")
	_assert(int(JSON.parse_string(lines[0].split("\t")[7]).instar) == 2, "Stage line says which instar")
	GameState.reset_run()
	DirAccess.remove_absolute(PlayLog.path)
	print("verify_playlog: %d passed, %d failed" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
