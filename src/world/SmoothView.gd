class_name SmoothView
extends Node
## Plynny obraz przy zachowaniu pikseli. Swiat rysuje sie w 320x180 na siatce pikseli, jak dotad, ale
## gotowe obrazki skladane sa dopiero w rozdzielczosci okna, z ulamkiem piksela. Dzieki temu kamera i
## postac przesuwaja sie w kazdej klatce, a nie skokiem o caly piksel.
##
## Jedno plotno (World2D), trzy obrazki na widok:
##   world  wszystko do wysokosci gracza   przesuniecie = ulamek kamery
##   actor  sama postac (jeden na gracza)                   przesuniecie = ulamek kamery i ulamek postaci
##   front  to, co zaslania postac         przesuniecie = ulamek kamery
## Dwa widoki naraz daja podzielony ekran (gra we dwoje). Bez tego wezla gra rysuje sie po staremu.

## Warstwa domyslna: HUD i menu. Okno rysuje tylko ja, a swiat trafia do niego jako gotowy obrazek.
const SCREEN_UI := 1
const FRONT := 8
const WORLD := 64
const ALL := 0xFFFFE
## Zapas pikseli wokol widoku: tyle najwyzej wychodzi suma ulamkow kamery i postaci.
const MARGIN := 2
const SCREEN := Vector2(320, 180)
## Od tej wysokosci (z_index) rzecz rysuje sie przed graczem (Gameplay ma 1).
const FRONT_Z := 2
const LAYER := 1
## Tyle pikseli wokol gracza zajmuje jego obrazek (cialo, sadzonka, wyciagniete lapy).
const ACTOR_AREA := Vector2(120, 120)

class View:
	var player: Player
	var rect := Rect2(Vector2.ZERO, SCREEN)
	var ports: Array[SubViewport] = []
	var pics: Array[Picture] = []
	var actors: Array[Player] = []          # czyja postac jest na obrazku (null = swiat)

class Picture:
	extends Node2D
	var tex: Texture2D
	var dest := Rect2()
	var src := Rect2()

	func _draw() -> void:
		if dest.has_area():
			draw_texture_rect_region(tex, dest, src)

var world: InfiniteMoss
var views: Array[View] = []
## false: calkowite piksele (tylko podzielony ekran), true: ulamki.
var smooth := true

var _players: Array[Player] = []
var _can_split := false
var _layer: CanvasLayer
var _queue: Array[Node] = []
var _line: ColorRect
var _grade: ShaderMaterial


static func actor_bit(slot: int) -> int:
	return 2 << slot


static func backdrop_bit(slot: int) -> int:
	return 16 << slot


func _init(w: InfiniteMoss) -> void:
	world = w
	name = "SmoothView"
	process_priority = 1000 # po kamerze i po rysunku postaci
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	add_child(_layer)
	_line = ColorRect.new()
	_line.color = Color("0a0806")
	_line.visible = false
	_line.z_index = 1
	_layer.add_child(_line)
	get_tree().node_added.connect(_on_node_added)
	_sort(world, 0, 0)
	var win := get_window()
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	win.snap_2d_transforms_to_pixel = false
	win.canvas_cull_mask = SCREEN_UI
	RenderingServer.viewport_set_environment_mode(win.get_viewport_rid(), RenderingServer.VIEWPORT_ENVIRONMENT_DISABLED)
	_setup_grade()


func _exit_tree() -> void:
	get_tree().node_added.disconnect(_on_node_added)
	var win := get_window()
	win.canvas_cull_mask = 0xFFFFFFFF
	RenderingServer.viewport_set_environment_mode(win.get_viewport_rid(), RenderingServer.VIEWPORT_ENVIRONMENT_INHERIT)
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.snap_2d_transforms_to_pixel = true
	if world.grade_rect != null:
		world.grade_rect.visible = true


## Barwy licza sie na malych obrazkach (_add_grade), a nieruchoma winieta to gotowa tekstura nad nimi.
## Na pelnym oknie ten sam shader czytal i liczyl kilka milionow pikseli w kazdej klatce.
func _setup_grade() -> void:
	if world.grade_rect == null:
		return
	world.grade_rect.visible = false
	_grade = (world.grade_rect.material as ShaderMaterial).duplicate() as ShaderMaterial
	_grade.set_shader_parameter(&"vignette_strength", 0.0)
	var vig := TextureRect.new()
	vig.texture = ImageTexture.create_from_image(vignette_image(world.grade_rect.material as ShaderMaterial))
	vig.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	vig.set_anchors_preset(Control.PRESET_FULL_RECT)
	vig.stretch_mode = TextureRect.STRETCH_SCALE
	vig.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var top := CanvasLayer.new()
	top.layer = (world.grade_rect.get_parent() as CanvasLayer).layer
	top.add_child(vig)
	add_child(top)


## Ta sama winieta co w atmosphere_grade.gdshader, piksel w piksel.
static func vignette_image(m: ShaderMaterial) -> Image:
	var val := func(key: StringName) -> Variant:
		var v: Variant = m.get_shader_parameter(key)
		return v if v != null else RenderingServer.shader_get_parameter_default(m.shader.get_rid(), key)
	if val.call(&"vignette_color") == null: # bez karty (testy) shader nie zna swoich wartosci
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	var col: Color = val.call(&"vignette_color")
	var inner: float = val.call(&"vignette_inner")
	var outer: float = val.call(&"vignette_outer")
	var power: float = val.call(&"vignette_strength")
	var img := Image.create(int(SCREEN.x), int(SCREEN.y), false, Image.FORMAT_RGBA8)
	for y in int(SCREEN.y):
		for x in int(SCREEN.x):
			var uv := (Vector2(x, y) + Vector2(0.5, 0.5)) / SCREEN - Vector2(0.5, 0.5)
			uv.x *= 1.25
			var v := smoothstep(inner, outer, uv.length() * 1.4)
			if v <= 0.0:
				continue
			var a := Vector2i(x % 2, y % 2)
			var b := Vector2i((x / 2) % 2, (y / 2) % 2)
			var bayer := (4.0 * (2 * absi(a.x - a.y) + a.y) + 2.0 * absi(b.x - b.y) + b.y + 0.5) / 16.0
			col.a = floorf(v * 4.0 + bayer * 0.999) / 4.0 * power
			img.set_pixel(x, y, col)
	return img


## Barwienie jednego obrazka, na samym koncu jego rysowania.
func _add_grade(port: SubViewport) -> void:
	if _grade == null:
		return
	var over := CanvasLayer.new()
	over.layer = 1
	var rect := ColorRect.new()
	rect.material = _grade
	rect.size = port.size
	rect.visibility_layer = 0xFFFFF
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.add_child(rect)
	port.add_child(over)


## Susza zmienia barwy: MossCrossSection ustawia material okna, tu idzie to samo.
func set_grade_dryness(d: float) -> void:
	if _grade != null:
		_grade.set_shader_parameter(&"dryness", d)


# ------------------------------------------------------------------ widoki

## Gracze w kolejnosci slotow. `split`: dwoch na jednym urzadzeniu, wiec ekran moze sie dzielic.
func set_players(players: Array[Player], split: bool) -> void:
	_players = players
	_can_split = split and players.size() > 1
	for p in players:
		p.smooth_camera.partner = null
	_players[0].smooth_camera.partner = players[1] if _can_split else null
	_build([players[0]] as Array[Player], [Rect2(Vector2.ZERO, SCREEN)] as Array[Rect2])


## Daleko od siebie: kazdy dostaje pol ekranu, ten z lewej lewe. Obraz w chwili podzialu sie nie przesuwa.
func _update_split() -> void:
	if not _can_split or not is_instance_valid(_players[1]):
		return
	var a := _players[0]
	var b := _players[1]
	var off := (a.global_position - b.global_position).abs()
	var cam_a := a.smooth_camera
	var cam_b := b.smooth_camera
	if views.size() == 1 and (off.x > Tuning.coop.split_at.x or off.y > Tuning.coop.split_at.y):
		var mid := cam_a.global_position
		var half := Vector2(SCREEN.x * 0.5, SCREEN.y)
		var a_left := a.global_position.x <= b.global_position.x
		var left := Rect2(Vector2.ZERO, half)
		var right := Rect2(Vector2(half.x, 0.0), half)
		cam_a.partner = null
		_build([a, b] as Array[Player], [left if a_left else right, right if a_left else left] as Array[Rect2])
		var side := Vector2(half.x * 0.5, 0.0) * (-1.0 if a_left else 1.0)
		cam_a.start_from(mid + side)
		cam_b.start_from(mid - side)
	elif views.size() == 2 and off.x < Tuning.coop.merge_at.x and off.y < Tuning.coop.merge_at.y:
		var center := (cam_a.global_position + cam_b.global_position) * 0.5
		cam_a.partner = b
		_build([a] as Array[Player], [Rect2(Vector2.ZERO, SCREEN)] as Array[Rect2])
		cam_a.start_from(center)


func _build(owners: Array[Player], rects: Array[Rect2]) -> void:
	for v in views:
		for p: SubViewport in v.ports:
			p.queue_free()
		for pic: Picture in v.pics:
			pic.queue_free()
	views.clear()
	for i in rects.size():
		var v := View.new()
		v.player = owners[i]
		v.rect = rects[i]
		_add_picture(v, WORLD | backdrop_bit(i), null)
		for p in _players:
			_add_picture(v, actor_bit(p.slot), p)
		_add_picture(v, FRONT, null)
		v.player.smooth_camera.view_size = v.rect.size
		views.append(v)
	_line.visible = rects.size() > 1
	if _line.visible:
		_line.position = Vector2(SCREEN.x * 0.5 - 1.0, 0.0)
		_line.size = Vector2(2.0, SCREEN.y)


func _add_picture(v: View, bits: int, actor: Player) -> void:
	var clear := not v.ports.is_empty()
	# postac to maly kawalek ekranu, wiec jej obrazek tez jest maly
	var size := Vector2i(ACTOR_AREA) if actor != null else Vector2i(v.rect.size) + Vector2i.ONE * MARGIN * 2
	v.ports.append(_port(size, bits, clear))
	_add_grade(v.ports[-1])
	v.actors.append(actor)
	var pic := Picture.new()
	pic.tex = v.ports[-1].get_texture()
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if clear:
		var m := CanvasItemMaterial.new()
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
		pic.material = m
	_layer.add_child(pic)
	v.pics.append(pic)


## Widoczne kawalki swiata, po jednym na kadr.
func frames() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for v in views:
		if is_instance_valid(v.player):
			var size := v.rect.size / v.player.smooth_camera.zoom
			out.append(Rect2(v.player.smooth_camera.global_position - size * 0.5, size))
	return out


## Punkt ekranu (320x180) w swiecie kadru tego gracza.
func to_world(p: Player, at: Vector2) -> Vector2:
	var v := views[0]
	for other in views:
		if other.player == p:
			v = other
	var cam := v.player.smooth_camera
	return cam.global_position + (at - v.rect.get_center()) / cam.zoom


func _port(size: Vector2i, mask: int, clear: bool) -> SubViewport:
	var p := SubViewport.new()
	p.size = size
	p.world_2d = get_window().world_2d
	p.canvas_cull_mask = mask
	p.transparent_bg = clear
	p.snap_2d_transforms_to_pixel = true
	p.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	p.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	p.handle_input_locally = false
	add_child(p)
	if clear:
		RenderingServer.viewport_set_environment_mode(p.get_viewport_rid(), RenderingServer.VIEWPORT_ENVIRONMENT_DISABLED)
	return p


func _process(_delta: float) -> void:
	for n in _queue:
		if is_instance_valid(n) and n.is_inside_tree():
			_sort(n, 0, _z_of(n.get_parent()))
	_queue.clear()
	_update_split()
	for v in views:
		_place(v)


## Kamera (ulamkowa) rozklada sie na przesuniecie siatki w calych pikselach i reszte dla skladania.
func _place(v: View) -> void:
	if not is_instance_valid(v.player):
		return
	var cam := v.player.smooth_camera
	# zblizenie robi sie przy skladaniu: rysowane w siatce 320x180 gubiloby i dublowalo piksele
	var z := cam.zoom.max(Vector2.ONE)
	var want := v.rect.size * 0.5 + Vector2.ONE * MARGIN - cam.global_position
	var grid := want.round()
	var rest := want - grid if smooth else Vector2.ZERO
	for i in v.ports.size():
		var pic := v.pics[i]
		var actor: Player = v.actors[i]
		var at := grid
		if is_instance_valid(actor):
			at = (ACTOR_AREA * 0.5 - actor.global_position).round()
		v.ports[i].canvas_transform = Transform2D(0.0, at)
		var own: Vector2 = actor.draw_remainder() if smooth and is_instance_valid(actor) else Vector2.ZERO
		pic.dest = v.rect
		pic.src = Rect2(Vector2.ONE * MARGIN + (v.rect.size - v.rect.size / z) * 0.5 - rest - own, v.rect.size / z)
		if is_instance_valid(actor):
			var near := Rect2(grid - at, ACTOR_AREA).intersection(pic.src)
			pic.dest = Rect2(v.rect.position + (near.position - pic.src.position) * z, near.size * z)
			pic.src = Rect2(near.position - grid + at, near.size)
		pic.queue_redraw()


# ------------------------------------------------------------------ kto na ktorym obrazku

func _on_node_added(n: Node) -> void:
	var item := n as CanvasItem
	var parent := n.get_parent() as CanvasItem
	if item == null or parent == null or parent.visibility_layer == SCREEN_UI:
		return
	if parent.visibility_layer == ALL:
		_queue.append(n) # z_index bywa ustawiany dopiero w _ready
	else:
		item.visibility_layer = parent.visibility_layer


## bits = 0: pojemnik, jego dzieci sortuja sie osobno. Dziecko nie dziedziczy warstwy, wiec dostaje ja kazdy wezel.
func _sort(n: Node, bits: int, z: int) -> void:
	if n is CanvasLayer or n is Viewport or n == self:
		return
	var item := n as CanvasItem
	if item != null:
		z = item.z_index + (z if item.z_as_relative else 0)
		if bits == 0 and not _is_container(item):
			bits = _bits_for(item, z)
		item.visibility_layer = ALL if bits == 0 else bits
	for c in n.get_children():
		_sort(c, bits, z)


func _is_container(n: CanvasItem) -> bool:
	return n == world or n is TerrainChunk or n is Player or n.name == &"Terrain" or n.name == &"Gameplay" or n.name == &"Entities"


func _bits_for(n: CanvasItem, z: int) -> int:
	if n.has_meta(&"view_bits"):
		return int(n.get_meta(&"view_bits"))
	var p := n.get_parent() as Player
	if p != null and (n == p.visual_root or n is SeedlingTuft):
		return actor_bit(p.slot)
	return FRONT if z >= FRONT_Z and not _adds_light(n) else WORLD


## Swiatlo dodawane do przezroczystego obrazka przepadaloby, wiec poswiaty zostaja przy swiecie.
func _adds_light(n: CanvasItem) -> bool:
	if n.material is CanvasItemMaterial:
		return (n.material as CanvasItemMaterial).blend_mode == CanvasItemMaterial.BLEND_MODE_ADD
	var sm := n.material as ShaderMaterial
	return sm != null and sm.shader != null and sm.shader.code.contains("blend_add")


func _z_of(n: Node) -> int:
	var item := n as CanvasItem
	if item == null:
		return 0
	return item.z_index + (_z_of(item.get_parent()) if item.z_as_relative else 0)
