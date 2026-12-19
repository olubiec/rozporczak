# Pętla rdzenia: „Zjedz → Wróć → Wyliniej → Kolonia”

Ten dokument zastępuje stary rdzeń „glony → grządka → wilgoć → glony”. Tamta pętla była zamkniętym kołem: nie dawała trwałego zysku, więc gra traciła impet po kilku minutach. Nowa pętla zamienia ryzyko wyprawy w trwałą zmianę: zdolność bohatera, życie w norce i postęp sezonu.

## 1. Decyzja: który kierunek

**Rdzeń to Opcja A (wylinka + kolonia w norce) i pętla „brzuch jako plecak z ryzykiem”. Z Opcji B bierzemy rzadkie łupy w głębi kępki za „zamkiem” cechy. Z Opcji C bierzemy na razie tylko zapowiedź: nicień wchodzi w Fazie 2.**

Uzasadnienie:
- **Opcja A daje widoczny, trwały ślad postępu.** Wylinki z jajami i drepczące maluchy w norce widać w 5 sekund nagrania. To jest haczyk marketingowy.
- **Opcja B (wędrówka) już działa na `InfiniteMoss`.** Wystarczy, żeby głębia kępki miała po co być odwiedzana: okrzemki, zarodniki i cysty krzemionkowe.
- **Opcja C (drapieżniki) jest najdroższa** (AI, kolizje, balans) i najmniej potrzebna, żeby pętla działała. Dodaje napięcie dopiero wtedy, gdy rdzeń już wciąga.

Jedno zdanie pitchu: *zbierasz świecące drobinki do przezroczystego brzucha, uciekasz przed suszą do norki, zrzucasz skórę, a po deszczu z wylinki wykluwają się maluchy.*

## 2. Trzy pętle (zaimplementowane w MVP)

### Mikro-pętla (1–3 min): wyprawa z pełnym brzuchem
1. **Brzuch ma 3 sloty** (do 7 po linieniach). Każdy kęs to kolorowa kulka widoczna w ciele niesporczaka (`TardigradeSprite._BellyOrbs`) i w HUD (lewy dół).
2. **Każda warstwa mchu ma swój pokarm** (`ResourceNode`):

| Pokarm | Gdzie | Kolor | Buduje cechę |
| :--- | :--- | :--- | :--- |
| Glony (`algae`) | Gęstwina, korytarze | oliwka `#7EA84E` | Duży Brzuch |
| Pyłek (`pollen`) | Korona (powierzchnia) | złoto `#FFE36E` | Gruby Oskórek |
| **Złoty pyłek** (`gold_pollen`) | Korona, tylko w fazie DRYING/DROUGHT | `#FFB830` | jak pyłek, ale **×2** |
| Okrzemka (`diatom`) | Podłoże (dno jaskiń) | krzemionka `#BFE3EA` | Krzemionkowe Sztylety |
| Zarodnik (`spore`) | przy grzybni w głębi | turkus `#6FF0D8` | Biolumen |

3. **Push-your-luck:** gdy przychodzi wysychanie, pyłek w Koronie dojrzewa w złoty (wart 2), ale Korona wysycha najszybciej. Pasek pod ikoną pogody pokazuje, ile zostało czasu fazy.
4. **Pełny brzuch odbija kęs** („BELLY FULL”). To jasny sygnał: wracaj.
5. **Wypadek** (szok osmotyczny albo porwanie przez wiatr) zostawia tylko **najgłębszy kęs** (pierwszy zjedzony, w HUD podkreślony). Reszta przepada.

### Mezo-pętla (3–6 min): norka i linienie
1. **Wejście do aktywnej norki trawi brzuch do spiżarni.** Kulki wylatują z ciała jedna po drugiej z rosnącym tonem, a potem pojawia się „+N STORED”. Norka powoli nawilża (+9/s).
2. **[E] w norce otwiera menu norki** (pauza): spiżarnia, kolonia, 4 cechy z kosztem.
3. **Linienie** kosztuje pokarm danej cechy (`koszt = base + step × poziom`). Po nim są: drżenie, rozbłysk, hit-stop i wstrząs kamery, a stary oskórek zsuwa się do tyłu. Wylinka zostaje w norce z **2 jajami**. Linienie przywraca pełną wilgoć.

| Cecha | Pokarm | Koszt kolejnych poziomów | Max | Efekt na poziom |
| :--- | :--- | :--- | :--- | :--- |
| Big Belly | glony | 3 / 5 / 7 / 9 | 4 | +1 slot brzucha, +15 max wilgoci |
| Thick Cuticle | pyłek | 3 / 5 / 7 | 3 | −22% wysychania, −15% czasu zwijania |
| Silica Stylets | okrzemki | 2 / 4 | 2 | rozbija cysty krzemionkowe, zator jednym ukłuciem |
| Biolumen | zarodniki | 2 / 4 | 2 | światło wokół gracza, [Q] pinguje pokarm w promieniu 150/260 px |

4. **Zamki widoczne od początku:** cysta krzemionkowa (`SilicaCyst`, ~30% chunków) świeci łupem w środku. Bez sztyletów odbija ukłucie („TOO HARD”), a po linieniu na okrzemkach wysypuje 4 kęsy.

### Makro-pętla (15–20 min): sezon i Wielka Susza
1. **Każdy koniec suszy to deszcz** (naturalny albo przez timelapse w `TUN`). Licznik „Rain N/8” jest w prawym górnym rogu.
2. **Deszcz wykluwa jaja** w kolonię. **Każdy maluch przy deszczu przynosi 1 kęs** do spiżarni (glony lub pyłek). Kolonia to pasywny dochód, więc rośnie sens linienia.
3. **Po 8 deszczach przychodzi Wielka Susza** (40 s, wysychanie ×7). Na jej końcu każdy osobnik (Ty + kolonia) zjada 1 kęs ze spiżarni. Głodni nie przetrwają. Wynik pokazuje przeżytych, głodnych i punkty.
4. **Nowy sezon:** do Wielkiej Suszy jest o 2 deszcze więcej, ale wysychanie jest o 15% szybsze. Cechy, spiżarnia i kolonia zostają.

Tempo dnia: HUMID 70 s → DRYING 25 s → DROUGHT 22 s, czyli około 2 minut na deszcz.

### Krzywa pierwszych minut (cel: haczyk do 4. minuty)
- **0:00** Podpowiedzi: „Stab food with [F]” oraz „Bring a full belly home to MOLT”.
- **~1:30** Pierwszy pełny brzuch, podpowiedź „Belly full! Head home”.
- **~2:00** Pierwsze trawienie. Glonów jest 2–3 na chunk, więc po 1–2 wyprawach jest pierwsze linienie (Big Belly za 3 glony).
- **~4:00** Pierwszy deszcz: wykluwają się 2 maluchy i od razu przynoszą 2 kęsy.
- **~6–10:00** Pierwsza wyprawa do Podłoża po okrzemki, żeby otworzyć widziane wcześniej cysty.

## 3. Game feel: co dodano
- `Juice` (autoload): hit-stop przy ukłuciu, kulki lecące łukiem do brzucha i do spiżarni, wyskakujący tekst, rozpryski, pingi zmysłu, pula tonów z rosnącym pitchem (zbieranie brzmi jak melodia, która narasta z zapełnieniem brzucha).
- `SmoothCamera.shake()` przez `EventBus.camera_shake` przy rozbiciu zatoru, cysty i linieniu.
- Kęsy „oddychają”: złoty pyłek migocze, zarodnik pulsuje, odrastają z efektem pop po deszczu.
- HUD pokazuje sloty brzucha, przy niskiej wilgoci i pełnym brzuchu kulki pulsują na czerwono (ryzyko utraty). Pod ikoną pogody jest pasek czasu fazy, a nad ekranem kolejka komunikatów (toast).
- Znacznik norki pulsuje, gdy w spiżarni jest dość na linienie.

## 4. Mapa kodu

| Plik | Rola |
| :--- | :--- |
| `src/autoload/GameState.gd` | Brzuch, spiżarnia, cechy, jaja, kolonia, sezon (`FOODS`, `TRAITS`) |
| `src/autoload/WeatherManager.gd` | `_complete_rain()`: deszcz = wzrost, wyklucie, licznik; Wielka Susza |
| `src/autoload/Juice.gd` | Efekty game feel |
| `src/interactables/ResourceNode.gd` | 4 pokarmy, złoty pyłek, odbicie przy pełnym brzuchu |
| `src/interactables/SilicaCyst.gd` | Zamek z łupem dla Krzemionkowych Sztyletów |
| `src/world/ShelterSpot.gd` | Trawienie, nawilżanie, menu norki, kolonia |
| `src/world/BurrowColony.gd` | Wylinki z jajami i wędrujące maluchy |
| `src/ui/BurrowMenu.gd` | Menu norki i linienia |
| `src/ui/HUD.gd` | Sloty brzucha, pasek fazy, sezon, toasty, onboarding |
| `tools/tests/verify_core_loop.gd` | 34 asercje pętli |
| `tools/dev/capture_core_loop.gd` | Zrzuty ekranu pętli do przeglądu |

## 5. Plan wdrożenia

### Faza 1 — MVP pętli (ZROBIONE w tej iteracji)
- [x] Brzuch z ograniczoną pojemnością, 4 pokarmy przypisane do warstw, złoty pyłek w oknie suszy
- [x] Spiżarnia i trawienie w norce, utrata brzucha poza 1 slotem
- [x] Linienie: 4 cechy z rosnącym kosztem, efekty na ciele (sloty, wilgoć, oskórek, sztylety, światło)
- [x] Jaja w wylince → maluchy po deszczu → pasywne zbieranie
- [x] Sezon: 8 deszczy → Wielka Susza → rozliczenie → nowy, trudniejszy sezon
- [x] Cysty krzemionkowe jako widoczne zamki w świecie
- [x] Game feel (hit-stop, kulki, toasty, wstrząsy, pingi, tony), onboarding
- **DoD:** nowy gracz bez instrukcji linieje przed 5. minutą i chce wrócić po następny deszcz.

### Faza 2 — Napięcie i głębia (1–2 tygodnie)
1. **Playtest 5 osób, metryki:** czas do 1. linienia, liczba utraconych brzuchów, odsetek graczy, którzy zeszli do Podłoża. Strojenie `TRAITS.base/step`, czasów faz i gęstości spawnu (`TerrainChunk._build_entities`).
2. **Nicień** w Podłożu: patrol po korytarzu, kontakt strąca i wybija 1 kęs z brzucha (nie zabija), obrona przez `TUN`. To pierwszy aktywny przeciwnik i powód, żeby Biolumen ostrzegał.
3. **Mostki deszczowe:** 30–40 s po deszczu pionowe nurty (`WaterZone.flow_velocity`) otwierają skróty w górę, a z góry spływają rzadkie drobiny.
4. **Haczykowate pazurki** jako 5. cecha (pokarm: okrzemki + pyłek): chwyt pod prąd i na gładkim kwarcu.
5. **Zapis gry** (`GameState` → `user://save.json`): seed, spiżarnia, cechy, kolonia, pozycja norki. Bez zapisu makro-pętla nie przetrwa wyłączenia gry.

### Faza 3 — Cel nadrzędny i różnorodność (2–4 tygodnie)
1. **Pradawne beczułki (Opcja B):** 5 uśpionych niesporczaków w rzadkich mikrosiedliskach. [Q] łapie z daleka ich słaby impuls. Przebudzenie wymaga określonej cechy, a każda dołącza do kolonii z unikalnym bonusem.
2. **Maluchy z rolami:** opiekun grządek (sam sadzi i zbiera `GrowSpot`), latarnik (świeci w tunelach wokół norki), zwiadowca (raz na deszcz przynosi rzadki kęs).
3. **Pory roku:** Rosa → Upały → Ulewy → Mróz (kriobioza zamiast anhydrobiozy) jako kolejne sezony z własnym modyfikatorem.
4. **Drugie norki:** przeniesienie części kolonii do przejętej norki, żeby założyć wysuniętą bazę.

### Faza 4 — Prezentacja (równolegle od Fazy 2)
- Dźwięki dedykowane: linienie (trzask oskórka), trawienie (bulgot), wyklucie (pisk), Wielka Susza (narastający wiatr).
- Ręcznie dopracowane sprajty: wylinka z jajami, maluch 12×12, cysta, okrzemka.
- Ekran tytułowy z zoomem mikroskopu (GDD §5) i krótki trailer z pitchu z §1.
- Lokalizacja PL/EN (font `pixel_8px` ma już polskie znaki), teksty UI do tablicy tłumaczeń.

## 6. Ryzyka i jak je mierzymy
- **Zbyt szybkie linienia spłaszczą cel.** Rosnący koszt i limit poziomów; jeśli gracze maksują wszystko przed 2. sezonem, podnosimy `step`.
- **Timelapse w HUMID przyspiesza sezon** („śpij do deszczu”). To świadome: pozwala przyspieszyć, ale zbliża Wielką Suszę. Jeśli gracze nadużywają, timelapse poza suszą nie liczy deszczu.
- **Spawn zarodników jest rzadki** (~0,6 na chunk). Biolumen ma być późną cechą, a cysty dają dodatkowe zarodniki.
- **Pantry jest wspólna dla wszystkich norek** (uproszczenie MVP). Do decyzji w Fazie 3 razem z drugimi norkami.
