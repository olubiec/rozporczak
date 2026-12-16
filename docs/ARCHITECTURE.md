# Architektura techniczna (Godot 4.3+ / GDScript — Rzut 3/4)

Dokument definiuje strukturę projektu, konwencje nazewnictwa, konfigurację silnika i komunikację przez sygnały. Kod jest modularny (małe, jednozadaniowe skrypty, brak sztywnych ścieżek między węzłami sceny).

## 1. Ustawienia projektu (`project.godot`)
- **Viewport:** `480 x 270`, Window Override: `1920 x 1080` (lub `1280 x 720` w oknie).
- **Stretch Mode:** `viewport`, **Aspect:** `keep`, **Scale Mode:** `integer`.
- **Rendering -> Textures -> Default Texture Filter:** `Nearest`.
- **Physics 2D -> Default Gravity:** `0.0` (rzut z góry 3/4 — brak grawitacji pionowej).
- **Player `CharacterBody2D` -> Motion Mode:** `MOTION_MODE_FLOATING` (płynne ślizganie się po ścianach ciasnych tuneli bez zacinania na krawędziach).

### Warstwy kolizji (Physics Layers 2D)
| Numer warstwy | Nazwa | Przeznaczenie |
| :--- | :--- | :--- |
| Layer 1 | `WorldSolid` | Ściany tuneli, grube korzenie, meble, zamknięte zatory (`SoftBarrier`) |
| Layer 2 | `Player` | Ciało niesporczaka (`CharacterBody2D`, nisko osadzony owalny hitbox przy stopach) |
| Layer 3 | `WaterZone` | Kieszenie wodne i kałuże (`Area2D`) |
| Layer 4 | `Interactable` | Zasoby (`Pollen`, `Algae`), bariery do przebicia, `GrowSpot`, `ShelterSpot` |
| Layer 5 | `ExposureZone` | Strefy ekspozycji na wiatr i słońce (`SHELTERED`, `PARTIAL`, `EXPOSED`) |
| Layer 6 | `StrataPassage` | Otwory/przejścia między warstwami kępki (Gęstwina <-> Korona <-> Podłoże) |

---

## 2. Struktura katalogów

```text
tardigrade-moss/
├── README.md
├── .gitignore
├── project.godot
├── docs/
│   ├── GDD.md
│   ├── ART_BIBLE.md
│   ├── ARCHITECTURE.md
│   └── MVP_ROADMAP.md
├── assets/
│   ├── aseprite_src/          # Źródła .aseprite (player, tileset_3_4, base_props, ui_wood)
│   ├── sprites/               # Wyeksportowane PNG (player/, tiles/, props/, ui/, vfx/)
│   ├── shaders/               # water.gdshader, lamp_flicker.gdshader, screen_dry.gdshader
│   └── audio/                 # sfx/, ambience/
└── src/
    ├── autoload/
    │   ├── EventBus.gd        # Globalna szyna sygnałów
    │   ├── GameState.gd       # Aktywna baza, odkryte wnęki, ekwipunek, slot w brzuchu
    │   └── WeatherManager.gd  # Maszyna faz pogody i logika timelapse / porwania przez wiatr
    ├── resources/
    │   └── ItemData.gd        # Custom Resource dla zasobów (Pollen, Algae)
    ├── player/
    │   ├── Player.tscn
    │   ├── Player.gd          # Fizyka 8-kierunkowa, kierunek patrzenia, parametry @export
    │   ├── StateMachine.gd    # Zarządca stanów (Node-based FSM)
    │   └── states/
    │       ├── PlayerState.gd # Klasa bazowa stanu
    │       ├── CrawlState.gd
    │       ├── SwimState.gd
    │       ├── PierceState.gd
    │       ├── CurlingState.gd
    │       ├── TunState.gd
    │       ├── TimelapseState.gd
    │       └── DehydratedState.gd
    ├── world/
    │   ├── WorldMVP.tscn           # Główna scena MVP (Gęstwina + wycinek Korony z Y-Sort)
    │   ├── WaterZone.tscn          # Area2D + tafla wody z shaderem
    │   ├── ExposureZone.tscn       # Area2D (enum: SHELTERED / PARTIAL / EXPOSED + warstwa)
    │   ├── StrataPassage.tscn      # Przejście między Gęstwiną a Koroną (fade + przeniesienie)
    │   ├── ShelterSpot.tscn        # Wnęka bazy (startowa i opcjonalna do przejęcia)
    │   ├── CozyLamp.tscn           # Lampa z grzybowym kloszem + ciepły PointLight2D
    │   └── WindDropPoint.tscn      # Marker2D (grupa "wind_drop_points") na kieszeniach wody
    ├── interactables/
    │   ├── SoftBarrier.tscn        # Zator z torfu/gałązek do przekucia sztyletami
    │   ├── ResourceNode.tscn       # Zbieralne ziarno pyłku / kępka glonów
    │   └── GrowSpot.tscn           # Grządka w bazie pod uprawę glonów
    └── ui/
        ├── HUD.tscn                # Drewniano-mosiężna fiolka wilgoci, medalion pogody, puls Q
        ├── TimelapseOverlay.tscn   # Sekwencja upływu czasu i animacja/komunikat wiatru
        └── MainMenu.tscn           # Proste menu w stylu starego drewna i pergaminu (opcjonalne w M4)
```

---

## 3. Globalne Autoloady i Sygnały (`EventBus.gd`)

Wszystkie systemy komunikują się wyłącznie przez `EventBus`:

```gdscript
# src/autoload/EventBus.gd
extends Node

# Gracz i biologia
signal hydration_changed(current: float, max_value: float)
signal player_state_changed(new_state_name: StringName)
signal player_gut_color_changed(tint: Color)
signal player_dehydrated()

# Pogoda, strefy i timelapse
signal weather_phase_changed(phase: int) # 0: HUMID, 1: DRYING_WARNING, 2: DROUGHT
signal strata_changed(strata_name: StringName) # &"thicket", &"canopy", &"substrate"
signal timelapse_requested(exposure_level: int)
signal timelapse_finished(was_blown_away: bool, target_drop_position: Vector2)

# Świat, baza i zasoby
signal inventory_updated(items: Dictionary)
signal active_shelter_changed(shelter_position: Vector2)
signal shelter_sense_triggered(target_position: Vector2)
```

---

## 4. Scena gracza (`Player.tscn`) i maszyna stanów

### Struktura węzłów
```text
Player (CharacterBody2D, motion_mode = FLOATING) [Player.gd]
├── ShadowSprite (Sprite2D)          # Miękki ciemny owal pod ciałem (daje poczucie kontaktu z ziemią w 3/4)
├── AnimatedSprite2D                 # 32x32 px, pivot u dołu (przy łapkach pod poprawne Y-Sort!)
├── GutTintSprite (Sprite2D)         # Delikatny półprzezroczysty prześwit w brzuchu
├── CollisionShape2D (Circle/Capsule)# Mały hitbox przy dolnej części ciała (ok. 12x8 px) pod ciasne tunele
├── WaterDetector (Area2D)           # Mask: Layer 3 (WaterZone)
├── ExposureDetector (Area2D)        # Mask: Layer 5 (ExposureZone)
├── InteractionPivot (Node2D)        # Obraca się zgodnie z kierunkiem patrzenia (up/down/left/right)
│   └── PierceHitbox (Area2D)        # Aktywowany krótko w PierceState (Mask: Layer 4)
├── PointLight2D (opcjonalny)        # Bardzo subtelna ciepła poświata wokół gracza w ciemnych tunelach
├── StateMachine (Node) [StateMachine.gd]
│   ├── Crawl [CrawlState.gd]
│   ├── Swim [SwimState.gd]
│   ├── Pierce [PierceState.gd]
│   ├── Curling [CurlingState.gd]
│   ├── Tun [TunState.gd]
│   ├── Timelapse [TimelapseState.gd]
│   └── Dehydrated [DehydratedState.gd]
└── AudioPlayers (Node)              # CrawlSFX, SplashSFX, PierceSFX, CurlSFX
```

### Kluczowe reguły techniczne
- **Mały hitbox w ciasnych korytarzach:** Korytarze mają szerokość 2–3 kafli (`32–48 px`), dlatego `CollisionShape2D` musi znajdować się wyłącznie u podstawy niesporczaka i mieć rozmiar mniejszy niż sprajt (ok. `12x8 px`), co gwarantuje gładkie zakręcanie bez haczenia o rogi ścian.
- **Poprawne `Y-Sort`:** Zarówno `Player`, jak i wszystkie meble, lampy oraz obiekty w `WorldMVP.tscn` muszą mieć punkt zaczepienia (origin) u swojej podstawy (na wysokości styku z podłogą).
- **Opór napięcia powierzchniowego:** Gdy `Player` znajduje się w `SwimState` i wyjdzie poza krawędź `WaterZone`, skrypt nie przełącza go od razu na pełną prędkość na lądzie — przez `surface_tension_delay` (`0.22 s`) prędkość jest zredukowana o 70% i towarzyszy jej drobny efekt cząsteczkowy pękającej kropli.
- **Przejścia między warstwami (`WorldMVP.tscn`):** W MVP warstwa Gęstwiny (`Thicket`) i wycinek Korony (`Canopy`) leżą na jednej scenie w oddzielonych przestrzennie sekcjach (np. przesuniętych o `2000 px`). Wejście w `StrataPassage` wykonuje płynne przejście kamery (`fade` `0.3 s`), przenosi gracza do odpowiadającego otworu, zmienia `CanvasModulate` (z ciemnego mchu na jasne słońce) i emituje `EventBus.strata_changed`. Dzięki temu `GameState`, rośliny w bazie i `WindDropPoint` działają w jednym spójnym świecie bez przeładowywania scen.
