# Mossbear (Rozporczak)

Przytulna gra 2D w mikroskali: niesporczak w kępce mchu. Glony rosną tylko tam, gdzie jest mokro, więc farmę budujesz, prowadząc wodę: kopiesz rynny i lepisz tamy. Dzień trwa 5 minut, wieczorem trzeba zdążyć do norki, a co kilka dni przychodzi Wielka Susza.

**Stan:** MVP jest gotowe do testu na graczach. Gra we dwoje (jeden ekran i sieć lokalna) to działający prototyp. Co dalej: [`docs/TASKS.md`](docs/TASKS.md).

## Uruchomienie

1. Otwórz folder w **Godot 4.7** i naciśnij F5.
2. Testy: `tools/run_tests.sh` (wszystkie) albo `tools/run_tests.sh Save Menu` (wybrane). Inny plik Godota: `GODOT=/ścieżka/do/godot tools/run_tests.sh`. Te same testy uruchamia GitHub po każdym wypchnięciu zmian.
3. Eksport (Windows, Linux, przeglądarka): presety są w `export_presets.cfg`.

## Sterowanie

| Akcja | Klawiatura i mysz | Pad (PlayStation) |
|---|---|---|
| Ruch, pływanie | `A` `D` `W` `S` lub strzałki | lewa gałka, krzyżak |
| Wspinanie po ścianie i suficie | trzymaj `W` przy ścianie, `S` puszcza | gałka w górę / w dół |
| Celowanie pędzlem | mysz | prawa gałka |
| Kopanie / lepienie | lewy / prawy przycisk myszy | R2 / L2 |
| Zmiana materiału do lepienia | `Tab`, kółko myszy | R3 |
| Interakcja (jedz, sadź, norka) | `E` | × |
| Dźgnięcie | `F` | □, R1 |
| Zwinięcie w kulkę, sen | `Space`, `Shift` | ○, L1 |
| Kierunek do norki | `Q` | △ |
| Mapa | `M` | Select |
| Pauza | `Esc` | Start |
| Pełny ekran | `F11` | |

Jak grać, krok po kroku: [`docs/PORADNIK.md`](docs/PORADNIK.md). Klawisze można zmienić w opcjach. Gra we dwoje: pauza → **Two players** (opis: [`docs/COOP.md`](docs/COOP.md)).

## Co gdzie leży

| Folder | Zawartość |
|---|---|
| `src/` | kod i sceny gry, scena główna: `src/world/InfiniteMoss.tscn` |
| `data/tuning/` | nadpisania liczb gry (domyślne wartości są w `src/resources/tuning/*.gd`) |
| `assets/` | grafika, dźwięk, shadery, czcionka |
| `docs/` | dokumentacja, spis: [`docs/README.md`](docs/README.md) |
| `tools/` | testy, generatory grafiki, pomiary, spis: [`tools/README.md`](tools/README.md) |
| [`_archiwum/`](_archiwum/README.md) | **stare rzeczy**: poprzednie wersje grafiki, koncepty, plany; materiał do treści i marketingu |

Mapa kodu, folder po folderze: [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). Zasady dla agentów AI: [`AGENTS.md`](AGENTS.md).
