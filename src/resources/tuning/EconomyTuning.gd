class_name EconomyTuning
extends Resource
## Economy numbers (SPEC §2, §6, §7, §9, §11). Owner: Claude.
## Every µg value is an int of tenths: 120 = 12.0 µg (SPEC 0.2.2).

@export_group("Progression (PLAN_MVP 3.4)")
## Kolejne stadia (II..VII). "food" ponad koszt cechy; czyny (nie da sie ich przespac): "deed" z
## GameState.deeds, "tun" = obudzona beczulka, "droughts" = przezyte Wielkie Susze. "eggs" jaja,
## "grants" = cecha dostawana za darmo, jesli gracz jej nie wzial (bez sztyletow nie peknie cysta,
## czyli kto nie wybral ich wczesniej, utknalby przed V na zawsze).
@export var molt_stages: Array = [
	{"food": {&"algae": 8}, "deed": &"patch_regrown", "eggs": 0},
	{"food": {&"algae": 10, &"pollen": 6}, "tun": 1, "eggs": 0},
	{"food": {&"diatom": 6, &"algae": 6}, "droughts": 1, "grants": &"stylets", "eggs": 0},
	{"food": {&"spore": 4, &"pollen": 6, &"algae": 8}, "tun": 2, "deed": &"cyst_cracked", "eggs": 1},
	{"food": {&"spore": 5, &"diatom": 8, &"algae": 10}, "droughts": 2, "tun": 3, "eggs": 2},
	{"food": {&"spore": 7, &"diatom": 10, &"pollen": 10, &"algae": 12}, "droughts": 3, "deed": &"source_unclogged", "eggs": 3},
]
## Tyle jedzenia zostaje po linieniu, zeby bylo o jedno jajo wiecej (dopiero od 2 jaj).
@export var egg_surplus: int = 8

@export_group("Catch-up (cicha pomoc dla zablokowanych)")
## Po tylu dobach bez linienia jedzenie za stadium tanieje o catchup_step, i o kolejny krok co
## catchup_every_days dob, najmniej do catchup_floor pelnej ceny. Cechy i czyny bez zmian.
@export var catchup_after_days: int = 5
@export var catchup_every_days: int = 1
@export var catchup_step: float = 0.12
@export var catchup_floor: float = 0.15

@export_group("Colony (PLAN_MVP 3.5)")
## Mlode dorasta po tylu dobach; dorosle zbieraja z posadzonych kepek 1 kes co gather_every dob.
@export var juvenile_rains: int = 3
@export var gather_every: int = 2
@export var gather_max: int = 4

@export_group("Pantry, night & drought (PLAN_MVP 3.1, 3.3, 3.6; kesy)")
@export var pantry_cap: int = 40
@export var pantry_cap_per_tun: int = 15
## Koszt nocy gracza; domownik je WorldTuning.resident_food.
@export var night_cost_player: int = 2
## Po nocy z pusta spizarnia gracz budzi sie z taka czescia wilgoci.
@export var hungry_wake_hydration: float = 0.6
## Po glodnej nocy przez tyle sekund: wolniejsze pelzanie i slaby menisk w norce; kazdy zjedzony
## kes skraca to o hunger_bite_relief_s.
@export var hunger_s: float = 90.0
@export var hunger_speed_mult: float = 0.8
@export var hunger_regen_mult: float = 0.2
@export var hunger_bite_relief_s: float = 30.0
## px: tak blisko norki albo zajetej niszy mozna spac.
@export var sleep_radius: float = 32.0
## Nowy dom trzeba oswoic: tyle nocy pod rzad w tej samej obcej norce, potem przeprowadzka za
## tyle jedzenia ze spizarni (prowiant na droge). Obca norka od razu daje schronienie i sen.
@export var settle_nights: int = 2
@export var move_food: int = 6
## s: tyle czeka pytanie o przeprowadzke na drugie nacisniecie.
@export var move_confirm_s: float = 4.0
@export var drought_cost_player: int = 6
@export var drought_cost_resident: int = 4
@export var drought_cost_young: int = 2

@export_group("Difficulty (PLAN_MVP 3.9): Spokojny, Zwykly, Surowy")
@export var difficulty_drying: Array[float] = [0.7, 1.0, 1.3]
@export var difficulty_night_cost: Array[int] = [0, 1, 1]
@export var difficulty_pantry_cap: Array[float] = [1.0, 1.0, 0.75]

@export_group("Brush cost")
@export var dig_cost_t: int = 2
## Udzwig w jednostkach masy (1 = jedna probka terenu, ok. 8x8 px). Beczulka 1 podnosi do _tun1.
@export var carry_mass: float = 24.0
@export var carry_mass_tun1: float = 36.0

@export_group("Algae patches (bites; _archiwum/plany/KONCEPT_WDROZENIE.md)")
## Kesy w dzikiej kepce razem z zalazkiem.
@export var patch_wild_bites_min: int = 2
@export var patch_wild_bites_max: int = 3
@export var patch_planted_cap: int = 3
@export var patch_planted_cap_max: int = 4
## Tyle wilgotnych dob z rzedu daje pojemnosc patch_planted_cap_max.
@export var patch_cap_streak: int = 3
## Kesy, o ktore posadzona wilgotna kepka rosnie na dobe.
@export var patch_growth_per_day: int = 1
## Ile grzadek rosnie: baza + premia za kazda obudzona beczulke, najwyzej bed_limit_max.
@export var bed_limit_base: int = 6
@export var bed_limit_per_tun: int = 2
@export var bed_limit_max: int = 12
## Straznik kepek: gdy po deszczu w swiecie zyje mniej kepek niz tyle, jedna wyrasta daleko od domu.
@export var patch_guard_min: int = 3
@export var patch_guard_home_distance: float = 200.0
@export var patch_guard_search_distance: float = 600.0
## s: przytrzymanie, ktore zjada zalazek.
@export var seed_eat_time: float = 0.9
## px: menisk przy aktywnej norce nawilza kepki w tym promieniu.
@export var home_moist_radius: float = 18.0

@export_group("Algae (SPEC §6)")
@export var wild_mass_min_t: int = 60
@export var wild_mass_max_t: int = 140
@export var wild_regrow_days: int = 3
@export var planted_start_t: int = 10
@export var planted_cap_start_t: int = 80
@export var planted_cap_step_t: int = 10
@export var planted_cap_max_t: int = 120
@export var planted_dry_nights_to_die: int = 2
@export var dead_trace_days: int = 1
@export var bite_t: int = 10
@export var bite_time: float = 0.5
@export var nibble_reach: float = 12.0
@export var seedling_ratio: float = 0.2
@export var seedling_min_t: int = 10
@export var plant_min_distance: float = 16.0
@export var plant_max_water_cells: int = 1
@export var max_planted: int = 12
@export var dropped_seedling_days: int = 1

@export_group("Belly & pantry (SPEC §7)")
@export var belly_cap_t: int = 120
@export var pantry_cap_t: int = 400
@export var belly_keep_on_deposit_t: int = 40
@export var night_cost_player_t: int = 30
@export var night_cost_resident_t: int = 20
@export var hungry_day_shorten_s: float = 30.0

@export_group("Sleep (SPEC §9)")
@export var kryptobiosis_late_wake_s: float = 60.0

@export_group("Tuns (SPEC §10)")
@export var tun2_deposit_t: int = 200
