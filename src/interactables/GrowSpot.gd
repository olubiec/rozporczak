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
	EventBus.grow_cycle_completed.connect(_on_grow_cycle_completed)
	stage = int(GameState.grow_spots.get(Vector2i(global_position.round()), Stage.EMPTY)) as Stage
	_sync_visual()


func interact(player: Player) -> void:
	match stage:
		Stage.EMPTY:
			if GameState.consume_item(&"algae", 1):
				stage = Stage.PLANTED
				_sync_visual()
				if sfx.stream != null:
					sfx.play()
				EventBus.interaction_prompt_changed.emit("Algae planted - wait for moisture cycle")
			else:
				EventBus.interaction_prompt_changed.emit("Need algae to plant")
		Stage.PLANTED:
			EventBus.interaction_prompt_changed.emit("Algae growing (wait for rain)")
		Stage.GROWN:
			player.hydration = player.max_hydration
			EventBus.hydration_changed.emit(player.hydration, player.max_hydration)
			stage = Stage.EMPTY
			_sync_visual()
			if sfx.stream != null:
				sfx.play()
			# plon: 1 glon zasiany -> 2 glony do spizarni (uprawa sie oplaca, ale wolno)
			GameState.pantry[&"algae"] = int(GameState.pantry.get(&"algae", 0)) + HARVEST
			EventBus.pantry_changed.emit(GameState.pantry.duplicate())
			Juice.burst(global_position + Vector2(0, -6), Color("7EA84E"), 10, 36.0)
			Juice.float_text(global_position, "+%d ALGAE  +MOISTURE" % HARVEST, Color("9CF29A"))
			Juice.tone(1.3, -6.0)
			EventBus.interaction_prompt_changed.emit("Hydration restored!")


func get_prompt_text() -> String:
	match stage:
		Stage.EMPTY:
			var have := GameState.get_item_count(&"algae") + int(GameState.pantry.get(&"algae", 0))
			return "{interact} Plant algae (grows 1 -> %d)" % HARVEST if have > 0 else "Algae bed (need algae)"
		Stage.PLANTED:
			return "Algae growing (wait for rain)"
		Stage.GROWN:
			return "{interact} Harvest (+%d algae, +moisture)" % HARVEST
	return ""


func _on_grow_cycle_completed() -> void:
	if stage == Stage.PLANTED:
		stage = Stage.GROWN
		_sync_visual()


func _sync_visual() -> void:
	GameState.grow_spots[Vector2i(global_position.round())] = int(stage)
	if sprite != null:
		sprite.frame = int(stage)
