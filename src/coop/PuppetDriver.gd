class_name PuppetDriver
extends RefCounted
## Postac kolegi z sieci. Pozy przychodza kilkadziesiat razy na sekunde; miedzy nimi ruch jest
## dopowiadany, z malym opoznieniem, zeby wahania sieci nie szarpaly.

const KEEP := 12

var player: Player
var on_floor := true
var _poses: Array[Dictionary] = []   # {t, ...} z zegarem nadawcy
var _clock := 0.0
var _anim: StringName = &""


func _init(p: Player) -> void:
	player = p


## Poza mojego gracza do wyslania.
static func pose_of(p: Player, clock: float) -> Dictionary:
	return {
		"t": clock, "p": p.global_position, "v": p.velocity, "f": p.facing_vec, "l": p.facing_left,
		"face": p.rig.face, "s": p.state_machine.get_state_name(), "a": p.rig.mode_name(), "c": p.rig.curl_target(),
		"fl": p.is_on_floor(), "w": p.is_wall_climbing, "n": p.cling_normal, "st": p.is_stretching,
		"rh": p.reach_hold, "rn": p.reach_normal, "r": p.visual_root.rotation, "sq": p.is_squeezed,
		"h": p.hydration, "hm": p.max_hydration, "eat": p.controls.pressed(&"interact"), "z": p.wants_sleep,
		"load": p.rig.back_load.colors, "full": p.rig.back_load.full,
	}


func take(pose: Dictionary) -> void:
	if not _poses.is_empty() and float(pose.t) <= float(_poses.back().t):
		return
	if _poses.is_empty():
		_clock = float(pose.t) - Tuning.coop.puppet_delay_s
	_poses.append(pose)
	if _poses.size() > KEEP:
		_poses.pop_front()
	# przyciski i chec snu nie czekaja
	player.controls.held[&"interact"] = bool(pose.eat)
	player.wants_sleep = bool(pose.z)


## Wolane z fizyki gracza zamiast jego stanow.
func follow(delta: float) -> void:
	if _poses.is_empty():
		return
	var want := float(_poses.back().t) - Tuning.coop.puppet_delay_s
	_clock += delta
	# zegary sie rozjezdzaja: powoli dociagamy, a przy duzej roznicy skaczemy
	_clock = want if absf(want - _clock) > 0.5 else lerpf(_clock, want, 0.05)
	while _poses.size() > 2 and float(_poses[1].t) <= _clock:
		_poses.pop_front()
	var a := _poses[0]
	var b: Dictionary = _poses[1] if _poses.size() > 1 else a
	var span := float(b.t) - float(a.t)
	var k := clampf((_clock - float(a.t)) / span, 0.0, 1.0) if span > 0.0 else 1.0
	var from: Vector2 = a.p
	var to: Vector2 = b.p
	var before := player.global_position
	var jump := from.distance_to(to) > 48.0
	player.global_position = to if jump else from.lerp(to, k)
	if jump or before.distance_to(player.global_position) > 48.0:
		player.reset_physics_interpolation()
		player.rig.snap_to_player()
	_apply(b if k > 0.5 else a, (a.v as Vector2).lerp(b.v, k), lerp_angle(a.r, b.r, k))
	if player.rig.get_curl_amount() > 0.9:
		player.rig.add_roll(player.global_position.x - before.x)


func _apply(pose: Dictionary, vel: Vector2, tilt: float) -> void:
	var rig := player.rig
	player.velocity = vel
	player.facing_vec = pose.f
	player.facing_left = pose.l
	player.is_wall_climbing = pose.w
	player.cling_normal = pose.n
	player.is_stretching = pose.st
	player.reach_hold = pose.rh
	player.reach_normal = pose.rn
	player.is_squeezed = pose.sq
	player.hydration = pose.h
	player.max_hydration = pose.hm
	player.visual_root.rotation = tilt
	on_floor = pose.fl
	player.state_machine.mirror(pose.s)
	rig.set_face(pose.face)
	rig.set_curl_target(pose.c)
	rig.set_dehydrated(pose.s == &"Dehydrated")
	var anim: StringName = pose.a
	rig.set_anim_state(anim)
	if anim != _anim:
		_anim = anim
		if anim == &"pierce":
			rig.trigger_pierce()
	rig.back_load.colors.assign(pose.load)
	rig.back_load.full = pose.full
