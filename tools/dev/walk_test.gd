extends Node
## Dev tool: czy gracz idzie przez swiat bez zahaczania o szwy chunkow.
## Usage: xvfb-run godot --path . res://tools/dev/WalkTest.tscn -- <seed> <dir: right|left>

func _ready() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	InfiniteMoss.pending_seed = int(args[0]) if args.size() > 0 else 1
	var action := &"move_left" if args.size() > 1 and args[1] == "left" else &"move_right"
	var world: Node = load("res://src/world/InfiniteMoss.tscn").instantiate()
	add_child(world)
	var player := world.find_child("Player", true, false) as CharacterBody2D
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Input.action_press(action)
	Input.action_press(&"move_up")
	var last_x := player.global_position.x
	var stuck := 0
	for f in range(int(args[2]) if args.size() > 2 else 2400):
		await get_tree().physics_frame
		if f >= 2790 and f < 2795:
			for i in range(player.get_slide_collision_count()):
				var c := player.get_slide_collision(i)
				print("  collision with ", c.get_collider(), " normal ", c.get_normal(), " at ", c.get_position())
			print("  f=", f, " pos=", player.global_position, " vel=", player.velocity, " floor=", player.is_on_floor(), " wall=", player.is_on_wall(), " n_coll=", player.get_slide_collision_count())
		if false:
			var sm = player.get("state_machine")
			print("  f=%d pos=%s vel=%s floor=%s n=%s state=%s" % [f, player.global_position.round(), player.velocity.round(), player.is_on_floor(), player.get_floor_normal(), str(sm.current_state.name) if sm and sm.get("current_state") else "?"])
		if f % 120 == 0:
			var x := player.global_position.x
			print("f=%d x=%.0f y=%.0f  moved=%.0f chunks=%d" % [f, x, player.global_position.y, x - last_x, world.chunks.size()])
			if absf(x - last_x) < 6.0:
				stuck += 1
			last_x = x
	print("stuck_windows=", stuck)
	get_viewport().get_texture().get_image().save_png("/tmp/claude-0/s/803743378439/scratchpad/stuck.png")
	get_tree().quit()
