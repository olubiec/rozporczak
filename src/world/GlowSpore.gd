class_name GlowSpore
extends Node2D

@export var is_amber: bool = false:
	set(value):
		is_amber = value
		_apply_style()

@export var base_energy: float = 0.55

var _time: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var halo: Sprite2D = $HaloSprite
@onready var light: PointLight2D = $PointLight2D


func _ready() -> void:
	_time = randf() * TAU
	_apply_style()


func _process(delta: float) -> void:
	_time += delta * 2.1
	var pulse := sin(_time) * 0.06
	if light != null:
		light.energy = base_energy + pulse
	if halo != null:
		halo.modulate.a = 0.24 + pulse * 0.5


func _apply_style() -> void:
	if not is_node_ready():
		return
	var tex_path := "res://assets/sprites/props/glow_mycelium_amber.png" if is_amber else "res://assets/sprites/props/glow_mycelium_teal.png"
	var light_col := Color("ffb648") if is_amber else Color("6ff0d8") # zarodniki grzybni: bursztyn / turkus (paleta Aura)
	if sprite != null:
		sprite.texture = load(tex_path)
	if light != null:
		light.color = light_col
		light.energy = base_energy
	if halo != null:
		halo.modulate = Color(light_col.r * 1.25, light_col.g * 1.25, light_col.b * 1.25, 0.24)
