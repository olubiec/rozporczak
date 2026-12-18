extends SceneTree
## Statystyka nachylen realnej powierzchni (po szumie i jaskiniach): godot --headless --script res://tools/dev/slope_stats.gd -- <seed>
func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var g := WorldGen.new(int(args[0]) if args.size() > 0 else 1)
	var n := 30000
	var ys := PackedFloat32Array()
	ys.resize(n)
	for i in range(n):
		var x := float(i)
		var s := g.surface(x)
		var y := s - 14.0
		# najwyzsza lita komorka w oknie wokol linii terenu (pomija liscie-dachy)
		var found := -1.0
		while y < s + 40.0:
			if g.density(x, y, s) > 0.0:
				found = y
				break
			y += 1.0
		ys[i] = found
	var steep := 0
	var very := 0
	var worst := 0.0
	var wx := 0
	var holes := 0
	for i in range(4, n - 4):
		if ys[i] < 0.0 or ys[i - 4] < 0.0 or ys[i + 4] < 0.0:
			holes += 1
			continue
		var sl := absf(ys[i + 4] - ys[i - 4]) / 8.0
		if sl > worst:
			worst = sl
			wx = i
		if sl > 1.43: steep += 1
		if sl > 2.5: very += 1
	print("samples ", n, " steeper than 55deg: ", steep, "  than 68deg: ", very, " worst ", worst, " at x=", wx, " holes ", holes)
	quit()
