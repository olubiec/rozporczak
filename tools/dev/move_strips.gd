extends Node2D
## Paski klatek ruchu niesporczaka: zawracanie, gorki, narozniki. Do oceny animacji (C-16).
##   xvfb-run godot --fixed-fps 60 --path . --resolution 320x180 res://tools/dev/MoveStrips.tscn -- <plik.png>

const CELL := Vector2i(64, 52)
const COLS := 14
const HILLS: Array[Vector2] = [Vector2(400, 60), Vector2(430, 44), Vector2(460, 60), Vector2(474, 48), Vector2(490, 48),
	Vector2(504, 62), Vector2(520, 62), Vector2(540, 40), Vector2(556, 40), Vector2(580, 60), Vector2(640, 60)]

var p: Player
var _rows: Array[Image] = []


func _ready() -> void:
	_run.call_deferred()


func _ground(points: PackedVector2Array) -> void:
	var b := StaticBody2D.new()
	var c := CollisionPolygon2D.new()
	c.polygon = points
	b.add_child(c)
	var v := Polygon2D.new()
	v.polygon = points
	v.color = Color("2e4a3a")
	b.add_child(v)
	add_child(b)


func _press(acts: Array) -> void:
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if acts.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


func _place(at: Vector2) -> void:
	_press([])
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.is_wall_climbing = false
	p.state_machine.transition_to(&"Crawl")
	p.reset_physics_interpolation()
	p.rig.snap_to_player()
	for i in 30:
		await get_tree().physics_frame


## Jeden pasek: COLS klatek co `step` taktow, przy klawiszach `acts`.
func _strip(title: String, acts: Array, step: int) -> void:
	_press(acts)
	var row := Image.create(CELL.x * COLS, CELL.y, false, Image.FORMAT_RGB8)
	for i in COLS:
		for k in step:
			await get_tree().physics_frame
			p.hydration = p.max_hydration
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.convert(Image.FORMAT_RGB8)
		var at := Vector2i(get_viewport().get_canvas_transform() * (p.global_position + Vector2(0, -5))) - CELL / 2
		at = at.clamp(Vector2i.ZERO, im.get_size() - CELL)
		row.blit_rect(im, Rect2i(at, CELL), Vector2i(i * CELL.x, 0))
	_rows.append(row)
	print("pasek ", _rows.size(), ": ", title)


func _run() -> void:
	RenderingServer.set_default_clear_color(Color("0b1512"))
	_ground([Vector2(-200, 60), Vector2(200, 60), Vector2(200, 160), Vector2(-200, 160)])
	_ground([Vector2(100, -60), Vector2(200, -60), Vector2(200, 60), Vector2(100, 60)])
	var hills := PackedVector2Array(HILLS)
	hills.append_array([Vector2(640, 160), Vector2(400, 160)])
	_ground(hills)
	p = load("res://src/player/Player.tscn").instantiate()
	add_child(p)
	WaterSim.detach()
	p.smooth_camera.limit_right = 10000
	p.smooth_camera.limit_left = -10000
	p.smooth_camera.limit_top = -10000
	if OS.get_cmdline_user_args().size() > 1 and OS.get_cmdline_user_args()[1] == "slide":
		await _slides()
		_save()
		return
	if OS.get_cmdline_user_args().size() > 1:
		await _ceilings()
		_save()
		return
	await _place(Vector2(-40, 60))
	_press([&"move_right"])
	for i in 60:
		await get_tree().physics_frame
	await _strip("zawracanie w ruchu, co 2 takty", [&"move_left"], 2)
	await _strip("z powrotem w prawo, co 2 takty", [&"move_right"], 2)
	_press([&"move_left"])
	for i in 7:
		await get_tree().physics_frame
	await _strip("szarpniecie: lewo na 7 taktow i znow prawo", [&"move_right"], 1)
	await _place(Vector2(408, 56))
	await _strip("gorki 1", [&"move_right"], 14)
	await _strip("gorki 2", [&"move_right"], 14)
	await _strip("gorki, zawracanie na zboczu", [&"move_left"], 2)
	await _place(Vector2(80, 60))
	await _strip("ziemia na sciane", [&"move_right", &"move_up"], 5)
	await _strip("zawracanie na scianie", [&"move_down"], 3)
	await _place(Vector2(130, -60))
	await _strip("krawedz: z gory na sciane", [&"move_left", &"move_down"], 9)
	# polki nad przepascia: krawedz na samym klawiszu w bok, szczelina miedzy polkami, strome zbocze
	_ground([Vector2(1000, 0), Vector2(1080, 0), Vector2(1080, 90), Vector2(1000, 90)])
	_ground([Vector2(1300, 0), Vector2(1360, 0), Vector2(1360, 90), Vector2(1300, 90)])
	_ground([Vector2(1378, 0), Vector2(1440, 0), Vector2(1440, 90), Vector2(1378, 90)])
	_ground([Vector2(1600, 0), Vector2(1700, 0), Vector2(1716, -40), Vector2(1790, -40), Vector2(1790, 60), Vector2(1600, 60)])
	await _place(Vector2(1064, 0))
	await _strip("krawedz: sam klawisz w prawo", [&"move_right"], 9)
	await _place(Vector2(1344, 0))
	await _strip("szczelina 18 px: sam klawisz w prawo", [&"move_right"], 12)
	await _place(Vector2(1680, 0))
	await _strip("strome zbocze 68 st.: sam klawisz w prawo", [&"move_right"], 12)
	await _place(Vector2(-60, 60))
	await _strip("ruszanie", [&"move_right"], 2)
	await _strip("zatrzymanie", [], 2)
	p.global_position = Vector2(-60, 20)
	p.velocity = Vector2.ZERO
	while not p.is_on_floor() or p.global_position.y < 55.0:
		await get_tree().physics_frame
	await _strip("ladowanie", [], 1)
	_save()


## Rynna bez wody: prad udaje podstawiony WaterSlide.
class Chute extends WaterSlide:
	var on := true
	func step(_delta: float, axis: float = 0.0) -> bool:
		active = on
		dir = 1.0
		steer(axis if axis != 0.0 or not on else 1.0 if riding else axis)
		return riding


func _slides() -> void:
	_ground([Vector2(2000, 0), Vector2(2060, 0), Vector2(2200, 60), Vector2(2300, 60), Vector2(2300, 140), Vector2(2000, 140)])
	var c := Chute.new(p)
	p.add_child(c)
	p.slide = c
	await _place(Vector2(2030, 0))
	await _strip("zjazd: wejscie", [&"move_right"], 6)
	await _strip("zjazd: bez klawisza", [], 5)
	c.on = false
	await _strip("koniec pradu", [&"move_right"], 4)
	c.on = true


## Ziemia - sciana - sufit i z powrotem na ziemie, na wysokosc korytarza h.
func _ceilings() -> void:
	var x := 2000.0
	for h: float in [22.0, 34.0, 60.0]:
		_ground([Vector2(x, 0), Vector2(x + 160, 0), Vector2(x + 160, 60), Vector2(x, 60)])
		_ground([Vector2(x + 120, -h), Vector2(x + 160, -h), Vector2(x + 160, 0), Vector2(x + 120, 0)])
		_ground([Vector2(x, -h - 40), Vector2(x + 160, -h - 40), Vector2(x + 160, -h), Vector2(x, -h)])
		await _place(Vector2(x + 100, 0))
		await _strip("h=%d: ziemia, sciana, sufit" % h, [&"move_right", &"move_up"], 5)
		await _strip("h=%d: dalej" % h, [&"move_up"] if h > 50.0 else [&"move_left", &"move_up"], 5)
		_press([&"move_left"])
		for i in 40:
			await get_tree().physics_frame
		await _strip("h=%d: puszcza sie sufitu w dol" % h, [&"move_down"], 3)
		if h > 30.0 and h < 50.0:
			# drugi raz na sufit, tym razem schodzi po scianie, a pod koniec spada zwijajac sie
			await _place(Vector2(x + 105, 0))
			_press([&"move_right", &"move_up"])
			for i in 170:
				await get_tree().physics_frame
			await _strip("zejscie z sufitu po scianie", [&"move_right"], 6)
			await _strip("i na ziemie", [&"move_down"], 6)
			await _strip("i dalej", [&"move_left"], 6)
		x += 400.0


func _save() -> void:
	_press([])
	var sheet := Image.create(CELL.x * COLS, CELL.y * _rows.size(), false, Image.FORMAT_RGB8)
	for i in _rows.size():
		sheet.blit_rect(_rows[i], Rect2i(Vector2i.ZERO, _rows[i].get_size()), Vector2i(0, i * CELL.y))
	sheet.resize(sheet.get_width() * 2, sheet.get_height() * 2, Image.INTERPOLATE_NEAREST)
	sheet.save_png(OS.get_cmdline_user_args()[0])
	get_tree().quit()
