extends Node
## Zaciecia w prawdziwym tempie (60 kl./s, bez --fixed-fps): wypisuje kazda klatke dluzsza niz 19 ms i co sie
## wtedy dzialo. Gracz losowo chodzi, wspina sie i kopie przez minute.
##   godot --headless --path . res://tools/playtest/LateFrames.tscn

var w: InfiniteMoss
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	Engine.max_fps = 60
	InfiniteMoss.pending_seed = 9; GameState.reset_run()
	w = load("res://src/world/InfiniteMoss.tscn").instantiate(); add_child(w)
	var p: Player = w.player; var rng := RandomNumberGenerator.new(); rng.seed = 1
	var keys: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"brush_dig"]
	p.brush.using_pad = true
	for i in 120: await get_tree().process_frame
	var last := Time.get_ticks_usec(); var late := 0; var n := 0; var all := PackedFloat32Array()
	var c0: Array = w.chunks.keys(); var st0 := ""; var v0 := 0
	for f in 60 * 60:
		if f % 60 == 0:
			for k in keys:
				if rng.randf() < 0.35: Input.action_press(k)
				else: Input.action_release(k)
			p.brush.carry.clear()
		if f % 600 == 599:
			var x := rng.randf_range(-1200.0, 1200.0); p.global_position = Vector2(x, w.gen.surface(x) - 12.0); p.velocity = Vector2.ZERO
			for i in 10: await get_tree().process_frame
			last = Time.get_ticks_usec()
		p.hydration = p.max_hydration
		await get_tree().process_frame
		var t := Time.get_ticks_usec(); var ms := (t - last) / 1000.0; last = t; all.append(ms); n += 1
		var st := ""
		for c in w.chunks:
			if not w.chunks[c].is_done(): st += "%s:%d " % [c, w.chunks[c].stage]
		if ms > 19.0:
			late += 1
			print("LATE f%d %.1f ms build [%s] was [%s] chunks %s dig %s nodes %d" % [f, ms, st, st0, "CHANGED %d>%d" % [c0.size(), w.chunks.size()] if c0 != w.chunks.keys() else "", Input.is_action_pressed(&"brush_dig"), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		c0 = w.chunks.keys(); st0 = st
	all.sort(); print("LATE total %d of %d  p99 %.1f max %.1f" % [late, n, all[int(n * 0.99)], all[-1]])
	get_tree().quit()
