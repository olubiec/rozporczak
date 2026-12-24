class_name PatchGuard
extends Node
## Straznik kepek (PLAN_MVP 6): gdy po deszczu w swiecie zyje mniej niz patch_guard_min kepek, jedna
## dzika wyrasta przy wodzie daleko od domu, wiec glonow nie da sie stracic na stale. Kepki od straznika
## siedza w GameState.patches ze znacznikiem "guard", a generator ich nie zna: odtwarzamy je tutaj.

const STEP := 24.0


func _ready() -> void:
	EventBus.rain_counted.connect(func(_r, _h, _g): check.call_deferred())
	restore.call_deferred()


func restore() -> void:
	for key: Vector2i in GameState.patches:
		var d: Dictionary = GameState.patches[key]
		if bool(d.get("guard", false)) and not bool(d.gone) and _node_at(key) == null:
			_add(Vector2(key))


## Zywe kepki: zapamietane (takze w niezbudowanych chunkach) i stojace w swiecie.
func living() -> int:
	var seen := {}
	for key: Vector2i in GameState.patches:
		var d: Dictionary = GameState.patches[key]
		if not bool(d.gone) and not bool(d.dead) and int(d.m) > 0:
			seen[key] = true
	for n in get_tree().get_nodes_in_group(&"patches"):
		var p := n as AlgaePatch
		if not p.is_collected and not p.is_queued_for_deletion():
			seen[Vector2i(p.global_position.round())] = true
	return seen.size()


func check() -> void:
	if GameState.is_great_drought_next() or living() >= Tuning.economy.patch_guard_min:
		return
	var at := find_spot()
	if at == Vector2.INF:
		return
	var patch := _add(at)
	if patch != null:
		patch.guard = true
		patch._touch()


## Podloga daleko od domu: najblizsza wilgotna, a gdy takiej nie ma, najblizsza jakakolwiek.
func find_spot() -> Vector2:
	var w := get_tree().get_first_node_in_group(&"terrain_world")
	if w == null:
		return Vector2.INF
	var E: EconomyTuning = Tuning.economy
	var home := GameState.active_shelter_pos
	var dry := Vector2.INF
	var d := E.patch_guard_home_distance + 1.0
	while d <= E.patch_guard_search_distance:
		for side: float in [1.0, -1.0]:
			var x := roundf(home.x + side * d)
			var above_solid := true
			for k in range(-30, 51):
				var y := roundf(home.y) + k * 4.0
				var solid: bool = w.call(&"density_smooth", Vector2(x, y)) > 0.0
				if solid and not above_solid and _free(Vector2(x, y)):
					if WaterSim.was_moist_today(Vector2(x, y - 3.0)):
						return Vector2(x, y)
					if dry == Vector2.INF:
						dry = Vector2(x, y)
				above_solid = solid
		d += STEP
	return dry


func _free(at: Vector2) -> bool:
	for key: Vector2i in GameState.patches:
		if Vector2(key).distance_to(at) < Tuning.economy.plant_min_distance:
			return false
	return true


func _node_at(key: Vector2i) -> AlgaePatch:
	for n in get_tree().get_nodes_in_group(&"patches"):
		if Vector2i((n as AlgaePatch).global_position.round()) == key:
			return n
	return null


## Kepka jest dzieckiem warstwy rozgrywki (nie Residents, ktore chodza za domem).
func _add(at: Vector2) -> AlgaePatch:
	var w := get_tree().get_first_node_in_group(&"terrain_world")
	if w == null:
		return null
	var host: Node = w.get_node_or_null("Gameplay")
	var patch := AlgaePatch.new()
	patch.position = at
	(host if host != null else w).add_child(patch)
	return patch
