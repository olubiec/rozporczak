class_name Tun
extends Area2D
## Uspiona beczulka (SPEC §10): wyschniety klebek w suchej komorze. Kazda chce czego innego; obudzona
## zostaje domownikiem i daje nagrode. Stan w GameState.tuns (przezywa zapis).

const ORDER: Array[int] = [1, 2, 3]
const NAMES := {1: "Droplet", 2: "Mosswife", 3: "Glimmer"}
const REWARDS := {1: "You can dig felt now", 2: "Peat you pile now holds water", 3: "Travel between burrows (map)"}

var id := 1
var _hold := 0.0
var _t := 0.0
var _wake := 0.0
var _near := false
var _look_t := 0.0


func _ready() -> void:
	add_to_group(&"tuns")
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 12.0
	shape.shape = circle
	shape.position = Vector2(0, -5)
	add_child(shape)
	z_index = 2
	monitorable = not is_awake()
	EventBus.brush_refused.connect(_on_brush_refused)


func is_awake() -> bool:
	return bool((GameState.tuns.get(id, {}) as Dictionary).get("awake", false))


func fed() -> int:
	return int((GameState.tuns.get(id, {}) as Dictionary).get("fed", 0))


## Gracz stoi pod sciana komory i nie wie, co to: powiedz, kto tam spi i jak wejsc.
func outside_hint() -> String:
	match id:
		1:
			return "Someone sleeps in there. Dig in through the soft lid on top"
		2:
			return "Someone sleeps in there. Dig through the felt" if GameState.has_boon(&"felt") \
					else "Felt walls: too tough. Wake %s in the quartz cup first" % NAMES[1]
	return "The deepest sleeper. Dig through the felt" if GameState.has_boon(&"felt") \
			else "Felt walls: too tough. Wake %s in the quartz cup first" % NAMES[1]


func _watch(delta: float) -> void:
	_look_t -= delta
	if _look_t > 0.0:
		return
	_look_t = 0.3
	var p := get_tree().get_first_node_in_group(&"player") as Player
	if p == null:
		return
	var d := p.global_position.distance_to(global_position)
	var near := d < Tuning.world.tun_hint_radius
	if near and not _near and p.current_interactables.is_empty():
		p.tell(&"interaction_prompt_changed", [outside_hint()])
	_near = near or (_near and d < Tuning.world.tun_hint_radius * 1.5)


func _on_brush_refused(pos: Vector2, _reason: StringName) -> void:
	if not is_awake() and pos.distance_to(global_position) < Tuning.world.tun_hint_radius:
		var p := get_tree().get_first_node_in_group(&"player") as Player
		if p != null:
			p.tell(&"interaction_prompt_changed", [outside_hint()])


func _physics_process(delta: float) -> void:
	if is_awake():
		return
	_watch(delta)
	var T: WorldTuning = Tuning.world
	match id:
		1:
			# M10-E1: spelniony raz = spelniony na zawsze
			if WaterSim.volume_in_rect(Rect2(global_position + Vector2(-24, -24), Vector2(48, 32))) >= T.tun1_water_cells:
				_hold += delta
				if _hold >= T.tun1_hold_s:
					awaken()
			else:
				_hold = 0.0
		3:
			if _green_nearby():
				_hold += delta
				if _hold >= T.tun1_hold_s:
					awaken()
			else:
				_hold = 0.0


func _green_nearby() -> bool:
	for n in get_tree().get_nodes_in_group(&"patches"):
		var p := n as AlgaePatch
		if p.planted and not p.dead and p.dry_days == 0 and p.mass > 0 \
				and p.global_position.distance_to(global_position) <= Tuning.world.tun3_reach and p.is_moist():
			return true
	return false


func interact(_player: Player) -> void:
	if is_awake():
		return
	if id != 2:
		Juice.float_text(global_position + Vector2(0, -12), hint(), Color("c9b79a"))
		Sfx.play(&"refuse", Juice.tone.bind(0.7, -12.0), Tuning.feel.audio_refuse_gap_s)
		return
	# M10-E2: wplaty czesciowe sie kumuluja
	var need: int = Tuning.world.tun2_food - fed()
	var given := GameState.take_from_pantry(need)
	if given == 0:
		Juice.float_text(global_position + Vector2(0, -12), "The pantry is empty", Color("FF9A6A"))
		return
	_data().fed = fed() + given
	Juice.float_text(global_position + Vector2(0, -12), "%d/%d" % [fed(), Tuning.world.tun2_food], Color("FFE36E"))
	Juice.burst(global_position + Vector2(0, -5), Color("9cc86a"), 8, 26.0)
	Sfx.play(&"deposit", Juice.tone.bind(1.1, -8.0))
	if fed() >= Tuning.world.tun2_food:
		awaken()


func _data() -> Dictionary:
	if not GameState.tuns.has(id):
		GameState.tuns[id] = {"awake": false, "fed": 0, "hungry": false}
	return GameState.tuns[id]


func awaken() -> void:
	if is_awake():
		return
	_data().awake = true
	set_deferred(&"monitorable", false)
	_wake = 2.0
	Juice.burst(global_position + Vector2(0, -6), Color("ffc860"), 22, 60.0)
	Juice.float_text(global_position + Vector2(0, -22), Loc.t("%s wakes!") % Loc.t(NAMES[id]), Color("FFE36E"))
	get_tree().create_timer(1.1).timeout.connect(func() -> void:
		Juice.float_text(global_position + Vector2(0, -14), REWARDS[id], Color("9fe6ee")))
	EventBus.camera_shake.emit(2.5, 0.35)
	EventBus.tun_condition_met.emit(id)
	EventBus.tun_awakened.emit(id)


## M10-E3: podpowiedz mowi czego brakuje, nie gdzie tego szukac.
func hint() -> String:
	match id:
		1:
			return "Fast asleep and bone dry. Let water run in"
		2:
			return Loc.t("Hungry, even asleep (%d/%d)") % [fed(), Tuning.world.tun2_food]
	return "It dreams of green. Plant living algae here"


func get_prompt_text() -> String:
	if is_awake():
		return ""
	return Loc.t("{interact} Feed it (%d/%d)") % [fed(), Tuning.world.tun2_food] if id == 2 else hint()


func _process(delta: float) -> void:
	_t += delta
	_wake = maxf(0.0, _wake - delta)
	queue_redraw()


func _draw() -> void:
	if is_awake():
		# pusta komora: zostaje pekniety oskorek
		draw_arc(Vector2(0, -3), 5.0, PI * 0.15, PI * 0.85, 8, Color(0.93, 0.87, 0.72, 0.4), 1.0)
		draw_line(Vector2(-4, -1), Vector2(-2, -5), Color(0.93, 0.87, 0.72, 0.35), 1.0)
		if _wake > 0.0:
			draw_circle(Vector2(0, -6), (2.0 - _wake) * 18.0, Color(1.0, 0.8, 0.35, 0.25 * _wake))
		return
	draw_barrel(self, Vector2(0, -5), Color("9a6a42"), 1.3 + 0.6 * _hold / maxf(0.1, Tuning.world.tun1_hold_s))
	# M10-E4: swiatlo z daleka, mocniejsze gdy warunek sie spelnia
	var glow := 0.10 + 0.08 * sin(_t * 1.4) + 0.25 * _hold / maxf(0.1, Tuning.world.tun1_hold_s)
	draw_circle(Vector2(0, -5), 11.0, Color(1.0, 0.72, 0.28, glow))
	_draw_snore()


## Literki snu nad beczulka: z daleka widac, ze to ktos spi, a nie jajo.
func _draw_snore() -> void:
	for i in 2:
		var k := fposmod(_t * 0.35 + i * 0.5, 1.0)
		var at := (Vector2(6.0 + 5.0 * k + sin(k * 6.0), -11.0 - 12.0 * k)).round()
		var col := Color(0.98, 0.92, 0.75, 0.9 * sin(k * PI))
		draw_rect(Rect2(at, Vector2(3, 1)), col)
		draw_rect(Rect2(at + Vector2(1, 1), Vector2(1, 1)), col)
		draw_rect(Rect2(at + Vector2(0, 2), Vector2(3, 1)), col)


## Zwiniety niesporczak: beczulka z faldami, podwinietymi lapkami i zamknietym okiem.
static func draw_barrel(on: CanvasItem, at: Vector2, col: Color, swell: float) -> void:
	var h := 4.0 * swell
	var pts := PackedVector2Array()
	for i in 14:
		var a := TAU * i / 14.0
		pts.append(at + Vector2(cos(a) * 6.0, sin(a) * h))
	on.draw_colored_polygon(pts, col)
	on.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("2a1c1d"), 1.0)
	for x: float in [-2.5, 0.0, 2.5]:
		on.draw_line(at + Vector2(x, -h + 1.0), at + Vector2(x, h - 1.0), col.darkened(0.35), 1.0)
	on.draw_rect(Rect2(at + Vector2(-4, -h + 1.0), Vector2(3, 1)), col.lightened(0.35))
	for x: float in [-4.0, -1.0, 2.0]:
		on.draw_rect(Rect2(at + Vector2(x, h - 1.0), Vector2(2, 2)), col.lightened(0.15))
	# pyszczek schowany z przodu, oko zamkniete
	on.draw_rect(Rect2(at + Vector2(4, -1), Vector2(3, 3)), col.lightened(0.2))
	on.draw_rect(Rect2(at + Vector2(4, 0), Vector2(2, 1)), Color("2a1c1d"))
