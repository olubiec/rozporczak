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
@export var rain_volume: float = 1.0
## Deszcz pada stopniowo przez tyle sekund (WaterSim.add_rain(volume, duration_s)).
@export var rain_duration_s: float = 12.0
@export var dew_volume: float = 0.35
@export var wind_volume: float = 0.1
@export var wind_evap_mult: float = 1.5
@export var weather_weights: Dictionary = {&"rain": 40, &"dew": 40, &"wind": 20}
@export var forced_weather: Dictionary = {1: &"rain", 2: &"dew"}
@export var max_days_without_rain: int = 2

@export_group("Tuns (SPEC §10)")
@export var tun1_water_cells: float = 3.0
@export var tun1_hold_s: float = 3.0

@export_group("Map (SPEC §12)")
@export var fog_reveal_radius: float = 48.0
@export var max_markers: int = 8
@export var map_zoom_levels: int = 2
@export var map_stale_days: int = 1

@export_group("Year (SPEC §13)")
@export var year_days: int = 12
@export var great_drought_first_day: int = 10
@export var great_drought_warning_day: int = 8
@export var great_drought_evap_mult: float = 2.0
