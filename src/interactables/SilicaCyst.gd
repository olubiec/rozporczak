class_name SilicaCyst
extends Area2D
## Szklista cysta krzemionkowa w Podlozu: widoczny lup za "zamkiem".
## Bez Krzemionkowych Sztyletow sztylety sie zeslizguja (zaprasza do linienia na okrzemkach).
## Po rozbiciu wysypuje kesy, ktore trzeba zebrac do brzucha.

const LOOT := [ResourceNode.ResourceType.SPORE, ResourceNode.ResourceType.DIATOM, ResourceNode.ResourceType.SPORE, ResourceNode.ResourceType.POLLEN]
const RESOURCE_SCENE := "res://src/interactables/ResourceNode.tscn"

var is_broken: bool = false
var _t: float = 0.0
var _shake: float = 0.0
var _hint_cd: float = 0.0
var sprite: Sprite2D
var _key := Vector2i.ZERO  # miejsce z generatora: cysta moze opasc, a pamiec o rozbiciu zostaje


func _ready() -> void:
	add_to_group(&"falls")
	add_to_group(&"coop_synced")
	_key = Vector2i(global_position.round())
	if GameState.broken.has(_key):
		is_broken = true
		queue_free()
		return
	collision_layer = 8
	collision_mask = 0
	monitoring = false
	sprite = Sprite2D.new()
	sprite.texture = load("res://assets/sprites/props/silica_cyst.png")
	sprite.hframes = 2
	sprite.position = Vector2(0, -6)
	add_child(sprite)
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 9.0
	cs.shape = c
	cs.position = Vector2(0, -6)
	add_child(cs)
	var light := PointLight2D.new()
	light.texture = load("res://assets/sprites/vfx/radial_light.png")
	light.color = Color("6ff0d8")
	light.energy = 0.25
	light.texture_scale = 0.35
	light.position = Vector2(0, -6)
	add_child(light)


## Kolega rozbil to u siebie (gra w sieci).
func sync_from_state() -> void:
	if not is_broken and GameState.broken.has(_key):
		is_broken = true
		Juice.burst(global_position + Vector2(0, -8), Color("e8fafc"), 12, 60.0)
		queue_free()


func _process(delta: float) -> void:
	_t += delta
	_hint_cd = maxf(0.0, _hint_cd - delta)
	_shake = move_toward(_shake, 0.0, delta * 5.0)
	if sprite != null:
		sprite.position = Vector2(sin(_t * 50.0) * _shake * 2.0, -6.0 + sin(_t * 1.6) * 0.5)


func get_prompt_text() -> String:
	if GameState.trait_level(&"stylets") > 0:
		return "{pierce} Crack silica cyst"
	return "Silica cyst - needs Silica Stylets (molt on diatoms)"


func on_pierced(player: Player) -> void:
	if is_broken:
		return
	if GameState.trait_level(&"stylets") <= 0:
		_shake = 1.0
		Sfx.play(&"refuse", Juice.tone.bind(0.5, -9.0), Tuning.feel.audio_refuse_gap_s)
		Juice.hitstop(0.03)
		if _hint_cd <= 0.0:
			_hint_cd = 1.5
			Juice.float_text(global_position + Vector2(0, -10), "TOO HARD", Color("BFE3EA"))
			player.tell(&"interaction_prompt_changed", ["Too hard! Molt with diatoms -> Silica Stylets"])
		return
	is_broken = true
	GameState.broken[_key] = true
	GameState.mark_deed(&"cyst_cracked")
	sprite.frame = 1
	Juice.hitstop(0.09, 0.03)
	Juice.burst(global_position + Vector2(0, -6), Color("e8fafc"), 16, 70.0)
	Sfx.play(&"cyst_crack", Juice.tone.bind(1.6, -4.0))
	EventBus.camera_shake.emit(3.0, 0.25)
	Juice.float_text(global_position + Vector2(0, -12), "CRACKED!", Color("6FF0D8"))
	var parent := get_parent()
	var i := 0
	for t in LOOT:
		var r := (load(RESOURCE_SCENE) as PackedScene).instantiate() as ResourceNode
		r.one_shot = true
		r.resource_type = t
		var off := Vector2(-15.0 + 10.0 * i, -2.0)
		r.position = position
		parent.add_child(r)
		r.create_tween().tween_property(r, "position", position + off, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		i += 1
	var tw := create_tween()
	tw.tween_property(sprite, "modulate:a", 0.0, 0.6).set_delay(0.3)
	tw.tween_callback(queue_free)
