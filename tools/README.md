# Narzędzia

Każdy skrypt ma na górze opis i gotową komendę. `godot` to Godot 4.7.

| Folder / plik | Do czego |
|---|---|
| `run_tests.sh` | uruchamia testy z `tests/` |
| `tests/` | testy automatyczne, jeden `Verify*.tscn` na temat |
| `playtest/` | `PlaytestBot` gra sam, `PerfBench` mierzy czas klatki, `LateFrames` łapie zacięcia w prawdziwym tempie, `GpuBench` mierzy obraz, `Soak` długą grę, `FilmTour` liczy błonę wody tam, gdzie jej być nie powinno, `WaveTour` liczy słupki spokojnej wody, które falują, `MoveFuzz` szuka miejsc, w których można utknąć |
| `sim/` | `EconomySim`: symulacja ekonomii na wiele dni |
| `generators/` | tworzą grafikę w `assets/`; obrazków z generatora nie poprawiaj ręcznie |
| `dev/` | zrzuty, nagrania i pomiary świata |
| `check_audio.sh` | których dźwięków z `docs/AUDIO_SPEC.md` jeszcze brakuje i czy format jest dobry |
| `web_preview/` | strona do testów wersji przeglądarkowej |

## `generators/`

| Skrypt | Tworzy |
|---|---|
| `build_tardigrade_skin.py`, potem `BakeTardigradeSheet.tscn` | skórę niesporczaka i arkusz do menu |
| `build_tardigrade_baby.py` | młode |
| `build_micro_props.py`, `build_core_loop_props.py`, `build_glow_mycelium.py` | jedzenie, norkę, cystę, grzybnię |
| `build_ui_kit.py` (używa `ui_wood.py`), potem `build_ui_theme.gd` | interfejs i motyw |
| `generate_pixel_font.py` | czcionkę |
| `generate_assets.py` | przeszkodę, strzałkę, ikony przycisków i zapasowe dźwięki `.wav` |

## `dev/`

| Skrypt | Do czego |
|---|---|
| `Shot`, `DryShots`, `UiShots` | zrzuty świata, suszy i interfejsu |
| `BodyShots`, `TardigradeShots`, `TardigradePoses`, `RecordTardigrade` | wygląd i ruch niesporczaka |
| `RecordShowcase` | pasy mapy i klipy marszu dla jednego seeda |
| `ChunkCost`, `measure_voids.gd`, `slope_stats.gd`, `world_preview.gd` | koszt i kształt generowanego świata |
