extends Node
## Kamien rosy w prawdziwym swiecie: czy cialo uspokaja sie w babelkach. Mierzy zakres obrotu, pozycji i ksztaltu
## kregoslupa w ostatnich 2 s oraz liczbe zmian kierunku (drgania). Dla porownania to samo w spokojnej wodzie.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/BubbleTour.tscn -- seed=5

const ACTS := {"idle": [], "up": [&"move_up"], "down": [&"move_down"], "right": [&"move_right"], "left": [&"move_left"]}

var world: InfiniteMoss
var p: Player


func _ready() -> void:
	_run.call_deferred()


func _press(acts: Array) -> void:
	for a: StringName in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if acts.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)


## Zwraca [zakres obrotu (st.), zakres pozycji (px), zakres ksztaltu (px), zmiany kierunku ksztaltu na sekunde].
func _watch(at: Vector2, acts: Array) -> Array:
	_press([])
	p.global_position = at
	p.velocity = Vector2.ZERO
	p.hydration = p.max_hydration
	p.state_machine.transition_to(&"Swim")
	p.reset_physics_interpolation()
	p.rig.snap_to_player()
	for i in 20:
		await get_tree().physics_frame
	_press(acts)
	for i in 100:
		await get_tree().physics_frame
	var rot := [INF, -INF]
	var pos := Rect2(p.global_position, Vector2.ZERO)
	var lo := PackedVector2Array()
	var hi := PackedVector2Array()
	var last := PackedVector2Array()
	var dirs := []
	var flips := 0
	for i in 120:
		await get_tree().process_frame
		var r := rad_to_deg(p.visual_root.rotation)
		rot = [minf(rot[0], r), maxf(rot[1], r)]
		pos = pos.expand(p.global_position)
		var pts: PackedVector2Array = p.rig.line
		if lo.is_empty():
			lo = pts.duplicate()
			hi = pts.duplicate()
			last = pts.duplicate()
			dirs.resize(pts.size())
			dirs.fill(0.0)
		for k in pts.size():
			lo[k] = lo[k].min(pts[k])
			hi[k] = hi[k].max(pts[k])
			var d := pts[k].y - last[k].y
			if absf(d) > 0.12:
				if d * dirs[k] < 0.0:
					flips += 1
				dirs[k] = d
		last = pts.duplicate()
	var shape := 0.0
	for k in lo.size():
		shape = maxf(shape, (hi[k] - lo[k]).length())
	return [rot[1] - rot[0], pos.size.length(), shape, flips / 2.0 / maxf(1.0, lo.size())]


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			InfiniteMoss.pending_seed = int(a.get_slice("=", 1))
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	world = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	p = world.player
	for c in range(-3, 4):
		var ch := world._make_chunk(c)
		if ch != null:
			ch.build_all()
	for i in 120:
		await get_tree().physics_frame
	var n := 0
	for k: String in WaterSim._springs.keys():
		var sp: Dictionary = WaterSim._springs[k]
		var id := int(sp.id)
		var at := WaterSim.cell_to_world(Vector2i(id % WaterSim.cols, id / WaterSim.cols))
		p.global_position = at
		for i in 90:
			await get_tree().physics_frame
		if WaterSim.volume_at(at) < 0.5:
			continue
		for off: Vector2 in [Vector2(0, 0), Vector2(8, -4)]:
			if not p._is_free(at + off) or WaterSim.volume_at(at + off) < 0.5:
				continue
			for a: String in ACTS:
				var m := await _watch(at + off, ACTS[a])
				print("BUB %s %-5s off %-9s rot %5.1f st  poz %5.1f px  ksztalt %4.1f px  drgania %4.1f/s  %s%s" % [k.left(8), a, off, m[0], m[1], m[2], m[3], p.state_machine.get_state_name(), "  <-- ZLE" if a == "idle" and (m[2] > 3.0 or m[3] > 3.0 or m[0] > 6.0) or m[3] > 6.0 else ""])
		n += 1
		if n >= 4:
			break
	print("BUBDONE sprezyn %d, zbadanych %d" % [WaterSim._springs.size(), n])
	get_tree().quit()
