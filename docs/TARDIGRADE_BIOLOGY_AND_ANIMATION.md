# Niesporczak (Tardigrada) — Dokumentacja Biologiczna, Wizualna i Animacyjna

Dokument stanowi kompletne kompendium biologii, morfologii, biomechaniki ruchu, zachowań oraz specyfikacji pixel artu i animacji bohatera gry **Project: Tardigrade (Kępka)** w formacie `32 x 24 px` (Godot 4 + Aseprite).

---

## 1. Źródła i Referencje

### 1.1. Materiały referencyjne projektu (SEM i wideo)
1. **Zdjęcia SEM (mikroskopia skaningowa, dostarczone w projekcie):**
   - Wyraźnie widoczna głowa z miękkimi fałdami kapturowymi oraz pierścieniowy aparat gębowy (**stożek gębowy / otwór okołogębowy z lamelkami**) skierowany ku przodowi i nieco w dół.
   - Wyraźny podział ciała na **płat głowowy** oraz **4 segmenty tułowia** z poprzecznymi fałdami oskórka (zwężenia przypominające harmonijkę).
   - **4 pary krępych odnóży lobopodialnych** zakończonych **2–4 zakrzywionymi pazurkami** chwytającymi brodawkowatą powierzchnię listków mchu.
   - Cienkie włoski czuciowe (*cirri* / szczecinki grzbietowe i boczne) występujące u gatunków lądowych.
2. **Referencje wideo ruchu:**
   - `kux1j1ccsgg` — *Journey to the Microcosmos*: **„Tardigrades Walk Like Insects”** (Hank Green / Microcosmos). Pokazuje płynny, zaskakująco skoordynowany chód owadopodobny niesporczaków na podłożu, kontrastujący z nieporadnym machaniem łapkami w zawieszeniu wodnym.
   - `s07dQFkdrS8` — nagrania mikroskopowe niesporczaka wędrującego po mchu (chwytanie krawędzi komórek mchu pazurkami, rozciąganie i kurczenie segmentów przy pokonywaniu przeszkód, obracanie głowy w poszukiwaniu oparcia).
   - `WyCfpeRSFSM` — referencyjny materiał wideo ruchu i zachowania mikroskopowego niesporczaka (praca przednich łapek, rytmika tylnej pary odnóży, sondaż ryjkiem gębowym).

### 1.2. Literatura naukowa (biomechanika i biologia)
- **Nirody, J. A., Duran, L. A., Johnston, D., & Cohen, D. J. (2021).** *„Tardigrades exhibit robust interlimb coordination across walking speeds and terrains.”* **PNAS**, 118(35), e2107289118.
  - Wykazano, że niesporczaki (*Hypsibius exemplaris*) mimo miękkiego ciała i skali ~0,5 mm stosują **tetrapodalną i metachronalną koordynację kończyn** analogiczną do owadów.
  - Zwiększają prędkość w sposób ciągły (od ~0,5 do ~2 długości ciała/s) bez skokowych zmian chodu, lecz na miękkim/niestabilnym podłożu płynnie przechodzą w rytm przypominający galopujący krok naprzemienny.
  - **Czwarta (tylna) para odnóży** jest morfologicznie i funkcjonalnie odrębna: skierowana ku tyłowi, pełni rolę kotwicy i popychacza.
- **Anderson, E. M. et al. (2024).** *„Comparative analysis of tardigrade locomotion across life stage, species, and disulfiram treatment.”* **PLOS ONE**.
  - Hierarchiczne sterowanie ruchem: wyższe ośrodki decydują o starcie, skręcie i tempie, podczas gdy lokalne generatory wzorca (CPG) utrzymują fazę między parami odnóży.
- **Morfologia i kryptobioza (Eutardigrada / Hypsibiidae / Macrobiotidae):**
  - Elastyczny, chitynowo-białkowy **oskutek (cuticula)** z fałdami umożliwiającymi teleskopowe zwijanie i okresowe **linienie (ekdyza -> exuvium)**.
  - Zmineralizowany aparat gardzielowo-gębowy: **rurka gębowa (*buccal tube*)**, para wysuwanych **sztyletów (*stylets*)** oraz mięśniowa gardziel ssąca (*pharynx*).
  - **Hemocel** wypełniony hemolimfą i wolno pływającymi **komórkami zapasowymi (*storage cells*)**, których barwa (karotenoidy, chlorofile glonów, pyłek) prześwituje przez ciało.
  - **Anhydrobioza (stan beczułki / `TUN`)**: odwadnianie, wciąganie głowy i 8 odnóży do wnętrza fałdów brzusznych oraz **witryfikacja** z udziałem białek TDP (*tardigrade-specific disordered proteins*) i trehalozy.

---

## 2. Anatomia i Wygląd (Biologia -> Pixel Art `32 x 24 px`)

Aby bohater w grze nie wyglądał jak jednolita pomarańczowa elipsa, ale był od pierwszego spojrzenia rozpoznawalny jako **niesporczak (niedźwiadek wodny)** w skali mikroskopowej, projekt `32 x 24 px` odwzorowuje następujące cechy anatomiczne:

### 2.1. Elementy budowy widoczne na sprajcie
1. **Płat głowowy i stożek gębowy (przód):**
   - Lekko zwężona kopuła głowowa oddzielona od tułowia wyraźnym załamaniem karku.
   - Z przodu wystający **teleskopowy ryjek / pierścień gębowy** (`2–3 px`) z ciemnym otworem (`#4A2312`) i jasną krawędzią okołogębową (`#FFD98A`), zdolny do lekkiego wysuwania przy sondowaniu podłoża i w animacji `pierce`.
   - Mała ciemna **plamka oczna (*eyespot*)** w tylno-górnej części głowy (`1 px` `#4A2312`).
2. **4 segmenty tułowia z fałdami oskórka:**
   - Sylwetka grzbietowa ma **falisty, 4-płatowy profil** (nie gładki owal), a między segmentami rysowane są zakrzywione fałdy cienia (`#A85820`) oraz indywidualne mokre refleksy na szczytach wybrzuszeń (`#FFD98A`).
   - Daje to efekt miękkiego, wypełnionego płynem hydrostatycznym ciała przykrytego elastycznym oskórkiem.
3. **4 pary odnóży (8 widocznych łapek z pazurkami):**
   - **Bliska strona (4 nogi):** rysowane pełnym bursztynem i ciemnym bursztynem (`#E89A3C` / `#A85820`), z wyraźnym **jasnym pazurkiem (`#F7F1B2`)** na końcu stopy.
   - **Dalsza strona (4 nogi):** widoczne zza brzucha w głębszym odcieniu (`#6E3E1C` + delikatny jasny czubek pazurka), co od razu buduje trójwymiarową czytelność wszystkich 8 kończyn.
   - **Specjalizacja 4. pary (tylnej):** 3 pierwsze pary sięgają w dół i lekko do przodu; 4. para jest wygięta ku tyłowi i opiera się o podłoże jak tylna kotwica/odpychacz.
4. **Prześwitujący hemocel i jelito (środek tułowia):**
   - Miękkie, rozproszone jądro jelita w centrum tułowia (bez ostrego geometrycznego kwadratu czy rombu), blendowane odcieniami oliwkowo-bursztynowymi z delikatnym zielonkawym tonem (`#7CC458`) i wskaźnikiem barwnym zależnym od diety (`GutTintSprite` w `ARCHITECTURE.md`).

### 2.2. Paleta barw (spójna z `docs/ART_BIBLE.md`)

| Rola koloru | Hex | Zastosowanie w sprajcie niesporczaka |
| :--- | :--- | :--- |
| Obrys organiczny | `#4A2312` | Miękki kontur ciała, otwór gębowy, plamki oczne, ciemne szczeliny beczułki |
| Głęboki cień / dalsze nogi | `#6E3E1C` | 4 łapki z dalszej strony, głębokie fałdy beczułki `TUN`, cienie w `curl_in` |
| Ciemny bursztyn | `#A85820` | Podbrzusze, zagłębienia między 4 segmentami, nasady bliskich łapek |
| Bursztyn bazowy | `#E89A3C` | Główny półprzezroczysty oskórek segmentów i bliskich łapek |
| Jasny miód / refleks | `#FFD98A` | Mokry połysk oskórka na grzbietach segmentów, krawędź stożka gębowego, błysk witryfikacji |
| Pazurki i sztylety | `#F7F1B2` | Zakrzywione pazurki na wszystkich łapkach oraz wysuwane sztylety gębowe (`#FFF9D6` rdzeń błysku) |
| Prześwit jelita (glony) | `#7CC458` | Miękkie jądro trawienne w centrum hemocelu (z tonem przejściowym `#B2B048`) |
| Beczułka (`TUN`) | `#9E6332` / `#6E3E1C` | Zwarty, zmatowiony i żebrowany oskórek po odwodnieniu |
| Szok osmotyczny | `#B88C5E` / `#785334` | Spłaszczony, pomarszczony, wyblakły oskórek w stanie `DEHYDRATED` |

### 2.3. Budżet pikseli w klatce `32 x 24 px`
- **Pozycja stóp (linia gruntu):** `y = 20..21` (spójna z `CapsuleShape2D` i `Player.tscn` `offset (0, -1)`).
- **Tułów + głowa (widok boczny):** szerokość ok. `22–25 px` (`x = 3..27`), wysokość z łapkami `14–16 px` (`y = 6..21`).
- **Zapas przedni (`x = 27..31`):** zarezerwowany na wysuwany stożek gębowy i sztylety (`pierce`).
- **Beczułka (`TUN`):** zwarta kulka ok. `13 x 13 px` wyśrodkowana w `(16, 15)` — idealnie dopasowana do `CircleShape2D_tun` (`radius = 5.5`).

---

## 3. Biomechanika Ruchu i Specyfikacja Animacji

### 3.1. Fizyka skali mikroskopowej (niska liczba Reynoldsa)
Przy długości ~0,5 mm siły lepkości wody dominują nad bezwładnością:
- **Brak bezwładnego ślizgu:** po zaprzestaniu pracy łapek w wodzie ciało zatrzymuje się niemal natychmiast (lepkość niczym poruszanie się w miodzie).
- **Chód po podłożu > pływanie:** odnóża są ewolucyjnie przystosowane do zaczepiania pazurkami o chropowatą powierzchnię mchu. W otwartej wodzie łapki wiosłują szeroko, ale dają wolniejszy, „miękki” napęd.
- **Napięcie powierzchniowe:** przekroczenie granicy woda–powietrze wymaga wyraźnego pchnięcia (w grze: `surface_tension_delay = 0.22 s` + `surface_exit_pop`).

### 3.2. Koordynacja 8 kończyn w chodzie (`crawl`)
Na podstawie analizy *Nirody et al. (2021)* w 8-klatkowym cyklu `crawl`:
- Pary **1, 2, 3** wykonują przesuniętą w fazie falę metachronalną (przód–środek–tył), przy czym **lewa (dalsza)** i **prawa (bliska)** strona pracują w przeciwfazie (`+4` klatki przesunięcia), zapewniając stałe 3–4 punkty podparcia.
- **Para 4 (tylna)** pracuje wolniej i w krótszym łuku tylnym: zaczepia podłoże, stabilizuje tylny segment i wypycha ciało naprzód podczas skurczu perystaltycznego.

| Para odnóży | Faza bliska (L) — szczyt uniesienia | Faza dalsza (P) — szczyt uniesienia | Funkcja biologiczna |
| :--- | :--- | :--- | :--- |
| **Para 1 (przednia)** | Klatka 1–2 | Klatka 5–6 | Sondowanie podłoża i ciągnięcie przodu ciała |
| **Para 2 (środkowo-przednia)** | Klatka 3–4 | Klatka 7–8 | Główny ciąg w środku ciężkości |
| **Para 3 (środkowo-tylna)** | Klatka 5–6 | Klatka 1–2 | Podparcie i przeniesienie masy |
| **Para 4 (tylna kotwica)** | Klatka 7–8 | Klatka 3–4 | Zaczepienie wsteczne i końcowe wypchnięcie |

### 3.3. Zestawienie wszystkich 9 animacji (eksport `assets/sprites/player/*.png`)

| Animacja | Klatki | Rozmiar arkusza | FPS | Pętla | Opis klatka po klatce i cechy biologiczne |
| :--- | :---: | :---: | :---: | :---: | :--- |
| **`idle`** | 6 | `192 x 24` | `5.0` | Tak | Spokojne oddychanie hydrostatyczne: powolna fala rozprężenia od przodu do tyłu (`1 px` uniesienia segmentów), delikatne wysunięcie i cofnięcie ryjka gębowego (sondaż zapachowo-dotykowy), subtelne przestąpienie przednią parą pazurków w klatkach 3–4. |
| **`crawl`** | 8 | `256 x 24` | `9.0` | Tak | Pełny cykl chodu tetrapodalnego/metachronalnego: 4 pary bliskich i 4 pary dalszych łapek wyraźnie podnoszą pazurki i chwytają podłoże w przeciwfazie; 4. para odpycha się z tyłu; subtelna perystaltyka (rozciąganie i kurczenie fałdów segmentów o `1 px`). |
| **`climb`** | 6 | `192 x 24` | `7.0` | Tak | Widok grzbietowy/3-4 w pionie wzdłuż łodygi: wyraźne 4 segmenty grzbietowe, głowa i stożek gębowy u góry z dwiema plamkami ocznymi. 4 pary bocznych łapek z zakrzywionymi pazurkami naprzemiennie chwytają i podciągają ciało przy lekkim S-kształtnym wychyleniu kręgosłupa hydrostatycznego. |
| **`swim`** | 6 | `192 x 24` | `7.0` | Tak | Pływanie w kropli wody: ciało lekko wygięte w łuk i kołyszące się w pionie; wszystkie 8 łapek wykonuje szerokie, asynchroniczne ruchy wiosłujące w zawieszeniu (zgodnie z zachowaniem w niskim Re, gdzie niesporczak „drepcze” w toni). |
| **`pierce`** | 5 | `160 x 24` | `12.0` | Nie | Klatka 1: lekkie cofnięcie głowy (nabranie pędu). Klatka 2: wysunięcie rurki gębowej i ukazanie ostrzy. Klatka 3: maksymalne pchnięcie **dwóch jasnych sztyletów (`#F7F1B2`/`#FFF9D6`)** na `3–4 px` przed pyszczek. Klatka 4: impuls ssący gardzieli (delikatne poszerzenie głowy/jelita). Klatka 5: powrót do pozycji neutralnej. |
| **`curl_in`** | 8 | `256 x 24` | `5.33` | Nie | Czas `1.5 s` (`8 / 5.33 ≈ 1.50 s`). Klatki 1–2: wycofanie głowy i uniesienie łapek ku brzuchowi. Klatki 3–5: wciągnięcie 4 par odnóży w fałdy brzuszne, wyraźne skrócenie i zaokrąglenie segmentów. Klatki 6–8: wyparcie wody, zmatowienie koloru do bursztynu `TUN` (`#9E6332`), zamknięcie w żebrowaną beczułkę `13 x 13 px` z błyskiem witryfikacji. |
| **`tun_idle`** | 4 | `128 x 24` | `3.0` | Tak | Zwarta bursztynowa beczułka (~`13 x 13 px`) z trzema wyraźnymi pionowymi/łukowymi żebrami segmentów, wciągniętym otworem gębowym oraz przesuwającym się refleksem szklistej osłony trehalozowo-białkowej. Obracana w kodzie przy staczaniu. |
| **`uncurl`** | 6 | `192 x 24` | `6.0` | Nie | Rehydratacja po stanie `TUN`: stopniowe pęcznienie hydrostatyczne od kulki `13 x 13` z powrotem do pełnej długości, rozprostowanie fałdów oskórka, wysunięcie głowy oraz rozłożenie 4 par łapek z pazurkami aż do kontaktu z podłożem. |
| **`dehydrated`** | 4 | `128 x 24` | `4.0` | Nie | Szok osmotyczny po spadku wilgoci do `0` bez zdążenia w `TUN`: gwałtowne zapadnięcie turgoru hydrostatycznego, spłaszczenie do `4–5 px` wysokości, pomarszczony blady oskórek (`#B88C5E` / `#785334`) i bezwładnie rozłożone łapki z drobnym drgnięciem w klatce 2–3. |

---

## 4. Zachowania Biologiczne i Przełożenie na Mechaniki Gry

| Zachowanie biologiczne | Opis przyrodniczy | Implementacja i rola w grze (obecna i docelowa) |
| :--- | :--- | :--- |
| **Chód metachronalny (Tetrapod Gait)** | Stabilny chód 8-nożny na lądzie, zmiana rytmu na miękkich powierzchniach, kotwicząca rola 4. pary. | `CrawlState`: animacja `crawl` (8 klatek), miękka prędkość (`54 px/s`), spadek o 40% przy `hydration < 25%`. |
| **Wspinaczka pazurkami** | Zakrzywione pazurki chwytają krawędzie komórek liści i łodyg mchu nawet pionowo i pod nawisami. | `ClimbState`: pionowe/skośne `ClimbableStem`, animacja `climb`, zatrzymanie klatki przy braku ruchu. |
| **Błona wodna i lepkość** | Niesporczak potrzebuje filmu wodnego do aktywności; w kropli wody unosi się w 360°, ale z trudem przebija menisk. | `SwimState`: brak grawitacji w `WaterZone`, opór lepkościowy (`swim_drag`), `surface_tension_delay = 0.22 s` + `surface_exit_pop` przy wyjściu z kropli. |
| **Sondaż gębowy i fototaksja** | Rytmiczne wysuwanie stożka gębowego przy postoju, orientacja prostych plamek ocznych ku światłu/wilgoci. | Animacja `idle` (subtelny ruch ryjka); zmysł bazy (`Q`) kierujący gracza ku wilgotnej norce. |
| **Żerowanie sztyletami i przezroczysty brzuch** | Przebijanie ścianek komórkowych glonów/mchu parą sztyletów i wysysanie treści gardzielą; barwa pokarmu widoczna w hemocelu. | `PierceState` (planowane w M3): animacja `pierce`, pozyskiwanie wilgoci i zasobów, kruszenie miękkich barier torfowych oraz zmiana odcienia jelita (`GutTintSprite`). |
| **Anhydrobioza i witryfikacja (`TUN`)** | Wciągnięcie głowy i 8 nóg, skurczenie segmentów i zeszklona osłona chroniąca przed suszą, UV i mrozem. | `CurlingState` (`curl_in` przez `1.5 s`) -> `TunState` (`tun_idle`, brak utraty wody, fizyka staczającej się kulki). |
| **Szok osmotyczny** | Zbyt gwałtowne wyschnięcie bez zamknięcia w beczułkę uszkadza błony komórkowe i zatrzymuje ruch. | `DehydratedState` (`dehydrated`): aktywacja przy `hydration <= 0` przed końcem zwijania, utrata luźnego łupu poza jelitem, przebudzenie w norce po deszczu. |
| **Rehydratacja** | Ponowne wchłonięcie wody przywraca ciśnienie hydrostatyczne i rozprostowuje ciało. | Animacja `uncurl` przy wychodzeniu z `TUN` (gotowa w zestawie sprajtów do podpięcia przy rozszerzeniu przejścia `Tun -> Crawl`). |
| **Anemochoria (lot wiatrem)** | Wyschnięte beczułki ważą mikrogramy i są przenoszone przez podmuchy wiatru na nowe kępki mchu. | `Timelapse` w trakcie `DROUGHT`: szansa porwania zależna od strefy (`SHELTERED 0%`, `PARTIAL 25%`, `EXPOSED 80%`) -> `WindDropPoint`. |
| **Anoxybioza (przyszłe rozszerzenie)** | W wodzie pozbawionej tlenu niesporczak pęcznieje w sztywną, wyprostowaną formę i zapada w bezruch. | Potencjalna mechanika dla głębokich, stęchłych kieszeni torfowych po MVP. |
| **Linienie (`Exuvium`, poza MVP)** | Zrzucanie starego oskórka podczas wzrostu; czasem składanie jaj w zrzuconej wylince. | Planowany system rozwoju biologicznego (grubszy oskórek, twardsze sztylety, szybsze zwijanie). |

---

## 5. Pipeline Graficzny i Integracja w Godot 4

1. **Generator źródeł PNG:** `tools/aseprite/build_tardigrade_sprites.py` generuje wszystkie 9 arkuszy sprajtów do `assets/sprites/player/*.png` oraz arkusz podglądowy do weryfikacji klatka po klatce.
2. **Skrypt Aseprite Lua:** `tools/aseprite/build_tardigrade.lua` utrzymuje zsynchronizowaną definicję tagów i czasów klatek dla `assets/aseprite_src/tardigrade.aseprite`.
3. **Godot (`src/player/Player.gd`):**
   - Stały rozmiar klatki `SPRITE_FRAME_SIZE := Vector2i(32, 24)`.
   - `ANIM_CONFIGS` mapuje wszystkie 9 animacji (`idle`, `crawl`, `climb`, `swim`, `pierce`, `curl_in`, `tun_idle`, `uncurl`, `dehydrated`) z odpowiednim `fps` i flagą `loop`.
   - Zachowana pełna zgodność z kolizjami `NormalCollisionShape` i `TunCollisionShape` w `Player.tscn`.

