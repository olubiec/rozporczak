class_name Player
extends CharacterBody2D

@export_group("Movement")
## ~2.4x a real tardigrade (0.235 body lengths/s): see docs/research/NIESPORCZAK_REFERENCJE.md
@export var crawl_speed: float = 22.0
@export var crawl_accel: float = 180.0
@export var crawl_friction: float = 210.0
## Exponential response (1/s): soft, gooey start and stop instead of linear ramps.
@export var crawl_response: float = 6.5
@export var crawl_brake: float = 9.0
@export var climb_speed: float = 18.0
@export var swim_speed: float = 54.0
@export var swim_accel: float = 155.0
@export var swim_drag: float = 80.0
@export var swim_open_speed: float = 11.0
@export var swim_open_accel: float = 38.0
@export var swim_open_drag: float = 24.0
@export var swim_grip_speed: float = 17.0
@export var swim_grip_accel: float = 120.0
@export var swim_grip_drag: float = 95.0
@export var swim_grip_radius: float = 14.0
@export var surface_tension_delay: float = 0.28
@export var surface_tension_speed_mult: float = 0.30
@export var gravity: float = 280.0
@export var max_fall_speed: float = 240.0

@export_group("Tun & Curling")
@export var curl_duration: float = 1.5
@export var tun_roll_gravity: float = 0.55
@export var tun_roll_friction: float = 26.0
@export var tun_max_roll_speed: float = 60.0

@export_group("Biology & Hydration")
@export var max_hydration: float = 100.0
@export var water_regen_rate: float = 25.0
@export var air_drain_rate: float = 1.25
@export var dehydrated_threshold: float = 25.0
@export var dehydrated_speed_multiplier: float = 0.60

const TERRAIN_WORLD_MASK: int = 1

var hydration: float = 100.0
var facing_vec: Vector2 = Vector2.RIGHT
var facing_left: bool = false
var facing_cardinal: StringName = &"side"
var spawn_position: Vector2 = Vector2.ZERO
var current_water_zones: Array[Area2D] = []
var current_exposure_zones: Array[Area2D] = []
var current_interactables: Array[Area2D] = []
var surface_tension_timer: float = 0.0
var is_water_gripping: bool = false
var is_wall_climbing: bool = false
## Normalna powierzchni, ktorej trzymaja sie pazury (sciana, sufit); wazna, gdy is_wall_climbing.
var cling_normal: Vector2 = Vector2.UP
## Siegniecie w powietrzu do chwytu nad glowa.
var is_stretching: bool = false
## Siega ze sciany na sciane (trwa, poki gracz trzyma kierunek od sciany).
var is_bridging: bool = false
var _bridge_t: float = 0.0
## Chwyt, do ktorego siega (swiat), i normalna sciany w tym miejscu; wazne, gdy is_stretching.
var reach_hold: Vector2 = Vector2.ZERO
var reach_normal: Vector2 = Vector2.UP
var _reach_time: float = 0.0
var _reach_best: float = INF      # najblizej chwytu i ile s temu: bez postepu odpuszcza
var _reach_still: float = 0.0
var _reach_from := Vector2.INF    # chwyt, z ktorego sie odbil: przerwane siegniecie wraca do niego
var _reach_from_n := Vector2.ZERO
var _push_off_t: float = 0.0       # s pchania od podloza; dopiero po cling_release_s pazury puszczaja
var _cling_edge := Vector2.ZERO    # klawisz, z ktorym zszedl za krawedz: ten nie jest puszczaniem
var _reach_block: float = 0.0
var _last_reach_side: float = 0.0
var _reach_side_lock: float = 0.0
var _crevice_switch_cd: float = 0.0
var _edge_at := Vector2.INF # gdzie, z jakim klawiszem i ile razy schodzil za krawedz
var _edge_want := Vector2.ZERO
var _edge_n := 0
## Chwyt utrzymany na czas nakluwania.
var cling_hold: bool = false
var _surface := SurfacePath.new()
var _cling_travel: float = 0.0
var _cling_want: Vector2 = Vector2.ZERO # wejscie, przy ktorym wybrano kierunek wspinania
var _cling_stuck: float = 0.0
var _cling_halt: bool = false
var _cling_mark: Vector2 = Vector2.INF # skad liczony jest postep wspinania
var _cling_mark_t: float = 0.0
var _cling_mark_want: Vector2 = Vector2.ZERO
var _cling_rest: bool = false
var _wedge_t: float = 0.0
var water_grip_normal: Vector2 = Vector2.UP
var water_grip_point: Vector2 = Vector2.ZERO
var _was_on_floor: bool = true
var _raw_slope_tilt: float = 0.0
var _tilt_at := Vector2.INF
var _tilt_target := 0.0
var _wet_sheen: float = 0.0
## Pedzel (C-02): kopanie i lepienie, ladunek (masa) na grzbiecie.
var brush: Brush
## Splyw rynna (PLAN_MVP 5).
var slide: WaterSlide
var plant_ghost: PlantGhost
var _land_lock: float = 0.0
var _tick_start_pos: Vector2 = Vector2.ZERO
var _last_safe_pos: Vector2 = Vector2.INF
var _safe_timer: float = 0.0
var _path_timer: float = 0.0
var _bury_check: float = 0.0
## 0 = ten, ktorego pokazuje HUD; 1 = drugi gracz (obok albo w sieci).
var slot: int = 0
var controls := PlayerControls.new()
## Chce spac i czeka na kolege (gra we dwoje).
var wants_sleep := false
## Kolega z sieci: ruch i poza przychodza gotowe, wlasne stany stoja.
var puppet: PuppetDriver = null
var _apex_y: float = INF
var _off_floor_t: float = 0.0
var _buffered: StringName = &""
var _buffered_t: float = 0.0

@onready var visual_root: Node2D = $VisualRoot
@onready var shadow_sprite: Sprite2D = $VisualRoot/ShadowSprite
@onready var rig: TardigradeSprite = $VisualRoot/TardigradeSprite
@onready var surface_tension_film: SurfaceTensionFilm = get_node_or_null("SurfaceTensionFilm") as SurfaceTensionFilm
@onready var smooth_camera: SmoothCamera = get_node_or_null("Camera2D") as SmoothCamera
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var tun_shape: CollisionShape2D = $TunShape
@onready var water_detector: Area2D = $WaterDetector
@onready var exposure_detector: Area2D = $ExposureDetector
@onready var interact_detector: Area2D = $InteractDetector
@onready var interaction_pivot: Node2D = $InteractionPivot
@onready var pierce_hitbox: Area2D = $InteractionPivot/PierceHitbox
@onready var surface_drops: CPUParticles2D = $SurfaceDrops
@onready var state_machine: StateMachine = $StateMachine
@onready var crawl_sfx: AudioStreamPlayer = $AudioPlayers/CrawlSFX
@onready var splash_sfx: AudioStreamPlayer = $AudioPlayers/SplashSFX
@onready var pierce_sfx: AudioStreamPlayer = $AudioPlayers/PierceSFX
@onready var curl_sfx: AudioStreamPlayer = $AudioPlayers/CurlSFX
@onready var sense_sfx: AudioStreamPlayer = $AudioPlayers/SenseSFX


func _ready() -> void:
	add_to_group(&"player")
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	floor_max_angle = deg_to_rad(62.0)
	floor_snap_length = 6.0
	floor_constant_speed = true
	floor_stop_on_slope = true
	gravity = float(ProjectSettings.get_setting("physics/2d/default_gravity", 280.0))
	_apply_feel_tuning()
	brush = Brush.new()
	brush.name = "Brush"
	add_child(brush)
	brush.setup(self)
	add_child(SeedlingTuft.new(self))
	plant_ghost = PlantGhost.new(self)
	add_child(plant_ghost)
	add_child(WaterFx.new(self))
	slide = WaterSlide.new(self)
	add_child(slide)
	add_child(LastDrop.new(self))
	add_child(BlockHint.new(self))

	spawn_position = global_position
	if GameState.active_shelter_pos == Vector2.ZERO:
		GameState.set_active_shelter(spawn_position)
	if rig != null:
		rig.setup(self)
		if surface_tension_film != null:
			surface_tension_film.outline_source = rig
	_setup_audio()
	water_detector.area_entered.connect(_on_water_area_entered)
	water_detector.area_exited.connect(_on_water_area_exited)
	exposure_detector.area_entered.connect(_on_exposure_area_entered)
	exposure_detector.area_exited.connect(_on_exposure_area_exited)
	interact_detector.area_entered.connect(_on_interact_area_entered)
	interact_detector.area_exited.connect(_on_interact_area_exited)
	EventBus.belly_synced.connect(func(whose: int, tint: Color) -> void:
		if whose == slot:
			_on_gut_color_changed(tint))
	EventBus.molted.connect(_on_molted)
	EventBus.tun_awakened.connect(func(_id): _apply_boons())
	EventBus.resident_slept.connect(func(_id): _apply_boons())
	EventBus.resident_woke.connect(func(_id): _apply_boons())
	_on_gut_color_changed(GameState.gut_color if slot == 0 else Color(0, 0, 0, 0))
	_apply_traits()

	hydration = max_hydration
	tell(&"hydration_changed", [hydration, max_hydration])
	state_machine.init(self)


## Pelne nawodnienie z plonu. Kolega z sieci ma wilgoc u siebie, wiec dostaje wiadomosc.
func refill() -> void:
	if puppet != null:
		Coop.lan.refill_partner()
		return
	hydration = max_hydration
	tell(&"hydration_changed", [hydration, max_hydration])


## Wiesci dla HUD. HUD jest jeden, wiec drugi gracz mowi osobnym kanalem.
func tell(what: StringName, args: Array = []) -> void:
	if slot == 0:
		EventBus.callv(&"emit_signal", [what] + args)
	else:
		EventBus.partner_told.emit(what, args)


func _unhandled_input(event: InputEvent) -> void:
	GameState.acting = slot
	_take_input(event)
	GameState.acting = 0


func _take_input(event: InputEvent) -> void:
	if controls.just(event, &"sense"):
		Sfx.play(&"sense_pulse", func() -> void:
			if sense_sfx.stream != null:
				sense_sfx.play())
		EventBus.shelter_sense_triggered.emit(GameState.active_shelter_pos)
		_glow_ping()
	_buffer_input(event)
	state_machine.process_input(event)


func _process(delta: float) -> void:
	if puppet == null:
		state_machine.process_frame(delta)
	if not is_in_water() and _wet_sheen > 0.0:
		_wet_sheen = maxf(0.0, _wet_sheen - delta / 1.5)
	if rig != null:
		# pod sufitem i w babelkach cale cialo jest pod woda, a nie do polowy
		var wet := is_in_water()
		rig.set_water_tint(wet, get_water_surface_y() if not wet or open_water_above() else global_position.y - 40.0, _wet_sheen)


## Przesuniecie miedzy pozycja z fizyki a tym, co widac (interpolacja fizyki). Node2D nie udostepnia
## interpolowanej transformacji, a film wody i okruchy musza trafiac w narysowane cialo.
func visual_lag() -> Vector2:
	var d := _tick_start_pos - global_position
	if d.length_squared() > 1024.0:
		return Vector2.ZERO # teleport
	return d * (1.0 - Engine.get_physics_interpolation_fraction())


## Piksel, na ktorym narysowany jest niesporczak (dla kamery).
func draw_anchor() -> Vector2:
	return rig.draw_anchor() if rig != null and rig.is_node_ready() else global_position.round()


func draw_remainder() -> Vector2:
	return rig.draw_remainder() if rig != null and rig.is_node_ready() else Vector2.ZERO


func _physics_process(delta: float) -> void:
	_tick_start_pos = global_position
	if puppet != null:
		puppet.follow(delta)
		return
	GameState.acting = slot
	_tick(delta)
	GameState.acting = 0


func _tick(delta: float) -> void:
	if surface_tension_timer > 0.0:
		surface_tension_timer = maxf(0.0, surface_tension_timer - delta)
	_land_lock = maxf(0.0, _land_lock - delta)
	_reach_block = maxf(0.0, _reach_block - delta)
	_reach_side_lock = maxf(0.0, _reach_side_lock - delta)
	_crevice_switch_cd = maxf(0.0, _crevice_switch_cd - delta)
	_off_floor_t = 0.0 if is_on_floor() else _off_floor_t + delta
	_buffered_t += delta
	var state_name := state_machine.get_state_name()
	if state_name != &"Crawl" and state_name != &"Curling" and state_name != &"Tun":
		_apex_y = global_position.y
	state_machine.process_physics(delta)
	_update_tilt(delta)
	_update_safety(delta)


## Liczby ruchu z Tuning.feel (SPEC §1). Eksporty w scenie zostaja jako awaryjne domyslne.
func _apply_feel_tuning() -> void:
	var F: FeelTuning = Tuning.feel
	crawl_speed = F.crawl_speed
	climb_speed = F.climb_speed
	swim_speed = F.swim_speed
	swim_open_speed = F.swim_open_speed
	swim_grip_speed = F.swim_speed
	gravity = F.gravity
	max_fall_speed = F.max_fall_speed
	surface_tension_delay = F.surface_tension_delay
	air_drain_rate = F.air_drain_rate
	surface_tension_speed_mult = F.water_exit_speed_mult
	floor_max_angle = deg_to_rad(F.climb_max_free_angle_deg)


# --------------------------------------------------------------------------------------
# Wybaczanie wejscia (PLAN_MVP 4.1)
# --------------------------------------------------------------------------------------

## Przycisk wcisniety w trakcie nakluwania nie przepada: czeka input_buffer_s.
func _buffer_input(event: InputEvent) -> void:
	if state_machine.get_state_name() != &"Pierce":
		return
	for action: StringName in [&"pierce", &"interact", &"curl"]:
		if controls.just(event, action):
			_buffered = action
			_buffered_t = 0.0


## Zwraca i kasuje zapamietany przycisk, jesli jest dosc swiezy; inaczej &"".
func take_buffered() -> StringName:
	var a := _buffered
	_buffered = &""
	return a if _buffered_t <= Tuning.feel.input_buffer_s else &""


## Kolega z sieci nie ma wlasnej fizyki, wiec podloze zna z przyslanej pozy.
func grounded() -> bool:
	return puppet.on_floor if puppet != null else is_on_floor()


## Stoi na ziemi albo zszedl z niej przed chwila (laska przy krawedzi).
func floor_recently() -> bool:
	return is_on_floor() or _off_floor_t <= Tuning.feel.edge_grace_s


# --------------------------------------------------------------------------------------
# Bezpieczenstwo: zasypanie (M1-E3), ostatnia bezpieczna pozycja, ubite sciezki (M1-E9)
# --------------------------------------------------------------------------------------

func _terrain_world() -> Node:
	return get_tree().get_first_node_in_group(&"terrain_world")


## Czy cialo jest w materiale: srodek osi ciala i co najmniej jeden bok w gestosci > 0.
func is_buried(at: Vector2 = Vector2.INF) -> bool:
	var w := _terrain_world()
	if w == null:
		return false
	var p := global_position if at == Vector2.INF else at
	# przy chwycie cialo lezy wzdluz sciany, wiec punkty w poziomie wchodza w nia bez zasypania
	if at == Vector2.INF and is_wall_climbing:
		return float(w.density_smooth(p + Vector2(0, -5))) > 0.0
	# srodek wolny, a boki w materiale: waska szczelina, nie zasypanie (wyrzucanie w gore dawalo petle)
	var y := -5.0
	if float(w.density_smooth(p + Vector2(0, y))) <= 0.0:
		return false
	return float(w.density_smooth(p + Vector2(-7, y))) > 0.0 or float(w.density_smooth(p + Vector2(7, y))) > 0.0


func _is_free(p: Vector2) -> bool:
	var w := _terrain_world()
	if w == null:
		return true
	for o: Vector2 in [Vector2(0, -5), Vector2(-9, -5), Vector2(9, -5), Vector2(0, -9), Vector2(-6, -2), Vector2(6, -2)]:
		if float(w.density_smooth(p + o)) > 0.0:
			return false
	return true


## M1-E3: wypycha gracza do najblizszego wolnego miejsca w promieniu unbury_radius (najpierw w gore),
## inaczej do ostatniej bezpiecznej pozycji, a w ostatecznosci do schronu. force: bez sprawdzania.
func unbury(force: bool = false) -> bool:
	var w := _terrain_world()
	if w == null:
		return false
	if not force and not is_buried():
		return false
	var rad := Tuning.feel.unbury_radius
	var best := Vector2.INF
	var r := 2.0
	while r <= rad and best == Vector2.INF:
		for k in 16:
			# kolejnosc: w gore, skosy w gore, boki, w dol
			var a := -PI * 0.5 + (PI / 8.0) * float((k + 1) / 2) * (1.0 if k % 2 == 0 else -1.0)
			var cand := global_position + Vector2(cos(a), sin(a)) * r
			if _is_free(cand):
				best = cand
				break
		r += 2.0
	if best == Vector2.INF and _last_safe_pos != Vector2.INF and _is_free(_last_safe_pos):
		best = _last_safe_pos
	if best == Vector2.INF:
		# ostatecznosc: szukaj w gore az do wolnego miejsca (spawn/schron zasypany na amen)
		var up := global_position
		for _i in 80:
			up.y -= 4.0
			if _is_free(up):
				best = up
				break
	if best == Vector2.INF:
		return false
	# blisko: obraz dojezdza sam, bez skoku kamery
	var far := global_position.distance_to(best) > Tuning.feel.unbury_radius
	global_position = best
	_apex_y = best.y
	velocity = Vector2.ZERO
	reset_physics_interpolation()
	if smooth_camera != null and far:
		smooth_camera.sync_to_target()
	return true


func _update_safety(delta: float) -> void:
	_bury_check -= delta
	if _bury_check <= 0.0:
		_bury_check = 0.1
		if is_buried():
			unbury()
	_safe_timer -= delta
	if _safe_timer <= 0.0 and is_on_floor() and not is_in_water():
		_safe_timer = 0.25
		if _is_free(global_position):
			_last_safe_pos = global_position
	_path_timer -= delta
	if _path_timer <= 0.0 and is_on_floor():
		_path_timer = 0.3
		var w := _terrain_world()
		if w != null and w.has_method(&"visit_path"):
			w.visit_path(global_position + Vector2(0, -4), _current_day())


func _current_day() -> int:
	return GameState.days


func is_on_tamped_path() -> bool:
	var w := _terrain_world()
	return w != null and w.has_method(&"is_tamped") and bool(w.is_tamped(global_position + Vector2(0, -4)))


func apply_gravity(delta: float) -> void:
	velocity.y = minf(max_fall_speed, velocity.y + gravity * delta)


## move_and_slide + ladowanie: ugiecie nog i obloczek.
func soft_move_and_slide() -> void:
	var fall_speed := velocity.y
	var from_y := global_position.y
	move_and_slide()
	var on_floor := is_on_floor()
	_apex_y = minf(_apex_y, global_position.y)
	var still := not on_floor and fall_speed > 10.0 and global_position.y - from_y < 0.05
	_wedge_t = _wedge_t + get_physics_process_delta_time() if still else 0.0
	if on_floor and not _was_on_floor:
		var height := global_position.y - _apex_y
		if rig != null:
			rig.notify_landed(fall_speed, height)
		_land_dust(height)
		# M1-E1: twarde ladowanie nie rani, tylko na chwile przyklei
		if fall_speed > Tuning.feel.land_thud_speed:
			_land_lock = Tuning.feel.land_lock_time
			velocity.x = 0.0
	_was_on_floor = on_floor
	if on_floor:
		_apex_y = global_position.y


## Obloczek w kolorze podloza, tym wiekszy, im wyzszy spadek.
func _land_dust(height: float) -> void:
	var F: FeelTuning = Tuning.feel
	if height < F.land_dust_height:
		return
	var w := _terrain_world()
	var mat := int(w.material_at(global_position + Vector2(0, 3))) if w != null and w.has_method(&"material_at") else WorldGen.MAT_SOFT
	var k := clampf(inverse_lerp(F.land_dust_height, F.land_squash_full_height, height), 0.0, 1.0)
	var col: Color = FeelDirector.CRUMBS[clampi(mat, 0, FeelDirector.CRUMBS.size() - 1)]
	Juice.burst(global_position, col.lightened(0.4), roundi(lerpf(F.land_dust_count_min, F.land_dust_count_max, k)),
			lerpf(F.land_dust_speed_min, F.land_dust_speed_max, k))
	Sfx.play(&"land_hard" if height >= F.land_heavy_height else &"land_soft",
			FeelDirector.play.bind(&"pile", lerpf(-24.0, -14.0, k), 0.15), 0.15)
	if height >= F.land_heavy_height:
		FeelDirector.rumble(0.25, 0.0, 0.12)


## Exponential approach: frame-rate independent, eases into the target speed.
func approach_speed_x(target: float, response: float, delta: float) -> void:
	velocity.x = lerpf(velocity.x, target, 1.0 - exp(-response * delta))
	if absf(velocity.x - target) < 0.5:
		velocity.x = target


## Pochylenie ciala: kat podloza pod nim (ziemia, sciana, sufit). Plywanie i toczenie licza je same.
func _update_tilt(delta: float) -> void:
	var state_name := state_machine.get_state_name()
	if state_name != &"Crawl" and state_name != &"Curling" and state_name != &"Pierce":
		return
	if is_stretching or rig == null:
		return
	if _flip_left != 0.0 and not is_wall_climbing:
		_flip_step(delta) # zaczety przewrot konczy sie takze na ziemi
	elif rig.has_surface() and (is_on_floor() or is_wall_climbing):
		# kat liczony od nowa dopiero po ruszeniu: stojac w zalamaniu promienie trafialy raz w jeden,
		# raz w drugi bok i cialo sie kiwalo
		if global_position.distance_squared_to(_tilt_at) > 0.25:
			_tilt_at = global_position
			_tilt_target = rig.surface_normal().angle() + PI * 0.5
		update_slope_tilt(delta, _tilt_target, 12.0)
	else:
		_tilt_at = Vector2.INF
		if not _flip_step(delta):
			update_slope_tilt(delta, 0.0, 7.0)


var _flip_left := 0.0  # rad do konca przewrotu, ze znakiem
var _flip_rate := 0.0


## Spadek do gory nogami: jeden rowny przewrot na nogi, gotowy przed ladowaniem, zawsze w te sama strone
## (zad pierwszy). Glowa skreca przy tym na druga strone, wiec dalej patrzy tam, dokad szedl.
func _flip_step(delta: float) -> bool:
	var F: FeelTuning = Tuning.feel
	if _flip_left == 0.0:
		if absf(_raw_slope_tilt) < F.flip_from:
			return false
		var way := rig.heading() if absf(_raw_slope_tilt) > PI - 0.5 else -signf(_raw_slope_tilt)
		_flip_left = way * fposmod(-_raw_slope_tilt * way, TAU)
		var hit := SurfacePath._ray(get_world_2d().direct_space_state, [get_rid()], global_position, global_position + Vector2(0.0, 80.0))
		var h: float = 80.0 if hit.is_empty() else maxf(0.0, hit.position.y - global_position.y)
		_flip_rate = absf(_flip_left) / clampf(sqrt(2.0 * h / gravity), F.flip_time_min, F.flip_time_max)
		rig.start_flip()
	var step := signf(_flip_left) * minf(absf(_flip_left), _flip_rate * delta)
	_flip_left -= step
	if absf(_flip_left) < 0.001:
		_flip_left = 0.0
	_raw_slope_tilt = wrapf(_raw_slope_tilt + step, -PI, PI)
	visual_root.rotation = _raw_slope_tilt
	rig.add_flip(step, _flip_left != 0.0)
	return true


## Chwyt pazurami: ruch po dowolnej powierzchni, takze do gory nogami.
## want: wejscie gracza. Zwraca false, gdy chwyt sie skonczyl (ziemia, puszczenie, brak podloza).
func cling_step(delta: float, want: Vector2) -> bool:
	var F: FeelTuning = Tuning.feel
	var center := global_position + Vector2(0.0, -5.0)
	if not _surface.trace(get_world_2d().direct_space_state, [get_rid()], center, cling_normal):
		return false
	var n := _surface.normal_at(0.0)
	var held := cling_normal
	cling_normal = n
	var t := SurfacePath.tangent(n)
	var along := want.dot(t)
	# puszczenie: w dol pod sufitem, w bok od sciany. Trzeba chwile pchac, bo musniecie klawisza to nie decyzja.
	# Z klawiszem w gore nigdy: zaraz zlapalby znowu
	if not want.is_equal_approx(_cling_edge):
		_cling_edge = Vector2.ZERO
	var off := want.y > -0.25 and want.length() > 0.5 and absf(along) < 0.45 and want.dot(n) > 0.6
	_push_off_t = _push_off_t + delta if off and _cling_edge == Vector2.ZERO else 0.0
	if _push_off_t > 0.0:
		if _push_off_t >= F.cling_release_s or _ground_below():
			return false
		velocity = Vector2.ZERO
		return true
	if absf(along) > 0.35:
		# ten sam klawisz nie zawraca: pod nawisem "w gore i w bok" chodziloby tam i z powrotem
		if _cling_travel == 0.0 or not want.is_equal_approx(_cling_want):
			_cling_travel = signf(along)
			_cling_want = want
			_cling_halt = false
		elif along * _cling_travel < 0.0 and not (want.y < -0.25 and n.y < -0.3):
			# powierzchnia zawrocila i dalej szedlby w przeciwna strone niz klawisz: staje i czeka.
			# Przez sam szczyt przechodzi, bo tam zaraz jest ziemia
			_cling_halt = true
	elif want.length() < 0.3:
		_cling_travel = 0.0 # bez klawiszy wisi
	if want.length() < 0.3 or not want.is_equal_approx(_cling_want):
		_cling_halt = false
	# przytrzymany klawisz prowadzi dalej w tym samym kierunku: przez kat, pod sufit, za krawedz
	# schodzac za krawedz patrzy dalej: na samym rogu jest jeszcze plasko i wracalby do chodu
	var ahead := 7.0 if _cling_edge == Vector2.ZERO else 13.0
	if n.y < -F.cling_exit_ny and (_cling_travel == 0.0 or _surface.normal_at(_cling_travel * ahead).y < -F.cling_exit_ny) and (_cling_travel == 0.0 or _ground_below()):
		return false
	if _cling_halt or _cling_no_progress(delta, want):
		# slepy kat: stoi spokojnie zamiast dreptac w miejscu, az gracz zmieni kierunek
		cling_normal = held
		velocity = Vector2.ZERO
		return true
	var spd := climb_speed * get_speed_multiplier() * (F.ceiling_speed_mult if n.y > 0.5 else 1.0)
	var goal := center
	var target := Vector2.ZERO
	if _cling_travel != 0.0:
		var q := _surface.normal_at(_cling_travel * 4.0)
		goal = _surface.at(_cling_travel * 4.0) + q * _cling_support(q)
		if _cling_stuck > 0.12:
			# kapsula zaczepila o wypuklosc: odsun sie od podloza i celuj dalej
			var far := _surface.normal_at(_cling_travel * 9.0)
			goal = _surface.at(_cling_travel * 9.0) + far * (_cling_support(far) + 1.0) + n * 3.0
		elif (goal - center).dot(t * _cling_travel) < 1.2:
			# kat wklesly: cialo stoi, a chwyt przechodzi po luku na nastepna sciane
			var next := _surface.normal_at(_cling_travel * 10.0)
			var turn := held.angle_to(next)
			cling_normal = held.rotated(clampf(turn, -1.0, 1.0) * minf(1.0, spd * delta / 9.0 / maxf(0.05, minf(absf(turn), 1.0))))
			goal = _surface.at(_cling_travel * 10.0) + next * _cling_support(next)
		target = (goal - center).normalized() * spd
		set_facing_vector(t * _cling_travel, _cling_travel)
	else:
		goal = _surface.at(0.0) + n * _cling_support(n)
		target = ((goal - center) * 8.0).limit_length(spd)
	velocity = velocity.lerp(target, 1.0 - exp(-24.0 * delta))
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var before := global_position
	move_and_slide()
	var blocked := _cling_travel != 0.0 and global_position.distance_to(before) < spd * delta * 0.25
	_cling_stuck = minf(0.4, _cling_stuck + delta) if blocked else maxf(0.0, _cling_stuck - delta * 0.5)
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	_was_on_floor = true
	_apex_y = global_position.y
	_off_floor_t = INF # z chwytu nie ma laski krawedzi, inaczej puszczenie lapaloby od nowa
	return true


## Na krawedzi szczeliny chwyt trzyma, az cialo ma pod soba grunt, a nie tylko kant z boku.
func _ground_below() -> bool:
	var col := KinematicCollision2D.new()
	return test_move(global_transform, Vector2(0.0, 3.0), col) and col.get_normal().y < -cos(floor_max_angle)


## Klawisz trzymany, a cialo od cling_rest_time nie przeszlo cling_rest_dist px.
func _cling_no_progress(delta: float, want: Vector2) -> bool:
	if not want.is_equal_approx(_cling_mark_want) or _cling_mark == Vector2.INF or _cling_travel == 0.0:
		_cling_mark_want = want
		_cling_mark = global_position
		_cling_mark_t = 0.0
		_cling_rest = false
	if _cling_rest:
		return true
	_cling_mark_t += delta
	if _cling_mark_t >= Tuning.feel.cling_rest_time:
		_cling_rest = global_position.distance_to(_cling_mark) < Tuning.feel.cling_rest_dist
		_cling_mark = global_position
		_cling_mark_t = 0.0
	return _cling_rest


## Odleglosc srodka kapsuly od powierzchni o normalnej n (kapsula lezy poziomo).
func _cling_support(n: Vector2) -> float:
	return 5.2 + 1.25 * absf(n.x)


func start_cling(n: Vector2, travel: float = 0.0) -> void:
	is_wall_climbing = true
	cling_normal = n
	_cling_travel = travel
	_cling_want = Vector2.ZERO
	_cling_edge = Vector2.ZERO
	_cling_halt = false
	_push_off_t = 0.0
	_cling_stuck = 0.0
	_cling_mark = Vector2.INF
	_cling_rest = false


## Zejscie za krawedz: grunt konczy sie przed pyskiem, a sciana pod nia jest w zasiegu pazurow.
func can_climb_down_edge() -> bool:
	if not floor_recently():
		return false
	var center := global_position + Vector2(0.0, -5.0)
	if not _surface.trace(get_world_2d().direct_space_state, [get_rid()], center, Vector2.UP):
		return false
	var dir := -1.0 if facing_left else 1.0
	# cienka polka ma bok krotszy niz cialo: na 11 px jest juz jej spod, wiec szuka boku po drodze
	for s: float in [11.0, 9.0, 7.0, 5.0]:
		if _surface.normal_at(dir * s).x * dir > 0.6:
			return true
	return false


## Glebokosc pod krawedzia, do ktorej idzie: wiecej niz edge_drop px to przepasc, nie stopien.
func is_drop_ahead(dir: float, ahead: float = 8.0) -> bool:
	if not is_on_floor():
		return false
	var from := global_position + Vector2(dir * ahead, -4.0)
	var space := get_world_2d().direct_space_state
	if not SurfacePath._ray(space, [get_rid()], global_position + Vector2(0.0, -4.0), from).is_empty():
		return false
	var hit := SurfacePath._ray(space, [get_rid()], from, from + Vector2(0.0, 4.0 + Tuning.feel.edge_drop))
	# stok za stromy na chod to tez przepasc: zjechalby po nim
	return hit.is_empty() or hit.normal.x * dir > sin(floor_max_angle)


## Idac przechodzi za krawedz i dalej po scianie w dol, zamiast spasc. want: trzymany klawisz.
func wrap_edge(want: Vector2) -> void:
	start_cling(Vector2.UP, -1.0 if facing_left else 1.0)
	_cling_want = want
	_cling_edge = want


## Zbocze za strome na zwykly chod, ale nie pionowe: w te strone wchodzi samo, bez klawisza w gore.
func detect_steep_ahead(dir: float) -> Dictionary:
	var from := global_position + Vector2(0.0, -4.0)
	var hit := SurfacePath._ray(get_world_2d().direct_space_state, [get_rid()], from, from + Vector2(dir * 9.5, 0.0))
	if hit.is_empty():
		return {}
	var n: Vector2 = hit.normal
	return hit if n.x * dir < 0.0 and n.y > -cos(floor_max_angle) and n.y < -0.2 else {}


## Wisi zaklinowany: nie stoi na ziemi, a mimo to nie spada.
func is_wedged() -> bool:
	return _wedge_t >= Tuning.feel.wedge_time


## Szczelina wezsza od ciala: sciany po obu stronach w zasiegu lap. Zwraca normalne {left, right} albo {}.
func detect_crevice() -> Dictionary:
	var center := global_position + Vector2(0.0, -5.0)
	var side := Tuning.feel.crevice_width * 0.5
	var space := get_world_2d().direct_space_state
	var l := SurfacePath._ray(space, [get_rid()], center, center + Vector2.LEFT * side * 1.5)
	var r := SurfacePath._ray(space, [get_rid()], center, center + Vector2.RIGHT * side * 1.5)
	if l.is_empty() or r.is_empty() or r.position.x - l.position.x > side * 2.0:
		return {}
	# tylko prawdziwe sciany: zbocze, po ktorym da sie isc, to nie szczelina (inaczej w dolku w ksztalcie V
	# niesporczak lapie co takt raz lewy, raz prawy bok i podskakuje)
	var wall_nx := sin(deg_to_rad(Tuning.feel.climb_max_free_angle_deg))
	if l.normal.x < wall_nx or r.normal.x > -wall_nx:
		return {}
	return {"left": l.normal, "right": r.normal}


## TUN: swap the 16x11 crawling capsule for an ~11x11 circle that can roll.
func set_tun_shape(enabled: bool) -> void:
	if tun_shape == null:
		return
	collision_shape.set_deferred(&"disabled", enabled)
	tun_shape.set_deferred(&"disabled", not enabled)


## Wola TardigradeSprite, gdy blizsza noga staje na podlozu.
func on_footstep() -> void:
	Sfx.footstep(self)


func update_slope_tilt(delta: float, target_angle: float, weight: float = 10.0) -> void:
	if visual_root == null:
		return
	var wrapped := wrapf(target_angle, -PI, PI)
	var alpha := 1.0 - exp(-weight * delta)
	_raw_slope_tilt = wrapf(lerp_angle(_raw_slope_tilt, wrapped, alpha), -PI, PI)
	visual_root.rotation = _raw_slope_tilt


func detect_climbable_wall(input_x: float = 0.0) -> Dictionary:
	var space_state := get_world_2d().direct_space_state
	var dir_x := 0.0
	if absf(input_x) > 0.1:
		dir_x = signf(input_x)
	elif is_on_wall() and absf(get_wall_normal().x) > 0.35:
		dir_x = -signf(get_wall_normal().x)
	else:
		dir_x = -1.0 if facing_left else 1.0

	var mid_from := global_position + Vector2(0.0, -5.0)
	var mid_to := mid_from + Vector2(dir_x * 11.0, 0.0)
	var mid_q := PhysicsRayQueryParameters2D.create(mid_from, mid_to, TERRAIN_WORLD_MASK, [get_rid()])
	mid_q.collide_with_areas = false
	mid_q.collide_with_bodies = true
	var mid_hit := space_state.intersect_ray(mid_q)

	var top_from := global_position + Vector2(0.0, -11.5)
	var top_to := top_from + Vector2(dir_x * 12.0, 0.0)
	var top_q := PhysicsRayQueryParameters2D.create(top_from, top_to, TERRAIN_WORLD_MASK, [get_rid()])
	top_q.collide_with_areas = false
	top_q.collide_with_bodies = true
	var top_hit := space_state.intersect_ray(top_q)

	if not mid_hit.is_empty():
		var n: Vector2 = mid_hit["normal"]
		var min_nx := 0.78 if (is_on_floor() and not is_wall_climbing) else 0.65
		if absf(n.x) > min_nx and n.y <= 0.25:
			return {"hit": true, "normal": n, "crest": top_hit.is_empty()}
	if is_on_wall():
		var wn := get_wall_normal()
		var min_wnx := 0.78 if (is_on_floor() and not is_wall_climbing) else 0.65
		if absf(wn.x) > min_wnx and wn.y <= 0.25:
			return {"hit": true, "normal": wn, "crest": top_hit.is_empty()}
	return {"hit": false, "normal": Vector2.ZERO, "crest": false}


## Siegniecie: niesporczak staje na tylnych nogach i chwyta sciane, ktora zaczyna sie wyzej
## (rozwidlenie sieci). Zwraca najblizszy chwyt nad graczem w zasiegu Tuning.feel.climb_reach.
## Droga pionowa nad cialem musi byc wolna.
func detect_reach_wall(input_x: float = 0.0) -> Dictionary:
	var space := get_world_2d().direct_space_state
	var first := signf(input_x) if absf(input_x) > 0.1 else (-1.0 if facing_left else 1.0)
	var base := global_position + Vector2(0.0, -5.0)
	var sides: Array[float]
	if absf(input_x) > 0.1:
		sides = [first]
	elif _reach_side_lock > 0.0 and _last_reach_side != 0.0:
		sides = [_last_reach_side]
	else:
		sides = [first, -first]
	var max_dist := maxf(Tuning.feel.climb_reach, Tuning.feel.climb_reach_side) + 2.0
	# z klawiszem w bok tylko ta strona; bez niego najpierw ta, w ktora gracz patrzy (lub zablokowana strona), potem druga
	for dir: float in sides:
		var h := 4.0
		while h <= Tuning.feel.climb_reach:
			var from := base + Vector2(0.0, -h)
			var up_q := PhysicsRayQueryParameters2D.create(base, from + Vector2(0.0, -5.0), TERRAIN_WORLD_MASK, [get_rid()])
			if not space.intersect_ray(up_q).is_empty():
				break
			var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(dir * Tuning.feel.climb_reach_side, 0.0), TERRAIN_WORLD_MASK, [get_rid()])
			var hit := space.intersect_ray(q)
			if not hit.is_empty():
				var n: Vector2 = hit["normal"]
				if absf(n.x) > 0.65 and n.y <= 0.25 and base.distance_to(hit["position"]) <= max_dist:
					return {"hit": true, "normal": n, "height": h, "point": hit["position"]}
			h += 4.0
	return {"hit": false}


## Przejscie ze sciany na przeciwlegla: chwyt najblizej wysokosci ciala, do ktorego nic nie zaslania drogi.
## want_x: kierunek trzymany przez gracza. Wola sie co takt, bo liczy tez czas trzymania; `ready` mowi,
## ze klawisz jest trzymany dosc dlugo (do tego czasu cialo ma czekac na scianie, a nie odpadac).
func detect_bridge(want_x: float, delta: float) -> Dictionary:
	if want_x * cling_normal.x < 0.5 or not can_reach():
		_bridge_t = 0.0
		return {}
	var space := get_world_2d().direct_space_state
	var base := global_position + Vector2(0.0, -5.0)
	for dy: float in [0.0, -5.0, 5.0, -10.0]:
		var to := base + Vector2(signf(want_x) * Tuning.feel.bridge_reach, dy)
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(base, to, TERRAIN_WORLD_MASK, [get_rid()]))
		if not hit.is_empty() and (hit.normal as Vector2).x * want_x < -0.5:
			_bridge_t += delta
			hit["ready"] = _bridge_t >= Tuning.feel.bridge_hold_s
			return hit
	_bridge_t = 0.0
	return {}


## Zaczyna siegac do znalezionego chwytu. Cel jest staly az do chwytu albo rezygnacji,
## inaczej cialo skakaloby miedzy scianami po obu stronach.
func start_reach(hold: Vector2, n: Vector2, bridging: bool = false) -> void:
	is_bridging = bridging
	_bridge_t = 0.0
	_reach_from = global_position + Vector2(0.0, -5.0) - cling_normal * _cling_support(cling_normal) if bridging else Vector2.INF
	_reach_from_n = cling_normal
	_reach_best = INF
	_reach_still = 0.0
	is_wall_climbing = true
	is_stretching = true
	reach_hold = hold
	reach_normal = n
	_reach_time = 0.0
	_last_reach_side = -signf(n.x)
	_reach_side_lock = 0.6


func can_reach() -> bool:
	return _reach_block <= 0.0


## Trzyma sie sciany, ale donikad nie idzie.
func is_cling_idle() -> bool:
	return is_wall_climbing and _cling_travel == 0.0


func can_switch_crevice_wall() -> bool:
	return _crevice_switch_cd <= 0.0


## Zejscie za krawedz. Falsz, gdy juz tu lapal i wracal na dno: sciana prowadzila go w kolko, wiec krecil sie w miejscu.
func try_edge_grab(want: Vector2) -> bool:
	var F: FeelTuning = Tuning.feel
	if not want.is_equal_approx(_edge_want) or global_position.distance_to(_edge_at) > F.edge_same_place:
		_edge_n = 0
		_edge_at = global_position
		_edge_want = want
	_edge_n = mini(_edge_n + 1, F.edge_tries + 1)
	return _edge_n <= F.edge_tries


func mark_crevice_switch() -> void:
	_crevice_switch_cd = 0.28


## Wraca na sciane, z ktorej siegal: tego juz nic nie przerywa.
func is_turning_back() -> bool:
	return is_bridging and not _reach_from.is_finite()


## Przerwane siegniecie ze sciany wraca na nia, zamiast spasc. False, gdy nie ma dokad.
func turn_back() -> bool:
	if not _reach_from.is_finite():
		return false
	var at := _reach_from
	var n := _reach_from_n
	start_reach(at, n)
	_reach_block = Tuning.feel.reach_retry_delay
	is_bridging = true # wraca po drugiej stronie, wiec "od sciany" znaczy teraz odwrotnie
	return true


## Podciaga cialo do chwytu. Zwraca false, gdy sie skonczylo: chwyt (is_wall_climbing) albo rezygnacja.
func reach_step(delta: float) -> bool:
	var F: FeelTuning = Tuning.feel
	_reach_time += delta
	var center := global_position + Vector2(0.0, -5.0)
	var goal := reach_hold + reach_normal * _cling_support(reach_normal)
	var left := goal - center
	var dir := -signf(reach_normal.x)
	if left.length() < 1.5 or (absf(left.y) < 3.0 and center.distance_to(reach_hold) < 9.0):
		is_stretching = false
		start_cling(reach_normal, dir)
		return false
	var max_reach := maxf(F.climb_reach, F.bridge_reach) + 8.0
	_reach_still = 0.0 if left.length() < _reach_best - 0.3 else _reach_still + delta
	_reach_best = minf(_reach_best, left.length())
	if _reach_still > F.reach_give_up or _reach_time > F.reach_give_up * 6.0 or center.distance_to(reach_hold) > max_reach:
		if turn_back():
			return true
		is_stretching = false
		is_wall_climbing = false
		_reach_block = F.reach_retry_delay
		_reach_side_lock = F.reach_retry_delay
		return false
	set_facing_vector(Vector2(dir, 0.0))
	var spd := climb_speed * get_speed_multiplier() * F.reach_speed_mult
	velocity = velocity.lerp(left.normalized() * spd, 1.0 - exp(-10.0 * delta))
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	move_and_slide()
	motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	_was_on_floor = true
	# cialo staje w linii miedzy tylnymi nogami a chwytem
	var line := reach_hold - center
	var steep := clampf(atan2(-line.y, maxf(2.0, line.x * dir)), deg_to_rad(20.0), deg_to_rad(80.0))
	# z nawisu zaczyna glowa w dol, wiec obraca sie tym szybciej, im wiecej mu brakuje
	var off := absf(angle_difference(_raw_slope_tilt, -dir * steep))
	update_slope_tilt(delta, -dir * steep, lerpf(9.0, F.bridge_turn_rate, clampf(off / PI, 0.0, 1.0)))
	return true


## Dodatkowe pochylenie ciala w wodzie przy ciasnych przesmykach i szybach.
func detect_swim_channel_tilt(move_dir: Vector2) -> float:
	var space_state := get_world_2d().direct_space_state
	var origin := global_position + Vector2(0.0, -5.0)
	var facing_sign := -1.0 if facing_left else 1.0
	var ray_len := 14.0
	var fwd_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(facing_sign * ray_len, 0.0), TERRAIN_WORLD_MASK, [get_rid()])
	fwd_q.collide_with_areas = false
	var back_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(-facing_sign * ray_len, 0.0), TERRAIN_WORLD_MASK, [get_rid()])
	back_q.collide_with_areas = false
	var up_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0.0, -ray_len), TERRAIN_WORLD_MASK, [get_rid()])
	up_q.collide_with_areas = false
	var down_q := PhysicsRayQueryParameters2D.create(origin, origin + Vector2(0.0, ray_len), TERRAIN_WORLD_MASK, [get_rid()])
	down_q.collide_with_areas = false
	var fwd_hit := not space_state.intersect_ray(fwd_q).is_empty()
	var back_hit := not space_state.intersect_ray(back_q).is_empty()
	var up_hit := not space_state.intersect_ray(up_q).is_empty()
	var down_hit := not space_state.intersect_ray(down_q).is_empty()
	if fwd_hit and back_hit:
		return clampf(move_dir.y, -1.0, 1.0) * deg_to_rad(22.0) * facing_sign
	if fwd_hit and not up_hit and (down_hit or move_dir.y <= 0.1):
		return -deg_to_rad(18.0) * facing_sign
	if fwd_hit and not down_hit and (up_hit or move_dir.y >= -0.1):
		return deg_to_rad(18.0) * facing_sign
	return 0.0


func detect_submerged_surface() -> Dictionary:
	var space_state := get_world_2d().direct_space_state
	var origin := global_position + Vector2(0.0, -6.0)
	var best_dist := INF
	var best_res: Dictionary = {"hit": false}
	for i in range(8):
		var angle := (float(i) / 8.0) * TAU
		var dir := Vector2.from_angle(angle)
		var query := PhysicsRayQueryParameters2D.create(origin, origin + dir * swim_grip_radius, 1)
		query.collide_with_areas = false
		query.collide_with_bodies = true
		var hit := space_state.intersect_ray(query)
		if not hit.is_empty():
			var d := origin.distance_to(hit["position"])
			if d < best_dist:
				best_dist = d
				best_res = {
					"hit": true,
					"position": hit["position"],
					"normal": hit["normal"],
				}
	return best_res


## W wodzie = woda siega swim_min_depth nad stopy. Plytka, splywajaca woda to brodzenie (Crawl),
## a nie plywanie, ktore szarpie przy kazdym ubytku warstwy.
func is_in_water(hysteresis: float = 0.0) -> bool:
	if not current_water_zones.is_empty():
		return true
	var at := global_position - Vector2(0.0, maxf(0.5, Tuning.feel.swim_min_depth - hysteresis))
	if WaterSim.is_submerged(at):
		return true
	# babel albo dziura w pradzie: nad nia dalej stoi woda
	var up := Vector2(0.0, -WaterSim.cell)
	if WaterSim.volume_at(at + up) >= 0.5 and WaterSim.volume_at(at + up * 2.0) >= 0.5:
		return true
	# przy samej scianie srodek ciala wypada w komorce terenu: pytamy obok, inaczej wynurzalby sie na dnie
	return WaterSim.is_solid_cell(WaterSim.world_to_cell(at)) \
			and (WaterSim.is_submerged(at + Vector2(WaterSim.cell, 0.0)) or WaterSim.is_submerged(at - Vector2(WaterSim.cell, 0.0)))


## Czy nad cialem jest lustro z powietrzem, przez ktore grzbiet moze wystawac.
func open_water_above() -> bool:
	return not current_water_zones.is_empty() or is_finite(WaterSim.open_surface_y(global_position + Vector2(0.0, -4.0)))


func get_water_surface_y() -> float:
	var sim_y := WaterSim.surface_y_at(global_position + Vector2(0.0, -4.0))
	if not is_finite(sim_y):
		sim_y = WaterSim.surface_y_at(global_position)
	var best_y := minf(100000.0, sim_y)
	if current_water_zones.is_empty():
		return best_y
	for zone in current_water_zones:
		if not is_instance_valid(zone):
			continue
		if zone.has_method(&"get_surface_y_at"):
			best_y = minf(best_y, float(zone.call(&"get_surface_y_at", global_position.x)))
		elif "water_level_y" in zone:
			best_y = minf(best_y, float(zone.get("water_level_y")))
	return best_y


func get_water_surface_point_at(world_x: float) -> Vector2:
	var best_pt := Vector2(world_x, 100000.0)
	var found := false
	for dy in [-4.0, 0.0, 4.0]:
		var sim_y := WaterSim.surface_y_at(Vector2(world_x, global_position.y + dy))
		if is_finite(sim_y):
			best_pt = Vector2(world_x, sim_y)
			found = true
			break
	if current_water_zones.is_empty():
		return best_pt
	for zone in current_water_zones:
		if not is_instance_valid(zone):
			continue
		var pt := Vector2(world_x, 100000.0)
		if zone.has_method(&"get_surface_point_nearest"):
			pt = zone.call(&"get_surface_point_nearest", world_x) as Vector2
		elif "water_level_y" in zone:
			pt = Vector2(world_x, float(zone.get("water_level_y")))
		else:
			continue
		if not found or pt.y < best_pt.y:
			best_pt = pt
			found = true
	return best_pt


## Prad: z symulacji wody (M1-E7) i ze starych stref WaterZone (stara scena).
func get_water_flow_velocity() -> Vector2:
	var sim := WaterSim.current_at(global_position + Vector2(0.0, -5.0))
	if current_water_zones.is_empty():
		return sim
	var total := Vector2.ZERO
	var count := 0
	for zone in current_water_zones:
		if is_instance_valid(zone) and "flow_velocity" in zone:
			total += zone.get("flow_velocity") as Vector2
			count += 1
	return sim + (total / float(count) if count > 0 else Vector2.ZERO)


func set_surface_tension_film(
	active: bool,
	anchor: Vector2,
	tension: float,
	stretching_exit: bool = true,
	water_left: Vector2 = Vector2.INF,
	water_right: Vector2 = Vector2.INF
) -> void:
	if surface_tension_film != null:
		var body_pos := global_position
		var body_rot := visual_root.rotation if visual_root != null else 0.0
		surface_tension_film.update_film(
			active,
			anchor,
			body_pos,
			tension,
			facing_left,
			stretching_exit,
			water_left,
			water_right,
			body_rot
		)


func get_current_exposure() -> int:
	if current_exposure_zones.is_empty():
		return 1
	var has_sheltered := false
	var highest := 0
	for zone in current_exposure_zones:
		if is_instance_valid(zone) and "exposure" in zone:
			var lvl: int = int(zone.get("exposure"))
			if lvl == 0:
				has_sheltered = true
			if lvl > highest:
				highest = lvl
	if has_sheltered:
		return 0
	return highest


func get_exposure_drain_multiplier() -> float:
	match get_current_exposure():
		0:
			return 0.2
		1:
			return 1.0
		_:
			return 1.8


func get_speed_multiplier() -> float:
	var mult := 1.0
	if hydration < dehydrated_threshold:
		mult *= dehydrated_speed_multiplier
	if GameState.hunger_left > 0.0:
		mult *= Tuning.economy.hunger_speed_mult
	if surface_tension_timer > 0.0 and not is_in_water():
		# M1-E6: tafla puszcza stopniowo, bez szarpniecia na koncu
		var held := surface_tension_timer / maxf(0.01, surface_tension_delay)
		mult *= lerpf(1.0, surface_tension_speed_mult, smoothstep(0.0, 1.0, held))
	if rig != null:
		# while the barrel is still unwinding the legs only gradually find grip
		mult *= 1.0 - clampf(rig.get_curl_amount(), 0.0, 1.0)
	if brush != null:
		mult *= brush.speed_multiplier()
	if _land_lock > 0.0:
		mult = 0.0
	elif not is_in_water() and is_on_floor() and is_on_tamped_path():
		mult *= Tuning.feel.tamped_path_mult
	return mult


## True when the ground ends just ahead of the snout (for the edge-reach pose).
func is_edge_ahead(probe_ahead: float = 11.0, probe_depth: float = 10.0) -> bool:
	if not is_on_floor():
		return false
	var dir := -1.0 if facing_left else 1.0
	var from := global_position + Vector2(dir * probe_ahead, -4.0)
	var q := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 4.0 + probe_depth), collision_mask, [get_rid()])
	return get_world_2d().direct_space_state.intersect_ray(q).is_empty()


## along: znak ruchu wzdluz podloza, gdy znany (chwyt); 0 = rysunek liczy go sam z kierunku.
func set_facing_vector(dir: Vector2, along: float = 0.0) -> void:
	if dir.length_squared() < 0.002:
		return
	facing_vec = dir.normalized()
	facing_cardinal = &"side"
	if absf(facing_vec.x) > (0.4 if is_wall_climbing else 0.05):
		facing_left = facing_vec.x < 0.0
	if rig != null:
		if along != 0.0:
			rig.set_face(signf(along))
		else:
			rig.set_facing(facing_vec)
	interaction_pivot.rotation = facing_vec.angle()


func play_directional_anim(prefix: StringName) -> void:
	var anim_name := StringName("%s_%s" % [prefix, facing_cardinal])
	play_anim(anim_name)


func play_anim(anim_name: StringName) -> void:
	if rig != null:
		rig.set_anim_state(anim_name)


func _play_tension_sfx() -> void:
	if splash_sfx.stream != null:
		var tension_stream := load("res://assets/audio/sfx/surface_tension.wav")
		if tension_stream != null:
			splash_sfx.stream = tension_stream
			splash_sfx.play()


func trigger_surface_tension_exit() -> void:
	surface_tension_timer = surface_tension_delay
	_wet_sheen = 1.0
	if surface_drops != null:
		surface_drops.restart()
		surface_drops.emitting = true
	Sfx.play(&"splash_out", _play_tension_sfx, 0.15)


func trigger_surface_tension_snap(exit_dir: Vector2 = Vector2.UP) -> void:
	_wet_sheen = 1.0
	if surface_drops != null:
		surface_drops.restart()
		surface_drops.emitting = true
	Sfx.play(&"splash_out", _play_tension_sfx, 0.15)
	var dir := exit_dir.normalized() if exit_dir.length_squared() > 0.01 else Vector2.UP
	velocity += dir * 22.0
	if dir.y < -0.1 or absf(dir.x) > 0.1:
		velocity.y = minf(velocity.y, -26.0)


func update_hydration(delta: float, is_protected: bool = false) -> void:
	var prev := hydration
	if is_in_water():
		hydration = minf(max_hydration, hydration + water_regen_rate * delta)
	elif WaterSim.is_raining():
		# deszcz moczy: pod golym niebem szybko, pod oslona wolniej (skapuje i paruje w siatce)
		var F: FeelTuning = Tuning.feel
		var rate := F.rain_hydration_open if WaterSim.is_open_to_sky(global_position + Vector2(0.0, -8.0)) else F.rain_hydration_covered
		hydration = minf(max_hydration, hydration + rate * delta)
	elif not is_protected:
		var mult := WeatherManager.get_drying_multiplier() * get_exposure_drain_multiplier() * GameState.drying_multiplier()
		mult *= dig_dry_multiplier()
		hydration = maxf(0.0, hydration - air_drain_rate * mult * delta)

	if not is_equal_approx(prev, hydration):
		tell(&"hydration_changed", [hydration, max_hydration])


## Kopanie wysusza szybciej (PLAN_MVP 3.7).
func dig_dry_multiplier() -> float:
	var F: FeelTuning = Tuning.feel
	if brush == null or brush.since_dig > F.dig_dry_window:
		return 1.0
	return F.dig_dry_felt_mult if brush.last_dug_mat == WorldGen.MAT_FELT else F.dig_dry_mult


## Najblizsza rzecz w zasiegu (M6-E7: z dwoch kepek zawsze ta blizej srodka ciala).
func try_interact() -> bool:
	var best: Area2D = null
	var best_d := INF
	for area in current_interactables:
		if is_instance_valid(area) and area.monitorable and area.has_method("interact"):
			var d := area.global_position.distance_squared_to(global_position)
			if d < best_d:
				best_d = d
				best = area
	if best != null:
		if not Coop.asks(&"interact", best):
			best.call("interact", self)
		return true
	return try_plant()


## Sadzi niesiony zalazek pod soba (SPEC §6). False, gdy nie ma czego sadzic.
func try_plant() -> bool:
	if GameState.seedlings[slot].is_empty():
		return false
	if Coop.mode == Coop.Mode.GUEST:
		Coop.lan.ask_own(&"plant")
		return true
	var why := plant_block_reason()
	if why != "":
		Juice.float_text(global_position + Vector2(0, -16), why, Color("FF9A6A"))
		EventBus.action_refused.emit(global_position, &"no_support")
		return true
	var w := _terrain_world()
	var at := plant_spot()
	var patch: AlgaePatch = w.call(&"add_patch", at)
	patch.mass = 1
	patch.tint = int(GameState.seedlings[slot].get("tint", 0))
	patch._touch()
	GameState.seedlings[slot].clear()
	Juice.burst(at + Vector2(0, -3), Color("a9c96a"), 8, 24.0)
	Juice.float_text(at + Vector2(0, -12), "PLANTED", Color("e6f28a"))
	Sfx.play(&"plant", Juice.tone.bind(1.2, -6.0))
	EventBus.patch_planted.emit(hash(Vector2i(at.round())), at)
	return true


## Miejsce na ziemi przed postacia, w ktorym stanie sadzonka.
func plant_spot() -> Vector2:
	var at := global_position + Vector2(-8.0 if facing_left else 8.0, 0.0)
	var hit := get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(
			at + Vector2(0, -10), at + Vector2(0, 8), TERRAIN_WORLD_MASK, [get_rid()]))
	return hit["position"] if not hit.is_empty() else at


func plant_block_reason() -> String:
	var w := _terrain_world()
	if w == null or not w.has_method(&"add_patch") or not grounded() or is_wall_climbing:
		return "STAND ON PEAT"
	if not WorldGen.is_soft_mat(int(w.material_at(global_position + Vector2(0, 4)))):
		return "TOO HARD HERE"
	if is_in_water():
		return "TOO DEEP"
	var planted := 0
	for n in get_tree().get_nodes_in_group(&"patches"):
		var p := n as AlgaePatch
		if p.planted:
			planted += 1
		if not p.gone and p.global_position.distance_to(global_position) < Tuning.economy.plant_min_distance:
			return "TOO CLOSE"
	if planted >= GameState.bed_limit():
		return "TOO MANY BEDS"
	return ""


func reset_to_shelter() -> void:
	var target := GameState.active_shelter_pos
	if target == Vector2.ZERO:
		target = spawn_position
	_apex_y = target.y
	global_position = target
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	is_water_gripping = false
	is_wall_climbing = false
	is_stretching = false
	cling_hold = false
	_raw_slope_tilt = 0.0
	_wet_sheen = 0.0
	set_surface_tension_film(false, Vector2.ZERO, 0.0)
	if visual_root != null:
		visual_root.rotation = 0.0
		visual_root.position = Vector2.ZERO
	if rig != null:
		rig.set_curl_target(0.0)
		rig.set_dehydrated(false)
		rig.modulate = Color.WHITE
		rig.set_water_tint(false, 100000.0, 0.0)
		rig.snap_to_player()
	set_tun_shape(false)
	reset_physics_interpolation()
	if smooth_camera != null:
		smooth_camera.sync_to_target()
	hydration = maxf(hydration, max_hydration * 0.65)
	tell(&"hydration_changed", [hydration, max_hydration])
	tell(&"curl_progress_changed", [0.0])
	call_deferred(&"unbury")
	state_machine.transition_to(&"Crawl")


func reset_to_spawn() -> void:
	_apex_y = spawn_position.y
	global_position = spawn_position
	velocity = Vector2.ZERO
	surface_tension_timer = 0.0
	is_water_gripping = false
	is_wall_climbing = false
	is_stretching = false
	cling_hold = false
	_raw_slope_tilt = 0.0
	_wet_sheen = 0.0
	set_surface_tension_film(false, Vector2.ZERO, 0.0)
	if visual_root != null:
		visual_root.rotation = 0.0
		visual_root.position = Vector2.ZERO
	if rig != null:
		rig.set_curl_target(0.0)
		rig.set_dehydrated(false)
		rig.modulate = Color.WHITE
		rig.set_water_tint(false, 100000.0, 0.0)
		rig.snap_to_player()
	set_tun_shape(false)
	reset_physics_interpolation()
	if smooth_camera != null:
		smooth_camera.sync_to_target()
	hydration = max_hydration
	tell(&"hydration_changed", [hydration, max_hydration])
	tell(&"curl_progress_changed", [0.0])
	call_deferred(&"unbury")
	state_machine.transition_to(&"Crawl")


## Biolumen: impuls [Q] rozswietla pobliskie kesy pokarmu (fala od najblizszych).
func _glow_ping() -> void:
	var lvl := maxi(GameState.trait_level(&"glow"), 1 if GameState.has_boon(&"light") else 0)
	if lvl <= 0:
		return
	var radius := 150.0 + 110.0 * float(lvl - 1)
	var hits: Array = []
	for n in get_tree().get_nodes_in_group(&"food"):
		var r := n as Node2D
		if r == null or bool(r.get(&"is_collected")):
			continue
		var d := r.global_position.distance_to(global_position)
		if d <= radius:
			hits.append(r)
			Juice.ping(r.global_position + Vector2(0, -6), GameState.food_color(r.call(&"get_food_id")), d / 260.0)
	EventBus.food_pinged.emit(hits)


## Cechy z linienia przekladaja sie na parametry ciala.
func _apply_traits() -> void:
	max_hydration = 100.0 + 15.0 * GameState.trait_level(&"belly")
	curl_duration = 1.5 * (1.0 - 0.15 * GameState.trait_level(&"cuticle"))
	var glow := GameState.trait_level(&"glow")
	var light := get_node_or_null("PointLight2D") as PointLight2D
	if light != null:
		if not has_meta(&"base_light_energy"):
			set_meta(&"base_light_energy", light.energy)
			set_meta(&"base_light_scale", light.texture_scale)
		light.energy = float(get_meta(&"base_light_energy")) + 0.35 * glow
		light.texture_scale = float(get_meta(&"base_light_scale")) * (1.0 + 0.45 * glow)
		if glow > 0:
			light.color = Color("9ff5e0")
	_apply_boons()
	tell(&"hydration_changed", [hydration, max_hydration])


## Nagrody beczulek dla pedzla: filc po pierwszej, wiekszy udzwig, gdy Kropla jest najedzona.
func _apply_boons() -> void:
	if brush == null:
		return
	brush.felt_unlocked = GameState.has_boon(&"felt")
	brush.carry_cap = Tuning.economy.carry_mass_tun1 if GameState.has_boon(&"carry") else Tuning.economy.carry_mass
	brush.carry_changed.emit(brush.carry_mass(), brush.carry_cap)


func _on_molted(trait_id: StringName, level: int) -> void:
	if puppet != null:
		return
	_apply_traits()
	hydration = max_hydration
	tell(&"hydration_changed", [hydration, max_hydration])
	state_machine.transition_to(&"Molt", {"trait": trait_id, "level": level})


func _on_gut_color_changed(tint: Color) -> void:
	if rig != null:
		rig.set_gut_color(tint)


func _on_water_area_entered(area: Area2D) -> void:
	if not current_water_zones.has(area):
		current_water_zones.append(area)


func _on_water_area_exited(area: Area2D) -> void:
	current_water_zones.erase(area)


func _on_exposure_area_entered(area: Area2D) -> void:
	if not current_exposure_zones.has(area):
		current_exposure_zones.append(area)


func _on_exposure_area_exited(area: Area2D) -> void:
	current_exposure_zones.erase(area)


func _on_interact_area_entered(area: Area2D) -> void:
	if not current_interactables.has(area):
		current_interactables.append(area)
	refresh_interact_prompt()


func _on_interact_area_exited(area: Area2D) -> void:
	current_interactables.erase(area)
	refresh_interact_prompt()


func refresh_interact_prompt() -> void:
	var best: Area2D = null
	var best_d := INF
	for area in current_interactables:
		if is_instance_valid(area) and area.monitorable and area.has_method("get_prompt_text"):
			var d := area.global_position.distance_squared_to(global_position)
			if d < best_d:
				best_d = d
				best = area
	var said := str(best.call("get_prompt_text")) if best != null else ""
	tell(&"interaction_prompt_changed", [said if said != "" or plant_ghost == null else plant_ghost.line])


## Czy interakcja trafi w cos obok, zanim dojdzie do sadzenia.
func has_interactable() -> bool:
	return current_interactables.any(func(a: Area2D) -> bool: return is_instance_valid(a) and a.monitorable and a.has_method("interact"))


func _setup_audio() -> void:
	var step := load("res://assets/audio/sfx/step_soft.wav")
	var splash := load("res://assets/audio/sfx/water_splash.wav")
	var pierce := load("res://assets/audio/sfx/pierce.wav")
	var curl := load("res://assets/audio/sfx/curl.wav")
	var sense := load("res://assets/audio/sfx/sense_pulse.wav")
	if step:
		crawl_sfx.stream = step
	if splash:
		splash_sfx.stream = splash
	if pierce:
		pierce_sfx.stream = pierce
	if curl:
		curl_sfx.stream = curl
	if sense:
		sense_sfx.stream = sense
