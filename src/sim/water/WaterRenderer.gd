class_name WaterRenderer
extends Sprite2D
## Rysuje siatke WaterSim jednym sprite'em (komorka = piksel tekstury) + shader water_cells.
## Woda i teren maja osobne tekstury: teren zmienia sie tylko przy kopaniu.
## Dwie tekstury (poprzedni i biezacy krok) i blend: woda plynie, a nie skacze o 8 px co tyk.
## Pod terenem (z = -1), zeby woda dociagnieta pod skale chowala szczeliny.

const SHADER := "res://assets/shaders/water_cells.gdshader"

var _vol: ImageTexture
var _prev: ImageTexture
var _ground: ImageTexture
var _ground_bytes := PackedByteArray()
var _seen_version := -1
var _cols := 0
var _rows := 0
var _rain := RainDrops.new()


func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -1
	var mat := ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	material = mat
	add_child(_rain)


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


func _process(delta: float) -> void:
	if not WaterSim.is_attached():
		visible = false
		return
	visible = true
	_rain.step(delta, _frames() if WaterSim.is_raining() else ([] as Array[Rect2]))
	var sm := material as ShaderMaterial
	var fresh := WaterSim.cols != _cols or WaterSim.rows != _rows
	if fresh:
		_cols = WaterSim.cols
		_rows = WaterSim.rows
		_ground_bytes.resize(_cols * _rows * 4)
		_ground_bytes.fill(0)
		WaterSim.ground_from = 0
		WaterSim.ground_to = _cols
		position = WaterSim.origin
		scale = Vector2.ONE * WaterSim.cell
	if WaterSim.ground_from < WaterSim.ground_to:
		WaterSim.write_ground_bytes(_ground_bytes, WaterSim.ground_from, WaterSim.ground_to)
		WaterSim.ground_to = WaterSim.ground_from
		var img := Image.create_from_data(_cols, _rows, false, Image.FORMAT_RGBA8, _ground_bytes)
		if fresh:
			_ground = ImageTexture.create_from_image(img)
			texture = _ground
			sm.set_shader_parameter(&"ground", _ground)
		else:
			_ground.update(img)
	sm.set_shader_parameter(&"blend", WaterSim.tick_fraction())
	if WaterSim.version == _seen_version and not fresh:
		return
	_seen_version = WaterSim.version
	var vol := Image.create_from_data(_cols, _rows, false, Image.FORMAT_RF, WaterSim.volume_bytes())
	if fresh:
		_vol = ImageTexture.create_from_image(vol)
		_prev = ImageTexture.create_from_image(vol)
	else:
		# poprzedni krok to dawny biezacy: na karte idzie tylko jedna tekstura
		var old := _prev
		_prev = _vol
		_vol = old
		_vol.update(vol)
	sm.set_shader_parameter(&"cells", _vol)
	sm.set_shader_parameter(&"cells_prev", _prev)
