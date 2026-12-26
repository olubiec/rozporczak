extends Node
## Dev tool: nagrywa klatki "wycieczki" przez swiat (prawdziwy input gracza) + render calej mapy.
## Usage: xvfb-run godot --path . res://tools/dev/RecordTour.tscn -- <out_dir>

# [nazwa, pozycja startowa, akcja, liczba klatek, pogoda]
const LEGS := [
	["norka", Vector2(120, 330), &"move_right", 70],
	["korona", Vector2(640, 165), &"move_right", 90],
	["gestwina", Vector2(780, 420), &"move_right", 90],
	["podloze", Vector2(860, 600), &"move_right", 90],
]
const STEP := 2  # co ile klatek zapisujemy

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out_dir := "user://tour"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world: Node = load("res://src/world/MossCrossSection.tscn").instantiate()
	add_child(world)
	var player := world.find_child("Player", true, false) as CharacterBody2D
	var n := 0
	for leg in LEGS:
		player.global_position = leg[1]
		player.velocity = Vector2.ZERO
		for _i in range(45):
			await get_tree().process_frame
		Input.action_press(leg[2])
		for f in range(leg[3]):
			await get_tree().process_frame
			if f % STEP == 0:
				get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, n])
				n += 1
		Input.action_release(leg[2])
	# susza: to samo miejsce, swiatlo i grading reaguja
	player.global_position = Vector2(640, 165)
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	for f in range(160):
		await get_tree().process_frame
		if f % 4 == 0:
			get_viewport().get_texture().get_image().save_png("%s/f_%04d.png" % [out_dir, n])
			n += 1
	print("frames ", n)
	get_tree().quit()
