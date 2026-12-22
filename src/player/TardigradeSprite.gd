class_name TardigradeSprite
extends Node2D
## Niesporczak 2.0: poza liczona z podloza, a nie z gotowych klatek (docs/TARDIGRADE_UPDATE.md).
##  - os ciala uklada sie na SurfacePath: ziemia, zbocze, sciana, krawedz, spod galezi,
##  - kazda z 8 nog chwyta punkt podloza i trzyma go, az cialo przejdzie dalej (zero poslizgu),
##  - fale krokow od tylu do przodu, trzy pchniecia na cykl (NIESPORCZAK_REFERENCJE.md),
##  - zwrot przez zgiecie, siegniecie, nakluwanie, wybudzanie i beczulka z tych samych czesci.
## Rysuje TardigradeBody: pelne piksele, bez obrotow karty graficznej.
## Bez gracza (menu, wypalanie arkusza) stoi na prostej linii na wysokosci wezla.

const LEN := 21.0            # os ciala bez zaokraglen; z pyskiem ok. 30 px
const TUN_LEN := 6.5
const RIDE := 9.0            # os ciala nad podlozem
const CENTER_Y := -5.0       # srodek kapsuly gracza wzgledem jego pozycji
const HIP: Array[float] = [-9.5, -3.0, 4.0, 9.0]
const FOOT: Array[float] = [-11.5, -1.5, 5.5, 10.5]
const PHASE: Array[float] = [0.33, 0.0, 0.33, 0.69]
const FAR_SHIFT := 3.4       # dalsza para nog widoczna w przerwach miedzy blizszymi
const FAR_FRONT := 1.6       # pierwsza dalsza noga blizej, inaczej sterczy przed pyskiem jak traba
const DUTY := 0.72
const CYCLE := 9.0           # px drogi na pelny cykl krokow
const STRIDE := CYCLE * DUTY
const FOOT_H := 1.4
const SLIP_LIMIT := 6.5      # dalej noga nie siega: krok poza kolejnoscia
const TURN_TIME := 0.26
const ONESHOTS := {&"rear_up": 1.9, &"rehydrate": 1.1}
const MODES: Array[StringName] = [
	&"idle", &"crawl", &"swim", &"pierce", &"curl_in", &"tun_idle", &"dehydrated",
	&"rear_up", &"turn", &"reach", &"rehydrate", &"fall",
]

@export_group("Curl")
@export var uncurl_time: float = 0.42
@export var curl_follow: float = 14.0
@export_group("Behaviour")
## Po tylu sekundach bezruchu staje na tylnych nogach i weszy.
@export var rear_up_delay: Vector2 = Vector2(5.0, 11.0)
## Predkosc chodu faluje o ten ulamek w rytm trzech pchniec na cykl.
@export var gait_ripple: float = 0.25
@export var fall_speed: float = 45.0
@export var fall_delay: float = 0.12

@onready var pivot: Node2D = $VisualPivot

var body: TardigradeBody
var back_load: BackLoad
## 1 = przodem w strone dodatniej stycznej podloza (w prawo na ziemi).
var face := 1.0

var _orbs: _BellyOrbs
var _player: Player
var _path := SurfacePath.new()
var _mode: StringName = &"idle"
var _curl_target := 0.0
var _curl := 0.0
var _dehydrated := false
var _dry := 0.0
var _debug: StringName = &""
var _debug_t := 0.0
var _pierce_t := 0.0
var _pierce_len := 0.32
var _oneshot: StringName = &""
var _oneshot_t := 0.0
var _idle_t := 0.0
var _next_rear := 8.0
var _edge_reach := false
var _reach := 0.0
var _air_t := 0.0
var _falling := false
var _turn_t := 1.0
var _drawn_face := 1.0
var _roll := 0.0
var _t := 0.0
var _phase := 0.0            # faza chodu 0..1
var _paddle := 0.0
var _speed := 0.0            # wygladzona predkosc wzdluz podloza
var _sq := 0.0               # sprezystosc: ladowanie, mlaski pedzla
var _sq_v := 0.0
var _lag := 0.0              # bezwladnosc zawartosci brzucha i ladunku, px
var _lag_v := 0.0
var _gut := Color(0, 0, 0, 0)
var _last_center := Vector2.INF
var _origin := Vector2.ZERO  # srodek ciala w swiecie, ulamkowy
var _canvas := Vector2.ZERO  # ten sam punkt na siatce pikseli
var _spine := PackedVector2Array()  # wzgledem _origin
var _curl_shown := 0.0        # zwiniecie i stanie deba takze z podgladu w panelu
var _rear_shown := 0.0
var _legs: Array[Leg] = []


class Leg:
	var k := 0               # 0 tyl .. 3 przod
	var far := false
	var pos := Vector2.ZERO  # punkt chwytu w swiecie
	var from := Vector2.ZERO
	var swing := -1.0        # -1 = stoi, 0..1 = w kroku
	var was_swing := false


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	back_load = BackLoad.new()
	back_load.name = "BackLoad"
	pivot.add_child(back_load)
	body = TardigradeBody.new()
	body.name = "Body"
	pivot.add_child(body)
	_orbs = _BellyOrbs.new()
	_orbs.name = "BellyOrbs"
	pivot.add_child(_orbs)
	for i in 8:
		var l := Leg.new()
		l.k = i % 4
		l.far = i < 4
		_legs.append(l)
	_next_rear = randf_range(rear_up_delay.x, rear_up_delay.y)
	_spine.resize(TardigradeBody.N)
	EventBus.inventory_updated.connect(func(_i: Variant) -> void: _refresh_belly_orbs(true))
	_refresh_belly_orbs(false)
	snap_to_player()


func setup(owner_player: Player) -> void:
	_player = owner_player
	snap_to_player()


## Ustawia poze od zera (teleport, odrodzenie).
func snap_to_player() -> void:
	if body == null:
		return
	_sq = 0.0
	_sq_v = 0.0
	_lag = 0.0
	_lag_v = 0.0
	_roll = 0.0
	_pierce_t = 0.0
	_turn_t = 1.0
	_drawn_face = face
	_curl = _curl_target
	_last_center = Vector2.INF
	_update_path()
	_locate()
	_pose_spine(1.0)
	for l in _legs:
		l.swing = -1.0
		l.pos = _path.at(_foot_s(l)) + _path.normal_at(_foot_s(l)) * FOOT_H
	_flush()


# ---------------------------------------------------------------- API gracza

func set_facing(dir: Vector2) -> void:
	var a := dir.dot(SurfacePath.tangent(surface_normal()))
	if absf(a) <= 0.25 * dir.length() or absf(a) < 0.05:
		return
	if signf(a) != face:
		face = signf(a)
		_turn_t = 0.0


func set_anim_state(anim_name: StringName) -> void:
	var s := String(anim_name)
	var m: StringName = &"idle"
	for pair: Array in [["swim", &"swim"], ["crawl", &"crawl"], ["climb", &"crawl"], ["pierce", &"pierce"],
			["curl", &"curl_in"], ["tun", &"tun_idle"], ["dehydrated", &"dehydrated"]]:
		if s.begins_with(pair[0]):
			m = pair[1]
	if m != _mode:
		_mode = m
		_idle_t = 0.0
		if _oneshot == &"rear_up" or m == &"pierce" or m == &"curl_in":
			_oneshot = &""


## Nazwa tego, co widac teraz (panel testowy, testy).
func current_anim() -> StringName:
	if _debug != &"":
		return _debug
	if _dehydrated:
		return &"dehydrated"
	if _curl > 0.02 or _curl_target > 0.0:
		return &"tun_idle" if _curl >= 0.995 and _curl_target >= 0.995 else &"curl_in"
	if _pierce_t > 0.0:
		return &"pierce"
	if _oneshot != &"":
		return _oneshot
	if _falling and _mode != &"swim":
		return &"fall"
	if _turn_t < 1.0:
		return &"turn"
	if _edge_reach and _mode == &"idle":
		return &"reach"
	return _mode


func set_edge_reach(active: bool) -> void:
	_edge_reach = active


## Podglad z panelu testowego: wymusza ruch w petli, "" wraca do normalnej logiki.
func debug_play(anim_name: StringName) -> void:
	_debug = anim_name if MODES.has(anim_name) else &""
	_debug_t = 0.0
	if not EventBus.player_state_changed.is_connected(_on_state_changed_clear_debug):
		EventBus.player_state_changed.connect(_on_state_changed_clear_debug)


func _on_state_changed_clear_debug(_s: StringName) -> void:
	_debug = &""


func is_debug_anim() -> bool:
	return _debug != &""


func set_gut_color(tint: Color) -> void:
	_gut = tint


func get_gut_color() -> Color:
	return _gut


func set_water_tint(in_water: bool, surface_y: float, wet_sheen: float) -> void:
	body.mat.set_shader_parameter(&"in_water", in_water)
	body.mat.set_shader_parameter(&"water_surface_y", surface_y)
	body.mat.set_shader_parameter(&"wet_sheen", clampf(wet_sheen, 0.0, 1.0))


func set_curl_target(target: float) -> void:
	_curl_target = clampf(target, 0.0, 1.0)


## 0 = cialo otwarte, 1 = zamknieta beczulka. Nie nadaza za celem, takze przy rozwijaniu.
func get_curl_amount() -> float:
	return _curl


func is_unwinding() -> bool:
	return _curl > 0.02 and _curl_target < _curl


func set_dehydrated(active: bool) -> void:
	if _dehydrated and not active:
		_play_oneshot(&"rehydrate")
	_dehydrated = active


func trigger_pierce(duration: float = 0.32) -> void:
	_pierce_len = duration
	_pierce_t = duration


## Predkosc (px/s) upadku, ktory sie wlasnie skonczyl.
func notify_landed(impact_speed: float) -> void:
	if impact_speed >= 40.0:
		add_squash_impulse(-clampf(impact_speed / 80.0, 0.35, 1.8))


## Dodatnie = wyzszy i krotszy, ujemne = splaszczony.
func add_squash_impulse(amount: float) -> void:
	_sq_v += amount


## Droga beczulki po ziemi w px (znak = kierunek).
func add_roll(distance: float) -> void:
	_roll += distance / 6.5


## Mnoznik predkosci chodu (srednio 1): szczyt tuz po postawieniu stopy.
func get_gait_speed_factor() -> float:
	return 1.0 + gait_ripple * cos(TAU * 3.0 * (_phase - 0.05)) if _mode == &"crawl" else 1.0


## Normalna podloza pod srodkiem ciala; w powietrzu i w wodzie wynika z pochylenia gracza.
func surface_normal() -> Vector2:
	if _path.hit:
		return _path.normal_at(0.0)
	if _player != null and _player.visual_root != null:
		return Vector2.UP.rotated(_player.visual_root.rotation)
	return Vector2.UP


func has_surface() -> bool:
	return _path.hit


# ---------------------------------------------------------------- poza

func _anchored() -> bool:
	return _path.hit or _player == null


## Podloze liczymy w takcie fizyki, poze w kazdej klatce.
func _physics_process(_delta: float) -> void:
	if _player != null:
		_update_path()


func _update_path() -> void:
	if _player == null:
		_path.flat(global_position, Vector2.UP)
		return
	var center := _player.global_position + Vector2(0.0, CENTER_Y)
	var n := _player.cling_normal if _player.is_wall_climbing else Vector2.UP
	var free := _mode == &"swim" or _falling or (_player.is_wall_climbing and _player.is_stretching)
	if not free and _player.is_inside_tree() \
			and _path.trace(_player.get_world_2d().direct_space_state, [_player.get_rid()], center, n):
		return
	_path.flat(center - surface_normal_free() * RIDE, surface_normal_free())


func surface_normal_free() -> Vector2:
	var rot := _player.visual_root.rotation if _player != null and _player.visual_root != null else 0.0
	return Vector2.UP.rotated(rot)


func _locate() -> void:
	if _player == null:
		_origin = global_position + Vector2(0.0, -RIDE)
	else:
		_origin = _player.global_position + _player.visual_lag() + Vector2(0.0, CENTER_Y)
	_canvas = _origin.round()


## Polozenie srodka ciala na luku podloza w tej klatce (miedzy taktami fizyki).
func _s0() -> float:
	if _player == null:
		return 0.0
	return _player.visual_lag().dot(SurfacePath.tangent(_path.normal_at(0.0)))


func _process(delta: float) -> void:
	_t += delta
	_debug_t += delta
	_locate()
	if _last_center == Vector2.INF or _last_center.distance_to(_origin) > 24.0:
		_last_center = _origin
		if _player != null:
			for l in _legs:
				l.pos = _origin
				l.swing = -1.0
	var moved := _origin - _last_center
	_last_center = _origin
	_update_timers(delta)
	_update_springs(delta, moved)
	_update_gait(delta, moved)
	_pose_spine(1.0 - exp(-22.0 * delta))
	_pose_legs(delta)
	_flush()
	back_load.show_amount = 1.0 - smoothstep(0.0, 0.22, maxf(_curl, _curl_target))
	back_load.update_load(_back_point, _lag, delta)
	_update_belly_orbs(delta)


func _update_timers(delta: float) -> void:
	_pierce_t = maxf(0.0, _pierce_t - delta)
	_turn_t = minf(1.0, _turn_t + delta / TURN_TIME)
	if _turn_t >= 0.5 and _drawn_face != face:
		_drawn_face = face
		# obrot w miejscu: tylna noga staje sie przednia, stopy zostaja tam, gdzie staly
		for i in [0, 1, 4, 5]:
			var a := _legs[i]
			var b := _legs[(i / 4) * 4 + 3 - (i % 4)]
			var p := a.pos
			a.pos = b.pos
			b.pos = p
			a.swing = -1.0
			b.swing = -1.0
	if _oneshot != &"":
		_oneshot_t += delta
		if _oneshot_t >= float(ONESHOTS[_oneshot]):
			_oneshot = &""
	# zwijanie idzie za przytrzymaniem klawisza, rozwijanie ma staly czas
	if _curl_target >= _curl:
		_curl = lerpf(_curl, _curl_target, clampf(curl_follow * delta, 0.0, 1.0))
		if _curl_target - _curl < 0.004:
			_curl = _curl_target
	else:
		_curl = maxf(_curl_target, _curl - delta / maxf(0.05, uncurl_time))
	if _curl < 0.6:
		_roll = 0.0
	_dry = move_toward(_dry, 1.0 if _dehydrated or _debug == &"dehydrated" else 0.0, delta * 2.0)
	_reach = move_toward(_reach, 1.0 if _edge_reach and _mode == &"idle" else 0.0, delta * 3.0)
	var air := false
	if _player != null and not _player.is_wall_climbing and _mode != &"swim":
		air = not _player.is_on_floor() and _player.velocity.y > fall_speed
	_air_t = _air_t + delta if air else 0.0
	_falling = _air_t >= fall_delay
	if _debug != &"" or _mode != &"idle" or _curl > 0.0 or _edge_reach or _dehydrated or absf(_speed) > 1.0:
		_idle_t = 0.0
	else:
		_idle_t += delta
		if _idle_t >= _next_rear:
			_idle_t = 0.0
			_next_rear = randf_range(rear_up_delay.x, rear_up_delay.y)
			_play_oneshot(&"rear_up")


func _play_oneshot(anim_name: StringName) -> void:
	_oneshot = anim_name
	_oneshot_t = 0.0


func _update_springs(delta: float, moved: Vector2) -> void:
	_sq_v += (-140.0 * _sq - 14.0 * _sq_v) * delta
	_sq = clampf(_sq + _sq_v * delta, -0.10, 0.10)
	var v := moved.dot(SurfacePath.tangent(surface_normal())) / maxf(delta, 0.001)
	var prev := _speed
	_speed = lerpf(_speed, v, 1.0 - exp(-14.0 * delta))
	_lag_v += clampf(-(_speed - prev) * _drawn_face * 0.5, -6.0, 6.0) + (-65.0 * _lag - 10.0 * _lag_v) * delta
	_lag = clampf(_lag + _lag_v * delta, -1.0, 1.0)


func _update_gait(delta: float, moved: Vector2) -> void:
	var anim := current_anim()
	if _debug == &"crawl":
		_phase = fposmod(_phase + delta * 22.0 / CYCLE, 1.0)
	elif _anchored():
		_phase = fposmod(_phase + moved.dot(SurfacePath.tangent(surface_normal())) * _drawn_face / CYCLE, 1.0)
	var rate := 1.6
	if anim == &"fall":
		rate = 3.6
	elif _player != null:
		rate = clampf(_player.velocity.length() / 9.0, 0.7, 2.6)
	_paddle = fposmod(_paddle + delta * rate, 1.0)


func _bump(x: float) -> float:
	return sin(PI * clampf(x, 0.0, 1.0))


## Cykliczny postep ruchu jednorazowego 0..1 (takze w podgladzie), -1 gdy nieaktywny.
func _shot(anim_name: StringName, length: float, time: float, active: bool) -> float:
	if _debug == anim_name:
		return fmod(_debug_t, length + 0.4) / length
	return time / length if active else -1.0


func _pose_spine(follow: float) -> void:
	var anim := current_anim()
	var curl := _bump(fmod(_debug_t * 0.4, 1.0)) if _debug == &"curl_in" else 1.0 if _debug == &"tun_idle" else _curl
	var turn := _shot(&"turn", TURN_TIME, _turn_t * TURN_TIME, _turn_t < 1.0)
	var pierce := _shot(&"pierce", _pierce_len, _pierce_len - _pierce_t, _pierce_t > 0.0)
	var rear := _shot(&"rear_up", 1.9, _oneshot_t, _oneshot == &"rear_up")
	_curl_shown = curl
	_rear_shown = smoothstep(0.0, 0.25, rear) - smoothstep(0.72, 1.0, rear) if rear >= 0.0 else 0.0
	var wake := _shot(&"rehydrate", 1.1, _oneshot_t, _oneshot == &"rehydrate")
	var moving := clampf(absf(_speed) / 10.0, 0.0, 1.0) if anim == &"crawl" else 0.0
	var swim := anim == &"swim" or anim == &"fall"
	# trzy pchniecia na cykl: cialo na przemian krotsze i dluzsze
	var length := LEN * (1.0 + 0.030 * moving * cos(TAU * 3.0 * _phase))
	length *= 1.0 - _sq * 0.9
	length *= 1.0 - 0.32 * _bump(turn)
	length *= 1.0 + 0.10 * _bump(pierce)
	length = lerpf(length, TUN_LEN, smoothstep(0.0, 1.0, curl))
	body.puff = 1.0 - 0.14 * _dry + _sq + 0.10 * _bump(turn) + (0.05 * sin(wake * 40.0) if wake >= 0.0 else 0.0)
	body.tun = smoothstep(0.35, 1.0, curl)
	# oddech: cale cialo osiada o 1 px, rysunek sie nie rozciaga
	var ride := lerpf(RIDE - (0.9 * smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(_t * 1.9)) if moving < 0.1 and anim == &"idle" else 0.0), 6.5, smoothstep(0.2, 1.0, curl)) + _sq * 14.0 - 2.2 * _dry
	var s0 := _s0()
	var target := PackedVector2Array()
	target.resize(TardigradeBody.N)
	if _anchored() and _path.pts.size() > 2:
		var stretch := 1.0
		for _pass in 3:
			for i in TardigradeBody.N:
				var t := float(i) / 12.0 - 0.5
				var s := s0 + t * length * stretch * _drawn_face
				var c := Vector2.ZERO
				var n := Vector2.ZERO
				for o: float in [-4.5, -1.5, 1.5, 4.5]:
					c += _path.at(s + o)
					n += _path.normal_at(s + o)
				n = n.normalized() if n.length_squared() > 0.01 else _path.normal_at(s)
				# w chodzie glowa lekko kolysze
				var lift := ride
				var fr := maxf(0.0, t - 0.05) / 0.45
				lift += fr * 0.5 * moving * sin(TAU * _phase)
				var up_fr := maxf(0.0, t + 0.22) / 0.72
				lift += up_fr * up_fr * 4.5 * _rear_shown * (1.0 + 0.12 * sin(_t * 9.0))
				lift -= fr * fr * 2.6 * _reach
				lift -= fr * 1.6 * _bump(pierce)
				target[i] = c * 0.25 + n * lerpf(lift, ride, smoothstep(0.0, 0.8, curl)) - _origin
			var l := 0.0
			for i in range(1, TardigradeBody.N):
				l += target[i].distance_to(target[i - 1])
			stretch = clampf(stretch * length / maxf(1.0, l), 0.6, 1.5)
		_straighten(target, length)
	else:
		var n := surface_normal_free()
		var f := SurfacePath.tangent(n) * _drawn_face
		for i in TardigradeBody.N:
			var t := float(i) / 12.0 - 0.5
			var wave := (sin(TAU * (_paddle - t * 0.8)) * 0.7 * absf(t) * 2.0) if swim else 0.0
			target[i] = f * t * length + n * (0.4 - 1.6 * t * t + wave)
	if curl > 0.6:
		# beczulka toczy sie wokol wlasnego srodka w 8 krokach
		var mid := target[6]
		for i in TardigradeBody.N:
			target[i] = mid + (target[i] - mid).rotated(snappedf(_roll, TAU / 8.0))
		follow = 1.0
	# przy zwrocie os odwraca kierunek: wygladzanie zlozyloby cialo na pol
	if (_spine[12] - _spine[0]).dot(target[12] - target[0]) <= 0.0:
		follow = 1.0
	for i in TardigradeBody.N:
		_spine[i] = _spine[i].lerp(target[i], follow)
		body.spine[i] = _spine[i]
	body.side = _drawn_face
	body.mat.set_shader_parameter(&"stylet", 3.4 * _bump(pierce))
	body.mat.set_shader_parameter(&"dry", _dry)


## Ostry kat wklesly: os skladalaby sie jak harmonijka, wiec cialo staje prosto w poprzek kata.
func _straighten(target: PackedVector2Array, length: float) -> void:
	var chord := target[12] - target[0]
	var f := chord.normalized() if chord.length() > 2.0 else SurfacePath.tangent(surface_normal()) * _drawn_face
	var up := Vector2(f.y, -f.x) * _drawn_face
	var ends := (target[0] + target[12]) * 0.5
	var sag := (ends - target[6]).dot(up) # > 0: srodek nizej niz konce, czyli kat wklesly
	var k := smoothstep(0.08, 0.30, 1.0 - chord.length() / length) * smoothstep(0.0, 1.5, sag)
	if k <= 0.0:
		return
	var mid := ends.lerp(target[6], 0.5) + up * 1.5
	for i in TardigradeBody.N:
		var t := float(i) / 12.0 - 0.5
		target[i] = target[i].lerp(mid + f * t * length + up * (0.8 - 6.0 * t * t), k)


func _far_shift(l: Leg) -> float:
	return 0.0 if not l.far else FAR_FRONT if l.k == 3 else FAR_SHIFT


func _foot_s(l: Leg) -> float:
	return _s0() + (FOOT[l.k] + _far_shift(l)) * _drawn_face


func _pose_legs(delta: float) -> void:
	var anim := current_anim()
	var grip := _anchored() and _curl_shown < 0.3 and anim != &"fall" and anim != &"swim"
	var hide := clampf(1.0 - _curl_shown * 2.4, 0.0, 1.0)
	var rear := _rear_shown
	var spd := absf(_speed)
	var stepping := 0
	for l in _legs:
		stepping += int(l.swing >= 0.0)
	for i in 8:
		var l := _legs[i]
		var u := clampf((HIP[l.k] + _far_shift(l)) / LEN + 0.5, 0.02, 0.98)
		var up := body.up_at(u)
		var fwd := Vector2(-up.y, up.x) * _drawn_face
		var hip := body.axis_at(u) - up * 1.8
		var foot := Vector2.ZERO
		if grip and _path.pts.size() > 2:
			var ph := fposmod(_phase + PHASE[l.k] + (0.5 if l.far else 0.0), 1.0)
			var in_swing := ph >= DUTY
			var fs := _foot_s(l)
			var rest := _path.at(fs) + _path.normal_at(fs) * FOOT_H
			var off := (l.pos - rest).length()
			if l.swing < 0.0:
				var go := in_swing and not l.was_swing and spd > 2.0
				go = go or off > SLIP_LIMIT
				# po zatrzymaniu nogi po kolei wracaja pod cialo
				go = go or (spd < 2.0 and off > 2.2 and stepping < 2)
				if _debug == &"crawl":
					go = in_swing and not l.was_swing
				if go:
					l.swing = 0.0
					l.from = l.pos
					stepping += 1
			l.was_swing = in_swing
			var v := 22.0 if _debug == &"crawl" else spd
			if l.swing >= 0.0:
				l.swing += delta * maxf(v / ((1.0 - DUTY) * CYCLE), 6.5)
				var ahead := STRIDE * 0.5 * clampf(v / 8.0, 0.0, 1.0) * signf(_speed if _debug == &"" else _drawn_face)
				var ts := fs + ahead
				var to := _path.at(ts) + _path.normal_at(ts) * FOOT_H
				var q := minf(l.swing, 1.0)
				l.pos = l.from.lerp(to, q * q * (3.0 - 2.0 * q)) + _path.normal_at(ts) * 2.3 * sin(PI * q)
				if l.swing >= 1.0:
					l.pos = to
					l.swing = -1.0
					if not l.far and v > 4.0 and _player != null:
						_player.on_footstep()
			elif _debug == &"crawl":
				l.pos -= SurfacePath.tangent(_path.normal_at(0.0)) * _drawn_face * v * delta
			foot = l.pos - _origin
			if rear > 0.0 and l.k >= 2:
				# przednie nogi szukaja w powietrzu
				var free := hip - up * 5.0 + fwd * (1.2 + 1.3 * sin(_t * 8.0 + float(i) * 1.7))
				foot = foot.lerp(free, rear)
			if _oneshot == &"rehydrate" or _debug == &"rehydrate":
				foot += Vector2(sin(_t * 31.0 + i * 2.1), 0.0) * 0.9
		else:
			# w wodzie i w powietrzu nogi wiosluja
			var a := TAU * (_paddle + PHASE[l.k] + (0.5 if l.far else 0.0))
			var back := -2.6 if l.k == 0 else 0.0
			var want := hip - up * (4.2 + 0.8 * cos(a)) + fwd * (back + 2.4 * sin(a))
			l.pos = want + _origin
			l.swing = -1.0
			foot = want
		# stopa na siatce swiata: stojaca noga nie drga, gdy cialo plynie
		foot = (foot + _origin).floor() + Vector2(0.5, 0.5) - _canvas
		var d := foot - hip
		var reach := 7.5 if l.k == 3 else 9.5
		if d.length() > reach:
			foot = hip + d.normalized() * reach
		if l.far:
			foot += up * 0.9
		foot = hip.lerp(foot, hide)
		body.legs[i] = Vector4(hip.x, hip.y, foot.x, foot.y)
		# pochylenie nogi bierze na siebie rysunek, dopiero duzy skret obraca cala noge
		var rest := TardigradeBody.LEG_REST[l.k]
		var lean := atan2((foot - hip).dot(fwd), maxf((foot - hip).dot(-up), 0.1)) - atan2(rest.z - rest.x, rest.w - rest.y)
		var turn_by := signf(lean) * maxf(0.0, absf(lean) - 0.75)
		var toe := fwd * cos(turn_by) + up * sin(turn_by)
		body.leg_dir[i] = Vector4(toe.x, toe.y, hide, 0.0)


func _flush() -> void:
	# rodzic bywa obrocony i interpolowany: cofamy to, zeby rysunek stal prosto na siatce pikseli
	var parent := get_parent() as Node2D
	if _player != null and parent != null:
		var shown := parent.global_transform
		shown.origin += _player.visual_lag()
		pivot.transform = (shown * transform).affine_inverse() * Transform2D(0.0, _canvas)
	else:
		pivot.position = Vector2(0.0, -RIDE)
	var eye := 0.0
	match GameState.current_strata:
		&"canopy":
			eye = 0.95
		&"substrate":
			eye = 0.72
		_:
			eye = 0.85
	body.mat.set_shader_parameter(&"eye", eye)
	body.mat.set_shader_parameter(&"gut", _gut)
	body.mat.set_shader_parameter(&"gut_lag", _lag)
	body.flush()


# ---------------------------------------------------------------- obrys, ladunek, brzuch

## [punkt grzbietu, kierunek od ciala] w ukladzie pivota; x = px od srodka do przodu.
func _back_point(x: float) -> Array:
	var u := 0.46 + x / LEN
	var up := body.up_at(u)
	return [body.axis_at(u) + up * body.radius(u, true), up]


## Transformacja rysunku w tej klatce.
func visual_transform() -> Transform2D:
	return Transform2D(0.0, _canvas)


## Obrys ciala z ladunkiem w swiecie: {x0, top, bot} na calych kolumnach pikseli.
func world_outline() -> Dictionary:
	var x0 := int(_canvas.x) - 26
	var top := PackedFloat32Array()
	var bot := PackedFloat32Array()
	top.resize(52)
	bot.resize(52)
	top.fill(INF)
	bot.fill(-INF)
	var all := body.discs()
	all.append_array(back_load.discs())
	for d in all:
		for i in range(maxi(0, floori(d.x - d.z) + 26), mini(51, floori(d.x + d.z) + 26) + 1):
			var dx := float(i - 26) + 0.5 - d.x
			if absf(dx) < d.z:
				var h := sqrt(d.z * d.z - dx * dx)
				top[i] = minf(top[i], _canvas.y + d.y - h)
				bot[i] = maxf(bot[i], _canvas.y + d.y + h)
	return {"x0": x0, "top": top, "bot": bot}


func set_load(cols: Array[Color], is_full: bool) -> void:
	back_load.colors = cols
	back_load.full = is_full


func _refresh_belly_orbs(pop: bool) -> void:
	var cols: Array[Color] = []
	for f in GameState.belly:
		cols.append(GameState.food_color(f))
	if pop and cols.size() > _orbs.colors.size():
		_orbs.pop = 1.0
	_orbs.colors = cols


func _update_belly_orbs(delta: float) -> void:
	_orbs.visible = _player != null and not _orbs.colors.is_empty() and _curl < 0.1 and not _dehydrated
	if not _orbs.visible:
		return
	_orbs.pop = maxf(0.0, _orbs.pop - delta * 3.0)
	_orbs.spots.clear()
	var n := _orbs.colors.size()
	for i in n:
		var u := lerpf(0.27, 0.66, (float(i) + 0.5) / float(n))
		_orbs.spots.append(body.axis_at(u) - body.up_at(u) * (0.4 + float(i % 2)) + (body.axis_at(0.6) - body.axis_at(0.4)).normalized() * _lag)
	_orbs.queue_redraw()


## Kesy pokarmu widoczne w brzuchu.
class _BellyOrbs extends Node2D:
	var colors: Array[Color] = []
	var spots := PackedVector2Array()
	var pop := 0.0

	func _draw() -> void:
		for i in mini(colors.size(), spots.size()):
			var p := (spots[i] - Vector2.ONE).round()
			var grow := 1.0 if i == colors.size() - 1 and pop > 0.5 else 0.0
			draw_rect(Rect2(p - Vector2(grow, grow), Vector2.ONE * (2.0 + grow * 2.0)), colors[i])
			draw_rect(Rect2(p, Vector2.ONE), colors[i].lightened(0.55))
