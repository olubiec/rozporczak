extends Node
## Dziennik rozgrywki do user://playlog (PLAN_MVP, etap 0): stadia, susze, odwodnienia, sny z minuta gry
## i doba. Jedna linia na zdarzenie, pola rozdzielone tabulatorami, na koncu dane zdarzenia jako JSON.
## Tylko slucha sygnalow; niczego w grze nie zmienia.

## Testy podmieniaja sciezke.
var path := "user://playlog"


func _ready() -> void:
	EventBus.molted.connect(func(t: StringName, level: int) -> void:
		record("stage", {"instar": GameState.instar, "trait": String(t), "level": level, "eggs": GameState.eggs}))
	EventBus.great_drought_started.connect(func() -> void:
		record("great_drought_started", {"colony": GameState.colony, "pantry": GameState.pantry_total()}))
	EventBus.great_drought_resolved.connect(func(result: Dictionary) -> void: record("great_drought", result))
	EventBus.player_dehydrated.connect(func() -> void: record("dehydrated", {}))
	EventBus.night_started.connect(func(in_shelter: bool) -> void: record("sleep", {"shelter": in_shelter}))
	EventBus.night_resolved.connect(func(report: Dictionary) -> void: record("night", report))
	# dzisiejszy przeskok czasu (do czasu, az sen wysyla night_started)
	EventBus.timelapse_requested.connect(func(exposure: int) -> void: record("timelapse", {"exposure": exposure}))


func record(event: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.READ_WRITE)
	if f == null:
		f = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_warning("PlayLog: nie moge pisac do %s" % path)
		return
	f.seek_end()
	var world := get_tree().current_scene as InfiniteMoss
	f.store_line("\t".join(PackedStringArray([
		Time.get_datetime_string_from_system(),
		"slot=%d" % SaveGame.slot,
		"seed=%d" % (world.world_seed if world != null else 0),
		"min=%.1f" % (GameState.play_time / 60.0),
		"day=%d" % GameState.days,
		"season=%d" % GameState.season,
		event,
		JSON.stringify(data),
	])))
