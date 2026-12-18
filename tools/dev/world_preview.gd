extends SceneTree
## Podglad ksztaltu swiata z seeda: godot --headless --script res://tools/dev/world_preview.gd -- <seed> <x0> <szerokosc> <out.png>

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var sd := int(args[0]) if args.size() > 0 else 1
	var x0 := int(args[1]) if args.size() > 1 else -600
	var w := int(args[2]) if args.size() > 2 else 2400
	var out := args[3] if args.size() > 3 else "/tmp/world.png"
	var g := WorldGen.new(sd)
	var img := Image.create(w, 760, false, Image.FORMAT_RGB8)
	for px in range(w):
		var x := float(x0 + px)
		var s := g.surface(x)
		for py in range(760):
			var d := g.density(x, float(py), s)
			var c := Color(0.05, 0.1, 0.09)
			if d > 0.0:
				match WorldGen.biome_at(x, float(py)):
					0: c = Color(0.3, 0.6, 0.25)
					1: c = Color(0.6, 0.55, 0.2)
					2: c = Color(0.55, 0.3, 0.15)
					_: c = Color(0.35, 0.28, 0.2)
				if d < 3.0:
					c = c.lightened(0.4)
			img.set_pixel(px, py, c)
	img.save_png(out)
	var maxs := 0.0
	var over := 0
	for i in range(0, 20000):
		var x := float(i) * 1.0 - 10000.0
		var sl := absf(g.surface(x + 6.0) - g.surface(x - 6.0)) / 12.0
		maxs = maxf(maxs, sl)
		if sl > 0.9: over += 1
	print("max surface slope ", maxs, " >0.9: ", over, "/20000  spawn ", g.find_spawn())
	quit()
