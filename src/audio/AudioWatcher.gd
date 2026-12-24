class_name AudioWatcher
extends Node
## Dzwieki bez wlasnego sygnalu: plywanie, kapanie, strumyk, slizg, serce, domownicy, wiatr.
## Sprawdza kilka rzeczy kilka razy na sekunde i spi calkiem, gdy zadnego z tych plikow nie ma.

const NAMES: Array[StringName] = [&"swim", &"drip", &"wind", &"resident_hello", &"young_chirp", &"egg_tap"]
const LOOPS: Array[StringName] = [&"water_trickle_loop", &"slide_loop", &"heartbeat_loop"]

var _tick := 0.0
var _wait := {}
var _loops := {}  # nazwa -> AudioStreamPlayer
var _want := {}   # nazwa -> glosnosc 0..1
var _was_home := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	refresh()


func refresh() -> void:
	for p: AudioStreamPlayer in _loops.values():
		p.queue_free()
	_loops.clear()
	_want.clear()
	_wait.clear()
	var any := false
	for n in LOOPS:
		if Sfx.has(n):
			var p := AudioStreamPlayer.new()
			p.bus = Sfx.BUS
			p.stream = Sfx.streams(n)[0]
			p.volume_db = -80.0
			add_child(p)
			_loops[n] = p
			_want[n] = 0.0
			any = true
	for n in NAMES:
		any = any or Sfx.has(n)
	set_process(any)


func _process(delta: float) -> void:
	var F: FeelTuning = Tuning.feel
	for n: StringName in _loops:
		var p: AudioStreamPlayer = _loops[n]
		var now := db_to_linear(p.volume_db)
		var next := move_toward(now, float(_want[n]), delta / F.audio_loop_fade_s)
		if next <= 0.001:
			p.stop()
			p.volume_db = -80.0
		else:
			p.volume_db = linear_to_db(next)
			if not p.playing:
				p.play()
	for n in _wait.keys():
		_wait[n] = float(_wait[n]) - delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = F.audio_watch_s
		_look()


func _look() -> void:
	var F: FeelTuning = Tuning.feel
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p == null:
		for n in _want:
			_want[n] = 0.0
		return
	var wet := p.is_in_water()
	var flow := WaterSim.current_at(p.global_position + Vector2(0, -4)).length()
	_want[&"water_trickle_loop"] = clampf(flow / F.audio_trickle_full_speed, 0.0, 1.0)
	_want[&"slide_loop"] = 1.0 if wet and flow >= F.audio_slide_min_flow and p.velocity.length() >= F.audio_slide_min_speed else 0.0
	_want[&"heartbeat_loop"] = 1.0 if p.hydration <= p.max_hydration * Tuning.extras.last_drop_ratio else 0.0
	if wet and p.velocity.length() > F.audio_swim_min_speed:
		_every(&"swim", F.audio_swim_every_s, F.audio_swim_every_s)
	# po wyjsciu z wody przez chwile kapie
	if not wet and p._wet_sheen > 0.0:
		_every(&"drip", F.audio_drip_min_s, F.audio_drip_max_s)
	if WeatherManager.weather_kind == &"wind" and p.get_current_exposure() > 0 \
			and WeatherManager.current_phase != WeatherManager.WeatherPhase.HUMID:
		_every(&"wind", F.audio_wind_min_s, F.audio_wind_max_s)
	var home := p.global_position.distance_to(GameState.active_shelter_pos) <= F.audio_home_radius
	if home:
		if not _was_home and GameState.awake_residents() > 0:
			Sfx.play(&"resident_hello", Callable(), F.audio_hello_gap_s)
		if GameState.colony > 0:
			_every(&"young_chirp", F.audio_chirp_min_s, F.audio_chirp_max_s)
		if GameState.eggs > 0:
			_every(&"egg_tap", F.audio_egg_min_s, F.audio_egg_max_s)
	_was_home = home


func _every(name_: StringName, low: float, high: float) -> void:
	if float(_wait.get(name_, 0.0)) <= 0.0:
		_wait[name_] = randf_range(low, high)
		Sfx.play(name_)
