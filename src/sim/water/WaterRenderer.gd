class_name WaterRenderer
extends Sprite2D
## Rysuje siatke WaterSim jednym sprite'em: tekstura RGBA8 (komorka = piksel) + shader water_cells.
## Dwie tekstury (poprzedni i biezacy krok) i blend: woda plynie, a nie skacze o 8 px co tyk.
## Pod terenem (z = -1), zeby woda dociagnieta pod skale chowala szczeliny.

const SHADER := "res://assets/shaders/water_cells.gdshader"

var _img: Image
var _tex: ImageTexture
var _prev_img: Image
var _prev_tex: ImageTexture
var _bytes := PackedByteArray()
var _seen_version := -1
var _cols := 0
var _rows := 0
var _vis: Array[Vector2i] = []   # kolumny aktualne w teksturze, osobno dla kazdego kadru
## Deszcz osobno dla kazdego kadru.
var _rain: Array[CPUParticles2D] = []


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -1
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	material = mat
	for i in 2:
		_rain.append(_make_rain())


## Krople deszczu w kadrze (sama symulacja dolewa wode do kolumn stopniowo).
func _make_rain() -> CPUParticles2D:
	var rain := CPUParticles2D.new()
	rain.top_level = true
	rain.z_as_relative = false
	rain.z_index = 5
	rain.amount = 90
	rain.lifetime = 1.1
	rain.emitting = false
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(200.0, 4.0)
	rain.direction = Vector2(0.12, 1.0)
	rain.spread = 3.0
	rain.initial_velocity_min = 150.0
	rain.initial_velocity_max = 190.0
	rain.gravity = Vector2(0.0, 60.0)
	rain.scale_amount_min = 1.0
	rain.scale_amount_max = 1.0
	var img := Image.create(1, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.72, 0.9, 0.95, 0.55))
	rain.texture = ImageTexture.create_from_image(img)
	add_child(rain)
	return rain


## Prostokaty swiata, ktore teraz widac: jeden, a przy podzielonym ekranie dwa.
func _frames() -> Array[Rect2]:
	var w := Coop.world()
	if w != null and w.view != null and w.is_ancestor_of(self):
		return w.view.frames()
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return []
	var size := get_viewport_rect().size / cam.zoom
	return [Rect2(cam.get_screen_center_position() - size * 0.5, size)]


func _process(_delta: float) -> void:
	if not WaterSim.is_attached():
		visible = false
		return
	visible = true
	_update_rain()
	var sm := material as ShaderMaterial
	if WaterSim.cols != _cols or WaterSim.rows != _rows:
		_cols = WaterSim.cols
		_rows = WaterSim.rows
		_bytes.resize(_cols * _rows * 4)
		_bytes.fill(0)
		WaterSim.write_render_bytes(_bytes, 0, _cols)
		_img = Image.create_from_data(_cols, _rows, false, Image.FORMAT_RGBA8, _bytes)
		_tex = ImageTexture.create_from_image(_img)
		_prev_img = Image.create_from_data(_cols, _rows, false, Image.FORMAT_RGBA8, _bytes)
		_prev_tex = ImageTexture.create_from_image(_prev_img)
		texture = _tex
		sm.set_shader_parameter(&"cells", _tex)
		sm.set_shader_parameter(&"cells_prev", _prev_tex)
		position = WaterSim.origin
		scale = Vector2.ONE * WaterSim.cell
		_seen_version = WaterSim.version
		_vis = [Vector2i(0, _cols)]
		return
	var want: Array[Vector2i] = []
	for f in _frames():
		want.append(Vector2i(clampi(floori((f.position.x - WaterSim.origin.x) / WaterSim.cell) - 14, 0, _cols),
				clampi(ceili((f.end.x - WaterSim.origin.x) / WaterSim.cell) + 14, 0, _cols)))
	if want.is_empty():
		want.append(Vector2i(0, _cols))
	var pan_exposed := want.any(func(r: Vector2i) -> bool:
		return not _vis.any(func(have: Vector2i) -> bool: return r.x >= have.x and r.y <= have.y))
	sm.set_shader_parameter(&"blend", WaterSim.tick_fraction() if WaterSim.version == _seen_version else 0.0)
	if WaterSim.version == _seen_version and not pan_exposed:
		return
	var version_changed := WaterSim.version != _seen_version
	_seen_version = WaterSim.version
	var di0 := WaterSim.render_dirty_from
	var di1 := WaterSim.render_dirty_to
	WaterSim.render_dirty_to = WaterSim.render_dirty_from
	# Ping-pong tekstur: poprzedni krok to dawny biezacy (tylko 1 upload na GPU zamiast 2)
	if version_changed:
		var tmp_img := _prev_img
		var tmp_tex := _prev_tex
		_prev_img = _img
		_prev_tex = _tex
		_img = tmp_img
		_tex = tmp_tex
	for r in want:
		var from := r.x if pan_exposed else maxi(di0, r.x)
		var to := r.y if pan_exposed else mini(di1, r.y)
		if to > from:
			WaterSim.write_render_bytes(_bytes, from, to)
	_vis = want
	_img.set_data(_cols, _rows, false, Image.FORMAT_RGBA8, _bytes)
	_tex.update(_img)
	texture = _tex
	sm.set_shader_parameter(&"cells", _tex)
	sm.set_shader_parameter(&"cells_prev", _prev_tex)


func _update_rain() -> void:
	var raining := WaterSim.is_raining()
	var frames: Array[Rect2] = _frames() if raining else ([] as Array[Rect2])
	for i in _rain.size():
		var on := i < frames.size()
		if on != _rain[i].emitting:
			_rain[i].emitting = on
		if on:
			var f := frames[i]
			_rain[i].global_position = Vector2(f.get_center().x - 20.0, f.position.y - 8.0)
			_rain[i].emission_rect_extents = Vector2(f.size.x * 0.5 + 30.0, 4.0)
