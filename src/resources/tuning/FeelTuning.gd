class_name FeelTuning
extends Resource
## Feel numbers (SPEC §1–5). Owner: Claude. Edit data/tuning/feel.tres, not defaults here.

@export_group("Movement (SPEC §1)")
@export var crawl_speed: float = 22.0
@export var crawl_accel: float = 180.0
@export var crawl_friction: float = 210.0
@export var climb_speed: float = 18.0
@export var climb_max_free_angle_deg: float = 62.0
## Jak wysoko nad cialem niesporczak siega do sciany, ktorej jeszcze nie dotyka (px).
@export var climb_reach: float = 20.0
## Jak daleko w bok siega przy tym do sciany (px).
@export var climb_reach_side: float = 17.0
## Podciaganie do dosiegnietego chwytu (mnoznik predkosci wspinaczki).
@export var reach_speed_mult: float = 1.5
## Po tylu sekundach bez chwytu odpuszcza, a po porazce tyle nie probuje znowu.
@export var reach_give_up: float = 0.9
@export var reach_retry_delay: float = 0.7
## px: szczelina wezsza od tego nie klinuje, tylko daje chwyt po obu stronach.
@export var crevice_width: float = 18.0
## s: tyle bez spadania w powietrzu znaczy, ze cialo sie zaklinowalo.
@export var wedge_time: float = 0.1
## Wspinanie bez postepu (mniej niz dist px w czasie time): stoi, az gracz zmieni kierunek.
@export var cling_rest_time: float = 1.0
@export var cling_rest_dist: float = 4.0
## Pod sufitem niesporczak idzie wolniej (mnoznik predkosci wspinaczki).
@export var ceiling_speed_mult: float = 0.8
## Chwyt pazurami przechodzi w zwykly chod, gdy podloze jest prawie poziome (-normal.y wieksze niz to).
@export var cling_exit_ny: float = 0.8
@export var swim_speed: float = 18.0
@export var swim_open_speed: float = 12.0
## Plywanie zaczyna sie, gdy woda siega tyle px nad stopy (plytka woda = brodzenie).
@export var swim_min_depth: float = 6.0
@export var gravity: float = 200.0
@export var max_fall_speed: float = 130.0
@export var tamped_path_mult: float = 1.5
@export var tamped_path_visits: int = 3
## Spowolnienie przy pelnym udzwigu (liniowo od masy niesionej).
@export var carry_speed_penalty: float = 0.16
@export var land_thud_speed: float = 120.0
@export var land_lock_time: float = 0.15
## Dopiero od tej predkosci ladowania cialo sie splaszcza (male progi nie wygladaja jak skoki).
@export var land_squash_speed: float = 80.0
@export var hitbox_height: float = 10.0
@export var squeeze_height: float = 6.0
@export var squeeze_speed_mult: float = 0.5
@export var unbury_radius: float = 24.0
@export var surface_tension_delay: float = 0.28
@export var water_exit_speed_mult: float = 0.3
@export var current_max_ratio: float = 0.55

@export_group("Menu")
## Galka w menu: od tego wychylenia jest krok, ponizej release mozna zrobic nastepny.
@export var menu_stick_press: float = 0.6
@export var menu_stick_release: float = 0.35
## s: trzymana galka powtarza krok po delay, potem co rate.
@export var menu_repeat_delay: float = 0.45
@export var menu_repeat_rate: float = 0.18

@export_group("Brush (SPEC §2–3)")
## Zasieg kursora myszy od srodka ciala.
@export var brush_reach: float = 36.0
## Pad: plynny analogowy zasieg prawej galki (taki sam jak mysz).
@export var brush_reach_pad: float = 36.0
@export var brush_min_reach: float = 12.0
@export var brush_radius: float = 4.5
@export var stroke_time: float = 0.12
@export var dig_stroke_time: float = 0.32
@export var pile_stroke_time: float = 0.24
@export var max_strokes_per_sec: float = 8.0
@export var pad_aim_deadzone: float = 0.25
@export var pad_aim_smooth: float = 9.0
@export var pad_aim_curve: float = 1.6
@export var lump_volume_ratio: float = 0.5
@export var dig_move_mult: float = 0.3333
## Filc stawia opor: kopanie filcu jest tyle razy wolniejsze.
@export var felt_dig_slowdown: float = 3.0
@export var self_pile_margin: float = 0.5
@export var displace_water_radius: float = 32.0

@export_group("Water (SPEC §4–5)")
## Nawodnienie z deszczu na sekunde: pod golym niebem i pod oslona (woda daje 25/s).
@export var rain_hydration_open: float = 14.0
@export var rain_hydration_covered: float = 6.0
@export var water_cell: int = 8
@export var water_hz: float = 20.0
@export var water_side_flow_max: float = 0.25
@export var water_min_flow: float = 0.02
## Naczynia polaczone: co tyle krokow zbiornik przechodzi o `rate` w strone rownego poziomu.
@export var water_level_every: int = 5
@export var water_level_rate: float = 0.45
## Lustra rozniace sie o mniej (w komorkach) i woda plynaca szybciej niz max_flow zostaja w spokoju.
@export var water_level_tolerance: float = 0.12
@export var water_level_max_flow: float = 0.03
@export var seep_per_min_per_edge: float = 0.02
@export var evaporation_per_min: float = 0.05
@export var cover_cells_no_evap: int = 3
@export var breach_volume: float = 0.5
@export var breach_max_delay: float = 1.0
@export var settle_steps_per_chunk: int = 200
@export var settle_budget_ms: float = 1500.0
@export var settle_tolerance: float = 0.02
@export var conservation_tolerance: float = 0.005
@export var moist_radius_cells: int = 2
@export var moist_min_volume: float = 0.3
@export var moist_decay_days: int = 1

@export_group("Molt (docs/MOLT_ANIMATION.md)")
@export var molt_hush_s: float = 0.6
@export var molt_stiffen_s: float = 0.8
@export var molt_crack_s: float = 0.3
@export var molt_emerge_s: float = 1.4
@export var molt_settle_s: float = 0.5
@export var molt_shake_s: float = 0.4
@export var molt_skip_hold_s: float = 0.35
## px: tyle nowe cialo wysuwa sie ze starej skory.
@export var molt_crawl_px: float = 12.0
@export var molt_zoom: float = 1.3
