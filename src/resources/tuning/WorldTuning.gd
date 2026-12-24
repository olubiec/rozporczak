class_name WorldTuning
extends Resource
## World numbers (SPEC §8, §10, §12, §13). Owner: Anti-Gravity.
## New system numbers go here, never hardcoded.

@export_group("World")
@export var world_min_x: float = -1536.0
@export var world_max_x: float = 1536.0

@export_group("Day (SPEC §8)")
@export var phase_morning_s: float = 20.0
@export var phase_day_s: float = 190.0
@export var phase_drying_s: float = 60.0
@export var phase_drought_s: float = 30.0
@export var great_drought_s: float = 50.0
## Ile razy szybciej wysycha niesporczak w fazie Wysychania, w Suszy i w Wielkiej Suszy.
@export var drying_drain_mult: float = 1.4
@export var drought_drain_mult: float = 4.0
@export var great_drought_drain_mult: float = 6.0
@export var rain_volume: float = 1.0
## Deszcz pada stopniowo przez tyle sekund (WaterSim.add_rain(volume, duration_s)).
@export var rain_duration_s: float = 12.0
@export var dew_volume: float = 0.35
@export var wind_volume: float = 0.1
@export var wind_evap_mult: float = 1.5
## Woda z pogody dnia na kazda kolumne z otwartym niebem (rain_volume to ulewa debugowa).
@export var day_rain_volume: float = 0.45
## Parowanie w Wysychaniu i Suszy (mnoznik feel.evaporation_per_min): odkryte kaluze schna, przykryte nie.
@export var day_evap_mult: float = 4.0
@export var weather_weights: Dictionary = {&"rain": 40, &"dew": 40, &"wind": 20}
@export var forced_weather: Dictionary = {1: &"rain", 2: &"dew"}
@export var max_days_without_rain: int = 2

@export_group("Climate look")
## Ile sekund trwa pelne wyschniecie i pelne nasiakniecie mchu (wyglad, nie mechanika).
@export var dry_out_s: float = 40.0
@export var soak_s: float = 14.0

@export_group("Springs (SPEC §4)")
## Szansa na kamien rosy (zrodlo) w chunku i najplytsza glebokosc (y swiata).
@export var spring_chance: float = 0.45
@export var spring_min_y: float = 400.0
## Wydajnosc zrodla w komorkach wody na minute i cisnienie (ile komorek ponad wylot podnosi wode).
@export var spring_rate: float = 95.0
@export var spring_head: int = 14
## Winda: predkosc unoszenia w zalanym szybie nad zrodlem (px/s).
@export var spring_lift_speed: float = 26.0
## Zrodla na powierzchni (woda splywa w dol, a po zabudowaniu tworzy winde).
@export var surface_spring_chance: float = 0.35
@export var surface_spring_rate: float = 60.0
@export var surface_spring_head: int = 10

@export_group("Tuns (SPEC §10)")
@export var tun1_water_cells: float = 3.0
@export var tun1_hold_s: float = 3.0
## Beczulka 2: tyle jedzenia ze spizarni (mozna na raty). Beczulka 3: zywa wilgotna kepka w tym promieniu (px).
@export var tun2_food: int = 20
@export var tun3_reach: float = 48.0
## Gdzie lezy kazda beczulka wzgledem startu (px); gra szuka najblizszej suchej komory.
@export var tun_offsets: Array[Vector2] = [Vector2(190, 40), Vector2(-420, 230), Vector2(760, 330)]
@export var resident_food: int = 1

@export_group("Map (SPEC §12)")
@export var fog_reveal_radius: float = 48.0
@export var max_markers: int = 8
@export var map_zoom_levels: int = 2
@export var map_stale_days: int = 1

@export_group("Year (SPEC §13)")
@export var year_days: int = 12
@export var great_drought_first_day: int = 10
@export var great_drought_warning_day: int = 8
## Wielka Susza (PLAN_MVP 3.6): numery dob (liczone od 1), w ktorych sie zaczyna; po ostatniej co
## great_drought_repeat dob. Trwa great_drought_length dob bez deszczu; parowanie rosnie z sezonem.
@export var great_drought_days: Array[int] = [8, 18, 30]
@export var great_drought_repeat: int = 12
@export var great_drought_length: int = 3
@export var great_drought_evap: Array[float] = [2.0, 2.5, 3.0]
