class_name TardigradeSprite
extends Node2D
## Niesporczak 2.0: poza liczona z podloza, a nie z gotowych klatek (_archiwum/plany/TARDIGRADE_UPDATE.md).
##  - os ciala uklada sie na SurfacePath: ziemia, zbocze, sciana, krawedz, spod galezi,
##  - kazda z 8 nog chwyta punkt podloza i trzyma go, az cialo przejdzie dalej (zero poslizgu),
##  - chod z pierwszej, rysowanej wersji: spokojny tulow, sztywne nogi, fala od tylu do przodu,
##  - zwrot przez zgiecie, siegniecie, nakluwanie, wybudzanie i beczulka z tych samych czesci.
## Rysuje TardigradeBody: pelne piksele, bez obrotow karty graficznej.
## Bez gracza (menu, wypalanie arkusza) stoi na prostej linii na wysokosci wezla.

const LEN := 21.0            # os ciala bez zaokraglen; z pyskiem ok. 30 px
const MAX_BEND := 0.45        # rad: dalej obraca sie stopniowo
const BEND_BACK := 0.17       # rad na odcinek osi: w strone grzbietu (promien ok. 10 px)
const BEND_BELLY := 0.34
const MAX_WRAP := 2.4          # rad: tyle najwyzej owija sie cialo na linii podloza
const MIN_CHORD := 0.45        # czesc dlugosci: blizej siebie koncow tulowia nie da sie ulozyc
const HOLLOW_HOLD := 0.3       # s: po wyjsciu z zaglebienia tyle jeszcze lezy prosto (bez migotania)
const MAX_SHIFT := 170.0     # px/s: tak szybko cialo dogania podloze
const TUN_LEN := 6.5
const RIDE := 9.0            # os ciala nad podlozem
const HUG := 1.0             # na scianie i pod sufitem brzuch blizej podloza
const CENTER_Y := -5.0       # srodek kapsuly gracza wzgledem jego pozycji
const FLOOR_FIND := 14.0     # px w dol od srodka ciala: tak daleko szuka podlogi przy siegnieciu
const FLOOR_RIDE := 7.6
const NOSE := 5.0            # px osi od sciany, ktorej siega; dziala tylko tak blisko chwytu:
const NOSE_NEAR := 10.0
const HIP: Array[float] = [-9.5, -3.0, 4.0, 9.0]
const FOOT: Array[float] = [-11.5, -1.5, 5.5, 10.5]
## Fala od tylu do przodu: ostatnia para staje i dopiero wtedy rusza trzecia, po 1/3 cyklu druga i pierwsza.
const PHASE: Array[float] = [-0.56, 0.0, -0.333, -0.667]
const LIFT := 1.7            # stopa w kroku odrywa sie od ziemi, a noga zostaje dluga
## Biodro idzie troche za stopa, reszte bierze pochylenie nogi.
const SLIDE := 1.4
const SLIDE_PART := 0.4
const CALM_BEND := 1.5       # mniejszych zgiec podloza tulow nie powtarza
const CALM_TURN := 0.05      # rad: o tyle podloze moze sie przechylic, zanim tulow sie ruszy
const FAR_SHIFT := 3.4       # dalsza para nog widoczna w przerwach miedzy blizszymi
const FAR_FRONT := 1.6       # pierwsza dalsza noga blizej, inaczej sterczy przed pyskiem jak traba
const FRONT_TUCK := 2.0      # pierwsza para w chodzie staje blizej brody
## Ostatnia para jest narysowana do tylu i tak pracuje: stopa zostaje za biodrem, nigdy nie wchodzi pod brzuch.
const HIND_TUCK := 1.7
const HIND_LIFT := 1.2       # krotki krok, wiec i nizszy
const HIND_BEHIND := 4.0     # px: a dalej za nim takze, inaczej wyglada jak ogon
const HIND_AHEAD := 2.2      # px: stopa dalej przed biodrem robi krok poza kolejnoscia
## Czesc cyklu, przez ktora stopa stoi. Ostatnia para stoi krocej, wiec cialo nie zostawia jej za soba.
const DUTY: Array[float] = [0.44, 0.61, 0.61, 0.61]
const CYCLE := 12.0          # px drogi na pelny cykl krokow
const SNAP := 0.65           # px: tyle musi uciec srodek, zeby rysunek przeskoczyl o piksel
const SETTLE := 0.9          # px: mniejszych zmian podloza obrys nie powtarza
const SETTLE_WALK := 0.5     # w marszu dokladniej idzie za podlozem
const FOOT_H := 1.4
const HOLD_LEN := 7.5         # przy siegnieciu tylna noga puszcza podloze, zanim sie rozciagnie
## Tulow w chodzie: raz na dwa cykle krokow (ok. raz na sekunde) osiada zad, potem barki z glowa, o 1 px.
## Srodek i skora stoja, wiec faldy nie migocza.
const FLOW_LOW: Array[Vector2] = [Vector2(0.05, 0.45), Vector2.ZERO, Vector2(0.5, 0.9)]
const SHAPE_HOLD := 0.35     # s: po zmianie obrysu tyle stoi, chyba ze podloze ucieklo daleko
const SHAPE_HOLD_WALK := 0.06 # w marszu krocej; pchanie w miejscu to nie marsz
const WALK_SPEED := 6.0      # px/s
const SHAPE_FAR := 2.2
const ROLL_START := 0.09      # rad: od takiej roznicy kata rysunek obraca sie w kazdej klatce, az dojdzie do ROLL_STOP
const ROLL_STOP := 0.012
const LEAN_STOP := 0.85      # rad: noga nie wychyla sie dalej od pionu grzbietu, inaczej ciagnie sie jak ogon
const LEAN_HIND := 0.7
const SLIP_LIMIT := 4.4      # stopa dalej od swojego miejsca: krok poza kolejnoscia, noga sie nie ciagnie
## Zwrot: cialo jest bryla, stopy i biodra stoja po obu stronach osi (px w strone widza i od niego).
const HIP_SIDE := 3.6
const FOOT_SIDE := 4.6
const LEG_FRONT := 6.0       # noga blizsza widza rysuje sie przed bokiem tulowia
const TURN_REACH := 7.0       # w obrocie noga nie wyciaga sie w bok, tylko robi krok
const TURN_SHADE := 0.45     # cos kata: dopiero przy takim ustawieniu bokiem dalsza noga jest w cieniu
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
var _turn_t := 1.0           # postep zwrotu, 1 = nie zawraca
var _yaw := PackedFloat32Array()    # 0 = przodem w strone stycznej, 1 = w druga; osobno kazdy odcinek, 12 = glowa
var _along := PackedFloat32Array()  # px od srodka ciala wzdluz podloza, po obrocie
var _drawn_face := 1.0
var _roll := 0.0
var _held := 0.0             # kat tulowia, utrzymywany do wyraznej zmiany podloza
var _turning := false
var _steep := 0.0            # 0 ziemia, 1 sciana i sufit
var _hang := 0.0             # 0..1: rozciagniety miedzy podlozem a chwytem nad glowa
var _glide := 0.0            # 0..1: jedzie z pradem na stojaco
var _hump := 0.0             # px garbu na nierownym podlozu
var _t := 0.0
var _phase := 0.0            # faza chodu 0..1
var _paddle := 0.0
var _paddle_rate := 1.0
var _breath := 0.0           # faza kolysania tulowia, 2 razy wolniejsza od krokow
var _shape_t := 0.0
var _rolling := false
var _flow := 0.0            # 0 stoi, 1 idzie: sila fali tulowia
var _moved := Vector2.ZERO    # przesuniecie ciala w tej klatce
var _speed := 0.0            # wygladzona predkosc wzdluz podloza
var _sq := 0.0               # ugiecie nog: ladowanie, mlaski pedzla
var _sq_v := 0.0
var _sq_back := 0.0         # to samo dla zadu, chwile pozniej: laduje przod, potem tyl
var _slow := 0.0            # wolniej wygladzona predkosc: roznica = ruszanie albo hamowanie
var _pull := 0.0            # > 0 rusza: przod wyciaga sie pierwszy, < 0 staje: zad dochodzi
var _lag := 0.0              # bezwladnosc zawartosci brzucha i ladunku, px
var _lag_v := 0.0
var _gut := Color(0, 0, 0, 0)
var _last_center := Vector2.INF
var _origin := Vector2.ZERO  # srodek ciala w swiecie, ulamkowy
var _canvas := Vector2.ZERO  # ten sam punkt na siatce pikseli
var _spine := PackedVector2Array()  # wzgledem _origin
var _shape := PackedVector2Array()  # to samo, ale trzymane do wyraznej zmiany podloza
var _curl_shown := 0.0        # zwiniecie i stanie deba takze z podgladu w panelu
var _rear_shown := 0.0
var line := PackedVector2Array()    # os ciala jak do chodu, zanim zwrot ustawi odcinki pod katem
var _legs: Array[Leg] = []


class Leg:
	var k := 0               # 0 tyl .. 3 przod
	var far := false
	var pos := Vector2.ZERO  # punkt chwytu w swiecie
	var from := Vector2.ZERO
	var swing := -1.0        # -1 = stoi, 0..1 = w kroku
	var was_swing := false
	var fits := false        # po postawieniu noga siegala do ziemi
	var yaw := Vector2.RIGHT # kat tulowia przy tej nodze (cos, sin)
	var face := 1.0
	var pick := 0.0          # przesuniecie kroku na miejsce, do ktorego noga siega

	func trade(o: Leg) -> void:
		var a := [pos, from, swing, was_swing, fits, pick]
		pos = o.pos
		from = o.from
		swing = o.swing
		was_swing = o.was_swing
		fits = o.fits
		pick = o.pick
		o.pos = a[0]
		o.from = a[1]
		o.swing = a[2]
		o.was_swing = a[3]
		o.fits = a[4]
		o.pick = a[5]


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
	_shape.resize(TardigradeBody.N)
	_yaw.resize(TardigradeBody.N)
	_along.resize(TardigradeBody.N)
	line.resize(TardigradeBody.N)
	_face_now()
	EventBus.belly_synced.connect(func(whose: int, _c: Color) -> void:
		if _player != null and whose == _player.slot:
			_refresh_belly_orbs(true))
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
	_sq_back = 0.0
	_slow = 0.0
	_pull = 0.0
	_lag = 0.0
	_lag_v = 0.0
	_roll = 0.0
	_pierce_t = 0.0
	_face_now()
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

## Dokad patrzy cialo na rysunku wzdluz podloza (+1 / -1).
func heading() -> float:
	return _drawn_face


var _flipping := false


## Przewrot z sufitu na nogi: od polowy obrotu lewo i prawo sa zamienione, wiec cialo skreca w locie.
func start_flip() -> void:
	_flipping = true
	set_face(-face)


## Os ciala obraca sie razem z przewrotem, zamiast go gonic.
func add_flip(angle: float, more: bool) -> void:
	_flipping = more
	for i in TardigradeBody.N:
		_spine[i] = _spine[6] + (_spine[i] - _spine[6]).rotated(angle) if i != 6 else _spine[6]


func set_facing(dir: Vector2) -> void:
	if _flipping:
		return
	var a := dir.dot(SurfacePath.tangent(surface_normal()))
	if absf(a) <= 0.25 * dir.length() or absf(a) < 0.05:
		return
	set_face(signf(a))


func set_face(s: float) -> void:
	if s != face:
		face = s
		_turn_t = 0.0 # takze gdy obrocila sie dopiero glowa: wraca plynnie


func _yaw_goal() -> float:
	return 0.0 if face > 0.0 else 1.0


## Bez obrotu: cale cialo od razu patrzy tam, gdzie face.
func _face_now() -> void:
	_yaw.fill(_yaw_goal())
	_turn_t = 1.0
	_drawn_face = face


func turning() -> bool:
	return _turn_t < 1.0


## Glowa obraca sie pierwsza i ciagnie za soba reszte, odcinek po odcinku. Zmiana zdania w polowie
## zawraca sama glowe: zad nie zdazyl sie ruszyc.
func _update_turn(delta: float) -> void:
	var F: FeelTuning = Tuning.feel
	var last := TardigradeBody.N - 1
	if _debug == &"turn":
		var q := _shot(&"turn", _turn_time() * (1.0 + F.turn_lag), 0.0, false)
		for i in TardigradeBody.N:
			_yaw[i] = clampf(q * (1.0 + F.turn_lag) - F.turn_lag * float(last - i) / float(last), 0.0, 1.0)
			if face < 0.0:
				_yaw[i] = 1.0 - _yaw[i]
		_turn_t = minf(q, 0.99)
	elif turning():
		if _curl > 0.5:
			_face_now()
		else:
			var goal := _yaw_goal()
			var step := delta / _turn_time()
			var gap := F.turn_lag / float(last)
			var there := _yaw[last] == goal
			_yaw[last] = move_toward(_yaw[last], goal, step)
			for i in range(last - 1, -1, -1):
				if there:
					_yaw[i] = move_toward(_yaw[i], goal, step)
				_yaw[i] = clampf(_yaw[i], _yaw[i + 1] - gap, _yaw[i + 1] + gap)
			_turn_t = 1.0 if _yaw[0] == goal and _yaw[last] == goal else minf(0.99, 1.0 - absf(goal - _yaw[0]))
	var now := 1.0 if _yaw[6] < 0.5 else -1.0
	if now != _drawn_face:
		# os liczymy od ogona do pyska: srodek minal pol obrotu, wiec konce zamieniaja sie miejscami
		_drawn_face = now
		_spine.reverse()
		_shape.reverse()


func _turn_time() -> float:
	var F: FeelTuning = Tuning.feel
	return lerpf(F.turn_time, F.turn_time_run, clampf(absf(_speed) / F.turn_run_speed, 0.0, 1.0))


## Kat odcinka u: (cos, sin). (1, 0) wzdluz stycznej, (0, 1) pyskiem do widza.
func _yaw_at(u: float) -> Vector2:
	var x := clampf(u, 0.0, 1.0) * float(TardigradeBody.N - 1)
	var i := mini(int(x), TardigradeBody.N - 2)
	return Vector2.from_angle(PI * smoothstep(0.0, 1.0, lerpf(_yaw[i], _yaw[i + 1], x - float(i))))


## Miejsce na ciele (px od srodka do pyska) -> px wzdluz podloza po obrocie.
func _turned(along: float) -> float:
	if not turning():
		return along * _drawn_face
	var half := LEN * 0.5
	var x := (clampf(along, -half, half) / LEN + 0.5) * float(TardigradeBody.N - 1)
	var i := mini(int(x), TardigradeBody.N - 2)
	return lerpf(_along[i], _along[i + 1], x - float(i)) + (along - clampf(along, -half, half)) * _yaw_at(along / LEN + 0.5).x


## Zwrot: uklada os na tej samej linii podloza, ale kazdy odcinek pod wlasnym katem.
func _pose_turn(length: float) -> void:
	var last := TardigradeBody.N - 1
	line = body.spine.duplicate()
	body.turning = turning()
	var seg := LEN / float(last)
	_along[6] = 0.0
	body.depth[6] = 0.0
	for i in TardigradeBody.N:
		body.yaw[i] = _yaw_at(float(i) / float(last))
	for i in range(7, TardigradeBody.N):
		var d := (body.yaw[i] + body.yaw[i - 1]) * 0.5 * seg
		_along[i] = _along[i - 1] + d.x
		body.depth[i] = body.depth[i - 1] + d.y
	for i in range(5, -1, -1):
		var d := (body.yaw[i] + body.yaw[i + 1]) * 0.5 * seg
		_along[i] = _along[i + 1] - d.x
		body.depth[i] = body.depth[i + 1] - d.y
	if not body.turning:
		return
	for i in TardigradeBody.N:
		var x := _along[i] * _drawn_face / LEN * float(last) + 6.0
		var k := clampi(int(floorf(x)), 0, last - 1)
		var a := maxi(k - 1, 0)
		var b := mini(k + 2, last)
		var dir := (line[b] - line[a]).normalized()
		body.ups[i] = Vector2(dir.y, -dir.x) * _drawn_face
		body.spine[i] = line[k] + (line[k + 1] - line[k]) * (x - float(k))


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


## Poza dla kolegi z sieci.
func mode_name() -> StringName:
	return &"pierce" if _pierce_t > 0.0 else _mode


func curl_target() -> float:
	return _curl_target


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


## Predkosc (px/s) i wysokosc (px) upadku, ktory sie wlasnie skonczyl.
func notify_landed(impact_speed: float, height: float) -> void:
	var F: FeelTuning = Tuning.feel
	if impact_speed >= F.land_squash_speed:
		var k := clampf(inverse_lerp(F.land_squash_min_height, F.land_squash_full_height, height), 0.0, 1.0)
		add_squash_impulse(-lerpf(0.35, 1.8, k))


## Trzeci kes z rzedu: brzuch na chwile jasnieje.
func flash_belly() -> void:
	_orbs.flash = 1.0


## Dodatnie = tulow podskakuje na nogach, ujemne = przysiada. Ksztalt ciala sie nie zmienia.
func add_squash_impulse(amount: float) -> void:
	_sq_v += amount


## Droga beczulki po ziemi w px (znak = kierunek).
func add_roll(distance: float) -> void:
	_roll += distance / 6.5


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


var _hollow_t := 0.0
var _floor_n := Vector2.ZERO  # podloga pod cialem w czasie siegania, ZERO = brak
var _floor_at := Vector2.ZERO


func _update_path() -> void:
	if _player == null:
		_path.flat(global_position, Vector2.UP)
		return
	var center := _player.global_position + Vector2(0.0, CENTER_Y)
	var n := _player.cling_normal if _player.is_wall_climbing else Vector2.UP
	var free := _mode == &"swim" or _falling or _flipping or (_player.is_wall_climbing and _player.is_stretching)
	_hollow_t = maxf(0.0, _hollow_t - get_physics_process_delta_time())
	if not free and _player.is_inside_tree() \
			and _path.trace(_player.get_world_2d().direct_space_state, [_player.get_rid()], center, n):
		if _path_folds(n):
			_hollow_t = HOLLOW_HOLD
		if _hollow_t <= 0.0:
			return
		# ciasne zaglebienie: cialo lezy prosto na dnie (albo wzdluz sciany, ktorej sie trzyma)
		var at := center - n * RIDE if _player.is_wall_climbing else _player.global_position
		_path.flat(at, n)
		_path.hit = true
		return
	_path.flat(center - surface_normal_free() * RIDE, surface_normal_free())
	_floor_n = Vector2.ZERO
	if (_reaching() or _flipping) and _player.is_inside_tree():
		var q := PhysicsRayQueryParameters2D.create(center, center + Vector2.DOWN * FLOOR_FIND, SurfacePath.MASK, [_player.get_rid()])
		var h := _player.get_world_2d().direct_space_state.intersect_ray(q)
		if not h.is_empty() and (h.normal as Vector2).y < -0.5:
			_floor_n = h.normal
			_floor_at = h.position


## Siegniecie z ziemi: cialo wygina sie od podlogi w gore, a nie lezy w niej prosto w strone chwytu.
func _over_floor(p: PackedVector2Array) -> void:
	if _reaching():
		# pysk opiera sie o sciane przy chwycie, a nie wchodzi w nia
		var rn := _player.reach_normal
		for i in range(7, TardigradeBody.N):
			var d := p[i] + _origin - _player.reach_hold
			var deep := NOSE - d.dot(rn)
			if deep > 0.0 and absf(d.dot(rn.orthogonal())) < NOSE_NEAR:
				p[i] += rn * deep
	if _floor_n == Vector2.ZERO:
		return
	for i in TardigradeBody.N:
		var low := FLOOR_RIDE - (p[i] + _origin - _floor_at).dot(_floor_n)
		if low > 0.0:
			p[i] += _floor_n * low


## Linia podloza pod cialem sklada sie (szczelina, ciasny dolek): konce tulowia wypadaja obok siebie,
## os nie ma kierunku i rysunek krecilby sie w kolko. n: normalna, na ktorej cialo powinno lezec.
func _path_folds(n: Vector2) -> bool:
	var half := LEN * 0.5
	var lo := 0.0
	var hi := 0.0
	var prev := _path.normal_at(-half)
	var turn := n.angle_to(prev)
	lo = turn
	hi = turn
	for i in range(1, 9):
		var next := _path.normal_at(-half + LEN * i / 8.0)
		turn += prev.angle_to(next)
		prev = next
		lo = minf(lo, turn)
		hi = maxf(hi, turn)
	# zakret o wiecej niz MAX_WRAP w obrebie ciala albo podloze "do gory nogami" wzgledem n
	if hi - lo > MAX_WRAP or (not _player.is_wall_climbing and maxf(-lo, hi) > PI * 0.75):
		return true
	return _path.at(-half).distance_to(_path.at(half)) < LEN * MIN_CHORD


func surface_normal_free() -> Vector2:
	var rot := _player.visual_root.rotation if _player != null and _player.visual_root != null else 0.0
	return Vector2.UP.rotated(rot)


func _locate() -> void:
	if _player == null:
		_origin = global_position + Vector2(0.0, -RIDE)
	else:
		_origin = _player.global_position + _player.visual_lag() + Vector2(0.0, CENTER_Y)
	# rysunek przeskakuje o piksel dopiero po wyraznym przesunieciu, wiec nie drga na granicy pikseli
	var off := _origin - _canvas
	if absf(off.x) > SNAP:
		_canvas.x = roundf(_origin.x)
	if absf(off.y) > SNAP:
		_canvas.y = roundf(_origin.y)


## Piksel, na ktorym stoi rysunek w tej klatce. Kamera przeskakuje razem z nim.
func draw_anchor() -> Vector2:
	_locate()
	return _canvas


## O ile (ulamek piksela) prawdziwe miejsce postaci odstaje od rysunku na siatce.
func draw_remainder() -> Vector2:
	return _origin - _canvas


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
	_moved = moved
	_update_timers(delta)
	_update_springs(delta, moved)
	_update_gait(delta, moved)
	_pose_spine(1.0 - exp(-(Tuning.feel.reach_pose_rate if _reaching() else 12.0) * delta))
	_pose_legs(delta)
	_flush()
	back_load.show_amount = (1.0 - smoothstep(0.0, 0.22, maxf(_curl, _curl_target)))
	back_load.update_load(_back_point, _lag, delta)
	_update_belly_orbs(delta)


func _update_timers(delta: float) -> void:
	_pierce_t = maxf(0.0, _pierce_t - delta)
	_update_turn(delta)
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
	_steep = move_toward(_steep, smoothstep(-0.9, -0.5, surface_normal().y) if _path.hit else 0.0, delta * 4.0)
	var riding := _player != null and _player.slide != null and _player.slide.riding and not _player.is_wall_climbing and _curl <= 0.0
	_glide = move_toward(_glide, 1.0 if riding else 0.0, delta * Tuning.extras.slide_pose_rate)
	_hang = move_toward(_hang, 1.0 if _reaching() else 0.0, delta * 4.0)
	_update_hump(delta)
	_reach = move_toward(_reach, 1.0 if _edge_reach and _mode == &"idle" else 0.0, delta * 3.0)
	var air := false
	if _player != null and not _player.is_wall_climbing and _mode != &"swim":
		air = not _player.grounded() and _player.velocity.y > fall_speed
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


## Lekki garb na nierownosciach: tylko rysunek, narasta i opada powoli, zeby nie drzal.
func _update_hump(delta: float) -> void:
	var want := 0.0
	if _mode == &"crawl" and _path.hit and _path.pts.size() > 2 and absf(_speed) > 2.0:
		var a := _path.at(-9.0)
		var b := _path.at(9.0)
		var up := (b - a).orthogonal().normalized()
		var dev := 0.0
		for s: float in [-4.5, 0.0, 4.5]:
			dev = maxf(dev, absf((_path.at(s) - a.lerp(b, (s + 9.0) / 18.0)).dot(up)))
		want = clampf(dev - 0.6, 0.0, Tuning.feel.crawl_hump_px)
	_hump = lerpf(_hump, want, 1.0 - exp(-4.0 * delta))


func _play_oneshot(anim_name: StringName) -> void:
	_oneshot = anim_name
	_oneshot_t = 0.0


func _update_springs(delta: float, moved: Vector2) -> void:
	_sq_v += (-140.0 * _sq - 14.0 * _sq_v) * delta
	_sq = clampf(_sq + _sq_v * delta, -0.10, 0.10)
	var v := moved.dot(SurfacePath.tangent(surface_normal())) / maxf(delta, 0.001)
	var prev := _speed
	_speed = lerpf(_speed, v, 1.0 - exp(-14.0 * delta))
	var F: FeelTuning = Tuning.feel
	_sq_back = lerpf(_sq_back, _sq, 1.0 - exp(-delta / maxf(0.001, F.land_rear_delay)))
	_slow = lerpf(_slow, _speed, 1.0 - exp(-delta / maxf(0.001, F.start_pull_time)))
	var gain := (absf(_speed) - absf(_slow)) / F.start_pull_speed
	_pull = 0.0 if turning() or _mode != &"crawl" and _mode != &"idle" else clampf(gain, -1.0, 1.0)
	_lag_v += clampf(-(_speed - prev) * _drawn_face * 0.5, -6.0, 6.0) + (-65.0 * _lag - 10.0 * _lag_v) * delta
	_lag = clampf(_lag + _lag_v * delta, -1.0, 1.0)


func _update_gait(delta: float, moved: Vector2) -> void:
	var anim := current_anim()
	var before := _phase
	if _debug == &"crawl":
		_phase = fposmod(_phase + delta * 22.0 / CYCLE, 1.0)
	elif _anchored() and _glide < 0.5: # w slizgu nogi nie licza krokow
		_phase = fposmod(_phase + moved.dot(SurfacePath.tangent(surface_normal())) * _drawn_face / CYCLE, 1.0)
	_breath = fposmod(_breath + (fposmod(_phase - before + 0.5, 1.0) - 0.5) * 0.5, 1.0)
	var rate := 1.6
	if anim == &"fall":
		rate = 3.6
	elif _player != null:
		rate = clampf(_player.velocity.length() / 9.0, 0.7, 2.6)
	_paddle_rate = lerpf(_paddle_rate, rate, 1.0 - exp(-8.0 * delta))
	_paddle = fposmod(_paddle + delta * _paddle_rate, 1.0)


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
	var pierce := _shot(&"pierce", _pierce_len, _pierce_len - _pierce_t, _pierce_t > 0.0)
	var rear := _shot(&"rear_up", 1.9, _oneshot_t, _oneshot == &"rear_up")
	_curl_shown = curl
	_rear_shown = smoothstep(0.0, 0.25, rear) - smoothstep(0.72, 1.0, rear) if rear >= 0.0 else 0.0
	var wake := _shot(&"rehydrate", 1.1, _oneshot_t, _oneshot == &"rehydrate")
	var moving := 0.0
	if anim == &"crawl" and _glide <= 0.0:
		moving = 1.0 if _debug == &"crawl" else clampf(absf(_speed) / 10.0, 0.0, 1.0)
	var swim := anim == &"swim" or anim == &"fall"
	var length := LEN
	length *= 1.0 + 0.16 * _hang
	length += _pull * Tuning.feel.start_pull_px
	length *= 1.0 + 0.10 * _bump(pierce)
	length = lerpf(length, TUN_LEN, smoothstep(0.0, 1.0, curl))
	body.puff = 1.0 - 0.14 * _dry + (0.05 * sin(wake * 40.0) if wake >= 0.0 else 0.0)
	body.tun = smoothstep(0.35, 1.0, curl)
	# oddech: cale cialo osiada o 1 px, rysunek sie nie rozciaga
	var ride := lerpf(RIDE - (0.9 * smoothstep(0.35, 0.65, 0.5 + 0.5 * sin(_t * 1.9)) if moving < 0.1 and anim == &"idle" else 0.0), 6.5, smoothstep(0.2, 1.0, curl)) + _sq * 14.0 - 2.2 * _dry - HUG * _steep
	var s0 := _s0() + absf(_pull) * Tuning.feel.start_pull_px * 0.5 * _drawn_face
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
				for o: float in [-7.5, -2.5, 2.5, 7.5]:
					c += _path.at(s + o)
					n += _path.normal_at(s + o)
				n = n.normalized() if n.length_squared() > 0.01 else _path.normal_at(s)
				var lift := ride
				var fr := maxf(0.0, t - 0.05) / 0.45
				lift += pow(t + 0.5, 1.5) * 5.5 * _rear_shown * (1.0 + 0.12 * sin(_t * 9.0))
				lift -= fr * fr * 2.6 * _reach
				lift -= Tuning.extras.slide_crouch_px * _glide
				lift -= fr * 1.6 * _bump(pierce)
				lift += (_sq_back - _sq) * 14.0 * (0.5 - t)
				lift += _hump * sin(PI * clampf(t + 0.5, 0.0, 1.0))
				target[i] = c * 0.25 + n * lerpf(lift, ride, smoothstep(0.0, 0.8, curl)) - _origin
			var l := 0.0
			for i in range(1, TardigradeBody.N):
				l += target[i].distance_to(target[i - 1])
			stretch = clampf(stretch * length / maxf(1.0, l), 0.6, 1.5)
		_smooth_axis(target)
		if curl < 0.1:
			_hold_angle(target)
		_straighten(target, length)
	else:
		var n := surface_normal_free()
		var f := SurfacePath.tangent(n) * _drawn_face
		for i in TardigradeBody.N:
			var t := float(i) / 12.0 - 0.5
			var wave := (sin(TAU * (_paddle - t * 0.8)) * 0.7 * absf(t) * 2.0 * (1.0 - _glide)) if swim else 0.0
			target[i] = f * t * length + n * (0.4 - 1.6 * t * t + wave)
		_over_floor(target)
	if curl > 0.6:
		# beczulka toczy sie wokol wlasnego srodka w 8 krokach
		var mid := target[6]
		for i in TardigradeBody.N:
			target[i] = mid + (target[i] - mid).rotated(snappedf(_roll, TAU / Tuning.feel.tun_roll_steps))
		follow = 1.0
	if follow < 1.0:
		# podloze nagle pod innym katem (rog, chwyt, spadek): cialo obraca sie, a nie przeskakuje
		var was := _spine[12] - _spine[0]
		var want := target[12] - target[0]
		var off := was.angle_to(want)
		# krotka cieciwa nie ma wiarygodnego kata: obracanie wedlug niej krecilo cialem w kolko
		if absf(off) > MAX_BEND and minf(was.length(), want.length()) > length * MIN_CHORD:
			var mid := target[6]
			for i in TardigradeBody.N:
				target[i] = mid + (target[i] - mid).rotated(signf(off) * MAX_BEND - off)
	if curl < 0.6:
		_limit_bend(target, length)
	var cap := MAX_SHIFT * get_process_delta_time()
	for i in TardigradeBody.N:
		var step := (target[i] - _spine[i]) * follow
		_spine[i] += step if follow >= 1.0 else step.limit_length(cap)
	_settle(follow >= 1.0 or anim != &"crawl" and anim != &"idle")
	if curl < 0.6:
		_limit_bend(body.spine, length)
	# miekki tulow: zad osiada, gdy ostatnia para idzie, potem srodek, na koncu barki z glowa
	_flow = move_toward(_flow, moving if _anchored() and curl < 0.1 and not turning() else 0.0, get_process_delta_time() * 5.0)
	for k in 3:
		body.sway[k] = -1.0 if _flow > 0.4 and _breath > FLOW_LOW[k].x and _breath < FLOW_LOW[k].y else 0.0
	body.side = _drawn_face
	_pose_turn(length)
	body.mat.set_shader_parameter(&"stylet", 3.4 * _bump(pierce))
	body.mat.set_shader_parameter(&"dry", _dry)


## Obrys nie mieni sie na kazdej grudce: stoi, az podloze odejdzie o SETTLE px, i wtedy zmienia sie raz.
func _settle(now: bool) -> void:
	var far := 0.0
	for i in TardigradeBody.N:
		far = maxf(far, _shape[i].distance_to(_spine[i]))
	# prawdziwy obrot (rog, zbocze, chwyt) idzie plynnie, klatka po klatce; czekanie robilo z niego skoki
	var turned := absf((_shape[12] - _shape[0]).angle_to(_spine[12] - _spine[0]))
	# kto pcha w miejscu, ten drobno drzy: wtedy prog jest wyzszy
	_rolling = turned > (ROLL_STOP if _rolling else ROLL_START if absf(_slow) > WALK_SPEED else ROLL_START * 2.0)
	now = now or _rolling
	_shape_t += get_process_delta_time()
	var walks := absf(_slow) > WALK_SPEED
	if now or far > SHAPE_FAR or (far > (SETTLE_WALK if walks else SETTLE) and _shape_t > (SHAPE_HOLD_WALK if walks else SHAPE_HOLD)):
		_shape_t = 0.0
		_shape = _spine.duplicate()
	# srodek osi na pelnym pikselu: inaczej rysunek jest probkowany na krawedziach i pysk sie znieksztalca
	var snap := _shape[6].round() - _shape[6]
	for i in TardigradeBody.N:
		body.spine[i] = _shape[i] + snap


## Linia odsunieta od wkleslego podloza zaweza sie w petle, a skora na niej peka.
## Rzut na krzywa 3. stopnia zostawia luk, siodlo i garb, a usuwa petle.
func _smooth_axis(p: PackedVector2Array) -> void:
	var c: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	for i in TardigradeBody.N:
		var b := _basis(i)
		for k in 4:
			c[k] += p[i] * b[k]
	for k in [2, 3]:
		c[k] *= maxf(0.0, 1.0 - CALM_BEND / maxf(0.001, c[k].length()))
	for i in TardigradeBody.N:
		var b := _basis(i)
		p[i] = c[0] * b[0] + c[1] * b[1] + c[2] * b[2] + c[3] * b[3]


## Drobne nierownosci nie kolysza tulowiem: kat zmienia sie dopiero, gdy podloze wyraznie sie przechyli.
func _hold_angle(p: PackedVector2Array) -> void:
	var a := (p[12] - p[0]).angle()
	var off := angle_difference(_held, a)
	if absf(off) > 0.6:
		_held = a
		_turning = false
		return
	_turning = absf(off) > (0.02 if _turning else CALM_TURN)
	if _turning:
		_held += off * (1.0 - exp(-10.0 * get_process_delta_time()))
	var mid := p[6]
	for i in TardigradeBody.N:
		p[i] = mid + (p[i] - mid).rotated(_held - a)


## Wielomiany ortonormalne na 13 rownych punktach osi (dyskretne Legendre'a).
static func _basis(i: int) -> Vector4:
	var x := float(i) - 6.0
	return Vector4(1.0 / sqrt(13.0), x / sqrt(182.0), (x * x - 14.0) / sqrt(2002.0), (x * x * x - 25.0 * x) / sqrt(20592.0))


## Cialo nie zgina sie mocniej, niz pozwala grubosc grzbietu i brzucha; wierzcholki sa rowno co length / 12.
func _limit_bend(p: PackedVector2Array, length: float) -> void:
	var last := TardigradeBody.N - 1
	var dirs := PackedFloat32Array()
	for i in last:
		dirs.append((p[i + 1] - p[i]).angle())
	var seg := length / float(last)
	var q := PackedVector2Array()
	q.resize(TardigradeBody.N)
	var at := Vector2.ZERO
	var a := dirs[last / 2]
	q[last / 2] = at
	for i in range(last / 2, last):
		a = _bend(a, dirs[i], 1.0)
		at += Vector2.from_angle(a) * seg
		q[i + 1] = at
	at = Vector2.ZERO
	a = dirs[last / 2]
	for i in range(last / 2 - 1, -1, -1):
		a = _bend(a, dirs[i], -1.0)
		at -= Vector2.from_angle(a) * seg
		q[i] = at
	var from := q[last] - q[0]
	var to := p[last] - p[0]
	var rot := from.angle_to(to) if to.length() > length * 0.3 else 0.0
	var cp := Vector2.ZERO
	var cq := Vector2.ZERO
	for i in TardigradeBody.N:
		q[i] = q[i].rotated(rot)
		cp += p[i]
		cq += q[i]
	var shift := ((cp - cq) / float(TardigradeBody.N)).lerp((p[0] + p[last] - q[0] - q[last]) * 0.5, 0.5)
	for i in TardigradeBody.N:
		p[i] = q[i] + shift


func _bend(a: float, want: float, way: float) -> float:
	var d := angle_difference(a, want) * _drawn_face * way
	return a + clampf(d, -BEND_BACK if way > 0.0 else -BEND_BELLY, BEND_BELLY if way > 0.0 else BEND_BACK) * _drawn_face * way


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


func _reaching() -> bool:
	return _player != null and _player.is_wall_climbing and _player.is_stretching


## Siegniecie: tylne nogi zostaja na podlozu, dopoki dosiegna, przednie lapia chwyt.
func _reach_foot(l: Leg, hip: Vector2, up: Vector2, fwd: Vector2, delta: float) -> Vector2:
	l.swing = -1.0
	var leg_len := _leg_reach(l)
	var want := hip - up * 4.6 - fwd * 2.4 # noga zwisa za cialem
	if l.k < 2:
		var held := l.pos - _origin
		if held.distance_to(hip) < HOLD_LEN and (held - hip).dot(up) < 0.0:
			return held
	else:
		var wall := SurfacePath.tangent(_player.reach_normal) * _drawn_face
		var hold := _player.reach_hold + _player.reach_normal * FOOT_H - _origin
		hold += wall * ((1.5 if l.k == 3 else -3.0) - (2.0 if l.far else 0.0))
		var d := hold - hip
		if d.length() <= leg_len:
			want = hold
		else: # jeszcze za daleko: wyciagnieta w strone chwytu, maca
			want = hip + d.normalized() * (leg_len - 1.0) + up * 0.8 * sin(_t * 9.0 + float(l.k) * 1.9 + (2.0 if l.far else 0.0))
	l.pos = l.pos.lerp(want + _origin, 1.0 - exp(-16.0 * delta))
	return l.pos - _origin


func _far_shift(l: Leg) -> float:
	return 0.0 if not l.far else FAR_FRONT if l.k == 3 else FAR_SHIFT


func _foot_s(l: Leg) -> float:
	return _s0() + _turned(FOOT[l.k]) + _far_shift(l) * l.yaw.x + _side_shift(l, FOOT_SIDE)


## Od przodu lapy stoja po obu stronach ciala; bokiem para nachodzi na siebie.
func _side_shift(l: Leg, by: float) -> float:
	return (by if l.far else -by) * l.yaw.y * l.face


func _leg_reach(l: Leg) -> float:
	return 9.5 if l.k == 1 or l.k == 2 else 8.0


## Nad dolkiem noga nie wisi i nie sunie w powietrzu: staje obok, tam, gdzie siega. Szuka najpierw w strone tulowia.
func _reachable(l: Leg, fs: float, hip: Vector2) -> float:
	var inward := -l.face if l.k >= 2 else l.face
	var best := 0.0
	var least := INF
	for o: float in ([0.0, -1.5, 1.0] if l.k == 0 else [0.0, 1.5, -1.5, 3.0]):
		var s := fs + o * inward
		var over := (_path.at(s) + _path.normal_at(s) * FOOT_H).distance_to(hip) - _leg_reach(l) + 1.0
		if over <= 0.0:
			return o * inward
		if over < least - 0.3:
			least = over
			best = o * inward
	return best


func _pose_legs(delta: float) -> void:
	var F: FeelTuning = Tuning.feel
	var anim := current_anim()
	var grip := _anchored() and _curl_shown < 0.3 and anim != &"fall" and anim != &"swim"
	var hide := clampf(1.0 - _curl_shown * 2.4, 0.0, 1.0)
	var rear := _rear_shown
	var spd := absf(_speed)
	var stepping := 0
	for l in _legs:
		stepping += int(l.swing >= 0.0)
		l.yaw = _yaw_at(HIP[l.k] / LEN + 0.5)
	for k in 4:
		# blizsza lapa zostaje tam, gdzie stala, a po pol obrotu jest juz po dalszej stronie
		if signf(_legs[k].yaw.x) != _legs[k].face and _legs[k].yaw.x != 0.0:
			_legs[k].trade(_legs[k + 4])
			for l: Leg in [_legs[k], _legs[k + 4]]:
				l.face = signf(l.yaw.x)
	var turn := turning()
	for i in 8:
		var l := _legs[i]
		var u := clampf((HIP[l.k] + (0.0 if turn else _far_shift(l))) / LEN + 0.5, 0.02, 0.98)
		var up := body.up_at(u)
		var fwd := Vector2(-up.y, up.x) * l.face
		var hip := body.axis_at(u) - up * 1.8
		if turn:
			hip += fwd * l.face * (_far_shift(l) * l.yaw.x + _side_shift(l, HIP_SIDE))
		var foot := Vector2.ZERO
		if _reaching():
			foot = _reach_foot(l, hip, up, fwd, delta)
		elif _glide > 0.4:
			# stoi i jedzie: stopy oparte tam, gdzie w spoczynku, przednie troche do przodu, jakby hamowaly
			var brace := (Tuning.extras.slide_brace_px if l.k >= 2 else 0.0) * _glide
			var stand := hip - up * 5.0 + fwd * brace + _origin
			if grip and _path.pts.size() > 2:
				var ss := _foot_s(l) + brace * l.face
				stand = _path.at(ss) + _path.normal_at(ss) * FOOT_H
			l.pos = (l.pos + _moved).lerp(stand, 1.0 - exp(-18.0 * delta))
			l.swing = -1.0
			foot = l.pos - _origin
		elif grip and _path.pts.size() > 2:
			# dalsza noga idzie razem z blizsza: para nigdy sie nie krzyzuje
			var ph := fposmod(_phase + PHASE[l.k], 1.0)
			var in_swing := ph >= DUTY[l.k]
			var fs := _foot_s(l)
			var v := 22.0 if _debug == &"crawl" else spd
			if l.k == 3:
				fs -= (FRONT_TUCK + (0.8 if l.far else 0.0)) * l.yaw.x * clampf(v / 8.0, 0.0, 1.0)
			elif l.k == 0:
				fs += HIND_TUCK * l.yaw.x * clampf(v / 8.0, 0.0, 1.0)
			var rest := _path.at(fs) + _path.normal_at(fs) * FOOT_H
			var pair := _legs[(i + 4) % 8]
			var gap := l.pos.distance_to(hip + _origin) - _leg_reach(l)
			var off := (l.pos - rest).length()
			if l.swing < 0.0:
				var go := in_swing and not l.was_swing and spd > 2.0
				go = go or off > SLIP_LIMIT or (l.k == 0 and spd > 2.0 and ((l.pos - _origin - hip).dot(fwd) > HIND_AHEAD or (l.pos - _origin - hip).dot(fwd) < -HIND_BEHIND))
				# para rusza razem; noga, ktora przestala siegac, robi krok zamiast sunac nad ziemia
				go = go or (spd > 2.0 and off > 1.5 and ((pair.swing >= 0.0 and pair.swing < 0.2) or (l.fits and gap > 1.0)))
				# po zatrzymaniu nogi po kolei wracaja pod cialo
				go = go or (spd < 2.0 and off > 2.2 and stepping < 2)
				if turn:
					go = stepping < F.turn_steps_at_once and off > F.turn_step_px or gap > -1.0 and off > 1.0 or off > SLIP_LIMIT
				if _debug == &"crawl":
					go = in_swing and not l.was_swing
				if go:
					l.swing = 0.0
					l.from = l.pos
					l.pick = _reachable(l, fs, hip + _origin)
					stepping += 1
			l.was_swing = in_swing
			if l.swing >= 0.0:
				l.swing += delta * maxf(v / ((1.0 - DUTY[l.k]) * CYCLE), F.turn_step_rate if turn else 3.5)
				l.from += _moved # noga w kroku jest juz niesiona przez cialo, nie zostaje za nim
				# stojaca stopa nie jedzie z cialem: cala droga podparcia to krok
				var ahead := CYCLE * DUTY[l.k] * 0.5 * clampf(v / 8.0, 0.0, 1.0) * signf(_speed if _debug == &"" else _drawn_face)
				if turn: # predkosc jeszcze pamieta stary kierunek
					ahead = absf(ahead) * 0.5 * face
				var ts := fs + ahead + l.pick
				var to := _path.at(ts) + _path.normal_at(ts) * FOOT_H
				if l.k == 0 and not turn: # na zgieciu podloza punkt chwytu ucieka pod brzuch: noga staje blizej zadu
					var under := (to - _origin - hip).dot(fwd) - HIND_AHEAD + 0.8
					if under > 0.0:
						ts -= minf(under, 5.0) * l.face
						to = _path.at(ts) + _path.normal_at(ts) * FOOT_H
				var q := minf(l.swing, 1.0)
				# najpierw w gore, potem do przodu, na koncu w dol: stopa nie szoruje po ziemi
				var up_by := smoothstep(-0.05, 0.2, q) - smoothstep(0.75, 1.0, q)
				l.pos = l.from.lerp(to, smoothstep(0.0, 0.95, q)) + _path.normal_at(ts) * (HIND_LIFT if l.k == 0 else LIFT) * up_by
				if l.swing >= 1.0:
					l.pos = to
					l.fits = to.distance_to(hip + _origin) < _leg_reach(l) + 0.5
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
			# plynnie z chwytu w wioslowanie; w spadaniu nogi zostaja troche w tyle
			l.pos = l.pos.lerp(want + _origin, 1.0 - exp(-20.0 * delta))
			l.swing = -1.0
			foot = l.pos - _origin
		# stopa na siatce swiata: stojaca noga nie drga, gdy cialo plynie
		foot = (foot + _origin).floor() + Vector2(0.5, 0.5) - _canvas
		# w ciasnym rogu punkt chwytu bywa za grzbietem: noga nie przechodzi w poprzek ciala
		var below := (foot - hip).dot(-up)
		if below < 1.5:
			foot -= up * (1.5 - below)
		var d := foot - hip
		var reach := minf(_leg_reach(l), TURN_REACH) if turn else _leg_reach(l)
		if d.length() > reach:
			foot = hip + d.normalized() * reach
		if not _reaching():
			d = foot - hip
			var out := d.angle_to(-up)
			var stop := LEAN_HIND if l.k == 0 else LEAN_STOP
			if absf(out) > stop:
				foot = hip + d.rotated(out - signf(out) * stop)
		if l.far:
			foot += up * 0.9
		foot = hip.lerp(foot, hide)
		var rest := TardigradeBody.LEG_REST[l.k]
		var slide := (foot - hip).dot(fwd) - (rest.z - rest.x)
		slide = clampf(slide * SLIDE_PART, -SLIDE, SLIDE) * hide
		hip += fwd * slide
		body.legs[i] = Vector4(hip.x, hip.y, foot.x, foot.y)
		# pochylenie nogi bierze na siebie rysunek, dopiero duzy skret obraca cala noge
		var lean := atan2((foot - hip).dot(fwd), maxf((foot - hip).dot(-up), 0.1)) - atan2(rest.z - rest.x, rest.w - rest.y)
		var turn_by := signf(lean) * maxf(0.0, absf(lean) - 0.75)
		var toe := fwd * cos(turn_by) + up * sin(turn_by)
		body.leg_dir[i] = Vector4(toe.x, toe.y, hide, l.face)
		if turn:
			body.leg_depth[i] = Vector2(_depth_at(u) + (-LEG_FRONT if l.far else LEG_FRONT) * absf(l.yaw.x), 1.0 if l.far and absf(l.yaw.x) > TURN_SHADE else 0.0)


func _depth_at(u: float) -> float:
	var x := clampf(u, 0.0, 1.0) * float(TardigradeBody.N - 1)
	var i := mini(int(x), TardigradeBody.N - 2)
	return lerpf(body.depth[i], body.depth[i + 1], x - float(i))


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
	for f in GameState.bellies[_player.slot if _player != null else 0]:
		cols.append(GameState.food_color(f))
	if pop and cols.size() > _orbs.colors.size():
		_orbs.pop = 1.0
	_orbs.colors = cols


func _update_belly_orbs(delta: float) -> void:
	_orbs.visible = _player != null and not turning() and not _orbs.colors.is_empty() and _curl < 0.1 and not _dehydrated
	if not _orbs.visible:
		return
	_orbs.pop = maxf(0.0, _orbs.pop - delta * 3.0)
	_orbs.flash = maxf(0.0, _orbs.flash - delta * 2.5)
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
	var flash := 0.0

	func _draw() -> void:
		for i in mini(colors.size(), spots.size()):
			var p := (spots[i] - Vector2.ONE).round()
			var grow := 1.0 if i == colors.size() - 1 and pop > 0.5 else 0.0
			draw_rect(Rect2(p - Vector2(grow, grow), Vector2.ONE * (2.0 + grow * 2.0)), colors[i])
			draw_rect(Rect2(p, Vector2.ONE), colors[i].lightened(0.55))
			if flash > 0.0:
				draw_rect(Rect2(p - Vector2.ONE, Vector2.ONE * 4.0), Color(1.0, 0.96, 0.75, flash * 0.6))
