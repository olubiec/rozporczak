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
const DEED_TEXT := {&"patch_regrown": "Plant a seedling, let it regrow", &"cyst_cracked": "Crack a silica cyst",
	&"source_unclogged": "Unclog the Source"}
## Jak to zrobic: dwie linie do okna norki (po ok. 44 znaki).
const DEED_HOW := {
	&"patch_regrown": ["Eat wild algae down to one bite, take it,", "plant it on wet peat and sleep till it grows."],
	&"cyst_cracked": ["Glass balls hide deep below. With Silica", "Stylets stab one until it cracks."],
	&"source_unclogged": ["A felt plug blocks the pipe above the", "deep chamber. Dig it out from the top."]}
const TUN_HOW := {
	1: ["A quartz cup lies just under the peat. Dig", "through its lid and let water run in."],
	2: ["A felt chamber lies deeper. Droplet teaches", "you to dig felt; then feed her from the pantry."],
	3: ["The deepest felt chamber. Plant living", "algae next to Glimmer and keep it wet."]}
const DROUGHT_HOW := ["Dry days are counted at the top right. Fill", "the pantry, then sleep them through at home."]
const FOOD_WHERE := {&"algae": "green tufts by water", &"pollen": "yellow balls up high",
	&"diatom": "glass boats on stone", &"spore": "glowing dots deep down"}

var active_shelter_pos: Vector2 = Vector2.ZERO
var discovered_shelters: Array[Vector2] = []
var current_strata: StringName = &"thicket"

## Zawartosc brzucha (kolejnosc jedzenia). belly[0] jest najglebiej = bezpieczny slot.
## Kazdy gracz ma swoj brzuch i pyszczek; `acting` mowi, czyje sa teraz `belly` i `seedling`
## (ustawia to gracz na czas swojego ruchu, poza tym 0). Reszta stanu jest wspolna.
var bellies: Array = [[] as Array[StringName], [] as Array[StringName]]
var seedlings: Array[Dictionary] = [{}, {}]
var acting := 0
var belly: Array[StringName]:
	get:
		return bellies[acting]
	set(v):
		bellies[acting] = v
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
## Licznik rains, przy ktorym zaczyna sie Wielka Susza tego sezonu (ustawiany w _ready/reset_run).
var great_drought_at: int = 0
## Zywe grzadki rano pierwszego dnia Wielkiej Suszy (do karty roku).
var drought_beds: int = 0
var best_colony: int = 0
## Przezyte doby (nie zeruja sie po Wielkiej Suszy, w odroznieniu od rains).
var days: int = 0
## Doby od ostatniego linienia: podstawa cichej pomocy (catchup_factor). Zapisywane.
var stall_days: int = 0
## Sekundy oslabienia po glodnej nocy. Zapisywane.
var hunger_left: float = 0.0
## Mlode, ktore jeszcze nie zbieraja: [doba wyklucia, ile].
var broods: Array = []
var dried_since_molt: bool = false
## Zebrane kesy (klucz miejsca -> doba) i rozbite cysty: swiat pamieta je takze po wczytaniu.
var eaten: Dictionary = {}
var broken: Dictionary = {}
## Przebite miekkie przeszkody (osobno od cyst: rozbita cysta to czyn).
var barriers: Dictionary = {}
## Podpowiedzi juz pokazane w tym przebiegu.
var tips: Dictionary = {}
var grow_spots: Dictionary = {}
var play_time: float = 0.0
## Kepki glonow, ktorych stan rozni sie od nietknietych (klucz = pozycja), i zalazek w pyszczku.
var patches: Dictionary = {}
var seedling: Dictionary:
	get:
		return seedlings[acting]
	set(v):
		seedlings[acting] = v
## Mapa: odsloniete komorki 8 px i znaczniki gracza.
## Obca norka, w ktorej gracz nocuje: {pos, nights}. Pusta, gdy spi u siebie.
var settling: Dictionary = {}
## Komorki mapy, przez ktore niesporczak naprawde przeszedl (slad na mapie).
var walked := PackedByteArray()
var seen := PackedByteArray()
var map_marks: Array = []
## Beczulki: id -> {awake, fed, hungry}.
var tuns: Dictionary = {}
## Dziennik tempa: [stadium, sekundy gry, doby] przy kazdym linieniu.
var stage_log: Array = []
## Czyny, ktore otwieraja linienia (PLAN_MVP 3.4): nazwa -> licznik. Przezywa zapis.
## Nazwy: &"patch_regrown", &"cyst_cracked", &"source_unclogged".
var deeds: Dictionary = {}
## Zielnik: id karty -> doba znalezienia (Herbarium).
var herbarium: Dictionary = {}
## Karty, ktorych gracz jeszcze nie otworzyl w ksiedze: id -> true.
var herbarium_new: Dictionary = {}
## Poranna niespodzianka biezacej doby: {day, x, y, kind, taken} (MorningSurprise).
var surprise: Dictionary = {}
## Wszystko, co idzie do zapisu gry.
const SAVED: Array[StringName] = [&"active_shelter_pos", &"discovered_shelters", &"belly", &"pantry", &"traits", &"instar",
	&"eggs", &"colony", &"rains", &"season", &"great_drought_at", &"best_colony", &"days", &"broods",
	&"dried_since_molt", &"eaten", &"broken", &"barriers", &"tips", &"grow_spots", &"play_time", &"stage_log", &"patches", &"seedling", &"settling", &"seen", &"walked", &"map_marks", &"tuns", &"deeds", &"drought_beds",
	&"herbarium", &"herbarium_new", &"surprise", &"stall_days", &"hunger_left"]


func _ready() -> void:
	great_drought_at = next_drought_at(0)


func _process(delta: float) -> void:
	play_time += delta
	if hunger_left > 0.0:
		hunger_left = maxf(0.0, hunger_left - delta)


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
	_backfill_old_save()
	_sync_belly()
	EventBus.pantry_changed.emit(pantry.duplicate())
	EventBus.colony_changed.emit(colony, eggs)


## Stary zapis: nadmiar w spizarni i kepki zostaja (tylko nie rosna). Tu tylko to, bez czego gracz
## by utknal: cysta rozbita przed wprowadzeniem czynow i brak sztyletow po IV stadium.
func _backfill_old_save() -> void:
	if not broken.is_empty() and deed_count(&"cyst_cracked") == 0:
		mark_deed(&"cyst_cracked")
	for i in mini(instar - 1, Tuning.economy.molt_stages.size()):
		_grant(Tuning.economy.molt_stages[i])


func _grant(stage: Dictionary) -> void:
	var t: StringName = stage.get("grants", &"")
	if t != &"" and trait_level(t) == 0:
		traits[t] = 1


func mark_deed(deed: StringName) -> void:
	deeds[deed] = int(deeds.get(deed, 0)) + 1


func deed_count(deed: StringName) -> int:
	return int(deeds.get(deed, 0))


func set_active_shelter(pos: Vector2) -> void:
	active_shelter_pos = pos
	if not discovered_shelters.has(pos):
		discovered_shelters.append(pos)
	EventBus.active_shelter_changed.emit(pos)


## Pierwsze wejscie do norki: od teraz mozna w niej spac. True tylko za pierwszym razem.
func discover_shelter(pos: Vector2) -> bool:
	for s in discovered_shelters:
		if s.distance_to(pos) < 4.0:
			return false
	discovered_shelters.append(pos)
	return true


## Noc w norce `pos`. W obcej rosnie oswojenie, u siebie (albo w innej) liczy sie od nowa.
func count_settle_night(pos: Vector2) -> void:
	if pos.distance_to(active_shelter_pos) < 10.0:
		settling.clear()
	elif settle_nights_at(pos) > 0:
		settling.nights = int(settling.nights) + 1
	else:
		settling = {"pos": pos, "nights": 1}


func settle_nights_at(pos: Vector2) -> int:
	return int(settling.nights) if not settling.is_empty() and (settling.pos as Vector2).distance_to(pos) < 10.0 else 0


## Czemu nie mozna sie tu przeprowadzic: &"" (mozna), &"nights", &"food".
func move_block_reason(pos: Vector2) -> StringName:
	if settle_nights_at(pos) < Tuning.economy.settle_nights:
		return &"nights"
	return &"" if pantry_total() >= Tuning.economy.move_food else &"food"


## Przeprowadzka: prowiant znika, reszta spizarni i domownicy ida z niesporczakiem.
func move_home(pos: Vector2) -> bool:
	if move_block_reason(pos) != &"":
		return false
	take_from_pantry(Tuning.economy.move_food)
	settling.clear()
	set_active_shelter(pos)
	return true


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
	hunger_left = maxf(0.0, hunger_left - Tuning.economy.hunger_bite_relief_s)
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
	return belly.count(item_id)


## Wypadek (szok osmotyczny, porwanie przez wiatr): zostaje tylko najglebszy kes.
func drop_non_gut_items() -> void:
	if belly.size() > 1:
		var lost := belly.size() - 1
		belly = [belly[0]]
		EventBus.belly_lost.emit(lost)
	_sync_belly()


## Trawienie w norce: brzuch -> spizarnia. To, co sie nie miesci pod limitem, zostaje w brzuchu.
## Zwraca liste zdeponowanych pokarmow (do efektow).
func deposit_belly() -> Array[StringName]:
	var moved: Array[StringName] = []
	var kept: Array[StringName] = []
	for f in belly:
		var food: Dictionary = FOODS.get(f, {})
		var value := int(food.get("value", 1))
		if value > pantry_space():
			kept.append(f)
			continue
		var key: StringName = food.get("store_as", f)
		pantry[key] = int(pantry.get(key, 0)) + value
		moved.append(f)
	belly = kept
	_sync_belly()
	if not moved.is_empty():
		EventBus.pantry_changed.emit(pantry.duplicate())
		EventBus.belly_deposited.emit(moved)
	return moved


## Czy chociaz jeden kes z brzucha zmiesci sie w spizarni.
func can_deposit() -> bool:
	for f in belly:
		if int((FOODS.get(f, {}) as Dictionary).get("value", 1)) <= pantry_space():
			return true
	return false


func pantry_total() -> int:
	var t := 0
	for k in pantry:
		t += int(pantry[k])
	return t


func awake_residents() -> int:
	var n := 0
	for d in tuns.values():
		n += int(bool(d.get("awake", false)))
	return n


func difficulty() -> int:
	return clampi(Settings.difficulty, 0, 2)


func pantry_cap() -> int:
	var T: EconomyTuning = Tuning.economy
	return floori((T.pantry_cap + T.pantry_cap_per_tun * awake_residents()) * T.difficulty_pantry_cap[difficulty()])


## Stary zapis moze miec wiecej niz limit: wtedy miejsca jest zero, ale nic nie przepada.
func pantry_space() -> int:
	return maxi(0, pantry_cap() - pantry_total())


## Dorzuca do spizarni tyle, ile sie zmiesci. Zwraca ile.
func add_to_pantry(key: StringName, amount: int) -> int:
	var n := mini(amount, pantry_space())
	if n > 0:
		pantry[key] = int(pantry.get(key, 0)) + n
		EventBus.pantry_changed.emit(pantry.duplicate())
	return n


func _tint_of(content: Array[StringName]) -> Color:
	if content.is_empty():
		return Color(0.494, 0.659, 0.306, 0.0)
	var c := Color(0, 0, 0, 0)
	for f in content:
		c += food_color(f)
	c /= float(content.size())
	c.a = clampf(0.45 + 0.08 * content.size(), 0.45, 0.85)
	return c


func _sync_belly() -> void:
	EventBus.belly_synced.emit(acting, _tint_of(belly))
	if acting != 0:
		return
	inventory.clear()
	for f in belly:
		inventory[f] = int(inventory.get(f, 0)) + 1
	gut_slot = belly[belly.size() - 1] if not belly.is_empty() else &""
	gut_color = _tint_of(belly)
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
	var ease := catchup_factor()
	for f in need:
		need[f] = maxi(1, ceili(float(need[f]) * ease - 0.001))
	return need


## Cicha pomoc (balans): kto dlugo nie linial, placi mniej jedzenia za stadium (cecha i czyny bez
## zmian). 1.0 = pelna cena.
func catchup_factor() -> float:
	var T: EconomyTuning = Tuning.economy
	var over := stall_days - T.catchup_after_days
	if over <= 0 or next_stage().is_empty():
		return 1.0
	var steps := 1 + (over - 1) / maxi(1, T.catchup_every_days)
	return maxf(T.catchup_floor, 1.0 - T.catchup_step * steps)


## Koszt utrzymania (noc, susza) po cichej pomocy.
func eased(cost: int) -> int:
	return ceili(float(cost) * catchup_factor() - 0.001)


## Czyny otwierajace stadium: [{text, done}]. Teksty krotkie: ida do okna norki.
func stage_gates(stage: Dictionary) -> Array:
	var out: Array = []
	var d := int(stage.get("droughts", 0))
	if d > 0:
		var text := "Survive a Great Drought" if d == 1 else Loc.t("Survive %d Great Droughts") % d
		out.append({"text": text, "done": droughts_survived() >= d})
	var tun := int(stage.get("tun", 0))
	if tun > 0:
		out.append({"text": "Wake %s" % Tun.NAMES[tun], "done": _tun_awake(tun)})
	var deed: StringName = stage.get("deed", &"")
	if deed != &"":
		out.append({"text": DEED_TEXT.get(deed, str(deed)), "done": deed_count(deed) > 0})
	return out


## Dlaczego nie mozna teraz liniec z cecha t ("" = mozna). Krotko: miesci sie w oknie norki.
## Pierwszy brak na drodze do linienia z cecha t, wytlumaczony w dwoch liniach.
func molt_how(t: StringName) -> Array:
	var st := next_stage()
	if st.is_empty() or is_trait_maxed(t):
		return ["", ""]
	if droughts_survived() < int(st.get("droughts", 0)):
		return DROUGHT_HOW
	var tun := int(st.get("tun", 0))
	if tun > 0 and not _tun_awake(tun):
		return TUN_HOW[tun]
	var deed: StringName = st.get("deed", &"")
	if deed != &"" and deed_count(deed) == 0:
		return DEED_HOW[deed]
	var need := molt_needs(t)
	for f in need:
		var lack := int(need[f]) - int(pantry.get(f, 0))
		if lack > 0:
			return [Loc.t("Bring %d more %s home:") % [lack, Loc.t(str(FOODS[f]["name"])).to_lower()], Loc.t(str(FOOD_WHERE[f])) + "."]
	return ["", ""]


func molt_block_reason(t: StringName) -> String:
	if next_stage().is_empty():
		return "Fully grown"
	if is_trait_maxed(t):
		return "Trait maxed"
	for g in stage_gates(next_stage()):
		if not bool(g.done):
			return str(g.text)
	var missing: PackedStringArray = []
	var need := molt_needs(t)
	for f in need:
		var lack := int(need[f]) - int(pantry.get(f, 0))
		if lack > 0:
			missing.append(Loc.t("{n} {food}").format({"n": lack, "food": Loc.t(str(FOODS[f]["name"])).get_slice(" ", 0).to_lower()}))
	return "" if missing.is_empty() else Loc.t("Need ") + ", ".join(missing)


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
	var stage := next_stage()
	traits[t] = trait_level(t) + 1
	_grant(stage)
	instar += 1
	stall_days = 0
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


## Czy biezaca doba (albo nastepna po rozliczeniu) jest doba Wielkiej Suszy.
func is_great_drought_next() -> bool:
	return rains >= great_drought_at


## Ktora doba Wielkiej Suszy trwa (1..length), 0 poza nia.
func drought_day() -> int:
	return rains - great_drought_at + 1 if is_great_drought_next() else 0


func is_great_drought_over() -> bool:
	return rains >= great_drought_at + Tuning.world.great_drought_length


## Wartosc great_drought_at (liczona w rains) dla najblizszej suszy z kalendarza, gdy za soba jest
## `passed` dob. Zostaja co najmniej dwie doby: jest kiedy ostrzec.
func next_drought_at(passed: int) -> int:
	var W: WorldTuning = Tuning.world
	var start := 0
	for d in W.great_drought_days:
		if d >= passed + 3:
			start = d
			break
	if start == 0:
		start = W.great_drought_days.back()
		while start < passed + 3:
			start += W.great_drought_repeat
	return start - 1 - passed


# ---------------------------------------------------------------- noc

## Koszt nocy: najpierw gracz, potem domownicy (M7-E3). Na Spokojnym noce sa za darmo.
func pay_night() -> Dictionary:
	var free := Tuning.economy.difficulty_night_cost[difficulty()] == 0
	var want := 0 if free else night_cost()
	var paid := take_from_pantry(want)
	feed_residents(free)
	var hungry_residents := 0
	for d in tuns.values():
		hungry_residents += int(bool(d.get("awake", false)) and bool(d.get("hungry", false)))
	return {"free": free, "cost": want, "paid": paid, "hungry": paid < want,
		"residents": awake_residents(), "residents_hungry": hungry_residents}


## Koszt nocy graczy: kazdy je swoje, wiec we dwoje dwa razy tyle.
func night_cost() -> int:
	return eased(Tuning.economy.night_cost_player) * maxi(1, Coop.players().size())


## Jedna doba mija (przespana albo przezyta): koszt nocy, licznik, wyklucie, wzrost, zbiory mlodych.
## Wolane przez WeatherManager. Zwraca raport nocy.
func on_rain() -> Dictionary:
	var T: EconomyTuning = Tuning.economy
	var drought := is_great_drought_next()
	var report := pay_night()
	rains += 1
	days += 1
	stall_days += 1
	var hatched := 0
	if not drought:
		# jaja czekaja na deszcz: w Wielka Susze sie nie klują
		hatched = eggs
		colony += eggs
		if eggs > 0:
			broods.append([days, eggs])
		eggs = 0
	best_colony = maxi(best_colony, colony)
	broods = broods.filter(func(b): return days - int(b[0]) < T.juvenile_rains)
	var regrown := deed_count(&"patch_regrown")
	EventBus.grow_cycle_completed.emit()
	report["regrown"] = deed_count(&"patch_regrown") - regrown
	var gathered := gather_from_beds()
	report["hatched"] = hatched
	report["gathered"] = gathered
	EventBus.colony_changed.emit(colony, eggs)
	EventBus.rain_counted.emit(rains, hatched, gathered)
	return report


func young_count() -> int:
	var young := 0
	for b in broods:
		young += int(b[1])
	return mini(young, colony)


## Dorosle mlode (najwyzej gather_max) skubia Twoje grzadki: 1 kes co gather_every dob na osobnika.
## Zalazka nie ruszaja, a gdy spizarnia pelna, nie skubia wcale. Bez farmy nie przynosza nic.
func gather_from_beds() -> Dictionary:
	var T: EconomyTuning = Tuning.economy
	var got := 0
	if days % T.gather_every == 0:
		for i in mini(colony - young_count(), T.gather_max):
			if pantry_space() <= 0:
				break
			var best: AlgaePatch = null
			for n in get_tree().get_nodes_in_group(&"patches"):
				var p := n as AlgaePatch
				if p.planted and not p.dead and not p.is_queued_for_deletion() and p.mass > 1 \
						and (best == null or p.mass > best.mass):
					best = p
			if best == null:
				break
			best.harvest_bite()
			got += add_to_pantry(&"algae", 1)
	return {&"algae": got} if got > 0 else {}


# ---------------------------------------------------------------- grzadki

func bed_limit() -> int:
	var T: EconomyTuning = Tuning.economy
	return mini(T.bed_limit_base + T.bed_limit_per_tun * awake_residents(), T.bed_limit_max)


## Czy grzadka pod `key` miesci sie w limicie (liczy sie kolejnosc sadzenia). Nadmiarowe nie rosna.
func bed_grows(key: Vector2i) -> bool:
	var n := 0
	for k in patches:
		var d: Dictionary = patches[k]
		if bool(d.planted) and not bool(d.dead):
			if k == key:
				break
			n += 1
	return n < bed_limit()


func living_beds() -> int:
	var n := 0
	for d in patches.values():
		n += int(bool(d.planted) and not bool(d.dead) and int(d.m) > 0)
	return n


# ---------------------------------------------------------------- Wielka Susza

## Koniec Wielkiej Suszy: gracz, domownicy i mlode jedza ze spizarni (przespana czy przezyta, tak samo).
## Zwraca podsumowanie i rozpoczyna nowy sezon (trudniejszy).
func resolve_great_drought() -> Dictionary:
	var T: EconomyTuning = Tuning.economy
	var cost_player := eased(T.drought_cost_player)
	var cost_resident := eased(T.drought_cost_resident)
	var cost_young := eased(T.drought_cost_young)
	var paid := take_from_pantry(cost_player)
	var player_fed := paid >= cost_player
	var food := paid
	var residents_fed := 0
	for id in tuns:
		var d: Dictionary = tuns[id]
		if not bool(d.awake):
			continue
		var took := take_from_pantry(cost_resident)
		food += took
		var hungry := took < cost_resident
		residents_fed += int(not hungry)
		_set_hungry(id, hungry)
	var survivors := 0
	while survivors < colony and pantry_total() >= cost_young:
		food += take_from_pantry(cost_young)
		survivors += 1
	var lost := colony - survivors
	var beds := living_beds()
	var result := {
		"season": season,
		"colony_before": colony,
		"survivors": survivors,
		"lost": lost,
		"food_eaten": food,
		"instar": instar,
		"score": survivors * 10 + (instar - 1) * 5 + pantry_total(),
		"player_fed": player_fed,
		"beds_before": maxi(drought_beds, beds),
		"beds_after": beds,
		"residents_fed": residents_fed,
		"residents": awake_residents(),
	}
	result["hint"] = _drought_hint(result)
	# umieraja najpierw najmlodsze
	var drop := lost
	while drop > 0 and not broods.is_empty():
		var k := mini(drop, int(broods.back()[1]))
		broods.back()[1] = int(broods.back()[1]) - k
		drop -= k
		if int(broods.back()[1]) <= 0:
			broods.pop_back()
	colony = survivors
	season += 1
	rains = 0
	great_drought_at = next_drought_at(days)
	drought_beds = 0
	EventBus.pantry_changed.emit(pantry.duplicate())
	EventBus.colony_changed.emit(colony, eggs)
	EventBus.great_drought_resolved.emit(result)
	return result


## Jedna wskazowka: najpierw to, co stracono.
func _drought_hint(r: Dictionary) -> String:
	if int(r.beds_after) < int(r.beds_before):
		return "Sealed basins keep beds wet"
	if int(r.lost) > 0 or not bool(r.player_fed) or int(r.residents_fed) < int(r.residents):
		return "Fill the pantry before it starts"
	if int(r.beds_before) == 0:
		return "Sow beds beside deep water"
	return "Your water held. Dig deeper next"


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


## Bierze do `want` sztuk jedzenia ze spizarni: najpierw glony (pospolite), potem najwiekszy zapas,
## zeby noc i susza nie zjadaly rzadkich zarodnikow. Zwraca ile wzial.
func take_from_pantry(want: int) -> int:
	var taken := 0
	while taken < want:
		var best: Variant = &"algae" if int(pantry.get(&"algae", 0)) > 0 else null
		if best == null:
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
func feed_residents(free: bool = false) -> void:
	for id in tuns:
		if not bool(tuns[id].awake):
			continue
		var cost := eased(Tuning.world.resident_food)
		var hungry := not free and take_from_pantry(cost) < cost
		_set_hungry(id, hungry)


func _set_hungry(id: int, hungry: bool) -> void:
	var d: Dictionary = tuns[id]
	if hungry == bool(d.hungry):
		return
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
	acting = 0
	for b: Array in bellies:
		b.clear()
	pantry.clear()
	traits.clear()
	instar = 1
	eggs = 0
	colony = 0
	rains = 0
	season = 1
	great_drought_at = next_drought_at(0)
	drought_beds = 0
	current_strata = &"thicket"
	days = 0
	stall_days = 0
	hunger_left = 0.0
	broods.clear()
	dried_since_molt = false
	eaten.clear()
	broken.clear()
	barriers.clear()
	tips.clear()
	grow_spots.clear()
	patches.clear()
	for s in seedlings:
		s.clear()
	seen.clear()
	walked.clear()
	settling.clear()
	map_marks.clear()
	tuns.clear()
	deeds.clear()
	herbarium.clear()
	herbarium_new.clear()
	surprise.clear()
	discovered_shelters.clear()
	play_time = 0.0
	stage_log.clear()
	_sync_belly()
	EventBus.pantry_changed.emit({})
	EventBus.colony_changed.emit(0, 0)
	EventBus.strata_changed.emit(current_strata)
