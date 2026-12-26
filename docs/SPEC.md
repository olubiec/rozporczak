# SPEC: twarda specyfikacja MVP i Vertical Slice

Ten dokument jest **kontraktem**. Gdy kod i SPEC się różnią, poprawiamy kod albo świadomie zmieniamy SPEC w tym samym commicie.

Inne dokumenty:
- Dlaczego tak: [`VISION.md`](VISION.md), [`LOOPS.md`](LOOPS.md).
- Kto co robi: [`TASKS.md`](TASKS.md).

**Uwaga:** ekonomia, sen, beczułki i zapis zmieniły się po napisaniu tego pliku. Zmiany są w [§0.4](#04-co-gra-robi-inaczej) i mają pierwszeństwo przed dalszymi sekcjami.

Każda liczba w tym pliku jest wartością startową. Leży w zasobie strojenia (§0.3), nigdy na sztywno w kodzie.

---

## 0. Ustalenia

### 0.1 Zakres

| | **Vertical Slice (VS)** | **MVP** |
|---|---|---|
| Czas gry | ~15 min, dni 1–3 | ~60 min, rok = 12 dni |
| Świat | cała kępka, ale bramy dalej niż beczułka 1 zamknięte | cała kępka |
| Cel | udowodnić hak: „zrobiłem farmę, woda płynie moim kanałem” | udowodnić rok: progres, utrzymanie, Wielka Susza |
| Jakość | finalny feel ruchu, pędzla, wody i skubania; grafika może być zastępcza | wszystko spójne z ART_BIBLE |

Mechaniki oznaczone **[VS]** muszą działać w Vertical Slice. Te z **[MVP]** dochodzą później.

### 0.2 Twarde ustalenia (nie negocjujemy bez zmiany tego pliku)

1. Rozdzielczość 320×180, skalowanie całkowite, fizyka 60 Hz. Wszystko w pikselach świata.
2. Jedna waluta: **µg glonów**. Wszystkie wartości w µg są liczbami z dokładnością do 0,1 i zapisywane jako `int` dziesiątych (`belly_dmg = 120` = 12,0 µg), żeby uniknąć dryfu floatów.
3. **Zachowanie masy** (W2): ziemia i woda nie powstają ani nie znikają poza jawnie wymienionymi miejscami: deszcz, parowanie, wsiąkanie, Źródło.
4. Świat jest skończony: x ∈ [−1536, 1536], ściana kwarcu na krawędzi, dno kwarcowe.
5. **Kara miękka** (W11): nic nie kasuje bazy, zapisu, odblokowań ani mapy.
6. Czas gry stoi, gdy otwarta jest mapa, pauza albo menu.
7. Wszystkie losowania (pogoda, masa dzikich kępek) są deterministyczne z `seed + day`. Wczytanie zapisu nie przelosowuje pogody.
8. Sterowanie: klawiatura + mysz jako podstawa, pad jako drugi. Sprawdza to gracz czy pad przy każdej mechanice.

### 0.3 Kontrakt danych i zdarzeń

To jest granica między **systemami** (Anti-Gravity) a **feelem** (Claude). Szczegóły w [`TASKS.md`](TASKS.md#kontrakt).

- **Strojenie:** `res://data/tuning/*.tres`, czyli zasoby klas z `src/resources/tuning/`.
  - `feel.tres` (ruch, pędzel, kamera, juice, woda): **właściciel Claude**.
  - `economy.tres` (µg, czasy, capy): **właściciel Claude**, bo ekonomia to przyjemność.
  - `world.tres` (dzień, pogoda, stemple): **właściciel Anti-Gravity**.
- **Zdarzenia:** systemy **emitują** sygnały w `EventBus` (lista w §17). Warstwa feelu je **słucha** i dokłada dźwięk, cząstki, hitstop i drgania.
- Systemy nie wołają `Juice` bezpośrednio, a feel nie zmienia stanu gry. Wyjątek: ruch i pędzel gracza są w całości po stronie feelu.

### 0.4 Co gra robi inaczej

Decyzje podjęte po teście i wdrożone. Gdy dalsza sekcja mówi co innego, **wygrywa ta tabela**. Liczby: `src/resources/tuning/`.

| Temat | Było w planie | Jest w grze |
|---|---|---|
| Jednostka jedzenia (§6, §7) | µg w dziesiątych | **kęs**. Brzuch mieści 3 kęsy (więcej z cechą), rodzaje: glony, pyłek, okrzemki, zarodniki |
| Kopanie (§2) | 0,2 µg | nie kosztuje jedzenia, ale wysusza 1,6× szybciej, w filcu 2× |
| Kępka dzika (§6) | 6–14 µg | 2–3 kęsy, odrasta po 3 dobach |
| Kępka posadzona (§6) | cap 8–12 µg, do pełna w noc | +1 kęs na wilgotną dobę, mieści 3, po 3 wilgotnych dobach 4 |
| Limit grządek (M6-E9) | 24 | 6, +2 za każdą obudzoną beczułkę, najwyżej 12 |
| Spiżarnia (§7) | 40 µg | 40 kęsów, +15 za każdą obudzoną beczułkę |
| Koszt nocy (§7, §11) | 3 µg i 2 µg | 2 kęsy gracz, 1 kęs domownik; we dwoje podwójnie dla graczy |
| Głód (M7-E2) | dzień krótszy o 30 s | pobudka z 60% wilgoci i chwilowe osłabienie |
| Sen (§9, M9-E2) | w każdej chwili | dopiero od Wysychania, w norce: przytrzymaj zwijanie aż do końca. Kto zwinął się wcześniej, zasypia sam o zmierzchu. Podpowiedź „Hold [X] to sleep” stoi przy norce |
| Zmiana domu (§9, nisze) | zajęcie niszy od razu | obca norka daje schronienie od pierwszego wejścia. Domem zostaje po 2 nocach z rzędu, za 6 kęsów ze spiżarni i po drugim, potwierdzającym naciśnięciu (`settle_nights`, `move_food`, `move_confirm_s`) |
| Linienie, gdy czegoś brak | przycisk nieczynny | ten sam przycisk mówi, czego brakuje i jak to zdobyć (`GameState.molt_how`) |
| Mapa (§12) | materiały w uproszczonych kolorach | prawdziwy obraz świata z gry pod mgłą, przebyta droga kropkami, brzeg świata, 3 przybliżenia |
| Zielnik | karty z ikonami | Moss Book: 34 karty w 5 działach (zakładki, najwyżej 8 kart w dziale, bez przewijania), każda z szerokim zdjęciem z gry i opisem (`Herbarium.CARDS`). Nieprzeczytana karta ma zieloną kropkę na liście i zakładce, liczbę w pauzie i na HUD; znika po otwarciu karty (`GameState.herbarium_new`). Księga otwiera się na pierwszej nowej karcie |
| Deszcz | cząsteczki nad ekranem | krople lądują na pierwszym gruncie albo na wodzie; pod wodą i pod dachem nie pada |
| Rozmiar świata | nieokreślony | skończony: 3072 × 760 px, na brzegach ściana kwarcu |
| Beczułka 2 (§10) | grzybnia i 20 µg | 20 kęsów ze spiżarni, można na raty |
| Beczułka 3 (§10) | odkopanie korka Źródła | żywa, wilgotna grządka tuż obok; korek Źródła to osobny czyn |
| Rok (§13) | dni 10–12 | Wielka Susza od dnia 8, 18 i 30, trwa 3 doby, każda mocniejsza |
| Zapis (§14) | JSON, stan z poranka | 3 sloty, plik binarny `save_slot_N.dat` z kopią `.bak`, stan bieżący |
| Linienie, jaja, młode | wycięte | są w grze: 6 linień, każde wymaga czynu i jedzenia (`EconomyTuning.molt_stages`) |
| Trudność | brak | trzy poziomy w opcjach |

---

## 1. Ruch gracza [VS]

**Reguły:**

| Parametr | Wartość |
|---|---|
| Pełzanie | 22 px/s, przyspieszenie 180 px/s², hamowanie 210 px/s² |
| Wspinanie | po ścianie do 62° bez trzymania; powyżej tylko z chwytem (klawisz w górę przy ścianie), 18 px/s. Chwyt trzyma też bez klawiszy, prowadzi przez kąty i pod sufit (×0,8 prędkości). Puszcza: w dół pod sufitem, w bok od ściany, zwinięcie. W dół na krawędzi = zejście po boku. Z podłoża sięga do ściany, która zaczyna się do 21 px wyżej i 16 px w bok; ze ściany na ścianę do 24 px |
| Pływanie | 18 px/s w wodzie z chwytem podłoża, 12 px/s w otwartej toni; pływanie zaczyna się, gdy woda sięga 6 px nad stopy (płycej = brodzenie) |
| Grawitacja | 200 px/s², limit spadania 130 px/s |
| Ubita ścieżka | 1,25× (patrz M1-E9) |
| Udźwig | pełny ładunek −16% prędkości (liniowo od masy) |

Gracz **nie skacze**. To niesporczak: pełznie, przywiera, spada.

**Przypadki brzegowe:**
- **M1-E1:** spadek z dowolnej wysokości nie zabija i nie rani. Powyżej 120 px/s jest lądowanie z „pacnięciem” (feel) i blokada ruchu 0,15 s.
- **M1-E2:** gracz w szczelinie węższej niż hitbox (10 px) nie wchodzi. Ciało się **nie spłaszcza**: staje przed otworem, a gra pokazuje krawędź, która zawadza (M1-E9). Trzeba ją poszerzyć kopaniem.
- **M1-E3:** zasypanie. Jeśli po przebudowie bloku gracz jest w środku materiału (środek ciała i co najmniej jeden bok; same boki to szczelina), wypychamy go do najbliższej wolnej komórki w promieniu 24 px. Jeśli takiej nie ma (praktycznie niemożliwe przez M2-E3), teleport do ostatniej bezpiecznej pozycji.
- **M1-E4:** przebudowa bloku (kolizja) pod stojącym graczem nie może dać jednej klatki „w powietrzu”. Gracz stoi na starej kolizji do końca klatki fizyki, nowa obowiązuje od następnej.
- **M1-E10:** chwyt i krawędzie. Zasada: spadek ma być decyzją gracza, a miś nigdy nie idzie pod prąd klawisza.
  - Puszczenie ściany wymaga pchania od niej przez `cling_release_s` (0,3 s). Gdy pod spodem jest ziemia, schodzi od razu.
  - Krawędź głębsza niż `edge_drop` (16 px): z klawiszem w bok przechodzi za nią i schodzi po boku. Z klawiszem w górę i w bok nie schodzi: dochodzi do samej krawędzi, sięga do ściany naprzeciwko albo staje.
  - Gdy powierzchnia zawraca i ten sam klawisz prowadziłby w przeciwną stronę, miś staje i czeka na nowy klawisz.
  - Strome zbocze (62–78°) na drodze: wchodzi na nie samym klawiszem w bok. W locie, z klawiszem w stronę ściany, łapie ją.
  - Zaczęte sięgnięcie kończy się samo, a przeciwny klawisz zawraca na własną ścianę.
- **M1-E11:** kamera. Podąża na sprężynie bez szarpnięć: płynność jest ważniejsza niż trzymanie misia dokładnie na środku. Wychyla się w stronę marszu dopiero po `camera_look_delay_s` stałego ruchu, więc dreptanie w miejscu jej nie rusza.
- **M1-E12:** spadek z sufitu. Miś robi jeden równy przewrót w jedną stronę (`flip_time_min`–`flip_time_max`, zależnie od wysokości), kończy go na nogach i patrzy tam, dokąd szedł.
- **M1-E5:** krawędź świata: ściana kwarcu, nieprzekopywalna. Kamera nie pokazuje nic poza x ∈ [−1536, 1536].
- **M1-E6:** przejście ląd–woda nie może szarpać. Prędkość jest interpolowana przez 0,28 s (napięcie powierzchniowe), a po wyjściu z wody dostajemy 0,3× przez tę chwilę.
- **M1-E7:** prąd wody (`WaterSim.current_at`, z przepływu w symulacji) ma najwyżej 0,55 prędkości pływania z chwytem. Z chwytem pcha 20% siły, w toni 50%, więc pod prąd **zawsze** da się płynąć. Płytka spływająca woda nie wciąga w pływanie.
- **M1-E8:** spływ (`WaterSlide`) nie porywa stojącego. Bez klawisza pazury trzymają niesporczaka w miejscu; zjazd zaczyna się od kroku z prądem, trwa po puszczeniu klawisza i kończy się krokiem pod prąd albo zanikiem wody.
- **M1-E9:** w spływie postać jedzie na stojąco: stopy oparte o podłoże, przednie lekko wysunięte, faza chodu stoi. Gdy prąd się kończy, rusza zwykłym krokiem.
- **M1-E10:** wyrównywanie tafli rozkłada się na wszystkie kroki symulacji. Słupek wody w spokojnym zbiorniku nie skacze i nie faluje sam z siebie; życie tafli to przesuwający się odblask.
- **M1-E9:** gdy gracz pcha i stoi, po 0,3 s widać krawędź, która zawadza (żółta: da się wykopać, jasna: nie), a po 1,1 s raz pojawia się podpowiedź słowami. Samo „w dół” na płaskiej ziemi się nie liczy.
- **M1-E8:** pad i klawiatura jednocześnie: wygrywa ostatnie wejście, bez sumowania.
- **M1-E9:** ubita ścieżka. Komórka powietrza staje się „ubita”, gdy:
  - powstała z kopania gracza, albo
  - gracz przeszedł przez nią 3 razy w różnych dniach.

  Jest to bit w danych chunka, więc się zapisuje. Lepienie w komórce kasuje bit. Bonus nie działa w wodzie.

## 2. Pędzel: kopanie i lepienie [VS]

**Reguły:**
- Celowanie myszą w zasięgu **36 px** od środka gracza. Poza zasięgiem kursor przykleja się do granicy.
- Na padzie prawa gałka celuje płynnie w dowolnym kierunku: lekkie wychylenie to 12 px od środka gracza, pełne **36 px**.
- Pędzel: koło o promieniu **4,5 px** (gęstość zmienia się w kole 8 px, bo siatka terenu ma 8 px).
- LPM / R2 kopie, PPM / L2 lepi. Tab / kółko myszy / R3 zmienia materiał do lepienia.
- Jedno **pociągnięcie** = 0,32 s trzymania przy kopaniu, 0,24 s przy lepieniu. Trzymanie daje ciągłe pociągnięcia.
- **Ładunek to masa**, osobno dla każdego materiału. Jednostka = jedna próbka terenu (ok. 8×8 px). Udźwig to **24 jednostki** (beczułka 1: 36).
- **Kopanie:**
  - zabiera tyle masy, ile naprawdę ubyło terenu w kole (zwykle 0,5–2 jednostki na pociągnięcie), ale nie ponad udźwig;
  - kosztuje 0,2 µg z brzucha (tylko gdy coś wykopano);
  - gracz porusza się w tym czasie z 1/3 prędkości.
- **Lepienie** wybranym materiałem zużywa tylko tyle masy, ile naprawdę przybyło terenu. Próbki już pełne nie biorą materiału, więc lepienie w ścianę nic nie marnuje. Jest darmowe dla brzucha.
- Ciężar: pełny ładunek spowalnia o 16% (liniowo od masy).
- Celowanie powierzchniowe działa z dwóch punktów (środek ciała i głowa): gdy promień z głowy jest czysty, da się sięgać po szczyty kolumn i krawędzie obok gracza.
- Kursor pokazuje dokładne próbki z symulacji (dry-run) tego samego pociągnięcia: próbki do wykopania/ulepienia i próbki zablokowane (w kolorze materiału: filc rdzawy, kwarc szary). Odmowa powoduje krótkie drgnięcie kursora i iskry odbicia (dla kwarcu/filcu).
- Animacja: przy kopaniu gracz „gryzie” (animacja dźgnięcia), a okruchy lecą z miejsca kopania na grzbiet; przy lepieniu okruchy lecą z grzbietu do kursora. Ładunek widać jako kulki na grzbiecie (1 kulka = 1/8 udźwigu, kolor = materiał).

| Materiał | Kopanie |
|---|---|
| Miękki torf | zwykłe tempo |
| Filc | wymaga Sztyletów II, 3× wolniej |
| Kwarc | nie da się; odbicie (dźwięk, iskra, lekki odrzut kursora) |

**Przypadki brzegowe:**
- **M2-E1:** kopanie przy pełnym udźwigu jest odrzucane (`&"full"`, kursor szarzeje, tobołek na grzbiecie ma znak pełnego). Przy prawie pełnym pociągnięcie zabiera tylko resztę do udźwigu. Teren nie traci masy.
- **M2-E2:** pusty brzuch (< 0,2 µg). Kopanie nie działa: kursor szarzeje, brzuch na sprajcie mruga, krótki dźwięk „pusto”. Lepienie działa.
- **M2-E3:** lepienie, które przecina hitbox gracza (+2 px marginesu), jest odrzucane w tych komórkach, a reszta koła się lepi. Nie da się zamurować samego siebie.
- **M2-E4:** lepienie w wodzie wypiera wodę. Woda z komórki trafia do najbliższej wolnej komórki wody lub powietrza w górę. Jeśli takiej nie ma w promieniu 32 px, lepienie w tej komórce jest odrzucane.
- **M2-E5:** pędzel na szwie chunków lub bloków. Edycja trafia do obu chunków w tej samej klatce. Szwu nie widać, co już weryfikuje VerifyTerrain.
- **M2-E6:** pędzel na kępce glonów albo na komorze stempla. Kopanie pod kępką: patrz M5-E4. Lepienie na kępce jest odrzucane. Skorupa stempla zachowuje się jak kwarc, dopóki nie spełni się jej warunek (§10).
- **M2-E7:** limit wydajności: maks. 8 pociągnięć na sekundę, a przebudowa bloku w tej samej klatce < 2 ms (budżet z VerifyTerrain: cały pędzel < 12 ms, cel do strojenia < 4 ms).
- **M2-E8:** kopanie wprost pod sobą, gdy gracz stoi. Gracz opada w wykop płynnie (M1-E4), bez szarpnięcia kamery.
- **M2-E9:** lepienie w powietrzu bez podparcia jest dozwolone. Torf w tej grze się nie sypie (to mech i filc, nie piasek), ale grudka musi dotykać istniejącego materiału co najmniej 1 komórką. W przeciwnym razie odrzut z dźwiękiem „pac w pustkę”.
- **M2-E10:** status kopania i lepienia na kursorze pochodzi z symulacji (dry-run) tego samego pociągnięcia (`apply_brush(..., dry_run = true)`), więc musi być zgodny z wynikiem prawdziwego pociągnięcia (`status == &"" ⇔ stroke == true`). Odmowa nie zmienia ładunku gracza.

## 3. Materiały [VS]

| Materiał | Kopanie | Woda | Wygląd |
|---|---|---|---|
| Miękki torf (60%) | tak | wsiąka | ciepły brąz, drobne ziarna |
| Filc (28%) | Sztylety II | stoi, szczelny | włóknisty, zielono-oliwkowy |
| Kwarc (12%) | nigdy | stoi, szczelny | ciepły szary z połyskiem |

**Przypadki brzegowe:**
- **M3-E1:** granica torfu i filcu w jednej komórce: liczy się materiał środka komórki (`material_at`).
- **M3-E2:** lepiony torf na filcu tworzy nieszczelną warstwę. Woda wsiąka w lepiony torf, a pod nim stoi na filcu. Tak powinno być: misa z filcu wyłożona torfem przecieka tylko w torf.

## 4. Woda [VS]

**Reguły:**
- Komórkowa symulacja na siatce **8 px**, zgodnej z siatką terenu. Każda komórka ma objętość 0–1 (1 = pełna).
- Krok symulacji 20 Hz, niezależny od klatek:
  1. spływ w dół;
  2. wyrównywanie na boki (do 0,25 na krok);
  3. nadciśnienie w górę tylko w zamkniętych naczyniach połączonych.
- **Wsiąkanie** do miękkiego torfu: komórka wody sąsiadująca z torfem traci 0,02 objętości na minutę gry na każdą krawędź z torfem. Filc i kwarc nie biorą wody.
- **Parowanie:** tylko w fazie Wysychania, 0,05 na minutę z powierzchni wystawionej na powietrze. Pod przykryciem (≥ 3 komórki materiału nad wodą) zero.
- **Deszcz:** w fazie Ranka spada objętość z pogody dnia (§8) rozłożona po powierzchni kępki, która ma otwarte niebo.
- **Miejsce norki startowej:** generator omija niecki bez odpływu (deszcz zalewał norkę po dach) i wąskie półki. Wersja generatora jest w zapisie (`WorldGen.generation`), więc stare światy zostają bez zmian.
- **Kamień rosy (źródło):** rzadkie (ok. 45% chunków, głębiej niż y 400) ziarno kwarcu na dnie jaskini, z którego bez końca sączy się kondensat (95 komórek/min). Kamienia nie da się wykopać. Woda wychodzi tylko do **ciśnienia** 14 komórek nad wylotem: w zamkniętym szybie nad kamieniem słup rośnie do tej wysokości i **unosi gracza** (winda, 26 px/s; przytrzymanie w dół wyłącza unoszenie, a pod sufitem gracz spoczywa i może odpłynąć w bok), a w otwartym terenie woda spływa jak każda inna (można ją kanałem doprowadzić do grządek i norki). Źródła powierzchniowe mają wylot na zboczu w dół (60 komórek/min, `head = 10`, `lift = true`): na otwartym zboczu spływają w dół, a po szczelnym zabudowaniu tworzą windę. Woda startowa (baseny, kieszenie, szyby) też jest w symulacji.
- Symulacja działa w aktywnych chunkach: gracz ±`water_active_chunks` (2), o ile teren jest już zbudowany. Pozostałe są zamrożone. Granica działa jak tama, dlatego jest daleko poza kadrem: woda układa się, zanim gracz ją zobaczy. W nowej grze pierwsza woda układa się pod ekranem startu (do `water_start_ms`). Przy śnie liczymy przyspieszone dojście do równowagi całego świata (do 200 kroków na chunk, budżet ≤ 1,5 s zasłonięte przejściem snu).

**Przypadki brzegowe:**
- **M4-E1:** suma wody (+wsiąkniętej, +odparowanej, −deszczu) jest stała ±0,5% przez 10 minut gry. Test headless.
- **M4-E2:** woda na granicy aktywnego obszaru zamraża się w stanie przejściowym. Po wejściu gracza budzi się bez skoku (ten sam stan).
- **M4-E3:** przebicie tamy wypuszcza wodę w ciągu **≤ 1 s** od pociągnięcia. To jest feel; nie może czekać na kolejny krok.
- **M4-E4:** oscylacje (migotanie 1 komórki między dwoma stanami) są wygaszane: różnica < 0,02 nie płynie.
- **M4-E5:** wodospad (kolumna spadającej wody) nie może zalać chunków poniżej w jednej klatce. Prędkość spadania jest ograniczona do 1 komórki na krok.
- **M4-E6:** woda nie wypływa poza świat: krawędzie i dno są szczelne.
- **M4-E7:** gracz nie wypiera wody i nie zajmuje objętości.
- **M4-E8:** Źródło [MVP] dodaje stałą objętość na minutę, ale tylko gdy jego komórka wylotu nie jest pełna. Nie może zalać świata w nieskończoność.
- **M4-E11:** błona wynurzania i „wyjście z wody” działają tylko przy prawdziwym lustrze: nad nim jest powietrze i co najmniej 2 komórki wolnego miejsca. Sufit, bąbel i szczelina to nie lustro.

## 5. Wilgoć [VS]

**Reguły:**
- Komórka terenu jest **wilgotna**, gdy w promieniu 2 komórek (16 px) stoi woda o objętości ≥ 0,3.
- Wilgoć wygasa przez **1 dzień** po zniknięciu wody (licznik w dniach, sprawdzany przy przeskoku nocy).
- Kępka liczy się jako wilgotna, gdy wilgotna jest którakolwiek komórka podłoża pod nią.

**Przypadki brzegowe:**
- **M5-E1:** woda wsiąknięta w torf **nie** daje wilgoci. Inaczej każdy torf byłby mokry.
- **M5-E2:** kałuża, która wyschła w trakcie dnia, liczy się jako „była woda dziś”, więc ta noc jest jeszcze wilgotna. Kolejna już nie.
- **M5-E3:** wilgoć liczona przy przeskoku jest jedynym źródłem prawdy dla odrostu. W ciągu dnia mapa pokazuje stan bieżący.

## 6. Glony: kępki, skubanie, zalążek, sadzenie [VS]

**Reguły:**
- **Kępka dzika:**
  - generowana na powierzchniach z niebem lub wilgocią;
  - masa losowa 6–14 µg;
  - odrost do pełna w 3 dni, tylko wilgotna;
  - cap = masa startowa.
- **Kępka posadzona:**
  - startowy cap 8 µg;
  - odrasta do capu w 1 wilgotną noc;
  - każda kolejna wilgotna noc z rzędu daje cap +1 (do 12);
  - po 2 suchych nocach z rzędu obumiera i zostaje ślad, który znika po 1 dniu.
- **Skubanie:**
  - przytrzymanie interakcji w zasięgu 12 px;
  - kęs 1 µg co 0,5 s trafia do brzucha;
  - kępka kurczy się proporcjonalnie (skala i liczba nitek).
- **Zalążek:**
  - gdy kępka ma ≤ 20% capu (min. 1 µg), skubanie się zatrzymuje, a podpowiedź mówi jedno: zabierz.
    - **zabrać** (nowe naciśnięcie interakcji albo dźgnięcie): zalążek w pyszczku;
    - **zostawić** (odejść): odrośnie;
    - **zjeść** (przytrzymać interakcję) da się tylko, gdy pyszczek niesie już inny zalążek: kępka ginie na zawsze.
- **Sadzenie:**
  - zalążek w pyszczku plus interakcja na powierzchni miękkiego torfu z powietrzem nad nią;
  - kępka powstaje z masą 1 µg i capem 8.

**Przypadki brzegowe:**
- **M6-E1:** pełny brzuch: skubanie się nie zaczyna, brzuch na sprajcie się wybrzusza, dźwięk „pełny”. Zabranie zalążka dalej działa.
- **M6-E2:** w pyszczku mieści się **1 zalążek**. Gdy gracz ma już jeden, podpowiedź zmienia się z „weź” na „przytrzymaj, by zjeść”.
- **M6-E3:** sadzenie bliżej niż 16 px od innej kępki, na filcu lub kwarcu, albo pod wodą głębszą niż 1 komórka: odmowa z podpowiedzią dlaczego (ikona w miejscu sadzenia).
- **M6-E4:** wykopanie podłoża spod kępki nie niszczy jej. Kępka odpada jako zalążek (niesiony, jeśli pyszczek wolny; inaczej leży jako przedmiot do podniesienia przez 1 dzień, potem ginie).
- **M6-E5:** zalążek w pyszczku przy śnie lub tun: wysycha i ginie. Ostrzeżenie pojawia się w momencie wejścia do schronu, a sen trzeba potwierdzić drugi raz.
- **M6-E6:** zalew kępki (woda > 1 komórki nad nią) przez noc nie szkodzi i liczy się jako wilgotna.
- **M6-E7:** skubanie dwóch nakładających się kępek: zawsze wybieramy najbliższą środkowi gracza. Podświetla się tylko jedna.
- **M6-E8:** przerwanie skubania w połowie kęsu (puszczenie) nie daje kęsu; postęp kęsu się zeruje. Kęsy są atomowe.
- **M6-E9:** maks. 24 posadzone kępki na świat (wydajność i czytelność mapy). 25. sadzenie: odmowa z komunikatem.
- **M6-E10:** z sadzonką w pyszczku strzałka i klamra pokazują dokładne miejsce sadzenia. Niebieska kropla: jest tam woda, przekreślona: sucho. Gdy sadzić nie można, podpowiedź podaje powód.
- **M6-E11:** nad kępką obok gracza stoi licznik kęsów; żółty to ostatni kęs, czyli sadzonka.
- **M6-E10:** zjedzenie zalążka **dzikiej** kępki usuwa ją na zawsze. Dzikie kępki się nie odnawiają (ta wiedza ma być czytelna z wyglądu zalążka: inny kolor).

## 7. Brzuch, spiżarnia, ekonomia [VS]

**Reguły:**
- **Brzuch:**
  - 12 µg, widoczny jako zabarwienie sprajtu;
  - kopanie nie kosztuje µg, za to przez chwilę po nim szybciej się wysycha (filc mocniej).
- **Spiżarnia:**
  - 40 µg, w domu (nora startowa);
  - wejście do domu z brzuchem > 0 przelewa automatycznie wszystko ponad 4 µg z brzucha do spiżarni (4 zostają na kopanie);
  - ręcznie w drugą stronę: przytrzymanie w domu bierze ze spiżarni do brzucha.
- **Noc:**
  - gracz 3 µg ze spiżarni, potem z brzucha;
  - każdy obudzony domownik 2 µg (§11).

**Przypadki brzegowe:**
- **M7-E1:** spiżarnia pełna: nadmiar zostaje w brzuchu. Gdy brzuch też pełny, skubanie jest zablokowane (M6-E1). Nic nie przepada.
- **M7-E2:** noc bez jedzenia (spiżarnia + brzuch < 3 µg): zabieramy, ile jest, gracz budzi się z pustym brzuchem, a dzień jest **krótszy o 30 s** (Ranek przesunięty). Brak śmierci.
- **M7-E3:** kolejność płacenia w nocy: najpierw gracz, potem domownicy w kolejności obudzenia. Niedokarmiony domownik zasypia (§11).
- **M7-E4:** wartości są w dziesiątych µg jako `int` (ustalenie 0.2.2), więc 0,2 × 60 pociągnięć daje dokładnie 12,0.
- **M7-E5:** spiżarnia jest tylko w domu. Druga nisza [MVP] jest schronem do snu, ale bez spiżarni: noc płacona z brzucha, a gdy go brak, ze spiżarni domowej „na odległość” (domownicy i tak są w domu).

## 8. Dzień, fazy, pogoda [VS]

**Reguły:**
- Dzień = **300 s**:

  | Faza | Czas |
  |---|---|
  | Ranek | 20 s |
  | Dzień | 190 s |
  | Wysychanie | 60 s |
  | Susza | 30 s, ostrzeżenie, potem wymuszony tun |

- Pogoda dnia, wylosowana o północy i widoczna od Ranka (ikona + niebo):

  | Pogoda | Woda | Szansa |
  |---|---|---|
  | Deszcz | 1,0 | 40% |
  | Rosa | 0,35 | 40% |
  | Wiatr | 0,1, parowanie ×1,5 | 20% |

- **Gwarancje:**
  - dzień 1 to zawsze deszcz, dzień 2 zawsze rosa;
  - nigdy więcej niż 2 dni bez deszczu poza Wielką Suszą.

**Przypadki brzegowe:**
- **M8-E1:** wczytanie zapisu z rana daje tę samą pogodę (deterministyczna z `seed + day`).
- **M8-E2:** deszcz pada tylko na komórki z otwartym niebem nad nimi. Gracz w głębokiej norze nie dostaje wody: hydraulika z góry jest celem gry.
- **M8-E3:** Wiatr [MVP] w VS jest tylko suchszą Rosą. Wiatr nie przenosi gracza (wycięte w VISION).
- **M8-E4:** pauza, mapa i menu zatrzymują zegar dnia i symulację wody.

## 9. Sen, schron, kryptobioza [VS]

**Reguły:**
- Sen jest możliwy **w każdej chwili** w schronie: w domu albo w zajętej niszy [MVP].
- Przeskok nocy, w tej kolejności:
  1. koszt nocy;
  2. równowaga wody;
  3. wilgoć;
  4. odrost i obumieranie;
  5. domownicy;
  6. pogoda następnego dnia;
  7. **zapis**.
- **Kryptobioza:** gdy faza Suszy minie poza schronem, gracz zwija się w tun tam, gdzie jest. Przeskok następuje normalnie, ale:
  - brzuch przepada;
  - pobudka jest o 60 s później (Ranek przesunięty);
  - budzisz się w tym samym miejscu.

**Przypadki brzegowe:**
- **M9-E1:** spam snu: każda noc kosztuje (M7), kępki nie rosną ponad cap. Test headless: 10 nocy bez zbioru daje pustą spiżarnię, a wszystkie posadzone kępki są na capie lub martwe.
- **M9-E2:** sen w Ranku tuż po przebudzeniu jest dozwolony. Nie blokujemy go; po prostu się nie opłaca.
- **M9-E3:** tun w wodzie: woda nie przeszkadza, tun opada na dno. Po pobudce gracz stoi na dnie.
- **M9-E4:** tun w miejscu, które w nocy zostało zalane lub zasypane: obowiązuje M1-E3 (wypchnięcie przy pobudce).
- **M9-E5:** wejście do schronu w fazie Suszy w ostatniej sekundzie liczy się jako sen, nie tun. O wyniku decyduje pozycja w klatce zmiany fazy.
- **M9-E6:** przyspieszona równowaga wody przy śnie musi dać ten sam wynik co symulacja na żywo, z tolerancją 2% objętości na chunk. Inaczej gracz zobaczy „magiczne” przelanie.

## 10. Beczułki i stemple [VS: beczułka 1; MVP: 2 i 3]

**Reguły:**
- Komory to autorskie **stemple** w generatorze (W7): komora + skorupa z filcu lub kwarcu + warunek otwarcia + nagroda.
- Skorupa jest niekopalna (jak kwarc), dopóki warunek nie zostanie spełniony. Szum terenu nie może przeciąć stempla, bo stempel nadpisuje gęstość.

| Beczułka | Głębokość | Warunek | Nagroda (stała) | Bonus domownika (wymaga karmienia) |
|---|---|---|---|---|
| 1 | płytko, ~200 px od domu | woda o objętości ≥ 3 komórek w strefie komory przez 3 s | Sztylety II (kopanie filcu) | udźwig 24 → 36 |
| 2 | średnio, za filcem | grzybnia (przedmiot ze świata) + 20 µg ze spiżarni | nasiona torfowca (uszczelnianie: lepiony torf staje się szczelny jak filc) | 1 nasiono/dzień |
| 3 | głęboko, przy Źródle | odkopanie korka z filcu przy Źródle | Źródło płynie, szybka podróż między schronami | szybka podróż działa |

Dar „filc” otwiera skorupy komór 2 i 3.

**Przypadki brzegowe:**
- **M10-E1:** warunek beczułki 1 jest zatrzaskiwany: spełniony raz = spełniony zawsze, nawet gdy woda później wyschnie.
- **M10-E2:** wpłata do beczułki 2 może być częściowa i się kumuluje. Stan zapisu: ile wpłacono.
- **M10-E3:** próba kopania skorupy przed warunkiem: odbicie jak kwarc plus podpowiedź („sucho w środku”, „czegoś brakuje”). Gracz zawsze wie **co**, nigdy **gdzie dokładnie**.
- **M10-E4:** beczułka 2 widoczna zza filcu (świeci) zanim da się do niej dojść, przeciw nudzie środka roku (LOOPS).
- **M10-E5:** nagrody stałe nie znikają (W11). Bonusy domowników znikają, gdy domownik śpi z głodu (§11).
- **M10-E6:** grzybnia, w odróżnieniu od zalążka (M6-E5), **nie** ginie przy śnie. To przedmiot fabularny w osobnym slocie.

## 11. Domownicy [MVP]

**Reguły:**
- Obudzona beczułka mieszka w domu i co noc je 2 µg.
- Niedokarmiony domownik zasypia: bonus wyłączony, a karmienie w kolejną noc go budzi (bez opłaty dodatkowej).

**Przypadki brzegowe:**
- **M11-E1:** domownik nigdy nie umiera i nie odchodzi.
- **M11-E3:** obudzony wraca do domu na własnych łapkach (`ResidentTrip`), po ścianach, a przez teren tylko tam, gdzie nie ma wolnej drogi. Tak samo przy zmianie domu. Kto nie zdąży do nocy, rano jest w domu.
- **M11-E2:** wszyscy domownicy uśpieni i pusta spiżarnia: gra jest dalej wygrywalna. Dzikie kępki plus jedna wilgotna grządka wystarczą, żeby odbudować się w 2 dni (test symulacyjny ekonomii).

## 12. Mapa [VS: podstawowa; MVP: pełna]

**Reguły:**
- Klawisz **M** otwiera mapę na pełny ekran; czas stoi.
- Przeciąganie myszą lub gałką, przybliżenie 2 poziomy.
- Mgła wojny odkrywa promień 48 px wokół gracza.
- VS pokazuje:
  - teren (materiały w uproszczonych kolorach);
  - wodę;
  - pozycję gracza i dom;
  - kępki posadzone ze stanem: wilgotna / sucha / obumiera;
  - pogodę dnia.
- MVP dokłada:
  - znaczniki gracza (do 8, 4 ikony);
  - nisze do zajęcia;
  - licznik „zdążysz / nie zdążysz” do najbliższego schronu (droga po A* na siatce 8 px, z prędkością pełzania i bonusem ścieżek);
  - stan beczułek.

**Przypadki brzegowe:**
- **M12-E1:** mapa pokazuje stan **zapamiętany**, nie żywy, w miejscach poza zasięgiem wzroku. Woda w odległej misie jest taka, jaką gracz ostatnio widział, z oznaczeniem „dawno”, jeśli > 1 dzień. Nie podglądamy przez mgłę.
- **M12-E2:** 9. znacznik zastępuje najstarszy (z animacją).
- **M12-E3:** licznik schronu, gdy drogi nie ma (zasypana): „brak drogi”, nie fałszywy czas.
- **M12-E4:** otwarcie mapy w trakcie skubania lub kopania przerywa akcję (atomowe kęsy, M6-E8).

## 13. Wielka Susza i wynik roku [MVP]

**Reguły:**
- Dni 10–12 to Wielka Susza: pogoda = brak wody, parowanie ×2.
- Zapowiedź w dniu 8 (niebo, komunikat domownika).
- Wynik roku (ekran po nocy 12):
  - przetrwałe posadzone kępki;
  - obudzeni domownicy;
  - objętość wody w szczelnych misach.

  Potem „graj dalej”: rok 2 na tym samym świecie, pogoda od nowa.

**Przypadki brzegowe:**
- **M13-E1:** gracz, który przespał całą suszę, ma wynik zgodny z prawdą (zwykle słaby), ale bez kary poza wynikiem.
- **M13-E2:** gracz bez żadnej beczułki w dniu 10 nadal dostaje suszę. Ekran wyniku ma wtedy jedną podpowiedź („szczelne misy trzymają wodę”).
- **M13-E3:** susza ma wyglądać na trwające dni, a nie na zawieszoną grę. HUD pokazuje „Susza 1/3”, dzień ma tabliczkę „SUCHY DZIEŃ” i jasne, złote światło (`drought_day_*`), a zmierzch zapowiada komunikat, że można już spać.
- **M13-E4:** kartę roku zamyka każdy przycisk.

## 14. Zapis [VS]

**Reguły:**
- Autozapis **tylko** przy przeskoku nocy, plus zapis przy wyjściu z gry jako „wróć do poranka”: zapisujemy stan z ostatniego poranka.
- Plik `user://save_<slot>.json` z wersją formatu.
- Zawartość:
  - edycje chunków (`TerrainChunk.edits` + bity ścieżek);
  - woda (RLE na chunk);
  - wilgoć (dni);
  - kępki;
  - brzuch, spiżarnia, udźwig, pyszczek;
  - dzień i pogoda;
  - beczułki;
  - domownicy;
  - mapa (odkrycie jako bitmapa 1 bit na komórkę 8 px, znaczniki).

**Przypadki brzegowe:**
- **M14-E1:** przerwany zapis (zamknięcie w trakcie) nie psuje gry. Zapis idzie do pliku tymczasowego, potem jest podmiana.
- **M14-E2:** zapis ze starszą wersją formatu: migracja albo czytelny komunikat. Nigdy cichy crash.
- **M14-E3:** ten sam seed + te same edycje = ten sam świat. Test: zapis → wczytanie → suma kontrolna terenu i wody identyczna.
- **M14-E4:** rozmiar pliku < 2 MB dla świata przekopanego w 30%.

## 15. HUD i czytelność [VS]

**Reguły:**
- HUD jest minimalny. Brzuch i udźwig są **na sprajcie**: zabarwienie brzucha i kulki ładunku na grzbiecie.
- Na ekranie tylko:
  - ikona pogody i pasek fazy dnia (góra);
  - spiżarnia, tylko w domu;
  - podpowiedź akcji przy obiekcie.

**Przypadki brzegowe:**
- **M15-E1:** każda odmowa akcji ma **ten sam język**: krótki dźwięk „nie”, drgnięcie kursora i ikonę powodu. Nigdy tekst ściany.
- **M15-E2:** daltonizm: stan wilgotna / sucha na mapie i kępkach rozróżniony też kształtem (krople / spękania), nie tylko kolorem.
- **M15-E3:** język. Gra jest po angielsku i po polsku; na start bierze język systemu, potem wybór z Opcje → Gra → Język. Logo MOSSBEAR zawsze zostaje angielskie. Każdy tekst musi mieć tłumaczenie i zmieścić się w swojej ramce w obu językach (`VerifyLang`).
- **M15-E4:** wolne klatki. Tryb Auto wyłącza najwyżej poświatę i smugi światła. Płynnej kamery nie wyłącza nigdy, bo bez niej obraz skacze po całych pikselach. Gdy klatki zjada procesor, a nie karta, grafiki nie rusza. F3 podaje czasy, nazwę karty i jedno zdanie, co spowalnia.
- **M15-E5:** samouczek (`Tutorial.gd`). Jeden cel naraz, zalicza go zrobienie rzeczy, a nie przeczytanie. O zmierzchu pierwszeństwo ma sen. Pierwsze spotkanie z czymś niejasnym (susza, licznik drogi, serduszka, obudzony śpiący, jaja) dostaje jedno wyjaśnienie na świat. Stan jest w zapisie, wyłącznik w Opcje → Gra.
- **M15-E6:** poradnik (`GuidePage.gd`) jest w pauzie i w menu głównym, cały odkryty od początku. Liczby bierze z `Tuning`.

## 16. Audio [VS]

- Każda akcja gracza ma dźwięk w ciągu **1 klatki**.
- Wariacja wysokości ±6%, żeby powtórki nie męczyły.
- Maks. 3 te same dźwięki naraz, kolejne są wycinane.
- Lista nazw plików jest kontraktem: [`AUDIO_SPEC.md`](AUDIO_SPEC.md).

## 17. Zdarzenia (EventBus) — kontrakt

Systemy emitują, feel słucha. Nazwy i argumenty są wiążące.

| Sygnał | Emituje | Kiedy |
|---|---|---|
| `brush_dug(pos, mat, mass)` | pędzel (Claude) | pociągnięcie kopania z efektem (`mass` = wykopana masa) |
| `brush_piled(pos, mat, mass)` | pędzel (Claude) | pociągnięcie lepienia (`mass` = zużyta masa) |
| `brush_refused(pos, reason)` | pędzel (Claude) | `&"quartz"`, `&"felt_locked"`, `&"belly_empty"`, `&"self"`, `&"no_support"`, `&"empty_hands"` (lepienie bez ładunku), `&"full"` (M2-E1), `&"no_room"` (M2-E4 albo teren w kole już pełny), `&"shell"` i inne powody z `lock_region` (np. `&"patch"`) |
| `way_blocked(soft)` | gracz (Claude) | pcha i stoi dłużej niż `block_tip_delay`; `soft` = przeszkodę da się wykopać |
| `water_breach(pos, volume)` | woda (Claude) | > 0,5 objętości przepłynęło przez komórkę, która przed chwilą była materiałem |
| `patch_bitten(patch_id, pos, mass_left, cap)` | glony (AG) | kęs |
| `patch_seedling_ready(patch_id, pos)` | glony (AG) | zalążek dostępny |
| `patch_planted(patch_id, pos)` / `patch_died(patch_id, pos)` | glony (AG) | |
| `action_refused(pos, reason)` | dowolny system | odmowy spoza pędzla |
| `day_phase_changed(day, phase)` | dzień (AG) | `0` Ranek … `3` Susza |
| `weather_revealed(day, kind)` | pogoda (AG) | `&"rain"`, `&"dew"`, `&"wind"`, `&"drought"` |
| `night_started(in_shelter)` / `night_resolved(report: Dictionary)` | sen (AG) | raport: koszty, odrost, obumarłe, zapis |
| `belly_changed(tenths, cap_tenths)` / `pantry_changed_ug(tenths, cap_tenths)` | ekonomia (AG) | |
| `tun_condition_met(tun_id)` / `tun_awakened(tun_id)` | beczułki (AG) | |
| `resident_slept(tun_id)` / `resident_woke(tun_id)` | domownicy (AG) | |

Pozostałe sygnały (linienie, kolonia, pogoda, HUD) są opisane w `src/autoload/EventBus.gd`.
