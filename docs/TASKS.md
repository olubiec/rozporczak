# TASKS: co jest do zrobienia

**Stan:** MVP jest w grze i przechodzi testy automatyczne. Czeka na test z ludźmi (C-09) i ocenę gracza.

`[ ]` do zrobienia · `[~]` zrobione, czeka na ocenę człowieka · `[x]` zamknięte

Zadania `C-xx` robi Claude (feel, fizyka, płynność, gra we dwoje), `AG-xx` robi Anti-Gravity (systemy, UI, grafika, dźwięk). Dokładna historia każdego zadania: [`_archiwum/plany/TASKS_HISTORIA.md`](../_archiwum/plany/TASKS_HISTORIA.md).

## Teraz

- [ ] **C-09 Test frajdy**: nowa osoba gra 3 minuty bez pomocy. Czy sama kopie kanał, widzi wodę i skubie kępkę? Pytanie na koniec: „chcesz grać dalej?”. Miary: [`LOOPS.md`](LOOPS.md#co-mierzyć-na-playteście).
- [ ] **Test sprzętu**: prawdziwy pad, zwykła karta graficzna, plik Windows, przeglądarka. Tego nie da się sprawdzić automatycznie.
- [~] **C-16 Animacja ruchu: zawracanie, obracanie, dopasowanie do terenu** (uwaga gracza po teście: „często mega słabo to wygląda”). Kod: `TardigradeSprite.gd`, `TardigradeBody.gd`. Podgląd klatek przed i po: `tools/dev/MoveStrips.tscn`.

  Co widać dziś na klatkach:
  - **Zawracanie:** ciało kurczy się do połowy długości, w jednej klatce zamienia się w lustrzane odbicie i znów rośnie (`TURN_TIME`, `TURN_FOLD`). Wygląda jak zgnieciona kulka, a nie obrót.
  - **Zawracanie na zboczu:** noga zostaje w starym miejscu i sterczy w powietrzu jak kij.
  - **Górki i dołki:** tułów przechyla się w całości jak huśtawka. Na szczycie i nad dołkiem brzuch wisi, a część stóp nie dotyka ziemi.
  - **Ziemia → ściana i krawędź → ściana:** kąt ciała przeskakuje w 2–3 klatkach, tył nie nadąża za przodem.
  - **Zawracanie na ścianie:** to samo skurczenie co na ziemi, z nogami w powietrzu.

  Etapy, po kolei (każdy osobny commit i pasek klatek do oceny):
  1. [~] **Zawracanie na ziemi.** Najpierw głowa patrzy w nową stronę, potem przód ciała, na końcu zad. W środku obrotu widać pysk od przodu (nowa poza), a nie skrócony bok. Trzy długości: szybkie szarpnięcie klawiszem = sam ruch głowy, zwykłe zawrócenie, zawrócenie z rozpędu z krótkim zaparciem łap. Sterowanie reaguje od razu, animacja goni ruch.
  2. [~] **Nogi w obrocie.** Łapy przestawiają się małymi krokami, para po parze. Żadna noga nie jest dłuższa niż w chodzie; za daleka stopa puszcza podłoże i robi krok.
  3. [~] **Dopasowanie do terenu.** Przód, środek i zad niezależnie idą za podłożem: na górce grzbiet się wygina, w dołku ciało siada, brzuch nie wisi. Stopy szukają ziemi pod sobą, na szczycie i nad wgłębieniem też. Dotyczy także wejścia do norki i wąskich przejść.
  4. [~] **Narożniki i obracanie.** Ziemia → ściana → sufit i krawędź → ściana: głowa wchodzi pierwsza, reszta przechodzi przez kąt jak gąsienica, w stałym tempie, bez przeskoku kąta.
  5. [~] **Zawracanie na ścianie i pod sufitem** tą samą metodą co na ziemi: zawsze trzymają co najmniej dwie pary łap.
  6. [~] **Ruszanie, zatrzymanie, lądowanie.** Przy ruszaniu najpierw wyciąga się przód, po zatrzymaniu zad dochodzi, przy lądowaniu łapy uginają się po kolei.

  > GOTOWE DO PRZEGLĄDU (wszystkie etapy).
  > - Zwrot (1, 2, 5): `TardigradeSprite._update_turn`, `_pose_turn` i `solid()` w shaderze. Każdy odcinek ciała ma własny kąt, głowa prowadzi, tułów jest rysowany jako bryła z obecnej skóry, więc osobna klatka „od przodu” nie jest potrzebna.
  > - Górki (3): obrys szybciej idzie za podłożem, tylna noga robi krok, zanim zacznie wyglądać jak ogon. Pomiar: `tools/playtest/GroundFit.tscn` (95% klatek: brzuch do ok. 2,2 px od normy, stopy do ok. 0,5 px).
  > - Narożniki (4): przy sięganiu z ziemi ciało nie wchodzi w podłogę ani w ścianę (`_over_floor`). Największy skok kąta na górkach spadł z 10–12° do 5–8° na klatkę.
  > - Ruszanie i lądowanie (6): `start_pull_*`, `land_rear_delay` w `FeelTuning.gd`.
  > - Asercje: `VerifyTardigrade` 9f i 9g. Zostaje ocena gracza.

  Zrobione, gdy (nowe asercje w `VerifyTardigrade`, liczone na losowych górkach):
  - w obrocie ciało nigdy nie jest krótsze niż ok. 75% długości, chyba że widać pozę od przodu, i nie ma klatki z nagłym lustrzanym odbiciem;
  - stojąca stopa leży na podłożu z dokładnością do 1 px, a noga nie jest dłuższa niż w chodzie;
  - prześwit pod brzuchem na górkach i w dołkach mieści się w granicach z płaskiej ziemi (±2 px);
  - kąt ciała nie zmienia się w narożniku szybciej niż ustalony limit;
  - żaden stary test ruchu nie traci: brak drgań, fikołków (`PitSpin`) i pułapek (`MoveFuzz`);
  - gracz obejrzał i zaakceptował paski lub krótki film.

  Liczby (czasy, limity) trafiają do `FeelTuning.gd`. Pozę „od przodu” najpierw próbujemy z obecnej skóry; jeśli wyjdzie słabo, zamawiamy klatkę jako zadanie graficzne AG.
- [~] **AG-18 Dźwięki, AG-19 Muzyka**: pliki według [`AUDIO_SPEC.md`](AUDIO_SPEC.md). Gra sama je podchwyci. Listę braków pokazuje `tools/check_audio.sh`.
  > GOTOWE DO PRZEGLĄDU: 174 pliki OGG (92/92 grup AUDIO_SPEC) w `assets/audio/` + `CREDITS.md`.

## Potem

- [ ] **C-15 Gra we dwoje, dalej**: 15 minut we dwie osoby na jednym ekranie, potem decyzja według [`COOP.md`](COOP.md#następne-kroki).
- [ ] **AG-17 Grafika**: rzeczy rysowane na razie z kodu, które warto zastąpić obrazkami: beczułki i domownicy, kępki glonów, kamień rosy, Źródło. Styl: [`ART_BIBLE.md`](ART_BIBLE.md).
- [ ] **C-11 Przegląd feelu**: po teście z ludźmi przejść listę poniżej i zamknąć albo poprawić.

## Zrobione, czeka na ocenę

### Claude

| | Zadanie | Gdzie | Test |
|---|---|---|---|
| [~] | C-01 Siódmy przegląd: strzałka sadzenia i licznik kęsów, spokojna tafla, obudzony wraca do domu pieszo, ślizg na stojąco, samouczek u góry ekranu | `PlantGhost.gd`, `AlgaePatch.gd`, `WaterSim.gd`, `ResidentTrip.gd`, `TardigradeSprite.gd`, `Tutorial.gd` |
| [~] | C-01 Szósty przegląd: samouczek i poradnik, czytelna Wielka Susza, przewrót z sufitu, jedna decyzja przy sadzonce, bez błony wody pod wodą | `Tutorial.gd`, `GuidePage.gd`, `Player.gd`, `WaterSim.gd`, `DroughtSky.gd`, `YearCard.gd` | `VerifyGuide`, `VerifyFixes`, `VerifyFarm`; podgląd: `tools/playtest/FilmTour` |
| [~] | C-01 Piąty przegląd: polska wersja, 10 tysięcy węzłów mniej, płynna kamera zawsze, F3 z nazwą winnego, noc i susza bez księżyca i słońca | `Loc.gd`, `pl.po`, `TerrainChunk.gd`, `FrameWatch.gd`, `NightPictures.gd`, `DroughtSky.gd` | `VerifyLang`, `VerifySmooth`, `VerifyNight`; podgląd: `tools/dev/FrameProbe` |
| [~] | C-01 Czwarty przegląd: kopanie bez zacięć, lżejszy obraz w dużym oknie, Moss Book z zakładkami i znacznikiem nowości | `WaterSim.gd`, `SmoothView.gd`, `HerbariumPage.gd`, `HudIcons.gd` | `VerifyExtras`, `VerifyWater`, `VerifySmooth`; pomiary: `tools/playtest/{LateFrames,GpuBench,Soak}` |
| [~] | C-01 Trzeci przegląd: płynna kamera, pewny chwyt i krawędzie, krótszy zasięg, bez spłaszczania, woda ułożona przed wejściem w kadr | `SmoothCamera.gd`, `CrawlState.gd`, `Player.gd`, `WaterSim.gd` | `VerifyFeel`, `VerifyPolish`, `VerifyTardigrade`; pomiary: `tools/playtest/{RideProbe,WaterArrive,PitSpin}` |
| [~] | C-01 Ruch, ląd–woda | `src/player/` | `VerifyFeel`, `VerifyNet` |
| [~] | C-01 Poprawki po pierwszym teście: zacinanie, drgania w bąblach, zasięg, sen, dom, mapa, księga mchu | `FrameWatch.gd`, `MapScreen.gd`, `HerbariumPage.gd` | `VerifySmooth`, `VerifyExtras`, `VerifyMVP`, `VerifyWater` |
| [~] | C-01 Drugi przegląd w prawdziwym świecie: spływ nie porywa, norka nie w wodzie, widoczna przeszkoda, komory bez kątów prostych | `WaterSlide.gd`, `WorldGen.gd`, `BlockHint.gd`, `Stamps.gd` | `VerifyExtras`, `VerifyStamps`, `VerifyFeel`; pomiary: `tools/playtest/{Bubble,Level,Flood,Block}Tour` |
| [~] | C-04 Ubite ścieżki | `PathTrace.gd` | `VerifyPolish` |
| [~] | C-05 Efekty i odczucia | `src/feel/` | `VerifyFeel` |
| [~] | C-06 Skubanie: dotyk | `AlgaePatch.gd` | `VerifyFarm` |
| [~] | C-07 Kamera, płynny obraz, 120 klatek | `SmoothView.gd`, `SmoothCamera.gd` | `VerifySmooth` |
| [~] | C-08 Miks dźwięku | `src/audio/` | `VerifyAudio` |
| [~] | C-10 Ekonomia i symulator | `GameState.gd`, `tools/sim/` | `VerifyEconomy` |
| [~] | C-12 Ważne chwile | `Moments.gd`, `YearCard.gd` | `VerifyFeel`, `VerifyDrought` |
| [~] | C-13 Przejście nocy (obrazki z ujęć z gry) | `NightPictures.gd` | `VerifyNight` |
| [~] | Wylinka: miś wychodzi obok skóry i nie spada z progu; młode nie stoją w jednym punkcie | `MoltState.gd`, `Exuvia.gd`, `BurrowColony.gd` | `VerifyTuns`, podgląd: `tools/dev/LifeShots` |
| [~] | C-14 Niesporczak 2.0 | `TardigradeSprite.gd`, `TardigradeBody.gd` | `VerifyTardigrade` |
| [~] | C-15 Gra we dwoje (prototyp) | `src/coop/` | `VerifyCoop`, `VerifyLan` |
| [x] | C-00 Kontrakt, C-02 Pędzel, C-03 Woda | `Tuning.gd`, `Brush.gd`, `WaterSim.gd` | `VerifyContract`, `VerifyBrush`, `VerifyWater` |

### Anti-Gravity

| | Zadanie | Gdzie | Test |
|---|---|---|---|
| [~] | AG-02 Glony | `src/farm/` | `VerifyFarm` |
| [~] | AG-03 Brzuch i spiżarnia | `GameState.gd` | `VerifyEconomy` |
| [~] | AG-04 Dzień i pogoda | `WeatherManager.gd` | `VerifyFarm` |
| [~] | AG-05 Sen i norka | `ShelterSpot.gd`, `TunState.gd` | `VerifyNight` |
| [~] | AG-06 Zapis, 3 sloty | `SaveGame.gd` | `VerifySave` |
| [~] | AG-07 HUD | `HUD.gd`, `HudIcons.gd` | `VerifyNight` |
| [~] | AG-09 Komory beczułek | `Stamps.gd` | `VerifyStamps` |
| [~] | AG-10 Mapa | `src/ui/map/` | `VerifyExtras` |
| [~] | AG-11 Beczułki, AG-12 Domownicy | `Tun.gd`, `Residents.gd` | `VerifyTuns` |
| [~] | AG-13 Wielka Susza i wynik roku | `DroughtSky.gd`, `YearCard.gd` | `VerifyDrought` |
| [~] | AG-14 Menu, opcje, klawisze | `src/ui/menu/` | `VerifyMenu` |
| [~] | AG-15 Testy i CI | `tools/run_tests.sh`, `.github/` | |
| [~] | AG-16 Eksport | `export_presets.cfg` | |
| [x] | AG-01, AG-08 Porządki w kodzie i repo | | |

## Anti-Gravity

Zasady pracy: [`/AGENTS.md`](../AGENTS.md). Otwarte zadania to **AG-17, AG-18 i AG-19** z list powyżej. Poprawki po teście z ludźmi dojdą tutaj.

---

## Kontrakt

Granica, która pozwala pracować równolegle bez kolizji. Czytaj, gdy piszesz kod.

### Własność katalogów

| Ścieżka | Właściciel | Uwagi |
|---|---|---|
| `src/player/` | Claude | ruch, pędzel (`Brush.gd`, `BrushCursor.gd`), kamera |
| `src/sim/water/` | Claude | symulacja wody, wilgoć, renderer wody |
| `src/feel/` | Claude | `FeelDirector.gd`, słucha EventBus i dokłada juice |
| `src/autoload/Juice.gd` | Claude | |
| `assets/shaders/` | Claude | AG może dodać nowy shader UI, nie zmienia istniejących |
| `data/tuning/feel.tres`, `data/tuning/economy.tres` | Claude | AG **czyta**, nie zmienia |
| `src/world/gen/` i `src/world/InfiniteMoss.*` | Claude | AG dodaje komory przez `Stamps.gd` |
| `src/coop/` | Claude | gra we dwoje, zasady w ARCHITECTURE §6 |
| `src/audio/` | Claude | AG dorzuca pliki według AUDIO_SPEC |
| `src/farm/`, `src/systems/`, `src/ui/` | Anti-Gravity | |
| `src/world/` (poza `gen/`) | Anti-Gravity | |
| `src/autoload/` (poza `Juice.gd`) | Anti-Gravity | `EventBus.gd`: sygnały dodaje każdy, zgodnie z SPEC §17 |
| `data/tuning/world.tres` | Anti-Gravity | |
| `assets/sprites/`, `assets/audio/`, `assets/fonts/` | Anti-Gravity | Claude może podmieniać tymczasowe dźwięki do czasu dostawy |
| `tools/tests/` | wspólne | każdy pisze testy swoich systemów; nie usuwa cudzych |

### Zasady styku

1. **Zero liczb na sztywno.** Każda liczba z SPEC jest czytana z `Tuning.feel`, `Tuning.economy` albo `Tuning.world`.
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
   - **Woda dla farm i norek (AG-02, AG-05):** kamienie rosy z generatora (`TerrainChunk.springs`, `WaterSim.add_spring/has_spring`) dają stałą wodę; gracz doprowadza ją kanałami. Prąd: `WaterSim.current_at(p)`, winda: `WaterSim.lift_at(p)`. Sprajt kamienia: `spring_stone.png` (na razie rysowany w `src/world/gen/SpringStone.gd`).
   - **Deszcz (AG-04):** `WaterSim.add_rain(Tuning.world.rain_volume, Tuning.world.rain_duration_s)` pada stopniowo (krople na ekranie, `WaterSim.is_raining()`); `settle()` dolewa resztę od razu.
   - Odmowy pędzla (`EventBus.brush_refused`): `&"quartz"`, `&"felt_locked"`, `&"belly_empty"`, `&"self"`, `&"no_support"`, `&"empty_hands"`, `&"full"`, `&"no_room"` oraz `reason` z `lock_region`.
   - **Sterowanie** (pad PS3 / układ SDL): lewa gałka/krzyżak ruch, prawa gałka celowanie (8 kierunków tuż przy ciele), R2 kopie, L2 lepi, R3 zmiana materiału (klawiatura Tab / kółko myszy), □/R1 dźgnięcie, × interakcja, ○/L1 zwinięcie, △ zmysł. Select sam = mapa, Select+○ uwalnia gracza, który utknął. Skróty robocze działają tylko w edytorze i tylko z Shiftem: F1 pora dnia, F5 nowa mapa, F6 ta sama mapa od nowa, F7 deszcz, F8 settle, F9 parowanie. Każda nowa akcja musi mieć klawisz **i** przycisk pada.
5. **Bramka feelu:** funkcja AG jest „Done”, gdy przejdą jej testy **i** Claude wykona przegląd feelu (C-11). Przegląd może dodać zadanie `C-xx` (feel) albo wrócić zadanie `AG-xx` z listą poprawek.
6. Status zadań aktualizujemy w tym pliku: `[ ]` → `[~]` (w toku) → `[x]`.
