# Architektura techniczna (Godot 4.7 / GDScript — 2D Side-View `320x180`)

Kod podzielony jest na małe, modularne skrypty bez sztywnych ścieżek między węzłami scen. Cała komunikacja między światem, graczem, pogodą i HUD-em przechodzi przez `EventBus`.

## 1. Ustawienia projektu (`project.godot`)
- **Viewport:** `320 x 180`, Window Override: `1280 x 720` (x4 w oknie) lub pełny ekran `1920 x 1080` (x6).
- **Stretch Mode:** `viewport`, **Aspect:** `keep`, **Scale Mode:** `integer`. Przy włączonym płynnym ruchu `SmoothView` przełącza okno na `canvas_items`: świat nadal powstaje w 320×180, ale składany jest w rozdzielczości okna.
- **Klatki:** cel 120 na sekundę (8,3 ms), fizyka 60 Hz z interpolacją. Limit w opcjach (`Settings.frame_rate`).
- **Rendering -> Textures -> Default Texture Filter:** `Nearest`.
- **Rendering -> Environment -> Default Clear Color:** `#080E0B`.
- **Grawitacja:** gracz ma własną (200 px/s², `FeelTuning.gd`), a przedmioty domyślną z projektu (280).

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

Scena główna: `src/world/InfiniteMoss.tscn`. Prawie każdy skrypt ma na górze zdanie, co robi.

| Folder | Co tam jest | Od czego zacząć |
|---|---|---|
| `src/world/` | główna scena, norka i kolonia, tło, niebo suszy | `InfiniteMoss.gd`, `ShelterSpot.gd` |
| `src/world/gen/` | świat z seeda: teren, komory beczułek, Źródło, kamienie rosy | `WorldGen.gd`, `TerrainChunk.gd`, `Stamps.gd` |
| `src/sim/water/` | woda: symulacja i rysowanie | `WaterSim.gd` (autoload) |
| `src/player/` | niesporczak, pędzel, kamera, stany w `states/` | `Player.gd`, `Brush.gd`, `TardigradeSprite.gd` |
| `src/farm/` | kępki glonów i zalążki | `AlgaePatch.gd` |
| `src/interactables/` | jedzenie, cysty, miękkie przeszkody | `ResourceNode.gd` |
| `src/systems/` | zapis, beczułki, domownicy, księga mchu, dziennik gry, pilnowanie klatek (F3), tłumaczenia (`Loc.t`, teksty w `assets/i18n/pl.po`) | `SaveGame.gd`, `Tun.gd`, `FrameWatch.gd` |
| `src/autoload/` | stan gry, pogoda, ustawienia, sygnały, liczby | `GameState.gd`, `WeatherManager.gd`, `EventBus.gd`, `Tuning.gd` |
| `src/resources/tuning/` | wszystkie liczby gry z domyślnymi wartościami | `FeelTuning.gd`, `EconomyTuning.gd`, `WorldTuning.gd`, `ExtrasTuning.gd`, `CoopTuning.gd` |
| `src/feel/` | efekty i odczucia: słuchają sygnałów, nie zmieniają stanu gry | `FeelDirector.gd`, `Moments.gd` |
| `src/audio/` | efekty, tło, muzyka | `Sfx.gd`, `MusicDirector.gd` |
| `src/ui/` | HUD, samouczek (`Tutorial.gd`), noc, karta roku; w `menu/` menu, w `map/` mapa, w `herbarium/` księga mchu i poradnik | `HUD.gd`, `menu/GameMenu.gd` |
| `src/coop/` | gra we dwoje (sekcja 6) | `Coop.gd` |

**Płynny obraz.** `SmoothView.gd` składa trzy obrazki na widok (świat, postać, to, co ją zasłania) z ułamkiem piksela i obsługuje dwa widoki naraz. Nowy węzeł świata dostaje warstwę sam, wyjątek ustawia meta `view_bits`. Barwy (`atmosphere_grade.gdshader`) liczą się na tych małych obrazkach, a winieta to gotowa tekstura: żaden shader czytający ekran nie powinien działać na pełnym oknie.

**Woda na wątku.** Krok `WaterSim` trwa 5–10 ms na osobnym wątku. Kod wołany co klatkę czyta stan sprzed kroku (`_read_v()`, `volume_at`, `can_displace_at`) i nigdy nie woła `_join()`: czekanie na wątek to widoczne zacięcie. Zacięcia mierzy `tools/playtest/LateFrames`.

**Starsze klasy, które zostają:** `MossCrossSection` jest klasą bazową `InfiniteMoss`, a jej scena (ręcznie ułożona mapa z `OrganicMass` i `WaterZone`) służy testom `VerifyMVP` i `VerifyCoreLoop`.

---

## 3. Sygnały (`EventBus.gd`)

Systemy wysyłają sygnały, a HUD, dźwięk i efekty ich słuchają. Pełna lista jest w `src/autoload/EventBus.gd`, a znaczenie tych z kontraktu w [`SPEC.md`](SPEC.md) §17.

---

## 4. Scena gracza (`Player.tscn`)

Niesporczak nie ma klatek animacji. Poza wynika z podłoża i jest liczona co klatkę (ok. 0,5 ms):
- `SurfacePath` obchodzi podłoże promieniami fizyki: ziemia, ściana, kąt, krawędź, spód gałązki.
- `TardigradeSprite` układa na tej linii oś ciała i stawia 8 nóg. Stopa trzyma punkt świata do następnego kroku.
- `TardigradeBody` podaje oś i nogi do shadera, który kładzie na nie ręcznie rysowaną skórę (`tardigrade_skin.png`).

Najważniejsze węzły:

| Węzeł | Rola |
|---|---|
| `VisualRoot/TardigradeSprite` | rysunek i poza |
| `CollisionShape2D`, `TunShape` | ciało zwykłe i zwinięte |
| `WaterDetector`, `ExposureDetector`, `InteractDetector` | wykrywanie wody, osłony i obiektów |
| `InteractionPivot/PierceHitbox` | dźgnięcie |
| `StateMachine` | stany: `Crawl`, `Swim`, `Pierce`, `Curling`, `Tun`, `Timelapse`, `Dehydrated`, `Molt` |

Prędkości, chwyt i pływanie: [`SPEC.md`](SPEC.md) §1, liczby w `FeelTuning.gd`. Chwyt pazurami (`Player.cling_step`) to ruch wzdłuż dowolnej powierzchni; `cling_normal` jest jej normalną, a kapsuła się nie obraca.

---

## 5. Teren (`WorldGen` + `TerrainChunk`)

**Kępka jest skończona**: chunki `-6..5` (`WorldGen.CHUNK_MIN/MAX`), x od −1536 do 1536 px, wszystkie w pamięci, bez wyładowywania. Brzegi zamyka kwarcowa ściana (`EDGE_WALL`).

**Pole gęstości.** `WorldGen.density(x, y, seed)` > 0 oznacza bryłę. Chunk próbkuje siatkę 8 px (`NX=32 × NY=95` komórek) i meshuje ją marching squares. Kolizja to cienkie quady (7 px) wzdłuż konturu.

**Strefy.** `biome_at` zwraca Koronę / Gęstwinę / Podłoże po falującej granicy (progi y ≈ 235 i 485).

**Sieć.** Wnętrze kępki to splot pasm i prześwitów (`net_density`), opis i liczby: [`ART_BIBLE.md`](ART_BIBLE.md) §6. Budowa chunka idzie w 5 etapach, a próbkowanie po 2 kolumny na krok, więc `advance()` trzeba wołać aż do zmiany `stage`.

**Materiały.** `material_at` daje `MAT_SOFT=0`, `MAT_FELT=1` albo `MAT_QUARTZ=2`:
- kwarc: ściana krawędzi i wylosowane całe pasma sieci;
- filc: szum z progiem malejącym z głębokością;
- przy powierzchni i przy spawnie zawsze miękki torf.

Mesh przenosi materiał w `COLOR.g` (filc) i `COLOR.b` (kwarc), a `COLOR.r` to głębia od krawędzi.

**Bloki.** Chunk dzieli się na bloki 8×8 komórek (64 px, `BX=4 × BY=12`). Każdy blok ma własny mesh, ciało kolizji i detale. Edycja przebudowuje tylko dotknięte bloki (`rebuild_dirty`, ~0,75 ms na pociągnięcie). Kształty kolizji siedzą wprost w ciele (`shape_owner_add_shape`), bez węzła na odcinek: inaczej świat ma 12 tysięcy węzłów.

**Pędzel.** `InfiniteMoss.apply_brush(pos, radius, amount, max_mat)`:
- `amount < 0` kopie, `> 0` lepi; zwraca liczbę przełączonych komórek;
- próbki z materiałem twardszym niż `max_mat` są nietykalne, a lepienie zawsze daje miękki torf;
- gęstość jest obcinana do ±30;
- próbki na szwie liczy się po obu stronach tym samym wzorem, więc sąsiednie chunki zostają zgodne.

Edycje są w `TerrainChunk.edits` (indeks → gęstość) i trafiają do zapisu.

**Seed.** Ten sam seed daje ten sam świat. Test: `tools/run_tests.sh Terrain`.

---

## 6. Gra we dwoje

Szczegóły: [`COOP.md`](COOP.md). Zasady dla każdego, kto dopisuje kod:

- Wejście gracza czytaj przez `player.controls`, nigdy przez `Input` wprost.
- Brzuch i zalążek należą do `GameState.acting` (0 = gracz tego ekranu, 1 = drugi). Kod, który działa w imieniu gracza poza jego fizyką, ustawia `acting` i wraca do 0.
- Komunikaty dla HUD wysyłaj przez `player.tell(...)`.
- Zmiany świata robi ten, dla kogo `Coop.owns_world()` jest prawdą. Gość w sieci wysyła prośbę (`Coop.asks`, `Coop.lan.ask_own`).
- Przedmiot z własnym stanem w `GameState` dostaje `sync_from_state()` i grupę `coop_synced`.
- Okna zatrzymują grę przez `Coop.set_paused()`, bo w sieci świat nie może stanąć.
