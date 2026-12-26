class_name StateMachine
extends Node

@export var initial_state: PlayerState

var current_state: PlayerState
var _states: Dictionary = {}


func init(owner_player: Player) -> void:
	for child in get_children():
		if child is PlayerState:
			var s_name := StringName(child.name)
			_states[s_name] = child
			child.player = owner_player
			child.state_machine = self

	if initial_state != null:
		current_state = initial_state
	elif not _states.is_empty():
		current_state = _states.values()[0]

	if current_state != null:
		current_state.enter()
		owner_player.tell(&"player_state_changed", [StringName(current_state.name)])


func transition_to(state_name: StringName, msg: Dictionary = {}) -> void:
	if not _states.has(state_name):
		push_warning("StateMachine: missing state '%s'" % state_name)
		return
	var next_state: PlayerState = _states[state_name]
	if current_state == next_state:
		return
	if current_state != null:
		current_state.exit()
	current_state = next_state
	current_state.enter(msg)
	current_state.player.tell(&"player_state_changed", [state_name])


func process_input(event: InputEvent) -> void:
	if current_state != null:
		current_state.handle_input(event)


func process_frame(delta: float) -> void:
	if current_state != null:
		current_state.update(delta)


func process_physics(delta: float) -> void:
	if current_state != null:
		current_state.physics_update(delta)


func get_state_name() -> StringName:
	if current_state == null:
		return &""
	return StringName(current_state.name)


## Kolega z sieci: nazwa stanu bez wchodzenia w stan (bez dzwiekow i skutkow).
func mirror(state_name: StringName) -> void:
	if _states.has(state_name):
		current_state = _states[state_name]
