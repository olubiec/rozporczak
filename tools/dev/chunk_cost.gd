extends Node
## Koszt budowy chunkow (us): najgorszy pojedynczy krok i suma na chunk, wg etapu.
## godot --headless --path . res://tools/dev/ChunkCost.tscn


func _ready() -> void:
	for sd in [5, 123]:
		var g := WorldGen.new(sd)
		g.find_spawn()
		var worst := {}
		var total := {}
		for c in range(-2, 2):
			var ch := TerrainChunk.new()
			ch.setup(g, c, null)
			add_child(ch)
			for _guard in 400:
				if ch.is_done():
					break
				var st := ch.stage
				var t := Time.get_ticks_usec()
				ch.advance()
				t = Time.get_ticks_usec() - t
				worst[st] = maxi(int(worst.get(st, 0)), t)
				total[st] = int(total.get(st, 0)) + t / 4
			ch.queue_free()
		print("seed %d: najgorszy krok %s, razem na chunk %s" % [sd, worst, total])
	get_tree().quit()
