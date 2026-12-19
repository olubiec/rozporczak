extends Node
## Most miedzy gra a strona WWW (eksport Web): panel testowy w HTML wysyla komendy JSON
## przez window.godotCmd(json), gra odpowiada stanem przez window.onGodotStatus(json).
## Poza przegladarka nic nie robi.

var _cb: JavaScriptObject
var _timer: float = 0.0


func _ready() -> void:
	if not OS.has_feature("web"):
		set_process(false)
		return
	_cb = JavaScriptBridge.create_callback(_on_cmd)
	JavaScriptBridge.get_interface("window").godotCmd = _cb
	JavaScriptBridge.eval("if (window.onGodotReady) window.onGodotReady();")


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0:
		return
	_timer = 0.2
	var world := get_tree().current_scene as InfiniteMoss
	if world == null or world.player == null:
		return
	var p: Player = world.player
	var st := ""
	if p.state_machine != null and p.state_machine.current_state != null:
		st = String(p.state_machine.current_state.name)
	var d := {
		"seed": world.world_seed,
		"state": st,
		"hyd": snappedf(p.hydration / maxf(p.max_hydration, 1.0), 0.01),
		"x": int(p.global_position.x),
		"y": int(p.global_position.y),
		"strata": String(GameState.current_strata),
		"weather": WeatherManager.get_phase_label(),
		"inv": GameState.inventory,
		"gut": GameState.gut_color.to_html(true),
		"anim": String(p.rig.body.animation) if p.rig != null else "",
		"dbg": p.rig != null and p.rig.is_debug_anim(),
		"fps": Engine.get_frames_per_second(),
		"chunks": world.chunks.size(),
	}
	JavaScriptBridge.eval("if (window.onGodotStatus) window.onGodotStatus(%s);" % JSON.stringify(d))


func _on_cmd(args: Array) -> void:
	var c: Variant = JSON.parse_string(str(args[0]))
	if typeof(c) != TYPE_DICTIONARY:
		return
	var world := get_tree().current_scene as InfiniteMoss
	if world == null or world.player == null:
		return
	var p: Player = world.player
	match str(c.get("cmd", "")):
		"seed":
			var sd := int(c.get("value", 0))
			if sd <= 0:
				var rng := RandomNumberGenerator.new()
				rng.randomize()
				sd = rng.randi_range(1, 999999999)
			InfiniteMoss.pending_seed = sd
			GameState.reset_run()
			get_tree().reload_current_scene()
		"same":
			InfiniteMoss.pending_seed = world.world_seed
			GameState.reset_run()
			get_tree().reload_current_scene()
		"gut":
			var col := Color(str(c.get("color", "#7ea84e")))
			col.a = clampf(float(c.get("alpha", 0.65)), 0.0, 1.0)
			GameState.gut_color = col
			EventBus.player_gut_color_changed.emit(col)
		"anim":
			if p.rig != null:
				p.rig.debug_play(StringName(str(c.get("name", ""))))
		"state":
			if p.rig != null:
				p.rig.debug_play(&"")
			p.state_machine.transition_to(StringName(str(c.get("name", "Crawl"))))
		"water":
			p.hydration = p.max_hydration
			EventBus.hydration_changed.emit(p.hydration, p.max_hydration)
		"drain":
			p.hydration = p.max_hydration * 0.08
			EventBus.hydration_changed.emit(p.hydration, p.max_hydration)
		"weather":
			WeatherManager.set_phase(int(c.get("value", 0)))
		"shelter":
			p.reset_to_shelter()
		"tp":
			_teleport(world, p, str(c.get("where", "ahead")))
		"item":
			if str(c.get("id", "")) == "algae":
				GameState.add_item(&"algae", 1, Color(0.494, 0.659, 0.306, 0.65))
			else:
				GameState.add_item(&"pollen", 1, Color(1.0, 0.89, 0.43, 0.72))


func _teleport(world: InfiniteMoss, p: Player, where: String) -> void:
	var g := world.gen
	var pos := p.global_position
	var target := Vector2.ZERO
	match where:
		"ahead", "back":
			var x := pos.x + (700.0 if where == "ahead" else -700.0)
			var y := g.surface(x) - 24.0
			var fy := g.floor_below(x, y)
			target = Vector2(x, (fy - 14.0) if fy > 0.0 else y)
		"cave":
			for dx in range(0, 1500, 12):
				for sgn in [1.0, -1.0]:
					var x: float = pos.x + float(dx) * sgn
					var y := 420.0
					while y < 700.0:
						var fy := g.floor_below(x, y)
						if not g.is_solid(x, y) and fy > 0.0 and fy - y < 40.0 and not g.is_solid(x, y - 20.0):
							target = Vector2(x, fy - 14.0)
							break
						y += 6.0
					if target != Vector2.ZERO:
						break
				if target != Vector2.ZERO:
					break
		"water":
			var best: Node2D = null
			var bd := 1e12
			for w in world.find_children("*", "WaterZone", true, false):
				var d := (w as Node2D).global_position.distance_squared_to(pos)
				if d < bd:
					bd = d
					best = w as Node2D
			if best != null:
				var poly: PackedVector2Array = best.get("_active_polygon")
				var cen := Vector2.ZERO
				for v in poly:
					cen += v
				if poly.size() > 0:
					cen /= float(poly.size())
				target = best.global_position + cen
	if target != Vector2.ZERO:
		p.global_position = target
		p.velocity = Vector2.ZERO
		p.reset_physics_interpolation()
		if p.rig != null:
			p.rig.snap_to_player()
