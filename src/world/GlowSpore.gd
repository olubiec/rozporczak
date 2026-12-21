class_name GlowSpore
extends Node2D

@export var is_amber: bool = false:
	set(value):
		is_amber = value
		_apply_style()

## false = samo swiatlo (norka swieci wlasnym wnetrzem).
@export var visible_mycelium: bool = true

@export var base_energy: float = 0.40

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
		halo.modulate.a = 0.16 + pulse * 0.35


func _apply_style() -> void:
	if not is_node_ready():
		return
	var tex_path := "res://assets/sprites/props/glow_mycelium_amber.png" if is_amber else "res://assets/sprites/props/glow_mycelium_teal.png"
	var light_col := Color("ffb648") if is_amber else Color("6f9cf0") # zarodniki grzybni: bursztyn / turkus (paleta Aura)
	if sprite != null:
		sprite.texture = load(tex_path)
		sprite.visible = visible_mycelium
		# ozdoba nie moze udawac znajdzki: chlodny, przygaszony blekit
		sprite.modulate = Color.WHITE if is_amber else Color(0.45, 0.55, 0.95, 0.8)
	if light != null:
		light.color = light_col
		light.energy = base_energy
	if halo != null:
		halo.modulate = Color(light_col.r, light_col.g, light_col.b, 0.16)
