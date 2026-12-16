# Architektura techniczna (Godot 4.3+ / GDScript — 2D Side-View)

## 1. Ustawienia projektu (`project.godot`)
- **Główna scena:** `res://src/world/MossCrossSection.tscn`
- **Viewport:** `480 x 270`, Window Override: `1280 x 720`, Stretch Mode: `viewport`, Scale Mode: `integer`.
- **Default Texture Filter:** `Nearest` (`0`).
- **Default Clear Color:** `#080E0B`.
- **Physics 2D -> Default Gravity:** `420.0`.
- **Player `CharacterBody2D`:** `MOTION_MODE_GROUNDED`, `floor_max_angle = deg_to_rad(62.0)`, `floor_snap_length = 8.0`, `floor_constant_speed = true`.

### Warstwy kolizji (Physics Layers 2D)
| Numer warstwy | Nazwa | Przeznaczenie |
| :--- | :--- | :--- |
| Layer 1 | `WorldSolid` | Organiczne bryły ziemi/korzeni (`OrganicMass`), bariery `SoftBarrier` |
| Layer 2 | `Player` | Niesporczak (`CharacterBody2D`, koło kolizji u podstawy łapek) |
| Layer 3 | `WaterZone` | Krzywe kieszenie i krople wody (`Area2D` + `CollisionPolygon2D`) |
| Layer 4 | `Interactable` | `ResourceNode`, `SoftBarrier/HitArea`, `GrowSpot`, `ShelterSpot` |
| Layer 5 | `ExposureZone` | Strefy ekspozycji (`SHELTERED`, `PARTIAL`, `EXPOSED`) + warstwa |
| Layer 6 | `StrataPassage` | Opcjonalne markery przejść między warstwami |

---

## 2. Struktura kluczowych scen i skryptów

```text
src/
├── autoload/
│   ├── EventBus.gd            # Globalna szyna sygnałów
│   ├── GameState.gd           # Aktywna baza, ekwipunek, prześwit brzucha, warstwa
│   └── WeatherManager.gd      # Cykl HUMID -> DRYING_WARNING -> DROUGHT + Timelapse
├── player/
│   ├── Player.tscn / .gd      # Kontroler grounded + pływanie, Camera2D z limitami mapy, 32x24 SpriteFrames
│   ├── StateMachine.gd        # FSM oparty na węzłach
│   └── states/
│       ├── CrawlState.gd      # Ruch po stokach + płynny obrót wizualny do floor_normal (±55°)
│       ├── SwimState.gd       # Pływanie 360° (grawitacja = 0) + 0.22 s oporu przy wyjściu
│       ├── PierceState.gd
│       ├── CurlingState.gd
│       ├── TunState.gd
│       ├── TimelapseState.gd
│       └── DehydratedState.gd
├── world/
│   ├── MossCrossSection.tscn / .gd  # Główna scena 5-warstwowego przekroju kępki mchu
│   ├── OrganicMass.tscn / .gd       # @tool generator wygładzonej bryły z szumem + krawędzie mchu/korzonków
│   ├── WaterZone.tscn / .gd         # Organiczna kieszeń wody (Polygon2D + menisk Line2D + światło)
│   ├── ExposureZone.tscn / .gd
│   ├── ShelterSpot.tscn / .gd       # Naturalna wnęka pod korzeniem z GlowSpore (bez sztucznych lamp)
│   ├── GlowSpore.tscn / .gd         # Świecący grzybek (bursztynowy lub turkusowy)
│   └── WindDropPoint.tscn / .gd     # Punkt lądowania po porwaniu przez wiatr
├── interactables/
│   ├── SoftBarrier.tscn / .gd
│   ├── ResourceNode.tscn / .gd
│   └── GrowSpot.tscn / .gd
└── ui/
    ├── HUD.tscn / .gd               # Kompaktowy drewniany HUD z fontem pixel_8px.fnt
    └── TimelapseOverlay.tscn / .gd
```

---

## 3. System terenu `OrganicMass` i wody `WaterZone`
- **`OrganicMass.gd` (`@tool`):** Przyjmuje `PackedVector2Array` (`control_points`), wymusza orientację zgodną z ruchem wskazówek zegara, dzieli pętlę splajnem Catmull-Rom co ~7 px, deformuje wierzchołki deterministycznym `FastNoiseLite` wzdłuż normalnych (z łagodzeniem górnych krawędzi pod płynny ruch), generuje `Polygon2D` (z `organic_moss_earth.gdshader` w World-Space) i dopasowany `CollisionPolygon2D`. Wzdłuż obwodu procedurowo tworzy w `EdgeDetails`:
  - **Góra (`normal.y < -0.35`):** wielowarstwowy pas mchu + pikselowe kępki i listki (`#2D5935`, `#4E8A48`, `#84BD58`).
  - **Dół (`normal.y > 0.35`):** linia cienia + zwisające cienkie chwytniki i korzonki.
  - **Boki:** poszarpana krawędź ziemi z drobnymi korzonkami.
- **`WaterZone.gd` (`@tool`):** Tworzy wygładzony wielokąt wody dla `CollisionPolygon2D` i `Polygon2D` (`water.gdshader` z pikselową kwantyzacją świata), rysuje jasny pikselowy menisk `#C7F7FA` na górnych/bocznych brzegach oraz skalowane `PointLight2D`.

---

## 4. Warstwy w `MossCrossSection.tscn`
1. `BackParallax` (`Parallax2D`, `scroll_scale = (0.35, 0.35)`, `z_index = -30`): ciemne tło leśne + sylwetki mchu + snopy światła.
2. `InaccessibleDepth` (`Node2D`, `z_index = -10`): niedostępne, niekolizyjne masy korzeni, ślepych szczelin i wiszących kropel w tle.
3. `Terrain` + `Gameplay` (`z_index = 0`): kolizyjne bryły `OrganicMass`, naturalna norka startowa pod łukiem korzenia, trasy Korony / Gęstwiny / Podłoża, `Player`, `GlowSpore`, `ResourceNode`, `SoftBarrier`, `GrowSpot`, `ShelterSpot`.
4. `WaterLayer` (`z_index = 6`): wszystkie kieszenie i pionowe kominy `WaterZone`.
5. `ForeParallax` (`Parallax2D`, `scroll_scale = (1.2, 1.15)`, `z_index = 20`): pierwszoplanowe liście i łodygi mchu w rogach kadru.
6. `AtmosphereLayer` (`layer = 40`) & `HUD` (`layer = 50`) & `TransitionLayer` (`layer = 60`).
