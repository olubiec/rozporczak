extends Node
## Etap 0: skonczona kepka, materialy, kolizja w blokach, pedzel (kopanie/lepienie).
## godot --headless --path . res://tools/tests/VerifyTerrain.tscn

var _failed: int = 0
var _passed: int = 0


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] " + msg)
	else:
		_failed += 1
		push_error("[FAIL] " + msg)


func _ready() -> void:
	call_deferred("_run")


func _frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame
		await get_tree().physics_frame


func _run() -> void:
	WeatherManager.auto_cycle = false
	var world: InfiniteMoss = (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate()
	get_tree().root.add_child(world)
	await _frames(4)
	var gen := world.gen

	# 1. skonczona kepka
	_assert(world._make_chunk(WorldGen.CHUNK_MAX + 1) == null and world._make_chunk(WorldGen.CHUNK_MIN - 1) == null, "No chunks outside the clump")
	_assert(gen.density(WorldGen.X_MIN + 4.0, 300.0, gen.surface(WorldGen.X_MIN + 4.0)) > 0.0, "Left edge wall is solid")
	_assert(gen.material_at(WorldGen.X_MAX - 4.0, 300.0, gen.surface(WorldGen.X_MAX - 4.0)) == WorldGen.MAT_QUARTZ, "Edge wall is quartz")

	# 2. materialy: wszystkie wystepuja, miekki przy powierzchni
	var counts := [0, 0, 0, 0, 0]
	var surf_soft := 0
	var surf_n := 0
	for xi in range(-150, 150):
		var x := float(xi) * 9.7
		var s := gen.surface(x)
		for yi in range(0, 95):
			var y := float(yi) * 8.0
			if gen.density(x, y, s) > 0.0:
				var m := gen.material_at(x, y, s)
				counts[m] += 1
				if y - s < 20.0:
					surf_n += 1
					surf_soft += int(m != WorldGen.MAT_FELT)
	var soft_total: int = int(counts[WorldGen.MAT_SOFT]) + int(counts[WorldGen.MAT_MOSS]) + int(counts[WorldGen.MAT_THICKET])
	var total := float(soft_total + counts[WorldGen.MAT_FELT] + counts[WorldGen.MAT_QUARTZ])
	print("materials soft(peat/moss/thicket)/felt/quartz = ", [soft_total, counts[1], counts[2]], " -> ", [soft_total / total, counts[1] / total, counts[2] / total])
	_assert(soft_total / total > 0.4, "Soft terrain dominates")
	_assert(counts[WorldGen.MAT_MOSS] > 0 and counts[WorldGen.MAT_THICKET] > 0 and counts[WorldGen.MAT_SOFT] > 0, "All three soft materials (moss/thicket/peat) exist")
	_assert(counts[1] / total > 0.08 and counts[1] / total < 0.4, "Felt is common but not everywhere")
	_assert(counts[2] / total > 0.03 and counts[2] / total < 0.25, "Quartz exists as skeleton")
	_assert(surf_n > 0 and float(surf_soft) / surf_n > 0.97, "Near-surface terrain is never felt")

	# 3. kolizja w blokach
	var ch: TerrainChunk = world.chunks[floori(world.player.global_position.x / TerrainChunk.CHUNK_W)]
	ch.build_all()
	var bodies := ch.get_node("Collision").get_child_count()
	_assert(bodies > 8, "Collision split into blocks (%d bodies)" % bodies)

	# 4. pedzel: wykop w miekkim terenie pod spawnem
	var p := world.player.global_position + Vector2(0, 26)
	# punkt w miekkim torfie (pod startem bywa filc)
	# siec ma przeswity, wiec pasmo moze byc nizej niz tuz pod startem
	for k in range(0, 640, 4):
		var q2 := world.player.global_position + Vector2(float(k % 40) - 20.0, 18.0 + float(k / 40) * 8.0)
		if WorldGen.is_soft_mat(world.material_at(q2)) and world.density_at(q2) > 4.0:
			p = q2
			break
	var d0 := world.density_at(p)
	var t0 := Time.get_ticks_usec()
	var dug := 0
	for _k in range(6):
		dug += world.apply_brush(p, 12.0, -14.0, WorldGen.MAT_SOFT)
	var dt := (Time.get_ticks_usec() - t0) / 6000.0
	print("brush avg ms = ", dt, " dug cells = ", dug, " d0=", d0, " d1=", world.density_at(p))
	_assert(d0 > 0.0 and world.density_at(p) <= 0.0, "Digging carves soft terrain")
	_assert(dug > 0, "Digging reports removed cells")
	_assert(dt < 12.0, "Brush + block rebuild is cheap (%.2f ms)" % dt)
	var piled := 0
	for _k in range(6):
		piled += world.apply_brush(p, 8.0, 14.0, WorldGen.MAT_SOFT)
	_assert(piled < 0 and world.density_at(p) > 0.0, "Piling refills a hole")

	# 5. kwarc jest niezniszczalny
	var q := Vector2(WorldGen.X_MAX - 20.0, 400.0)
	var qch: TerrainChunk = world._make_chunk(WorldGen.CHUNK_MAX)
	qch.build_all()
	var dq := world.density_at(q)
	world.apply_brush(q, 14.0, -40.0, WorldGen.MAT_FELT)
	_assert(dq > 0.0 and absf(world.density_at(q) - dq) < 0.001, "Quartz cannot be dug even with stylets II")

	# 6. szew chunkow: wspolne probki pozostaja rowne po kopaniu na granicy
	var cb := float(ch.cx + 1) * TerrainChunk.CHUNK_W
	var nb: TerrainChunk = world._make_chunk(ch.cx + 1)
	nb.build_all()
	var seam := Vector2(cb, gen.surface(cb) + 30.0)
	world.apply_brush(seam, 14.0, -20.0, WorldGen.MAT_FELT)
	var a := ch.density_local(seam - ch.position)
	var b := nb.density_local(seam - nb.position)
	_assert(absf(a - b) < 0.0001, "Seam samples stay identical across chunks")

	print("=== VerifyTerrain: %d passed, %d failed ===" % [_passed, _failed])
	get_tree().quit(1 if _failed > 0 else 0)
