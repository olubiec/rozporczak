extends Node
## Ten sam kadr przy rosnacej suchosci mchu: godot --path . res://tools/dev/DryShots.tscn -- <prefiks> <seed> <x> <y>


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	InfiniteMoss.pending_seed = int(a[1])
	var w: InfiniteMoss = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	w.player.global_position = Vector2(float(a[2]), float(a[3]))
	w.player.process_mode = Node.PROCESS_MODE_DISABLED
	WeatherManager.auto_cycle = false
	for i in 60:
		await get_tree().process_frame
	w.player.smooth_camera.sync_to_target()
	var steps := [[0, 0.0], [1, 0.0], [1, 1.0], [2, 1.0]]
	for k in steps.size():
		WeatherManager.set_phase(steps[k][0])
		WeatherManager.phase_timer = WeatherManager.get_phase_duration() * float(steps[k][1])
		w.dryness = w._dryness_target()
		for i in 6:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a[0], k])
	get_tree().quit()
