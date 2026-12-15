# Architektura techniczna (Godot 4.3+ / GDScript)

Dokument określa konwencje, strukturę folderów oraz podział odpowiedzialności między skryptami. Celem jest utrzymanie czystego, modularnego kodu (małe pliki, brak cyklicznych zależności, komunikacja przez sygnały).

## 1. Ustawienia projektu (`project.godot`)
- **Viewport:** `480 x 270`, Window Override: `1920 x 1080` (lub `1280 x 720` do testów w oknie).
- **Stretch Mode:** `viewport`, **Aspect:** `keep`, **Scale Mode:** `integer`.
- **Rendering -> Textures -> Default Texture Filter:** `Nearest`.
- **Physics 2D -> Default Gravity:** `450.0` (lżejsza niż standardowa platformówkowa, pasująca do mikroskali).

### Warstwy kolizji (Physics Layers 2D)
| Numer warstwy | Nazwa | Przeznaczenie |
| :--- | :--- | :--- |
| Layer 1 | `WorldSolid` | Stałe podłoże, ściany, przeszkody |
| Layer 2 | `Player` | Ciało niesporczaka (`CharacterBody2D`) |
| Layer 3 | `WaterZone` | Kieszenie wodne (`Area2D`, monitorowane przez gracza) |
| Layer 4 | `Climbable` | Pionowe/skośne łodygi do wspinaczki (`Area2D` lub warstwa kafelków) |
| Layer 5 | `Interactable` | Zasoby, bariery do przebicia, miejsca na uprawy, wnęki na bazę |
| Layer 6 | `ShelterZone` | Strefy określające ekspozycję na wiatr (`SHELTERED`, `PARTIAL`, `EXPOSED`) |

---

## 2. Struktura katalogów

```text
rozporczak/
├── README.md
├── .gitignore
├── project.godot
├── docs/
│   ├── GDD.md
│   ├── ART_BIBLE.md
│   ├── ARCHITECTURE.md
│   └── MVP_ROADMAP.md
├── assets/
│   ├── aseprite_src/          # Źródła .aseprite
│   ├── sprites/               # Wyeksportowane PNG (player/, tiles/, props/, vfx/)
│   ├── shaders/               # water.gdshader, blur_layer.gdshader, screen_dry.gdshader
│   └── audio/                 # sfx/, ambience/
└── src/
    ├── autoload/
    │   ├── EventBus.gd        # Globalna szyna sygnałów
    │   ├── GameState.gd       # Stan baz, ekwipunku MVP, odblokowanych skrótów
    │   └── WeatherManager.gd  # Maszyna faz pogody i obsługa timelapse
    ├── resources/
    │   └── ItemData.gd        # Custom Resource dla zasobów (Pollen, Algae)
    ├── player/
    │   ├── Player.tscn
    │   ├── Player.gd          # Kontroler fizyki, parametrów @export i komponentów
    │   ├── StateMachine.gd    # Zarządca stanów (Node-based FSM)
    │   └── states/
    │       ├── PlayerState.gd # Klasa bazowa stanu
    │       ├── CrawlState.gd
    │       ├── ClimbState.gd
    │       ├── SwimState.gd
    │       ├── PierceState.gd
    │       ├── CurlingState.gd
    │       ├── TunState.gd
    │       ├── TimelapseState.gd
    │       └── DehydratedState.gd
    ├── world/
    │   ├── VerticalSliceMVP.tscn   # Główna scena testowa MVP
    │   ├── WaterZone.tscn          # Area2D + shader wody
    │   ├── ClimbableStem.tscn      # Area2D dla łodyg wspinaczkowych
    │   ├── ExposureZone.tscn       # Area2D z enumem (SHELTERED / PARTIAL / EXPOSED)
    │   ├── ShelterSpot.tscn        # Wnęka bazy (startowa i opcjonalna do przejęcia)
    │   └── WindDropPoint.tscn      # Marker2D wskazujący bezpieczne krople zrzutu po wietrze
    ├── interactables/
    │   ├── SoftBarrier.tscn        # Przegroda do przebicia sztyletami
    │   ├── ResourceNode.tscn       # Zbieralne ziarno pyłku / glony
    │   └── GrowSpot.tscn           # Miejsce w bazie na zasadzenie glonów
    └── ui/
        ├── HUD.tscn                # Minimalistyczny pasek wilgoci, wskaźnik pogody, puls bazy
        └── TimelapseOverlay.tscn   # Efekt przejścia czasu i komunikatu po wietrze
```

---

## 3. Globalne Autoloady i Sygnały (`EventBus.gd`)

Komponenty nie odwołują się do siebie przez kruche ścieżki typu `get_node("../../HUD")`. Wszystko leci przez `EventBus`:

```gdscript
# src/autoload/EventBus.gd
extends Node

# Gracz i biologia
signal hydration_changed(current: float, max_value: float)
signal player_state_changed(new_state_name: StringName)
signal player_gut_color_changed(tint: Color)
signal player_dehydrated()

# Pogoda i timelapse
signal weather_phase_changed(phase: int) # 0: HUMID, 1: DRYING_WARNING, 2: DROUGHT
signal timelapse_requested(exposure_level: int)
signal timelapse_finished(was_blown_away: bool, target_drop_position: Vector2)

# Świat, baza i zasoby
signal inventory_updated(items: Dictionary)
signal active_shelter_changed(shelter_position: Vector2)
signal shelter_sense_triggered(target_position: Vector2)
```

---

## 4. Maszyna stanów gracza (`Player.tscn`)

Struktura sceny `Player.tscn`:
```text
Player (CharacterBody2D) [Player.gd]
├── AnimatedSprite2D
├── GutTintSprite (Sprite2D)         # Półprzezroczysta plamka w brzuchu zmieniająca kolor
├── CollisionShape2D (CapsuleShape2D) # Przełączana na mniejsze koło w stanie TUN
├── WaterDetector (Area2D)           # Mask: Layer 3 (WaterZone)
├── ClimbDetector (Area2D)           # Mask: Layer 4 (Climbable)
├── ExposureDetector (Area2D)        # Mask: Layer 6 (ShelterZone)
├── PierceHitbox (Area2D)            # Aktywowany krótko podczas PierceState
├── StateMachine (Node) [StateMachine.gd]
│   ├── Crawl [CrawlState.gd]
│   ├── Climb [ClimbState.gd]
│   ├── Swim [SwimState.gd]
│   ├── Pierce [PierceState.gd]
│   ├── Curling [CurlingState.gd]
│   ├── Tun [TunState.gd]
│   ├── Timelapse [TimelapseState.gd]
│   └── Dehydrated [DehydratedState.gd]
└── AudioPlayers (Node)              # CrawlSFX, SplashSFX, PierceSFX, CurlSFX
```

### Kluczowe reguły przejść między stanami
- **`Crawl` <-> `Climb`:** Gdy `ClimbDetector` wykrywa łodygę i gracz wciśnie `W` lub `S`, przechodzi płynnie do `Climb` (grawitacja = 0, ruch w pionie i zejście na boki).
- **`Crawl`/`Climb` <-> `Swim`:** Wejście do `WaterZone` natychmiast przełącza na `Swim`. Wyjście z `WaterZone` wymaga przytrzymania kierunku na zewnątrz przez `surface_tension_delay` (`0.22 s`) — daje to wyczuwalny efekt przebijania błony powierzchniowej kropli.
- **Dowolny stan aktywny -> `Curling`:** Przytrzymanie klawisza zwijania. Jeśli `hydration` spadnie do `0` przed końcem timera (`1.5 s`) -> wymuszone przejście do `Dehydrated`. Jeśli timer dobiegnie końca -> przejście do `Tun`.
- **`Tun` -> `Timelapse`:** Jeśli trwa faza `DROUGHT` (lub gracz wybierze przeczekanie) i jest w `Tun` przez `2.0 s`, `Player` wysyła `EventBus.timelapse_requested(current_exposure)`. `WeatherManager` oblicza wynik (zostaje na miejscu vs lot wiatrem do `WindDropPoint`) i po zakończeniu animacji (3–5 s) emituje `timelapse_finished`.

---

## 5. System bazy i zrzutów po wietrze

- `GameState.gd` przechowuje:
  - `active_shelter_pos: Vector2` (domyślnie pozycja norki startowej),
  - `discovered_shelters: Array[Vector2]`,
  - `inventory: Dictionary` (w MVP proste pary np. `{"pollen": 1, "algae": 2}`),
  - `gut_slot: StringName` (1 przedmiot chroniony wewnątrz ciała podczas szoku osmotycznego).
- Na mapie `VerticalSliceMVP.tscn` umieszczamy węzły `WindDropPoint` (grupa `"wind_drop_points"`). Przy wylosowaniu porwania przez wiatr `WeatherManager` wybiera punkt oddalony od aktualnej pozycji gracza (preferując kieszeń wodną z dala od aktywnej bazy), przenosi tam gracza z animacją przelotu i resetuje pogodę na `HUMID`.
