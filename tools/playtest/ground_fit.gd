extends Node2D
## Jak cialo lezy na podlozu (C-16): losowe gorki, marsz w obie strony, pomiar w kazdej klatce.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/GroundFit.tscn -- seed=1 hills=6
## belly: |przeswit brzucha - przeswit na plaskim|, feet: stojaca stopa od ziemi, lean: noga w bok od pionu grzbietu,
## turn: obrot osi na klatke. Dla kazdej: srednia, 95. percentyl, najwiecej.

const LEFT := 40.0
const FLAT_CLEAR := 5.2      # os - ziemia minus promien brzucha na plaskim

var p: Player


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String, d: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return d


## Gorki o krawedziach 14-40 px i nachyleniu do ok. 45 stopni.
static func hills(rng: RandomNumberGenerator, x0: float, n: int) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(x0, 0), Vector2(x0 + LEFT, 0)])
	var at := out[1]
	for i in n:
		var w := rng.randf_range(14.0, 40.0)
		var h := clampf(rng.randf_range(-0.9, 0.9) * w, -26.0 - at.y, 26.0 - at.y)
		at += Vector2(w, h)
		out.append(at)
	out.append(at + Vector2(LEFT, 0))
	return out


static func body_of(line: PackedVector2Array) -> StaticBody2D:
	var b := StaticBody2D.new()
	for i in line.size() - 1:
		var c := CollisionPolygon2D.new()
		c.polygon = PackedVector2Array([line[i], line[i + 1], line[i + 1] + Vector2(0, 90), line[i] + Vector2(0, 90)])
		b.add_child(c)
	return b


static func dist(line: PackedVector2Array, q: Vector2) -> float:
	var best := INF
	for i in line.size() - 1:
		best = minf(best, q.distance_to(Geometry2D.get_closest_point_to_segment(q, line[i], line[i + 1])))
	return best


## Dopisuje pomiar jednej klatki do m.
static func sample(rig: TardigradeSprite, line: PackedVector2Array, m: Dictionary) -> void:
	var o := rig.visual_transform().origin
	if not rig.turning():
		for u: float in [0.12, 0.31, 0.5, 0.69, 0.88]:
			m.belly.append(absf(dist(line, rig.body.axis_at(u) + o) - rig.body.radius(u, false) - FLAT_CLEAR))
	for k in 8:
		var l: TardigradeSprite.Leg = rig._legs[k]
		var lg := rig.body.legs[k]
		var up := rig.body.up_at(clampf(rig.HIP[l.k] / rig.LEN + 0.5, 0.0, 1.0))
		var d := Vector2(lg.z - lg.x, lg.w - lg.y)
		if not rig.turning():
			m.lean.append(rad_to_deg(absf(d.angle_to(-up))))
		if l.swing < 0.0 and k >= 4:
			m.feet.append(maxf(0.0, dist(line, Vector2(lg.z, lg.w) + o) - rig.FOOT_H))
	var a := (rig.line[12] - rig.line[0]).angle() + (PI if rig._drawn_face < 0.0 else 0.0)
	if m.has("last"):
		m.turn.append(rad_to_deg(absf(angle_difference(m.last, a))))
	m.last = a


static func fresh() -> Dictionary:
	return {"belly": [], "feet": [], "lean": [], "turn": []}


static func stats(a: Array) -> Vector3:
	a.sort()
	var sum := 0.0
	for x: float in a:
		sum += x
	return Vector3(sum / maxi(1, a.size()), a[int(a.size() * 0.95)], a[-1]) if not a.is_empty() else Vector3.ZERO


func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _arg("seed", 1)
	p = load("res://src/player/Player.tscn").instantiate()
	add_child(p)
	WaterSim.detach()
	var m := fresh()
	for h in _arg("hills", 6):
		var line := hills(rng, h * 1000.0, 9)
		var b := body_of(line)
		add_child(b)
		p.global_position = line[0] + Vector2(20, -1)
		p.velocity = Vector2.ZERO
		p.is_wall_climbing = false
		p.state_machine.transition_to(&"Crawl")
		p.reset_physics_interpolation()
		p.rig.snap_to_player()
		for act: StringName in [&"move_right", &"move_left"]:
			Input.action_press(act)
			for i in 500:
				await get_tree().physics_frame
				p.hydration = p.max_hydration
				if i > 10 and p.global_position.x > line[0].x + 12.0 and p.global_position.x < line[-1].x - 12.0:
					sample(p.rig, line, m)
			Input.action_release(act)
		b.queue_free()
	for k: String in ["belly", "feet", "lean", "turn"]:
		var s := stats(m[k])
		print("GroundFit %-6s sr %.2f  p95 %.2f  max %.2f" % [k, s.x, s.y, s.z])
	get_tree().quit()
