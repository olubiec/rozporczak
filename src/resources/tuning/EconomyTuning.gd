class_name EconomyTuning
extends Resource
## Economy numbers (SPEC §2, §6, §7, §9, §11). Owner: Claude.
## Every µg value is an int of tenths: 120 = 12.0 µg (SPEC 0.2.2).

@export_group("Progression (docs/PROGRESSION.md)")
## Kolejne stadia (II..VII): jedzenie ponad koszt cechy, najmniej przezytych dob i Wielkich Susz, jaja.
@export var molt_stages: Array = [
	{"food": {&"algae": 8}, "rains": 1, "droughts": 0, "eggs": 0},
	{"food": {&"algae": 10, &"pollen": 6}, "rains": 3, "droughts": 0, "eggs": 0},
	{"food": {&"diatom": 8}, "rains": 5, "droughts": 0, "eggs": 0},
	{"food": {&"spore": 4}, "rains": 8, "droughts": 1, "eggs": 1},
	{"food": {&"spore": 4, &"diatom": 6}, "rains": 16, "droughts": 2, "eggs": 2},
	{"food": {&"spore": 6, &"diatom": 8, &"pollen": 8}, "rains": 28, "droughts": 3, "eggs": 3},
]
## Tyle jedzenia zostaje po linieniu, zeby bylo o jedno jajo wiecej (dopiero od 2 jaj).
@export var egg_surplus: int = 8
## Mlode zbiera dopiero po tylu dobach, potem 1 kes co gather_every dob.
@export var juvenile_rains: int = 2
@export var gather_every: int = 2

@export_group("Brush cost")
@export var dig_cost_t: int = 2
## Udzwig w jednostkach masy (1 = jedna probka terenu, ok. 8x8 px). Beczulka 1 podnosi do _tun1.
@export var carry_mass: float = 24.0
@export var carry_mass_tun1: float = 36.0

@export_group("Algae patches (bites; docs/KONCEPT_WDROZENIE.md)")
## Kesy w dzikiej kepce razem z zalazkiem.
@export var patch_wild_bites_min: int = 2
@export var patch_wild_bites_max: int = 3
@export var patch_planted_cap: int = 4
@export var patch_planted_cap_max: int = 6
## s: przytrzymanie, ktore zjada zalazek.
@export var seed_eat_time: float = 0.9
## px: menisk przy aktywnej norce nawilza kepki w tym promieniu.
@export var home_moist_radius: float = 44.0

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
@export var max_planted: int = 24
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
