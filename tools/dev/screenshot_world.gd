extends Node
## Dev tool: renders the main scene at several camera spots and saves PNGs.
## Usage: xvfb-run godot --path . res://tools/dev/ScreenshotWorld.tscn -- <out_dir>

const SPOTS := {
	"spawn": null,
	"canopy": Vector2(700, 165),
	"thicket": Vector2(850, 420),
	"substrate": Vector2(900, 600),
}

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out_dir := "user://shots"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	var world: Node = load("res://src/world/MossCrossSection.tscn").instantiate()
	add_child(world)
	var player := world.find_child("Player", true, false) as Node2D
	for key in SPOTS:
		if player != null and SPOTS[key] != null:
			player.global_position = SPOTS[key]
			player.set_physics_process(false)
		for _i in range(40):
			await get_tree().process_frame
		var img := get_viewport().get_texture().get_image()
		img.save_png("%s/%s.png" % [out_dir, key])
		print("saved ", key)
	get_tree().quit()
