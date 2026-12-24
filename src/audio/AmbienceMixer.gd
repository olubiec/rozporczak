class_name AmbienceMixer
extends Node
## Petle tla amb_* z przenikaniem (docs/AUDIO_SPEC.md §4). Gdy dla biezacej sytuacji nie ma pliku,
## graja dalej dwa dotychczasowe wav z MossCrossSection (patrz covers()).

const BUS := &"Ambience"

var _players := {}  # nazwa -> AudioStreamPlayer
var _gain := {}
var _wanted: StringName = &""
var _tick := 0.0
var _duck := 0.0
var _wet := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func reload(root: String) -> void:
	for p: AudioStreamPlayer in _players.values():
		p.queue_free()
	_players.clear()
	_gain.clear()
	_wanted = &""
	_tick = 0.0
	for n in AudioTable.AMBIENCE:
		var list := AudioTable.load_streams(root, "ambience", n)
		if list.is_empty():
			continue
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		p.stream = AudioTable.looped(list[0])
		add_child(p)
		_players[n] = p
		_gain[n] = 0.0
	set_process(not _players.is_empty())


## Czy biezaca sytuacja ma wlasny plik (wtedy stare wav milkna).
func covers() -> bool:
	return _players.has(_wanted)


func wanted() -> StringName:
	return _wanted


func _process(delta: float) -> void:
	var F: FeelTuning = Tuning.feel
	_tick -= delta
	if _tick <= 0.0:
		_tick = F.audio_watch_s
		_look()
	_duck = move_toward(_duck, F.amb_duck_db if _wet else 0.0, absf(F.amb_duck_db) * delta / F.music_duck_fade_s)
	for n: StringName in _players:
		var p: AudioStreamPlayer = _players[n]
		_gain[n] = move_toward(float(_gain[n]), 1.0 if n == _wanted else 0.0, delta / F.amb_fade_s)
		if float(_gain[n]) <= 0.0:
			if p.playing:
				p.stop()
			continue
		p.volume_db = F.amb_db + _duck + linear_to_db(float(_gain[n]))
		if not p.playing:
			p.play()


func _look() -> void:
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p == null:
		_wanted = &""
		return
	_wet = p.is_in_water() or FeelDirector.is_breaching()
	if p.global_position.distance_to(GameState.active_shelter_pos) <= Tuning.feel.audio_burrow_radius:
		_wanted = &"amb_burrow"
	elif WeatherManager.great_drought_active:
		_wanted = &"amb_drought"
	elif WaterSim.is_raining():
		_wanted = &"amb_rain"
	elif WeatherManager.is_timelapse_active or MusicDirector.day_seconds_left() <= Tuning.feel.music_dusk_s:
		_wanted = &"amb_moss_night"
	else:
		_wanted = &"amb_moss_day"
