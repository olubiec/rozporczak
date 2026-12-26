class_name GrowSpot
extends Area2D

enum Stage {
	EMPTY = 0,
	PLANTED = 1,
	GROWN = 2,
}

const HARVEST := 2

var stage: Stage = Stage.EMPTY

@onready var sprite: Sprite2D = $Sprite2D
@onready var sfx: AudioStreamPlayer = $SFX


func _ready() -> void:
	var s := load("res://assets/audio/sfx/pickup.wav")
	if s != null:
		sfx.stream = s
	add_to_group(&"coop_synced")
	EventBus.grow_cycle_completed.connect(_on_grow_cycle_completed)
	stage = int(GameState.grow_spots.get(Vector2i(global_position.round()), Stage.EMPTY)) as Stage
	_sync_visual()


func interact(player: Player) -> void:
	match stage:
		Stage.EMPTY:
			if GameState.consume_item(&"algae", 1):
				stage = Stage.PLANTED
				_sync_visual()
				Sfx.play(&"plant", _play_sfx)
				player.tell(&"interaction_prompt_changed", ["Algae planted - wait for moisture cycle"])
			else:
				player.tell(&"interaction_prompt_changed", ["Need algae to plant"])
		Stage.PLANTED:
			player.tell(&"interaction_prompt_changed", ["Algae growing (wait for rain)"])
		Stage.GROWN:
			player.refill()
			stage = Stage.EMPTY
			_sync_visual()
			Sfx.play(&"deposit", _play_sfx, 0.2)
			# plon: 1 glon zasiany -> 2 glony do spizarni (uprawa sie oplaca, ale wolno)
			GameState.add_to_pantry(&"algae", HARVEST)
			Juice.burst(global_position + Vector2(0, -6), Color("7EA84E"), 10, 36.0)
			Juice.float_text(global_position, Loc.t("+%d ALGAE  +MOISTURE") % HARVEST, Color("9CF29A"))
			Sfx.play(&"deposit", Juice.tone.bind(1.3, -6.0), 0.2)
			player.tell(&"interaction_prompt_changed", ["Hydration restored!"])


func _play_sfx() -> void:
	if sfx.stream != null:
		sfx.play()


func get_prompt_text() -> String:
	match stage:
		Stage.EMPTY:
			var have := GameState.get_item_count(&"algae") + int(GameState.pantry.get(&"algae", 0))
			return Loc.t("{interact} Plant algae (grows 1 -> %d)") % HARVEST if have > 0 else "Algae bed (need algae)"
		Stage.PLANTED:
			return "Algae growing (wait for rain)"
		Stage.GROWN:
			return Loc.t("{interact} Harvest (+%d algae, +moisture)") % HARVEST
	return ""


func _on_grow_cycle_completed() -> void:
	if stage == Stage.PLANTED:
		stage = Stage.GROWN
		_sync_visual()


## Stan od gospodarza (gra w sieci).
func sync_from_state() -> void:
	stage = int(GameState.grow_spots.get(Vector2i(global_position.round()), Stage.EMPTY)) as Stage
	_sync_visual()


func _sync_visual() -> void:
	GameState.grow_spots[Vector2i(global_position.round())] = int(stage)
	if sprite != null:
		sprite.frame = int(stage)
