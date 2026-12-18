# Architektura techniczna (Godot 4.3+ / GDScript — 2D Side-View `320x180`)

Kod podzielony jest na małe, modularne skrypty bez sztywnych ścieżek między węzłami scen. Cała komunikacja między światem, graczem, pogodą i HUD-em przechodzi przez `EventBus`.

## 1. Ustawienia projektu (`project.godot`)
- **Viewport:** `320 x 180`, Window Override: `1280 x 720` (x4 w oknie) lub pełny ekran `1920 x 1080` (x6).
- **Stretch Mode:** `viewport`, **Aspect:** `keep`, **Scale Mode:** `integer`.
- **Rendering -> Textures -> Default Texture Filter:** `Nearest`.
- **Rendering -> Environment -> Default Clear Color:** `#080E0B`.
- **Physics 2D -> Default Gravity:** `280.0` (skalibrowana pod skalę `320x180` i mikroskopową lekkość).

### Warstwy kolizji (Physics Layers 2D)
| Numer warstwy | Nazwa | Przeznaczenie |
| :--- | :--- | :--- |
| Layer 1 | `WorldSolid` | Organiczne bryły `OrganicMass` (`StaticBody2D`) i zamknięte `SoftBarrier` |
| Layer 2 | `Player` | `CharacterBody2D` niesporczaka |
| Layer 3 | `WaterZone` | Organiczne kieszenie i krople wody (`Area2D`) |
| Layer 4 | `Interactable` | Zasoby (`Pollen`, `Algae`), `SoftBarrier`, `GrowSpot`, `ShelterSpot` |
| Layer 5 | `ExposureZone` | Strefy ekspozycji na słońce i wiatr (`SHELTERED`, `PARTIAL`, `EXPOSED`) |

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
│   ├── aseprite_src/          # Źródła .aseprite (tardigrade_32.aseprite — 12 tagów animacji, warstwy body/gut; tileset, mikroskop)
│   ├── sprites/
│   │   ├── player/            # Atlas tardigrade_32.png + tardigrade_gut_32.png (12 animacji, 62 klatki 32x32), shadow.png
│   │   ├── props/             # Grzybki, kępki mchu, korzonki, zasoby
│   │   └── ui/                # Fiolka, ikony pogody, ramki NinePatchRect ze starego drewna
│   ├── shaders/               # organic_moss_earth.gdshader, water.gdshader, screen_dry.gdshader
│   ├── fonts/                 # Mała ostra czcionka pikselowa (5–6 px)
│   └── audio/                 # sfx/, ambience/
└── src/
    ├── autoload/
    │   ├── EventBus.gd        # Globalna szyna sygnałów
    │   ├── GameState.gd       # Aktywna baza, odkryte wnęki, ekwipunek, slot w brzuchu
    │   └── WeatherManager.gd  # Cykl pogody (HUMID/DRYING_WARNING/DROUGHT) i logika Timelapse/Wind
    ├── resources/
    │   └── ItemData.gd        # Custom Resource dla zasobów (Pollen, Algae)
    ├── player/
    │   ├── Player.tscn
    │   ├── Player.gd          # Kontroler fizyki (slope walking + water grip), squash & stretch, parametry @export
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
    │   ├── MossCrossSection.tscn  # Główna ciągła mapa przekroju mchu (Korona -> Gęstwina -> Podłoże)
    │   ├── OrganicMass.tscn       # Proceduralna bryła terenu (Polygon2D + CollisionPolygon2D + mech/korzonki)
    │   ├── OrganicMass.gd         # Kontur 2-oktawowy (structure_seed, material_type) + fyloidy/ryzoidy/detrytus wokół obrysu
    │   ├── MossBackdropGenerator.gd # Tło: ściana tylna (z -15), łodygi (z -8), zwisające fragmenty (z +8), Parallax2D z liśćmi (z 30)
    │   ├── WaterZone.tscn         # Organiczny wielokąt wody (Area2D + water.gdshader)
    │   ├── ExposureZone.tscn      # Area2D (SHELTERED / PARTIAL / EXPOSED)
    │   ├── ShelterSpot.tscn       # Naturalna wnęka pod korzeniem (baza startowa + alternatywna)
    │   ├── GlowMushroom.tscn      # Dziki świecący grzybek (ciepły PointLight2D + subtelne migotanie)
    │   └── WindDropPoint.tscn     # Marker2D (grupa "wind_drop_points") na oddalonych kieszeniach wody
    ├── interactables/
    │   ├── SoftBarrier.tscn       # Naturalny korek z torfu/korzeni do przekucia sztyletami
    │   ├── ResourceNode.tscn      # Ziarno pyłku / kępka glonów
    │   └── GrowSpot.tscn          # Wilgotne miejsce w norce pod uprawę glonów
    └── ui/
        ├── HUD.tscn               # Ultrakompaktowy HUD (drewno/mosiądz dopasowany do 320x180)
        └── TimelapseOverlay.tscn  # Sekwencja upływu czasu i komunikat po porwaniu przez wiatr
```

---

## 3. Globalne Autoloady i Sygnały (`EventBus.gd`)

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

## 4. Scena gracza (`Player.tscn`) — czysty sprajt `32x32` zamiast wiotkiego riga

Rezygnujemy z proceduralnego łańcucha segmentów Verlet. Zamiast tego bohater używa czystego, wyrazistego pixel-artu z Aseprite wspomaganego lekkim ruchem fizycznym w kodzie:

```text
Player (CharacterBody2D, motion_mode = GROUNDED) [Player.gd]
├── VisualPivot (Node2D)              # Obraca się płynnie (lerp) do kąta podłoża + obsługuje subtelny squash & stretch
│   ├── AnimatedSprite2D              # Sprajty 32x32 px z assets/sprites/player/ (Nearest, zero rozmycia)
│   └── GutTintSprite (Sprite2D)      # Osobna półprzezroczysta warstwa treści brzucha (alpha ~0.5, zsynchronizowana z flip_h)
├── CollisionShape2D (Capsule/Circle) # Zwarty hitbox (ok. 16x11 px), przełączany na mniejsze koło (11x11 px) w stanie TUN
├── WaterDetector (Area2D)            # Mask: Layer 3 (WaterZone)
├── WaterGripDetector (Area2D)        # Większy okrąg (~14 px promienia), Mask: Layer 1 (WorldSolid) — wykrywa chwyt pazurkami w wodzie
├── ExposureDetector (Area2D)         # Mask: Layer 5 (ExposureZone)
├── InteractionPivot (Node2D)         # Obraca się zgodnie z facing_direction (-1 / +1)
│   └── PierceHitbox (Area2D)         # Aktywowany krótko podczas PierceState (Mask: Layer 4)
├── PointLight2D                      # Bardzo subtelna ciepła aura (energy ~0.20, zero przepalenia!)
├── StateMachine (Node) [StateMachine.gd]
│   ├── Crawl [CrawlState.gd]
│   ├── Swim [SwimState.gd]
│   ├── Pierce [PierceState.gd]
│   ├── Curling [CurlingState.gd]
│   ├── Tun [TunState.gd]
│   ├── Timelapse [TimelapseState.gd]
│   └── Dehydrated [DehydratedState.gd]
└── AudioPlayers (Node)               # CrawlSFX, SplashSFX, PierceSFX, CurlSFX
```

### Kluczowe parametry fizyki i ruchu (skalibrowane pod `320x180`)
- **Pełzanie po krzywiznach (`CrawlState`):**
  - `floor_max_angle = deg_to_rad(62.0)`, `floor_snap_length = 6.0`, `floor_constant_speed = true`.
  - `crawl_speed = 30.0 px/s` (spokojne, przytulne tempo mikroskali).
  - `VisualPivot.rotation` płynnie dąży (`lerp_angle`) do kąta `get_floor_normal().angle() + PI / 2.0` (ograniczonego do `±55°`), dzięki czemu sprajt naturalnie przylega do falujących korzeni i pagórków.
  - Subtelny, sprężysty `squash & stretch` (`scale` w zakresie `0.95–1.05`) przy ruszaniu, hamowaniu i w trakcie `PierceState` / `CurlingState` — bez żadnej wiotkości.
- **Chodzenie w wodzie (`SwimState`):**
  - Gdy `WaterGripDetector` nie dotyka żadnej bryły `WorldSolid`: prędkość `swim_drift_speed = 22.0 px/s`, niskie przyspieszenie i miękki dryf (niezdarne wiosłowanie w otwartej toni).
  - Gdy `WaterGripDetector` wykrywa ścianę/korzeń w zasięgu łapek: prędkość `swim_grip_speed = 38.0 px/s`, wysokie przyspieszenie i pewna kontrola 360° (chwytanie roślin pazurkami).
  - Przy wychodzeniu z `WaterZone` na ląd: `surface_tension_delay = 0.22 s` oporu na granicy tafli.
- **Kamera (`Camera2D`):**
  - Płynne śledzenie (`position_smoothing_enabled = true`) + twarde granice `limit_left/right/top/bottom` dopasowane do obrysu `MossCrossSection.tscn` (nigdy nie widać pustki poza mapą).

---

## 5. Generator organicznego terenu (`OrganicMass.gd`)

- Każda masa ziemi/korzeni na mapie to zamknięty, domknięty wielokąt (brak luźnych, wiszących w powietrzu pojedynczych nitek mchu).
- `OrganicMass.gd` wygładza bazowe punkty (Catmull-Rom), a kontur wizualny dostaje dwuoktawowy szum: gruby `FastNoiseLite` + drobne, ostre zęby (`edge_roughness`), wierzchołek co 3–5 px. `CollisionPolygon2D` używa wygładzonej wersji tego samego konturu (bez zębów), więc gracz się nie zahacza.
- Eksporty: `structure_seed` (`0` = deterministycznie z `global_position`), `material_type` (`FreshMoss`, `TangledThicket`, `RhizoidMat`, `WetPeat`), `edge_roughness`, `foliage_density` oraz zgodne wstecznie `control_points`, `seed_offset`, `segment_length`, `noise_amplitude`, `enable_collision`, `add_edge_foliage`, `mass_tint`, `foliage_tint`.
- Głębia od krawędzi: `Polygon2D` nie ma kolorów wewnątrz, więc `OrganicMass` rysuje zagnieżdżone, odsunięte (`Geometry2D.offset_polygon`) wielokąty w węźle `DepthLayers` z `COLOR.r` = `0.28 / 0.55 / 0.82 / 1.0`. Każda instancja ma własny `ShaderMaterial` (`seed_offset`, `biome_mode`, `tint_color`).
- Shader `organic_moss_earth.gdshader` mapuje fakturę (Voronoi + włókna + ziarno z ditheringiem Bayer `4x4`, twarda paleta 5–6 kolorów) w **World-Space skwantowanym do `1.0 px` siatki `320x180`**, dzięki czemu stykające się bryły płynnie zlewają się w jedną masę bez widocznych szwów.
- Krawędzie obrastają wg normalnej (małe `Polygon2D`, batchowane kolorami, zamiast `Line2D` trawy): góra/skosy = nakładające się spiczaste kępki fyloidów 3–6 px; ściany = postrzępione czubki łodyg, ziarna detrytusu i nawisy 2–4 px; stropy = ryzoidy `1 px` (4–18 px długości), nici glonów i rzadkie piksele rosy.
- `MossBackdropGenerator.gd` (`@tool`, seedowany, `world_rect = Rect2(0, 0, 1680, 760)`) buduje ścianę tylną ze shaderem (biom `WetPeat`), łodygi tła, zwisające fragmenty i `Parallax2D` (`scroll_scale 1.18`, `z_index 30`).
- `WaterZone` tworzy kapilarny menisk: jasna linia `#BCEEF2` (`1 px`) tylko na górnej, wolnej powierzchni (brzegi lekko unoszą się przy ścianach, wklęsły łuk), ściany i dno dostają ciemną, wchłoniętą krawędź; `water.gdshader` robi `1 px` refrakcję tła (`hint_screen_texture`) i dryfujące pyłki.
- Sąsiadujące strefy wody (`WaterZone`) łączone są w pojedyncze wielokąty bez podwójnych linii przecięcia.
