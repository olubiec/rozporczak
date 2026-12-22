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
var _vis_i0 := -1
var _vis_i1 := -1
var _rain: CPUParticles2D


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -1
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	material = mat
	# krople deszczu w kadrze (sama symulacja dolewa wode do kolumn stopniowo)
	_rain = CPUParticles2D.new()
	_rain.top_level = true
	_rain.z_as_relative = false
	_rain.z_index = 5
	_rain.amount = 90
	_rain.lifetime = 1.1
	_rain.emitting = false
	_rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	_rain.emission_rect_extents = Vector2(200.0, 4.0)
	_rain.direction = Vector2(0.12, 1.0)
	_rain.spread = 3.0
	_rain.initial_velocity_min = 150.0
	_rain.initial_velocity_max = 190.0
	_rain.gravity = Vector2(0.0, 60.0)
	_rain.scale_amount_min = 1.0
	_rain.scale_amount_max = 1.0
	var img := Image.create(1, 3, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.72, 0.9, 0.95, 0.55))
	_rain.texture = ImageTexture.create_from_image(img)
	add_child(_rain)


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
		_vis_i0 = 0
		_vis_i1 = _cols
		return
	var ci0 := 0
	var ci1 := _cols
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		var half_w := get_viewport_rect().size.x * 0.5 / maxf(0.001, cam.zoom.x)
		var cx := cam.get_screen_center_position().x
		ci0 = clampi(floori((cx - half_w - WaterSim.origin.x) / WaterSim.cell) - 14, 0, _cols)
		ci1 = clampi(ceili((cx + half_w - WaterSim.origin.x) / WaterSim.cell) + 14, 0, _cols)
	var pan_exposed := ci0 < _vis_i0 or ci1 > _vis_i1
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
	if pan_exposed:
		WaterSim.write_render_bytes(_bytes, ci0, ci1)
	elif di1 > di0:
		var ui0 := maxi(di0, ci0)
		var ui1 := mini(di1, ci1)
		if ui1 > ui0:
			WaterSim.write_render_bytes(_bytes, ui0, ui1)
	_vis_i0 = ci0
	_vis_i1 = ci1
	_img.set_data(_cols, _rows, false, Image.FORMAT_RGBA8, _bytes)
	_tex.update(_img)
	texture = _tex
	sm.set_shader_parameter(&"cells", _tex)
	sm.set_shader_parameter(&"cells_prev", _prev_tex)


func _update_rain() -> void:
	var raining := WaterSim.is_raining()
	if raining != _rain.emitting:
		_rain.emitting = raining
	if raining:
		var cam := get_viewport().get_camera_2d()
		if cam != null:
			var half := get_viewport_rect().size * 0.5 / cam.zoom
			_rain.global_position = cam.get_screen_center_position() - Vector2(20.0, half.y + 8.0)
			_rain.emission_rect_extents = Vector2(half.x + 30.0, 4.0)
