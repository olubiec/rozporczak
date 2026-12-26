class_name SmoothCamera
extends Camera2D
## Kamera na sprezynie krytycznie tlumionej: predkosc obrazu nigdy nie zmienia sie skokiem, ani przy ruszaniu,
## ani gdy zaczyna wyprzedzac ruch. Drobne nierownosci podloza gubia sie w miekkim oknie wokol postaci.

const SNAP_ALONE: float = 1.2 # px: tyle kamera moze zostac, zanim przeskoczy bez gracza

@export var target_offset: Vector2 = Vector2(0.0, -8.0)

var _target: Node2D = null
var _prev_target_pos: Vector2 = Vector2.ZERO
var _curr_target_pos: Vector2 = Vector2.ZERO
var _smooth_pos: Vector2 = Vector2.ZERO
var _snapped_pos: Vector2 = Vector2.ZERO
var _anchor: Vector2 = Vector2.ZERO
## Wyprzedzenie w strone ruchu (C-07) i czas trwania ruchu w tej samej stronie, osobno dla osi.
var _look: Vector2 = Vector2.ZERO
var _look_v: Vector2 = Vector2.ZERO
var _follow_v: Vector2 = Vector2.ZERO
var _speed: Vector2 = Vector2.ZERO
var _dir: Vector2 = Vector2.ZERO
var _dir_t: Vector2 = Vector2.ZERO
var _goes: Vector2 = Vector2.ZERO # 1 = porusza sie wzdluz tej osi


## Drugi gracz na wspolnym ekranie: kamera celuje w srodek miedzy nimi.
var partner: Node2D = null
## Rozmiar kadru; zero = caly ekran. Mniejszy przy podzielonym ekranie.
var view_size := Vector2.ZERO
## Ulamek piksela zostaje w pozycji (SmoothView go rysuje). false = cale piksele, w parze z rysunkiem postaci.
var sub_pixel := false

var _shake_amp: float = 0.0
var _shake_left: float = 0.0
var _shake_total: float = 0.0


func shake(amount: float, duration: float) -> void:
	if amount >= _shake_amp * (_shake_left / maxf(0.001, _shake_total)):
		_shake_amp = amount
		_shake_left = duration
		_shake_total = duration


func _ready() -> void:
	EventBus.camera_shake.connect(shake)
	position_smoothing_enabled = false
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target = get_parent() as Node2D
	sync_to_target()


func _physics_process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	_prev_target_pos = _curr_target_pos
	_curr_target_pos = _aim()
	if _prev_target_pos.distance_squared_to(_curr_target_pos) > 1024.0:
		_prev_target_pos = _curr_target_pos
	_update_look(delta)


## Kto stoi, temu kamera nie odjezdza: wyprzedzenie zmienia sie tylko w ruchu, a po zatrzymaniu wygasa samo.
func _update_look(delta: float) -> void:
	_speed = _speed.lerp((_curr_target_pos - _prev_target_pos) / delta, 1.0 - exp(-8.0 * delta))
	for ax in 2:
		_goes[ax] = float(absf(_speed[ax]) >= 6.0)
		if _goes[ax] == 0.0:
			continue
		var d := signf(_speed[ax])
		_dir_t[ax] = _dir_t[ax] + delta if d == _dir[ax] else 0.0
		_dir[ax] = d


## Krok sprezyny krytycznie tlumionej (dokladny, nie zalezy od liczby klatek). Zwraca (miejsce, predkosc).
static func ease_to(at: float, speed: float, goal: float, time: float, dt: float) -> Vector2:
	var w := 2.0 / maxf(0.01, time)
	var off := at - goal
	var k := (speed + w * off) * dt
	var e := exp(-w * dt)
	return Vector2(goal + (off + k) * e, (speed - w * k) * e)


## Male odchylenie prawie nie rusza kamery, duze odejmuje sie cale okno, a miedzy nimi nie ma progu.
static func soft_window(off: float, window: float) -> float:
	return off - window * tanh(off / maxf(0.01, window))


func _process(delta: float) -> void:
	if _target == null or not is_instance_valid(_target):
		return
	var F: FeelTuning = Tuning.feel
	var target_now := _aim()
	if _curr_target_pos.distance_squared_to(target_now) > 1024.0:
		_prev_target_pos = target_now
		_curr_target_pos = target_now
	var dt := minf(delta, 0.05)
	var frac: float = clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var interp_pos: Vector2 = _prev_target_pos.lerp(_curr_target_pos, frac)
	for ax in 2:
		var s := Vector2(_look[ax], _look_v[ax])
		if _goes[ax] > 0.0 and _dir_t[ax] >= F.camera_look_delay_s:
			s = ease_to(s.x, s.y, _dir[ax] * F.camera_look[ax], F.camera_look_time, dt)
		elif s.y != 0.0:
			s.y = 0.0 if absf(s.y) < 0.4 else s.y * exp(-7.0 * dt)
			s.x += s.y * dt
		_look[ax] = s.x
		_look_v[ax] = s.y
		var off := interp_pos[ax] + target_offset[ax] + _look[ax] - _smooth_pos[ax]
		# daleko od kadru (dlugi spadek) kamera goni szybciej
		var time := lerpf(F.camera_time[ax], F.camera_time_far, smoothstep(F.camera_far_from, F.camera_far_from * 3.0, absf(off)))
		var f := ease_to(_smooth_pos[ax], _follow_v[ax], _smooth_pos[ax] + soft_window(off, F.camera_window[ax]), time, dt)
		_smooth_pos[ax] = f.x
		_follow_v[ax] = f.y

	_smooth_pos = _clamp_to_limits(_smooth_pos)
	var anchor := _anchor_now()
	var step := anchor - _anchor
	_anchor = anchor
	_snapped_pos = Vector2(_snap(_snapped_pos.x, _smooth_pos.x, step.x), _snap(_snapped_pos.y, _smooth_pos.y, step.y))
	var shake_off := Vector2.ZERO
	if _shake_left > 0.0 and Settings.screen_shake:
		_shake_left = maxf(0.0, _shake_left - dt)
		var k := _shake_amp * (_shake_left / maxf(0.001, _shake_total))
		shake_off = Vector2(randf_range(-k, k), randf_range(-k, k))
	global_position = _smooth_pos + shake_off if sub_pixel else _snapped_pos + shake_off.round()


## Kamera przeskakuje o piksel w tej samej klatce co rysunek gracza. Inaczej postac drga na ekranie w te i z powrotem.
func _snap(at: float, want: float, step: float) -> float:
	var off := want - at
	if step * off > 0.0 and absf(off) > 0.3 and absf(step) <= absf(off) + 0.7:
		at += step
		off = want - at
	if absf(off) >= SNAP_ALONE:
		return at + signf(off) if absf(off) < 2.5 else roundf(want)
	return at


func _aim() -> Vector2:
	return _target.global_position if not is_instance_valid(partner) else _target.global_position.lerp(partner.global_position, 0.5)


## Kadr zmienil rozmiar (podzial albo polaczenie ekranu): kamera zaczyna stad i dojezdza sama.
func start_from(center: Vector2) -> void:
	_curr_target_pos = _aim()
	_prev_target_pos = _curr_target_pos
	_calm()
	_smooth_pos = _clamp_to_limits(center)
	_snapped_pos = _smooth_pos.round()
	_anchor = _anchor_now()
	global_position = _smooth_pos if sub_pixel else _snapped_pos


func _calm() -> void:
	_look = Vector2.ZERO
	_look_v = Vector2.ZERO
	_follow_v = Vector2.ZERO
	_speed = Vector2.ZERO
	_dir_t = Vector2.ZERO
	_goes = Vector2.ZERO


func _anchor_now() -> Vector2:
	if is_instance_valid(partner):
		return _aim().round()
	return _target.draw_anchor() if _target.has_method(&"draw_anchor") else _target.global_position.round()


func sync_to_target() -> void:
	if _target == null or not is_instance_valid(_target):
		_target = get_parent() as Node2D
	if _target == null:
		return
	_prev_target_pos = _aim()
	_curr_target_pos = _aim()
	_calm()
	_smooth_pos = _clamp_to_limits(_curr_target_pos + target_offset)
	_snapped_pos = _smooth_pos.round()
	_anchor = _anchor_now()
	global_position = _snapped_pos
	reset_smoothing()


func _clamp_to_limits(pos: Vector2) -> Vector2:
	var vp_size := view_size if view_size != Vector2.ZERO else get_viewport_rect().size
	if vp_size.x <= 0.0 or vp_size.y <= 0.0:
		vp_size = Vector2(320.0, 180.0)
	var half_vp := (vp_size * 0.5) / Vector2(maxf(0.001, zoom.x), maxf(0.001, zoom.y))
	var out := pos
	if float(limit_right - limit_left) >= half_vp.x * 2.0:
		out.x = clampf(out.x, float(limit_left) + half_vp.x, float(limit_right) - half_vp.x)
	if float(limit_bottom - limit_top) >= half_vp.y * 2.0:
		out.y = clampf(out.y, float(limit_top) + half_vp.y, float(limit_bottom) - half_vp.y)
	return out
