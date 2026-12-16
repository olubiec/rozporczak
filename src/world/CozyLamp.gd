class_name CozyLamp
extends Node2D

@export var is_lit: bool = true:
	set(value):
		is_lit = value
		_sync_visuals()

@export var base_energy: float = 1.35
@export var base_scale: float = 2.0
@export var flicker_speed: float = 3.8

var _time: float = 0.0
var _lit_tex: Texture2D
var _off_tex: Texture2D

@onready var sprite: Sprite2D = $Sprite2D
@onready var light: PointLight2D = $PointLight2D
@onready var halo_sprite: Sprite2D = get_node_or_null("HaloSprite")


func _ready() -> void:
	_lit_tex = load("res://assets/sprites/props/cozy_lamp.png")
	_off_tex = load("res://assets/sprites/props/cozy_lamp_off.png")
	_time = randf() * TAU
	_sync_visuals()


func _process(delta: float) -> void:
	if not is_lit or light == null:
		return
	_time += delta * flicker_speed
	# Smooth organic sine + multi-harmonic micro-flicker (±0.08 energy, ±0.03 scale)
	var wave := sin(_time) * 0.55 + sin(_time * 2.37 + 0.8) * 0.30 + cos(_time * 4.13) * 0.15
	light.energy = base_energy + wave * 0.08
	light.texture_scale = base_scale + wave * 0.03
	if halo_sprite != null:
		halo_sprite.modulate.a = 0.28 + wave * 0.05


func _sync_visuals() -> void:
	if not is_node_ready():
		return
	if sprite != null:
		sprite.texture = _lit_tex if is_lit else _off_tex
	if light != null:
		light.enabled = is_lit
		light.visible = is_lit
	if halo_sprite != null:
		halo_sprite.visible = is_lit
