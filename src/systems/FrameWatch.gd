class_name FrameWatch
extends CanvasLayer
## Pilnuje plynnosci. F3 pokazuje licznik klatek i to, co je zabiera. Gdy ustawienie grafiki jest na
## "Auto", a srednia spada ponizej progu, wylacza poswiate i smugi swiatla.
## Plynnej kamery nie rusza nigdy: bez niej obraz skacze po calych pikselach.
## Gdy klatki zjada sama gra (procesor), grafiki nie obniza, bo to nic nie da.
## Podsumowanie trafia do dziennika (user://playlog), wiec po grze widac, na czym zacielo.

const MAX_LEVEL := 1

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
var _log_own := 0.0
## Czas naszych skryptow w klatce, mierzony od pierwszego do ostatniego wezla.
var _script_at := 0
var _phys_at := 0
var _script_us := 0
var _phys_us := 0
var _steps := 0

class Edge:
	extends Node
	var on_frame: Callable
	var on_step: Callable

	func _process(_d: float) -> void:
		on_frame.call()

	func _physics_process(_d: float) -> void:
		on_step.call()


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
	_edge(-100000, func() -> void: _script_at = Time.get_ticks_usec(), func() -> void: _phys_at = Time.get_ticks_usec())
	_edge(100000, func() -> void: _script_us += Time.get_ticks_usec() - _script_at, func() -> void:
		_phys_us += Time.get_ticks_usec() - _phys_at
		_steps += 1)
	Settings.graphics_changed.connect(func() -> void:
		apply()
		_world.refresh_view())
	apply()


func _edge(priority: int, frame: Callable, step: Callable) -> void:
	var e := Edge.new()
	e.on_frame = frame
	e.on_step = step
	e.process_priority = priority
	e.process_physics_priority = priority
	add_child(e)


func _input(e: InputEvent) -> void:
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and k.keycode == KEY_F3:
		toggle()


func toggle() -> void:
	_label.visible = not _label.visible
	# pomiar karty sam kosztuje, wiec tylko przy wlaczonym liczniku
	for port in _ports():
		RenderingServer.viewport_set_measure_render_time(port, _label.visible)
	_label.text = "..."


## Okno i male obrazki, z ktorych SmoothView sklada kadr.
func _ports() -> Array[RID]:
	var out: Array[RID] = [get_window().get_viewport_rid()]
	if _world != null and _world.view != null:
		for v in _world.view.views:
			for p: SubViewport in v.ports:
				out.append(p.get_viewport_rid())
	return out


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
		_clear()
		return
	if _skip > 0.0:
		_skip -= ms / 1000.0
		_clear()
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
	_log_own = own_ms()
	_log_n += _n
	_log_worst = maxf(_log_worst, _worst)
	_log_slow += _slow
	if _label.visible:
		_label.text = _report(avg)
	if not get_tree().paused:
		_judge(avg)
	_clear()
	if _log_sum >= T.frame_log_every_s * 1000.0:
		_write_log()


func _clear() -> void:
	_sum = 0.0
	_n = 0
	_worst = 0.0
	_slow = 0
	_script_us = 0
	_phys_us = 0
	_steps = 0


## Ile ms na klatke zjada sama gra (skrypty i fizyka).
func own_ms() -> float:
	return (_script_us + _phys_us) / 1000.0 / maxi(1, _n)


func _judge(avg: float) -> void:
	var T: WorldTuning = Tuning.world
	if own_ms() > avg * 0.5:
		_rows.clear()
		return
	_rows.append(avg)
	if _rows.size() < T.frame_watch_windows:
		return
	var bad := _rows.all(func(a: float) -> bool: return a > 1000.0 / T.frame_min_fps)
	_rows.pop_front()
	if not bad or Settings.graphics != Settings.Graphics.AUTO or Settings.auto_level >= MAX_LEVEL:
		return
	_rows.clear()
	Settings.set_auto_level(Settings.auto_level + 1)
	get_tree().call_group(&"hud", &"toast", Loc.t("Slow frames: graphics made lighter"), Color("9fe6ee"), 4.0)


func _report(avg: float) -> String:
	var gpu := 0.0
	var draw := RenderingServer.get_frame_setup_time_cpu()
	for port in _ports():
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(port)
		draw += RenderingServer.viewport_get_measured_render_time_cpu(port)
	var n := maxi(1, _n)
	return "\n".join(PackedStringArray([
		Loc.t("%d FPS   frame %.1f ms, longest %.1f") % [roundi(1000.0 / avg), avg, _worst],
		Loc.t("game %.1f  physics %.1f (x%.1f)") % [_script_us / 1000.0 / n, _phys_us / 1000.0 / n, float(_steps) / n],
		Loc.t("drawing %.1f  card %.1f  window %dx%d") % [draw, gpu, get_window().size.x, get_window().size.y],
		RenderingServer.get_video_adapter_name().left(44),
		Loc.t(verdict(avg, own_ms(), draw, gpu, RenderingServer.get_video_adapter_name()))]))


## Jedno zdanie: co zabiera klatke.
static func verdict(avg: float, own: float, draw: float, gpu: float, adapter: String) -> String:
	if avg <= 1000.0 / Tuning.world.frame_min_fps:
		return "Smooth enough"
	var a := adapter.to_lower()
	for soft: String in ["llvmpipe", "swiftshader", "basic render", "softpipe", "gdi generic"]:
		if a.contains(soft):
			return "SLOW: no graphics driver, processor draws"
	if own > avg * 0.5:
		return "SLOW: game logic (processor)"
	if gpu > avg * 0.5:
		return "SLOW: graphics card"
	if draw > avg * 0.5:
		return "SLOW: sending picture to the card"
	return "SLOW: something outside the game"


func _write_log() -> void:
	var log_node := get_node_or_null("/root/PlayLog")
	if log_node != null and _log_n > 0:
		log_node.call(&"record", "frames", {"avg_ms": snappedf(_log_sum / _log_n, 0.1), "worst_ms": snappedf(_log_worst, 0.1),
			"slow": _log_slow, "of": _log_n, "level": Settings.light_level(), "own_ms": snappedf(_log_own, 0.1), "gpu": RenderingServer.get_video_adapter_name(),
			"window": [get_window().size.x, get_window().size.y]})
	_log_sum = 0.0
	_log_n = 0
	_log_worst = 0.0
	_log_slow = 0


func _exit_tree() -> void:
	if _log_sum > 5000.0:
		_write_log()
