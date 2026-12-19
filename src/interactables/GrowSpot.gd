class_name GrowSpot
extends Area2D

enum Stage {
	EMPTY = 0,
	PLANTED = 1,
	GROWN = 2,
}

var stage: Stage = Stage.EMPTY

@onready var sprite: Sprite2D = $Sprite2D
@onready var sfx: AudioStreamPlayer = $SFX


func _ready() -> void:
	var s := load("res://assets/audio/sfx/pickup.wav")
	if s != null:
		sfx.stream = s
	EventBus.grow_cycle_completed.connect(_on_grow_cycle_completed)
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
			EventBus.interaction_prompt_changed.emit("Hydration restored!")


func get_prompt_text() -> String:
	match stage:
		Stage.EMPTY:
			return "{interact} Plant algae" if GameState.get_item_count(&"algae") > 0 else "Algae bed (need algae)"
		Stage.PLANTED:
			return "Algae growing (wait for rain)"
		Stage.GROWN:
			return "{interact} Drink dew (+100%)"
	return ""


func _on_grow_cycle_completed() -> void:
	if stage == Stage.PLANTED:
		stage = Stage.GROWN
		_sync_visual()


func _sync_visual() -> void:
	if sprite != null:
		sprite.frame = int(stage)
