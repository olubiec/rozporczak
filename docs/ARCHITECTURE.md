# Architektura techniczna (Godot 4.7 / GDScript — 2D Side-View `320x180`)

Kod podzielony jest na małe, modularne skrypty bez sztywnych ścieżek między węzłami scen. Cała komunikacja między światem, graczem, pogodą i HUD-em przechodzi przez `EventBus`.

## 1. Ustawienia projektu (`project.godot`)
- **Viewport:** `320 x 180`, Window Override: `1280 x 720` (x4 w oknie) lub pełny ekran `1920 x 1080` (x6).
- **Stretch Mode:** `viewport`, **Aspect:** `keep`, **Scale Mode:** `integer`. Przy włączonym płynnym ruchu `SmoothView` przełącza okno na `canvas_items`: świat nadal powstaje w 320×180, ale składany jest w rozdzielczości okna.
- **Klatki:** cel 120 na sekundę (8,3 ms), fizyka 60 Hz z interpolacją. Limit w opcjach (`Settings.frame_rate`).
- **Rendering -> Textures -> Default Texture Filter:** `Nearest`.
- **Rendering -> Environment -> Default Clear Color:** `#080E0B`.
- **Physics 2D -> Default Gravity:** `280.0` (skalibrowana pod skalę `320x180` i mikroskopową lekkość).

### Warstwy kolizji (Physics Layers 2D)
| Numer warstwy | Nazwa | Przeznaczenie |
| :--- | :--- | :--- |
| Layer 1 | `WorldSolid` | Bloki kolizji terenu (`TerrainChunk`, `StaticBody2D` na blok 64 px) |
| Layer 2 | `Player` | `CharacterBody2D` niesporczaka |
| Layer 3 | `WaterZone` | Organiczne kieszenie i krople wody (`Area2D`) |
| Layer 4 | `Interactable` | Zasoby (`Pollen`, `Algae`), `SoftBarrier`, `GrowSpot`, `ShelterSpot` |
| Layer 5 | `ExposureZone` | Strefy ekspozycji na słońce i wiatr (`SHELTERED`, `PARTIAL`, `EXPOSED`) |

---

## 2. Mapa kodu

| Ścieżka | Rola |
|---|---|
| `src/world/InfiniteMoss.tscn/.gd` | Główna scena: buduje chunki kępki, kamera, `apply_brush`, `density_at`, `material_at` |
| `src/world/SmoothView.gd` | Płynny obraz: trzy obrazki na widok (świat, postać, to co ją zasłania) składane z ułamkiem piksela; obsługuje dwa widoki naraz. Nowy węzeł świata dostaje warstwę sam, wyjątek ustawia meta `view_bits` |
| `src/world/gen/WorldGen.gd` | Funkcje świata z seeda: `density`, `material_at`, `biome_at`, granice kępki |
| `src/world/gen/TerrainChunk.gd` | Chunk 256×760 px: próbki gęstości i materiału, marching squares, bloki, pędzel, `edits` |
| `src/world/gen/TerrainDetailer.gd` | Detale na krawędziach (fyloidy, ryzoidy, kamyki) |
| `assets/shaders/organic_moss_world.gdshader` | Shader terenu: strefy, materiały (filc, kwarc), głębia od krawędzi |
| `src/player/` | Gracz i maszyna stanów |
| `src/autoload/` | `EventBus`, `GameState`, `WeatherManager`, `Juice`, `InputPrompts`, `WebBridge` |
| `src/ui/` | HUD, nakładka przeskoku |
| `tools/tests/` | Testy headless (`Verify*.tscn`) |

Kod starej pętli przeznaczony do wymiany: patrz [`ROADMAP.md`](ROADMAP.md#porządki-w-kodzie-przy-okazji-etapów-12).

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

## 4. Scena gracza (`Player.tscn`)

Niesporczak nie ma klatek animacji. Poza wynika z podłoża i jest liczona co klatkę (ok. 0,5 ms):
- `SurfacePath` obchodzi podłoże promieniami fizyki: ziemia, ściana, kąt, krawędź, spód gałązki.
- `TardigradeSprite` układa na tej linii oś ciała i stawia 8 nóg. Stopa trzyma punkt świata do następnego kroku.
- `TardigradeBody` podaje oś i nogi do shadera, który kładzie na nie ręcznie rysowaną skórę (`tardigrade_skin.png`).

```text
Player (CharacterBody2D) [Player.gd]
├── VisualRoot (Node2D)               # kąt podłoża (kursor, pływanie)
│   └── TardigradeSprite              # poza; VisualPivot cofa obrót i stoi na pełnym pikselu
│       └── VisualPivot: BackLoad (minerały), Body (shader), BellyOrbs (kęsy)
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
  - `crawl_speed = 22.0 px/s` (spokojne, przytulne tempo mikroskali).
  - Chwyt pazurami (`Player.cling_step`): ruch wzdłuż dowolnej powierzchni, `cling_normal` to jej normalna. Kapsuła się nie obraca.
- **Chodzenie w wodzie (`SwimState`):**
  - Gdy `WaterGripDetector` nie dotyka żadnej bryły `WorldSolid`: prędkość `swim_drift_speed = 22.0 px/s`, niskie przyspieszenie i miękki dryf (niezdarne wiosłowanie w otwartej toni).
  - Gdy `WaterGripDetector` wykrywa ścianę/korzeń w zasięgu łapek: prędkość `swim_grip_speed = 38.0 px/s`, wysokie przyspieszenie i pewna kontrola 360° (chwytanie roślin pazurkami).
  - Przy wychodzeniu z `WaterZone` na ląd: `surface_tension_delay = 0.22 s` oporu na granicy tafli.
- **Kamera (`Camera2D`):**
  - Płynne śledzenie (`position_smoothing_enabled = true`) + twarde granice `limit_left/right/top/bottom` ustawione na `WorldGen.X_MIN/X_MAX` (nigdy nie widać pustki poza mapą).

---

## 5. Teren (`WorldGen` + `TerrainChunk`)

**Kępka jest skończona**: chunki `-6..5` (`WorldGen.CHUNK_MIN/MAX`), x od −1536 do 1536 px, wszystkie w pamięci, bez wyładowywania. Brzegi zamyka kwarcowa ściana (`EDGE_WALL`).

**Pole gęstości.** `WorldGen.density(x, y, seed)` > 0 oznacza bryłę. Chunk próbkuje siatkę 8 px (`NX=32 × NY=95` komórek) i meshuje ją marching squares. Kolizja to cienkie quady (7 px) wzdłuż konturu.

**Strefy.** `biome_at` zwraca Koronę / Gęstwinę / Podłoże po falującej granicy (progi y ≈ 235 i 485).

**Sieć.** Wnętrze kępki to splot pasm i prześwitów (`net_density`), opis i liczby: [`WORLD_REDESIGN.md`](WORLD_REDESIGN.md), część II. Budowa chunka idzie w 5 etapach, a próbkowanie po 2 kolumny na krok, więc `advance()` trzeba wołać aż do zmiany `stage`.

**Materiały.** `material_at` daje `MAT_SOFT=0`, `MAT_FELT=1` albo `MAT_QUARTZ=2`:
- kwarc: ściana krawędzi i wylosowane całe pasma sieci;
- filc: szum z progiem malejącym z głębokością;
- przy powierzchni i przy spawnie zawsze miękki torf.

Mesh przenosi materiał w `COLOR.g` (filc) i `COLOR.b` (kwarc), a `COLOR.r` to głębia od krawędzi.

**Bloki.** Chunk dzieli się na bloki 8×8 komórek (64 px, `BX=4 × BY=12`). Każdy blok ma własny mesh, ciało kolizji i detale. Edycja przebudowuje tylko dotknięte bloki (`rebuild_dirty`, ~0,75 ms na pociągnięcie).

**Pędzel.** `InfiniteMoss.apply_brush(pos, radius, amount, max_mat)`:
- `amount < 0` kopie, `> 0` lepi; zwraca liczbę przełączonych komórek;
- próbki z materiałem twardszym niż `max_mat` są nietykalne, a lepienie zawsze daje miękki torf;
- gęstość jest obcinana do ±30;
- próbki na szwie liczy się po obu stronach tym samym wzorem, więc sąsiednie chunki zostają zgodne.

Edycje są w `TerrainChunk.edits` (indeks → gęstość) i posłużą do zapisu (etap 2).

**Seed.** Ten sam seed daje ten sam świat. Test: `godot --headless --path . res://tools/tests/VerifyTerrain.tscn`.

---

## 6. Gra we dwoje

Szczegóły: [`COOP.md`](COOP.md). Zasady dla każdego, kto dopisuje kod:

- Wejście gracza czytaj przez `player.controls`, nigdy przez `Input` wprost.
- Brzuch i zalążek należą do `GameState.acting` (0 = gracz tego ekranu, 1 = drugi). Kod, który działa w imieniu gracza poza jego fizyką, ustawia `acting` i wraca do 0.
- Komunikaty dla HUD wysyłaj przez `player.tell(...)`.
- Zmiany świata robi ten, dla kogo `Coop.owns_world()` jest prawdą. Gość w sieci wysyła prośbę (`Coop.asks`, `Coop.lan.ask_own`).
- Przedmiot z własnym stanem w `GameState` dostaje `sync_from_state()` i grupę `coop_synced`.
- Okna zatrzymują grę przez `Coop.set_paused()`, bo w sieci świat nie może stanąć.
