class_name GuestSync
extends RefCounted
## Gosc dopasowuje swoj swiat do stanu przyslanego przez gospodarza.

const NEAR := 12.0


static func apply_state(w: InfiniteMoss, news: Dictionary) -> void:
	for k: StringName in news:
		if String(k).begins_with("_"):
			continue
		if GameState.SAVED.has(k) and not LanLink.OWN_STATE.has(k):
			var v: Variant = GameState.get(k)
			if v is Array:
				(v as Array).assign(news[k])
			else:
				GameState.set(k, news[k])
	_belly(0, news.get(&"_your_belly"), news.get(&"_your_seedling"))
	_belly(1, news.get(&"_my_belly"), news.get(&"_my_seedling"))
	if news.has(&"pantry"):
		EventBus.pantry_changed.emit(GameState.pantry.duplicate())
	if news.has(&"colony") or news.has(&"eggs"):
		EventBus.colony_changed.emit(GameState.colony, GameState.eggs)
	if news.has(&"active_shelter_pos"):
		EventBus.active_shelter_changed.emit(GameState.active_shelter_pos)
	if news.has(&"traits"):
		for p in Coop.players():
			p._apply_traits()
	if news.has(&"patches"):
		_patches(w)
	if news.has(&"eaten") or news.has(&"broken") or news.has(&"barriers") or news.has(&"grow_spots") or news.has(&"deeds"):
		w.get_tree().call_group(&"coop_synced", &"sync_from_state")
	if news.has(&"_drops"):
		_drops(w, news[&"_drops"])
	if news.has(&"surprise"):
		w.get_tree().call_group(&"morning_surprise", &"sync_from_state")


static func _belly(slot: int, food: Variant, carried: Variant) -> void:
	GameState.acting = slot
	if food is Array and GameState.belly != food:
		GameState.belly.assign(food)
		GameState._sync_belly()
	if carried is Dictionary:
		GameState.seedling = carried
	GameState.acting = 0


static func _patches(w: InfiniteMoss) -> void:
	var known := {}
	for n in w.get_tree().get_nodes_in_group(&"patches"):
		var p := n as AlgaePatch
		if p.is_queued_for_deletion():
			continue
		known[p.key()] = true
		p.sync_from_state()
	for key: Vector2i in GameState.patches:
		if bool(GameState.patches[key].planted) and not known.has(key):
			w.add_patch(Vector2(key))


static func _drops(w: InfiniteMoss, wanted: Dictionary) -> void:
	var here := {}
	for n in w.get_tree().get_nodes_in_group(&"food"):
		var r := n as ResourceNode
		if r == null or not r.one_shot or r.is_queued_for_deletion():
			continue
		var at := Vector2i(r.position.round())
		if wanted.has(at):
			here[at] = true
		else:
			r.queue_free()
	for at: Vector2i in wanted:
		if here.has(at):
			continue
		var r := (load("res://src/interactables/ResourceNode.tscn") as PackedScene).instantiate() as ResourceNode
		r.one_shot = true
		r.resource_type = wanted[at]
		r.position = Vector2(at)
		w.get_node("Gameplay").add_child(r)


## Najblizszy przedmiot z tym dzialaniem w punkcie wskazanym przez goscia.
static func find_target(w: InfiniteMoss, verb: StringName, at: Vector2) -> Node2D:
	var best: Node2D = null
	var best_d := NEAR
	for n in w.find_children("*", "CollisionObject2D", true, false):
		var item := n as Node2D
		if not item.has_method(verb) or item.is_queued_for_deletion() or (item is Area2D and not (item as Area2D).monitorable):
			continue
		var d := item.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			best = item
	return best
