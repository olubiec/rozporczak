# TASKS: podział pracy

Dwóch wykonawców, jasne granice:

| Kto | Odpowiada za | Prefiks zadań |
|---|---|---|
| **Claude** | **Feel i przyjemność gry**: ruch, fizyka, pędzel, symulacja wody, kamera, juice, timing dźwięku, strojenie ekonomii, testy frajdy. Na koniec każdego etapu przegląd feelu cudzych funkcji | `C-xx` |
| **Anti-Gravity** | **Wszystko inne**: systemy gry (glony, ekonomia, dzień, sen, zapis, beczułki, domownicy, rok), UI i mapa, stemple w generatorze, grafika, pliki audio, menu, porządki w kodzie, testy systemów, eksport | `AG-xx` |

Co ma działać i jak, w tym przypadki brzegowe: [`SPEC.md`](SPEC.md). Numery `M#-E#` odnoszą się do niej.

**Zadania dla Anti-Gravity są w sekcji [Anti-Gravity](#anti-gravity) poniżej.** Zasady pracy dla agenta są w [`/AGENTS.md`](../AGENTS.md).

---

## Kontrakt

Granica, która pozwala pracować równolegle bez kolizji.

### Własność katalogów

| Ścieżka | Właściciel | Uwagi |
|---|---|---|
| `src/player/` | Claude | ruch, pędzel (`Brush.gd`, `BrushCursor.gd`), kamera |
| `src/sim/water/` | Claude | symulacja wody, wilgoć, renderer wody |
| `src/feel/` | Claude | `FeelDirector.gd`, słucha EventBus i dokłada juice |
| `src/autoload/Juice.gd` | Claude | |
| `assets/shaders/` | Claude | AG może dodać nowy shader UI, nie zmienia istniejących |
| `data/tuning/feel.tres`, `data/tuning/economy.tres` | Claude | AG **czyta**, nie zmienia |
| `src/world/gen/` (teren, `WorldGen`, `TerrainChunk`, `TerrainDetailer`) i `src/world/InfiniteMoss.*` | Claude | AG dodaje stemple przez `Stamps.gd` i jeden hook w `WorldGen.density` (AG-09). W porządkach (AG-01, AG-08) AG może usuwać tu odwołania do kasowanych plików, nic więcej |
| `src/farm/`, `src/systems/`, `src/ui/` | Anti-Gravity | |
| `src/world/` (poza `gen/`) | Anti-Gravity | |
| `src/autoload/` (poza `Juice.gd`) | Anti-Gravity | `EventBus.gd`: sygnały dodaje każdy, zgodnie z SPEC §17 |
| `data/tuning/world.tres`, `data/stamps/` | Anti-Gravity | |
| `assets/sprites/`, `assets/audio/`, `assets/fonts/` | Anti-Gravity | Claude może podmieniać tymczasowe dźwięki do czasu dostawy |
| `tools/tests/` | wspólne | każdy pisze testy swoich systemów; nie usuwa cudzych |

### Zasady styku

1. **Zero liczb na sztywno.** Każda liczba z SPEC jest czytana z `Tuning.feel`, `Tuning.economy` albo `Tuning.world`. Autoload `Tuning` powstaje w C-00.
2. **Systemy emitują, feel słucha** (SPEC §17). AG nie woła `Juice.*` ani `camera_shake` bezpośrednio. Claude nie zmienia stanu gry w warstwie feelu.
3. **API wody** (C-03) jest jedynym sposobem dotykania wody przez systemy:
   - `WaterSim.add_rain(volume)`
   - `WaterSim.add_source(cell, rate)`
   - `WaterSim.volume_in_rect(rect)`
   - `WaterSim.is_moist(world_pos)`
   - `WaterSim.settle(max_ms)`
   - `WaterSim.serialize()` / `deserialize()`
4. **API pędzla i terenu:**
   - `InfiniteMoss.apply_brush(...)`, `InfiniteMoss.material_at(pos)`;
   - `InfiniteMoss.lock_region(rect, reason)` / `unlock_region(id)`, dodane w C-02 na potrzeby skorup stempli (AG-09).
5. **Bramka feelu:** funkcja AG jest „Done”, gdy przejdą jej testy **i** Claude wykona przegląd feelu (C-11). Przegląd może dodać zadanie `C-xx` (feel) albo wrócić zadanie `AG-xx` z listą poprawek.
6. Status zadań aktualizujemy w tym pliku: `[ ]` → `[~]` (w toku) → `[x]`.

---

## Claude: feel, fizyka, przyjemność

Kolejność jest kolejnością wykonania. Etap = etap z [`ROADMAP.md`](ROADMAP.md).

- [x] **C-00 Kontrakt** (start etapu 1, blokuje AG)
  - Gotowe: `Tuning.feel/economy/world`, sygnały §17 w `EventBus.gd`, test `VerifyContract.tscn`. Pole µg kończy się na `_t` (dziesiąte).
  - `src/resources/tuning/{FeelTuning,EconomyTuning,WorldTuning}.gd`, `data/tuning/*.tres` z liczbami z SPEC, autoload `Tuning`.
  - Sygnały z SPEC §17 w `EventBus.gd`.
- [ ] **C-01 Ruch** (etap 1, SPEC §1)
  - Strojenie `Player.gd` i stanów: limit 62°, chwyt, ściśnięcie w szczelinie (M1-E2), lądowanie (M1-E1), wypychanie (M1-E3), stabilność przy przebudowie bloku (M1-E4), przejście ląd–woda (M1-E6), prąd (M1-E7), ciężar grudek.
  - Test `tools/tests/verify_movement.gd`.
- [ ] **C-02 Pędzel** (etap 1, SPEC §2–3)
  - `src/player/Brush.gd`, `BrushCursor.gd`: celowanie mysz i pad, zasięg, pociągnięcia, udźwig, zsyp (M2-E1), odmowy jednym językiem (M15-E1), opór materiałów (tempo, dźwięk, odbicie od kwarcu), `lock_region`.
  - Grudki na grzbiecie (rysowane proceduralnie do czasu sprajtów AG-12).
  - Test `verify_brush.gd`: M2-E1…E9.
- [x] **C-03 Woda** (etap 1, SPEC §4–5)
  - Gotowe: autoload `WaterSim` (`src/sim/water/WaterSim.gd`), `WaterRenderer.gd`, `water_cells.gdshader`, test `VerifyWater.tscn` (30 asercji).
  - Dla AG: `add_rain(objętość na kolumnę)`, `add_source(komórka, na minutę)`, `volume_in_rect`, `is_moist` (stan bieżący), `was_moist_today` + `end_day()` (odrost w nocy, M5-E2), `settle()`, `serialize/deserialize`. Parowanie włącza `WaterSim.evaporation_mult` (1 w Wysychaniu, × `wind_evap_mult` przy wietrze).
  - Debug w grze: F7 deszcz, F8 settle, F9 parowanie, F10 pędzel myszą (LPM kopie, PPM lepi), do czasu C-02.
  - `src/sim/water/WaterSim.gd`, `WaterRenderer.gd`, `assets/shaders/water_cells.gdshader`: spływ, wyrównywanie, wsiąkanie, parowanie, zamrażanie chunków, `settle()`, wilgoć.
  - Przebicie tamy ≤ 1 s (M4-E3).
  - Test `verify_water.gd`: zachowanie objętości (M4-E1), oscylacje, wodospad, `settle` vs na żywo (M9-E6), wydajność.
- [ ] **C-04 Ubite ścieżki** (etap 1, M1-E9): bit w danych chunka, bonus 1,5×, subtelny ślad na terenie.
- [ ] **C-05 Warstwa feelu** (etap 1, rośnie z każdym etapem)
  - `src/feel/FeelDirector.gd` podpięty pod sygnały §17. Dla każdego: dźwięk, cząstki, hitstop, drganie kamery.
  - Limity drgań i błysków, żeby nie męczyły.
- [ ] **C-06 Skubanie: dotyk** (etap 1, po AG-02)
  - Kadencja kęsu, drgnięcie i kurczenie kępki (shader deformacji `algae_shrink.gdshader`), zabarwienie brzucha, prezentacja wyboru zalążka bez okienek.
- [ ] **C-07 Kamera** (etap 1): look-ahead w stronę kursora pędzla, płynne opadanie w wykop (M2-E8), limity świata, przejście do mapy (etap 3).
- [ ] **C-08 Dźwięk: miks i timing** (etap 1–2)
  - Dźwięk w 1 klatce, wariacje ±6%, limit 3 instancji, ducking ambience przy wodzie.
  - Dźwięki tymczasowe syntezowane do czasu AG-13.
- [ ] **C-09 Test frajdy 3 min** (koniec etapu 1)
  - Protokół i metryki (LOOPS), nagranie przebiegu, lista poprawek feelu.
- [ ] **C-10 Symulator ekonomii** (etap 2)
  - `tools/sim/economy_sim.gd` headless: 12 dni różnymi strategiami (spam snu, tylko dzikie, siedzenie w domu, optymalna farma).
  - Sprawdza M9-E1, M11-E2 i W1; stroi `economy.tres`.
- [ ] **C-11 Przegląd feelu** (koniec każdego etapu): każde zadanie AG z bramki feelu, z listą poprawek.
- [ ] **C-12 Momenty** (etap 2–4), choreografia chwil, które mają zostać w pamięci:
  - pierwsza woda w moim kanale;
  - pierwszy odrost (raport nocy jako mała animacja, nie tabela);
  - przebudzenie beczułki;
  - odetkanie Źródła;
  - koniec Wielkiej Suszy.
- [ ] **C-13 Sen i przeskok** (etap 2): przejście zwijania i nocy, zasłonięcie `settle()`, pobudka. Ma trwać ≤ 3 s i dawać ulgę, nie ładowanie.

---

## Anti-Gravity

**Tu są wszystkie zadania dla Anti-Gravity.** Każde ma pliki, zależności i warunek ukończenia. Liczby zawsze z `Tuning` (kontrakt, zasada 1). Przypadki brzegowe z SPEC są częścią warunku ukończenia: każdy `M#-E#` danego systemu ma asercję w teście.

### Etap 1

- [ ] **AG-01 Porządki, część 1** (po C-00)
  - Usunąć `src/world/MossCrossSection.*`, `src/world/OrganicMass.*` (najpierw odpiąć od `TerrainDetailer`), `tools/build_moss_cross_section.gd`, `tools/BuildMoss.tscn`.
  - Przepisać `tools/tests/verify_mvp.gd` na scenę `InfiniteMoss`.
  - Usunąć `GrowSpot.*` i `SoftBarrier.*` po AG-02.
  - Gotowe, gdy: wszystkie testy przechodzą i nic nie odwołuje się do usuniętych plików (`grep`).
- [ ] **AG-02 Glony: system** (SPEC §6, po C-00)
  - `src/farm/AlgaePatch.gd/.tscn` (model: masa w dziesiątych µg, cap, wiek, wilgotne noce z rzędu, suche noce, dzika / posadzona).
  - `src/farm/PatchRegistry.gd` (spawn dzikich z seeda na powierzchniach z niebem lub wilgocią, odrost przy nocy, obumieranie, limit 24 posadzonych).
  - Zalążek jako przedmiot. Sadzenie z regułami M6-E3. Odpadanie przy podkopaniu (M6-E4, słucha `brush_dug`).
  - Grafika tymczasowa: proceduralne nitki.
  - Emituje sygnały §17.
  - Test `verify_algae.gd`: M6-E1…E10.

### Etap 2

- [ ] **AG-03 Ekonomia** (SPEC §7)
  - `src/systems/Economy.gd`: brzuch, spiżarnia, `int` dziesiątych, przelew w domu, koszt nocy w kolejności M7-E3.
  - Zastępuje odpowiednie części `GameState.gd`.
  - Test `verify_economy.gd`: M7-E1…E5.
- [ ] **AG-04 Dzień i pogoda** (SPEC §8)
  - `src/systems/DayCycle.gd`, `src/systems/Weather.gd`: fazy, deterministyczna pogoda z gwarancjami, deszcz przez `WaterSim.add_rain`, pauza zegara (M8-E4).
  - Zastępuje `WeatherManager.gd`.
  - Test `verify_day.gd`.
- [ ] **AG-05 Sen, schron, kryptobioza** (SPEC §9)
  - `src/systems/NightResolver.gd` z kolejnością przeskoku z §9. Przerobić `ShelterSpot.*` na „schron = miejsce snu”. Wymuszony tun.
  - Test headless spamu snu (M9-E1) i M9-E5.
- [ ] **AG-06 Zapis** (SPEC §14)
  - `src/systems/SaveGame.gd`: format JSON z wersją, plik tymczasowy, migracja, suma kontrolna.
  - Test `verify_save.gd`: M14-E1…E4.
- [ ] **AG-07 HUD** (SPEC §15)
  - `src/ui/HUD.*`: ikona pogody, pasek fazy, spiżarnia w domu, podpowiedzi, ikony odmów (M15-E1).
  - Usunąć `TimelapseOverlay.*`.
- [ ] **AG-08 Porządki, część 2**
  - Usunąć `BurrowColony.gd`, `BurrowMenu.gd`, `WindDropPoint.*`, `SilicaCyst.gd`, `RainFloodArea.*`, `ExposureZone.*`, stare sygnały EventBus (kolonia, linienie, wiatr, timelapse), części `GameState.gd`, `verify_core_loop.gd`.
  - Każde usunięcie najpierw `grep` po odwołaniach.

### Etap 3

- [ ] **AG-09 Stemple** (SPEC §10, W7)
  - `src/world/gen/Stamps.gd` i dane `data/stamps/*.tres` (kształt komory, skorupa, warunek, nagroda). Hook w `WorldGen.density` / `material_at`, który nadpisuje szum.
  - Dom startowy jako stempel. Skorupy przez `lock_region`.
  - Gwarancja: stempel nigdy nie jest przecięty jaskinią z szumu.
  - Test: dla 20 seedów każda komora jest zamknięta.
- [ ] **AG-10 Mapa** (SPEC §12)
  - `src/ui/map/MapScreen.tscn/.gd`: render z danych chunków (1 piksel = 1 komórka 8 px), mgła, pamięć stanu (M12-E1), przeciąganie, zoom, znaczniki, licznik schronu A*.
  - Przejście kamery robi Claude (C-07).

### Etap 4

- [ ] **AG-11 Beczułki** (SPEC §10)
  - `src/systems/Tuns.gd`: warunki (zatrzask M10-E1, wpłaty M10-E2), nagrody stałe, przedmiot grzybnia, podpowiedzi M10-E3, poświata beczułki 2 (M10-E4).
- [ ] **AG-12 Domownicy** (SPEC §11)
  - `src/systems/Residents.gd`: koszt nocy, zasypianie i budzenie, bonusy.
  - Scenka w domu: sprajty śpiący / obudzony.
- [ ] **AG-13 Rok i Wielka Susza** (SPEC §13)
  - `src/systems/YearDirector.gd`, `src/ui/YearResult.tscn`, zapowiedź w dniu 8, rok 2.
- [ ] **AG-14 Menu**: ekran tytułowy, pauza, opcje (głośności 3 suwaki, przypisanie klawiszy, pad), sloty zapisu. `src/ui/menu/`.
- [ ] **AG-15 Testy i CI**: `tools/run_tests.sh` uruchamia wszystkie `tools/tests/*.tscn` headless i zwraca kod błędu. Workflow GitHub Actions z Godot 4.7 headless.
- [ ] **AG-16 Eksport**: presety web (z `WebBridge.gd`) i desktop (Windows, Linux). Rozmiar web < 30 MB.

### Grafika (AG-17), przez cały projekt

Styl i paleta: [`ART_BIBLE.md`](ART_BIBLE.md). Źródła `.aseprite` w `assets/aseprite_src/`, eksport PNG w `assets/sprites/...`, bez filtrowania, pixel-perfect.

**Gracz** (`assets/sprites/player/`), 32×32:

| Plik | Klatki |
|---|---|
| `tardigrade_crawl.png` | 6 |
| `tardigrade_climb.png` | 6 |
| `tardigrade_swim.png` | 6 |
| `tardigrade_squeeze.png` | 4 |
| `tardigrade_dig.png` | 4, uderzenie na 2. klatce |
| `tardigrade_pile.png` | 4 |
| `tardigrade_nibble.png` | 3 |
| `tardigrade_curl_tun.png` | 8 |
| `tardigrade_wake.png` | 6 |
| `tardigrade_land.png` | 3 |

Dodatkowo:
- maska brzucha `tardigrade_belly_mask.png` (zabarwienie robi shader Claude);
- grudki na grzbiecie `lump_{soft,felt}.png` 4×4.

**Glony** (`assets/sprites/props/algae/`):
- kępka 5 stanów wielkości × 2 warianty (dzika / posadzona);
- zalążek (dziki ma inny kolor, M6-E10);
- ślad obumarłej kępki.

**Świat** (`assets/sprites/props/`):
- 3 beczułki (śpi / budzi się / obudzona, wariant „poświata zza filcu”);
- grzybnia;
- Źródło (zatkane / płynie);
- wnętrze domu i spiżarnia (5 stanów wypełnienia);
- nisza-schron.

**UI** (`assets/sprites/ui/`):
- ikony pogody 4;
- pasek fazy;
- ikony odmów 6 (zgodne z `reason` z §17);
- znaczniki mapy 4;
- kursor pędzla (kopanie / lepienie / odmowa);
- ikony mapy: dom, nisza, beczułka, kępka wilgotna / sucha / obumiera (kształt + kolor, M15-E2).

**VFX** (`assets/sprites/vfx/`): okruchy torfu, włókna filcu, iskra kwarcu, krople, para wysychania, nitki kęsu.

### Lista dźwięków (AG-18)

Pliki `assets/audio/sfx/<nazwa>.ogg`, mono, 44,1 kHz, ≤ 0,5 s (ambience osobno), cicha końcówka bez kliku. **Nazwy są kontraktem**: `FeelDirector` szuka dokładnie tych.

| Grupa | Nazwy |
|---|---|
| Pędzel | `dig_soft_1..3`, `dig_felt_1..3`, `quartz_bounce_1..2`, `pile_1..3`, `lump_spill` |
| Odmowy | `refuse`, `belly_empty`, `belly_full` |
| Woda | `water_breach`, `water_trickle_loop`, `drip_1..3`, `splash_in`, `splash_out` |
| Glony | `bite_1..4`, `seedling_pick`, `plant`, `patch_die` |
| Ruch | `land_soft`, `land_hard`, `squeeze` |
| Dzień | `morning_rain`, `morning_dew`, `wind`, `drying_warn`, `curl_tun`, `wake` |
| Postęp | `tun_awaken`, `source_unclog`, `drought_start`, `drought_end`, `year_result` |
| UI | `map_open`, `map_close`, `marker_place`, `ui_click` |
| Ambience (`assets/audio/ambience/`) | `amb_moss_day.ogg`, `amb_moss_night.ogg`, `amb_rain.ogg` (pętle 30–60 s) |
