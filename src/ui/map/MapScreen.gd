class_name MapScreen
extends CanvasLayer
## Mapa (SPEC §12): kartka z kory. Czas stoi. Odslania sie tylko to, gdzie niesporczak byl.
## Ruch przesuwa, interakcja stawia/zdejmuje znacznik (przy norce z nagroda Swietlika: szybka podroz),
## dzgniecie zmienia przyblizenie, M / Select / Esc zamyka. Teren na kartce to prawdziwy obraz swiata
## (SubViewport z ta sama scena), a kropki pokazuja, ktoredy gracz naprawde szedl.

const CELL := 8.0
const VIEW := Rect2(20, 29, 288, 126)
## Deska pod mapa; tekstura okna ma z prawej i z dolu szerszy margines na mech.
const FRAME_RECT := Rect2(0, 10, 328, 166)
## Piksele kartki na komorke: caly swiat, okolica, z bliska.
const ZOOMS := [0.75, 2.0, 4.0]
const KIT := "res://assets/sprites/ui/kit/"
const PAN_SPEED := 90.0
const TEXT := Color("f5e6b8")

var _canvas: _Sheet
var _canvas_pic: _Picture
var _port: SubViewport
## Kawalki swiata, ktore dopiero sie buduja; zdjecie powtarza sie, gdy beda gotowe.
var _waiting: Array[int] = []
var _cols := 0
var _rows := 0
var _center := Vector2.ZERO   # srodek widoku w komorkach
var _zoom := 2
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
	var back := _Back.new()
	add_child(back)
	_canvas_pic = _Picture.new()
	_canvas_pic.map = self
	var mat := ShaderMaterial.new()
	mat.shader = load("res://assets/shaders/map_sheet.gdshader") as Shader
	mat.set_shader_parameter(&"cells", Vector2(_cols, _rows))
	_canvas_pic.material = mat
	add_child(_canvas_pic)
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
	if GameState.walked.size() != _cols * _rows:
		GameState.walked.resize(_cols * _rows)
		GameState.walked.fill(0)
	if c.x >= 0 and c.y >= 0 and c.x < _cols and c.y < _rows:
		GameState.walked[c.y * _cols + c.x] = 1
	for j in range(maxi(0, c.y - n), mini(_rows, c.y + n + 1)):
		for i in range(maxi(0, c.x - n), mini(_cols, c.x + n + 1)):
			if Vector2(i - c.x, j - c.y).length() * CELL <= r:
				GameState.seen[j * _cols + i] = 1


func open() -> void:
	var p := _player()
	if visible or p == null or Coop.is_paused():
		return
	reveal(p.global_position)
	_take_picture()
	var m := _canvas_pic.material as ShaderMaterial
	m.set_shader_parameter(&"fog", _mask(GameState.seen))
	m.set_shader_parameter(&"trail", _mask(GameState.walked))
	m.set_shader_parameter(&"water", _mask(_wet_cells()))
	_center = Vector2(cell_of(p.global_position))
	visible = true
	Coop.set_paused(true)  # M12-E4: czas stoi, skubanie i kopanie sie urywaja
	Sfx.play(&"map_open", Juice.tone.bind(0.7, -12.0))
	_canvas.queue_redraw()


func close() -> void:
	if not visible:
		return
	visible = false
	_drop_picture()
	Coop.set_paused(false)
	Sfx.play(&"map_close", Juice.tone.bind(0.6, -14.0))


## Zdjecie calego swiata: ta sama scena, tylko oczami drugiej kamery. Robi sie raz na otwarcie.
func _take_picture() -> void:
	var w := _world() as InfiniteMoss
	_waiting.clear()
	if w == null:
		return
	# po wczytaniu zapisu dalekie, odkryte kawalki nie sa jeszcze zbudowane: dobuduj je teraz
	for k in range(WorldGen.CHUNK_MIN, WorldGen.CHUNK_MAX + 1):
		if _seen_in_chunk(k):
			var ch := w._make_chunk(k)
			if ch != null and not ch.is_done():
				_waiting.append(k)
	if _port == null:
		_port = SubViewport.new()
		_port.size = Vector2i(int(WorldGen.X_MAX - WorldGen.X_MIN), int(_rows * CELL))
		_port.world_2d = w.get_world_2d()
		_port.transparent_bg = true
		_port.snap_2d_transforms_to_pixel = true
		_port.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
		_port.handle_input_locally = false
		# bez postaci i bez tla za kamera, gdy SmoothView rozdzielil warstwy
		_port.canvas_cull_mask = SmoothView.WORLD | SmoothView.FRONT if w.view != null else SmoothView.SCREEN_UI
		add_child(_port)
		_port.canvas_transform = Transform2D(0.0, Vector2(-WorldGen.X_MIN, 0.0))
		RenderingServer.viewport_set_environment_mode(_port.get_viewport_rid(), RenderingServer.VIEWPORT_ENVIRONMENT_DISABLED)
	w.show_backdrop(false)
	_port.render_target_update_mode = SubViewport.UPDATE_ONCE
	_canvas_pic.texture = _port.get_texture()


func _drop_picture() -> void:
	if _port == null:
		return
	_canvas_pic.texture = null
	_port.queue_free()
	_port = null
	var w := _world() as InfiniteMoss
	if w != null:
		w.show_backdrop(true)


func _seen_in_chunk(k: int) -> bool:
	var per := int(TerrainChunk.CHUNK_W / CELL)
	var i0 := (k - WorldGen.CHUNK_MIN) * per
	if GameState.seen.size() != _cols * _rows:
		return false
	for j in range(0, _rows, 2):
		for i in range(i0, i0 + per, 2):
			if GameState.seen[j * _cols + i] != 0:
				return true
	return false


func _mask(cells: PackedByteArray) -> ImageTexture:
	var bytes := PackedByteArray()
	bytes.resize(_cols * _rows)
	for i in mini(bytes.size(), cells.size()):
		bytes[i] = 255 if cells[i] != 0 else 0
	return ImageTexture.create_from_image(Image.create_from_data(_cols, _rows, false, Image.FORMAT_R8, bytes))


## Odslonieta woda: na zdjeciu jest prawie przezroczysta, wiec kartka podmalowuje ja sama.
func _wet_cells() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(_cols * _rows)
	for i in GameState.seen.size():
		if GameState.seen[i] != 0 and WaterSim.volume_at(world_of(Vector2(i % _cols + 0.5, i / _cols + 0.5))) > 0.3:
			out[i] = 1
	return out


## Ile swiata gracz juz odslonil (0..1).
func explored() -> float:
	return float(GameState.seen.size() - GameState.seen.count(0)) / maxf(1.0, GameState.seen.size())


## Co lezy pod celownikiem: jedno zdanie do paska na dole.
func label_at(cell: Vector2) -> String:
	var best := ""
	var best_d := 14.0 / float(ZOOMS[_zoom])
	for p in places():
		var d := Vector2(cell_of(p.at)).distance_to(cell)
		if d < best_d:
			best_d = d
			best = p.text
	return best


## Znane miejsca: [{at, icon, text}] w kolejnosci rysowania.
func places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for key: Vector2i in GameState.patches:
		var d: Dictionary = GameState.patches[key]
		if not bool(d.planted):
			continue
		var bad := bool(d.dead)
		var dry := int(d.dry) > 0
		out.append({"at": Vector2(key), "icon": &"map_patch_dying" if bad else (&"map_patch_dry" if dry else &"map_patch_wet"),
			"text": "Your bed: withered" if bad else ("Your bed: too dry" if dry else Loc.t("Your bed: %d of %d bites") % [int(d.m), int(d.cap)])})
	for s in GameState.discovered_shelters:
		var home := s.distance_to(GameState.active_shelter_pos) < 10.0
		out.append({"at": s, "icon": &"map_home" if home else &"map_niche", "text": "Home" if home
			else Loc.t("Shelter (slept %d/%d)") % [GameState.settle_nights_at(s), Tuning.economy.settle_nights]})
	for n in get_tree().get_nodes_in_group(&"tuns"):
		var tun := n as Tun
		if is_seen(cell_of(tun.global_position)):
			out.append({"at": tun.global_position, "icon": &"map_tun", "text": "%s's old chamber" % Tun.NAMES[tun.id] if tun.is_awake()
				else "Someone sleeps in here"})
	var src := source_cell()
	if src.x >= 0 and is_seen(src):
		out.append({"at": world_of(Vector2(src)), "icon": &"map_spring", "text": "The Source" if Stamps.is_source_open() else "The Source: clogged"})
	return out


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
		if not Coop.is_paused():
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
	_build_rest()
	_canvas_pic.queue_redraw()
	_canvas.queue_redraw()


## Swiat stoi na pauzie, wiec brakujace kawalki dobudowuje mapa (w tym samym budzecie na klatke).
func _build_rest() -> void:
	if _waiting.is_empty():
		return
	var w := _world() as InfiniteMoss
	w._stream_chunks(_waiting)
	if _waiting.all(func(k: int) -> bool: return w.chunks[k].is_done()):
		_waiting.clear()
		_port.render_target_update_mode = SubViewport.UPDATE_ONCE


func _input(e: InputEvent) -> void:
	if not visible:
		# Select zostawiamy swiatu: tam trzymany jest skrotem debug
		var select := e is InputEventJoypadButton and (e as InputEventJoypadButton).button_index == JOY_BUTTON_BACK
		if e.is_action_pressed(&"map") and not select and not Coop.is_paused():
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
	# caly swiat miesci sie na kartce, wiec stoi, a rusza sie celownik
	var mid := Vector2(_cols, _rows) * 0.5 if _zoom == 0 else _center
	return (VIEW.get_center() + (cell - mid) * ZOOMS[_zoom]).round()


## Kora pod mapa: rama i nieodkryte miejsca.
class _Back extends Node2D:
	const FRAME := preload("res://assets/sprites/ui/kit/win_options.png")

	func _draw() -> void:
		draw_rect(Rect2(0, 0, 320, 180), Color(0.04, 0.02, 0.03, 0.82))
		var box := StyleBoxTexture.new()
		box.texture = FRAME
		# rozciaga sie tylko srodek belek: sloje i tak biegna poziomo
		box.texture_margin_left = 100
		box.texture_margin_right = 100
		box.texture_margin_top = 60
		box.texture_margin_bottom = 60
		draw_style_box(box, FRAME_RECT)


class _Picture extends Node2D:
	var map: MapScreen
	var texture: Texture2D

	func _draw() -> void:
		if texture == null:
			return
		var z: float = ZOOMS[map._zoom]
		var world := Vector2(map._cols, map._rows)
		(material as ShaderMaterial).set_shader_parameter(&"sheet", (world * z).round())
		var origin := map.to_screen(Vector2.ZERO)
		var dst := Rect2(origin, world * z).intersection(VIEW)
		if dst.has_area():
			draw_texture_rect_region(texture, dst, Rect2((dst.position - origin) / z * CELL, dst.size / z * CELL))


class _Sheet extends Node2D:
	var map: MapScreen
	var _icons := {}

	func _icon(id: StringName, at: Vector2) -> void:
		if not VIEW.has_point(at):
			return
		if not _icons.has(id):
			_icons[id] = load(KIT + id + ".png")
		var t: Texture2D = _icons[id]
		var p := (at - t.get_size() * 0.5).round()
		# ciemny obrys, zeby ikona nie ginela na mchu
		for o: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			draw_texture(t, p + o, Color(0.03, 0.02, 0.03, 0.9) * Color(0, 0, 0, 1))
		draw_texture(t, p)

	func _draw() -> void:
		var m := map
		_borders()
		for p in m.places():
			_icon(p.icon, m.to_screen(Vector2(m.cell_of(p.at))))
		# bonus Swietlika: jedzenie w odslonietych miejscach
		if GameState.has_boon(&"light"):
			for n in m.get_tree().get_nodes_in_group(&"food"):
				var food := n as Node2D
				if not bool(food.get(&"is_collected")) and m.is_seen(m.cell_of(food.global_position)):
					var fp := m.to_screen(Vector2(m.cell_of(food.global_position)))
					if VIEW.has_point(fp):
						draw_rect(Rect2(fp, Vector2(2, 2)), GameState.food_color(food.call(&"get_food_id")))
		for c in GameState.map_marks:
			_icon(&"map_marker", m.to_screen(Vector2(c)) + Vector2(0, -4))
		var pl := m._player()
		if pl != null and fmod(m._t, 0.8) < 0.6:
			_icon(&"map_player", m.to_screen(Vector2(m.cell_of(pl.global_position))))
		var cross := m.to_screen(m._center)
		for d: Vector2 in [Vector2(-5, 0), Vector2(3, 0)]:
			draw_rect(Rect2(cross + d, Vector2(3, 1)), Color(1, 1, 1, 0.7))
		for d: Vector2 in [Vector2(0, -5), Vector2(0, 3)]:
			draw_rect(Rect2(cross + d, Vector2(1, 3)), Color(1, 1, 1, 0.7))
		_text(Vector2(8, 9), Loc.t("Day %d - %s") % [GameState.rains + 1, Loc.t(WeatherManager.weather_kind)])
		var known := Loc.t("explored %d%%") % int(round(m.explored() * 100.0))
		_text(Vector2(160.0 - _w(known) * 0.5, 9), known)
		var home := Loc.t("home ~%d s") % m.home_seconds()
		_text(Vector2(310.0 - _w(home), 9), home)
		var label := m.label_at(m._center)
		if label != "":
			var at := Vector2(roundf(160.0 - _w(label) * 0.5), VIEW.end.y - 8.0)
			draw_rect(Rect2(at + Vector2(-4, -9), Vector2(_w(label) + 8.0, 12)), Color(0.04, 0.03, 0.05, 0.8))
			_text(at, label)
		var travel := m.travel_target() != Vector2.INF
		_text(Vector2(10, 176), Loc.t("[%s] %s  [%s] zoom  [%s] close") % [InputPrompts.button_name(&"interact"),
				Loc.t("travel" if travel else "mark"), InputPrompts.button_name(&"pierce"),
				KeyBindings.label(&"map", InputPrompts.current_device != InputPrompts.DeviceType.KEYBOARD,
						int(InputPrompts.current_device))])

	## Swiat ma granice: kwarcowa sciana po bokach, niebo u gory, skala na dole.
	func _borders() -> void:
		var a := map.to_screen(Vector2.ZERO)
		var b := map.to_screen(Vector2(map._cols, map._rows))
		var col := Color("8fb6c4", 0.55)
		for x: float in [a.x - 1.0, b.x]:
			if x > VIEW.position.x and x < VIEW.end.x:
				_dash(Vector2(x, maxf(a.y, VIEW.position.y)), Vector2(x, minf(b.y, VIEW.end.y)), col)
		for y: float in [a.y - 1.0, b.y]:
			if y > VIEW.position.y and y < VIEW.end.y:
				_dash(Vector2(maxf(a.x, VIEW.position.x), y), Vector2(minf(b.x, VIEW.end.x), y), col)

	func _dash(from: Vector2, to: Vector2, col: Color) -> void:
		var d := (to - from).normalized()
		var n := int(from.distance_to(to) / 6.0)
		for i in n:
			draw_rect(Rect2((from + d * i * 6.0).round(), Vector2(1, 1) + d * 2.0), col)

	func _w(s: String) -> float:
		s = Loc.t(s)
		return map._font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x

	func _text(at: Vector2, s: String) -> void:
		s = Loc.t(s)
		draw_string(map._font, at + Vector2(1, 1), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color("0b0709"))
		draw_string(map._font, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, TEXT)
