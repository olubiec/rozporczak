extends Node2D
## Losowe ciasne dolki: niesporczak trzymany w dol i w bok nie moze krecic sie w miejscu.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/PitSpin.tscn -- from=0 n=60

var p: Player


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _press(acts: Array) -> void:
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if acts.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


func _run() -> void:
	GameState.reset_run()
	p = load("res://src/player/Player.tscn").instantiate()
	add_child(p)
	p.global_position = Vector2(0, -20)
	var from := _arg("from", 0)
	var n := _arg("n", 60)
	var trace := _arg("trace", 0) > 0
	var bad := 0
	var worst := 0.0
	for k in range(from, from + n):
		var rng := RandomNumberGenerator.new()
		rng.seed = k
		var x0 := k * 200.0
		var w := rng.randf_range(20.0, 36.0)
		var pit := PackedVector2Array([Vector2(x0 - 40, 0), Vector2(x0, 0)])
		for i in range(1, 9):
			pit.append(Vector2(x0 + w * i / 9.0, rng.randf_range(4.0, 20.0)))
		pit.append_array([Vector2(x0 + w, 0), Vector2(x0 + w + 40, 0), Vector2(x0 + w + 40, 60), Vector2(x0 - 40, 60)])
		var b := StaticBody2D.new()
		var c := CollisionPolygon2D.new()
		c.polygon = pit
		b.add_child(c)
		add_child(b)
		_press([])
		p.global_position = Vector2(x0 + w * rng.randf_range(0.3, 0.7), -6)
		p.velocity = Vector2.ZERO
		p.is_wall_climbing = false
		p.state_machine.transition_to(&"Crawl")
		p.reset_physics_interpolation()
		p.rig.snap_to_player()
		for i in 20:
			await get_tree().physics_frame
		var spin := 0.0
		var tilt := 0.0
		var moved := 0.0
		var oa := 0.0
		var ot := 0.0
		var op := Vector2.ZERO
		for i in 450:
			if i % 90 == 0 and i < 200:
				_press([&"move_down", &"move_right" if (i % 180 == 0) != (k % 2 == 1) else &"move_left"])
			await get_tree().physics_frame
			await get_tree().process_frame
			p.hydration = p.max_hydration
			var axis := ((p.rig.line[12] - p.rig.line[0]) * p.rig._drawn_face).angle()
			if i > 360:
				spin += absf(angle_difference(oa, axis))
				tilt += absf(angle_difference(ot, p.visual_root.rotation))
				moved += p.global_position.distance_to(op)
				if trace:
					print("%d pos %s cling %s n %s trav %.0f stretch %s br %s rest %s sq %s rot %.2f floor %s axis %.2f face %s n %s" % [i, p.global_position - Vector2(x0, 0), p.is_wall_climbing, p.cling_normal, p._cling_travel, p.is_stretching, p.is_bridging, p._cling_rest, p.is_squeezed, p.visual_root.rotation, p.is_on_floor(), axis, p.rig._drawn_face, p.rig.surface_normal()])
			oa = axis
			ot = p.visual_root.rotation
			op = p.global_position
		if moved < 20.0:
			worst = maxf(worst, maxf(spin, tilt))
		# w miejscu: obrot bez przejscia drogi
		if (spin > 1.6 or tilt > 1.6) and moved < 20.0:
			bad += 1
			print("KRECI SIE seed %d  cialo %.2f  pochylenie %.2f  droga %.1f" % [k, spin, tilt, moved])
		b.queue_free()
	_press([])
	print("PitSpin: %d z %d dolkow, najwiecej %.2f" % [bad, n, worst])
	get_tree().quit()
