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
## Przezyte doby (nie zeruja sie po Wielkiej Suszy, w odroznieniu od rains).
var days: int = 0
## Mlode, ktore jeszcze nie zbieraja: [doba wyklucia, ile].
var broods: Array = []
var dried_since_molt: bool = false
## Zebrane kesy (klucz miejsca -> doba) i rozbite cysty: swiat pamieta je takze po wczytaniu.
var eaten: Dictionary = {}
var broken: Dictionary = {}
var grow_spots: Dictionary = {}
var play_time: float = 0.0
## Kepki glonow, ktorych stan rozni sie od nietknietych (klucz = pozycja), i zalazek w pyszczku.
var patches: Dictionary = {}
var seedling: Dictionary = {}
## Mapa: odsloniete komorki 8 px i znaczniki gracza.
var seen := PackedByteArray()
var map_marks: Array = []
## Beczulki: id -> {awake, fed, hungry}.
var tuns: Dictionary = {}
## Dziennik tempa: [stadium, sekundy gry, doby] przy kazdym linieniu.
var stage_log: Array = []
## Czyny, ktore otwieraja linienia (PLAN_MVP 3.4): nazwa -> licznik. Przezywa zapis.
## Nazwy: &"patch_regrown", &"cyst_cracked", &"source_unclogged".
var deeds: Dictionary = {}
## Wszystko, co idzie do zapisu gry.
const SAVED: Array[StringName] = [&"active_shelter_pos", &"discovered_shelters", &"belly", &"pantry", &"traits", &"instar",
	&"eggs", &"colony", &"rains", &"season", &"great_drought_at", &"best_colony", &"days", &"broods",
	&"dried_since_molt", &"eaten", &"broken", &"grow_spots", &"play_time", &"stage_log", &"patches", &"seedling", &"seen", &"map_marks", &"tuns", &"deeds"]


func _process(delta: float) -> void:
	play_time += delta


func serialize() -> Dictionary:
	var d := {}
	for k in SAVED:
		var v: Variant = get(k)
		d[k] = v.duplicate(true) if v is Array or v is Dictionary else v.duplicate() if v is PackedByteArray else v
	return d


func deserialize(d: Dictionary) -> void:
	for k in SAVED:
		if not d.has(k):
			continue
		var v: Variant = get(k)
		if v is Array:
			(v as Array).assign((d[k] as Array).duplicate(true))
		elif v is Dictionary:
			set(k, (d[k] as Dictionary).duplicate(true))
		else:
			set(k, d[k])
	_sync_belly()
	EventBus.pantry_changed.emit(pantry.duplicate())
	EventBus.colony_changed.emit(colony, eggs)


func mark_deed(deed: StringName) -> void:
	deeds[deed] = int(deeds.get(deed, 0)) + 1


func deed_count(deed: StringName) -> int:
	return int(deeds.get(deed, 0))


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


## Warunki nastepnego stadium; {} gdy to juz ostatnie.
func next_stage() -> Dictionary:
	var i := instar - 1
	return Tuning.economy.molt_stages[i] if i < Tuning.economy.molt_stages.size() else {}


func droughts_survived() -> int:
	return season - 1


## Jedzenie na linienie z cecha t: koszt stadium plus koszt cechy.
func molt_needs(t: StringName) -> Dictionary:
	var need: Dictionary = (next_stage().get("food", {}) as Dictionary).duplicate()
	var food: StringName = TRAITS[t]["food"]
	need[food] = int(need.get(food, 0)) + molt_cost(t)
	return need


## Dlaczego nie mozna teraz liniec z cecha t ("" = mozna). Krotko: miesci sie w oknie norki.
func molt_block_reason(t: StringName) -> String:
	if next_stage().is_empty():
		return "Fully grown"
	if is_trait_maxed(t):
		return "Trait maxed"
	var st := next_stage()
	if droughts_survived() < int(st["droughts"]):
		return "Survive %d Great Drought(s)" % int(st["droughts"])
	if days < int(st["rains"]):
		return "Live through %d more rain(s)" % (int(st["rains"]) - days)
	var missing: PackedStringArray = []
	var need := molt_needs(t)
	for f in need:
		var lack := int(need[f]) - int(pantry.get(f, 0))
		if lack > 0:
			missing.append("%d %s" % [lack, str(FOODS[f]["name"]).get_slice(" ", 0).to_lower()])
	return "" if missing.is_empty() else "Need " + ", ".join(missing)


func can_molt(t: StringName) -> bool:
	return TRAITS.has(t) and molt_block_reason(t) == ""


func can_molt_any() -> bool:
	for t in TRAIT_ORDER:
		if can_molt(t):
			return true
	return false


## Ile jaj zostanie w wylince po linieniu z cecha t (zalezy od stadium i kondycji).
func eggs_for_molt(t: StringName) -> int:
	var n := int(next_stage().get("eggs", 0))
	if n <= 0:
		return 0
	var need := molt_needs(t)
	var left := 0
	for f in pantry:
		left += maxi(0, int(pantry[f]) - int(need.get(f, 0)))
	if n >= 2 and left >= Tuning.economy.egg_surplus:
		n += 1
	if dried_since_molt:
		n -= 1
	return maxi(1, n)


## Linienie: placi spizarnia, cecha +1, stadium +1; od dojrzalosci w wylince zostaja jaja.
func molt(t: StringName) -> bool:
	if not can_molt(t):
		return false
	var need := molt_needs(t)
	var laid := eggs_for_molt(t)
	for f in need:
		pantry[f] = int(pantry.get(f, 0)) - int(need[f])
	traits[t] = trait_level(t) + 1
	instar += 1
	eggs += laid
	dried_since_molt = false
	stage_log.append([instar, int(play_time), days])
	print("[Progress] stadium %d po %d min gry, doba %d, jaja %d" % [instar, int(play_time / 60.0), days, laid])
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
	var T: EconomyTuning = Tuning.economy
	rains += 1
	days += 1
	var hatched := eggs
	colony += eggs
	if eggs > 0:
		broods.append([days, eggs])
	eggs = 0
	best_colony = maxi(best_colony, colony)
	feed_residents()
	broods = broods.filter(func(b): return days - int(b[0]) < T.juvenile_rains)
	var young := 0
	for b in broods:
		young += int(b[1])
	# dorosle mlode zbieraja w okolicy norki: 1 kes (glony albo pylek) co gather_every dob
	var gathered: Dictionary = {}
	if days % T.gather_every == 0:
		for i in range(maxi(0, colony - young)):
			var f: StringName = &"algae" if (i + days) % 3 != 0 else &"pollen"
			pantry[f] = int(pantry.get(f, 0)) + 1
			gathered[f] = int(gathered.get(f, 0)) + 1
	if not gathered.is_empty():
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

## Nagrody (na stale, po przebudzeniu) i bonusy domownikow (tylko najedzonych). SPEC §10-11.
func has_boon(boon: StringName) -> bool:
	match boon:
		&"felt":
			return _tun_awake(1)
		&"seal":
			return _tun_awake(2)
		&"travel":
			return _tun_awake(3)
		&"carry":
			return _tun_awake(1) and not bool(tuns[1].hungry)
		&"hardy":
			return _tun_awake(2) and not bool(tuns[2].hungry)
		&"light":
			return _tun_awake(3) and not bool(tuns[3].hungry)
	return false


func _tun_awake(id: int) -> bool:
	return bool((tuns.get(id, {}) as Dictionary).get("awake", false))


## Premie od domownikow dla kepek.
func patch_dry_bonus() -> int:
	return 1 if has_boon(&"hardy") else 0


func patch_cap_bonus() -> int:
	return 0


## Bierze do `want` sztuk jedzenia ze spizarni, zaczynajac od najwiekszego zapasu. Zwraca ile wzial.
func take_from_pantry(want: int) -> int:
	var taken := 0
	while taken < want:
		var best: Variant = null
		for k in pantry:
			if int(pantry[k]) > 0 and (best == null or int(pantry[k]) > int(pantry[best])):
				best = k
		if best == null:
			break
		pantry[best] = int(pantry[best]) - 1
		taken += 1
	if taken > 0:
		EventBus.pantry_changed.emit(pantry.duplicate())
	return taken


## Nowa doba: domownicy jedza w kolejnosci obudzenia (M7-E3). Glodny zasypia, ale nie odchodzi (M11-E1).
func feed_residents() -> void:
	for id in tuns:
		var d: Dictionary = tuns[id]
		if not bool(d.awake):
			continue
		var hungry := take_from_pantry(Tuning.world.resident_food) < Tuning.world.resident_food
		if hungry != bool(d.hungry):
			d.hungry = hungry
			if hungry:
				EventBus.resident_slept.emit(id)
			else:
				EventBus.resident_woke.emit(id)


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
	days = 0
	broods.clear()
	dried_since_molt = false
	eaten.clear()
	broken.clear()
	grow_spots.clear()
	patches.clear()
	seedling.clear()
	seen.clear()
	map_marks.clear()
	tuns.clear()
	deeds.clear()
	discovered_shelters.clear()
	play_time = 0.0
	stage_log.clear()
	_sync_belly()
	EventBus.pantry_changed.emit({})
	EventBus.colony_changed.emit(0, 0)
	EventBus.strata_changed.emit(current_strata)
