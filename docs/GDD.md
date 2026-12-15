# Game Design Document — Project: Tardigrade

## 1. Wizja i rdzeń rozgrywki
Gra łączy przytulne zarządzanie kryjówką (urządzanie norki, uprawa mikroorganizmów, kolekcjonowanie) z krótkimi, pełnymi napięcia ekspedycjami w głąb i na szczyt jednej, ręcznie zaprojektowanej kępki mchu.

**Główna pętla (Core Loop):**
1. **Baza (Gęstwina):** Nawodnienie, zbiór wyrośniętych zasobów (glony, zarodniki), przygotowanie do wyjścia.
2. **Ekspedycja:** Wyprawa w górę (po pyłek i świeże krople, pod ryzykiem UV i wiatru) lub w dół (po okrzemki, grzybnię i rzadkie materiały).
3. **Zarządzanie wilgocią i decyzja podczas suszy:** Gdy nadchodzi fala suszy, gracz ocenia — zdąży wrócić do kryjówki, czy zwija się w beczułkę tu i teraz, ryzykując porwanie przez wiatr?
4. **Konsekwencja i rozwój:** Powrót z łupem (lub droga powrotna z miejsca zrzutu po wietrze / założenie nowej norki), rozbudowa kryjówki i odblokowanie biologicznych ulepszeń.

---

## 2. Biologia przełożona na mechaniki

Wszystkie parametry liczbowe są zmiennymi `@export` w Godocie i podlegają strojeniu w trakcie testów MVP.

### 2.1. Błona wodna i wilgotność (`hydration: 0.0 – 100.0`)
Niesporczaki do aktywnego życia potrzebują cienkiej warstwy wody wokół ciała.
- **Woda (`WaterZone`):** szybka regeneracja (`+25/s`).
- **Strefa środkowa (Gęstwina):** powolna utrata wilgoci (`-1.5/s`).
- **Podłoże (Głębia):** minimalna utrata (`-0.5/s`) — chłodno i wilgotno, ale ciemno.
- **Korona mchu (Słońce / UV):** szybka utrata (`-6.0/s` normalnie, `-12.0/s` podczas fali suszy).
- **Próg odwodnienia (`< 25%`):** prędkość pełzania spada o 40%, kolory ekranu lekko płowieją, pojawia się sucha winieta i sygnał dźwiękowy przypominający o konieczności zwinięcia.

### 2.2. Kryptobioza / Stan beczułki (`TUN`)
W obliczu suszy niesporczak wciąga 4 pary odnóży, usuwa wodę z organizmu i przechodzi w stan witryfikacji (szklista osłona białkowo-cukrowa z trehalozy i białek TDP).
- **Czas zwijania (`curl_duration`):** `1.5 s` ciągłego przytrzymania przycisku. Ruch jest wtedy zablokowany. Zwolnienie przycisku przed końcem przerywa animację.
- **Zasada „zdąż albo zapłać”:**
  - Jeśli proces zwijania zakończy się przy `hydration > 0` -> pełne bezpieczeństwo. Zatrzymanie zużycia wody, odporność na UV, temperaturę i (docelowo) drapieżniki.
  - Jeśli `hydration` spadnie do `0` przed zakończeniem zwijania -> **Szok osmotyczny (`DEHYDRATED`)**. Gracz traci przytomność, upuszcza niesione zasoby (z wyjątkiem 1 porcji zjedzonej „w brzuchu”) i budzi się dopiero po kolejnym deszczu z minimalnym poziomem energii w najbliższej wilgotnej szczelinie.
- **Fizyka w stanie `TUN`:** niesporczak zamienia się w drobną, twardą bursztynową kulkę, która podlega grawitacji i może staczać się po pochyłościach.

### 2.3. Cykl pogody, Timelapse i porwanie przez wiatr (`WIND_DRIFT`)
Świat operuje w czytelnych cyklach pogodowych zamiast realistycznego zegara 24h:
1. **`HUMID` (Wilgotno / Rosisto):** Bezpieczny czas na eksplorację i prace w bazie.
2. **`DRYING_WARNING` (Ostrzeżenie — słońce przygrzewa):** 20–30 sekund zapowiedzi. Światło od góry robi się ostrzejsze i cieplejsze, krople lekko parują, rośnie szum wiatru. Czas na powrót lub szukanie osłoniętej szczeliny.
3. **`DROUGHT` (Susza):** Gwałtowny spadek wilgotności w koronie i gęstwinie. Jeśli gracz zwinie się w `TUN` na dłużej niż `2.0 s` w trakcie suszy (lub ręcznie uruchomi czekanie), włącza się sekwencja **Timelapse**.

**Jak działa Timelapse (3–5 sekund czasu rzeczywistego):**
- Sterowanie jest zablokowane, oświetlenie szybko wędruje po kępce mchu, tło delikatnie faluje od wiatru.
- Wynik zależy od typu strefy (`ShelterExposure`), w której gracz się zwinął:

| Typ strefy (`exposure`) | Szansa porwania przez wiatr | Przebieg zdarzenia |
| :--- | :--- | :--- |
| **`SHELTERED`** (baza, głębokie szczeliny, pod korzeniem) | **0%** | Bezpieczne przeczekanie do deszczu/rosy. Budzisz się w tym samym miejscu, a rośliny w bazie zaliczają 1 cykl wzrostu. |
| **`PARTIAL`** (gęstwina łodyg) | **25%** | Zazwyczaj budzisz się na miejscu; przy silnym podmuchu staczasz się do sąsiedniego korytarza niżej. |
| **`EXPOSED`** (korona mchu, otwarte krawędzie) | **80%** | Silny podmuch porywa beczułkę. Krótka, dynamiczna sekwencja przelotu/turlania nad kępką mchu i lądowanie w jednej z oddalonych kieszeni wodnych (`WindDropPoint`). |

### 2.4. Zgubiona norka vs nowy dom
Po wylądowaniu w obcym rejonie mapy gracz ma dwie równe ścieżki (zero sztucznej teleportacji):
- **Powrót do starej bazy:** Użycie impulsu zmysłowego (`Q`) wyświetla delikatny kierunkowy ślad (dryfujące drobinki/strzałka na krawędzi ekranu) w stronę głównej norki. Gracz przedziera się z powrotem, często otwierając skrót z drugiej strony.
- **Założenie nowej norki:** Na mapie istnieją naturalne, wilgotne wnęki (`PotentialShelter`). Gracz może oczyścić wnękę sztyletami i ustawić ją jako nową aktywną bazę. Stara baza **nie znika** — zostaje na mapie z dotychczasowymi uprawami jako opuszczony przyczółek.

### 2.5. Ruch i fizyka wody
- **Pełzanie (`CRAWL`):** Powolny, miękki ruch po podłożu (bez klasycznego wysokiego skoku jak w platformówkach).
- **Wspinaczka (`CLIMB`):** Przyczepianie się pazurkami do dedykowanych pionowych i skośnych łodyg mchu (warstwa `ClimbableZone`). Pozwala swobodnie poruszać się w pionie bez frustrujących bugów kolizji na rogach sufitów.
- **Pływanie (`SWIM`):** W kieszeniach wody (`WaterZone`) grawitacja znika — niesporczak pływa płynnie w 360° z lekką bezwładnością.
- **Napięcie powierzchniowe:** Wyjście z kropli wody na suche podłoże wymaga krótkiego, wyczuwalnego „pchnięcia” (~0.25 s oporu na granicy tafli), co podkreśla mikroskopową skalę.

### 2.6. Sztylety gębowe (`PIERCE`) i przezroczysty brzuch
- Zamiast narzędzi i kilofów niesporczak wysuwa z pyszczka parę sztyletów gębowych.
- Służą do: wysysania soku z komórek mchu (drobne uzupełnienie wilgoci w terenie), zbierania zasobów oraz kruszenia miękkich przegród (zbity torf, stare ścianki komórkowe).
- **Diegetyczne UI:** Półprzezroczysty brzuch bohatera delikatnie zmienia kolor zależnie od ostatniego posiłku/niesionej treści (zielonkawy po glonach, złoty po pyłku, lekka poświata po grzybach z głębi).

---

## 3. Świat — przekrój jednej kępki mchu

Mapa jest jedna, ciągła i podzielona na wyraźne warstwy pionowe:
1. **Korona mchu (Góra):** Jasne, ciepłe światło, ekspozycja na UV i wiatr (`EXPOSED`). Źródło ziaren pyłku i świeżych kropel rosy.
2. **Gęstwina (Środek):** Labirynt zielonych łodyg, liści i kieszeni wodnych (`PARTIAL` / `SHELTERED`). Tu startuje gracz i tu znajdują się najlepsze miejsca na bazę oraz uprawy glonów.
3. **Podłoże i chwytniki (Dół):** Ciemny torf, splątana grzybnia, chłodna wilgoć (`SHELTERED`). Źródło okrzemek, świecących zarodników i (po MVP) mikroplastiku oraz siedlisko drapieżnych nicieni.

---

## 4. Zakres zasobów i rozwoju (MVP vs pełna gra)

### W MVP (tylko to, co potwierdza feeling i pętlę):
- **2 zasoby:**
  1. `PollenGrain` (Ziarno pyłku) — spada w koronie mchu (wymaga wyprawy w górę).
  2. `AlgaeCluster` (Kępka glonów) — rośnie w wilgotnych strefach; można ją posadzić w bazie, by stworzyć stały zapas wilgotnego żelu.
- **1 typ przeszkody:** `SoftPeatBarrier` — miękka przegroda z torfu/martwej tkanki, którą da się przebić sztyletami, otwierając skrót do bazy.
- **1 baza startowa + 1 alternatywna wnęka do przejęcia** po porwaniu przez wiatr.

### Poza MVP (do rozbudowy po zatwierdzeniu prototypu):
- **Biologiczne drzewko rozwoju (linienie / `Exuvium`):** grubszy oskórek (wolniejsze wysychanie), mocniejsze sztylety (kruszenie okrzemek i mikroplastiku), szybsze zwijanie w `TUN`, większa pojemność brzucha, bioluminescencja.
- **Kolejne surowce:** Okrzemki (szklane pancerzyki do budowy konstrukcji i filtrów), Zarodniki grzybów (uprawy podziemne), Mikroplastik (twardy materiał późnej gry, zatruwający pobliskie uprawy).
- **Mikrofauna:** Wrotki (tworzą wiry wodne pomagające w transporcie), Nicienie (drapieżniki w podłożu — obrona przez `TUN`), Skoczogonki (giganty na powierzchni strącające pyłek i krople).
- **Przekopywanie korków wodnych:** Puszczanie zatrzymanych kieszeni wody w dół tuneli, aby nawadniać wybrane komory bazy.
