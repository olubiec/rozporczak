extends Node
## Dev tool: renderuje cala mape (1680x760) w SubViewport do jednego PNG.
func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var out := "user://overview.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out = args[0]
	var sv := SubViewport.new()
	sv.size = Vector2i(1680, 760)
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(sv)
	var world: Node = load("res://src/world/MossCrossSection.tscn").instantiate()
	sv.add_child(world)
	for _i in range(90):
		await get_tree().process_frame
	sv.get_texture().get_image().save_png(out)
	print("overview saved")
	get_tree().quit()
