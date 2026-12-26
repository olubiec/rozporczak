# TASKS: podział pracy

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

Dwóch wykonawców, jasne granice:

| Kto | Odpowiada za | Prefiks zadań |
|---|---|---|
| **Claude** | **Feel i przyjemność gry**: ruch, fizyka, pędzel, symulacja wody, kamera, juice, timing dźwięku, strojenie ekonomii, testy frajdy. Na koniec każdego etapu przegląd feelu cudzych funkcji | `C-xx` |
| **Anti-Gravity** | **Wszystko inne**: systemy gry (glony, ekonomia, dzień, sen, zapis, beczułki, domownicy, rok), UI i mapa, stemple w generatorze, grafika, pliki audio, menu, porządki w kodzie, testy systemów, eksport | `AG-xx` |

Co ma działać i jak, w tym przypadki brzegowe: [`SPEC.md`](../../docs/SPEC.md). Numery `M#-E#` odnoszą się do niej.

**Zadania dla Anti-Gravity są w sekcji [Anti-Gravity](#anti-gravity) poniżej.** Zasady pracy dla agenta są w [`/AGENTS.md`](../../AGENTS.md).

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
4. **API pędzla i terenu** (C-02, gotowe):
   - `InfiniteMoss.lock_region(rect, reason, pile_only := false) -> id` / `unlock_region(id)`. Skorupa stempla (AG-09): `reason = &"shell"`. Kępka glonów (AG-02, M2-E6): `reason = &"patch"`, `pile_only = true` (kopanie pod kępką dozwolone, lepienie odrzucone).
   - `InfiniteMoss.material_at(pos)`, `density_smooth(pos)` (> 0 = materiał), `is_tamped(pos)`.
   - `InfiniteMoss.serialize_terrain()` / `deserialize_terrain(d)`: edycje pędzla + ubite ścieżki, JSON-owalne (AG-06). Wczytanie: najpierw scena z tym samym seedem, potem `deserialize_terrain`.
   - `InfiniteMoss.apply_brush(...)` zostaje niskopoziomowe: systemy go nie wołają, zasady SPEC §2 pilnuje `Brush`.
   - Pędzel gracza: `player.brush` (`src/player/Brush.gd`):
     - `felt_unlocked` (Sztylety II, ustawia system ulepszeń), `carry_cap: float` (beczułka 1: `Tuning.economy.carry_mass_tun1`);
     - ładunek jako masa: `carry` (`{materiał: masa}`), `carry_mass()`, `mass_of(mat)`, `is_full()`, `pile_mat` (materiał do lepienia);
     - `serialize()` / `deserialize(d)` do zapisu (AG-06);
     - sygnały `carry_changed(mass, cap)` i `pile_material_changed(mat)` dla HUD (AG-07).
   - **Brzuch przy kopaniu (AG-03):** autoload `Economy` ma mieć `belly_t: int` i `spend_belly_t(t: int) -> bool`. Pędzel sam sprawdza `belly_t >= dig_cost_t` i wtedy woła `spend_belly_t`. Bez autoloadu kopanie jest darmowe.
   - **Dzień (AG-04):** autoload `DayCycle` ma mieć `day: int`. Czyta go ubita ścieżka (3 wizyty w różnych dniach). Bez autoloadu dzień = 0.
   - **Woda dla farm i norek (AG-02, AG-05):** kamienie rosy z generatora (`TerrainChunk.springs`, `WaterSim.add_spring/has_spring`) dają stałą wodę; gracz doprowadza ją kanałami. Prąd: `WaterSim.current_at(p)`, winda: `WaterSim.lift_at(p)`. Sprajt kamienia: `spring_stone.png` (na razie rysowany w `src/world/gen/SpringStone.gd`).
   - **Deszcz (AG-04):** `WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)` pada stopniowo (krople na ekranie, `WaterSim.is_raining()`); `settle()` dolewa resztę od razu.
   - Odmowy pędzla (`EventBus.brush_refused`): `&"quartz"`, `&"felt_locked"`, `&"belly_empty"`, `&"self"`, `&"no_support"`, `&"empty_hands"`, `&"full"`, `&"no_room"` oraz `reason` z `lock_region`.
   - **Sterowanie** (pad PS3 / układ SDL): lewa gałka/krzyżak ruch, prawa gałka celowanie (8 kierunków tuż przy ciele), R2 kopie, L2 lepi, R3 zmiana materiału (klawiatura Tab / kółko myszy), □/R1 dźgnięcie, × interakcja, ○/L1 zwinięcie, △ zmysł. Select sam = mapa, Select+○ uwalnia gracza, który utknął. Skróty robocze działają tylko w edytorze i tylko z Shiftem: F1 pora dnia, F5 nowa mapa, F6 ta sama mapa od nowa, F7 deszcz, F8 settle, F9 parowanie. Każda nowa akcja AG musi mieć klawisz **i** przycisk pada (AG-14 dostanie przypisywanie).
5. **Bramka feelu:** funkcja AG jest „Done”, gdy przejdą jej testy **i** Claude wykona przegląd feelu (C-11). Przegląd może dodać zadanie `C-xx` (feel) albo wrócić zadanie `AG-xx` z listą poprawek.
6. Status zadań aktualizujemy w tym pliku: `[ ]` → `[~]` (w toku) → `[x]`.

---

## Claude: feel, fizyka, przyjemność

Kolejność jest kolejnością wykonania. Etap = etap z [`ROADMAP.md`](ROADMAP.md).

- [x] **C-00 Kontrakt** (start etapu 1, blokuje AG)
  - Gotowe: `Tuning.feel/economy/world`, sygnały §17 w `EventBus.gd`, test `VerifyContract.tscn`. Pole µg kończy się na `_t` (dziesiąte).
  - `src/resources/tuning/{FeelTuning,EconomyTuning,WorldTuning}.gd`, `data/tuning/*.tres` z liczbami z SPEC, autoload `Tuning`.
  - Sygnały z SPEC §17 w `EventBus.gd`.
- [~] **C-01 Ruch** (etap 1, SPEC §1)
  - Gotowe: liczby z `Tuning.feel` (prędkości, grawitacja, 62°), lądowanie z blokadą 0,15 s (M1-E1), odkopywanie (M1-E3: `Player.unbury()`, sprawdzane co 0,1 s, ostatnia bezpieczna pozycja), start nigdy w materiale (`InfiniteMoss._settle_spawn`), ciężar grudek −4%/szt., kopanie 1/3 prędkości, ubita ścieżka 1,5×, pad na równi z klawiaturą (M1-E8: wygrywa ostatnie urządzenie przy celowaniu).
  - Prąd wody z symulacji (M1-E7), pływanie z chwytem 18 px/s i w toni 12 px/s, płytka woda to brodzenie, winda nad kamieniem rosy.
  > GOTOWE DO PRZEGLĄDU: ściśnięcie w szczelinie (M1-E2) i przejście ląd–woda (M1-E6) zrobione, test `VerifyFeel`.
  - Test: `VerifyBrush.tscn` (start i odkopywanie).
  - Po teście gracza: chwyt w szczelinie tylko między prawdziwymi ścianami (bardziej strome niż 62°). W dołku w kształcie V niesporczak nie przerzuca się już między zboczami (test w `VerifyTardigrade`). Do sprawdzenia: zgłoszone zacinanie gry, nie udało się go odtworzyć.
  - Po teście na padzie: łagodniejsze spadanie (200 px/s², limit 130), spłaszczenie dopiero od 80 px/s, sięganie z 24×20 na 20×17 px (przy 18×16 test wspinaczki `VerifyNet` nie przechodzi). A/B działają w menu, B w norce zamyka zamiast linieć, gałka w menu robi jeden krok na wychylenie (`StickStepper`), lista sterowania i podpowiedzi pokazują przyciski pada.
  - Tempo 2–3 h ([`PROGRESSION.md`](PROGRESSION.md)): 6 linień ze stadiami, jaja od V, słabsze młode, odrastanie jedzenia po 3 dobach, faza doby z `Tuning.world`.
  - Linienie i wylinka: plan w [`MOLT_ANIMATION.md`](MOLT_ANIMATION.md), czeka na akceptację.
- [x] **C-02 Pędzel** (etap 1, SPEC §2–3)
  - Gotowe: `src/player/Brush.gd`, `BrushCursor.gd`. Mysz i pad (płynnie, zasięg 36 px), koło 4,5 px, pociągnięcia 0,32 s (kopanie) i 0,24 s (lepienie), ładunek jako masa per materiał (udźwig 24), odmowa przy pełnym (M2-E1), wybór materiału do lepienia, lepienie bez marnowania (`TerrainChunk.MASS_UNIT`), odmowy, opór filcu, `lock_region`, wypieranie wody (M2-E4), animacja kopania i lepienia (okruchy, ugryzienie), kulki ładunku na grzbiecie.
  - Test `VerifyBrush.tscn`: 57 asercji (M2-E1…E4, E6, E9, masa bez strat, wybór materiału, blokady, zapis terenu, mapa wejścia).
  - Dźwięk, iskry i odrzut kursora przy kwarcu dokłada C-05 przez sygnały.
- [x] **C-03 Woda** (etap 1, SPEC §4–5)
  - Gotowe: autoload `WaterSim` (`src/sim/water/WaterSim.gd`), `WaterRenderer.gd`, `water_cells.gdshader`, test `VerifyWater.tscn` (30 asercji).
  - Dla AG: `add_rain(objętość na kolumnę)`, `add_source(komórka, na minutę)`, `volume_in_rect`, `is_moist` (stan bieżący), `was_moist_today` + `end_day()` (odrost w nocy, M5-E2), `settle()`, `serialize/deserialize`. Parowanie włącza `WaterSim.evaporation_mult` (1 w Wysychaniu, × `wind_evap_mult` przy wietrze).
  - Debug w edytorze: Shift+F7 deszcz, Shift+F8 settle, Shift+F9 parowanie.
  - Jedna fizyka wody: baseny, kieszenie i szyby z generatora są wlewane do `WaterSim` (`TerrainChunk.water_seeds` → `WaterSim.seed_water`, raz na grę, klucze w zapisie). Stara powódź (`RainFloodArea`) usunięta; deszcz po timelapsie to `WaterSim.add_rain`. `WaterZone` zostaje tylko w starej scenie `MossCrossSection` (AG-08).
  - Kamienie rosy (źródła z ciśnieniem, winda), prąd (`current_at`), test w `VerifyWater` (45 asercji).
  - Render: lustro także na spływającej wodzie (jasna krawędź, odblaski), cienka woda na terenie to warstwa przylegająca do zbocza (gęstość terenu w teksturze), lustro interpolowane między kolumnami (spływ jest skosem), przejście między krokami symulacji (bez skoków co 50 ms).
  - Poprawki po teście gracza: lepienie w kałuży nigdy nie kasuje wody (wypiera w górę, w razie potrzeby przez połączoną wodę), deszcz pada stopniowo z kroplami, lustro kałuży jest płaskie (bez ukośnych tafli), cienkie warstwy i strużki nie rysują się jako kwadraty.
  - `src/sim/water/WaterSim.gd`, `WaterRenderer.gd`, `assets/shaders/water_cells.gdshader`: spływ, wyrównywanie, wsiąkanie, parowanie, zamrażanie chunków, `settle()`, wilgoć.
  - Przebicie tamy ≤ 1 s (M4-E3).
  - Test `verify_water.gd`: zachowanie objętości (M4-E1), oscylacje, wodospad, `settle` vs na żywo (M9-E6), wydajność.
- [~] **C-04 Ubite ścieżki** (etap 1, M1-E9): bit w danych chunka (`TerrainChunk.tamped`), bonus 1,25×, zapis w `serialize_terrain()`.
  > GOTOWE DO PRZEGLĄDU: ścieżka powstaje po 3 różnych dniach i zostawia złotawy ślad (`PathTrace.gd`), test `VerifyPolish`.
- [~] **C-05 Warstwa feelu** (etap 1, rośnie z każdym etapem)
  > GOTOWE DO PRZEGLĄDU: `src/feel/` (ściśnięcie, spłaszczenie przy upadku, efekty wody, ostatnia kropla), test `VerifyFeel`.
  - `src/feel/FeelDirector.gd` podpięty pod sygnały §17. Dla każdego: dźwięk, cząstki, hitstop, drganie kamery.
  - Limity drgań i błysków, żeby nie męczyły.
- [~] **C-06 Skubanie: dotyk** (etap 1, po AG-02)
  > GOTOWE DO PRZEGLĄDU: nitki drżą przed oderwaniem kęsa, kępka kurczy się i rośnie płynnie, brzuch barwi się od jedzenia. Bez osobnego shadera: kępka jest rysowana z kodu.
  - Kadencja kęsu, drgnięcie i kurczenie kępki (shader deformacji `algae_shrink.gdshader`), zabarwienie brzucha, prezentacja wyboru zalążka bez okienek.
- [~] **C-07 Kamera** (etap 1): look-ahead w stronę kursora pędzla, płynne opadanie w wykop (M2-E8), limity świata, przejście do mapy (etap 3).
  > GOTOWE DO PRZEGLĄDU: kamera wyprzedza kierunek ruchu (`camera_look` w `FeelTuning`). Nie patrzy za kursorem pędzla, żeby celowanie myszą było spokojne.
- [~] **C-08 Dźwięk: miks i timing** (etap 1–2)
  > GOTOWE DO PRZEGLĄDU: autoloady `Sfx` i `MusicDirector` (`src/audio/`), dźwięki tymczasowe; docelowe według [`AUDIO_SPEC.md`](../../docs/AUDIO_SPEC.md). Miksu nikt jeszcze nie słuchał.
  - Dźwięk w 1 klatce, wariacje ±6%, limit 3 instancji, ducking ambience przy wodzie.
  - Dźwięki tymczasowe syntezowane do czasu AG-13.
- [ ] **C-09 Test frajdy 3 min** (koniec etapu 1)
  - Protokół i metryki (LOOPS), nagranie przebiegu, lista poprawek feelu.
- [~] **C-10 Symulator ekonomii** (etap 2)
  > GOTOWE DO PRZEGLĄDU: `tools/sim/EconomySim.tscn` i nowa ekonomia z [`PLAN_MVP.md`](PLAN_MVP.md). Symulator nie liczy terenu, dojść ani śmierci.
  - `tools/sim/economy_sim.gd` headless: 12 dni różnymi strategiami (spam snu, tylko dzikie, siedzenie w domu, optymalna farma).
  - Sprawdza M9-E1, M11-E2 i W1; stroi `economy.tres`.
- [~] **C-11 Przegląd feelu** (koniec każdego etapu): każde zadanie AG z bramki feelu, z listą poprawek.
  > Pełny audyt i plan: [`AUDYT.md`](AUDYT.md). Ręcznej gry człowieka nadal brakuje.
- [~] **C-12 Momenty** (etap 2–4), choreografia chwil, które mają zostać w pamięci:
  > GOTOWE DO PRZEGLĄDU: `src/feel/Moments.gd` (zbliżenie kamery, słowa za pierwszym razem), test `VerifyFeel`. Koniec Wielkiej Suszy: `DroughtSky` i `YearCard`.
  - pierwsza woda w moim kanale;
  - pierwszy odrost (raport nocy jako mała animacja, nie tabela);
  - przebudzenie beczułki;
  - odetkanie Źródła;
  - koniec Wielkiej Suszy.
- [~] **C-15 Gra we dwoje** (prototyp): jeden ekran i sieć lokalna. Opis, ocena i ograniczenia: [`COOP.md`](../../docs/COOP.md).
  > GOTOWE DO PRZEGLĄDU: `src/coop/`, `SmoothView` z podziałem ekranu, testy `VerifyCoop` i `VerifyLan` (dwa procesy). Nie grały w to jeszcze dwie osoby.
- [~] **C-13 Sen i przeskok** (etap 2): przejście zwijania i nocy, zasłonięcie `settle()`, pobudka. Ma trwać ≤ 3 s i dawać ulgę, nie ładowanie.
  > GOTOWE DO PRZEGLĄDU: przejście zwijania i nocy z obrazkami, sen tylko o zmierzchu.
- [~] **C-14 Niesporczak 2.0**: poprzedni rysunek na nowym szkielecie, 8 nóg, chód bez drżenia, ściany, sufit, krawędzie, osobny rysunek młodych. Bez plam (decyzja gracza). Płynny chód, zwrot i podciąganie do ściany. Wdrożone, czeka na ocenę gracza. Opis: [`TARDIGRADE_UPDATE.md`](TARDIGRADE_UPDATE.md).

---

## Anti-Gravity

**Tu są wszystkie zadania dla Anti-Gravity.** Każde ma pliki, zależności i warunek ukończenia. Liczby zawsze z `Tuning` (kontrakt, zasada 1). Przypadki brzegowe z SPEC są częścią warunku ukończenia: każdy `M#-E#` danego systemu ma asercję w teście.

### Etap 1

- [x] **AG-01 Porządki, część 1** (po C-00)
  > ZROBIONE INACZEJ: usunięte `BuildMoss`, `build_moss_cross_section`, `ClimbableStem`, `CozyLamp`, `ItemData` (nic ich nie używało). `MossCrossSection` zostaje jako klasa bazowa `InfiniteMoss`, `SoftBarrier` i `GrowSpot` są w świecie i mają testy.
  - Usunąć `src/world/MossCrossSection.*`, `src/world/OrganicMass.*` (najpierw odpiąć od `TerrainDetailer`), `tools/build_moss_cross_section.gd`, `tools/BuildMoss.tscn`.
  - Przepisać `tools/tests/verify_mvp.gd` na scenę `InfiniteMoss`.
  - Usunąć `GrowSpot.*` i `SoftBarrier.*` po AG-02.
  - Gotowe, gdy: wszystkie testy przechodzą i nic nie odwołuje się do usuniętych plików (`grep`).
- [~] **AG-02 Glony: system** (SPEC §6, po C-00)
  > GOTOWE DO PRZEGLĄDU: `src/farm/`, test `VerifyFarm`.
  - `src/farm/AlgaePatch.gd/.tscn` (model: masa w dziesiątych µg, cap, wiek, wilgotne noce z rzędu, suche noce, dzika / posadzona).
  - `src/farm/PatchRegistry.gd` (spawn dzikich z seeda na powierzchniach z niebem lub wilgocią, odrost przy nocy, obumieranie, limit 24 posadzonych).
  - Zalążek jako przedmiot. Sadzenie z regułami M6-E3. Odpadanie przy podkopaniu (M6-E4, słucha `brush_dug`).
  - Grafika tymczasowa: proceduralne nitki.
  - Emituje sygnały §17.
  - Test `verify_algae.gd`: M6-E1…E10.

### Etap 2

- [~] **AG-03 Ekonomia** (SPEC §7)
  > GOTOWE DO PRZEGLĄDU: zrobione w `GameState` i `Tuning.economy` (bez osobnego `Economy.gd`), test `VerifyEconomy`.
  - `src/systems/Economy.gd`: brzuch, spiżarnia, `int` dziesiątych, przelew w domu, koszt nocy w kolejności M7-E3.
  - Zastępuje odpowiednie części `GameState.gd`.
  - Test `verify_economy.gd`: M7-E1…E5.
- [~] **AG-04 Dzień i pogoda** (SPEC §8)
  > GOTOWE DO PRZEGLĄDU: pogoda w `WeatherManager`; bez autoloadu `DayCycle`.
  - `src/systems/DayCycle.gd`, `src/systems/Weather.gd`: fazy, deterministyczna pogoda z gwarancjami, deszcz przez `WaterSim.add_rain`, pauza zegara (M8-E4).
  - Zastępuje `WeatherManager.gd`.
  - Test `verify_day.gd`.
- [~] **AG-05 Sen, schron, kryptobioza** (SPEC §9)
  > GOTOWE DO PRZEGLĄDU: sen o zmierzchu, koszt nocy, limit łóżek; test `VerifyNight`.
  - `src/systems/NightResolver.gd` z kolejnością przeskoku z §9. Przerobić `ShelterSpot.*` na „schron = miejsce snu”. Wymuszony tun.
  - Test headless spamu snu (M9-E1) i M9-E5.
- [~] **AG-06 Zapis** (SPEC §14)
  > GOTOWE DO PRZEGLĄDU: 3 sloty i kopia `.bak` (`src/systems/SaveGame.gd`, format binarny), test `VerifySave`.
  - Zrobił Claude w ramach tempa gry: `SaveGame.gd` (binarny, nie JSON), jeden slot, `VerifySave.tscn`. Zostało: sloty, migracja wersji, limit rozmiaru (M14-E4).
  - `src/systems/SaveGame.gd`: format JSON z wersją, plik tymczasowy, migracja, suma kontrolna.
  - Test `verify_save.gd`: M14-E1…E4.
- [~] **AG-07 HUD** (SPEC §15)
  > GOTOWE DO PRZEGLĄDU: ikony pogody, odmów, głodu i czasu do domu.
  - `src/ui/HUD.*`: ikona pogody, pasek fazy, spiżarnia w domu, podpowiedzi, ikony odmów (M15-E1).
  - Nowy wygląd HUD („Próchno”) jest zrobiony; ikony odmów (`no_*`), pogody i mapy leżą w `assets/sprites/ui/kit/`, jeszcze niepodpięte.
  - Usunąć `TimelapseOverlay.*`.
- [x] **AG-08 Porządki, część 2**
  > ODWOŁANE: linienie, kolonia, norka, cysty i strefy ekspozycji zostały w grze zgodnie z [`PROGRESSION.md`](PROGRESSION.md) i [`PLAN_MVP.md`](PLAN_MVP.md), więc nie ma czego usuwać.
  - Usunąć `BurrowColony.gd`, `BurrowMenu.gd`, `WindDropPoint.*`, `SilicaCyst.gd`, `WaterZone.*` (z `MossCrossSection`, `WebBridge`, `record_features`), `ExposureZone.*`, stare sygnały EventBus (kolonia, linienie, wiatr, timelapse), części `GameState.gd`, `verify_core_loop.gd`.
  - Każde usunięcie najpierw `grep` po odwołaniach.

### Etap 3

- [~] **AG-09 Stemple** (SPEC §10, W7)
  > GOTOWE DO PRZEGLĄDU: `src/world/gen/Stamps.gd`, test `VerifyStamps` (bez danych w `data/stamps/`).
  - `src/world/gen/Stamps.gd` i dane `data/stamps/*.tres` (kształt komory, skorupa, warunek, nagroda). Hook w `WorldGen.density` / `material_at`, który nadpisuje szum.
  - Dom startowy jako stempel. Skorupy przez `lock_region`.
  - Gwarancja: stempel nigdy nie jest przecięty jaskinią z szumu.
  - Test: dla 20 seedów każda komora jest zamknięta.
- [~] **AG-10 Mapa** (SPEC §12)
  > GOTOWE DO PRZEGLĄDU: `src/ui/map/MapScreen.gd`.
  - `src/ui/map/MapScreen.tscn/.gd`: render z danych chunków (1 piksel = 1 komórka 8 px), mgła, pamięć stanu (M12-E1), przeciąganie, zoom, znaczniki, licznik schronu A*.
  - Przejście kamery robi Claude (C-07).

### Etap 4

- [~] **AG-11 Beczułki** (SPEC §10)
  > GOTOWE DO PRZEGLĄDU: `src/systems/Tun.gd`, test `VerifyTuns`.
  - `src/systems/Tuns.gd`: warunki (zatrzask M10-E1, wpłaty M10-E2), nagrody stałe, przedmiot grzybnia, podpowiedzi M10-E3, poświata beczułki 2 (M10-E4).
- [~] **AG-12 Domownicy** (SPEC §11)
  > GOTOWE DO PRZEGLĄDU: `src/systems/Residents.gd`.
  - `src/systems/Residents.gd`: koszt nocy, zasypianie i budzenie, bonusy.
  - Scenka w domu: sprajty śpiący / obudzony.
- [~] **AG-13 Rok i Wielka Susza** (SPEC §13)
  > GOTOWE DO PRZEGLĄDU: karta `YearCard`; reszta SPEC §13 bez zmian.
  - `src/systems/YearDirector.gd`, `src/ui/YearResult.tscn`, zapowiedź w dniu 8, rok 2.
- [~] **AG-14 Menu**: ekran tytułowy, pauza, opcje (głośności 3 suwaki, przypisanie klawiszy, pad), sloty zapisu. `src/ui/menu/`.
  > GOTOWE DO PRZEGLĄDU: tytuł, pauza, opcje, przypisanie klawiszy i pada, 3 sloty, poziom trudności, suwak muzyki; test `VerifyMenu`. Fizycznego pada nie sprawdzono.
  - Działa: tytuł, pauza (Esc / Start), opcje (głośności, ikony przycisków, pełny ekran, drgania): `src/ui/menu/GameMenu.gd`, `src/autoload/Settings.gd`, test `VerifyMenu`.
- [~] **AG-15 Testy i CI**: `tools/run_tests.sh` uruchamia wszystkie `tools/tests/*.tscn` headless i zwraca kod błędu. Workflow GitHub Actions z Godot 4.7 headless.
  > GOTOWE DO PRZEGLĄDU: `tools/run_tests.sh`, `.github/workflows/tests.yml`. CI na GitHubie przechodzi (25 grudnia 2026); `VerifyNet`, `VerifyNight` i pomiar czasu w `VerifyWater` bywają niestabilne.
- [~] **AG-16 Eksport**: presety web (z `WebBridge.gd`) i desktop (Windows, Linux). Rozmiar web < 30 MB.
  > GOTOWE DO PRZEGLĄDU: presety w `export_presets.cfg`. Builda Windows nikt nie uruchomił.

### Grafika (AG-17), przez cały projekt

Styl i paleta: [`ART_BIBLE.md`](../../docs/ART_BIBLE.md). Źródła `.aseprite` w `assets/aseprite_src/`, eksport PNG w `assets/sprites/...`, bez filtrowania, pixel-perfect.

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
- kulki ładunku na grzbiecie `lump_{soft,felt}.png` 4×4.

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

Pełna, obowiązująca specyfikacja całego dźwięku (efekty, tło, interfejs, muzyka): [`AUDIO_SPEC.md`](../../docs/AUDIO_SPEC.md). Muzyka to zadanie **AG-19**.
