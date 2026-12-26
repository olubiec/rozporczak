extends Node
## Czy widac, ze woda dopiero sie wlala: gracz idzie w bok, a test mierzy, o ile zmienia sie woda w kolumnach
## w pierwszych sekundach po wejsciu w kadr. Zrodla (staly prad) licza sie osobno.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/WaterArrive.tscn -- seed=5 dir=1


func _ready() -> void:
	_run.call_deferred()


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _run() -> void:
	InfiniteMoss.pending_seed = _arg("seed", 5)
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	var p: Player = world.player
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var dir := float(_arg("dir", 1))
	var half := 160.0
	var born := {}
	var first := {}
	var moved := 0.0
	var worst := 0.0
	var worst_at := Vector2.ZERO
	var frames := 0
	if _arg("rain", 0) == 0:
		WaterSim._rain_left = 0.0
	for f in 60 * 40:
		p.global_position.x += dir * 32.0 / 60.0
		if absf(p.global_position.x) > 1200.0:
			break
		await get_tree().physics_frame
		if f % 3 != 0:
			continue
		frames += 1
		WaterSim._join()
		var a := WaterSim.world_to_cell(p.global_position - Vector2(half, 0)).x
		var b := WaterSim.world_to_cell(p.global_position + Vector2(half, 0)).x
		for i in range(maxi(0, a), mini(WaterSim.cols, b)):
			if not born.has(i):
				born[i] = f
				var col := PackedFloat32Array()
				for j in WaterSim.rows:
					col.append(WaterSim._v[j * WaterSim.cols + i])
				first[i] = col
			elif f - int(born[i]) == 120:
				# po 2 s w kadrze: ile objetosci w kolumnie jest gdzie indziej niz na wejsciu
				var d := 0.0
				for j in WaterSim.rows:
					d += absf(WaterSim._v[j * WaterSim.cols + i] - first[i][j])
				moved += d
				if d > 0.8 and _arg("log", 0) == 1:
					var out := ""
					for j in WaterSim.rows:
						var dv: float = WaterSim._v[j * WaterSim.cols + i] - first[i][j]
						if absf(dv) > 0.15:
							out += " y%d %.2f>%.2f" % [j * 8, first[i][j], first[i][j] + dv]
					var near := ""
					for k in WaterSim._springs:
						var sp := WaterSim.cell_to_world(Vector2i(int(WaterSim._springs[k].id) % WaterSim.cols, int(WaterSim._springs[k].id) / WaterSim.cols))
						if absf(sp.x - WaterSim.origin.x - i * 8.0) < 70.0:
							near += " %s(%.0f,%.0f)" % [k, sp.x, sp.y]
					print("  x%.0f t%.1f d%.2f:%s | %s" % [WaterSim.origin.x + i * 8.0, f / 60.0, d, out, near])
				if d > worst:
					worst = d
					worst_at = Vector2(WaterSim.origin.x + i * 8.0, p.global_position.y)
	print("ARRIVE seed=%d dir=%d kolumn %d  zmiana na kolumne %.3f  najgorsza %.2f przy x=%.0f" % [_arg("seed", 5), int(dir), born.size(), moved / maxf(1.0, born.size()), worst, worst_at.x])
	get_tree().quit()
