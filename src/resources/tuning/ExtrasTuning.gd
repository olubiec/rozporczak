class_name ExtrasTuning
extends Resource
## Liczby etapu 5 (PLAN_MVP 5): poranna niespodzianka, splyw, domownicy, wystroj, "na styk", zielnik.

@export_group("Morning surprise")
## Pierwsza doba (liczona od 0), w ktorej deszcz moze cos przyniesc.
@export var surprise_first_day: int = 1
## Co ktory prezent to zarodnik (reszta to fioletowe zalazki). Trzyma dochod zarodnikow w ryzach.
@export var surprise_spore_every: int = 2
## s po ogloszeniu deszczu, zanim woda sie ulozy i mozna szukac kaluzy.
@export var surprise_delay_s: float = 16.0
## px od domu w poziomie: nie pod nosem, ale w zasiegu porannego obchodu.
@export var surprise_min_distance: float = 48.0
@export var surprise_max_distance: float = 320.0
## px od domu w pionie: prezent ma byc na tym samym pietrze, nie gleboko pod domem.
@export var surprise_max_height: float = 96.0
## Najmniejsza objetosc komorki (i sasiada), zeby uznac ja za kaluze.
@export var surprise_min_volume: float = 0.3
## Kolumny siatki wody przegladane na klatke (szukanie raz na poranek, rozlozone w czasie).
@export var surprise_cols_per_frame: int = 6

@export_group("Water slide")
## Woda u stop (objetosc komorki) i prad w poziomie (px/s), od ktorych rynna niesie.
@export var slide_min_volume: float = 0.12
@export var slide_min_flow: float = 4.0
## s: tyle prad musi trwac, zeby porwac, i tyle niesie jeszcze po jego zniknieciu.
@export var slide_engage_s: float = 0.2
@export var slide_hold_s: float = 0.35
@export var slide_speed: float = 46.0
## Klawisz z pradem: mnoznik predkosci. Pod prad: predkosc brodzenia w gore rynny (px/s).
@export var slide_push_mult: float = 1.25
@export var slide_upstream_speed: float = 8.0
@export var slide_response: float = 5.0
## Najwiekszy przechyl ciala w toni podczas splywu (stopnie): bez koziolkow.
@export var slide_tilt_deg: float = 12.0
@export var slide_splash_interval: float = 0.14

@export_group("Residents")
## Najwiecej stworzen rysowanych w domu (domownicy + mlode); reszta jako liczba.
@export var max_creatures: int = 8
## px od domu: wyjscie dalej niz away i powrot blizej niz greet to powitanie.
@export var greet_away: float = 110.0
@export var greet_radius: float = 56.0
@export var greet_s: float = 2.2
## Jak daleko w bok od domu szukaja wody, co ile sekund i jak szybko ida (px/s).
@export var water_seek_px: float = 72.0
@export var water_seek_interval_s: float = 3.0
@export var resident_speed: float = 7.0
## Droga obudzonego (albo przeprowadzka) do domu: px/s i chwila, w ktorej jeszcze sie przeciaga.
@export var resident_trip_speed: float = 24.0
@export var resident_wake_s: float = 1.6
## Slizg na stojaco: lekkie ugiecie nog (px), o ile przednie lapki wysuwaja sie do przodu i jak szybko przyjmuje poze (na s).
@export var slide_crouch_px: float = 0.8
@export var slide_brace_px: float = 1.6
@export var slide_pose_rate: float = 7.0
## Jak daleko w gore i w dol (px) domownik szuka podlogi pod swoim miejscem.
@export var resident_floor_search_px: float = 48.0
## Najmniejszy odstep (px) miedzy miejscami domownikow.
@export var resident_spacing_px: float = 10.0
## Mlode: co ile sekund zaczyna sie zabawa i ile trwa.
@export var play_interval_s: float = 6.0
@export var play_s: float = 2.5
@export var play_speed_mult: float = 2.2

@export_group("HUD")
## s: poranny baner po nocy; komunikaty czekaja, az zniknie.
@export var morning_banner_s: float = 2.6
## Samouczek: s wyjasnienia na ekranie i px marszu, po ktorych krok "idz" jest zrobiony.
@export var tutorial_note_s: float = 11.0
@export var tutorial_walk_px: float = 40.0

@export_group("Last drop")
## Ulamek wilgoci, od ktorego bije serce, i o ile musi wzrosnac, zeby przyszla ulga poza woda.
@export var last_drop_ratio: float = 0.1
## s miedzy uderzeniami: na progu i przy zerze.
@export var heartbeat_slow_s: float = 1.0
@export var heartbeat_fast_s: float = 0.55
@export var heartbeat_db: float = -12.0
@export var vignette_alpha: float = 0.7
