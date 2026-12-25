extends Node
## Losowe miejsca w swiecie i kazdy z 8 kierunkow trzymany przez 1,5 s. Szuka pulapek (z miejsca nie da
## sie wyjsc w zadna strone), drzenia (ruch w te i z powrotem przy jednym trzymanym klawiszu), ciala
## w terenie i odlotow od podloza.
##   godot --headless --fixed-fps 60 --path . res://tools/playtest/MoveFuzz.tscn -- seed=5 spots=40

const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
const HOLD := 90


func _ready() -> void:
	call_deferred("_run")


func _arg(key: String, def: int) -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return int(a.get_slice("=", 1))
	return def


func _keys(d: Vector2i) -> void:
	for a: StringName in [&"move_left", &"move_right", &"move_up", &"move_down"]:
		Input.action_release(a)
	if d.x != 0:
		Input.action_press(&"move_right" if d.x > 0 else &"move_left")
	if d.y != 0:
		Input.action_press(&"move_down" if d.y > 0 else &"move_up")


func _run() -> void:
	InfiniteMoss.pending_seed = _arg("seed", 5)
	GameState.reset_run()
	WeatherManager.auto_cycle = false
	var world := (load("res://src/world/InfiniteMoss.tscn") as PackedScene).instantiate() as InfiniteMoss
	add_child(world)
	var p: Player = world.player
	for c in range(-3, 4):
		var ch := world._make_chunk(c)
		if ch != null:
			ch.build_all()
	await get_tree().physics_frame
	var rng := RandomNumberGenerator.new()
	rng.seed = world.world_seed
	var spots := _arg("spots", 40)
	var traps := 0
	var shaky := 0
	var buried := 0
	var teleports := 0
	var runs := 0
	var air := 0
	var frames := 0
	var done := 0
	while done < spots:
		var at := Vector2(rng.randf_range(-700, 700), rng.randf_range(180, 700))
		if not p._is_free(at) or world.density_smooth(at + Vector2(0, 6)) <= 0.0 or world.gen.stamps.covers(at, 24.0):
			continue
		done += 1
		var best := 0.0
		for d in DIRS:
			_keys(Vector2i.ZERO)
			p.global_position = at
			p.velocity = Vector2.ZERO
			p.hydration = p.max_hydration
			p.surface_tension_timer = 0.0
			p.state_machine.transition_to(&"Crawl")
			p.reset_physics_interpolation()
			for _i in 8:
				await get_tree().physics_frame
			var from := p.global_position
			var last := from
			var dir_last := Vector2.ZERO
			var flips := 0
			_keys(d)
			for _i in HOLD:
				await get_tree().physics_frame
				frames += 1
				var s := p.global_position - last
				last = p.global_position
				if s.length() > 8.0:
					teleports += 1
				if p.state_machine.get_state_name() == &"Crawl" and not p.is_on_floor() and not p.is_wall_climbing:
					air += 1
				# drzenie = krok przeciwny do poprzedniego, tylko widoczny (>= 0,25 px na takt)
				if s.length() >= 0.25:
					if s.dot(dir_last) < 0.0:
						flips += 1
					dir_last = s
			runs += 1
			best = maxf(best, from.distance_to(p.global_position))
			if flips >= 6:
				shaky += 1
				print("  shaky %d flips at %s dir %s -> %s %s" % [flips, at.round(), d, p.global_position.round(), p.state_machine.get_state_name()])
			if world.density_smooth(p.global_position + Vector2(0, -5)) > 0.0 and not p.is_squeezed and not p.is_wall_climbing:
				buried += 1
				print("  buried at %s dir %s -> %s" % [at.round(), d, p.global_position.round()])
		if best < 10.0:
			traps += 1
			print("  trap at %s (best %.0f px)" % [at.round(), best])
	_keys(Vector2i.ZERO)
	print("MOVE seed=%d spots=%d runs=%d traps=%d shaky=%d buried=%d teleports=%d air=%.1f%%" % [world.world_seed, spots, runs, traps, shaky, buried, teleports, 100.0 * air / frames])
	get_tree().quit()
