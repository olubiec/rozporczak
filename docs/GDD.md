# Game Design Document — Project: Tardigrade (2D Side-View, Low-Res Cozy)

## 1. Wizja i rdzeń rozgrywki
Gra łączy przytulną opiekę nad naturalną kryjówką (uprawa mikroorganizmów, gromadzenie zapasów, odkrywanie skrótów) z krótkimi, pełnymi klimatu ekspedycjami przez pionowy przekrój jednej, ciągłej kępki mchu.

**Główna pętla (Core Loop):**
1. **Norka (Gęstwina):** Nawodnienie, zbiór wyrośniętych glonów, zaplanowanie krótkiego wyjścia.
2. **Ekspedycja:** Wyprawa po listkach, łodyżkach i filcu ryzoidów w górę (na słoneczną koronę mchu po pyłek i rosę) lub w dół (do ciemnego, wilgotnego podłoża po rzadkie zasoby).
3. **Zarządzanie wilgocią i decyzja podczas suszy:** Gdy nadchodzi fala suszy, gracz ocenia (biologia: beczułka przeżywa najlepiej przy **powolnym** wysychaniu, a w kącie liściowym woda schodzi najwolniej) — zdąży wrócić do osłoniętej jamy, czy musi zwinąć się w beczułkę tu i teraz, ryzykując porwanie przez wiatr?
4. **Konsekwencja i rozwój:** Powrót z łupem (albo droga powrotna z miejsca zrzutu po wietrze / przejęcie nowej wnęki jako bazy), przebicie skrótów z filcu ryzoidów i martwych liści oraz rozbudowa upraw.

---

## 2. Ruch i fizyka (2D Side-View bez skakania i bez wspinaczki 360°)

Niesporczak nie skacze jak bohater platformówki i nie chodzi do góry nogami po sufitach. Cały teren budowany jest jako organiczne, łagodne, kręte przejścia i naturalne kieszenie wody. Prędkość ok. `28–32 px/s` to ok. 1 długość ciała na sekundę, czyli w realnym zakresie (spacer 0,5, sprint 2 długości/s, Nirody i in. 2021). Pazurki działają jak kotwiczki, więc gładki kwarc może być śliski, a liście i ryzoidy przyczepne.

- **Pełzanie po pochyłościach (`CRAWL`):** Spokojne, powolne, „miśkowate” drepczenie w lewo i prawo (`~28–32 px/s` w skali `320x180`). Korytarze i korzenie mają łagodne nachylenia (`< 58°`), po których niesporczak wchodzi płynnie, miękko pochylając swoją sylwetkę zgodnie z krzywizną podłoża (`get_floor_normal()`).
- **Realistyczne „chodzenie w wodzie” (`SWIM`):** Prawdziwe niesporczaki nie pływają zwinnie jak ryby — one chodzą w wodzie:
  - W otwartej przestrzeni kieszeni wody (`WaterZone`, z dala od ścian/korzeni) ruch jest wolniejszy, lekko dryfujący i niezdarny (`~22 px/s`), a łapki powoli wiosłują w poszukiwaniu oparcia.
  - Gdy niesporczak zbliży się w wodzie do ściany, korzenia lub podłoża, jego pazurki „łapią” roślinność — zyskuje wtedy wyraźnie pewniejszy napęd i kontrolę (`~38 px/s`), co pozwala sprawnie pokonywać pionowe, zalane wodą kominy między piętrami mchu.
- **Woda zależna od pogody (docelowo `WaterZone.fill`):** po deszczu mostki kapilarne są pełne i łączą komory. Przy wysychaniu chudną i się rozrywają, a w suszy zostają tylko meniski w kątach liściowych, czyli mapa schronień. Woda nasiąka od podstawy łodyg w górę (badanie *Syntrichia*, AoB Plants 2023), więc Korona wysycha pierwsza.
- **Napięcie powierzchniowe wody:** Wyjście z kropli/kieszeni wody na suchy grunt wymaga krótkiego, wyczuwalnego „przebicia błony” (`~0.22 s` oporu na krawędzi tafli), co podkreśla mikroskopową skalę.

---

## 3. Biologia przełożona na mechaniki

Wszystkie parametry liczbowe są zmiennymi `@export` w Godocie, skalibrowanymi pod rozdzielczość `320x180`.

### 3.1. Błona wodna i wilgotność (`hydration: 0.0 – 100.0`)
- **Woda (`WaterZone`):** szybka regeneracja (`+25/s`).
- **Gęstwina (warstwa środkowa):** powolna utrata (`-1.5/s`).
- **Podłoże (warstwa dolna — torf i korzenie):** minimalna utrata (`-0.5/s`).
- **Korona mchu (warstwa górna — słońce / UV):** szybka utrata (`-6.0/s` normalnie, `-12.0/s` podczas suszy).
- **Próg odwodnienia (`< 25%`):** prędkość spada o 40%, kolory na krawędziach ekranu lekko płowieją, pojawia się delikatna sucha winieta i sygnał ostrzegawczy.

### 3.2. Kryptobioza / Stan beczułki (`TUN`)
W obliczu suszy niesporczak wciąga wszystkie 4 pary łapek, wypiera wodę i wytwarza szklistą osłonę (anhydrobioza / witryfikacja).
- **Czas zwijania (`curl_duration`):** `1.5 s` ciągłego przytrzymania przycisku (ruch zablokowany; puszczenie przycisku przerywa animację).
- **Zasada „zdąż albo zapłać”:**
  - Zakończenie zwijania przy `hydration > 0` -> pełne bezpieczeństwo: pauza zużycia wilgoci, odporność na suszę, UV i (docelowo) drapieżniki.
  - Spadek `hydration` do `0` przed końcem zwijania -> **Szok osmotyczny (`DEHYDRATED`)**. Gracz traci przytomność, upuszcza niesione zasoby (poza 1 bezpiecznym slotem „w brzuchu”) i budzi się dopiero po kolejnym deszczu w pobliskiej wilgotnej szczelinie.
- **Fizyka w stanie `TUN`:** Niesporczak staje się zwartą, matowo-bursztynową kulką, która podlega grawitacji i może powoli staczać się po stromszych pochyłościach.

### 3.3. Cykl pogody, Timelapse i porwanie przez wiatr (`WIND_DRIFT`)
1. **`HUMID` (Wilgotno / Rosisto):** Bezpieczny czas na eksplorację i prace w bazie.
2. **`DRYING_WARNING` (Wysychanie — 20–30 s):** Światło od góry robi się ostrzejsze i cieplejsze, narasta szum wiatru. Czas na powrót lub szukanie osłoniętej szczeliny.
3. **`DROUGHT` (Susza):** Gwałtowny spadek wilgotności w koronie i na odsłoniętych łodygach. Zwinięcie się w `TUN` na dłużej niż `2.0 s` w trakcie suszy (lub ręczne przeczekanie) uruchamia **Timelapse** (3–5 s czasu rzeczywistego).

| Typ strefy (`exposure`) | Szansa porwania przez wiatr | Efekt Timelapse |
| :--- | :--- | :--- |
| **`SHELTERED`** (norka/baza w kącie liściowym, głębokie szczeliny, podłoże) | **0%** | Bezpieczne przeczekanie do deszczu/rosy. Budzisz się na miejscu, a uprawy w bazie zaliczają 1 cykl wzrostu. |
| **`PARTIAL`** (gęstwina łodyg) | **25%** | Zazwyczaj zostajesz na miejscu; przy silnym podmuchu staczasz się w dół do pobliskiej kieszeni. |
| **`EXPOSED`** (korona mchu, otwarty szczyt) | **80%** | Silny poryw wyrywa beczułkę. Krótka sekwencja przelotu/turlania nad kępką mchu i wpadnięcie do oddalonej kieszeni wodnej (`WindDropPoint`). |

### 3.4. Zgubiona norka vs nowy dom
Po wylądowaniu w nieznanym rejonie kępki gracz ma pełną swobodę wyboru:
- **Powrót do starej norki:** Impuls pod `Q` wskazuje kierunek do głównej bazy. Droga powrotna przez nieznane tunele często pozwala otworzyć skrót od drugiej strony.
- **Założenie nowej norki:** W mchu istnieją naturalne, osłonięte kąty liściowe z meniskiem wody (`ShelterSpot`). Można przejąć wnękę jako nową bazę — stara norka **zostaje na mapie** wraz ze wszystkimi uprawami i zapasami.

### 3.5. Sztylety gębowe (`PIERCE`) i półprzezroczysty brzuch
- Niesporczak wysuwa z rurkowatego pyszczka parę jasnych sztyletów gębowych do zbierania zasobów, wysysania kropli soku z komórek roślinnych oraz kruszenia miękkich zatorów z torfu (`SoftBarrier`).
- **Diegetyczne UI (`GutTintSprite`):** Na oddzielnej półprzezroczystej warstwie w centrum tułowia widać kolor ostatniego posiłku/niesionej treści (przygaszona oliwka `#7EA84E` po glonach, ciepłe złoto `#FFE36E` po pyłku).

---

## 4. Świat — przekrój jednej, dzikiej kępki mchu

Cała mapa to ciasna, włóknista struktura wnętrza poduszki mchu (łodygi, fyloidy, ryzoidy, gnijące włókna) — bez otwartych, ziemnych jaskiń i bez „ziemi z trawką”. Korytarze mają `24–38 px` prześwitu, komory maks. `50–70 px`. Składa się z 3 płynnie połączonych warstw pionowych oraz bogatych warstw **częściowo niedostępnej natury** w tle i na pierwszym planie:
1. **Korona mchu (Góra):** Jasne słońce, snopy światła, ekspozycja na UV i wiatr (`EXPOSED`), spadające ziarna pyłku, wiszące krople rosy.
2. **Gęstwina (Środek):** Kręte przejścia między grubymi łodyżkami i żółknącymi listkami ułożonymi jak dachówki (`PARTIAL` / `SHELTERED`). Tu leży **naturalna norka startowa**: kąt liściowy, czyli wklęsła kieszeń między łodyżką a nasadą listka, z meniskiem wody, bursztynowym światłem przez liść i świecącą grzybnią (zero cegieł, desek czy prostokątnych pokoi).
3. **Podłoże i chwytniki (Dół):** Obumarłe brązowe listki, ciemny mokry torf, rudy filc ryzoidów (mech nie ma korzeni), białe strzępki grzybów, ziarna kwarcu wielkie jak głazy (`7–70 px`), okrzemki i puste skorupki ameb. Wilgotne szczeliny (`SHELTERED`), w tym liczne ślepe mikropęknięcia, w które nie da się wejść. Najciemniejsza strefa, co uzasadnia zmysł `Q`: taksony bez oczu skupiają się w ciemnych mikrosiedliskach (Matsko i in. 2026).

---

## 5. Zakres MVP vs pełna gra

### Zakres MVP (M1–M4):
- **Jedna ciągła mapa przekroju (`MossCrossSection.tscn`, ok. 3–4 ekrany szerokości x 2.5–3 wysokości):** Korona, Gęstwina z naturalną norką startową, kieszenie wody jako połączenia pionowe, skrót zablokowany miękkim zatorem, oddalona strefa zrzutu po wietrze z 1 alternatywną wnęką (`ShelterSpot`) oraz fragment mrocznego Podłoża.
- **2 zasoby:** `PollenGrain` (ziarno pyłku z Korony) i `AlgaeCluster` (glony z wilgotnych jam, sadzone w bazie na `GrowSpot`).
- **1 przeszkoda:** `SoftBarrier` (zbity torf/korzonki do przekucia sztyletami).
- **Kompaktowy, niskorozdzielczościowy HUD w stylu starego drewna i mosiądzu.**

### Poza MVP (do rozbudowy po zatwierdzeniu prototypu):
- **Biologiczne drzewko rozwoju (linienie / `Exuvium`):** grubszy oskórek, twardsze sztylety, szybsze zwijanie, większy zapas w brzuchu, bioluminescencja.
- **Anoksybioza:** w stojących, głębokich kieszeniach wody bez tlenu niesporczak sztywnieje i puchnie w bezruchu zamiast zwijać się w `TUN`.
- **Kolejne surowce i mikrofauna:** okrzemki, zarodniki grzybów, mikroplastik (twardy, ale zatruwa uprawy); wrotki (wiry wodne), nicienie (drapieżniki w podłożu — obrona przez `TUN`), skoczogonki (strącają pyłek i krople z powierzchni).
- **Fauna z biologii:** drapieżny *Milnesium* (je wrotki, nicienie i mniejsze niesporczaki) jako „boss” Podłoża, opancerzony *Echiniscus* jako NPC Korony.
- **Wydarzenie „Ślimak”:** ślimaki realnie przenoszą niesporczaki, ale ich śluz szkodzi beczułkom. Daje to szybki transport po mapie z ryzykiem.
- **Nowe biomy z realnych siedlisk:** torfowiec *Sphagnum*, piasek plaży (*Batillipes*), otwór krioknitowy na lodowcu (`HABITAT_RESEARCH.md` §5).
- **Intro z zoomem mikroskopowym:** płynne zbliżenie `0x -> 40x -> 100x -> 400x` od zwykłej kępki mchu w głąb norki.
