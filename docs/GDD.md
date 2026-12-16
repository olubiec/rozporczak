# Game Design Document — Project: Tardigrade (Rzut 3/4)

## 1. Wizja i rdzeń rozgrywki
Gra łączy przytulne, powolne urządzanie podziemnej norki i farmienie mikroorganizmów (*Stardew Valley*, *Core Keeper*) z krótkimi ekspedycjami po ciasnych, gęstych tunelach jednej kępki mchu. Klimat buduje kontrast między surową, wilgotną plątaniną ziemi i korzeni na zewnątrz a ciepłym, szczegółowym wnętrzem kryjówki (stara kora jak deski, meble z łupin, ciepłe lampy z grzybowymi kloszami).

**Główna pętla (Core Loop):**
1. **Norka (Baza w Gęstwinie):** Nawodnienie, zbiór wyrośniętych glonów i zarodników, uporządkowanie zapasów, rozbudowa i dekorowanie jamy.
2. **Ekspedycja:** Wyprawa ciasnymi korytarzami w górę (na nasłonecznioną koronę mchu po pyłek i świeżą rosę) lub w dół (do ciemnego podłoża po rzadkie zasoby i okrzemki).
3. **Zarządzanie wilgocią i decyzja podczas suszy:** Gdy nadchodzi fala suszy, gracz ocenia — zdąży wrócić do osłoniętej norki, czy musi zwinąć się w beczułkę tu i teraz, ryzykując porwanie przez wiatr?
4. **Konsekwencja i rozwój:** Powrót z łupem (albo droga powrotna z miejsca zrzutu po wietrze / założenie nowej norki), odblokowanie skrótów przez kruszenie zatorów i rozwój kryjówki.

---

## 2. Ruch i fizyka świata (Rzut z góry 3/4)
Rezygnujemy ze skakania oraz wspinania się po pionowych ścianach. Cała rozgrywka odbywa się w płynnym ruchu 8-kierunkowym po ciasnych jamach i korytarzach.

- **Pełzanie (`CRAWL`):** Spokojne, pulchne drepczenie w 8 kierunkach po podłożu z mchu, ziemi i gałązek. Prędkość bazowa jest celowo umiarkowana, żeby podkreślić mikroskalę i przytulny rytm gry.
- **Pływanie (`SWIM`):** Wejście do kałuży lub kieszeni wody (`WaterZone`) przełącza bohatera na płynne pływanie z lekką bezwładnością (delikatny poślizg przy zmianie kierunku).
- **Napięcie powierzchniowe wody:** Wyjście z kieszeni wody na suchy grunt stawia krótki, wyczuwalny opór (~`0.22 s` napierania w stronę brzegu), imitujący przebijanie błony powierzchniowej kropli w mikroskali.
- **Przejścia między warstwami kępki (`StrataPassage`):** Zamiast wspinaczki pionowej, kępka mchu składa się z połączonych pięter (jak poziomy kopalni). Przechodzisz między nimi przez naturalne otwory w korzeniach i nory prowadzące w górę (do Korony) lub w dół (do Podłoża).

---

## 3. Biologia przełożona na mechaniki

Wszystkie wartości liczbowe są zmiennymi `@export` w Godocie i podlegają strojeniu na etapie testów MVP.

### 3.1. Błona wodna i wilgotność (`hydration: 0.0 – 100.0`)
Aktywny niesporczak potrzebuje cienkiej warstwy wody wokół ciała.
- **Woda (`WaterZone`):** szybka regeneracja (`+25/s`).
- **Gęstwina (warstwa środkowa — nory i tunele):** powolna utrata (`-1.2/s`).
- **Podłoże (warstwa dolna — torf i korzenie):** minimalna utrata (`-0.5/s`), chłodno i wilgotno, ale ciemno.
- **Korona mchu (warstwa górna — słońce / UV):** szybka utrata (`-6.0/s` normalnie, `-12.0/s` podczas fali suszy).
- **Próg odwodnienia (`< 25%`):** prędkość ruchu spada o 40%, kolory na krawędziach ekranu lekko płowieją, pojawia się sucha winieta i sygnał dźwiękowy ostrzegający przed wyschnięciem.

### 3.2. Kryptobioza / Stan beczułki (`TUN`)
W obliczu suszy niesporczak wciąga 4 pary odnóży, wypiera wodę i wytwarza szklistą osłonę białkowo-cukrową (witryfikacja).
- **Czas zwijania (`curl_duration`):** `1.5 s` ciągłego przytrzymania przycisku. Ruch jest zablokowany; puszczenie przycisku wcześniej przerywa zwijanie.
- **Zasada „zdąż albo zapłać”:**
  - Zakończenie zwijania przy `hydration > 0` -> pełne bezpieczeństwo. Zatrzymanie zużycia wody, odporność na suszę, UV i (docelowo) drapieżniki.
  - Spadek `hydration` do `0` przed końcem zwijania -> **Szok osmotyczny (`DEHYDRATED`)**. Bohater traci przytomność, gubi niesione zasoby (poza 1 bezpiecznym slotem „w brzuchu”) i wybudza się dopiero po najbliższym deszczu w pobliskiej wilgotnej szczelinie.
- **Zachowanie w stanie `TUN`:** Niesporczak zamienia się w zwartą, matowo-bursztynową kulkę. Nie może się poruszać o własnych siłach; rozwija się po ponownym przytrzymaniu przycisku (lub automatycznie po nawodnieniu po timelapse).

### 3.3. Cykl pogody, Timelapse i porwanie przez wiatr (`WIND_DRIFT`)
Świat działa w czytelnych cyklach pogodowych:
1. **`HUMID` (Wilgotno / Rosisto):** Bezpieczny czas na eksplorację, zbieranie i urządzanie bazy.
2. **`DRYING_WARNING` (Ostrzeżenie — słońce i wiatr):** 20–30 sekund zapowiedzi. Światło od góry staje się ostrzejsze i cieplejsze, narasta szum wiatru, wskaźnik pogody w HUD sygnalizuje nadchodzącą suszę.
3. **`DROUGHT` (Susza):** Gwałtowny spadek wilgotności w koronie i na odsłoniętych przejściach. Zwinięcie się w `TUN` na dłużej niż `2.0 s` podczas suszy (lub ręczne uruchomienie czekania) włącza **Timelapse**.

**Przebieg Timelapse (3–5 s czasu rzeczywistego):**
- Sterowanie jest zablokowane, światło płynnie wędruje po kępce mchu, liście i korzenie kołyszą się od podmuchów.
- Wynik zależy od ekspozycji strefy (`ExposureZone`), w której gracz się zwinął:

| Typ strefy (`exposure`) | Szansa porwania przez wiatr | Przebieg zdarzenia |
| :--- | :--- | :--- |
| **`SHELTERED`** (norka/baza, głębokie tunele, podłoże) | **0%** | Bezpieczne przeczekanie do deszczu lub rosy. Budzisz się na miejscu, a uprawy w bazie zaliczają 1 cykl wzrostu. |
| **`PARTIAL`** (płytkie korytarze przy wyjściach) | **25%** | Zazwyczaj zostajesz na miejscu; przy silnym podmuchu możesz zostać przeturlany do sąsiedniej komory. |
| **`EXPOSED`** (korona mchu, otwarte polanki na szczycie) | **80%** | Podmuch porywa beczułkę. Krótka sekwencja przelotu/turlania nad kępką mchu i lądowanie w oddalonej kieszeni wodnej (`WindDropPoint`). |

### 3.4. Zgubiona norka vs nowy dom
Po wylądowaniu w obcym rejonie mapy nie ma sztucznego teleportu do bazy — gracz podejmuje decyzję:
- **Powrót do starej norki:** Klawisz `Q` wysyła zmysłowy impuls (delikatne dryfujące drobinki/wskaźnik na krawędzi ekranu pokazujący kierunek do głównej bazy). Powrót przez nieznane tunele często prowadzi do otwarcia stałego skrótu.
- **Założenie nowej norki:** W gęstwinie ukryte są naturalne, puste wnęki (`ShelterSpot`). Po oczyszczeniu zatoru można przejąć wnękę jako nową aktywną bazę. Stara norka **zostaje na mapie** z całym wyposażeniem i uprawami jako opuszczony przyczółek.

### 3.5. Sztylety gębowe (`PIERCE`) i przezroczysty brzuch
- Niesporczak używa pary wysuwanych sztyletów gębowych do nakłuwania komórek (odzyskiwanie kropli soku w terenie), zbierania zasobów oraz kruszenia miękkich barier z torfu i martwych korzonków (`SoftBarrier`).
- **Diegetyczne UI:** Półprzezroczysty środek ciała delikatnie przyjmuje kolor ostatnio zebranej/zjedzonej treści (ciepła oliwka po glonach, złoto po pyłku, lekka poświata po świecących zarodnikach).

---

## 4. Struktura jednej, ciągłej kępki mchu (3 warstwy)

Mapa jest gęsta i ciasna — korytarze mają zazwyczaj **2 do 4 kafelków szerokości**, przechodząc w przytulne, okrągłe jamy i rozlewiska wody.

1. **Warstwa górna — Korona mchu (`Canopy`):** Otwarte prześwity, mocne słońce, wysoka ekspozycja na wiatr (`EXPOSED`). Bogata w spadające ziarna pyłku i świeże krople rosy, ale bardzo szybko wysusza.
2. **Warstwa środkowa — Gęstwina (`Thicket`):** Główny labirynt ciasnych tuneli w splątanych gałązkach, ziemi i mchu. Tu znajduje się norka startowa, rozlewiska wodne, grządki pod glony oraz ukryte wnęki na alternatywną bazę.
3. **Warstwa dolna — Podłoże i torf (`Substrate`):** Ciemna, bardzo wilgotna sieć jam wśród korzeni i grzybni (`SHELTERED`). Wymaga światła (lamp lub świecącego pokarmu); docelowe źródło okrzemek, grzybów świetlnych i rzadkich materiałów.

---

## 5. Zakres MVP vs pełna gra

### Zakres MVP (M1–M4):
- **2 warstwy aktywne w Vertical Slice:** Gęstwina (norka startowa, ciasne tunele, kieszenie wodne, skrót zablokowany zatorami, oddalony obszar zrzutu po wietrze z 1 alternatywną wnęką) + wyjście do małego wycinka Korony mchu (strefa `EXPOSED` z pyłkiem). *(Wejście do Podłoża przygotowane jako zablokowane przejście pod rozwój po MVP).*
- **2 zasoby:** `PollenGrain` (pyłek z Korony) i `AlgaeCluster` (glony z wilgotnych jam, możliwe do posadzenia w bazie).
- **1 typ przeszkody:** `SoftBarrier` (zbity korek z torfu/gałązek do przekucia sztyletami, otwierający skrót między strefą zrzutu a bazą).
- **Klimat wnętrza bazy:** Podłoga z deseczek kory, drewniana rama/strop norki, 1 ciepła lampa z grzybowym kloszem (`PointLight2D`) oraz 2 miejsca pod uprawę (`GrowSpot`).
- **HUD i proste menu w stylu starego drewna i gabinetu przyrodnika.**

### Poza MVP (do wdrożenia po zatwierdzeniu feelingu):
- Pełna warstwa Podłoża (okrzemki, grzybnia, mikroplastik) i zaawansowane meblowanie norki (skrzynki z łupin, półki, dywaniki z mchu, różne klosze lamp).
- Biologiczne drzewko rozwoju (linienie / `Exuvium`: grubszy oskórek, twardsze sztylety, szybsze zwijanie, bioluminescencja).
- Mikrofauna: wrotki (wiry wodne), nicienie (drapieżniki w głębi), skoczogonki (wstrząsy na powierzchni strącające pyłek).
- System zapisu (`SaveSystem`), rozbudowany crafting i cykl pór roku.
