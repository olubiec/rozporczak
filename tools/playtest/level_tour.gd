extends Node
## Czy tafle w prawdziwym swiecie sa rowne. Po deszczu i po chwili spokoju szuka cial wody (spojne komorki nad
## podlozem) i porownuje lustro w sasiednich kolumnach. Splywy (prad) pomija.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/LevelTour.tscn -- seed=5 calm=20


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
	for i in 60:
		await get_tree().physics_frame
	WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)
	while WaterSim.is_raining():
		await get_tree().physics_frame
	for sec in [2, 5, 10, _arg("calm", 20)]:
		for i in 60 * int(sec):
			p.hydration = p.max_hydration
			await get_tree().physics_frame
		_report(p, "po %d s" % sec)
	get_tree().quit()


func _report(p: Player, label: String) -> void:
	var c := WaterSim.world_to_cell(p.global_position).x
	var pools := 0
	var bad := 0
	var worst := 0.0
	var where := Vector2.ZERO
	for j in range(2, WaterSim.rows - 2):
		var i := c - 50
		while i < c + 50:
			# odcinek komorek przy lustrze: woda, nad nia powietrze bez wody, pod nia pelno albo grunt
			var ys: Array[float] = []
			while i < c + 50 and _top(i, j):
				ys.append(WaterSim.cell_to_world(Vector2i(i, j)).y + 4.0 - 8.0 * minf(1.0, _vol(i, j)))
				i += 1
			if ys.size() >= 4 and absf(WaterSim.stream_at(WaterSim.cell_to_world(Vector2i(i - ys.size() / 2, j)))) < 2.0:
				pools += 1
				var d: float = ys.max() - ys.min()
				if d > 1.5:
					bad += 1
				if d > worst:
					worst = d
					where = WaterSim.cell_to_world(Vector2i(i - ys.size() / 2, j))
			i += 1
	# schodki: sasiednie glebokie kolumny z lustrem na innej wysokosci
	var steps := 0
	var at := Vector2.ZERO
	for i in range(c - 50, c + 50):
		for j in range(3, WaterSim.rows - 3):
			if not (_top(i, j) and _vol(i, j + 1) > 0.95):
				continue
			for side in [-1, 1]:
				# u sasiada na tej samej wysokosci powietrze bez wody, a nizej woda: tu lustro spada pionowo
				if not WaterSim.is_solid_cell(Vector2i(i + side, j)) and not WaterSim.is_solid_cell(Vector2i(i + side, j + 1)) \
						and _vol(i + side, j) < 0.02 and _vol(i + side, j + 1) < 0.9:
					steps += 1
					at = WaterSim.cell_to_world(Vector2i(i, j))
					if _arg("map", 0) == 1 and label.begins_with("po 5"):
						print("-- ", at, " gracz ", p.global_position.round(), " strumien ", WaterSim.stream_at(at))
						for y in range(j - 3, j + 5):
							var row := ""
							for x in range(i - 8, i + 9):
								row += "#" if WaterSim.is_solid_cell(Vector2i(x, y)) else ("." if _vol(x, y) < 0.02 else str(mini(9, int(_vol(x, y) * 9.0))))
							print(row)
	print("STEPS %-9s %d %s" % [label, steps, at.round()])
	print("LEVEL %-9s tafli %d, nierownych %d, najgorsza %.1f px przy %s" % [label, pools, bad, worst, where.round()])


func _vol(i: int, j: int) -> float:
	return WaterSim.volume_at(WaterSim.cell_to_world(Vector2i(i, j)))


func _top(i: int, j: int) -> bool:
	var here := Vector2i(i, j)
	if WaterSim.is_solid_cell(here) or _vol(i, j) < 0.1:
		return false
	if _vol(i, j - 1) > 0.02:
		return false
	var below := Vector2i(i, j + 1)
	return WaterSim.is_solid_cell(below) or _vol(i, j + 1) > 0.95
