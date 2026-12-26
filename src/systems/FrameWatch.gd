class_name FrameWatch
extends CanvasLayer
## Pilnuje plynnosci. F3 pokazuje licznik klatek i to, co je zabiera. Gdy ustawienie grafiki jest na
## "Auto", a srednia spada ponizej progu, po kolei wylacza to, co najdrozsze dla karty graficznej:
##   1: poswiata i smugi swiatla, 2: plynna kamera i barwienie w rozdzielczosci okna.
## Podsumowanie trafia do dziennika (user://playlog), wiec po grze widac, na czym zacielo.

const MAX_LEVEL := 2

var _world: InfiniteMoss
var _label: Label
var _sum := 0.0
var _n := 0
var _worst := 0.0
var _slow := 0
var _skip := 0.0
var _last := 0
var _rows: Array[float] = []
var _log_sum := 0.0
var _log_n := 0
var _log_worst := 0.0
var _log_slow := 0


func _init(w: InfiniteMoss = null) -> void:
	_world = w
	name = "FrameWatch"
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(4, 72)
	_label.add_theme_font_override("font", load("res://assets/fonts/pixel_8px.fnt"))
	_label.add_theme_font_size_override("font_size", 8)
	_label.add_theme_constant_override("line_spacing", 0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.02, 0.02, 0.03, 0.75)
	bg.set_content_margin_all(2)
	_label.add_theme_stylebox_override("normal", bg)
	_label.visible = false
	add_child(_label)
	_skip = Tuning.world.frame_watch_warmup_s
	Settings.graphics_changed.connect(func() -> void:
		apply()
		_world.refresh_view())
	apply()


func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F3:
		_label.visible = not _label.visible
		# pomiar karty sam kosztuje, wiec tylko przy wlaczonym liczniku
		RenderingServer.viewport_set_measure_render_time(get_window().get_viewport_rid(), _label.visible)


## Wlacza i wylacza ozdoby wedlug Settings.light_level().
func apply() -> void:
	if _world == null:
		return
	var level := Settings.light_level()
	var env := _world.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env != null and env.environment != null:
		env.environment.glow_enabled = level < 1
	if _world.light_shafts != null:
		_world.light_shafts.visible = level < 1
	_skip = maxf(_skip, 2.0)


func _process(_delta: float) -> void:
	# prawdziwy czas klatki: delta silnika jest wygladzona i przycieta
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0 if _last > 0 else 0.0
	_last = now
	# bez okna i w oknie na drugim planie pomiar nic nie znaczy
	if ms <= 0.0 or DisplayServer.get_name() == "headless" or not get_window().has_focus():
		return
	if _skip > 0.0:
		_skip -= ms / 1000.0
		return
	take(ms)


## Jedna klatka `ms`. Osobno, zeby test nie musial naprawde zwalniac gry.
func take(ms: float) -> void:
	var T: WorldTuning = Tuning.world
	_sum += ms
	_n += 1
	_worst = maxf(_worst, ms)
	_slow += int(ms > T.frame_slow_ms)
	if _sum < T.frame_watch_window_s * 1000.0:
		return
	var avg := _sum / _n
	_log_sum += _sum
	_log_n += _n
	_log_worst = maxf(_log_worst, _worst)
	_log_slow += _slow
	if _label.visible:
		_label.text = _report(avg)
	if not get_tree().paused:
		_judge(avg)
	_sum = 0.0
	_n = 0
	_worst = 0.0
	_slow = 0
	if _log_sum >= T.frame_log_every_s * 1000.0:
		_write_log()


func _judge(avg: float) -> void:
	var T: WorldTuning = Tuning.world
	_rows.append(avg)
	if _rows.size() < T.frame_watch_windows:
		return
	var bad := _rows.all(func(a: float) -> bool: return a > 1000.0 / T.frame_min_fps)
	_rows.pop_front()
	if not bad or Settings.graphics != Settings.Graphics.AUTO or Settings.auto_level >= MAX_LEVEL:
		return
	_rows.clear()
	Settings.set_auto_level(Settings.auto_level + 1)
	get_tree().call_group(&"hud", &"toast", "Slow frames: graphics made lighter (Options, Display)", Color("9fe6ee"), 4.0)


func _report(avg: float) -> String:
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(get_window().get_viewport_rid())
	return "\n".join(PackedStringArray([
		"%d fps   avg %.1f  worst %.1f ms" % [roundi(1000.0 / avg), avg, _worst],
		"script %.1f  physics %.1f  gpu %.1f ms" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, gpu],
		"draws %d  nodes %d  window %dx%d" % [Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT), get_window().size.x, get_window().size.y],
		"light level %d  %s" % [Settings.light_level(), RenderingServer.get_video_adapter_name().left(34)]]))


func _write_log() -> void:
	var log_node := get_node_or_null("/root/PlayLog")
	if log_node != null and _log_n > 0:
		log_node.call(&"record", "frames", {"avg_ms": snappedf(_log_sum / _log_n, 0.1), "worst_ms": snappedf(_log_worst, 0.1),
			"slow": _log_slow, "of": _log_n, "level": Settings.light_level(), "gpu": RenderingServer.get_video_adapter_name(),
			"window": [get_window().size.x, get_window().size.y]})
	_log_sum = 0.0
	_log_n = 0
	_log_worst = 0.0
	_log_slow = 0


func _exit_tree() -> void:
	if _log_sum > 5000.0:
		_write_log()
