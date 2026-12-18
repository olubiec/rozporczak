# Koncept postaci — Niesporczak (bohater)

Status: **do akceptacji**. Najpierw akceptujemy ten opis, dopiero potem rysujemy i wdrażamy.
Odrzucone szkice v1–v3 (`assets/sprites/player/concept/`) zostają tylko jako „czego nie robić”.

---

## 1. Czemu v1–v3 nie działały

| Problem | Przyczyna | Wniosek |
|---|---|---|
| Wyglądał jak maskotka, nie jak niesporczak | Duże oczy z odblaskiem, rumieniec, czułki na czubku głowy | Prawdziwy niesporczak ma najwyżej **dwie maleńkie, ciemne plamki oczne**, często ledwo widoczne. Nie ma twarzy. |
| „Mało miśkowaty” | Urok miał pochodzić z twarzy, a sylwetka była przeciętną „gąsienicą z nóżkami” | W naturze „miś” bierze się z **sylwetki i chodu**: zlana z tułowiem kopułka głowy, tępy ryjek, beczułkowaty tułów, krępe łapki z pazurami, ociężały, kołyszący się krok. |
| Nie pasował do gry | Kreskówkowa „aura” jak u maskotki | Gra jest naturalistycznym przekrojem mchu pod szkłem, a intro w GDD to zoom mikroskopu. Ma wyglądać **jak żywy okaz pod mikroskopem**. Aurę daje światło mikroskopu, a nie poświata dookoła. |

**Zasada nadrzędna:** sympatię budujemy anatomią i ruchem, nigdy antropomorfizacją. Nie dajemy oczu z odblaskiem, policzków, uśmiechu ani brwi.

---

## 2. Analiza referencji

### 2.1. Zdjęcia od Ciebie
1. **Niebieski SEM:**
   - Pomarszczona, gruba kutykula z poprzecznymi fałdami na grzbiecie (granice segmentów) i drobniejszymi zmarszczkami między nimi.
   - Głowa to kopuła zlana z tułowiem, bez szyi.
   - Nogi to krótkie, miękkie „rękawy”, każda zakończona wachlarzem pazurków.
2. **Szary SEM (skala 100 µm):**
   - Proporcje: długość ciała ≈ 3–3,5× wysokości.
   - Najwyższy punkt jest w środku tułowia, a nie na głowie.
   - Tył jest zaokrąglony jak pośladek, a 4. para nóg sterczy do tyłu i lekko w dół.
3. **Bursztynowy na mchu:**
   - **Okrągły pierścień otworu gębowego** na końcu tępego ryjka, jak ssawka z płatkami.
   - Ciało jest półprzezroczyste i ciepłe. Przy brzegu jest jaśniejsze, bo światło przechodzi przez cienką warstwę. Środek jest gęstszy i ziarnisty.

### 2.2. Nagrania (chód i zachowanie)
Na podstawie typowych nagrań mikroskopowych żywych niesporczaków z mchu oraz badań chodu (Nirody i in., PNAS 2021):

- **Tempo:** około 0,5 długości ciała na sekundę. Ruch jest ociężały i celowy, „misiowy”, nigdy nie przypomina biegu stonogi.
- **Koordynacja:**
  - Na każdej stronie ciała noga 3 → 2 → 1 przestawia się falą od tyłu do przodu.
  - Lewa i prawa strona idą w przeciwfazie, jak u czworonoga.
  - Przy wolnym chodzie w powietrzu jest naraz tylko jedna lub dwie nogi.
- **4. para nóg** prawie nie kroczy. Chwyta podłoże i jest ciągnięta, a przy ruchu w tył albo w dół zaczepia się jak kotwica.
- **Ciało:**
  - Faluje i kołysze się z boku na bok.
  - Tułów lekko „przelewa się” nad nogą, która akurat stoi.
  - Głowa co kilka kroków wychyla się i węszy w lewo i w prawo, jakby szukała drogi.
  - Nogi działają hydrostatycznie: przy podnoszeniu chowają się teleskopowo, a przy stawianiu wysuwają i rozczapierzają pazurki.
- **Wnętrze:** przy każdym ruchu kuleczki komórek zapasowych przesuwają się w środku ciała. To najbardziej hipnotyzujący, „żywy” detal.
- **W wodzie:** nie umie pływać jak ryba. Wierzga wszystkimi nogami nieskoordynowanie i powoli dryfuje, wyginając ciało.
- **Jedzenie:** przykłada pierścień gębowy do komórki, wysuwa dwa sztylety, a gardziel (okrągła bańka w głowie) rytmicznie pompuje i zasysa zawartość.
- **Beczułka (tun):** chowa głowę i wszystkie nogi do środka. Ciało skraca się do około połowy długości i robi się pomarszczone jak suszona śliwka.

> Uwaga: nie przeglądałem teraz nowych filmów, bo nie mam takiego narzędzia. Opis opiera się na udokumentowanej literaturze i znanych nagraniach. Jeśli masz konkretny klip, wystarczy opis lub klatki, a dopasuję chód 1:1.

### 2.3. Model gatunkowy
Bierzemy **ogólnego eutardigrada mchowego** (typ *Macrobiotus* / *Ramazzottius*):
- pulchny i gładki, bez płytek pancerza i kolców
- pierścień gębowy z płatkami
- dwie kropki oczne
- podwójne pazurki
- je glony, co zgadza się z GDD

Odrzucamy cechy *Heterotardigrada*, czyli czułki (cirri) i płytki grzbietowe. Były w v1–v3 i były błędem.

---

## 3. Kierunek wizualny: „okaz w ciemnym polu”

Gra ma tło `#080E0B`, czyli prawie czarną zieleń. To dokładnie wygląd **mikroskopii w ciemnym polu**: przezroczysty organizm świeci krawędzią, bo światło rozprasza się na jego brzegach.

- **Aura = światło obrysowe (rim):** jasny, ciepły pasek 1 px przy górnym brzegu grzbietu i na krawędzi ryjka, wewnątrz konturu. Zastępuje „poświatę” z v3. `PointLight2D` z ART_BIBLE §4 zostaje subtelne.
- **Przezroczystość:** brzegi ciała są jaśniejsze i bardziej nasycone, a środek gęstszy. Prześwitują przez niego:
  - **jelito** jako miękka plama, nie pas
  - **komórki zapasowe** jako 3–6 jasnych kuleczek po 1 px, które się przesuwają
  - **aparat gębowy** w głowie: ciemna kreska sztyletów i okrągła bańka gardzieli (2×2 px pierścień). To nasz znak rozpoznawczy, bo żaden inny „miś” tego nie ma.
- **Kutykula:** 3 poprzeczne fałdy na grzbiecie w kolorze `#A64E22`. Są krótkie, łukowate i nie przecinają całego ciała. Między fałdami są wybrzuszenia z rim-lightem, więc grzbiet ma lekki rytm „bochenka chleba”.

### 3.1. Sylwetka (najważniejsza rzecz)
- **Kształt:** przyciężka beczułka, 3:1. Grzbiet jest najwyżej w środku, a brzuch prawie płaski tuż nad nogami.
- **Głowa:** kopułka bez szyi, płynnie przechodzi w tułów. Ryjek jest tępy i lekko opuszczony w dół, z ciemnym pierścieniem `#421E12` na końcu.
- **Nogi:**
  - 3 pary krótkich, grubych „kikutków” pod brzuchem, zakończonych 2 kremowymi pikselami pazurków (`#FFF0C2`), zakrzywionych do przodu.
  - 4. para na samym tyle, skierowana skośnie w tył i w dół.
- **Proporcja nóg:** sięgają około 1/4 wysokości ciała. Ciało niemal siedzi na ziemi. To daje „misiowatość”, a nie „robakowatość”.
- **Oczy:** dwie kropki oczne po 1 px `#421E12`, **bez odblasku**, na wysokości ⅓ głowy, za ryjkiem. W widoku z boku widać jedną, a drugą tylko czasem przy obrocie głowy.

### 3.2. Paleta
Zostaje bursztyn z ART_BIBLE, który jest zgodny z referencją nr 3. Zmiany:

| Rola | Kolor | Zmiana względem ART_BIBLE |
|---|---|---|
| Kontur górny / dolny | `#7A3B18` / `#421E12` | bez zmian |
| Baza / światło / fałdy | `#DE8B35` / `#F5BE62` / `#A64E22` | bez zmian |
| Rim-light ciemnego pola | `#FFD98A` (nowy) | dodany |
| Komórki zapasowe | `#FFF0C2` | nowe zastosowanie |
| Pazurki | `#FFF0C2` | bez zmian |
| Oczy | `#421E12`, 1 px, **bez odblasku** | usuwamy odblask `#FFF0C2` z §5 |
| Jelito | oliwkowe przy glonach, żółtawe przy pyłku | treść steruje `gut_tint.png` |

---

## 4. Skala i budżet pikseli

**Ograniczenie:** ART_BIBLE zakłada klatkę 32×24 i ciało około 22×13 px. W tym rozmiarze mieści się:
- sylwetka, pazurki (1–2 px)
- jedna kropka oka
- pierścień ust (1 px)
- 2–3 fałdy
- 2–3 kuleczki zapasowe

Aparatu gębowego nie da się już czytelnie pokazać.

**Rekomendacja:** klatka **48×32**, ciało około 34×18 px. Przy ekranie 480×270 bohater zajmuje około 7% szerokości, czyli wciąż jest „maleńki w wielkim mchu”, a mieszczą się w nim wszystkie detale z §3. Kolizja i logika się nie zmieniają, zmienia się tylko sprite.
Alternatywa: zostajemy przy 32×24 i rezygnujemy z aparatu gębowego.

---

## 5. Animacje (spis przed rysowaniem)

| Plik | Klatki | Co się dzieje |
|---|---|---|
| `idle_side` | 6 | Oddech: ciało faluje 1 px. Kuleczki dryfują. Co któryś cykl głowa węszy w przód i w dół (osobny wariant `idle_sniff`, 4 kl.). |
| `crawl_side` | 8 | Fala noga 3→2→1 na stronie bliższej. Strona dalsza jest przesunięta o pół cyklu. Tułów przelewa się 1 px w przód nad stojącą nogą. Noga 4 ciągnięta, przestawia się raz na cykl. Ryjek prowadzi. |
| `swim_side` | 6 | Wszystkie nogi wierzgają niezależnie, ciało wygina się w łuk, bezradny dryf. To ma być zabawne. |
| `pierce_side` | 6 | Ryjek przysuwa się i przywiera. Sztylety wysuwają się (2 kremowe px). Gardziel pulsuje w rytmie 2 klatek. Jelito ciemnieje. |
| `curl_in` | 8 | Ryjek i głowa chowają się, nogi wsuwają się teleskopowo jedna para po drugiej. Ciało skraca się do około połowy, pojawiają się zmarszczki. |
| `tun_idle` | 2 | Pomarszczona, matowa beczułka bez rim-lightu. Ledwo widoczny „oddech” co kilka sekund. |
| `uncurl` | 8 | Odwrotność `curl_in` plus „otrzepanie”, czyli krótkie wierzgnięcie nóg. |
| `dehydrated` | 3 | Ciało blednie i kurczy się nierówno, kuleczki stają w miejscu. |

Tempo chodu wynika z referencji: około 0,5 długości ciała na sekundę, czyli przy ciele ~34 px około 17 px/s przy 8 klatkach i ~8 fps. Szybszy chód w grze robimy przyspieszeniem fps, a nie dłuższym krokiem, żeby nie zgubić ociężałości.

---

## 6. Plan wdrożenia (po akceptacji)
1. **Statyczna klatka z boku** w wybranym rozmiarze, plus porównanie obok zdjęcia nr 3 i z tłem gry. Jedna iteracja do akceptacji.
2. **`crawl_side`**, bo to najczęściej widziana animacja. Akceptacja.
3. Pozostałe animacje z §5 oraz aktualizacja ART_BIBLE §5 (rozmiar klatki, oczy, rim-light).
4. Podpięcie w Godot.

Narzędzia: generator w Pythonie (`tools/`) do bazowych brył i cieniowania, a detale (pazurki, oko, fałdy, pierścień) stawiane ręcznie per piksel. Bez subagentów, chyba że zadanie się rozrośnie.

---

## 7. Decyzje do podjęcia
1. **Rozmiar klatki:** 48×32 (rekomendowane, z aparatem gębowym) czy 32×24 (prościej)?
2. **Oczy:** kropka 1 px (rekomendowane) czy całkiem bez oczu?
3. **Kierunek „okaz w ciemnym polu”** z rim-lightem zamiast poświaty: OK?
