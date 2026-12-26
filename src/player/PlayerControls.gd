class_name PlayerControls
extends RefCounted
## Sterowanie jednego gracza. Sam gracz pyta o zwykle akcje ("move_left"), a tu wiadomo, z czyjego
## urzadzenia maja przyjsc. Solo: wszystkie urzadzenia. We dwoje: kazdy ma wlasny zestaw akcji
## (p1_..., p2_...). Postac kolegi z sieci dostaje tylko to, co przyslal (held).

const ACTIONS: Array[StringName] = [&"move_left", &"move_right", &"move_up", &"move_down", &"curl", &"interact",
	&"sense", &"pierce", &"brush_dig", &"brush_pile", &"brush_cycle", &"aim_left", &"aim_right", &"aim_up", &"aim_down"]

var prefix := ""
## Pad tego gracza; -1 = kazdy, -2 = zaden.
var pad := -1
var keyboard := true
## true: przyciski nie dzialaja (okno gry w sieci, gdy swiat nie moze stanac).
var frozen := false
var remote := false
var held := {}


## `own_pads`: pady tego gracza. Zestaw powstaje z biezacych przypisan, wiec zmiana klawiszy tez dziala.
static func make(slot: int, with_keyboard: bool, own_pads: Array[int]) -> PlayerControls:
	var c := PlayerControls.new()
	c.prefix = "p%d_" % (slot + 1)
	c.keyboard = with_keyboard
	c.pad = own_pads[0] if not own_pads.is_empty() else -2
	for a in ACTIONS:
		var own := StringName(c.prefix + a)
		if InputMap.has_action(own):
			InputMap.erase_action(own)
		InputMap.add_action(own, InputMap.action_get_deadzone(a))
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion:
				for id in own_pads:
					var copy := e.duplicate() as InputEvent
					copy.device = id
					InputMap.action_add_event(own, copy)
			elif with_keyboard:
				InputMap.action_add_event(own, e)
	return c


static func forget(slot: int) -> void:
	for a in ACTIONS:
		var own := StringName("p%d_%s" % [slot + 1, a])
		if InputMap.has_action(own):
			InputMap.erase_action(own)


func action(a: StringName) -> StringName:
	return a if prefix == "" else StringName(prefix + a)


func pressed(a: StringName) -> bool:
	if remote:
		return bool(held.get(a, false))
	return not frozen and Input.is_action_pressed(action(a))


func just(event: InputEvent, a: StringName) -> bool:
	return not remote and not frozen and event.is_action_pressed(action(a))


func axis(neg: StringName, pos: StringName) -> float:
	return 0.0 if remote or frozen else Input.get_axis(action(neg), action(pos))


func vector(left: StringName, right: StringName, up: StringName, down: StringName) -> Vector2:
	return Vector2.ZERO if remote or frozen else Input.get_vector(action(left), action(right), action(up), action(down))


## Czy zdarzenie pochodzi z urzadzenia tego gracza.
func owns(event: InputEvent) -> bool:
	if remote:
		return false
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return pad == -1 or event.device == pad
	return keyboard
