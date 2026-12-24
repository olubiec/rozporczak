class_name DroughtSky
extends CanvasLayer
## Wielka Susza widziana na niebie i gruncie (PLAN_MVP etap 3): dzien wczesniej zolta mgielka,
## blade slonce i pierwsze pekniecia; w suszy popekana, wyblakla ziemia; po niej finalowa ulewa i
## zielenienie przez finale_s. Stan zmienia sie tylko na zdarzeniach, _process dziala gdy jest co rysowac.

enum Mode { CLEAR, OMEN, DROUGHT, FINALE }

var mode: Mode = Mode.CLEAR
var finale_left := 0.0

var _haze := 0.0
var _crack := 0.0
var _bloom := 0.0
var _t := 0.0
var _canvas: _Sky
var _rain: CPUParticles2D
var _sprouts: CPUParticles2D


func _ready() -> void:
	# nad korekcja atmosfery (40), pod HUD (50)
	layer = 41
	_canvas = _Sky.new()
	_canvas.sky = self
	_canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_canvas)
	_rain = _particles(110, 0.7, Vector2(170, -8), Vector2(175, 2), Vector2(0.12, 1.0), 260.0, Color(0.7, 0.88, 1.0, 0.75))
	_rain.scale_amount_min = 1.0
	var streak := Image.create(1, 5, false, Image.FORMAT_RGBA8)
	streak.fill(Color.WHITE)
	_rain.texture = ImageTexture.create_from_image(streak)
	_sprouts = _particles(50, 2.4, Vector2(160, 176), Vector2(170, 6), Vector2(0, -1), 34.0, Color(0.6, 1.0, 0.45, 0.85))
	_sprouts.scale_amount_min = 1.0
	_sprouts.scale_amount_max = 2.0
	EventBus.weather_revealed.connect(func(_d, _k): refresh())
	EventBus.great_drought_started.connect(refresh)
	EventBus.great_drought_resolved.connect(func(_r): start_finale())
	refresh()


func _particles(amount: int, life: float, at: Vector2, extents: Vector2, dir: Vector2, speed: float, col: Color) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.emitting = false
	p.amount = amount
	p.lifetime = life
	p.position = at
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = extents
	p.direction = dir
	p.spread = 4.0
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = speed * 0.8
	p.initial_velocity_max = speed
	p.color = col
	add_child(p)
	return p


## Stan z kalendarza. Final trwa do konca, nawet gdy ranek oglosi pogode.
func refresh() -> void:
	if mode == Mode.FINALE:
		return
	if WeatherManager.great_drought_active or GameState.is_great_drought_next():
		_enter(Mode.DROUGHT)
	elif GameState.rains_left() == 1:
		_enter(Mode.OMEN)
	else:
		_enter(Mode.CLEAR)


func start_finale() -> void:
	finale_left = Tuning.world.finale_s
	_enter(Mode.FINALE)
	_rain.emitting = true
	_sprouts.emitting = true


func _enter(m: Mode) -> void:
	mode = m
	var world := get_parent() as MossCrossSection
	if world != null:
		var W: WorldTuning = Tuning.world
		world.dryness_floor = W.omen_dryness if m == Mode.OMEN else W.drought_dryness if m == Mode.DROUGHT else 0.0
		world.greening = m == Mode.FINALE
	set_process(true)


func _process(delta: float) -> void:
	var W: WorldTuning = Tuning.world
	_t += delta
	var haze := 0.0
	var crack := 0.0
	var bloom := 0.0
	match mode:
		Mode.OMEN:
			haze = W.omen_haze
			crack = W.omen_crack
		Mode.DROUGHT:
			haze = W.drought_haze
			crack = W.drought_crack
		Mode.FINALE:
			finale_left -= delta
			# zielen narasta w pierwszej polowie i lagodnie gasnie pod koniec
			var k := 1.0 - finale_left / W.finale_s
			bloom = smoothstep(0.0, 0.4, k) * (1.0 - smoothstep(0.75, 1.0, k))
			_rain.emitting = k < 0.7
			_sprouts.emitting = k < 0.85
			if finale_left <= 0.0:
				_rain.emitting = false
				_sprouts.emitting = false
				mode = Mode.CLEAR
				refresh()
				return
	_haze = move_toward(_haze, haze, delta * 0.3)
	_crack = move_toward(_crack, crack, delta * 0.5)
	_bloom = bloom
	_apply()
	_canvas.queue_redraw()
	if mode == Mode.CLEAR and _haze <= 0.0 and _crack <= 0.0:
		set_process(false)


func _apply() -> void:
	var world := get_parent() as InfiniteMoss
	if world != null and world.terrain_material != null:
		world.terrain_material.set_shader_parameter(&"crack", _crack)
		world.terrain_material.set_shader_parameter(&"bloom", _bloom)


class _Sky extends Control:
	var sky: DroughtSky

	func _draw() -> void:
		var h := sky._haze
		if h > 0.005:
			# zolta mgielka gestsza u gory i wyblakle slonce w rogu
			for i in 9:
				draw_rect(Rect2(0, i * 9, 320, 9), Color(1.0, 0.62, 0.22, h * (1.0 - i / 9.0)))
			draw_rect(Rect2(0, 0, 320, 180), Color(0.85, 0.55, 0.25, h * 0.22))
			var sun := Vector2(232, 22)
			var pulse := 0.5 + 0.5 * sin(sky._t * 2.0)
			for k in 3:
				draw_circle(sun, 7.0 + k * 4.0 + pulse * 2.0, Color(1.0, 0.8, 0.45, h * 0.35 / (k + 1)))
			draw_circle(sun, 5.0, Color(1.0, 0.93, 0.7, minf(1.0, h * 3.0)))
		if sky._bloom > 0.005:
			draw_rect(Rect2(0, 0, 320, 180), Color(0.3, 0.9, 0.45, 0.16 * sky._bloom))
