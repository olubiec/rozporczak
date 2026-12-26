extends Node
## Podglad licznika F3 na zywej grze: 6 s chodzenia, zrzut i tekst. Wymaga okna.
##   godot --path . res://tools/dev/FrameProbe.tscn -- <plik.png> [jezyk]


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 1:
		TranslationServer.set_locale(args[1])
	InfiniteMoss.pending_seed = 7
	GameState.reset_run()
	var w := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(w)
	w.refresh_view(false)
	var watch: FrameWatch = w.get_node("FrameWatch")
	watch.toggle()
	Input.action_press(&"move_right")
	await get_tree().create_timer(6.0).timeout
	# pod xvfb okno nie ma fokusu, wiec klatki podaje sie recznie
	watch.set_process(false)
	watch._clear()
	var last := Time.get_ticks_usec()
	for i in 200:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		watch.take((now - last) / 1000.0)
		last = now
	await RenderingServer.frame_post_draw
	print(watch._label.text)
	get_window().get_texture().get_image().save_png(args[0])
	get_tree().quit()
