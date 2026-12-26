extends Node
## Czy stojaca woda stoi. Staje przy kolejnych wodach prawdziwego swiata, czeka, az sie uloza, i liczy, ile
## lustro kazdej kolumny naskakalo w gore i w dol ponad to, o ile naprawde sie zmienilo.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/WaveTour.tscn -- seed=5 map=1

const SETTLE_S := 8
const WATCH_S := 8
const HALF := 22     # kolumn w kazda strone od srodka kadru
const LIMIT := 4.0   # px drgan przez WATCH_S, od ktorych to widac

var _seed := 5
var _map := false
var _shown := PackedFloat32Array()   # to, co rysuje WaterRenderer


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seed="):
			_seed = int(a.get_slice("=", 1))
		_map = _map or a == "map=1"
	_run.call_deferred()


func _run() -> void:
	InfiniteMoss.pending_seed = _seed
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	var p: Player = world.player
	p.set_physics_process(false)
	for i in 60:
		await get_tree().physics_frame
	var columns := 0
	var bad := 0
	for x: float in [p.global_position.x, -900.0, -500.0, 500.0, 900.0]:
		p.global_position.x = x
		for i in 60 * SETTLE_S:
			p.hydration = p.max_hydration
			await get_tree().physics_frame
		var c := WaterSim.world_to_cell(p.global_position).x
		_shown = WaterSim.volume_bytes().to_float32_array()
		var spots: Array[Vector2i] = []
		for i in range(maxi(1, c - HALF), mini(WaterSim.cols - 1, c + HALF)):
			for j in range(2, WaterSim.rows - 2):
				# dno kazdej wody w kolumnie
				if _vol(i, j) > 0.1 and WaterSim.is_solid_cell(Vector2i(i, j + 1)):
					spots.append(Vector2i(i, j))
		var last: Array[float] = []
		var first: Array[float] = []
		var moved: Array[float] = []
		var tape: Array[PackedFloat32Array] = []
		for s in spots:
			var y := _surface(s)
			last.append(y)
			first.append(y)
			moved.append(0.0)
			tape.append(PackedFloat32Array())
		for i in 60 * WATCH_S:
			p.hydration = p.max_hydration
			await get_tree().physics_frame
			if i % 3 != 0:
				continue
			_shown = WaterSim.volume_bytes().to_float32_array()
			for k in spots.size():
				var y := _surface(spots[k])
				moved[k] += absf(y - last[k])
				last[k] = y
				tape[k].append(y)
		var worst := 0.0
		var at := Vector2i.ZERO
		var here := 0
		for k in spots.size():
			var wobble := moved[k] - absf(last[k] - first[k])
			columns += 1
			if wobble > LIMIT:
				bad += 1
				here += 1
			if wobble > worst:
				worst = wobble
				at = spots[k]
		print("WAVE x=%d kolumn %d, drga %d, najgorsza %.1f px przy %s" % [x, spots.size(), here, worst, WaterSim.cell_to_world(at)])
		if _map and worst > LIMIT:
			_print_map(at)
			# przebieg kilku najgorszych: lustro co krok wody (1/20 s)
			var order := range(spots.size())
			order.sort_custom(func(m: int, n: int) -> bool: return moved[m] > moved[n])
			for k: int in order.slice(0, 12, 3):
				print("TAPE %s %.0f px: %s" % [spots[k] - at, moved[k], " ".join(Array(tape[k].slice(0, 60)).map(func(f: float) -> String: return "%.1f" % (spots[k].y * 8.0 + 8.0 - f)))])
	print("WAVE razem seed=%d: drga %d z %d kolumn" % [_seed, bad, columns])
	get_tree().quit()


## Lustro nad dnem s (px w dol); sucho = samo dno.
func _surface(s: Vector2i) -> float:
	var j := s.y
	while j > 1 and _vol(s.x, j) >= 0.9 and not WaterSim.is_solid_cell(Vector2i(s.x, j - 1)) and _vol(s.x, j - 1) >= 0.05:
		j -= 1
	return 8.0 * (float(j) + 1.0 - minf(1.0, _vol(s.x, j)))


func _print_map(at: Vector2i) -> void:
	for y in range(at.y - 8, at.y + 3):
		var row := ""
		for x in range(at.x - 16, at.x + 17):
			row += "  # " if WaterSim.is_solid_cell(Vector2i(x, y)) else ("  . " if _vol(x, y) < 0.005 else "%3d " % int(_vol(x, y) * 100.0))
		print(row)
	print("")


func _vol(i: int, j: int) -> float:
	return _shown[j * WaterSim.cols + i]
