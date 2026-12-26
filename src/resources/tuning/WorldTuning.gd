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
## Rysunek deszczu: krople na sekunde na szerokosc 320 px, predkosc (px/s) i czas rozprysku.
@export var rain_drops_per_s: float = 150.0
@export var rain_drop_speed: Vector2 = Vector2(170, 215)
@export var rain_splash_s: float = 0.16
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
## px: z tak bliska komora spiacej beczulki podpowiada, jak do niej wejsc.
@export var tun_hint_radius: float = 60.0
@export var tun1_water_cells: float = 3.0
@export var tun1_hold_s: float = 3.0
## Beczulka 2: tyle jedzenia ze spizarni (mozna na raty). Beczulka 3: zywa wilgotna kepka w tym promieniu (px).
@export var tun2_food: int = 20
@export var tun3_reach: float = 48.0
## Gdzie lezy komora kazdej beczulki wzgledem startu (liczy sie x; glebokosc ustala stempel).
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

@export_group("Stamps (SPEC §10, W7)")
## Polowa wnetrza komory (px) i grubosc skorupy (wielokrotnosci 8).
@export var chamber_half: Vector2 = Vector2(24, 16)
@export var chamber3_half: Vector2 = Vector2(32, 16)
@export var chamber_shell_px: float = 16.0
## Ksztalt komory: promien kopuly, promien przy podlodze i najwyzsze guzy na skorupie (px).
@export var chamber_dome_px: float = 22.0
@export var chamber_foot_px: float = 8.0
@export var chamber_lump_px: float = 10.0
## W tej otulinie wokol stempli ziarna sieci sa zwyklym torfem.
@export var stamp_halo_px: float = 32.0
## Ile px mchu nad skorupa komory 1; glebokosc komory 2 pod powierzchnia i jej widelki; y komory 3.
@export var chamber1_cover_px: float = 8.0
@export var chamber2_depth_px: float = 140.0
@export var chamber2_y_min: float = 420.0
@export var chamber2_y_max: float = 560.0
@export var chamber3_y: float = 624.0
## Zrodlo: odstep rury od srodka komory 3, dlugosc prawej rynny, wydajnosc (komorki/min) i cisnienie.
@export var source_offset_px: float = 80.0
@export var source_gutter_right_px: float = 64.0
@export var source_rate: float = 240.0
@export var source_head: int = 7
## Poswiata komor i Zrodla: srednica (px) i sila.
@export var chamber_glow_px: float = 130.0
@export var chamber_glow_alpha: float = 0.34

@export_group("Great Drought look (etap 3)")
## Dzien przed susza i w jej trakcie: dolna granica suchosci, sila pekniec gruntu i mgielki na niebie.
@export var omen_dryness: float = 0.45
@export var omen_crack: float = 0.4
@export var omen_haze: float = 0.22
@export var drought_dryness: float = 0.85
@export var drought_crack: float = 1.0
@export var drought_haze: float = 0.34
## To samo za dnia: jasno i zloto, zeby poranek w suszy byl porankiem.
@export var drought_day_dryness: float = 0.5
@export var drought_day_haze: float = 0.3
@export var drought_day_light: float = 1.45
## s: finalowa ulewa i zielenienie swiata po Wielkiej Suszy.
@export var finale_s: float = 14.0

@export_group("Night & hatching (etap 4)")
## Ulamek czasu snu, od ktorego zaczyna sie: kazdy z 3 obrazkow i poranek.
@export var night_beats: Array[float] = [0.18, 0.42, 0.66, 0.86]
## px: jak mocno drga jajo dzien przed wykluciem.
@export var egg_tremble_px: float = 1.0
## Swiezo wyklute mlode idzie za graczem tyle sekund, z ta predkoscia, najdalej tyle px od norki.
@export var hatch_follow_s: float = 8.0
@export var hatch_follow_speed: float = 18.0
@export var hatch_follow_range: float = 70.0
## HUD: tak dlugo widac ikone odmowy.
@export var refusal_icon_s: float = 1.6

@export_group("Objects")
## Przy norce nie da sie lepic (prostokat wokol norki, px).
@export var burrow_nopile_size: Vector2 = Vector2(32, 24)
## Przyspieszenie opadania przedmiotow, spod ktorych wykopano ziemie (px/s^2).
@export var object_fall_gravity: float = 280.0
@export var shell_hint_cooldown_s: float = 2.5

@export_group("Starter bed")
## Przesuniecia w poziomie od norki (px) probowane po kolei, az trafi sie podloga.
@export var starter_bed_offsets: Array[float] = [14.0, -14.0, 22.0, -22.0, 30.0, -30.0, 40.0, -40.0, 52.0, -52.0]
## Najwieksza roznica wysokosci (px) miedzy grzadka a norka.
@export var starter_bed_max_step: float = 24.0

@export_group("Frame watch")
## Srednia liczy sie w oknach po tyle sekund; tyle zlych okien pod rzad (ponizej frame_min_fps) wylacza
## kolejna ozdobe. Pierwsze sekundy po wejsciu do swiata (budowa terenu) sie nie licza.
@export var frame_watch_window_s: float = 1.0
@export var frame_watch_windows: int = 5
@export var frame_watch_warmup_s: float = 8.0
@export var frame_min_fps: float = 48.0
## Klatka dluzsza niz tyle ms liczy sie w dzienniku jako zaciecie.
@export var frame_slow_ms: float = 33.0
@export var frame_log_every_s: float = 120.0

@export_group("Home spot")
## Norka omija niecki: ile punktow karnych za kazdy px wody, ktora by tam stanela, najwiecej px i zasieg szukania brzegu.
@export var home_basin_weight: float = 8.0
@export var home_basin_cap_px: float = 40.0
@export var home_basin_scan_px: float = 260.0
## px: dopiero tyle nizszy teren obok liczy sie jako odplyw.
@export var home_drain_drop_px: float = 22.0
## Podloga przy wejsciu: tyle krokow po 8 px w kazda strone, kara za kazdy brakujacy.
@export var home_footing_steps: int = 5
@export var home_footing_weight: float = 25.0
