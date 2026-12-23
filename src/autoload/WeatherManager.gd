extends Node

enum WeatherPhase {
	HUMID = 0,
	DRYING_WARNING = 1,
	DROUGHT = 2,
}

var current_phase: WeatherPhase = WeatherPhase.HUMID
var phase_timer: float = 0.0
var auto_cycle: bool = true
var is_timelapse_active: bool = false
## Ostatnia susza sezonu: dluzsza, ostrzejsza, a po niej kolonia je ze spizarni.
var great_drought_active: bool = false

var _timelapse_remaining: float = 0.0
var _timelapse_exposure: int = 0
var _force_blow_away: int = -1 # -1 random, 0 false, 1 true


func _process(delta: float) -> void:
	if is_timelapse_active:
		_timelapse_remaining -= delta
		if _timelapse_remaining <= 0.0:
			_finish_timelapse()
		return

	if not auto_cycle:
		return

	phase_timer += delta
	var limit := get_phase_duration()
	if phase_timer >= limit:
		phase_timer = 0.0
		cycle_phase()


func set_phase(phase: WeatherPhase) -> void:
	if current_phase == phase:
		return
	current_phase = phase
	phase_timer = 0.0
	EventBus.weather_phase_changed.emit(int(current_phase))


func get_phase_duration() -> float:
	var T: WorldTuning = Tuning.world
	match current_phase:
		WeatherPhase.HUMID:
			return T.phase_morning_s + T.phase_day_s
		WeatherPhase.DRYING_WARNING:
			return T.phase_drying_s
	return T.great_drought_s if great_drought_active else T.phase_drought_s


func get_phase_progress() -> float:
	return clampf(phase_timer / maxf(0.01, get_phase_duration()), 0.0, 1.0)


func cycle_phase() -> void:
	var next_phase: int = (int(current_phase) + 1) % 3
	if current_phase == WeatherPhase.DROUGHT:
		set_phase(WeatherPhase.HUMID)
		_complete_rain()
		return
	if next_phase == WeatherPhase.DROUGHT and GameState.is_great_drought_next():
		great_drought_active = true
		set_phase(WeatherPhase.DROUGHT)
		EventBus.great_drought_started.emit()
		return
	set_phase(next_phase as WeatherPhase)


## Deszcz po suszy: wzrost upraw, wykluwanie jaj, licznik sezonu.
func _complete_rain() -> void:
	if great_drought_active:
		great_drought_active = false
		GameState.resolve_great_drought()
	GameState.on_rain()
	EventBus.grow_cycle_completed.emit()
	# pamiec wilgoci starzeje sie dopiero po policzeniu wzrostu (M5-E2)
	WaterSim.end_day()
	if not GameState.seedling.is_empty():
		GameState.seedling.clear()
		EventBus.float_text.emit(GameState.active_shelter_pos + Vector2(0, -20), "Your seedling dried out", Color("FF9A6A"))


func get_drying_multiplier() -> float:
	var T: WorldTuning = Tuning.world
	var m := 1.0
	match current_phase:
		WeatherPhase.DRYING_WARNING:
			m = T.drying_drain_mult
		WeatherPhase.DROUGHT:
			m = T.great_drought_drain_mult if great_drought_active else T.drought_drain_mult
	return m * GameState.season_drying_multiplier()


func get_phase_label() -> String:
	match current_phase:
		WeatherPhase.HUMID:
			return "HUMID"
		WeatherPhase.DRYING_WARNING:
			return "DRYING"
		WeatherPhase.DROUGHT:
			return "GREAT DROUGHT" if great_drought_active else "DROUGHT"
	return "HUMID"


func start_timelapse(exposure_level: int, duration_sec: float = 3.5, force_blow_away: int = -1) -> void:
	if is_timelapse_active:
		return
	is_timelapse_active = true
	_timelapse_exposure = exposure_level
	_timelapse_remaining = maxf(0.05, duration_sec)
	_force_blow_away = force_blow_away
	EventBus.timelapse_requested.emit(exposure_level)


func get_blow_away_chance(exposure_level: int) -> float:
	match exposure_level:
		0:
			return 0.0
		1:
			return 0.35
		_:
			return 0.85


func _finish_timelapse() -> void:
	is_timelapse_active = false
	var was_blown_away := false
	if _force_blow_away == 1:
		was_blown_away = true
	elif _force_blow_away == 0:
		was_blown_away = false
	else:
		was_blown_away = randf() < get_blow_away_chance(_timelapse_exposure)

	var drop_pos := Vector2.ZERO
	if was_blown_away:
		drop_pos = _pick_farthest_drop_point()

	phase_timer = 0.0
	set_phase(WeatherPhase.HUMID)
	_complete_rain()
	EventBus.timelapse_finished.emit(was_blown_away, drop_pos)


func _pick_farthest_drop_point() -> Vector2:
	var points := get_tree().get_nodes_in_group("wind_drop_points")
	if points.is_empty():
		return GameState.active_shelter_pos
	var best_pos: Vector2 = (points[0] as Node2D).global_position
	var best_dist: float = -1.0
	for p in points:
		if p is Node2D:
			var pos: Vector2 = (p as Node2D).global_position
			var d := pos.distance_squared_to(GameState.active_shelter_pos)
			if d > best_dist:
				best_dist = d
				best_pos = pos
	return best_pos
