# Game Design Document — Project: Tardigrade (Kępka, 2D Side-View)

## 1. Wizja i rdzeń rozgrywki
Gra łączy przytulne, powolne prowadzenie naturalnej norki w kącie liściowym mchu z eksploracją w pełni dzikiego, pionowego przekroju kępki mchu w rzucie **2D z boku (side-view)**. Nie ma tu ludzkich konstrukcji. W realnej skali niesporczaka (~0,35 mm) świat tworzą **rośliny**: łodyżki mchu jak pnie, wielkie półprzezroczyste listki jak kładki i dachy, rude filce ryzoidów (mech nie ma korzeni), ziarna piasku jak głazy, a woda trzyma się ich jako filmy, meniski i mostki kapilarne. Biologia i skala: `docs/HABITAT_RESEARCH.md`.

**Główna pętla (Core Loop):**
1. **Naturalna Norka (Baza w Gęstwinie):** Kąt liściowy, czyli wklęsła kieszeń między łodyżką a nasadą żółknącego liścia, z meniskiem wody, który wysycha ostatni. Światło przesącza się przez bursztynowy liść. Regeneracja wilgoci i uprawa kolonii glonów na mokrej ścianie łodygi (`GrowSpot`).
2. **Ekspedycja po przekroju mchu:** Pełzanie w lewo i prawo po listkach, łodyżkach i filcu ryzoidów oraz wspinanie się mostkami kapilarnymi między trzema strefami kępki: w górę do nasłonecznionej **Korony** (po pyłek) oraz w dół do ciemnego, wilgotnego **Podłoża** (po glony i ukryte szczeliny).
3. **Zarządzanie wilgocią i decyzja podczas suszy:** Gdy nadchodzi fala suszy (`DRYING_WARNING -> DROUGHT`), gracz ocenia — zdąży ukryć się w osłoniętej jamie, czy zwinie się w beczułkę (`TUN`) na otwartym mchu, ryzykując porwanie przez wiatr?
4. **Konsekwencja i odblokowanie skrótów:** Powrót z miejsca zrzutu z wykorzystaniem zmysłu bazy (`Q`) lub przejęcie ukrytej wschodniej wnęki (`ShelterSpot`) i przekłucie sztyletami zatorów z filcu ryzoidów i martwych liści (`SoftBarrier`).

---

## 2. Ruch i fizyka świata (2D Side-View po krzywiznach)
Rezygnujemy zarówno z kafelkowych siatek `TileMapLayer`, jak i ze wspinaczki 360° po sufitach oraz klasycznego platformówkowego skakania:

- **Pełzanie po pochyłościach (`CRAWL`, `MOTION_MODE_GROUNDED`):** Niesporczak porusza się płynnie w lewo i w prawo wzdłuż wygiętych listków, łodyżek i ziaren piasku (nachylenie tras `< 55°`, `floor_max_angle = 62°`, `floor_snap_length = 8.0`). Korpus bohatera płynnie przechyla się równolegle do normalnej podłoża, zachowując przyczepność i grawitację bez skakania.
- **Ruch w wodzie (`WATER_CRAWL`, dawniej `SWIM`):** Niesporczaki słabo pływają, za to w wodzie chodzą pazurkami po każdej powierzchni. Wewnątrz `WaterZone` grawitacja znika, a bohater **przywiera do każdej ściany** (wspinaczka po łodydze w pionie). W otwartej toni porusza się tylko powolnym dryfem z niezgrabnym machaniem łapkami. Pionowe przejścia między strefami to **mostki kapilarne** (klepsydry) między listkami.
- **Woda zależna od pogody (`WaterZone.fill`):** `HUMID` daje pełne mostki i połączone komory (więcej tras). W `DRYING_WARNING` mostki chudną, a rosa znika. W `DROUGHT` zostają tylko meniski w kątach liściowych, czyli mapa schronień. Rozerwany mostek zamyka pionową trasę.
- **Napięcie powierzchniowe wody:** Wyjście z kieszeni wody na suchy mech stawia krótki, wyczuwalny opór (`0.22 s`) imitujący przebijanie błony powierzchniowej kropli w mikroskali.

---

## 3. Biologia przełożona na mechaniki

### 3.1. Błona wodna i wilgotność (`hydration: 0.0 – 100.0`)
- **Woda (`WaterZone`):** szybka regeneracja (`+30/s`).
- **Podłoże / Głębokie jamy (`SHELTERED`):** minimalna utrata (`0.2x` bazowej utraty).
- **Gęstwina (`PARTIAL`):** umiarkowana utrata (`1.0x`).
- **Korona mchu (`EXPOSED`):** silna utrata od słońca i wiatru (`1.8x`, potęgowana podczas fali `DROUGHT`).
- **Próg odwodnienia (`< 25%`):** prędkość ruchu spada o 35%, pojawia się sucha winieta oraz drżenie fiolki wilgoci w HUD.

### 3.2. Kryptobioza / Stan beczułki (`TUN`)
- **Czas zwijania (`curl_duration`):** `1.5 s` ciągłego przytrzymania przycisku zwijania (`Space`).
- **Zasada „zdąż albo zapłać”:**
  - Ukończenie zwijania przy `hydration > 0` -> stan `TUN`, pełna odporność na wysychanie i gotowość do przeczekania suszy (**Timelapse**).
  - Spadek `hydration` do `0` przed końcem zwijania lub podczas marszu -> **Szok osmotyczny (`DEHYDRATED`)**: upuszczenie niesionych zasobów (poza 1 bezpieczną porcją w brzuchu) i wybudzenie w aktywnej norce.

### 3.3. Cykl pogody, Timelapse i porwanie przez wiatr
1. **`HUMID`:** Rosisty, bezpieczny półmrok sprzyjający eksploracji.
2. **`DRYING_WARNING`:** Zapowiedź suszy; światło ociepla się i narasta szum wiatru.
3. **`DROUGHT`:** Gwałtowne wysychanie na powierzchni i w Koronie; aktywacja `TUN` uruchamia **Timelapse**:
   - `SHELTERED` (`0%` porwania) — bezpieczne przeczekanie + 1 cykl wzrostu glonów w `GrowSpot` i odnowienie zasobów.
   - `PARTIAL` (`35%` porwania).
   - `EXPOSED` (`85%` porwania) — podmuch przenosi beczułkę nad kępką do odległej wschodniej kieszeni wodnej (`WindDropPoint`).

### 3.4. Sztylety gębowe (`PIERCE`) i prześwit brzucha
- Przekłuwanie komórek glonów (`AlgaeCluster`), ziaren pyłku (`PollenGrain`) oraz kruszenie miękkich zatorów z torfu i korzonków (`SoftBarrier`).
- Treść w brzuchu delikatnie barwi półprzezroczyste wnętrze niesporczaka (`GutTintSprite`).

---

## 4. Struktura pionowego przekroju kępki mchu (`MossCrossSection`)

1. **Korona (`Canopy`, `y < 225`):** Żywe wierzchołki pędów: ciasne, zielone, jednowarstwowe listki z widoczną siatką komórek, kule rosy na czubkach, opadający pyłek. Pokarm to komórki liści i pyłek (`EXPOSED`).
2. **Gęstwina (`Thicket`, `225 <= y <= 525`):** Grube łodyżki-słupy, żółknące liście jak dachówki, **kąty liściowe z meniskami** (norka startowa i alternatywna wschodnia `ShelterSpot`), mostki kapilarne do Korony i Podłoża (`PARTIAL`).
3. **Podłoże (`Substrate`, `y > 525`):** Obumarłe, brązowe liście, filc rudych ryzoidów (materiał `SoftBarrier`), białe strzępki i świecące zarodniki (`GlowSpore`), ziarna kwarcu jak głazy, okrzemki i puste skorupki ameb. Najciemniej i najwilgotniej (`SHELTERED`). Kolonie glonów. W pełnej wersji: nicienie i drapieżny *Milnesium*. Ciemność uzasadnia zmysł `Q` (taksony bez oczu skupiają się w ciemnych mikrosiedliskach, Matsko i in. 2026).

---

## 5. Poza MVP (Notatki biologiczne do pełnej wersji)

- **Fauna kępki:** *Milnesium* (drapieżnik, je też mniejsze niesporczaki) jako „boss” Podłoża, patrolujące nicienie, wrotki (neutralne, odciągają drapieżnika), opancerzony *Echiniscus* jako NPC w Koronie.
- **Nowe biomy z realnych siedlisk:** torfowiec *Sphagnum* (labirynt w wielkich komórkach wodonośnych z porami), piasek międzyziarnowy na plaży (*Batillipes*), otwór krioknitowy na lodowcu (*Hypsibius klebelsbergi*). Patrz `HABITAT_RESEARCH.md` §5.

- **Anoksybioza (stojące, odtlenione kieszenie wody):** W głębokich, dusznych kieszeniach wody pozbawionych tlenu niesporczak nie zwija się w beczułkę (`TUN`), lecz puchnie i sztywnieje w bezruchu jak wyprostowany balonik — unikalne zagrożenie głębinowe i stan pośredni wymagający wypłukania świeżą wodą lub przeczekania zmiany warunków.
- **Intro z zoomem mikroskopowym (`0x -> 40x -> 100x -> 400x`):** Płynne przejście z menu głównego do rozgrywki w formie ciągłego zbliżenia obiektywu mikroskopu — od zwyczajnej, pozornie nieruchomej kępki mchu w lesie (`0x`), przez gąszcz listków (`40x`–`100x`), aż prosto do wnętrza wilgotnych tuneli w skali `400x`, gdzie w świetle przechodzącym i ciemnym polu budzi się półprzezroczysty niesporczak.
- **Linienie (Ecdysis):** W późniejszych etapach cyklu życiowego niesporczak może dosłownie wypełzać ze starej, szklanej skórki (np. jako reset/oczyszczenie statusów lub ślad zostawiany w kryjówce).
