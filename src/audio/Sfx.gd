extends Node
## Jedno miejsce, przez ktore gra kazdy efekt (docs/AUDIO_SPEC.md §5). Jest plik o danej nazwie:
## losowy wariant, odstrojony o kilka procent, najwyzej kilka kopii naraz. Nie ma pliku: `fallback`,
## czyli dotychczasowa synteza albo wav; bez fallbacku cisza.

const BUS := &"Effects"

var root := AudioTable.ROOT
var _cache := {}
var _last := {}
var _pool: Array[AudioStreamPlayer] = []
var _watcher: AudioWatcher


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in Tuning.feel.audio_sfx_voices:
		var p := AudioStreamPlayer.new()
		p.bus = BUS
		add_child(p)
		_pool.append(p)
	_watcher = AudioWatcher.new()
	add_child(_watcher)
	get_viewport().gui_focus_changed.connect(func(_c: Control) -> void: play(&"ui_move", Callable(), Tuning.feel.audio_ui_gap_s))
	get_tree().node_added.connect(_on_node_added)
	EventBus.belly_full_bumped.connect(func() -> void: play(&"belly_full", Callable(), Tuning.feel.audio_refuse_gap_s))
	EventBus.belly_lost.connect(func(_n): play(&"lump_spill"))
	EventBus.player_dehydrated.connect(func() -> void: play(&"dehydrate"))
	EventBus.player_state_changed.connect(_on_state_changed)
	EventBus.weather_phase_changed.connect(_on_phase)
	EventBus.weather_revealed.connect(_on_weather)
	EventBus.rain_counted.connect(func(_r, hatched: int, _g):
		if hatched > 0:
			play(&"egg_hatch"))
	EventBus.great_drought_resolved.connect(func(_res):
		play(&"drought_end")
		play(&"year_result"))


## Zapomina o zaladowanych plikach (testy zmieniaja `root`).
func reload() -> void:
	_cache.clear()
	_last.clear()
	_watcher.refresh()


func streams(name_: StringName) -> Array:
	if not _cache.has(name_):
		var list := AudioTable.load_streams(root, "sfx", name_)
		if String(name_).ends_with("_loop"):
			for s in list:
				AudioTable.looped(s)
		_cache[name_] = list
	return _cache[name_]


func has(name_: StringName) -> bool:
	return not streams(name_).is_empty()


## gap i db_offset dotycza tylko plikow; fallback pilnuje sie sam, wiec bez plikow nic sie nie zmienia.
## Zwraca true, gdy cos zagralo (fallback bez wyniku tez sie liczy).
func play(name_: StringName, fallback := Callable(), gap: float = 0.0, db_offset: float = 0.0) -> bool:
	Coop.lan.mirror(&"sfx", [name_])
	var list := streams(name_)
	if list.is_empty():
		if not fallback.is_valid():
			return false
		var r: Variant = fallback.call()
		return r if r is bool else true
	var now := Time.get_ticks_msec()
	if now - int(_last.get(name_, -100000)) < int(gap * 1000.0):
		return false
	var free: AudioStreamPlayer = null
	var copies := 0
	for p in _pool:
		if not p.playing:
			if free == null:
				free = p
		elif p.get_meta(&"sfx", &"") == name_:
			copies += 1
	if free == null or copies >= Tuning.feel.audio_max_copies:
		return false
	_last[name_] = now
	var j: float = Tuning.feel.audio_pitch_jitter
	free.stream = list[randi() % list.size()]
	free.pitch_scale = randf_range(1.0 - j, 1.0 + j)
	free.volume_db = Tuning.feel.audio_sfx_db + db_offset
	free.set_meta(&"sfx", name_)
	free.play()
	return true


## Ile kopii danego dzwieku z pliku gra teraz (testy).
func playing(name_: StringName) -> int:
	var n := 0
	for p in _pool:
		n += int(p.playing and p.get_meta(&"sfx", &"") == name_)
	return n


## Wstrzymuje dzwiek o tej nazwie na chwile (np. "tok" przycisku, ktory sam gra "cofniecie").
func mute_for(name_: StringName, gap: float) -> void:
	_last[name_] = Time.get_ticks_msec() + int((gap - Tuning.feel.audio_ui_gap_s) * 1000.0)


## Krok: wola go Player.on_footstep, gdy lapa staje na podlozu.
func footstep(p: Player) -> void:
	var old := func() -> void:
		if p.crawl_sfx.stream != null:
			p.crawl_sfx.pitch_scale = randf_range(0.92, 1.08)
			p.crawl_sfx.play()
	if p.is_on_floor() and p.is_on_tamped_path():
		play(&"step_path", FeelDirector.play.bind(&"rustle", -22.0)) # ubita sciezka szelesci inaczej
	elif p.is_on_floor():
		play(_step_name(p), old)
	elif p.is_wall_climbing:
		play(&"climb", old)


func _step_name(p: Player) -> StringName:
	var w := get_tree().get_first_node_in_group(&"terrain_world")
	if w == null or not w.has_method(&"material_at"):
		return &"step_soft"
	match int(w.material_at(p.global_position + Vector2(0, 3))):
		WorldGen.MAT_FELT:
			return &"step_felt"
		WorldGen.MAT_QUARTZ:
			return &"step_quartz"
		WorldGen.MAT_MOSS, WorldGen.MAT_THICKET:
			return &"step_moss"
	return &"step_soft"


func _on_node_added(n: Node) -> void:
	# przelaczniki maja wlasne dzwieki (ui_toggle_*)
	if n is BaseButton and not (n is CheckButton or n is CheckBox):
		(n as BaseButton).pressed.connect(func() -> void: play(&"ui_click", Callable(), Tuning.feel.audio_ui_gap_s))


var _state: StringName = &""

func _on_state_changed(state: StringName) -> void:
	if (_state == &"Tun" or _state == &"Timelapse") and (state == &"Crawl" or state == &"Swim"):
		play(&"wake", Callable(), 0.5)
	_state = state


func _on_phase(phase: int) -> void:
	if phase == WeatherManager.WeatherPhase.DRYING_WARNING:
		play(&"drying_warn")


func _on_weather(_day: int, kind: StringName) -> void:
	if kind == &"dew":
		play(&"morning_dew")
	elif kind == &"wind":
		play(&"wind")
