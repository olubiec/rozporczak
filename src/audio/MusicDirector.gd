extends Node
## Muzyka (docs/AUDIO_SPEC.md §3, §6): zsynchronizowane warstwy przenikane od granicy taktu, przerwy
## z samym tlem, frazy z przyciszeniem. Bez plikow nic nie tworzy i nie liczy nic w klatce.

const BUS := &"Music"

var root := AudioTable.ROOT
var ambience: AmbienceMixer
var _day: AudioStreamPlayer
var _sync: AudioStreamSynchronized
var _names: Array[StringName] = []   # warstwy, ktore maja plik (kolejnosc w _sync)
var _gain := {}
var _target := {}
var _title: AudioStreamPlayer
var _title_on := false
var _title_gain := 0.0
var _sting: AudioStreamPlayer
var _sting_name: StringName = &""
var _sting_cache := {}
var _duck := 0.0
var _bar := -1
var _bar_ms := 0
var _cycle_bars := 0
var _rest_bars := 0
var _explore_b := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ambience = AmbienceMixer.new()
	add_child(ambience)
	EventBus.timelapse_requested.connect(func(_e): sting(&"sting_night"))
	EventBus.night_resolved.connect(func(_r): sting(&"sting_morning"))
	EventBus.rain_counted.connect(func(_r, hatched: int, _g):
		if hatched > 0:
			sting(&"sting_hatch"))
	EventBus.molted.connect(func(_t, _l): sting(&"sting_molt"))
	EventBus.tun_awakened.connect(func(_i): sting(&"sting_awaken"))
	EventBus.great_drought_resolved.connect(func(_res): sting(&"sting_survived"))
	reload()


## (Prze)ladowuje pliki; testy zmieniaja `root`.
func reload() -> void:
	for p: AudioStreamPlayer in [_day, _title, _sting]:
		if p != null:
			p.queue_free()
	_day = null
	_title = null
	_sting = null
	_sync = null
	_sting_name = &""
	_sting_cache.clear()
	_names.clear()
	_gain.clear()
	_target.clear()
	_duck = 0.0
	_bar = -1
	var found: Array[AudioStream] = []
	for n in AudioTable.STEMS:
		var list := AudioTable.load_streams(root, "music", n)
		if not list.is_empty():
			_names.append(n)
			found.append(AudioTable.looped(list[0]))
	if not found.is_empty():
		_sync = AudioStreamSynchronized.new()
		_sync.stream_count = found.size()
		for i in found.size():
			_sync.set_sync_stream(i, found[i])
			_sync.set_sync_stream_volume(i, -60.0)
			_gain[_names[i]] = 0.0
			_target[_names[i]] = 0.0
		_day = _player(_sync)
	var title := AudioTable.load_streams(root, "music", AudioTable.TITLE)
	if not title.is_empty():
		_title = _player(AudioTable.looped(title[0]))
	for n: StringName in AudioTable.STINGS:
		var list := AudioTable.load_streams(root, "music", n)
		if not list.is_empty():
			_sting_cache[n] = list[0]
	if not _sting_cache.is_empty():
		_sting = _player(null)
	set_process(_day != null or _title != null or _sting != null)
	ambience.reload(root)


func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = BUS
	p.stream = stream
	add_child(p)
	return p


func has_sting(name_: StringName) -> bool:
	return _sting_cache.has(name_)


## Jednorazowa fraza; gdy nie ma pliku, `fallback` (dotychczasowy ton) albo cisza.
func sting(name_: StringName, fallback := Callable()) -> bool:
	if not has_sting(name_):
		if fallback.is_valid():
			fallback.call()
		return false
	if _sting.playing and int(AudioTable.STINGS.get(_sting_name, 0)) > int(AudioTable.STINGS.get(name_, 0)):
		return false
	_sting_name = name_
	_sting.stream = _sting_cache[name_]
	_sting.play()
	return true


## Menu startowe i jego podstrony graja temat tytulowy zamiast warstw.
func set_title(on: bool) -> void:
	_title_on = on


## Sekundy do konca doby (rano + dzien, przesychanie, susza).
func day_seconds_left() -> float:
	var left := maxf(0.0, WeatherManager.get_phase_duration() - WeatherManager.phase_timer)
	var T: WorldTuning = Tuning.world
	match WeatherManager.current_phase:
		WeatherManager.WeatherPhase.HUMID:
			left += T.phase_drying_s + T.phase_drought_s
		WeatherManager.WeatherPhase.DRYING_WARNING:
			left += T.phase_drought_s
	return left


func bar_seconds() -> float:
	return float(Tuning.feel.music_bar_samples) / float(Tuning.feel.music_sample_rate)


## Glosnosc docelowa warstwy 0/1 (testy).
func target_of(stem: StringName) -> float:
	return float(_target.get(stem, 0.0))


func _process(delta: float) -> void:
	var F: FeelTuning = Tuning.feel
	var ducked := _sting != null and _sting.playing
	_duck = move_toward(_duck, F.music_duck_db if ducked else 0.0, absf(F.music_duck_db) * delta / F.music_duck_fade_s)
	if _sting != null:
		_sting.volume_db = F.music_sting_db
	if _title != null:
		var was := _title_gain
		_title_gain = move_toward(_title_gain, 1.0 if _title_on else 0.0, delta / bar_seconds())
		if _title_gain > 0.0:
			if was <= 0.0 or not _title.playing:
				_title.play()
			_title.volume_db = F.music_db + _duck + linear_to_db(_title_gain)
		elif _title.playing:
			_title.stop()
	if _day != null:
		_run_day(delta)


func _run_day(delta: float) -> void:
	var F: FeelTuning = Tuning.feel
	var in_world := get_tree().get_first_node_in_group(&"player") != null
	if not in_world or _title_on:
		# zejscie pod tytul od razu; po powrocie utwor zaczyna sie od poczatku
		for n in _target:
			_target[n] = 0.0
		_bar = -1
	else:
		if _bar < 0:
			_bar = 0
			_bar_ms = Time.get_ticks_msec()
			_cycle_bars = 0
			_rest_bars = 0
			_day.play()
			_decide()
		var bar := int((Time.get_ticks_msec() - _bar_ms) / (bar_seconds() * 1000.0))
		while _bar < bar:
			_bar += 1
			_next_bar()
	var step := delta / (bar_seconds() * F.music_fade_bars)
	var sounding := false
	for i in _names.size():
		var n := _names[i]
		_gain[n] = move_toward(float(_gain[n]), float(_target[n]), step)
		sounding = sounding or float(_gain[n]) > 0.0 or float(_target[n]) > 0.0
		_sync.set_sync_stream_volume(i, linear_to_db(maxf(0.001, float(_gain[n]))))
	_day.volume_db = F.music_db + _duck
	if not sounding and _day.playing:
		_day.stop()


func _next_bar() -> void:
	var F: FeelTuning = Tuning.feel
	if _rest_bars > 0:
		_rest_bars -= 1
		if _rest_bars == 0:
			_cycle_bars = 0
			_explore_b = not _explore_b
			_day.play()
	else:
		_cycle_bars += 1
		if _cycle_bars >= F.music_cycle_bars:
			_rest_bars = randi_range(F.music_rest_bars_min, F.music_rest_bars_max)
	_decide()


## Ktore warstwy maja grac od tego taktu.
func _decide() -> void:
	for n in _target:
		_target[n] = 0.0
	var p := get_tree().get_first_node_in_group(&"player") as Node2D
	if _rest_bars > 0 or p == null:
		return
	if not _day.playing:
		_day.play()
	if WeatherManager.great_drought_active:
		_want(&"mus_drought") # d-moll nie laczy sie z dzienna D-dur
		return
	_want(&"mus_base")
	if p.global_position.distance_to(GameState.active_shelter_pos) <= Tuning.feel.music_home_radius:
		_want(&"mus_home")
	else:
		var a: StringName = &"mus_explore_b" if _explore_b else &"mus_explore_a"
		var b: StringName = &"mus_explore_a" if _explore_b else &"mus_explore_b"
		_want(a if _target.has(a) else b)
	if day_seconds_left() <= Tuning.feel.music_dusk_s:
		_want(&"mus_dusk")


func _want(stem: StringName) -> void:
	if _target.has(stem):
		_target[stem] = 1.0
