extends Node

var _failed: bool = false


func _assert(cond: bool, msg: String) -> void:
	if not cond:
		push_error("ASSERT FAILED: " + msg)
		print("ASSERT FAILED: " + msg)
		_failed = true
	else:
		print("PASS: " + msg)


func _step_physics(frames: int) -> void:
	var tree := get_tree()
	for _i in range(frames):
		await tree.physics_frame


func _release_all() -> void:
	for act in [&"move_left", &"move_right", &"move_up", &"move_down", &"curl"]:
		Input.action_release(act)


func _ready() -> void:
	call_deferred("_run_tests")


func _run_tests() -> void:
	var packed: PackedScene = load("res://src/world/MovementLabM1.tscn")
	_assert(packed != null, "MovementLabM1.tscn loads")
	if packed == null:
		get_tree().quit(1)
		return

	var world: Node2D = packed.instantiate()
	add_child(world)
	await _step_physics(5)

	var player: Player = world.get_node("Player")
	_assert(player != null and EventBus != null and GameState != null and WeatherManager != null, "Autoloads and Player initialized")
	if player == null:
		get_tree().quit(1)
		return
	_assert(player.state_machine.get_state_name() == &"Crawl", "Player starts in Crawl state")
	_assert(player.sprite.sprite_frames != null and player.sprite.sprite_frames.has_animation(&"idle"), "Player Aseprite SpriteFrames loaded")

	# 2. Horizontal crawl & hydration drain
	var start_x := player.global_position.x
	var start_h2o := player.hydration
	Input.action_press(&"move_right")
	await _step_physics(30) # ~0.5s
	Input.action_release(&"move_right")
	_assert(player.global_position.x > start_x + 15.0, "Crawl moves horizontally right (dx=%.2f)" % (player.global_position.x - start_x))
	_assert(player.hydration < start_h2o, "Hydration drains in air (%.2f -> %.2f)" % [start_h2o, player.hydration])

	# 3. Climb on ClimbableStemLeft (x=180, y=105..245)
	player.global_position = Vector2(180.0, 224.0)
	player.velocity = Vector2.ZERO
	await _step_physics(4)
	_assert(player.can_climb(), "Player detects ClimbableStemLeft")
	var climb_start_y := player.global_position.y
	Input.action_press(&"move_up")
	await _step_physics(25)
	Input.action_release(&"move_up")
	_assert(player.state_machine.get_state_name() == &"Climb", "Pressing up on stem transitions to Climb")
	_assert(player.global_position.y < climb_start_y - 10.0, "Climbing moves vertically up (dy=%.2f)" % (player.global_position.y - climb_start_y))

	# 4. Swim, hydration regen, and surface tension exit delay
	# GroundWaterPool center=(465, 304), size=(150, 56) -> x: 390..540, y: 276..332
	player.hydration = 60.0
	player.global_position = Vector2(526.0, 304.0)
	player.velocity = Vector2.ZERO
	await _step_physics(5)
	_assert(player.state_machine.get_state_name() == &"Swim", "Entering WaterZone transitions to Swim")
	var h2o_before_swim := player.hydration
	await _step_physics(15)
	_assert(player.hydration > h2o_before_swim + 2.0, "WaterZone regenerates hydration (%.2f -> %.2f)" % [h2o_before_swim, player.hydration])

	# Push right out of water edge (540 + 5px detector = 545): start near edge at 542
	player.global_position = Vector2(542.0, 304.0)
	player.velocity = Vector2(60.0, 0.0)
	await _step_physics(2)
	Input.action_press(&"move_right")
	await _step_physics(8) # past x=545, but < 0.22s outside
	var mid_state := player.state_machine.get_state_name()
	_assert(not player.is_in_water() and mid_state == &"Swim", "Surface tension holds player in Swim briefly outside edge (in_water=%s, state=%s)" % [player.is_in_water(), mid_state])
	await _step_physics(16) # total > 0.22s outside
	Input.action_release(&"move_right")
	var after_exit_state := player.state_machine.get_state_name()
	_assert(after_exit_state == &"Crawl" or after_exit_state == &"Climb", "Breaking surface tension pops player out to Crawl/Climb (state=%s)" % after_exit_state)

	# 5. Curling cancel + full curl into Tun (circular collision + pause drain + slope roll)
	player.reset_to_spawn()
	await _step_physics(4)
	Input.action_press(&"curl")
	await _step_physics(12)
	_assert(player.state_machine.get_state_name() == &"Curling", "Holding curl enters Curling state")
	Input.action_release(&"curl")
	await _step_physics(3)
	_assert(player.state_machine.get_state_name() == &"Crawl", "Releasing curl early cancels back to Crawl")

	# Full curl on slope (x=240, y=240) -> Tun
	player.global_position = Vector2(240.0, 240.0)
	await _step_physics(4)
	Input.action_press(&"curl")
	await _step_physics(100) # ~1.67s > 1.5s
	_assert(player.state_machine.get_state_name() == &"Tun", "Full 1.5s curl transitions to Tun")
	_assert(not player.tun_collision.disabled and player.normal_collision.disabled, "Tun enables circular collision shape")
	var tun_h2o := player.hydration
	var tun_x := player.global_position.x
	Input.action_release(&"curl")
	await _step_physics(30)
	_assert(is_equal_approx(player.hydration, tun_h2o), "Tun pauses air hydration drain (%.2f == %.2f)" % [tun_h2o, player.hydration])
	_assert(player.global_position.x > tun_x + 5.0, "Tun rolls down slope (dx=%.2f)" % (player.global_position.x - tun_x))

	# Uncurl cleanly on fresh curl press
	Input.action_press(&"curl")
	await _step_physics(2)
	Input.action_release(&"curl")
	await _step_physics(2)
	_assert(player.state_machine.get_state_name() == &"Crawl", "Fresh curl press uncurls Tun back to Crawl")

	# 6. Osmotic shock when hydration hits 0 during Curling
	player.global_position = Vector2(120.0, 224.0)
	player.hydration = 0.5
	WeatherManager.set_phase(WeatherManager.WeatherPhase.DROUGHT)
	Input.action_press(&"curl")
	await _step_physics(15)
	Input.action_release(&"curl")
	_assert(player.state_machine.get_state_name() == &"Dehydrated", "Hitting 0 hydration during Curling triggers Dehydrated")
	await _step_physics(145) # > 2.2s recovery_delay
	_assert(player.state_machine.get_state_name() == &"Crawl", "Player recovers from Dehydrated to Crawl")
	_assert(player.global_position.distance_to(GameState.active_shelter_pos) < 20.0, "Player wakes at active shelter")
	_assert(player.hydration >= 40.0, "Player wakes with partial hydration (%.1f)" % player.hydration)

	_release_all()
	get_tree().quit(1 if _failed else 0)
