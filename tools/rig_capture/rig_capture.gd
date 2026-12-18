extends SceneTree
## Dev tool: renders the main scene, drives the player through a scripted
## sequence and saves native-resolution (480x270) frames + 8x crops of the
## tardigrade. Usage (needs a display, e.g. xvfb-run):
##   godot --path . --script res://tools/rig_capture/rig_capture.gd -- <out_dir>

var out_dir := "user://rig_capture"
var player: Node2D = null
var frame := 0
var shots: Array = []

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	var mode := args[1] if args.size() > 1 else "default"
	DirAccess.make_dir_recursive_absolute(out_dir)
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var inst := scene.instantiate()
	root.add_child(inst)
	player = inst.find_child("Player", true, false) as Node2D
	# schedule: [frame, action, name]
	if mode == "terrain":
		shots = [
			[2, "+move_left", ""],
			[60, "", "slope_a"],
			[75, "", "slope_b"],
			[90, "", "slope_c"],
			[110, "", "slope_d"],
			[111, "-move_left", ""],
			[200, "", "probe_a"],
			[230, "", "probe_b"],
			[260, "", "probe_c"],
			[261, "+move_right", ""],
			[700, "", "edge_a"],
			[740, "", "edge_b"],
			[741, "+move_up", ""],
			[800, "", "swim_up"],
			[801, "-move_right", ""],
			[802, "-move_up", ""],
			[900, "", "drift_a"],
			[930, "", "drift_b"],
		]
		return
	shots = [
		[40, "", "idle_a"],
		[70, "", "idle_b"],
		[71, "+move_right", ""],
		[100, "", "walk_r1"],
		[106, "", "walk_r2"],
		[112, "", "walk_r3"],
		[118, "", "walk_r4"],
		[160, "", "walk_r5"],
		[161, "-move_right", ""],
		[162, "+move_left", ""],
		[200, "", "walk_l1"],
		[207, "", "walk_l2"],
		[208, "-move_left", ""],
		[240, "", "stop"],
		[241, "+pierce", ""],
		[246, "", "pierce"],
		[247, "-pierce", ""],
		[290, "+curl", ""],
		[320, "", "curl_mid"],
		[400, "", "tun"],
		[401, "-curl", ""],
		[470, "", "uncurled"],
		[480, "+move_right", ""],
		[560, "", "walk_r6"],
		[640, "", "walk_r7"],
		[760, "", "walk_r8"],
		[761, "+move_down", ""],
		[820, "", "swim_a"],
		[860, "", "swim_b"],
		[861, "-move_right", ""],
		[900, "", "swim_c"],
		[901, "-move_down", ""],
		[960, "", "swim_drift"],
	]

func _process(_delta: float) -> bool:
	frame += 1
	for s in shots:
		if int(s[0]) != frame:
			continue
		var act: String = s[1]
		if act != "":
			var ev := InputEventAction.new()
			ev.action = StringName(act.substr(1))
			ev.pressed = act.begins_with("+")
			ev.strength = 1.0 if ev.pressed else 0.0
			Input.parse_input_event(ev)
		if String(s[2]) != "":
			_save(String(s[2]))
	return frame > 970

func _save(name: String) -> void:
	var img := root.get_texture().get_image()
	img.save_png("%s/%s_full.png" % [out_dir, name])
	if player == null:
		return
	var cam := player.get_viewport().get_camera_2d()
	var xf := player.get_viewport().get_canvas_transform()
	var sp: Vector2 = xf * player.global_position
	var sc := float(img.get_width()) / 480.0
	var r := Rect2i(int(sp.x * sc - 24 * sc), int(sp.y * sc - 26 * sc), int(48 * sc), int(32 * sc))
	r = r.intersection(Rect2i(0, 0, img.get_width(), img.get_height()))
	var crop := img.get_region(r)
	crop.resize(int(r.size.x / sc) * 8, int(r.size.y / sc) * 8, Image.INTERPOLATE_NEAREST)
	crop.save_png("%s/%s_zoom.png" % [out_dir, name])
	print("shot ", name, " player=", player.global_position, " cam=", cam != null)
