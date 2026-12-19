# Project: Tardigrade (tytuł roboczy: Kępka)

Przytulna gra eksploracyjno-survivalowa 2D (side-view) w niskiej, grubopikselowej rozdzielczości (`320x180`), osadzona w mikroskali wewnątrz dzikiej, proceduralnie generowanej kępki mchu. Wcielasz się w pękatego, bursztynowego niesporczaka, który przemierza kręte jamy i korzenie, urządza ukrytą norkę i przetrwa cykle suszy, wykorzystując prawdziwą biologię tego gatunku.

## Filary projektu
- **Przyjazny, niski pixel art (`320x180`):** Anatomicznie wierny niesporczak (`32x32 px`, brak oczu, rurkowaty aparat gębowy, 4 pary grubych łapek z tylną parą skierowaną do tyłu) wygląda przytulnie i czytelnie.
- **Dzika, nieskończona natura bez kwadratów:** Główna scena (`src/world/InfiniteMoss.tscn`) generuje proceduralny przekrój kępki mchu na podstawie seeda (chunki, jaskinie, marching squares, domain warp — zero kwadratowych kafli).
- **Prawdziwa biologia jako mechanika:** Nawilżenie wpływa na ruch, zwijanie w beczułkę (`TUN`) chroni przed suszą, a chód opiera się na fali kroków z rytmicznymi impulsami ciała.
- **Miękki survival (cozy, bez frustracji):** Spóźnienie ze zwinięciem wywołuje szok osmotyczny zamiast końca gry, a porwanie przez wiatr otwiera nową część kępki.

## Stack technologiczny
- **Silnik:** Godot 4.7 (`GL Compatibility`, GDScript)
- **Grafika 2D:** Aseprite (źródła `.aseprite` + eksport PNG do `assets/sprites/`) + generatory w `tools/generators/`
- **Język projektu:** dokumentacja po polsku (`docs/`), kod, sceny i zasoby po angielsku (`src/`, `assets/`).

## Struktura repozytorium
```text
├── assets/
│   ├── aseprite_src/   # Źródła Aseprite (tardigrade_32.aseprite, microscope_layers.aseprite)
│   ├── audio/          # Ambience i SFX (.wav)
│   ├── fonts/          # Font pikselowy 8px
│   ├── shaders/        # Shadery terenu, wody, atmosfery, winiety i postaci
│   └── sprites/        # Sprajty gracza, rekwizytów, UI i VFX
├── docs/               # Dokumentacja projektu, research i referencje
├── src/
│   ├── autoload/       # EventBus, GameState, WeatherManager, WebBridge
│   ├── interactables/  # Zasoby, miękkie bariery, miejsca wzrostu
│   ├── player/         # Player, StateMachine, TardigradeSprite i stany ruchu
│   ├── resources/      # Definicje danych (ItemData)
│   ├── ui/             # HUD i nakładka timelapse
│   └── world/          # InfiniteMoss, MossCrossSection, OrganicMass, woda, generator (gen/)
└── tools/
    ├── aseprite/       # Skrypty Lua dla Aseprite
    ├── dev/            # Sceny i skrypty developerskie (zrzuty, nagrania, testy chodu)
    ├── generators/     # Skrypty Python do generowania atlasu i assetów
    ├── tests/          # Testy weryfikacyjne (VerifyMVP.tscn)
    └── web_preview/    # Panel podglądu Web (HTML)
```

## Dokumentacja
- [`docs/CORE_LOOP.md`](docs/CORE_LOOP.md) — **pętla rdzenia** (brzuch → norka → linienie → kolonia → Wielka Susza), liczby ekonomii i plan wdrożenia.
- [`docs/GDD.md`](docs/GDD.md) — pełny projekt mechanik, biologii, pogody, ruchu i pętli rozgrywki.
- [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) — rozdzielczość `320x180`, paleta bursztynu, anatomia sprajtu `32x32 px`, środowisko i HUD.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — konfiguracja Godot, warstwy kolizji, autoloady i maszyna stanów gracza.
- [`docs/WORLDGEN.md`](docs/WORLDGEN.md) — nieskończony generator świata z seeda (chunki, gęstość, marching squares).
- [`docs/MVP_ROADMAP.md`](docs/MVP_ROADMAP.md) — kamienie milowe M1–M4 i lista świadomych cięć.
- [`docs/HABITAT_RESEARCH.md`](docs/HABITAT_RESEARCH.md) — research środowiska niesporczaków i skali świata.
- [`docs/REFERENCES.md`](docs/REFERENCES.md) — biblioteka referencji.
- [`docs/reference/NIESPORCZAK_REFERENCJE.md`](docs/reference/NIESPORCZAK_REFERENCJE.md) — analiza ruchu, anatomii i podogram.

## Sterowanie (MVP)
| Akcja | Klawisz | Opis |
| :--- | :--- | :--- |
| Pełzanie / Chód w wodzie | `A` / `D` (+ `W` / `S` w wodzie) | Powolne pełzanie po korzeniach i stokach; w wodzie ruch w 360° |
| Interakcja | `E` | Zbieranie zasobów, menu norki (linienie), grządka |
| Sztylety (pierce) | `F` lub `LPM` | Wysunięcie sztyletów gębowych |
| Zwijanie w beczułkę | Przytrzymanie `Space` lub `Shift` | Przejście w kryptobiozę (`TUN`) przed suszą |
| Zmysł powrotu (puls) | `Q` | Krótki impuls wskazujący kierunek do aktywnej norki |
| Debug pogody / reset | `F1` / `R` | Przełączenie stanu pogody / reset |

## Uruchomienie i testy
- **Otwórz w Godot 4.7:** główna scena to `res://src/world/InfiniteMoss.tscn`.
- **Weryfikacja MVP (headless):**
  ```bash
  godot --headless --path . res://tools/tests/VerifyMVP.tscn
  godot --headless --path . res://tools/tests/VerifyCoreLoop.tscn
  ```
- **Regeneracja atlasu niesporczaka:**
  ```bash
  python tools/generators/build_tardigrade_atlas.py
  ```
