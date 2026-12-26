extends Node
## Ile czasu zjada _process i _physics_process kazdej klasy (ms na klatke, srednio i najwiecej).
## Wezly sa wylaczane z petli silnika i wolane recznie, z zegarem.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/NodeCost.tscn -- seed=5

const FRAMES := 400
var cost := {}


func _ready() -> void:
	call_deferred("_run")


func _call_all(list: Array, fn: StringName, delta: float) -> void:
	for n: Node in list:
		if not is_instance_valid(n) or n.is_queued_for_deletion() or not n.is_inside_tree():
			continue
		var key := "%s.%s" % [(n.get_script() as Script).resource_path.get_file(), fn]
		var t := Time.get_ticks_usec()
		n.call(fn, delta)
		var dt := Time.get_ticks_usec() - t
		var c: Array = cost.get_or_add(key, [0, 0])
		c[0] += dt
		c[1] = maxi(c[1], dt)


func _run() -> void:
	InfiniteMoss.pending_seed = 5
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			InfiniteMoss.pending_seed = int(a.get_slice("=", 1))
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	world.refresh_view(true)
	while world.chunks.values().any(func(c: TerrainChunk) -> bool: return not c.is_done()):
		await get_tree().process_frame
	for i in 240:
		await get_tree().process_frame
	var proc := []
	var phys := []
	for n in get_tree().root.find_children("*", "", true, false):
		if n == self or n.get_script() == null:
			continue
		if n.is_processing():
			proc.append(n)
			n.set_process(false)
		if n.is_physics_processing():
			phys.append(n)
			n.set_physics_process(false)
	proc.sort_custom(func(a: Node, b: Node) -> bool: return a.process_priority < b.process_priority)
	var walk := "walk" in OS.get_cmdline_user_args()
	if walk:
		Input.action_press(&"move_right")
	for i in FRAMES:
		await get_tree().physics_frame
		_call_all(phys, &"_physics_process", 1.0 / 60.0)
		await get_tree().process_frame
		_call_all(proc, &"_process", 1.0 / 60.0)
	var keys := cost.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return cost[a][0] > cost[b][0])
	print("COST nodes: process %d, physics %d" % [proc.size(), phys.size()])
	for k: String in keys.slice(0, 22):
		print("COST %-42s avg %6.3f  max %6.2f ms" % [k, cost[k][0] / 1000.0 / FRAMES, cost[k][1] / 1000.0])
	get_tree().quit()
