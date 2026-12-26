extends Node
## Blona wody pod woda: wklada niesporczaka w glebokie miejsca prawdziwych jezior i liczy klatki, w ktorych
## widac blone wynurzania, choc nad grzbietem stoi woda albo sufit. Powinno byc 0.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/FilmTour.tscn -- seed=5

const ACTS := [[], [&"move_up"], [&"move_right"], [&"move_left"], [&"move_down", &"move_right"]]
const PLACES := 26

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


## Ciagla woda na 3 komorki nad grzbietem (komorka z bablem nie liczy sie jako powietrze) albo sufit.
func _covered(at: Vector2) -> bool:
	var air := 0
	for k in range(3, 7):
		var q := at + Vector2(0.0, -WaterSim.cell * k)
		if WaterSim.is_solid_cell(WaterSim.world_to_cell(q)):
			return air == 0
		air += int(WaterSim.volume_at(q) < 0.5)
	return air == 0


## Slupek wody nad postacia: # teren, liczba = zapelnienie w dziesiatych.
func _tell(acts: Array) -> void:
	var col := ""
	for k in range(-1, 9):
		var q := p.global_position + Vector2(0.0, -WaterSim.cell * k)
		col += "#" if WaterSim.is_solid_cell(WaterSim.world_to_cell(q)) else str(int(WaterSim.volume_at(q) * 10.0))
		col += " "
	print("FILM  %s klawisze %s, od stop w gore: %s| wyjscie=%s lustro %.0f px nad stopami" % [p.global_position.round(), acts, col, p.surface_tension_film.is_stretching_exit, p.global_position.y - p.surface_tension_film.anchor_world.y])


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
	for i in 90:
		await get_tree().physics_frame
	var spots: Array[Vector2] = []
	for j in range(6, WaterSim.rows - 2, 3):
		for i in range(2, WaterSim.cols - 2, 3):
			var at := WaterSim.cell_to_world(Vector2i(i, j))
			if WaterSim.volume_at(at) > 0.8 and WaterSim.volume_at(at + Vector2(0, -8)) > 0.8 and WaterSim.volume_at(at + Vector2(0, -16)) > 0.8:
				spots.append(at)
	var bad := 0
	var frames := 0
	var worst := {}
	for n in PLACES:
		var at := spots[n * spots.size() / PLACES]
		for acts: Array in ACTS:
			_press([])
			p.global_position = at
			p.velocity = Vector2.ZERO
			p.hydration = p.max_hydration
			p.state_machine.transition_to(&"Swim")
			for i in 6:
				await get_tree().physics_frame
			_press(acts)
			for i in 30:
				await get_tree().physics_frame
				if p.state_machine.get_state_name() == &"Swim" and _covered(p.global_position):
					frames += 1
					if p.surface_tension_film.active:
						bad += 1
						if not worst.has(at):
							_tell(acts)
						worst[at] = int(worst.get(at, 0)) + 1
	print("FILM blona pod woda: %d z %d klatek, miejsc %d z %d" % [bad, frames, worst.size(), PLACES])
	_press([])
	get_tree().quit()
