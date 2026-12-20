class_name ResourceNode
extends Area2D
## Kes pokarmu do nakłucia sztyletami. Kazda warstwa mchu ma swoj pokarm:
## Korona = pylek (w suszy dojrzewa w zloty, wart 2), Gestwina = glony, Podloze = okrzemki i zarodniki.

enum ResourceType {
	ALGAE = 0,
	POLLEN = 1,
	DIATOM = 2,
	SPORE = 3,
}

const TEXTURES := {
	ResourceType.ALGAE: "res://assets/sprites/props/algae_cluster.png",
	ResourceType.POLLEN: "res://assets/sprites/props/pollen_grain.png",
	ResourceType.DIATOM: "res://assets/sprites/props/diatom.png",
	ResourceType.SPORE: "res://assets/sprites/props/spore_pod.png",
}
const FOOD_IDS := {
	ResourceType.ALGAE: &"algae",
	ResourceType.POLLEN: &"pollen",
	ResourceType.DIATOM: &"diatom",
	ResourceType.SPORE: &"spore",
}

@export_enum("Algae", "Pollen", "Diatom", "Spore") var resource_type: int = ResourceType.ALGAE:
	set(value):
		resource_type = value
		_sync_visual()
## Kes wysypany z cysty: nie odrasta po deszczu, znika po podniesieniu.
@export var one_shot: bool = false

var is_collected: bool = false
var _t: float = 0.0
var _bump: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var pickup_sfx: AudioStreamPlayer = $PickupSFX


func _ready() -> void:
	add_to_group(&"food")
	_t = randf() * TAU
	_sync_visual()
	var s := load("res://assets/audio/sfx/pickup.wav")
	if s != null:
		pickup_sfx.stream = s
	EventBus.grow_cycle_completed.connect(_on_grow_cycle_completed)
	EventBus.weather_phase_changed.connect(func(_p): _sync_visual())


func _process(delta: float) -> void:
	if is_collected or sprite == null:
		return
	_t += delta
	_bump = move_toward(_bump, 0.0, delta * 4.0)
	# lekkie "oddychanie" kesu; dojrzaly pylek migocze, zarodnik pulsuje
	var breathe := 1.0 + 0.04 * sin(_t * 2.2)
	sprite.scale = Vector2(breathe + _bump * 0.3, breathe - _bump * 0.25)
	sprite.position.x = sin(_t * 40.0) * _bump * 2.0
	if is_ripe():
		var tw := 0.5 + 0.5 * sin(_t * 6.0)
		sprite.modulate = Color(1.25 + 0.25 * tw, 1.0 + 0.15 * tw, 0.55, 1.0)
	elif resource_type == ResourceType.SPORE:
		sprite.modulate = Color(1.0, 1.0, 1.0, 1.0) * (1.05 + 0.2 * sin(_t * 3.0))


## Pylek w Koronie dojrzewa, gdy przychodzi wysychanie: push-your-luck w oknie pogodowym.
func is_ripe() -> bool:
	return resource_type == ResourceType.POLLEN and WeatherManager.current_phase != WeatherManager.WeatherPhase.HUMID


func get_food_id() -> StringName:
	if is_ripe():
		return &"gold_pollen"
	return FOOD_IDS.get(resource_type, &"algae")


func on_pierced(player: Player) -> void:
	if is_collected:
		return
	var food := get_food_id()
	if not GameState.eat(food):
		# pelny brzuch: kes sie odbija, gracz dostaje jasny sygnal "wracaj do norki"
		_bump = 1.0
		Juice.float_text(global_position, "BELLY FULL", Color("FF9A6A"))
		Juice.tone(0.55, -10.0)
		return
	is_collected = true
	var col := GameState.food_color(food)
	Juice.hitstop(0.045)
	Juice.burst(global_position + Vector2(0, -6), col, 6, 30.0)
	var fill := float(GameState.belly.size()) / float(maxi(1, GameState.belly_capacity()))
	Juice.tone(0.9 + 0.5 * fill, -6.0)
	var label := "+2 GOLD" if food == &"gold_pollen" else "+1"
	if GameState.is_belly_full():
		label += "  FULL!"
	Juice.float_text(global_position, label, col.lightened(0.2))
	if player != null:
		Juice.fly_orb(global_position + Vector2(0, -6), player, col)
	visible = false
	collision_shape.set_deferred("disabled", true)
	if one_shot:
		queue_free()


func _on_grow_cycle_completed() -> void:
	if one_shot or not is_collected:
		return
	is_collected = false
	visible = true
	collision_shape.set_deferred("disabled", false)
	if sprite != null:
		sprite.scale = Vector2(0.2, 0.2)
		create_tween().tween_property(sprite, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sync_visual() -> void:
	if not is_node_ready() or sprite == null:
		return
	sprite.texture = load(TEXTURES.get(resource_type, TEXTURES[ResourceType.ALGAE]))
	sprite.modulate = Color.WHITE
