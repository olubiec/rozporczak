extends Node
## Symulator ekonomii bez grafiki (C-10).
## Uruchom: godot --headless --path . res://tools/sim/EconomySim.tscn
##
## Co jest prawdziwe: reguly gry. Symulator wola GameState (jedzenie, spizarnia z limitem, noc,
## linienie, jaja, mlode, Wielka Susza) i prawdziwe AlgaePatch (wzrost, usychanie, limit grzadek),
## a liczby biora sie z Tuning.
## Co jest ZALOZENIEM (nie pomiarem): wszystko w PROFILES i WILD_*: ile kursow na dobe robi gracz,
## kiedy odkrywa beczulki, cyste i Zrodlo, ile grzadek ma mokrych, ile przezywa Wielka Susze,
## ile dzikiego jedzenia da sie dosiegnac. Nie ma terenu, drogi, wody ani smierci z wyschniecia.
## Minuty sa wiec rzedem wielkosci do strojenia, a nie obietnica. Zweryfikuje je dopiero test gracza.

const PROFILES := {
	# day_s: dlugosc doby (spi od razu o zmierzchu / pozniej / wcale); trips: kursy z pelnym brzuchem
	# na dobe; fill: jak pelny; wild: ulamek dzikich zasobow w zasiegu; moist: szansa, ze grzadka
	# jest przy wodzie; plant_every: co ile dob nowa grzadka; bed_save: szansa, ze grzadka ma wode
	# przez Wielka Susze; tun1..source: doba, od ktorej gracz umie to zrobic; tun2: od ktorej karmi.
	&"new": {"day_s": 300.0, "trips": 2.5, "fill": 0.8, "wild": 0.5, "moist": 0.7, "plant_from": 3,
		"plant_every": 3, "bed_save": 0.25, "tun1": 8, "tun2": 14, "cyst": 24, "tun3": 30, "source": 42},
	&"average": {"day_s": 250.0, "trips": 3.0, "fill": 0.9, "wild": 0.7, "moist": 0.9, "plant_from": 2,
		"plant_every": 2, "bed_save": 0.6, "tun1": 4, "tun2": 8, "cyst": 13, "tun3": 19, "source": 26},
	&"optimizer": {"day_s": 213.5, "trips": 3.5, "fill": 1.0, "wild": 0.9, "moist": 1.0, "plant_from": 1,
		"plant_every": 1, "bed_save": 1.0, "tun1": 2, "tun2": 4, "cyst": 8, "tun3": 12, "source": 16},
}
## Dzikie zasoby calej kepki mchu (PLAN_MVP 2: zmierzone na 3 seedach).
const WILD_STOCK := {&"algae": 75, &"pollen": 21, &"diatom": 21, &"spore": 9}
## Jednorazowe zarodniki z rozbitych cyst.
const CYST_SPORES := 8
## Ile miejsca w kursie kosztuje kes (rzadsze leza dalej).
const TRIP_COST := {&"algae": 1.0, &"pollen": 1.15, &"diatom": 1.3, &"spore": 1.7}
## Tyle glonow ponad koszt linienia gracz trzyma na noce.
const NIGHT_RESERVE := 8
## Kes z wlasnej grzadki przy domu to ulamek kursu (PLAN_MVP 3.8: farma i wyprawa licza sie osobno).
const BED_COST := 0.25
const MAX_DAYS := 500


class SimBed extends AlgaePatch:
	var wet := true

	func is_moist() -> bool:
		return wet


var _rng := RandomNumberGenerator.new()
var _beds: Array[SimBed] = []
var _wild: Dictionary = {}
var _regrow: Array = []  # [doba powrotu, jedzenie]
var _bed_serial := 0
var _bed_save := 0.5


func _ready() -> void:
	if get_tree().current_scene != self:
		return
	print("profil      | minuta stadium II III IV V VI VII | najnizsza spizarnia | noce glodne | doby")
	for name: StringName in PROFILES:
		var r := run(name)
		var cells: PackedStringArray = []
		for i in range(2, 8):
			cells.append(str(roundi(r.stages[i])) if r.stages.has(i) else "-")
		print("%-11s | %s | %d (dzien %d) | %d | %d" % [name, " ".join(cells), r.lowest, r.lowest_day, r.hungry_nights, r.days])
		print("            droughts: %s" % str(r.droughts))
	get_tree().quit()


## Jedna gra od zera. Zwraca {stages: stadium -> minuta, lowest, lowest_day, hungry_nights, days, droughts, eggs_minute}.
func run(profile: StringName, seed_value: int = 1) -> Dictionary:
	var P: Dictionary = PROFILES[profile]
	var difficulty := Settings.difficulty
	Settings.difficulty = 1
	_clear()
	GameState.reset_run()
	GameState.set_active_shelter(Vector2(-99999, 0))
	_rng.seed = seed_value
	_bed_save = float(P.bed_save)
	_wild = WILD_STOCK.duplicate()
	for f in _wild:
		_wild[f] = roundi(_wild[f] * float(P.wild))
	var out := {"stages": {}, "lowest": 999, "lowest_day": 0, "hungry_nights": 0, "days": 0, "droughts": [], "young_minute": -1.0}
	var seconds := 0.0
	var day := 0
	while day < MAX_DAYS and GameState.instar < 7:
		day += 1
		seconds += float(P.day_s)
		day_step(P, day)
		var night := end_day()
		if night.has("drought"):
			var d: Dictionary = night.drought
			out.droughts.append("y%d beds %d/%d young %d/%d" % [d.season, d.beds_after, d.beds_before, d.survivors, d.colony_before])
		# pierwsza doba to start z pustymi rekami: minimum liczymy od trzeciej
		if day >= 3 and GameState.pantry_total() < int(out.lowest):
			out.lowest = GameState.pantry_total()
			out.lowest_day = day
		out.hungry_nights += int(bool(night.hungry))
		var before := GameState.instar
		_try_molt()
		if GameState.instar > before:
			out.stages[GameState.instar] = seconds / 60.0
		if GameState.colony > 0 and float(out.young_minute) < 0.0:
			out.young_minute = seconds / 60.0
		out.days = day
	_clear()
	GameState.reset_run()
	Settings.difficulty = difficulty
	return out


func _clear() -> void:
	for b in _beds:
		b.free()
	_beds.clear()
	_regrow.clear()
	_bed_serial = 0


func add_bed(wet: bool, sown: bool = true) -> SimBed:
	var bed := SimBed.new()
	bed.planted = true
	bed.wet = wet
	bed.mass = 1
	bed.cap = Tuning.economy.patch_planted_cap
	_bed_serial += 1
	bed.position = Vector2(_bed_serial * 20, 0)
	add_child(bed)
	bed.sown = sown
	bed._touch()
	_beds.append(bed)
	return bed


## Dzien gracza: odkrycia, sadzenie, kursy po jedzenie.
func day_step(P: Dictionary, day: int) -> void:
	for id in [1, 3]:
		if day >= int(P["tun%d" % id]) and not _awake(id):
			GameState.tuns[id] = {"awake": true, "fed": 0, "hungry": false}
	if day >= int(P.tun2) and GameState.instar >= 4 and not _awake(2):  # karmi, gdy to nastepny cel
		_feed_tun2()
	if day >= int(P.cyst) and GameState.trait_level(&"stylets") > 0 and GameState.deed_count(&"cyst_cracked") == 0:
		GameState.mark_deed(&"cyst_cracked")
		_regrow.append([day, &"spore", CYST_SPORES])
	if day >= int(P.source) and _awake(3):
		GameState.mark_deed(&"source_unclogged")

	# zalazek pochodzi z kepki, wiec sadzenie nie kosztuje spizarni
	_beds = _beds.filter(func(b: SimBed) -> bool:
		if b.is_queued_for_deletion():
			remove_child(b)
			return false
		return true)
	if day >= int(P.plant_from) and (day - int(P.plant_from)) % int(P.plant_every) == 0 \
			and _beds.size() < GameState.bed_limit():
		add_bed(_rng.randf() < float(P.moist))

	for r in _regrow.duplicate():
		if int(r[0]) <= day:
			_wild[r[1]] += int(r[2]) if r.size() > 2 else 1
			_regrow.erase(r)

	var trips := float(P.trips) * (0.5 if GameState.is_great_drought_next() else 1.0)
	var budget := trips * GameState.belly_capacity() * float(P.fill)
	# najpierw obchod wlasnych grzadek: glonow tyle, ile trzeba na linienie i kilka nocy
	var want := int(GameState.molt_needs(_cheapest_trait()).get(&"algae", 0)) + NIGHT_RESERVE if not GameState.next_stage().is_empty() else 0
	while budget >= BED_COST and int(GameState.pantry.get(&"algae", 0)) < want and GameState.pantry_space() > 0 and _take_from_bed():
		budget -= BED_COST
		GameState.eat(&"algae")
		GameState.deposit_belly()
	while budget >= 1.0:
		var food := _pick_food()
		if food == &"":
			break
		if GameState.is_belly_full():
			GameState.deposit_belly()
			if GameState.is_belly_full():
				break
		if food == &"algae" and _take_from_bed():
			budget -= BED_COST
		elif int(_wild[food]) > 0:
			budget -= float(TRIP_COST[food])
			_wild[food] -= 1
			_regrow.append([day + Tuning.economy.wild_regrow_days, food])
		else:
			break
		GameState.eat(food)
	GameState.deposit_belly()


## Noc i ewentualny koniec Wielkiej Suszy, tak jak w WeatherManager._complete_rain.
func end_day() -> Dictionary:
	var report := GameState.on_rain()
	if GameState.is_great_drought_over():
		var result := GameState.resolve_great_drought()
		report["drought"] = result
		report["hungry"] = bool(report.hungry) or not bool(result.player_fed)
		for b in _beds:
			b.wet = true
	elif GameState.drought_day() == 1:
		# pierwsza doba suszy: tylko czesc grzadek ma wode, ktora ja przetrzyma
		GameState.drought_beds = GameState.living_beds()
		for b in _beds:
			b.wet = _rng.randf() < _bed_save
	return report


func _awake(id: int) -> bool:
	return bool((GameState.tuns.get(id, {}) as Dictionary).get("awake", false))


func _feed_tun2() -> void:
	var d: Dictionary = GameState.tuns.get(2, {"awake": false, "fed": 0, "hungry": false})
	# karmi z nadwyzki, zostawiajac jedzenie na noce
	var spare := GameState.pantry_total() - 8
	if spare > 0:
		d.fed = int(d.fed) + GameState.take_from_pantry(mini(spare, Tuning.world.tun2_food - int(d.fed)))
	d.awake = int(d.fed) >= Tuning.world.tun2_food
	GameState.tuns[2] = d


## Czego jeszcze brakuje do nastepnego linienia (z najtansza cecha); potem glony na noce i susze.
func _pick_food() -> StringName:
	if GameState.pantry_space() <= GameState.belly.size():
		return &""
	var carried := {}
	for f in GameState.belly:
		var key: StringName = GameState.FOODS[f]["store_as"]
		carried[key] = int(carried.get(key, 0)) + 1
	var need := GameState.molt_needs(_cheapest_trait()) if not GameState.next_stage().is_empty() else {}
	var best: StringName = &""
	var best_lack := 0
	for f: StringName in need:
		var lack := int(need[f]) - int(GameState.pantry.get(f, 0)) - int(carried.get(f, 0))
		if lack > best_lack and (int(_wild[f]) > 0 or (f == &"algae" and _bed_with_food() != null)):
			best = f
			best_lack = lack
	if best != &"":
		return best
	if int(carried.get(&"algae", 0)) + GameState.pantry_total() < GameState.pantry_cap() \
			and (int(_wild[&"algae"]) > 0 or _bed_with_food() != null):
		return &"algae"
	return &""


func _bed_with_food() -> SimBed:
	for b in _beds:
		if not b.dead and not b.is_queued_for_deletion() and b.mass > 1:
			return b
	return null


func _take_from_bed() -> bool:
	var b := _bed_with_food()
	if b == null:
		return false
	b.harvest_bite()
	return true


func _cheapest_trait() -> StringName:
	var best: StringName = &"belly"
	var cost := 999
	for t in GameState.TRAIT_ORDER:
		if not GameState.is_trait_maxed(t) and GameState.molt_cost(t) < cost:
			best = t
			cost = GameState.molt_cost(t)
	return best


func _try_molt() -> void:
	var best: StringName = &""
	for t in GameState.TRAIT_ORDER:
		if GameState.can_molt(t) and (best == &"" or GameState.molt_cost(t) < GameState.molt_cost(best)):
			best = t
	if best != &"":
		GameState.molt(best)
