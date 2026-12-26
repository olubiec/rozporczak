class_name PierceState
extends PlayerState

var _timer: float = 0.0
var _hit_applied: bool = false
var _hit_targets: Array[Node] = []


func enter(_msg: Dictionary = {}) -> void:
	_timer = 0.32
	player.is_wall_climbing = player.cling_hold
	_hit_applied = false
	_hit_targets.clear()
	player.velocity.x *= 0.25
	player.play_directional_anim(&"pierce")
	if player.rig != null:
		player.rig.trigger_pierce(0.32)
	player.pierce_hitbox.monitoring = true
	Sfx.play(&"pierce", func() -> void:
		if player.pierce_sfx.stream != null:
			player.pierce_sfx.play())


func exit() -> void:
	player.pierce_hitbox.monitoring = false
	player.is_wall_climbing = false


func physics_update(delta: float) -> void:
	player.velocity.x = move_toward(player.velocity.x, 0.0, 400.0 * delta)
	if player.cling_hold:
		player.velocity = Vector2.ZERO # pazury trzymaja sciane
	elif not player.is_in_water():
		player.apply_gravity(delta)
	player.move_and_slide()
	player.update_hydration(delta, false)

	_timer -= delta
	if not _hit_applied and _timer <= 0.22:
		_hit_applied = true
		_apply_pierce_hits()

	if _timer <= 0.0:
		if player.is_in_water():
			state_machine.transition_to(&"Swim")
		else:
			state_machine.transition_to(&"Crawl")


func _apply_pierce_hits() -> void:
	for area in player.pierce_hitbox.get_overlapping_areas():
		if _hit_targets.has(area):
			continue
		_hit_targets.append(area)
		if area.has_method("on_pierced") and not Coop.asks(&"on_pierced", area):
			area.call("on_pierced", player)
	for body in player.pierce_hitbox.get_overlapping_bodies():
		if _hit_targets.has(body):
			continue
		_hit_targets.append(body)
		if body.has_method("on_pierced") and not Coop.asks(&"on_pierced", body as Node2D):
			body.call("on_pierced", player)
