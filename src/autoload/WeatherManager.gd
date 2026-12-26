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
## Pogoda dnia (SPEC §8): losowana z seeda swiata i numeru doby, wiec wczytanie nic nie przelosowuje.
var weather_seed: int = 0
var weather_kind: StringName = &"rain"

## Po Wielkiej Suszy rano pada ulewa niezaleznie od losu pogody.
var _downpour := false
## Gosc w sieci: pogode i noc prowadzi gospodarz, tu tylko ja pokazujemy.
var remote := false
var _heard_day := -1

var _timelapse_remaining: float = 0.0
var _timelapse_exposure: int = 0
var _force_blow_away: int = -1 # -1 random, 0 false, 1 true


func _process(delta: float) -> void:
	if remote:
		phase_timer += delta
		_timelapse_remaining = maxf(0.0, _timelapse_remaining - delta)
		return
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
	_sync_evaporation()
	EventBus.weather_phase_changed.emit(int(current_phase))


## Pogoda doby o numerze `day` (0 = pierwsza). Pierwsza to deszcz, druga rosa, potem z losu,
## ale nigdy wiecej niz max_days_without_rain dob bez deszczu z rzedu.
func weather_for(day: int) -> StringName:
	var T: WorldTuning = Tuning.world
	var dry := 0
	var kind: StringName = &"rain"
	for d in day + 1:
		if T.forced_weather.has(d + 1):
			kind = T.forced_weather[d + 1]
		else:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([weather_seed, d])
			var total := 0
			for k in T.weather_weights:
				total += int(T.weather_weights[k])
			var roll := rng.randi_range(1, total)
			for k in T.weather_weights:
				roll -= int(T.weather_weights[k])
				if roll <= 0:
					kind = k
					break
			if dry >= T.max_days_without_rain:
				kind = &"rain"
		dry = 0 if kind == &"rain" else dry + 1
	return kind


## Ranek: ogloszenie pogody i (gdy to nowy ranek, a nie wczytanie) woda z nieba.
## W Wielka Susze nie pada wcale; dzien wczesniej idzie ostrzezenie.
func begin_day(pour: bool = true) -> void:
	var T: WorldTuning = Tuning.world
	great_drought_active = GameState.is_great_drought_next()
	weather_kind = &"rain" if _downpour else weather_for(GameState.days)
	if great_drought_active:
		weather_kind = &"drought"
	_sync_evaporation()
	if pour and not great_drought_active and WaterSim.is_attached():
		var volume := T.day_rain_volume
		if _downpour:
			volume = T.rain_volume
		elif weather_kind == &"dew":
			volume *= T.dew_volume
		elif weather_kind == &"wind":
			volume *= T.wind_volume
		WaterSim.add_rain(volume, T.rain_duration_s)
	_downpour = false
	_heard_day = GameState.days
	EventBus.weather_revealed.emit(GameState.days, weather_kind)
	if not pour:
		return
	if GameState.drought_day() == 1:
		GameState.drought_beds = GameState.living_beds()
		EventBus.great_drought_started.emit()
	elif GameState.rains_left() == 1:
		_say("Great Drought tomorrow!", Color("FF9A6A"))


func _sync_evaporation() -> void:
	WaterSim.evaporation_mult = _evaporation_for(current_phase)


## Mnoznik parowania w danej fazie biezacej doby. W Wielka Susze paruje caly dzien.
func _evaporation_for(phase: WeatherPhase) -> float:
	var T: WorldTuning = Tuning.world
	var mult := 0.0
	if phase != WeatherPhase.HUMID:
		mult = T.day_evap_mult
		if weather_kind == &"wind":
			mult *= T.wind_evap_mult
	if great_drought_active:
		var gd := T.great_drought_evap[mini(GameState.season - 1, T.great_drought_evap.size() - 1)]
		mult = gd if phase == WeatherPhase.HUMID else mult * gd
	return mult


## Sen przewija reszte doby: woda musi przez ten czas wyparowac tak samo, jak gdyby gracz czekal
## (M9-E6). Kilkadziesiat krokow z podniesionym mnoznikiem zamiast tysiecy zwyklych.
func _evaporate_skipped() -> void:
	if not WaterSim.is_attached():
		return
	var owed := 0.0  # sekundy * mnoznik
	var skipped := 0.0
	for phase in range(int(current_phase), 3):
		var left := _phase_duration_of(phase as WeatherPhase)
		if phase == int(current_phase):
			left = maxf(0.0, left - phase_timer)
		skipped += left
		owed += left * _evaporation_for(phase as WeatherPhase)
	# woda daleko od gracza nie jest krokowana: dostaje ten sam czas przy rozliczeniu nocy
	WaterSim.skip_clock(skipped, owed)
	if owed <= 0.0:
		return
	var steps := 40
	WaterSim.evaporation_mult = owed * float(Tuning.feel.water_hz) / float(steps)
	for _i in steps:
		WaterSim.step_all()
	_sync_evaporation()


func get_phase_duration() -> float:
	return _phase_duration_of(current_phase)


func _phase_duration_of(phase: WeatherPhase) -> float:
	var T: WorldTuning = Tuning.world
	match phase:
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
	if next_phase == WeatherPhase.DROUGHT and GameState.is_great_drought_next() and not great_drought_active:
		great_drought_active = true
		GameState.drought_beds = GameState.living_beds()
		set_phase(WeatherPhase.DROUGHT)
		EventBus.great_drought_started.emit()
		return
	set_phase(next_phase as WeatherPhase)


## Koniec doby (przespanej albo przezytej): noc (koszt, wzrost, domownicy), woda, ewentualny
## koniec Wielkiej Suszy, a potem pogoda nastepnego ranka.
func _complete_rain() -> void:
	var everyone := Coop.players()
	var sheltered := not everyone.is_empty() and everyone.all(func(p: Player) -> bool: return is_in_shelter(p.global_position))
	EventBus.night_started.emit(sheltered)
	var report := GameState.on_rain()
	report["in_shelter"] = sheltered
	# pamiec wilgoci starzeje sie dopiero po policzeniu wzrostu (M5-E2)
	WaterSim.end_day()
	var hungry: bool = report.hungry
	if GameState.is_great_drought_over():
		great_drought_active = false
		var result := GameState.resolve_great_drought()
		report["drought"] = result
		hungry = hungry or not bool(result.player_fed)
		_downpour = true
	if hungry:
		_wake_hungry(everyone)
		report["hungry"] = true
	for carried in GameState.seedlings:
		if carried.is_empty():
			continue
		carried.clear()
		_say("Your seedling dried out", Color("FF9A6A"))
	begin_day()
	EventBus.night_resolved.emit(report)


## Pusta spizarnia: pobudka z czescia wilgoci. Nic nie ginie.
func _wake_hungry(everyone: Array[Player]) -> void:
	if everyone.is_empty():
		return
	GameState.hunger_left = Tuning.economy.hunger_s
	for p in everyone:
		p.hydration = minf(p.hydration, p.max_hydration * Tuning.economy.hungry_wake_hydration)
		p.tell(&"hydration_changed", [p.hydration, p.max_hydration])
	_say("Empty pantry - you wake parched", Color("FF9A6A"))


func _say(text: String, color: Color) -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	var at := p.global_position if p != null else GameState.active_shelter_pos
	EventBus.float_text.emit(at + Vector2(0, -20), text, color)


# ---------------------------------------------------------------- sen

func is_in_shelter(pos: Vector2) -> bool:
	for s in GameState.discovered_shelters:
		if s.distance_to(pos) <= Tuning.economy.sleep_radius:
			return true
	return false


## Dlaczego nie mozna teraz spac w `pos`: &"" (mozna), &"light" (jeszcze jasno), &"no_shelter".
func sleep_block_reason(pos: Vector2) -> StringName:
	if not is_in_shelter(pos):
		return &"no_shelter"
	if current_phase == WeatherPhase.HUMID:
		return &"light"
	return &""


func get_drying_multiplier() -> float:
	var T: WorldTuning = Tuning.world
	var m := 1.0
	match current_phase:
		WeatherPhase.DRYING_WARNING:
			m = T.drying_drain_mult
		WeatherPhase.DROUGHT:
			m = T.great_drought_drain_mult if great_drought_active else T.drought_drain_mult
	return m * GameState.season_drying_multiplier() * Tuning.economy.difficulty_drying[GameState.difficulty()]


func get_phase_label() -> String:
	match current_phase:
		WeatherPhase.HUMID:
			return "DRY DAY" if great_drought_active else "HUMID"
		WeatherPhase.DRYING_WARNING:
			return "DUSK" if great_drought_active else "DRYING"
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

	_evaporate_skipped()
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


# ---------------------------------------------------------------- gosc w sieci

## Pogoda od gospodarza (kilka razy na sekunde).
func follow(w: Dictionary) -> void:
	great_drought_active = bool(w.gd)
	var kind: StringName = w.kind
	set_phase(int(w.phase) as WeatherPhase)
	phase_timer = float(w.t)
	WaterSim.follow_rain(float(w.rain), float(w.rate))
	if kind != weather_kind or int(w.days) != _heard_day:
		weather_kind = kind
		_heard_day = int(w.days)
		EventBus.weather_revealed.emit(_heard_day, kind)
	_sync_evaporation()


func end_remote_night(report: Dictionary) -> void:
	is_timelapse_active = false
	WaterSim.end_day()
	if bool(report.get("hungry", false)):
		_wake_hungry([Coop.me()] as Array[Player])
	EventBus.night_resolved.emit(report)
	EventBus.timelapse_finished.emit(false, Vector2.ZERO)
