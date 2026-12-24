class_name BurrowDecor
extends Node2D
## Wystroj norki (PLAN_MVP 5): kazde linienie zostawia kamyk, kepke mchu albo swiatelko, kazda
## obudzona beczulka wieszany lampion. Tylko rysunek; przelicza sie, gdy cos sie zmieni.

## [rodzaj, x wzgledem domu] w kolejnosci linien.
const MOLT_ITEMS := [[&"pebble", 20.0], [&"tuft", -16.0], [&"light", 30.0], [&"pebble", -44.0],
	[&"tuft", 40.0], [&"light", -56.0]]
const TUN_X: Array[float] = [-10.0, 12.0, 34.0]

var items: Array = []  # [rodzaj, pozycja lokalna, kolor]
var _sig := Vector4(-1, 0, 0, 0)
var _check_t := 0.0
var _t := 0.0


func _ready() -> void:
	z_as_relative = false
	z_index = 1


func _process(delta: float) -> void:
	_t += delta
	_check_t -= delta
	var at := GameState.active_shelter_pos
	var sig := Vector4(GameState.instar, GameState.awake_residents(), at.x, at.y)
	# co kilka sekund takze bez zmian: gracz mogl przekopac podloge
	if sig != _sig or _check_t <= 0.0:
		_sig = sig
		_check_t = 3.0
		rebuild()
	if not items.is_empty():
		queue_redraw()


func rebuild() -> void:
	items.clear()
	for i in mini(GameState.instar - 1, MOLT_ITEMS.size()):
		var kind: StringName = MOLT_ITEMS[i][0]
		var x: float = MOLT_ITEMS[i][1]
		var y := _floor(x)
		if not is_nan(y):
			items.append([kind, Vector2(x, y), Color("ffd77a")])
	var slot := 0
	for id in Tun.ORDER:
		if bool((GameState.tuns.get(id, {}) as Dictionary).get("awake", false)):
			var col: Color = [Color("9fe6ee"), Color("cfe8a0"), Color("ffc860")][id - 1]
			items.append([&"lantern", Vector2(TUN_X[slot], -22.0), col])
			slot += 1
	queue_redraw()


## Podloga pod x (lokalnie, w swiecie bez terenu: poziom norki). NAN: nic w zasiegu.
func _floor(x: float) -> float:
	var w := get_tree().get_first_node_in_group(&"terrain_world")
	if w == null:
		return 0.0
	for y in range(-12, 21):
		var p := global_position + Vector2(x, y)
		if float(w.density_smooth(p)) > 0.0:
			return float(y) if float(w.density_smooth(p + Vector2(0, -3))) <= 0.0 else NAN
	return NAN


func _draw() -> void:
	for it: Array in items:
		var at: Vector2 = it[1]
		var col: Color = it[2]
		match it[0]:
			&"pebble":
				draw_rect(Rect2(at + Vector2(-2, -2), Vector2(5, 2)), Color("8f8272"))
				draw_rect(Rect2(at + Vector2(-1, -3), Vector2(3, 1)), Color("b9a98f"))
				draw_rect(Rect2(at + Vector2(3, -1), Vector2(2, 1)), Color("6e6154"))
			&"tuft":
				for k in 4:
					var tip := at + Vector2(-3 + 2 * k, -3 - (k * 3) % 4)
					draw_line(at + Vector2(-2 + k, 0), tip, Color("4f7a3c"), 1.0)
					draw_rect(Rect2(tip + Vector2(0, -1), Vector2(1, 1)), Color("b9d877"))
			&"light":
				draw_line(at, at + Vector2(0, -5), Color("5d4a30"), 1.0)
				_glow(at + Vector2(0, -6), col)
			&"lantern":
				draw_line(at + Vector2(0, -7), at, Color(0.55, 0.45, 0.32, 0.8), 1.0)
				_glow(at + Vector2(0, 1), col)


func _glow(at: Vector2, col: Color) -> void:
	var pulse := 0.5 + 0.5 * sin(_t * 1.6 + at.x * 0.3)
	draw_circle(at, 4.0 + pulse, Color(col, 0.16))
	draw_rect(Rect2(at + Vector2(-1, -1), Vector2(2, 2)), col)
