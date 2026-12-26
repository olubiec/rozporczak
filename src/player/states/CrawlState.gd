class_name CrawlState
extends PlayerState


var _at_edge := false


func enter(_msg: Dictionary = {}) -> void:
	player.motion_mode = CharacterBody2D.MOTION_MODE_GROUNDED
	if player.rig != null:
		player.rig.set_curl_target(0.0)
	player.is_wall_climbing = player.cling_hold
	player.cling_hold = false
	player.play_directional_anim(&"idle")


func exit() -> void:
	player.is_wall_climbing = false
	player.is_stretching = false
	if player.rig != null:
		player.rig.set_edge_reach(false)


func handle_input(event: InputEvent) -> void:
	if player.controls.just(event, &"curl"):
		state_machine.transition_to(&"Curling")
	elif player.controls.just(event, &"pierce"):
		player.cling_hold = player.is_wall_climbing and not player.is_stretching
		state_machine.transition_to(&"Pierce")
	elif player.controls.just(event, &"interact"):
		if not player.try_interact():
			player.cling_hold = player.is_wall_climbing and not player.is_stretching
			state_machine.transition_to(&"Pierce")


func physics_update(delta: float) -> void:
	var buffered := player.take_buffered()
	if buffered != &"":
		var ev := InputEventAction.new()
		ev.action = player.controls.action(buffered)
		ev.pressed = true
		handle_input(ev)
		if state_machine.current_state != self:
			return
	if player.is_in_water():
		state_machine.transition_to(&"Swim")
		return

	var axis_x := player.controls.axis(&"move_left", &"move_right")
	var axis_y := player.controls.axis(&"move_up", &"move_down")
	var hold_up := axis_y < -0.25
	if player.is_stretching:
		# zaczete siegniecie dochodzi do konca samo; tylko kierunek przeciwny je zawraca
		if axis_x * player.reach_normal.x > 0.5 and not player.is_turning_back() and not player.turn_back():
			player.is_stretching = false
			player.is_wall_climbing = false
		elif player.reach_step(delta):
			_after_reach(delta)
			return
	_at_edge = false
	var clinging := player.is_wall_climbing and not player.is_stretching
	# waska szczelina: spada swobodnie, ale na dnie albo zaklinowany lapie sciane po stronie, w ktora idzie, i wychodzi
	var turn := clinging and axis_x * player.cling_normal.x > 0.5 and player.can_switch_crevice_wall()
	# wisial bez klawiszy: klawisz w strone sciany tez znaczy "wychodze ta strona"
	var up := clinging and player.is_cling_idle() and axis_x * player.cling_normal.x < -0.5
	if axis_y < 0.25 and (turn or up or (not clinging and (player.is_on_floor() or player.is_wedged()))):
		var gap := player.detect_crevice()
		if not gap.is_empty():
			var right := axis_x > 0.0 or (axis_x == 0.0 and not player.facing_left)
			var n: Vector2 = gap.right if right else gap.left
			if turn:
				player.mark_crevice_switch()
			player.start_cling(n, -signf(n.x))
			clinging = true
	if not clinging:
		var wall := player.detect_climbable_wall(axis_x)
		if hold_up and bool(wall.hit):
			var n: Vector2 = wall.normal
			# w gore sciany: styczna na prawej scianie wskazuje w gore, na lewej w dol
			player.start_cling(n, -signf(n.x))
			clinging = true
		elif axis_y > 0.25 and player.can_climb_down_edge() and player.try_edge_grab(Vector2(axis_x, axis_y)):
			player.start_cling(Vector2.UP, -1.0 if player.facing_left else 1.0)
			clinging = true
		elif absf(axis_x) > 0.05 and axis_y < 0.25 and not player.slide.riding:
			clinging = _grab_on_the_way(axis_x, Vector2(axis_x, axis_y), wall)
	player.is_stretching = false
	if clinging:
		# na ukos w gore albo w dol to wspinanie, nie siegniecie na druga strone
		var across := player.detect_bridge(axis_x if absf(axis_y) < 0.5 else 0.0, delta)
		if not across.is_empty() and not bool(across.ready):
			player.velocity = Vector2.ZERO
			player.update_hydration(delta, false)
			return
		if not across.is_empty():
			player.start_reach(across.position, across.normal, true)
			if player.reach_step(delta):
				_after_reach(delta)
			return
		if player.cling_step(delta, Vector2(axis_x, axis_y)):
			player.play_directional_anim(&"climb" if player.velocity.length() > 2.0 else &"idle")
			if player.rig != null:
				player.rig.set_edge_reach(false)
			if player.shadow_sprite != null:
				player.shadow_sprite.visible = false
			player.update_hydration(delta, false)
			if player.hydration <= 0.0:
				state_machine.transition_to(&"Dehydrated")
			return

	# siegniecie do sciany nad rozwidleniem: tylko z podloza, zeby nie odlatywal ze sciany w powietrze
	if hold_up and player.can_reach() and player.floor_recently():
		var reach := player.detect_reach_wall(axis_x)
		if bool(reach.hit):
			player.start_reach(reach.point, reach.normal)
			if player.reach_step(delta):
				_after_reach(delta)
			return

	player.is_wall_climbing = false
	var max_spd := player.crawl_speed * player.get_speed_multiplier()

	if player.slide.step(delta, axis_x):
		# rynna niesie; klawisze przyspieszaja albo pozwalaja brodzic pod prad
		if absf(axis_x) > 0.05:
			player.set_facing_vector(Vector2(axis_x, 0.0))
		elif player.slide.riding:
			player.set_facing_vector(Vector2(player.slide.dir, 0.0))
		player.approach_speed_x(player.slide.target_speed(axis_x), Tuning.extras.slide_response, delta)
	elif absf(axis_x) > 0.05 and not _at_edge:
		player.set_facing_vector(Vector2(axis_x, 0.0))
		# reversing: brake first (soft turn), then ease up to speed
		var response := player.crawl_brake if player.velocity.x * axis_x < -1.0 else player.crawl_response
		player.approach_speed_x(axis_x * max_spd, response, delta)
	else:
		player.approach_speed_x(0.0, player.crawl_brake, delta)
	# the gait follows the actual speed, not the key press (no moonwalking)
	if absf(player.velocity.x) > 1.2 and not player.slide.riding:
		player.play_directional_anim(&"crawl")
	else:
		player.play_directional_anim(&"idle")

	player.apply_gravity(delta)
	player.soft_move_and_slide()
	if player.rig != null:
		player.rig.set_edge_reach(absf(player.velocity.x) <= 1.2 and player.is_edge_ahead())
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = player.is_on_floor()

	player.update_hydration(delta, false)

	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")


## Chwyty bez klawisza w gore: za krawedzia, na stromym zboczu i w locie na sciane, w ktora leci.
func _grab_on_the_way(axis_x: float, want: Vector2, wall: Dictionary) -> bool:
	var dir := signf(axis_x)
	if not player.is_on_floor():
		if bool(wall.hit) and (wall.normal as Vector2).x * dir < 0.0 and player.velocity.y > 20.0 and player.detect_crevice().is_empty():
			player.start_cling(wall.normal)
			return true
		return false
	player.set_facing_vector(Vector2(dir, 0.0))
	if want.y < -0.25:
		# z klawiszem w gore nie schodzi w dol: dochodzi do samej krawedzi, siega na druga strone albo staje
		_at_edge = player.is_drop_ahead(dir, 3.0)
	elif player.is_drop_ahead(dir) and player.can_climb_down_edge():
		if player.try_edge_grab(want):
			player.wrap_edge(want)
			return true
		_at_edge = true # juz tu zawracal: staje na krawedzi, dopoki gracz nie zmieni klawisza
		return false
	var steep := player.detect_steep_ahead(dir)
	if not steep.is_empty():
		player.start_cling(steep.normal, dir)
		return true
	return false


func _after_reach(delta: float) -> void:
	player.play_directional_anim(&"climb")
	if player.rig != null:
		player.rig.set_edge_reach(false)
	if player.shadow_sprite != null:
		player.shadow_sprite.visible = false
	player.update_hydration(delta, false)
	if player.hydration <= 0.0:
		state_machine.transition_to(&"Dehydrated")
