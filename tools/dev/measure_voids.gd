extends SceneTree
## Pomiar pustek swiata bez renderowania: wysokosc spadku i szerokosc jam pod powierzchnia.
## godot --headless --path . -s res://tools/dev/measure_voids.gd -- 1 123 777

const STEP := 8.0


func _init() -> void:
	var seeds: Array[int] = []
	for a in OS.get_cmdline_user_args():
		seeds.append(int(a))
	if seeds.is_empty():
		seeds = [1, 123, 777]
	for sd in seeds:
		var g := WorldGen.new(sd)
		g.find_spawn()
		var air := 0
		var total := 0
		var drops: Array[float] = []
		var widths: Array[float] = []
		var t0 := Time.get_ticks_usec()
		for i in range(-1400 / 8, 1400 / 8):
			var x := float(i) * STEP
			var s := g.surface(x)
			var run := 0
			for j in range(int(s / STEP) + 2, 90):
				total += 1
				if g.density(x, float(j) * STEP, s) <= 0.0:
					air += 1
					run += 1
				elif run > 0:
					drops.append(run * STEP)
					run = 0
			if run > 0:
				drops.append(run * STEP)
		var us := float(Time.get_ticks_usec() - t0) / maxf(1.0, total)
		for j in range(30, 90):
			var run := 0
			for i in range(-1400 / 8, 1400 / 8):
				var x := float(i) * STEP
				var y := float(j) * STEP
				var s := g.surface(x)
				if y > s + 16.0 and g.density(x, y, s) <= 0.0:
					run += 1
				elif run > 0:
					widths.append(run * STEP)
					run = 0
		drops.sort()
		widths.sort()
		print("seed %d: powietrze %.0f%%, pion p50/p90/max %d/%d/%d px, poziom p50/p90/max %d/%d/%d px, %.1f us/probka" % [
			sd, 100.0 * air / total, _q(drops, 0.5), _q(drops, 0.9), _q(drops, 1.0),
			_q(widths, 0.5), _q(widths, 0.9), _q(widths, 1.0), us])
	quit()


func _q(a: Array[float], q: float) -> int:
	return int(a[mini(a.size() - 1, int(q * a.size()))]) if not a.is_empty() else 0
