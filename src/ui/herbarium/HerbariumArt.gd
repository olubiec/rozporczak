class_name HerbariumArt
extends RefCounted
## Male proceduralne rysunki kart zielnika (ok. 22 x 20 px wokol (0, 0)).

const WATER := Color("62d0d8")
const FOAM := Color("cdf2f8")
const QUARTZ := Color("d8c9a8")
const FELT := Color("7d8f52")
const DARK := Color("120c0e")
const RED := Color("d0584a")
const SKIN := Color(0.93, 0.87, 0.72, 0.75)


static func _px(on: CanvasItem, x: float, y: float, w: float, h: float, col: Color) -> void:
	on.draw_rect(Rect2(x, y, w, h), col)


static func _tuft(on: CanvasItem, base: Color, light: Color) -> void:
	for k in 5:
		var tip := Vector2(-6 + 3 * k, -3 - (k * 5) % 6)
		on.draw_line(Vector2(-4 + 2 * k, 7), tip, base, 1.0)
		on.draw_rect(Rect2(tip - Vector2(1, 1), Vector2(2, 2)), light)


static func _grain(on: CanvasItem, col: Color) -> void:
	on.draw_circle(Vector2.ZERO, 5.0, col)
	for k in 8:
		var v := Vector2.from_angle(TAU * k / 8.0) * 6.5
		_px(on, v.x - 0.5, v.y - 0.5, 1, 1, col.lightened(0.3))
	_px(on, -2, -2, 2, 2, Color.WHITE)


static func _drop(on: CanvasItem, at: Vector2, col: Color) -> void:
	on.draw_circle(at + Vector2(0, 1), 2.5, col)
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-2.5, 0), at + Vector2(0, -5), at + Vector2(2.5, 0)]), col)
	_px(on, at.x - 1, at.y, 1, 1, Color.WHITE)


static func _room(on: CanvasItem, wall: Color, awake: Color) -> void:
	_px(on, -8, -7, 16, 14, wall)
	_px(on, -5, -4, 10, 8, DARK)
	_px(on, -3, 1, 6, 3, awake)


static func draw(on: CanvasItem, id: StringName, known: bool) -> void:
	if not known:
		# pusta karta z pytajnikiem
		var c := Color("5a443c")
		_px(on, -3, -6, 6, 2, c)
		_px(on, 2, -5, 2, 5, c)
		_px(on, -1, -1, 4, 2, c)
		_px(on, -1, 0, 2, 3, c)
		_px(on, -1, 5, 2, 2, c)
		return
	match id:
		&"algae":
			_tuft(on, AlgaePatch.GREEN_DARK, AlgaePatch.GREEN_LIGHT)
		&"violet":
			_tuft(on, AlgaePatch.VIOLET_DARK, AlgaePatch.VIOLET_LIGHT)
		&"seedling":
			on.draw_line(Vector2(0, 7), Vector2(0, 0), AlgaePatch.GREEN_DARK, 1.0)
			on.draw_line(Vector2(0, 3), Vector2(4, -1), AlgaePatch.GREEN, 1.0)
			_px(on, -2, -3, 4, 4, AlgaePatch.SEED_OWN)
		&"pollen":
			_grain(on, Color("FFE36E"))
		&"gold_pollen":
			_grain(on, Color("FFB830"))
			_px(on, -9, -8, 1, 3, Color("fff0c2"))
			_px(on, -10, -7, 3, 1, Color("fff0c2"))
		&"diatom":
			on.draw_colored_polygon(PackedVector2Array([Vector2(-8, 0), Vector2(0, -5), Vector2(8, 0), Vector2(0, 5)]), Color("BFE3EA"))
			on.draw_line(Vector2(-8, 0), Vector2(8, 0), Color("4a7f8a"), 1.0)
			for x: float in [-4.0, 0.0, 4.0]:
				_px(on, x, -2, 1, 4, Color("4a7f8a"))
		&"spore":
			on.draw_circle(Vector2.ZERO, 8.0, Color(0.44, 0.94, 0.85, 0.2))
			on.draw_circle(Vector2.ZERO, 3.5, Color("6FF0D8"))
			_px(on, -2, -2, 2, 2, Color.WHITE)
		&"rain":
			for p: Vector2 in [Vector2(-6, -2), Vector2(0, 3), Vector2(6, -3)]:
				_drop(on, p, WATER)
		&"dew":
			on.draw_line(Vector2(-8, 6), Vector2(8, -4), FELT, 1.0)
			_drop(on, Vector2(-3, -1), FOAM)
			_drop(on, Vector2(4, -5), FOAM)
		&"wind":
			for y: float in [-5.0, 0.0, 5.0]:
				on.draw_line(Vector2(-8, y), Vector2(4 + y * 0.4, y), FOAM, 1.0)
				_px(on, 5 + y * 0.4, y - 2, 2, 2, FOAM)
		&"surprise":
			_px(on, -8, 4, 16, 3, WATER)
			on.draw_circle(Vector2(0, 0), 3.0, AlgaePatch.VIOLET_LIGHT)
			_px(on, 0, -8, 1, 3, Color.WHITE)
		&"slide":
			on.draw_line(Vector2(-9, -6), Vector2(8, 6), QUARTZ, 2.0)
			on.draw_line(Vector2(-9, -8), Vector2(8, 4), WATER, 2.0)
			_px(on, -1, -7, 6, 4, Color("c9a06a"))
		&"last_drop":
			on.draw_circle(Vector2(-3, -2), 3.5, RED)
			on.draw_circle(Vector2(3, -2), 3.5, RED)
			on.draw_colored_polygon(PackedVector2Array([Vector2(-6.5, -1), Vector2(6.5, -1), Vector2(0, 7)]), RED)
		&"drought":
			on.draw_circle(Vector2(0, -3), 4.0, Color("ff7a3a"))
			_px(on, -9, 4, 18, 4, Color("8a5f3c"))
			on.draw_polyline(PackedVector2Array([Vector2(-3, 4), Vector2(0, 6), Vector2(-1, 8)]), DARK, 1.0)
		&"cyst":
			on.draw_circle(Vector2.ZERO, 7.0, Color("BFE3EA"))
			on.draw_circle(Vector2.ZERO, 4.0, Color("4a7f8a"))
			_px(on, -1, -1, 3, 3, Color("6FF0D8"))
		&"chamber1":
			_room(on, QUARTZ, Color("6fa8c4"))
			_px(on, -3, -7, 6, 3, Color("8a5f3c"))
		&"chamber2":
			_room(on, FELT, Color("7ea84e"))
		&"chamber3":
			_room(on, FELT.darkened(0.35), Color("e8b04a"))
		&"source":
			_px(on, -7, -2, 3, 10, QUARTZ)
			_px(on, 4, -2, 3, 10, QUARTZ)
			_px(on, -4, 0, 8, 8, WATER)
			_drop(on, Vector2(0, -4), FOAM)
		&"friend":
			Tun.draw_barrel(on, Vector2.ZERO, Color("6fa8c4"), 1.4)
			_px(on, 3, -2, 1, 2, DARK)
		&"molt":
			on.draw_arc(Vector2(0, 2), 8.0, PI, TAU, 10, SKIN, 1.0)
			for x: float in [-6.0, -2.0, 2.0, 6.0]:
				_px(on, x, 2, 1, 3, SKIN)
		&"hatch":
			var body := Color("c9a06a")
			Tun.draw_barrel(on, Vector2(0, -1), body, 0.9)
			for x: float in [-4.0, -1.0, 2.0, 5.0]:
				_px(on, x, 3, 1, 3, body.darkened(0.3))
			_px(on, 3, -2, 1, 1, DARK)
