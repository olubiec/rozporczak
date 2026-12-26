class_name TardigradeBody
extends Node2D
## Rysunek niesporczaka: podaje os ciala i nogi do shadera, ktory kladzie na nie recznie rysowana skore.
## Wezel stoi zawsze na pelnym pikselu i nigdy sie nie obraca.

const SKIN := "res://assets/sprites/player/tardigrade_skin.png"
const SHADER := "res://assets/shaders/tardigrade_body.gdshader"
const SIZE := 64.0
const N := 13
## Obrys zmierzony na rysunku (px od osi): grzbiet, brzuch, beczulka.
const R_BACK := [3.6, 6.2, 7.4, 8.0, 7.0, 5.2]
const R_BELLY := [3.2, 3.6, 3.8, 3.8, 3.4, 2.6]
const R_TUN := [3.8, 5.2, 5.6, 5.6, 5.2, 3.8]
## Biodro i stopa kazdej nogi na rysunku (tyl -> przod); srodek osi ciala to (15, 16), ziemia y = 25.
const LEG_REST: Array[Vector4] = [Vector4(5.5, 17.8, 3.5, 23.6), Vector4(12.0, 17.8, 13.5, 23.6), Vector4(19.0, 17.8, 20.5, 23.6), Vector4(24.0, 17.8, 25.5, 23.6)]

var spine := PackedVector2Array()
## biodro.xy, stopa.xy; 0-3 dalsza strona, 4-7 blizsza, w kazdej czworce od tylu do przodu.
var legs := PackedVector4Array()
var leg_dir := PackedVector4Array()
## O ile calych px unosi sie w chodzie zad, srodek, przod z glowa. Granice leza na faldach skory; glowa nigdy nie jest przecieta.
const SWAY_CUT := Vector2(7.5, 7.5)
var sway := PackedFloat32Array([0.0, 0.0, 0.0])
var side := 1.0
## Zwrot: kat kazdego odcinka (cos, sin), kierunek grzbietu, glebokosc osi i nog w strone widza.
var turning := false
var yaw := PackedVector2Array()
var ups := PackedVector2Array()
var depth := PackedFloat32Array()
var leg_depth := PackedVector2Array()
var puff := 1.0
var tun := 0.0
var mat: ShaderMaterial


func _init() -> void:
	mat = ShaderMaterial.new()
	mat.shader = load(SHADER) as Shader
	material = mat
	mat.set_shader_parameter(&"skin", load(SKIN))
	mat.set_shader_parameter(&"sway_cut", SWAY_CUT)
	mat.set_shader_parameter(&"leg_rest", PackedVector4Array(LEG_REST))
	spine.resize(N)
	legs.resize(8)
	leg_dir.resize(8)
	yaw.resize(N)
	ups.resize(N)
	depth.resize(N)
	leg_depth.resize(8)


func _draw() -> void:
	draw_texture_rect(_white(), Rect2(-SIZE * 0.5, -SIZE * 0.5, SIZE, SIZE), false)


static var _tex: ImageTexture

static func _white() -> Texture2D:
	if _tex == null:
		var im := Image.create(1, 1, false, Image.FORMAT_RGBA8)
		im.fill(Color.WHITE)
		_tex = ImageTexture.create_from_image(im)
	return _tex


func flush() -> void:
	mat.set_shader_parameter(&"spine", spine)
	mat.set_shader_parameter(&"legs", legs)
	mat.set_shader_parameter(&"leg_dir", leg_dir)
	mat.set_shader_parameter(&"sway", Vector3(sway[0], sway[1], sway[2]))
	mat.set_shader_parameter(&"side", side)
	mat.set_shader_parameter(&"puff", puff)
	mat.set_shader_parameter(&"turning", turning)
	if turning:
		mat.set_shader_parameter(&"yaw", yaw)
		mat.set_shader_parameter(&"ups", ups)
		mat.set_shader_parameter(&"depth", depth)
		mat.set_shader_parameter(&"leg_depth", leg_depth)
	mat.set_shader_parameter(&"tun", tun)


func axis_at(u: float) -> Vector2:
	var x := clampf(u, 0.0, 1.0) * float(N - 1)
	var i := mini(int(x), N - 2)
	return spine[i].lerp(spine[i + 1], x - float(i)) + up_at(u) * _sway_at(u)


## Ladunek, biodra i film wody ida za rysunkiem.
func _sway_at(u: float) -> float:
	var x := u * 21.0 + 4.5
	return sway[0] if x < SWAY_CUT.x else sway[1] if x < SWAY_CUT.y else sway[2]


## Kierunek grzbietu w punkcie u.
func up_at(u: float) -> Vector2:
	if turning:
		return ups[clampi(roundi(u * float(N - 1)), 0, N - 1)]
	var i := clampi(int(u * float(N - 1)), 1, N - 2)
	var d := (spine[i + 1] - spine[i - 1]).normalized()
	return Vector2(d.y, -d.x) * side


func radius(u: float, back: bool) -> float:
	var x := clampf(u, 0.0, 1.0) * 5.0
	var i := mini(int(x), 4)
	var tab: Array = R_BACK if back else R_BELLY
	var r := lerpf(tab[i], tab[i + 1], x - float(i)) * puff
	return lerpf(r, lerpf(R_TUN[i], R_TUN[i + 1], x - float(i)), tun)


## Kola przyblizajace obrys (x, y, promien): film wody i kursor.
func discs() -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in 17:
		var u := float(k) / 16.0
		var rb := radius(u, true)
		var rv := radius(u, false)
		var c := axis_at(u) + up_at(u) * (rb - rv) * 0.5
		out.append(Vector3(c.x, c.y, (rb + rv) * 0.5 + 0.8))
	for k in range(4, 8):
		if leg_dir[k].z > 0.3:
			out.append(Vector3(legs[k].z, legs[k].w, 1.6))
	return out
