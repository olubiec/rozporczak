extends Node
## Dev tool: nagrywa klipy mechanik z prawdziwej gry: zwijanie w beczulke (TUN), sztylety gebowe, plywanie w wodzie.
## Usage: xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 60 res://tools/dev/RecordFeatures.tscn -- <out_dir> <seed>

func _ready() -> void:
	call_deferred("_run")


func _frames(prefix: String, n: int, every: int = 2) -> void:
	var k := 0
	for f in range(n):
		await get_tree().process_frame
		if f % every == 0:
			get_viewport().get_texture().get_image().save_png("%s_%04d.png" % [prefix, k])
			k += 1


func _find_water(root: Node) -> WaterZone:
	for n in root.find_children("*", "WaterZone", true, false):
		return n as WaterZone
	return null


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out: String = args[0]
	var sd: int = int(args[1])
	DirAccess.make_dir_recursive_absolute(out)
	InfiniteMoss.pending_seed = sd
	var w: Node = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	var p := w.find_child("Player", true, false) as CharacterBody2D
	for _i in range(150):
		await get_tree().process_frame

	# TUN: przytrzymanie zwijania, czekanie, puszczenie
	Input.action_press(&"curl")
	await _frames(out + "/tun", 200)
	Input.action_release(&"curl")
	await _frames(out + "/tun_b", 120)
	# sztylety
	Input.action_press(&"pierce")
	await _frames(out + "/pierce", 50, 1)
	Input.action_release(&"pierce")

	# woda: szukaj basenu, wchodz do niego
	var wz := _find_water(w)
	var cx: float = p.global_position.x
	var tries := 0
	while wz == null and tries < 40:
		tries += 1
		cx += 256.0
		p.global_position = Vector2(cx, (w.gen as WorldGen).surface(cx) - 20.0)
		for _i in range(40):
			await get_tree().process_frame
		wz = _find_water(w)
	if wz:
		var ctr := wz.global_position + wz.zone_size * 0.5
		print("water at ", ctr)
		p.global_position = ctr
		p.velocity = Vector2.ZERO
		for _i in range(60):
			await get_tree().process_frame
		Input.action_press(&"move_right")
		await _frames(out + "/swim", 120)
		Input.action_release(&"move_right")
		Input.action_press(&"move_up")
		await _frames(out + "/swim2", 80)
		Input.action_release(&"move_up")
	print("features done")
	get_tree().quit()
