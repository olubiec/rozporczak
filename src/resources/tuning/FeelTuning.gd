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
@export var climb_reach: float = 21.0
## Jak daleko w bok siega przy tym do sciany (px).
@export var climb_reach_side: float = 16.0
## Ze sciany na przeciwlegla (px): trzymasz kierunek od sciany, a niesporczak przeciaga cialo na druga strone.
@export var bridge_reach: float = 24.0
@export var bridge_hold_s: float = 0.1
## 1/s: obrot ciala przy siegnieciu z nawisu (glowa w dol); zwykly obrot to 9.
@export var bridge_turn_rate: float = 26.0
## 1/s: jak szybko rysunek ciala uklada sie w linie siegniecia (zwykle 12).
@export var reach_pose_rate: float = 24.0
@export_group("Turn (C-16)")
## s: obrot jednego odcinka ciala z miejsca i z rozpedu; pelna predkosc rozpedu w px/s.
@export var turn_time: float = 0.24
@export var turn_time_run: float = 0.32
@export var turn_run_speed: float = 30.0
## Spadek z sufitu: od jakiego przechylu (rad) robi przewrot na nogi i ile s on trwa (krotszy przy niskim suficie).
@export var flip_from: float = 1.9
@export var flip_time_min: float = 0.16
@export var flip_time_max: float = 0.34
## O ile czesci obrotu zad zostaje za glowa.
@export var turn_lag: float = 0.5
## Kroki w obrocie: ile lap naraz w powietrzu, od ilu px stopa sie przestawia, ile krokow na sekunde robi jedna lapa.
@export var turn_steps_at_once: int = 4
@export var turn_step_px: float = 1.8
@export var turn_step_rate: float = 11.0
@export_group("Start, stop, landing (C-16)")
## px: o tyle wydluza sie cialo przy ruszaniu i skraca przy hamowaniu; pelny efekt przy takiej zmianie predkosci (px/s).
@export var start_pull_px: float = 1.8
@export var start_pull_speed: float = 10.0
## s: jak dlugo trwa wyciagniecie; o ile pozniej niz przod ugina sie zad przy ladowaniu.
@export var start_pull_time: float = 0.22
@export var land_rear_delay: float = 0.07
@export_group("Blocked way")
## s pchania bez ruchu, po ktorych widac, co zawadza; promien podswietlonej krawedzi (px).
@export var block_hint_delay: float = 0.3
@export var block_hint_radius: float = 13.0
@export var block_hint_body_alpha: float = 0.45
## s pchania, po ktorych HUD raz mowi slowami, co z tym zrobic.
@export var block_tip_delay: float = 1.1
@export_group("Climb and fall")
## Podciaganie do dosiegnietego chwytu (mnoznik predkosci wspinaczki).
@export var reach_speed_mult: float = 1.5
## Po tylu sekundach bez zblizenia do chwytu odpuszcza, a po porazce tyle nie probuje znowu.
@export var reach_give_up: float = 0.35
@export var reach_retry_delay: float = 0.7
## s: tyle trzeba pchac od sciany (albo w dol pod sufitem), zeby pazury puscily.
@export var cling_release_s: float = 0.3
## px: za krawedzia glebsza niz tyle nie spada, tylko schodzi po scianie.
@export var edge_drop: float = 16.0
## px: szczelina wezsza od tego nie klinuje, tylko daje chwyt po obu stronach.
@export var crevice_width: float = 18.0
## s: tyle bez spadania w powietrzu znaczy, ze cialo sie zaklinowalo.
@export var wedge_time: float = 0.1
## Wspinanie bez postepu (mniej niz dist px w czasie time): stoi, az gracz zmieni kierunek.
@export var cling_rest_time: float = 1.0
@export var cling_rest_dist: float = 4.0
## Tyle zejsc za krawedz w tym samym miejscu i z tym samym klawiszem; potem stoi, az gracz zmieni kierunek.
@export var edge_tries: int = 2
## px: zejscie dalej niz tyle od poprzedniego liczy sie od nowa.
@export var edge_same_place: float = 10.0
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
## PLAN_MVP 4.2: ubita sciezka szybsza o 25%.
@export var tamped_path_mult: float = 1.25
@export var tamped_path_visits: int = 3
## Spowolnienie przy pelnym udzwigu (liniowo od masy niesionej).
@export var carry_speed_penalty: float = 0.16
@export var land_thud_speed: float = 120.0
@export var land_lock_time: float = 0.15
## Dopiero od tej predkosci ladowania nogi sie uginaja (male progi nie wygladaja jak skoki).
@export var land_squash_speed: float = 80.0
@export var hitbox_height: float = 10.0
@export var unbury_radius: float = 24.0
@export var surface_tension_delay: float = 0.28
## Ile wilgoci (z ok. 100) traci sie na sekunde w wilgotnej fazie; mnozniki pory dnia w WorldTuning.
@export var air_drain_rate: float = 1.25
## Kamera wyprzedza ruch o tyle px (poziomo, pionowo), gdy trwa dluzej niz look_delay; dochodzi tam w look_time s.
@export var camera_look: Vector2 = Vector2(22.0, 10.0)
@export var camera_look_delay_s: float = 0.45
@export var camera_look_time: float = 1.3
## s: jak miekko kamera dogania postac (poziomo, pionowo); dalej niz far_from px stopniowo skraca sie do time_far.
@export var camera_time: Vector2 = Vector2(0.34, 0.5)
@export var camera_time_far: float = 0.2
@export var camera_far_from: float = 14.0
## px: w takim oknie wokol srodka postac moze sie kolysac, a obraz prawie stoi.
@export var camera_window: Vector2 = Vector2(3.0, 7.0)
## Turlajaca sie barylka obraca sie w tylu krokach na obrot (16 przy 120 kl./s jest gladkie, a piksele nie drza).
@export var tun_roll_steps: int = 16
@export var water_exit_speed_mult: float = 0.3
@export var current_max_ratio: float = 0.55
## 1/s: jak szybko cialo czuje zmiane pradu (mniej = spokojniej).
@export var current_smooth: float = 2.5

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
## Tyle chunkow w kazda strone od gracza liczy sie na biezaco. Granica obszaru dziala jak tama, wiec musi byc
## daleko za kadrem: inaczej spietrzona woda opada na oczach gracza.
@export var water_active_chunks: int = 2
## Nowa gra: najdluzszy czas (ms) i liczba krokow ukladania sie pierwszej wody przed pokazaniem swiata.
@export var water_start_ms: float = 1500.0
@export var water_start_steps: int = 1200
@export var settle_steps_per_chunk: int = 200
@export var settle_budget_ms: float = 1500.0
@export var settle_tolerance: float = 0.02
@export var conservation_tolerance: float = 0.005
@export var moist_radius_cells: int = 2
@export var moist_min_volume: float = 0.3
@export var moist_decay_days: int = 1

@export_group("Molt (_archiwum/plany/MOLT_ANIMATION.md)")
@export var molt_hush_s: float = 0.6
@export var molt_stiffen_s: float = 0.8
@export var molt_crack_s: float = 0.3
@export var molt_emerge_s: float = 1.4
@export var molt_settle_s: float = 0.8
@export var molt_shake_s: float = 0.4
@export var molt_skip_hold_s: float = 0.35
## px: tyle nowe cialo wysuwa sie ze starej skory.
@export var molt_crawl_px: float = 22.0
@export var molt_zoom: float = 1.3

@export_group("Crawl and fall (PLAN_MVP 4.2)")
## px: najwiekszy garb tulowia na nierownym podlozu (tylko rysunek).
@export var crawl_hump_px: float = 1.2
## px wysokosci spadku: od tej nogi uginaja sie najslabiej, od tej najmocniej.
@export var land_squash_min_height: float = 16.0
@export var land_squash_full_height: float = 72.0
## px: od tej wysokosci obloczek w kolorze podloza, od tej takze lekka wibracja.
@export var land_dust_height: float = 14.0
## Obloczek przy ladowaniu: liczba okruchow i ich rozrzut, od niskiego do wysokiego spadku.
@export var land_dust_count_min: int = 7
@export var land_dust_count_max: int = 16
@export var land_dust_speed_min: float = 22.0
@export var land_dust_speed_max: float = 48.0
@export var land_heavy_height: float = 48.0

@export_group("Input forgiveness (PLAN_MVP 4.1)")
@export var input_buffer_s: float = 0.12
## s: tyle po zejsciu z krawedzi mozna jeszcze zlapac sie jej albo siegnac.
@export var edge_grace_s: float = 0.08
## px: cel kopania w powietrzu przyciaga do najblizszego materialu.
@export var brush_snap_radius: float = 6.0

@export_group("Digging feel")
## Opor i ton wg materialu: soft, felt, quartz, moss, thicket. Opor mnozy odstep pociagniec.
@export var dig_resistance: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 0.85, 1.2])
@export var dig_pitch: PackedFloat32Array = PackedFloat32Array([1.0, 0.75, 1.5, 1.25, 0.88])
## Kopanie wysusza (PLAN_MVP 3.7); filc mocniej.
@export var dig_dry_mult: float = 1.6
@export var dig_dry_felt_mult: float = 2.0
## s po pociagnieciu, przez ktore liczy sie kopanie.
@export var dig_dry_window: float = 0.45

@export_group("Water feel (M1-E6)")
@export var bubble_interval: float = 0.45
@export var bubble_rise_speed: float = 14.0
@export var bubble_life: float = 1.4
@export var ring_interval: float = 0.55
@export var ring_life: float = 0.8
@export var ring_radius: float = 16.0
## Prad przechyla plywaka najwyzej o tyle stopni; pelny przechyl przy tej predkosci pradu (px/s).
@export var current_tilt_deg: float = 6.0
@export var current_tilt_speed: float = 10.0

@export_group("Dam breach")
## Objetosc wody przy przebiciu (komorki w poblizu): od tej srednie efekty, od tej duze.
@export var breach_medium_volume: float = 3.0
@export var breach_large_volume: float = 8.0
@export var breach_silence_s: float = 0.1
@export var breach_rush_rise_s: float = 1.2
@export var breach_rush_fade_s: float = 1.6
@export var breach_rush_db: float = -8.0
## Drganie kamery w px na komorke wody i jego gorna granica.
@export var breach_shake_per_volume: float = 0.2
@export var breach_shake_max: float = 3.0

@export_group("Moments (C-12)")
## Zblizenie kamery w waznej chwili i jego czasy (s).
@export var moment_zoom: float = 1.2
@export var moment_in_s: float = 0.7
@export var moment_hold_s: float = 1.4
@export var moment_out_s: float = 1.1
## px: dalej niz tyle od gracza chwila sie nie liczy, bo by jej nie zobaczyl.
@export var moment_reach: float = 130.0

@export_group("Nibbling (C-06)")
## Kepka kurczy sie o tyle kesow na sekunde (rosnie tak samo).
@export var patch_shrink_speed: float = 6.0
## px: drzenie nitek tuz przed oderwaniem kesa.
@export var patch_tug_px: float = 1.6

@export_group("Effect weights")
## s: duzy efekt (drganie, cisza) najwyzej raz na tyle.
@export var large_effect_cooldown_s: float = 180.0
## s: ten sam napis odmowy najwyzej raz na tyle.
@export var refusal_text_gap_s: float = 1.5
## s: kesy w krotszych odstepach to jedna seria; trzeci daje mlask i blysk brzucha.
@export var bite_streak_s: float = 1.2

@export_group("Audio (docs/AUDIO_SPEC.md)")
## Pliki maja glosnosc wpisana w probki (AUDIO_SPEC §3.4, §4, §5), wiec domyslnie 0 dB.
@export var audio_sfx_db: float = 0.0
@export var music_db: float = 0.0
@export var music_sting_db: float = 0.0
@export var amb_db: float = 0.0
@export var audio_sfx_voices: int = 12
@export var audio_max_copies: int = 3
@export var audio_pitch_jitter: float = 0.06
## s: najkrotszy odstep miedzy dzwiekami interfejsu i miedzy "nu-nu" odmowy.
@export var audio_ui_gap_s: float = 0.04
@export var audio_refuse_gap_s: float = 0.25
## Muzyka: takt przy 72 BPM, obieg, przerwa z samym tlem (takty), przenikanie.
@export var music_bar_samples: int = 147000
@export var music_sample_rate: int = 44100
@export var music_fade_bars: float = 1.0
@export var music_cycle_bars: int = 32
@export var music_rest_bars_min: int = 8
@export var music_rest_bars_max: int = 16
@export var music_home_radius: float = 96.0
## s przed koncem doby: dochodzi mus_dusk i nocne tlo.
@export var music_dusk_s: float = 60.0
@export var music_duck_db: float = -8.0
@export var music_duck_fade_s: float = 0.25
@export var amb_duck_db: float = -4.0
@export var amb_fade_s: float = 3.0
@export var audio_burrow_radius: float = 32.0
## Dzwieki bez sygnalu (AudioWatcher): co ile sprawdzac, progi i odstepy w sekundach.
@export var audio_watch_s: float = 0.2
@export var audio_loop_fade_s: float = 0.6
@export var audio_trickle_full_speed: float = 8.0
@export var audio_slide_min_flow: float = 6.0
@export var audio_slide_min_speed: float = 8.0
@export var audio_swim_min_speed: float = 4.0
@export var audio_swim_every_s: float = 0.45
@export var audio_drip_min_s: float = 0.25
@export var audio_drip_max_s: float = 0.6
@export var audio_wind_min_s: float = 5.0
@export var audio_wind_max_s: float = 11.0
@export var audio_home_radius: float = 56.0
@export var audio_hello_gap_s: float = 20.0
@export var audio_chirp_min_s: float = 3.0
@export var audio_chirp_max_s: float = 8.0
@export var audio_egg_min_s: float = 4.0
@export var audio_egg_max_s: float = 9.0
