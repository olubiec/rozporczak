extends Node
## Ujecia do trailera (docs/marketing/TRAILER.md): stan swiata ustawia skrypt, ale kopanie, woda, jedzenie
## i ruch ida przez zwykle akcje gracza i zwykle zasady gry. Jedno ujecie = jedno uruchomienie.
## Podglad (pasek klatek co 0,4 s):
##   godot --path . --fixed-fps 60 res://tools/dev/Trailer.tscn -- <ujecie> <katalog>
## Nagranie: w KOPII projektu z override.cfg (tools/dev/make_trailer.py robi to samo) i z --write-movie x.avi.
## Na koncu wypisuje CLIP <pierwsza klatka> <liczba klatek>: tyle wyciac z filmu.

var w: InfiniteMoss
var p: Player
var cam: SmoothCamera
var out := ""
var recording := false
var _left := -1
var _start := 0
var _count := 0
var _sheet: Array[Image] = []
var _pos := PackedStringArray()

const SEEDS := {"dam": 11, "nibble": 11, "home": 11, "dig": 5, "pile": 5, "plant": 23, "climb": 7, "ceiling": 11,
	"swim": 7, "tun": 7, "young": 7, "dry": 7, "wither": 23, "curl": 5, "source": 7, "end": 7}


func _ready() -> void:
	process_physics_priority = -100
	process_priority = 2000
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var shot: String = a[0]
	out = a[1] if a.size() > 1 else ""
	recording = OS.has_feature("movie")
	# rysujemy tylko klatki ujecia; wymaga --fixed-fps
	RenderingServer.render_loop_enabled = false
	seed(3)
	SaveGame.path = "user://trailer_%s.dat" % shot
	SaveGame.delete()
	GameMenu.show_title = false
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	AudioServer.set_bus_mute(AudioServer.get_bus_index(&"Music"), true)
	InfiniteMoss.pending_seed = SEEDS[shot]
	if shot == "source":
		GameState.traits[&"stylets"] = 1
	w = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	add_child(w)
	p = w.player
	cam = p.smooth_camera
	await wait(1.0)
	hud(false)
	(w.get_node("HUD") as Node).get("_toast").self_modulate.a = 0.0 # podpowiedzi samouczka zaslanialyby kadr
	WaterSim._rain_left = 0.0
	EventBus.brush_dug.connect(func(at: Vector2, _m: int, mass: float) -> void: print("NOTE dug %s %.1f f%d" % [at.round(), mass, _count]))
	EventBus.brush_refused.connect(func(at: Vector2, why: StringName) -> void: print("NOTE refused %s %s f%d" % [at.round(), why, _count]))
	EventBus.water_breach.connect(func(at: Vector2, v: float) -> void: print("NOTE breach %s %.1f f%d" % [at.round(), v, _count]))
	EventBus.patch_bitten.connect(func(_i, _at, left: int, _c) -> void: print("NOTE bite left=%d f%d" % [left, _count]))
	EventBus.patch_planted.connect(func(_i, at: Vector2) -> void: print("NOTE planted %s f%d" % [at.round(), _count]))
	EventBus.tun_awakened.connect(func(_i) -> void: print("NOTE awake f%d" % _count))
	EventBus.source_unclogged.connect(func(_at) -> void: print("NOTE source f%d" % _count))
	GameState.tips[&"first_channel"] = true
	GameState.tips[&"first_regrowth"] = true
	await call("_shot_" + shot)
	for k: StringName in [&"move_left", &"move_right", &"move_up", &"move_down", &"brush_dig", &"brush_pile", &"interact", &"curl"]:
		Input.action_release(k)
	print("CLIP %d %d" % [_start, _count])
	print("POS " + " ".join(_pos)) # x zwierzaka w kadrze, klatka po klatce (do wersji pionowej)
	if not recording and not _sheet.is_empty():
		var n := _sheet.size()
		var im := Image.create(320 * 4, 180 * ceili(n / 4.0), false, Image.FORMAT_RGB8)
		for i in n:
			im.blit_rect(_sheet[i], Rect2i(0, 0, 320, 180), Vector2i(i % 4 * 320, i / 4 * 180))
		im.save_png("%s/%s.png" % [out, shot])
	SaveGame.delete()
	get_tree().quit()


# ---------------------------------------------------------------- pomocnicze

func wait(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().physics_frame


## Od teraz klatki sa czescia ujecia.
func roll(s: float) -> void:
	RenderingServer.render_loop_enabled = true
	_left = int(s * 60.0)


## Czeka do konca ujecia.
func cut() -> void:
	while _left > 0:
		await get_tree().process_frame


func _process(_d: float) -> void:
	if _left <= 0:
		return
	if _count == 0:
		_start = Engine.get_process_frames()
	if not recording and _count % 24 == 0:
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		im.resize(320, 180, Image.INTERPOLATE_NEAREST)
		_sheet.append(im)
	_pos.append(str(roundi(p.get_global_transform_with_canvas().origin.x)))
	_count += 1
	_left -= 1


func hud(on: bool) -> void:
	(w.get_node("HUD") as CanvasLayer).visible = on
	(p.brush._cursor_node as Node2D).visible = on


func put(at: Vector2, left := false) -> void:
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.facing_left = left
	WaterSim.set_focus(at.x)
	await wait(2.0)
	print("NOTE at %s, floor %.0f" % [p.global_position.round(), ground(at.x, at.y - 20.0)])
	cam.sync_to_target()


## Podloga pod punktem (rzeczywisty teren).
func ground(x: float, y: float) -> float:
	var q := PhysicsRayQueryParameters2D.create(Vector2(x, y), Vector2(x, y + 300.0), 1)
	var hit := w.get_world_2d().direct_space_state.intersect_ray(q)
	return (hit["position"] as Vector2).y if not hit.is_empty() else NAN


## Kamera stoi w punkcie albo jedzie do drugiego.
func frame_at(c: Vector2, to := Vector2.INF, s := 1.0) -> void:
	cam.set_process(false)
	cam.set_physics_process(false)
	cam.global_position = c
	if to != Vector2.INF:
		cam.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).tween_property(cam, "global_position", to, s)


## Nacisniecie jako zdarzenie (interakcja i dzgniecie czekaja na zdarzenie, nie na stan klawisza).
func tap(a: StringName, s := 0.1) -> void:
	for down: bool in [true, false]:
		var e := InputEventAction.new()
		e.action = a
		e.pressed = down
		Input.parse_input_event(e)
		await wait(s)


func hold(a: StringName, s: float) -> void:
	Input.action_press(a)
	await wait(s)
	Input.action_release(a)


func go(x: float, limit := 6.0) -> void:
	var a: StringName = &"move_right" if x > p.global_position.x else &"move_left"
	var s := signf(x - p.global_position.x)
	Input.action_press(a)
	var t := 0.0
	while t < limit and (x - p.global_position.x) * s > 2.0:
		await get_tree().physics_frame
		t += 1.0 / 60.0
	Input.action_release(a)


## Celuje prawa galka w punkt swiata.
func aim(at: Vector2) -> void:
	var F: FeelTuning = Tuning.feel
	p.brush.using_pad = true
	var off := at - p.brush.origin()
	var t := clampf(inverse_lerp(F.brush_min_reach, F.brush_reach_pad, off.length()), 0.02, 1.0)
	var v := off.normalized() * (F.pad_aim_deadzone + (1.0 - F.pad_aim_deadzone) * pow(t, 1.0 / F.pad_aim_curve))
	for e: Array in [[&"aim_right", v.x], [&"aim_left", -v.x], [&"aim_down", v.y], [&"aim_up", -v.y]]:
		if float(e[1]) > 0.0:
			Input.action_press(e[0], float(e[1]))
		else:
			Input.action_release(e[0])


## Kopie albo lepi, prowadzac celownik po punktach (kazdy przez s sekund).
func paint(action: StringName, points: Array, s: float) -> void:
	aim(points[0])
	await wait(0.25)
	Input.action_press(action)
	for pt: Vector2 in points:
		var t := 0.0
		while t < s:
			aim(pt)
			await get_tree().physics_frame
			t += 1.0 / 60.0
	Input.action_release(action)


## Dekoracja przed klapsem: scianka z torfu gruba na jedna probke siatki (8 px), od ziemi w gore.
func wall(x: float, height: float, y_from: float, density: float) -> float:
	x = roundf(x / 8.0) * 8.0
	var g := ground(x, y_from)
	var y := floorf(g / 8.0) * 8.0
	while y > g - height:
		w.apply_brush(Vector2(x, y), 1.0, density, WorldGen.MAT_FELT, Rect2(), null, WorldGen.MAT_SOFT)
		y -= 8.0
	await wait(0.2)
	return g


func clear_food(at: Vector2, r: float) -> void:
	for n in get_tree().get_nodes_in_group(&"food"):
		if (n as Node2D).global_position.distance_to(at) < r and not n is AlgaePatch:
			n.queue_free()


func carve(rect: Rect2) -> void:
	var y := rect.position.y
	while y <= rect.end.y:
		var x := rect.position.x
		while x <= rect.end.x:
			w.apply_brush(Vector2(x, y), 5.0, -60.0, WorldGen.MAT_FELT)
			x += 4.0
		y += 4.0
	await wait(0.2)


func fill(rect: Rect2, v := 1.0) -> void:
	var a := WaterSim.world_to_cell(rect.position)
	var b := WaterSim.world_to_cell(rect.end)
	for j in range(a.y, b.y + 1):
		for i in range(a.x, b.x + 1):
			if not WaterSim.is_solid_cell(Vector2i(i, j)) and (v <= 0.0 or WaterSim.is_open_to_sky(WaterSim.cell_to_world(Vector2i(i, j)))):
				WaterSim.set_volume(Vector2i(i, j), v)


## Woda nad gruntem (bez jaskin pod spodem) miedzy x0 i x1, do poziomu `level`.
func pool(x0: float, x1: float, level: float) -> void:
	var x := x0
	while x < x1:
		var g := ground(x, level - 6.0)
		var y := level
		while y < g:
			var c := WaterSim.world_to_cell(Vector2(x, y))
			if not WaterSim.is_solid_cell(c):
				WaterSim.set_volume(c, 1.0)
			y += 8.0
		x += 8.0


func drain(rect: Rect2) -> void:
	fill(rect, 0.0)


func bed(at: Vector2, mass: int) -> AlgaePatch:
	var b := w.add_patch(at)
	b.cap = maxi(3, mass)
	b.mass = mass
	b._touch()
	return b


func young(n: int) -> void:
	GameState.colony = n
	for c in w.find_children("*", "BurrowColony", true, false):
		(c as BurrowColony)._on_colony_changed(n, 0)


# ---------------------------------------------------------------- ujecia

func _shot_dam() -> void:
	drain(Rect2(-100, 180, 600, 180))
	var x := 216.0
	clear_food(Vector2(x, 280), 60.0)
	var g := await wall(x, 40.0, 200.0, 11.0)
	await wall(x + 8.0, 40.0, 200.0, 11.0)
	await put(Vector2(x + 32.0, ground(x + 32.0, g - 30.0) - 2.0), true)
	var broken := [false]
	EventBus.water_breach.connect(func(_at: Vector2, _v: float) -> void: broken[0] = true)
	frame_at(Vector2(x + 8.0, g - 14.0), Vector2(x + 96.0, g + 14.0), 6.0)
	for i in 20:
		pool(150.0, x - 2.0, g - 20.0)
		await get_tree().physics_frame
	roll(9.0)
	await wait_pool(0.5, x, g)
	paint(&"brush_dig", [Vector2(x + 6, g - 10), Vector2(x + 2, g - 9), Vector2(x - 2, g - 8), Vector2(x - 4, g - 6), Vector2(x, g - 3)], 0.6)
	while _left > 0:
		if not broken[0]:
			pool(150.0, x - 2.0, g - 20.0)
		elif _count % 6 == 0 and _count < 260:
			pool(150.0, 184.0, g - 22.0)
		await get_tree().process_frame


func wait_pool(s: float, x: float, g: float) -> void:
	for i in int(s * 60.0):
		pool(150.0, x - 2.0, g - 20.0)
		await get_tree().physics_frame


func _shot_nibble() -> void:
	var x := 214.0
	var g := ground(x, 200.0)
	bed(Vector2(x, g), 4)
	await put(Vector2(x - 34.0, ground(x - 34.0, 200.0) - 2.0))
	frame_at(Vector2(x - 24.0, g - 14.0))
	roll(3.5)
	await go(x - 11.0)
	tap(&"interact", 3.0)
	await cut()


func _shot_home() -> void:
	await put(Vector2(116, 262))
	frame_at(Vector2(140, 246), Vector2(152, 246), 3.5)
	roll(3.6)
	await wait(0.6)
	await go(170.0)
	await cut()


func _shot_dig() -> void:
	var x := 176.0
	drain(Rect2(-100, 100, 600, 300))
	await put(Vector2(x, ground(x, 200.0) - 2.0))
	hud(true)
	roll(3.5)
	var c := p.global_position
	await paint(&"brush_dig", [c + Vector2(13, 16), c + Vector2(15, 22), c + Vector2(20, 26), c + Vector2(26, 28)], 0.85)
	await cut()


func _shot_pile() -> void:
	var x := 268.0
	drain(Rect2(-100, 100, 600, 300))
	clear_food(Vector2(230, 290), 60.0)
	await put(Vector2(x, ground(x, 270.0) - 2.0), true)
	p.brush.carry = {WorldGen.MAT_SOFT: 24.0}
	p.brush.pile_mat = WorldGen.MAT_SOFT
	var c := p.global_position
	frame_at(c + Vector2(-34, -12))
	WaterSim.add_source(WaterSim.world_to_cell(Vector2(186, ground(186, 240.0) - 6.0)), 900.0)
	roll(6.0)
	await paint(&"brush_pile", [c + Vector2(-31, 1), c + Vector2(-32, -6), c + Vector2(-32, -10)], 0.24)
	await go(x + 6.0)
	await cut()


func _shot_plant() -> void:
	var x := 152.0
	drain(Rect2(-200, 100, 700, 340))
	clear_food(Vector2(x, 310), 90.0)
	await put(Vector2(x, ground(x, 290.0) - 2.0))
	drain(Rect2(-200, 100, 700, 340))
	GameState.seedling = {"wild": true}
	frame_at(p.global_position + Vector2(4, -20))
	roll(8.5)
	await wait(0.3)
	await tap(&"interact")
	var b: AlgaePatch = null
	for n in get_tree().get_nodes_in_group(&"patches"):
		if (n as AlgaePatch).planted and (n as Node2D).global_position.distance_to(p.global_position) < 40.0:
			b = n
	var spring := WaterSim.add_source(WaterSim.world_to_cell(Vector2(112, ground(112, 280.0) - 6.0)), 300.0)
	await go(b.global_position.x - 16.0)
	while _count < 210:
		await get_tree().process_frame
	# ciecie w tym samym kadrze: dwa ranki pozniej
	b._on_new_day()
	b._on_new_day()
	WaterSim.remove_source(spring)
	print("NOTE bed mass=%d moist=%s" % [b.mass, b.is_moist()])
	p.global_position = Vector2(b.global_position.x + 48.0, ground(b.global_position.x + 48.0, 290.0) - 1.0)
	p.facing_left = true
	await go(b.global_position.x + 11.0)
	tap(&"interact", 3.0)
	await cut()


func _shot_climb() -> void:
	drain(Rect2(300, 100, 300, 300))
	await put(Vector2(392, 268))
	roll(3.0)
	Input.action_press(&"move_right")
	Input.action_press(&"move_up")
	await cut()


func _shot_ceiling() -> void:
	drain(Rect2(-100, 100, 600, 300))
	await put(Vector2(112, 212))
	roll(3.0)
	Input.action_press(&"move_right")
	await cut()


func _shot_swim() -> void:
	var food: Node2D = null
	for n in get_tree().get_nodes_in_group(&"food"):
		if n is ResourceNode and (food == null or (n as Node2D).global_position.distance_to(Vector2(280, 300)) < food.global_position.distance_to(Vector2(280, 300))):
			food = n
	var x := food.global_position.x + 34.0
	await put(Vector2(x, ground(x, 250.0) - 2.0), true)
	roll(3.0)
	await go(food.global_position.x + 13.0)
	tap(&"pierce")
	await cut()


func _shot_tun() -> void:
	drain(Rect2(300, 100, 300, 300))
	await put(Vector2(434, 262))
	frame_at(Vector2(432, 296))
	var c := p.global_position
	roll(9.0)
	await paint(&"brush_dig", [c + Vector2(1, 14), c + Vector2(4, 20), c + Vector2(-2, 24), c + Vector2(2, 28)], 0.8)
	WaterSim.add_source(WaterSim.world_to_cell(c + Vector2(4, -10)), 900.0)
	await cut()


func _shot_young() -> void:
	young(5)
	await put(Vector2(244, 300))
	frame_at(Vector2(268, 286), Vector2(284, 284), 3.5)
	roll(3.6)
	await wait(0.4)
	await go(306.0)
	await cut()


func _shot_dry() -> void:
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DRYING_WARNING)
	WeatherManager.phase_timer = 40.0
	await put(Vector2(330, 280), true)
	p.hydration = 44.0
	roll(3.5)
	Input.action_press(&"move_left")
	await cut()


func _drought() -> void:
	drain(Rect2(-600, 100, 1800, 700))
	WeatherManager.great_drought_active = true
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	EventBus.great_drought_started.emit()
	await wait(4.0)


func _shot_wither() -> void:
	var x := 170.0
	clear_food(Vector2(x, 310), 60.0)
	var b := bed(Vector2(x, ground(x, 280.0)), 4)
	await put(Vector2(x - 40, ground(x - 40, 280.0) - 2.0))
	await _drought()
	frame_at(b.global_position + Vector2(-10, -18))
	roll(3.5)
	await wait(1.2)
	b.dry_days = 9
	b._on_new_day()
	await cut()


func _shot_curl() -> void:
	await put(Vector2(150, 260))
	await _drought()
	p.hydration = 70.0
	roll(5.0)
	await hold(&"move_right", 1.3)
	tap(&"curl", 10.0)
	await cut()


func _shot_source() -> void:
	Juice._font = null # napis nad czopem nie miesci sie w pionowym kadrze; mowi obraz
	var r := w.gen.stamps.plug_rect()
	await put(r.get_center() + Vector2(-26, -14))
	frame_at(Vector2(r.get_center().x, r.get_center().y - 6.0))
	roll(8.0)
	await wait(0.5)
	await go(r.get_center().x - 9.0)
	await tap(&"pierce")
	await wait(2.2)
	await go(r.get_center().x + 52.0, 4.0)
	await cut()


func _shot_end() -> void:
	young(6)
	await _drought()
	await put(Vector2(250, 300))
	(w.get_node("DroughtSky") as DroughtSky).start_finale()
	WeatherManager.great_drought_active = false
	WeatherManager.set_phase(WeatherManager.WeatherPhase.HUMID)
	await wait(2.5)
	frame_at(Vector2(256, 270))
	roll(7.2)
	await wait(1.5)
	await go(290.0)
	await cut()
