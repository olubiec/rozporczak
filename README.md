# Mossbear

*(wcześniej: Rozporczak)*

Przytulna gra 2D (side-view, `320x180`) w mikroskali: niesporczak w skończonej, proceduralnej kępce mchu. Hak to **utrzymanie**: glony rosną tylko tam, gdzie jest wilgotno, więc farmę budujesz, prowadząc wodę pędzlem (kopanie i lepienie). Dzień trwa ~5 minut, susza oznacza sen, a progres to trzy uśpione beczułki i Wielka Susza na koniec roku.

## Filary projektu
- **Farma = hydraulika:** woda jest jedynym prawdziwym limitem farmy.
- **Fizyka z regułami:** pędzel przenosi masę, kwarc jest niezniszczalny, filc wymaga Sztyletów II, a niesporczak nie skacze.
- **Organiczny świat z seeda:** strefy Korona → Gęstwina → Podłoże, trzy materiały, zero kwadratowych kafli.
- **Miękka kara:** nic nie kasuje bazy; zaskoczenie suszą kosztuje brzuch i czas.

## Stack technologiczny
- **Silnik:** Godot 4.7 (`GL Compatibility`, GDScript)
- **Grafika 2D:** Aseprite (źródła `.aseprite` + eksport PNG do `assets/sprites/`) + generatory w `tools/generators/`
- **Język projektu:** dokumentacja po polsku (`docs/`), kod, sceny i zasoby po angielsku (`src/`, `assets/`).

## Struktura repozytorium
```text
├── assets/
│   ├── aseprite_src/   # Źródła Aseprite (tardigrade_32.aseprite = stary wygląd, microscope_layers.aseprite)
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
│   ├── ui/             # HUD, norka, timelapse i menu gry (menu/)
│   └── world/          # InfiniteMoss, MossCrossSection, OrganicMass, woda, generator (gen/)
└── tools/
    ├── aseprite/       # Skrypty Lua dla Aseprite
    ├── dev/            # Sceny i skrypty developerskie (zrzuty, nagrania, testy chodu)
    ├── generators/     # Skrypty Python do generowania atlasu i assetów
    ├── tests/          # Testy headless (Verify*.tscn)
    └── web_preview/    # Panel podglądu Web (HTML)
```

## Dokumentacja
- [`docs/VISION.md`](docs/VISION.md) — **wizja MVP**: świat, fizyka, glony, ekonomia, dzień, mapa, progres.
- [`docs/LOOPS.md`](docs/LOOPS.md) — **pętle 30 s / 5 min / 1 h**, ryzyka nudy, exploity i wytyczne W1–W11.
- [`docs/ROADMAP.md`](docs/ROADMAP.md) — etapy 0–4 z kryteriami odbioru i porządki w kodzie.
- [`docs/SPEC.md`](docs/SPEC.md) — **twarda specyfikacja** MVP i Vertical Slice: reguły, liczby, przypadki brzegowe, kontrakt zdarzeń.
- [`docs/TASKS.md`](docs/TASKS.md) — podział zadań: Claude (feel, fizyka) i Anti-Gravity (systemy, UI, grafika, dźwięk); zasady agenta w [`AGENTS.md`](AGENTS.md).
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — ustawienia Godot, mapa kodu, gracz, teren (chunki, materiały, bloki, pędzel).
- [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) — styl, paleta, sprajt `32x32`, czytelność materiałów.
- [`docs/HABITAT_RESEARCH.md`](docs/HABITAT_RESEARCH.md), [`docs/REFERENCES.md`](docs/REFERENCES.md), [`docs/reference/`](docs/reference/) — research i referencje.
- [`docs/WORLD_REDESIGN.md`](docs/WORLD_REDESIGN.md) — koncept i plan przebudowy wyglądu świata.

## Sterowanie (obecny build; zmieni się w etapie 1)
| Akcja | Klawisz | Opis |
| :--- | :--- | :--- |
| Pełzanie / Chód w wodzie | `A` / `D` (+ `W` / `S` w wodzie) | Powolne pełzanie po korzeniach i stokach; w wodzie ruch w 360° |
| Wspinaczka | przytrzymaj `W` przy ścianie | Idzie po ścianie, przez kąt i dalej **do góry nogami**. Bez klawiszy wisi na pazurach |
| Puszczenie chwytu | `S` pod sufitem, klawisz od ściany na ścianie | Spada na nogi |
| Zejście za krawędź | `S` na krawędzi | Schodzi po boku gałązki |
| Interakcja | `E` | Zbieranie zasobów, menu norki (linienie), grządka |
| Sztylety (pierce) | `F` lub `LPM` | Wysunięcie sztyletów gębowych |
| Zwijanie w beczułkę | Przytrzymanie `Space` lub `Shift` | Przejście w kryptobiozę (`TUN`) przed suszą |
| Zmysł powrotu (puls) | `Q` | Krótki impuls wskazujący kierunek do aktywnej norki |
| Pauza | `Esc` / Start | Pauza, opcje, nowa kępka, ekran tytułowy |
| Debug pogody / reset | `F1` / `R` | Przełączenie stanu pogody / reset |

## Uruchomienie i testy
- **Otwórz w Godot 4.7:** główna scena to `res://src/world/InfiniteMoss.tscn`.
- **Weryfikacja MVP (headless):**
  ```bash
  godot --headless --path . res://tools/tests/VerifyTerrain.tscn
  godot --headless --path . res://tools/tests/VerifyMVP.tscn
  godot --headless --path . res://tools/tests/VerifyFixes.tscn
  godot --headless --path . res://tools/tests/VerifyCoreLoop.tscn
  godot --headless --path . res://tools/tests/VerifyMenu.tscn
  godot --headless --path . res://tools/tests/VerifyTardigrade.tscn
  ```
- **Arkusz niesporczaka do menu i norki** (postać gracza rysuje na żywo `assets/shaders/tardigrade_body.gdshader`):
  ```bash
  godot --path . res://tools/generators/BakeTardigradeSheet.tscn
  ```
