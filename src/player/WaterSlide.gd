class_name WaterSlide
extends Node
## Splyw (PLAN_MVP 5): rynna z plynaca woda niesie niesporczaka jak zjezdzalnia. Sterowalny (z pradem
## szybciej, pod prad da sie brodzic), bez koziolkow. Czyta WaterSim.stream_at, raz na takt fizyki.
## Woda nie porywa stojacego: pazury trzymaja, dopoki gracz sam nie ruszy z pradem.

## Prad jest dosc silny i trwa.
var active := false
## Gracz ruszyl z pradem i jedzie (takze po puszczeniu klawisza, az prad oslabnie albo pojdzie pod prad).
var riding := false
var dir := 0.0

var _player: Player
var _flow_t := 0.0
var _hold_t := 0.0
var _splash_t := 0.0


func _init(p: Player = null) -> void:
	_player = p


## Stan na ten takt z wody u stop gracza.
func step(delta: float, axis: float = 0.0) -> bool:
	if _player == null or _player.is_wall_climbing:
		stop()
		return false
	var feet := _player.global_position + Vector2(0, -2)
	var was := riding
	update(delta, WaterSim.volume_at(feet), WaterSim.stream_at(feet))
	steer(axis)
	if riding:
		if not was:
			Herbarium.discover(&"slide")
			FeelDirector.play(&"gush", -22.0, 1.5, 1.5)
		_splash_t -= delta
		if _splash_t <= 0.0:
			_splash_t = Tuning.extras.slide_splash_interval
			# fala przed piersia i smuga za nim
			Juice.burst(_player.global_position + Vector2(dir * 12.0, -3), Color("e6fbff"), 3, 26.0)
			Juice.burst(_player.global_position + Vector2(-dir * 12.0, -1), Color("9fd8e2"), 2, 12.0)
	return riding or (active and axis * dir < -0.3)


## Klawisz z pradem puszcza pazury, klawisz pod prad je wbija.
func steer(axis: float) -> void:
	var along := axis * dir
	if not active or along < -0.3:
		riding = false
	elif along > 0.3:
		riding = true


## Sama regula (bez swiata): prad musi chwile trwac, a po zniknieciu niesie jeszcze slide_hold_s.
func update(delta: float, volume: float, flow_x: float) -> bool:
	var E: ExtrasTuning = Tuning.extras
	if volume >= E.slide_min_volume and absf(flow_x) >= E.slide_min_flow:
		var d := signf(flow_x)
		if d != dir:
			# zmiana kierunku pradu: od nowa, zeby w chlupiacej kaluzy nie rzucalo
			dir = d
			_flow_t = 0.0
			active = false
		_flow_t += delta
		if _flow_t >= E.slide_engage_s:
			active = true
			_hold_t = E.slide_hold_s
	else:
		_flow_t = 0.0
		_hold_t -= delta
		if _hold_t <= 0.0:
			active = false
	return active


func stop() -> void:
	active = false
	riding = false
	_flow_t = 0.0
	_hold_t = 0.0


## Predkosc w poziomie przy wejsciu gracza axis (-1..1).
func target_speed(axis: float) -> float:
	var E: ExtrasTuning = Tuning.extras
	var along := axis * dir
	if along < -0.3:
		return -dir * E.slide_upstream_speed
	return dir * E.slide_speed * (E.slide_push_mult if along > 0.3 else 1.0)
