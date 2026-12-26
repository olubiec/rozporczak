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
	ResourceType.ALGAE: "res://assets/sprites/props/ground_algae.png",
	ResourceType.POLLEN: "res://assets/sprites/props/ground_pollen.png",
	ResourceType.DIATOM: "res://assets/sprites/props/ground_diatom.png",
	ResourceType.SPORE: "res://assets/sprites/props/ground_spore.png",
}
const VARIANTS := 3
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
## Odmiana ksztaltu (3 klatki x odbicie), z seeda swiata.
@export var variant: int = 0:
	set(value):
		variant = value
		_sync_visual()
## Kes wysypany z cysty: nie odrasta po deszczu, znika po podniesieniu.
@export var one_shot: bool = false

var is_collected: bool = false
var _t: float = 0.0
var _bump: float = 0.0
var _key := Vector2i.ZERO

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
	add_to_group(&"coop_synced")
	if not one_shot:
		_key = Vector2i(global_position.round())
		if GameState.eaten.has(_key):
			_set_collected(GameState.days - int(GameState.eaten[_key]) < Tuning.economy.wild_regrow_days)
	EventBus.weather_phase_changed.connect(func(_p): _sync_visual())


func _process(delta: float) -> void:
	if is_collected or sprite == null:
		return
	_t += delta
	_bump = move_toward(_bump, 0.0, delta * 4.0)
	# kes lezy na ziemi: nie buja sie, tylko co ~3 s przebiega po nim blysk
	var breathe := 1.0
	var glint := pow(maxf(0.0, sin(_t * 1.05)), 24.0)
	sprite.scale = Vector2(breathe + _bump * 0.3, breathe - _bump * 0.25)
	sprite.position.x = sin(_t * 40.0) * _bump * 2.0
	if is_ripe():
		var tw := 0.5 + 0.5 * sin(_t * 6.0)
		sprite.modulate = Color(1.25 + 0.25 * tw, 1.0 + 0.15 * tw, 0.55, 1.0)
	else:
		var k := 1.12 + 0.55 * glint
		sprite.modulate = Color(k, k, k, 1.0)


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
		EventBus.action_refused.emit(global_position, &"full")
		return
	is_collected = true
	if not one_shot:
		GameState.eaten[_key] = GameState.days
	var col := GameState.food_color(food)
	Juice.hitstop(0.045)
	Juice.burst(global_position + Vector2(0, -6), col, 6, 30.0)
	var fill := float(GameState.belly.size()) / float(maxi(1, GameState.belly_capacity()))
	var file: StringName = {&"pollen": &"pickup_pollen", &"gold_pollen": &"pickup_pollen",
			&"diatom": &"pickup_diatom", &"spore": &"pickup_spore"}.get(food, &"bite")
	Sfx.play(file, Juice.tone.bind(0.9 + 0.5 * fill, -6.0))
	var label := Loc.t("+2 GOLD") if food == &"gold_pollen" else "+1"
	if GameState.is_belly_full():
		label += Loc.t("  FULL!")
	Juice.float_text(global_position, label, col.lightened(0.2))
	if player != null:
		Juice.fly_orb(global_position + Vector2(0, -6), player, col)
	visible = false
	collision_shape.set_deferred("disabled", true)
	if one_shot:
		queue_free()


## Stan od gospodarza (gra w sieci).
func sync_from_state() -> void:
	if not one_shot:
		var taken := GameState.eaten.has(_key)
		if taken != is_collected:
			_set_collected(taken)


func _set_collected(v: bool) -> void:
	is_collected = v
	visible = not v
	collision_shape.set_deferred("disabled", v)


## Dziki kes odrasta dopiero po wild_regrow_days dobach od zebrania.
func _on_grow_cycle_completed() -> void:
	if one_shot or not is_collected:
		return
	if GameState.days - int(GameState.eaten.get(_key, -99)) < Tuning.economy.wild_regrow_days:
		return
	GameState.eaten.erase(_key)
	_set_collected(false)
	if sprite != null:
		sprite.scale = Vector2(0.2, 0.2)
		create_tween().tween_property(sprite, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _sync_visual() -> void:
	if not is_node_ready() or sprite == null:
		return
	sprite.texture = load(TEXTURES.get(resource_type, TEXTURES[ResourceType.ALGAE]))
	sprite.modulate = Color.WHITE
	sprite.hframes = VARIANTS
	sprite.frame = variant % VARIANTS
	sprite.flip_h = (variant / VARIANTS) % 2 == 1
