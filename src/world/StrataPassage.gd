class_name StrataPassage
extends Area2D

@export var target_position: Vector2 = Vector2.ZERO
@export var target_strata: StringName = &"canopy"
@export var cooldown: float = 0.8

var _locked_until: float = 0.0


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node2D) -> void:
	if not (body is Player):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _locked_until:
		return
	_locked_until = now + cooldown
	var world := get_tree().current_scene
	if world != null and world.has_method("transition_player_strata"):
		world.call("transition_player_strata", body, target_position, target_strata)
	else:
		body.global_position = target_position
		GameState.set_strata(target_strata)
