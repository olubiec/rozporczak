# Game Design Document — Project: Tardigrade (Kępka, 2D Side-View)

## 1. Wizja i rdzeń rozgrywki
Gra łączy przytulne, powolne prowadzenie naturalnej norki w korzeniach mchu z eksploracją w pełni dzikiego, pionowego przekroju kępki mchu w rzucie **2D z boku (side-view)**. Nie ma tu ludzkich konstrukcji (zero cegieł, desek i prostokątnych korytarzy) — cały świat tworzą organiczne masy ziemi i splątanych korzeni, grube poduszki mchu oraz półprzezroczyste kieszenie i wiszące krople wody.

**Główna pętla (Core Loop):**
1. **Naturalna Norka (Baza w Gęstwinie):** Wnęka pod grubym łukiem korzenia wyścielona gęstym mchem i oświetlona naturalnymi świecącymi grzybkami; regeneracja wilgoci i uprawa glonów w ziemnych nieckach (`GrowSpot`).
2. **Ekspedycja po przekroju mchu:** Pełzanie w lewo i prawo po falujących stokach i korzeniach oraz przepływanie pionowymi kominami wodnymi między trzema strefami kępki: w górę do nasłonecznionej **Korony** (po pyłek) oraz w dół do ciemnego, wilgotnego **Podłoża** (po glony i ukryte szczeliny).
3. **Zarządzanie wilgocią i decyzja podczas suszy:** Gdy nadchodzi fala suszy (`DRYING_WARNING -> DROUGHT`), gracz ocenia — zdąży ukryć się w osłoniętej jamie, czy zwinie się w beczułkę (`TUN`) na otwartym mchu, ryzykując porwanie przez wiatr?
4. **Konsekwencja i odblokowanie skrótów:** Powrót z miejsca zrzutu z wykorzystaniem zmysłu bazy (`Q`) lub przejęcie ukrytej wschodniej wnęki (`ShelterSpot`) i przekłucie sztyletami naturalnych zatorów z torfu (`SoftBarrier`).

---

## 2. Ruch i fizyka świata (2D Side-View po krzywiznach)
Rezygnujemy zarówno z kafelkowych siatek `TileMapLayer`, jak i ze wspinaczki 360° po sufitach oraz klasycznego platformówkowego skakania:

- **Pełzanie po pochyłościach (`CRAWL`, `MOTION_MODE_GROUNDED`):** Niesporczak porusza się płynnie w lewo i w prawo wzdłuż falujących stoków mchu i korzeni (nachylenie tras `< 55°`, `floor_max_angle = 62°`, `floor_snap_length = 8.0`). Korpus bohatera płynnie przechyla się równolegle do normalnej podłoża, zachowując przyczepność i grawitację bez skakania.
- **Pływanie (`SWIM`):** Wejście do kieszeni lub wiszącej kropli wody (`WaterZone`) zeruje grawitację i przełącza bohatera na płynne pływanie w 360° z delikatną bezwładnością. Pionowe kominy wodne łączą Gęstwinę z Koroną i Podłożem.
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

1. **Warstwa górna — Korona (`Canopy`, `y < 225`):** Nasłonecznione poduszki mchu między wysokimi łodygami, snopy światła z góry, opadające pyłki i zawieszone krople rosy (`EXPOSED`).
2. **Warstwa środkowa — Gęstwina (`Thicket`, `225 <= y <= 525`):** Kręte, falujące jamy wśród korzeni, naturalna norka startowa pod łukiem korzenia, kieszenie wodne, komin wodny do Korony oraz alternatywna wschodnia wnęka.
3. **Warstwa dolna — Podłoże (`Substrate`, `y > 525`):** Wilgotne, chłodne pieczary z ciemnego torfu, wiszących chwytników i świecących zarodników (`SHELTERED`), obfite w glony oraz niedostępne mikro-szczeliny dodające wrażenia dzikiego podziemia.

---

## 5. Poza MVP (Notatki biologiczne do pełnej wersji)

- **Anoksybioza (stojące, odtlenione kieszenie wody):** W głębokich, dusznych kieszeniach wody pozbawionych tlenu niesporczak nie zwija się w beczułkę (`TUN`), lecz puchnie i sztywnieje w bezruchu jak wyprostowany balonik — unikalne zagrożenie głębinowe i stan pośredni wymagający wypłukania świeżą wodą lub przeczekania zmiany warunków.
- **Intro z zoomem mikroskopowym (`0x -> 40x -> 100x -> 400x`):** Płynne przejście z menu głównego do rozgrywki w formie ciągłego zbliżenia obiektywu mikroskopu — od zwyczajnej, pozornie nieruchomej kępki mchu w lesie (`0x`), przez gąszcz listków (`40x`–`100x`), aż prosto do wnętrza wilgotnych tuneli w skali `400x`, gdzie w świetle przechodzącym i ciemnym polu budzi się półprzezroczysty niesporczak.
- **Linienie (Ecdysis):** W późniejszych etapach cyklu życiowego niesporczak może dosłownie wypełzać ze starej, szklanej skórki (np. jako reset/oczyszczenie statusów lub ślad zostawiany w kryjówce).
