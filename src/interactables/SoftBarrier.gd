class_name SoftBarrier
extends StaticBody2D

@export var max_hits: int = 3

var hits_remaining: int = 3
var is_broken: bool = false
var _key := Vector2i.ZERO  # miejsce z generatora: przeszkoda moze opasc, a pamiec zostaje

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var hit_shape: CollisionShape2D = $HitArea/CollisionShape2D
@onready var break_sfx: AudioStreamPlayer = $BreakSFX


func _ready() -> void:
	add_to_group(&"falls")
	add_to_group(&"coop_synced")
	_key = Vector2i(global_position.round())
	if GameState.barriers.has(_key):
		is_broken = true
		queue_free()
		return
	hits_remaining = max_hits
	var s := load("res://assets/audio/sfx/barrier_break.wav")
	if s != null:
		break_sfx.stream = s
	if sprite != null:
		sprite.frame = 0


## Kolega rozbil to u siebie (gra w sieci).
func sync_from_state() -> void:
	if not is_broken and GameState.barriers.has(_key):
		is_broken = true
		Juice.burst(global_position + Vector2(0, -8), Color("e8fafc"), 12, 60.0)
		queue_free()


func apply_pierce() -> void:
	if is_broken:
		return
	# twarde, krzemionkowe sztylety przebijaja zator jednym uklociem
	hits_remaining -= hits_remaining if GameState.trait_level(&"stylets") > 0 else 1
	Juice.hitstop(0.06)
	Juice.burst(global_position + Vector2(0, -16), Color("8a5a32"), 7, 34.0)
	EventBus.camera_shake.emit(1.5, 0.12)
	if sprite != null:
		sprite.frame = 1 if hits_remaining < max_hits else 0
		var tw := create_tween()
		tw.tween_property(sprite, "position:x", 2.0, 0.04)
		tw.tween_property(sprite, "position:x", -2.0, 0.04)
		tw.tween_property(sprite, "position:x", 0.0, 0.04)
	if hits_remaining <= 0:
		_break_barrier()


func _break_barrier() -> void:
	is_broken = true
	GameState.barriers[_key] = true
	Juice.burst(global_position + Vector2(0, -16), Color("b07a48"), 14, 60.0)
	Juice.float_text(global_position + Vector2(0, -20), "SHORTCUT!", Color("F5E6B8"))
	EventBus.camera_shake.emit(3.0, 0.25)
	body_shape.set_deferred("disabled", true)
	hit_shape.set_deferred("disabled", true)
	visible = false
	if not Sfx.play(&"barrier_break") and break_sfx.stream != null:
		break_sfx.play()
		await break_sfx.finished
	queue_free()
