class_name SoftBarrier
extends StaticBody2D

@export var max_hits: int = 3

var hits_remaining: int = 3
var is_broken: bool = false

@onready var sprite: Sprite2D = $Sprite2D
@onready var body_shape: CollisionShape2D = $CollisionShape2D
@onready var hit_shape: CollisionShape2D = $HitArea/CollisionShape2D
@onready var break_sfx: AudioStreamPlayer = $BreakSFX


func _ready() -> void:
	hits_remaining = max_hits
	var s := load("res://assets/audio/sfx/barrier_break.wav")
	if s != null:
		break_sfx.stream = s
	if sprite != null:
		sprite.frame = 0


func apply_pierce() -> void:
	if is_broken:
		return
	hits_remaining -= 1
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
	body_shape.set_deferred("disabled", true)
	hit_shape.set_deferred("disabled", true)
	visible = false
	if break_sfx.stream != null:
		break_sfx.play()
		await break_sfx.finished
	queue_free()
