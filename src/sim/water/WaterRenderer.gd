class_name WaterRenderer
extends Sprite2D
## Rysuje siatke WaterSim jednym sprite'em: tekstura RG8 (komorka = piksel) + shader water_cells.
## Pod terenem (z = -1), zeby woda dociagnieta pod skale chowala szczeliny.

const SHADER := "res://assets/shaders/water_cells.gdshader"

var _img: Image
var _tex: ImageTexture
var _bytes := PackedByteArray()
var _seen_version := -1
var _cols := 0
var _rows := 0


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -1
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	material = mat


func _process(_delta: float) -> void:
	if not WaterSim.is_attached():
		visible = false
		return
	visible = true
	if WaterSim.cols != _cols or WaterSim.rows != _rows:
		_cols = WaterSim.cols
		_rows = WaterSim.rows
		_bytes.resize(_cols * _rows * 2)
		_bytes.fill(0)
		WaterSim.write_render_bytes(_bytes, 0, _cols)
		_img = Image.create_from_data(_cols, _rows, false, Image.FORMAT_RG8, _bytes)
		_tex = ImageTexture.create_from_image(_img)
		texture = _tex
		(material as ShaderMaterial).set_shader_parameter(&"cells", _tex)
		position = WaterSim.origin
		scale = Vector2.ONE * WaterSim.cell
		_seen_version = WaterSim.version
		return
	if WaterSim.version == _seen_version:
		return
	_seen_version = WaterSim.version
	WaterSim.write_render_bytes(_bytes, WaterSim.render_dirty_from, WaterSim.render_dirty_to)
	WaterSim.render_dirty_to = WaterSim.render_dirty_from
	_img.set_data(_cols, _rows, false, Image.FORMAT_RG8, _bytes)
	_tex.update(_img)
