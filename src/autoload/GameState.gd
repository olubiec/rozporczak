extends Node
## Stan rozgrywki: brzuch (plecak z ryzykiem), spizarnia w norce, cechy z linienia,
## jaja i kolonia, licznik deszczow do Wielkiej Suszy.
## Petla: zjedz (brzuch) -> wroc (spizarnia) -> wyliniej (cecha + jaja) -> deszcz (maluchy).

const FOODS := {
	&"algae": {"name": "Algae", "color": Color("7EA84E"), "store_as": &"algae", "value": 1},
	&"pollen": {"name": "Pollen", "color": Color("FFE36E"), "store_as": &"pollen", "value": 1},
	&"gold_pollen": {"name": "Golden pollen", "color": Color("FFB830"), "store_as": &"pollen", "value": 2},
	&"diatom": {"name": "Diatom silica", "color": Color("BFE3EA"), "store_as": &"diatom", "value": 1},
	&"spore": {"name": "Glow spore", "color": Color("6FF0D8"), "store_as": &"spore", "value": 1},
}

## Cecha -> pokarm, ktory ja buduje. Koszt poziomu: base + step * poziom.
const TRAITS := {
	&"belly": {"name": "Big Belly", "food": &"algae", "max": 4, "base": 3, "step": 2,
		"desc": "+1 belly slot, +15 moisture"},
	&"cuticle": {"name": "Thick Cuticle", "food": &"pollen", "max": 3, "base": 3, "step": 2,
		"desc": "Dry out 22% slower, curl faster"},
	&"stylets": {"name": "Silica Stylets", "food": &"diatom", "max": 2, "base": 2, "step": 2,
		"desc": "Crack silica cysts, 1-stab clogs"},
	&"glow": {"name": "Biolumen", "food": &"spore", "max": 2, "base": 2, "step": 2,
		"desc": "Glow; [Q] pings food nearby"},
}
const TRAIT_ORDER: Array[StringName] = [&"belly", &"cuticle", &"stylets", &"glow"]

const BASE_BELLY_SLOTS := 3
const EGGS_PER_MOLT := 2
const FIRST_GREAT_DROUGHT_AT := 8

var active_shelter_pos: Vector2 = Vector2.ZERO
var discovered_shelters: Array[Vector2] = []
var current_strata: StringName = &"thicket"

## Zawartosc brzucha (kolejnosc jedzenia). belly[0] jest najglebiej = bezpieczny slot.
var belly: Array[StringName] = []
## Zgodnosc wstecz: licznik zawartosci brzucha po id pokarmu.
var inventory: Dictionary = {}
var gut_slot: StringName = &""
var gut_color: Color = Color(0.494, 0.659, 0.306, 0.0)

var pantry: Dictionary = {}
var traits: Dictionary = {}
var instar: int = 1
var eggs: int = 0
var colony: int = 0
var rains: int = 0
var season: int = 1
var great_drought_at: int = FIRST_GREAT_DROUGHT_AT
var best_colony: int = 0


func set_active_shelter(pos: Vector2) -> void:
	active_shelter_pos = pos
	if not discovered_shelters.has(pos):
		discovered_shelters.append(pos)
	EventBus.active_shelter_changed.emit(pos)


# ---------------------------------------------------------------- brzuch

func belly_capacity() -> int:
	return BASE_BELLY_SLOTS + trait_level(&"belly")


func belly_free() -> int:
	return belly_capacity() - belly.size()


func is_belly_full() -> bool:
	return belly.size() >= belly_capacity()


func food_color(food_id: StringName) -> Color:
	var f: Dictionary = FOODS.get(food_id, {})
	return f.get("color", Color(0.494, 0.659, 0.306))


## Zjada pokarm do brzucha. Zwraca false, gdy brzuch jest pelny.
func eat(food_id: StringName) -> bool:
	if is_belly_full():
		EventBus.belly_full_bumped.emit()
		return false
	belly.append(food_id)
	_sync_belly()
	EventBus.food_eaten.emit(food_id, belly.size(), belly_capacity())
	return true


## Stare API (testy, GrowSpot): dodaje do brzucha tyle, ile sie zmiesci.
func add_item(item_id: StringName, amount: int = 1, _gut_tint: Color = Color.WHITE) -> void:
	for _i in range(maxi(0, amount)):
		if not eat(item_id):
			break


## Zuzywa pokarm: najpierw z brzucha, potem ze spizarni.
func consume_item(item_id: StringName, amount: int = 1) -> bool:
	if amount <= 0 or get_item_count(item_id) + int(pantry.get(item_id, 0)) < amount:
		return false
	var left := amount
	for i in range(belly.size() - 1, -1, -1):
		if left > 0 and belly[i] == item_id:
			belly.remove_at(i)
			left -= 1
	if left > 0:
		pantry[item_id] = int(pantry.get(item_id, 0)) - left
		EventBus.pantry_changed.emit(pantry.duplicate())
	_sync_belly()
	return true


func get_item_count(item_id: StringName) -> int:
	return int(inventory.get(item_id, 0))


## Wypadek (szok osmotyczny, porwanie przez wiatr): zostaje tylko najglebszy kes.
func drop_non_gut_items() -> void:
	if belly.size() > 1:
		var lost := belly.size() - 1
		belly = [belly[0]]
		EventBus.belly_lost.emit(lost)
	_sync_belly()


## Trawienie w norce: brzuch -> spizarnia. Zwraca liste zdeponowanych pokarmow (do efektow).
func deposit_belly() -> Array[StringName]:
	var moved: Array[StringName] = []
	for f in belly:
		var food: Dictionary = FOODS.get(f, {})
		var key: StringName = food.get("store_as", f)
		pantry[key] = int(pantry.get(key, 0)) + int(food.get("value", 1))
		moved.append(f)
	belly.clear()
	_sync_belly()
	if not moved.is_empty():
		EventBus.pantry_changed.emit(pantry.duplicate())
		EventBus.belly_deposited.emit(moved)
	return moved


func pantry_total() -> int:
	var t := 0
	for k in pantry:
		t += int(pantry[k])
	return t


func _sync_belly() -> void:
	inventory.clear()
	for f in belly:
		inventory[f] = int(inventory.get(f, 0)) + 1
	gut_slot = belly[belly.size() - 1] if not belly.is_empty() else &""
	if belly.is_empty():
		gut_color = Color(0.494, 0.659, 0.306, 0.0)
	else:
		var c := Color(0, 0, 0, 0)
		for f in belly:
			c += food_color(f)
		c /= float(belly.size())
		c.a = clampf(0.45 + 0.08 * belly.size(), 0.45, 0.85)
		gut_color = c
	EventBus.player_gut_color_changed.emit(gut_color)
	EventBus.inventory_updated.emit(inventory.duplicate())


# ---------------------------------------------------------------- linienie

func trait_level(t: StringName) -> int:
	return int(traits.get(t, 0))


func molt_cost(t: StringName) -> int:
	var d: Dictionary = TRAITS[t]
	return int(d["base"]) + int(d["step"]) * trait_level(t)


func is_trait_maxed(t: StringName) -> bool:
	return trait_level(t) >= int(TRAITS[t]["max"])


func can_molt(t: StringName) -> bool:
	if not TRAITS.has(t) or is_trait_maxed(t):
		return false
	return int(pantry.get(TRAITS[t]["food"], 0)) >= molt_cost(t)


func can_molt_any() -> bool:
	for t in TRAIT_ORDER:
		if can_molt(t):
			return true
	return false


## Linienie: placi spizarnia, cecha +1, w zrzuconej wylince zostaja jaja.
func molt(t: StringName) -> bool:
	if not can_molt(t):
		return false
	var food: StringName = TRAITS[t]["food"]
	pantry[food] = int(pantry.get(food, 0)) - molt_cost(t)
	traits[t] = trait_level(t) + 1
	instar += 1
	eggs += EGGS_PER_MOLT
	EventBus.pantry_changed.emit(pantry.duplicate())
	EventBus.molted.emit(t, trait_level(t))
	EventBus.colony_changed.emit(colony, eggs)
	return true


func drying_multiplier() -> float:
	return maxf(0.3, 1.0 - 0.22 * trait_level(&"cuticle"))


# ---------------------------------------------------------------- deszcz, kolonia, sezon

func rains_left() -> int:
	return maxi(0, great_drought_at - rains)


func is_great_drought_next() -> bool:
	return rains >= great_drought_at


## Wolane przez WeatherManager po kazdym deszczu (koniec suszy).
func on_rain() -> void:
	rains += 1
	var hatched := eggs
	colony += eggs
	eggs = 0
	best_colony = maxi(best_colony, colony)
	# maluchy zbieraja w okolicy norki: kazdy przynosi 1 kes (glony albo pylek)
	var gathered: Dictionary = {}
	for i in range(colony):
		var f: StringName = &"algae" if (i + rains) % 3 != 0 else &"pollen"
		pantry[f] = int(pantry.get(f, 0)) + 1
		gathered[f] = int(gathered.get(f, 0)) + 1
	if colony > 0:
		EventBus.pantry_changed.emit(pantry.duplicate())
	EventBus.colony_changed.emit(colony, eggs)
	EventBus.rain_counted.emit(rains, hatched, gathered)


## Wielka Susza: kazdy osobnik (Ty + kolonia) zjada 1 kes ze spizarni. Glodni nie przetrwaja.
## Zwraca podsumowanie i rozpoczyna nowy sezon (trudniejszy).
func resolve_great_drought() -> Dictionary:
	var need := colony + 1
	var have := pantry_total()
	var fed := mini(need, have)
	var eaten := 0
	var keys := pantry.keys()
	keys.sort_custom(func(a, b): return int(pantry[a]) > int(pantry[b]))
	while eaten < fed:
		var took := false
		for k in keys:
			if eaten < fed and int(pantry[k]) > 0:
				pantry[k] = int(pantry[k]) - 1
				eaten += 1
				took = true
		if not took:
			break
	var survivors := maxi(0, fed - 1)
	var lost := colony - survivors
	var result := {
		"season": season,
		"colony_before": colony,
		"survivors": survivors,
		"lost": lost,
		"food_eaten": eaten,
		"instar": instar,
		"score": survivors * 10 + (instar - 1) * 5 + pantry_total(),
	}
	colony = survivors
	season += 1
	rains = 0
	great_drought_at = FIRST_GREAT_DROUGHT_AT + 2 * (season - 1)
	EventBus.pantry_changed.emit(pantry.duplicate())
	EventBus.colony_changed.emit(colony, eggs)
	EventBus.great_drought_resolved.emit(result)
	return result


func season_drying_multiplier() -> float:
	return 1.0 + 0.15 * float(season - 1)


# ---------------------------------------------------------------- reszta

func set_strata(strata_name: StringName) -> void:
	if current_strata == strata_name:
		return
	current_strata = strata_name
	EventBus.strata_changed.emit(strata_name)


func reset_run() -> void:
	belly.clear()
	pantry.clear()
	traits.clear()
	instar = 1
	eggs = 0
	colony = 0
	rains = 0
	season = 1
	great_drought_at = FIRST_GREAT_DROUGHT_AT
	current_strata = &"thicket"
	_sync_belly()
	EventBus.pantry_changed.emit({})
	EventBus.colony_changed.emit(0, 0)
	EventBus.strata_changed.emit(current_strata)
