extends Node
## Zrzuty zblizen gracza: film wody, ladunek, zwijanie, wodospad, deszcz.
## godot --path . res://tools/dev/BodyShots.tscn -- <prefiks>
## Kazda klatka to wycinek 96x64 wokol gracza; arkusze skladaja sie z kolejnych klatek.

const CROP := Vector2i(96, 64)
var w: InfiniteMoss
var p: Player
var out := ""


func _ready() -> void:
	call_deferred("_run")


func _grab() -> Image:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var sp := get_viewport().get_canvas_transform() * p.global_position
	var r := Rect2i(Vector2i(sp) - CROP / 2 - Vector2i(0, 8), CROP)
	r.position = r.position.clamp(Vector2i.ZERO, Vector2i(320, 180) - CROP)
	return img.get_region(r)


func _sheet(name_: String, n: int, every: int, each: Callable = Callable()) -> void:
	var s := Image.create(CROP.x * 4, CROP.y * ceili(n / 4.0), false, Image.FORMAT_RGB8)
	for k in n:
		for _i in every:
			if each.is_valid():
				each.call(k)
			await get_tree().process_frame
		var g: Image = await _grab()
		g.convert(Image.FORMAT_RGB8)
		s.blit_rect(g, Rect2i(Vector2i.ZERO, CROP), Vector2i((k % 4) * CROP.x, (k / 4) * CROP.y))
	s.resize(s.get_width() * 3, s.get_height() * 3, Image.INTERPOLATE_NEAREST)
	s.save_png("%s_%s.png" % [out, name_])
	print("shot ", name_, " ", p.state_machine.get_state_name(), " ", p.global_position)


func _pool(c: Vector2, half: int, depth: int) -> void:
	# wykuta misa z woda pod graczem
	for x in range(-half, half + 1, 6):
		for y in range(-26, depth, 6):
			w.apply_brush(c + Vector2(x, y), 6.0, -9.0, WorldGen.MAT_FELT)
	var cc := WaterSim.world_to_cell(c)
	for i in range(-half / 8 - 1, half / 8 + 2):
		for j in range(0, depth / 8 + 1):
			var k := cc + Vector2i(i, j)
			if not WaterSim.is_solid_cell(k):
				WaterSim.set_volume(k, 1.0)


func _run() -> void:
	WeatherManager.auto_cycle = false
	out = OS.get_cmdline_user_args()[0]
	InfiniteMoss.pending_seed = 123
	w = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	p = w.player
	for i in 40:
		await get_tree().process_frame
	var home := p.global_position
	# ladunek
	p.brush.carry = {WorldGen.MAT_SOFT: 8.0, WorldGen.MAT_MOSS: 8.0, WorldGen.MAT_FELT: 8.0}
	p.brush.carry_changed.emit(p.brush.carry_mass(), p.brush.carry_cap)
	Input.action_press(&"move_right")
	await _sheet("load", 8, 8)
	Input.action_release(&"move_right")
	Input.action_press(&"curl")
	var ev := InputEventAction.new()
	ev.action = &"curl"
	ev.pressed = true
	Input.parse_input_event(ev)
	await _sheet("curl", 8, 12)
	Input.action_release(&"curl")
	Input.action_press(&"move_left")
	for i in 60:
		await get_tree().process_frame
	Input.action_release(&"move_left")
	# woda
	p.brush.carry = {}
	p.brush.carry_changed.emit(0.0, p.brush.carry_cap)
	p.global_position = home
	_pool(home + Vector2(0, 6), 30, 22)
	p.global_position = home + Vector2(0, 14)
	Input.action_press(&"move_up")
	await _sheet("water", 8, 5)
	Input.action_press(&"move_right")
	await _sheet("exit", 16, 3)
	Input.action_release(&"move_right")
	Input.action_release(&"move_up")
	# wodospad: szyb 6x10 komorek z polka u gory
	p.global_position = home
	var top := home + Vector2(120, -10)
	for x in range(-24, 25, 6):
		for y in range(-40, 50, 6):
			w.apply_brush(top + Vector2(x, y), 6.0, -9.0, WorldGen.MAT_FELT)
	p.global_position = top + Vector2(-14, 40)
	WaterSim.add_source(WaterSim.world_to_cell(top + Vector2(4, -36)), 700.0)
	await _sheet("fall", 8, 20)
	WaterSim.add_rain(1.0, 6.0)
	p.hydration = 20.0
	await _sheet("rain", 4, 30)
	print("hydration po 2 s deszczu ", p.hydration)
	get_tree().quit()
