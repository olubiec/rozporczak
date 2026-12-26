extends Node
## Zrzuty swiata: godot --path . res://tools/dev/Shot.tscn -- <katalog/prefiks> <seed> x,y x,y ...
## y = 0: powierzchnia w tym x. Kadr 320x180 bez skalowania.


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	WeatherManager.auto_cycle = false
	Settings.graphics = Settings.Graphics.FULL # na maszynie bez karty Auto wylaczyloby ozdoby
	var a := OS.get_cmdline_user_args()
	InfiniteMoss.pending_seed = int(a[1])
	var w: InfiniteMoss = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(w)
	w.refresh_view(true)
	for i in 60:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("%s_spawn.png" % a[0])
	for k in range(2, a.size()):
		var xy := a[k].split(",")
		var x := float(xy[0])
		var y := float(xy[1]) if float(xy[1]) > 0.0 else w.gen.surface(x) - 20.0
		var fy := w.gen.floor_below(x, y)
		for t in 30:
			if fy > 0.0:
				break
			y += 6.0
			fy = w.gen.floor_below(x, y)
		w.player.global_position = Vector2(x, fy - 1.0)
		w.player.velocity = Vector2.ZERO
		w.player.smooth_camera.sync_to_target()
		for i in 110:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a[0], k - 1])
		print("shot ", k - 1, " ", w.player.global_position)
	get_tree().quit()
