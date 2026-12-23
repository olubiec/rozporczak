class_name StickStepper
extends RefCounted
## Lewa galka w menu: jedno wychylenie to jeden krok, trzymana powtarza po chwili.
## Bez tego kazde drgniecie galki powyzej martwej strefy przeskakiwalo kolejna pozycje.

var _axis := Vector2.ZERO
var _held := Vector2i.ZERO
var _wait := 0.0


## True, gdy zdarzenie to lewa galka (menu ma je wtedy polknac).
func take(event: InputEvent) -> bool:
	var m := event as InputEventJoypadMotion
	if m == null or (m.axis != JOY_AXIS_LEFT_X and m.axis != JOY_AXIS_LEFT_Y):
		return false
	if m.axis == JOY_AXIS_LEFT_X:
		_axis.x = m.axis_value
	else:
		_axis.y = m.axis_value
	return true


## Krok w tej klatce (ZERO: nic).
func step(delta: float) -> Vector2i:
	var F: FeelTuning = Tuning.feel
	var vertical := absf(_axis.y) >= absf(_axis.x)
	var v := _axis.y if vertical else _axis.x
	var need := F.menu_stick_release if _held != Vector2i.ZERO else F.menu_stick_press
	if absf(v) < need:
		_held = Vector2i.ZERO
		return Vector2i.ZERO
	var dir := Vector2i(0, int(signf(v))) if vertical else Vector2i(int(signf(v)), 0)
	if dir != _held:
		if absf(v) < F.menu_stick_press:
			return Vector2i.ZERO
		_held = dir
		_wait = F.menu_repeat_delay
		return dir
	_wait -= delta
	if _wait > 0.0:
		return Vector2i.ZERO
	_wait = F.menu_repeat_rate
	return dir
