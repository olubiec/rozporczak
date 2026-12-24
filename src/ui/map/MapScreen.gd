class_name MapScreen
extends CanvasLayer
## Mapa (SPEC §12): kartka z kory. Czas stoi. Odslania sie tylko to, gdzie niesporczak byl.
## Ruch przesuwa, interakcja stawia/zdejmuje znacznik (przy norce z nagroda Swietlika: szybka podroz),
## dzgniecie zmienia przyblizenie, M / Select / Esc zamyka.

const CELL := 8.0
const VIEW := Rect2(6, 16, 308, 140)
const ZOOMS := [2.0, 4.0]
const PAN_SPEED := 90.0
const BARK := Color("1e1214")
const EDGE := Color("7e5239")
const TEXT := Color("f5e6b8")
const MAT_COLORS := [Color("8a5f3c"), Color("5f7340"), Color("b9a98f"), Color("5d7a39"), Color("4c6a37")]
const AIR := Color("2a1c1d")
const WATER := Color("3f9fb8")

var _canvas: _Sheet
var _tex: ImageTexture
var _cols := 0
var _rows := 0
var _center := Vector2.ZERO   # srodek widoku w komorkach
var _zoom := 1
var _reveal_t := 0.0
var _t := 0.0
var _font: Font


func _ready() -> void:
	layer = 92
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"map_screen")
	_cols = int((WorldGen.X_MAX - WorldGen.X_MIN) / CELL)
	_rows = TerrainChunk.NY
	_font = load("res://assets/fonts/pixel_8px.fnt")
	_canvas = _Sheet.new()
	_canvas.map = self
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(_canvas)


func _world() -> Node:
	return get_tree().get_first_node_in_group(&"terrain_world")


func _player() -> Player:
	return get_tree().get_first_node_in_group(&"player") as Player


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - WorldGen.X_MIN) / CELL), floori(p.y / CELL))


func world_of(c: Vector2) -> Vector2:
	return Vector2(WorldGen.X_MIN + c.x * CELL, c.y * CELL)


func is_seen(c: Vector2i) -> bool:
	if c.x < 0 or c.y < 0 or c.x >= _cols or c.y >= _rows or GameState.seen.size() != _cols * _rows:
		return false
	return GameState.seen[c.y * _cols + c.x] != 0


## Komorka Zrodla albo (-1, -1) w swiecie bez stempli.
func source_cell() -> Vector2i:
	var w := _world() as InfiniteMoss
	return cell_of(w.gen.stamps.source) if w != null and w.gen != null else Vector2i(-1, -1)


## Odslania komorki w promieniu fog_reveal_radius od punktu.
func reveal(at: Vector2) -> void:
	if GameState.seen.size() != _cols * _rows:
		GameState.seen.resize(_cols * _rows)
		GameState.seen.fill(0)
	var r: float = Tuning.world.fog_reveal_radius
	var c := cell_of(at)
	var n := ceili(r / CELL)
	for j in range(maxi(0, c.y - n), mini(_rows, c.y + n + 1)):
		for i in range(maxi(0, c.x - n), mini(_cols, c.x + n + 1)):
			if Vector2(i - c.x, j - c.y).length() * CELL <= r:
				GameState.seen[j * _cols + i] = 1


func open() -> void:
	var p := _player()
	if visible or p == null or get_tree().paused:
		return
	reveal(p.global_position)
	_build_image()
	_center = Vector2(cell_of(p.global_position))
	visible = true
	get_tree().paused = true  # M12-E4: czas stoi, skubanie i kopanie sie urywaja
	Sfx.play(&"map_open", Juice.tone.bind(0.7, -12.0))
	_canvas.queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	Sfx.play(&"map_close", Juice.tone.bind(0.6, -14.0))


func _build_image() -> void:
	var w := _world()
	var im := Image.create(_cols, _rows, false, Image.FORMAT_RGBA8)
	for j in _rows:
		for i in _cols:
			var c := Vector2i(i, j)
			if not is_seen(c):
				continue
			var at := world_of(Vector2(i + 0.5, j + 0.5))
			var col := AIR
			if w != null and float(w.density_at(at)) > 0.0:
				col = MAT_COLORS[clampi(int(w.material_at(at)), 0, MAT_COLORS.size() - 1)]
			elif WaterSim.volume_at(at) > 0.2:
				col = WATER
			im.set_pixel(i, j, col)
	_tex = ImageTexture.create_from_image(im)


func toggle_mark() -> void:
	var at := Vector2i(_center.round())
	for k in GameState.map_marks.size():
		if Vector2(GameState.map_marks[k] - at).length() <= 3.0:
			GameState.map_marks.remove_at(k)
			Sfx.play(&"marker_remove", Juice.tone.bind(0.8, -12.0))
			return
	GameState.map_marks.append(at)
	# M12-E2: nowy znacznik zastepuje najstarszy
	while GameState.map_marks.size() > Tuning.world.max_markers:
		GameState.map_marks.pop_front()
	Sfx.play(&"marker_place", Juice.tone.bind(1.3, -10.0))


## Szybka podroz (nagroda Swietlika): celownik przy odwiedzonej norce.
func travel_target() -> Vector2:
	if not GameState.has_boon(&"travel"):
		return Vector2.INF
	for s in GameState.discovered_shelters:
		if Vector2(cell_of(s)).distance_to(_center) <= 3.0 and s.distance_to(GameState.active_shelter_pos) >= 0.0:
			var p := _player()
			if p != null and p.global_position.distance_to(s) > 40.0:
				return s
	return Vector2.INF


func _travel(to: Vector2) -> void:
	var p := _player()
	close()
	p.global_position = to + Vector2(0, -8)
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	if p.smooth_camera != null:
		p.smooth_camera.sync_to_target()
	p.unbury.call_deferred()
	Sfx.play(&"ui_click", Juice.tone.bind(1.8, -6.0))


## Przyblizony czas drogi do aktywnej norki (w linii prostej, z zapasem na omijanie).
func home_seconds() -> int:
	var p := _player()
	if p == null:
		return 0
	var d := p.global_position - GameState.active_shelter_pos
	return int(ceil((absf(d.x) / Tuning.feel.crawl_speed + absf(d.y) / Tuning.feel.climb_speed) * 1.3))


func _process(delta: float) -> void:
	_t += delta
	if not visible:
		if not get_tree().paused:
			_reveal_t -= delta
			if _reveal_t <= 0.0:
				_reveal_t = 0.25
				var p := _player()
				if p != null:
					reveal(p.global_position)
		return
	var move := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	_center += move * PAN_SPEED / ZOOMS[_zoom] * 2.0 * delta
	_center = _center.clamp(Vector2.ZERO, Vector2(_cols, _rows))
	_canvas.queue_redraw()


func _input(e: InputEvent) -> void:
	if not visible:
		# Select zostawiamy swiatu: tam trzymany jest skrotem debug
		var select := e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_BACK
		if e.is_action_pressed(&"map") and not select and not get_tree().paused:
			open()
			get_viewport().set_input_as_handled()
		return
	if e.is_action_pressed(&"map") or e.is_action_pressed(&"pause") or e.is_action_pressed(&"ui_cancel") \
			or (e is InputEventJoypadButton and e.pressed and e.button_index == JOY_BUTTON_B):
		close()
	elif e.is_action_pressed(&"interact"):
		var to := travel_target()
		if to != Vector2.INF:
			_travel(to)
		else:
			toggle_mark()
	elif e.is_action_pressed(&"pierce"):
		_zoom = (_zoom + 1) % ZOOMS.size()
		Sfx.play(&"ui_click", Juice.tone.bind(1.0, -14.0))
	# mapa zjada wszystko, zeby nic nie ruszylo sie pod spodem
	get_viewport().set_input_as_handled()


func to_screen(cell: Vector2) -> Vector2:
	return (VIEW.get_center() + (cell - _center) * ZOOMS[_zoom]).round()


class _Sheet extends Node2D:
	var map: MapScreen

	func _draw() -> void:
		var m := map
		draw_rect(Rect2(0, 0, 320, 180), Color(0.04, 0.02, 0.03, 0.82))
		draw_rect(VIEW.grow(3), EDGE)
		draw_rect(VIEW.grow(2), BARK)
		draw_rect(VIEW, Color("120c0e"))
		var z: float = ZOOMS[m._zoom]
		if m._tex != null:
			var origin := m.to_screen(Vector2.ZERO)
			var src := Rect2((VIEW.position - origin) / z, VIEW.size / z).intersection(Rect2(0, 0, m._cols, m._rows))
			if src.size.x > 0.0 and src.size.y > 0.0:
				draw_texture_rect_region(m._tex, Rect2(origin + src.position * z, src.size * z), src)
		for s in GameState.discovered_shelters:
			_house(m.to_screen(Vector2(m.cell_of(s))), s.distance_to(GameState.active_shelter_pos) < 10.0)
		for key: Vector2i in GameState.patches:
			var d: Dictionary = GameState.patches[key]
			if bool(d.planted):
				_bed(m.to_screen(Vector2(m.cell_of(Vector2(key)))), int(d.dry) == 0 and not bool(d.dead))
		for n in m.get_tree().get_nodes_in_group(&"tuns"):
			var tun := n as Node2D
			if m.is_seen(m.cell_of(tun.global_position)):
				_tun(m.to_screen(Vector2(m.cell_of(tun.global_position))), bool(tun.call(&"is_awake")))
		var src := m.source_cell()
		if src.x >= 0 and m.is_seen(src):
			_source(m.to_screen(Vector2(src)), Stamps.is_source_open())
		# bonus Swietlika: jedzenie w odslonietych miejscach
		if GameState.has_boon(&"light"):
			for n in m.get_tree().get_nodes_in_group(&"food"):
				var food := n as Node2D
				if not bool(food.get(&"is_collected")) and m.is_seen(m.cell_of(food.global_position)):
					var fp := m.to_screen(Vector2(m.cell_of(food.global_position)))
					if VIEW.has_point(fp):
						draw_rect(Rect2(fp, Vector2(2, 2)), GameState.food_color(food.call(&"get_food_id")))
		for c in GameState.map_marks:
			var p := m.to_screen(Vector2(c))
			if VIEW.has_point(p):
				draw_line(p + Vector2(-2, -2), p + Vector2(2, 2), Color("ffc860"), 1.0)
				draw_line(p + Vector2(2, -2), p + Vector2(-2, 2), Color("ffc860"), 1.0)
		var pl := m._player()
		if pl != null:
			var p := m.to_screen(Vector2(m.cell_of(pl.global_position)))
			if VIEW.has_point(p) and fmod(m._t, 0.8) < 0.55:
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("ff7a3a"))
				draw_rect(Rect2(p - Vector2(1, 1), Vector2(2, 2)), Color.WHITE)
		var cross := VIEW.get_center().round()
		for d: Vector2 in [Vector2(-5, 0), Vector2(3, 0)]:
			draw_rect(Rect2(cross + d, Vector2(3, 1)), Color(1, 1, 1, 0.7))
		for d: Vector2 in [Vector2(0, -5), Vector2(0, 3)]:
			draw_rect(Rect2(cross + d, Vector2(1, 3)), Color(1, 1, 1, 0.7))
		_text(Vector2(8, 10), "Day %d - %s" % [GameState.rains + 1, WeatherManager.weather_kind])
		_text(Vector2(190, 10), "home ~%d s" % m.home_seconds())
		var travel := m.travel_target() != Vector2.INF
		_text(Vector2(8, 172), "[%s] %s  [%s] zoom  [%s] close" % [InputPrompts.button_name(&"interact"),
				"travel" if travel else "mark", InputPrompts.button_name(&"pierce"),
				KeyBindings.label(&"map", InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD,
						int(InputPrompts.current_device))])

	func _text(at: Vector2, s: String) -> void:
		draw_string(map._font, at + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("0b0709"))
		draw_string(map._font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TEXT)

	func _house(p: Vector2, active: bool) -> void:
		if not VIEW.has_point(p):
			return
		var col := Color("ffc860") if active else Color("ab7a4c")
		draw_colored_polygon(PackedVector2Array([p + Vector2(-4, 0), p + Vector2(0, -4), p + Vector2(4, 0)]), col)
		draw_rect(Rect2(p + Vector2(-3, 0), Vector2(6, 3)), col)

	## Kropla = wilgotna grzadka, rysa = sucha (M15-E2: ksztalt, nie tylko kolor).
	func _bed(p: Vector2, moist: bool) -> void:
		if not VIEW.has_point(p):
			return
		if moist:
			draw_circle(p, 2.0, Color("9fe6ee"))
			draw_rect(Rect2(p + Vector2(-0.5, -4), Vector2(1, 2)), Color("9fe6ee"))
		else:
			draw_line(p + Vector2(-3, -2), p + Vector2(0, 1), Color("ff9a6a"), 1.0)
			draw_line(p + Vector2(0, 1), p + Vector2(3, -2), Color("ff9a6a"), 1.0)

	## Zrodlo: kropla; zatkane ma na sobie kreske (ksztalt, nie tylko kolor).
	func _source(p: Vector2, open_: bool) -> void:
		if not VIEW.has_point(p):
			return
		var col := Color("9fe6ee") if open_ else Color("5f8f9a")
		draw_arc(p, 5.0, 0.0, TAU, 12, Color(col, 0.7), 1.0)
		draw_circle(p + Vector2(0, 1), 2.0, col)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-2, 1), p + Vector2(0, -3), p + Vector2(2, 1)]), col)
		if not open_:
			draw_rect(Rect2(p + Vector2(-4, -1), Vector2(8, 2)), Color("7d8f52"))

	func _tun(p: Vector2, awake: bool) -> void:
		if not VIEW.has_point(p):
			return
		draw_circle(p, 3.0, Color("e8962f") if awake else Color("86400f"))
		draw_rect(Rect2(p + Vector2(-1, -1), Vector2(2, 2)), Color("ffc860") if awake else Color("2a1c1d"))
