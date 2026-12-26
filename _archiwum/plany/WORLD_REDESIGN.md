# Przebudowa wyglądu świata: koncept i plan

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

> **Stan: część II poniżej jest wdrożona i obowiązuje.** Dalsza treść (część I) to wcześniejszy research i koncept z „listkami jak dachówki”. Zostaje jako źródło wiedzy, ale tam, gdzie się różnią, wygrywa część II.

# Część II: świat jako żywa sieć (wdrożone)

![Gra: przed i po](../obrazki/gra_przed_po.png)

## Zasady

1. **Sieć zamiast masy.** Wnętrze kępki to splot pasm i wąskich prześwitów. Nie ma dużych jam: spadek jest krótki, a ściana zawsze blisko.
2. **Nic z ludzkiej skali.** Zero trawy, liści, kamieni, mebli i misek. Wszystko jest tkanką, błoną, śluzem, pęcherzykiem albo minerałem.
3. **Adaptacja, nie podręcznik.** Kształty mają biologiczne źródło, ale kolory i proporcje służą grze.
4. **Bursztyn należy do niesporczaka i norki.** Tkanki są zielone, winne, oliwkowe, indygo i rdzawe.

## Kształt (`WorldGen.net_density`)

- Komórki Voronoi na przesuniętej siatce 66×50 px. Prześwit ma 17–23 px, a jego szerokość zmienia się okolicami.
- 14–36% prześwitów jest zrośniętych, więc pasma łączą się w rozgałęzione nitki.
- Pod powierzchnią jest skórka z wybranymi pionowymi porami jako wejściami.
- Całe pasmo może być kwarcem (6–13%, głębiej częściej).
- Proste szyby do dna i stałe korytarze usunięte. Szyb to teraz krótka, obudowana **kapilara** z wodą.
- Cienkie **mostki** (`net_bridges`) łączą pasma wizualnie. Są w tle i nie mają kolizji.

| Pomiar (seedy 1, 123, 777) | Przed | Po |
|---|---|---|
| Najwyższa pionowa pustka | 424–488 px | 152–168 px |
| Powietrze pod powierzchnią | 34–35% | 46–47% |
| Bot trzymający „w górę”: ile z 12 miejsc dało ≥ 40 px w 8 s (seed 123) | 0 | 8 |

Pomiar: `tools/dev/measure_voids.gd`. Pilnuje tego test `VerifyNet`.

## Sięgnięcie (`Player.detect_reach_wall`)

Przy trzymaniu „w górę” niesporczak staje na tylnych nogach i chwyta ścianę, która zaczyna się wyżej (do 34 px w górę i 24 px w bok, `Tuning.feel.climb_reach*`). Bez tego rozwidlenia sieci byłyby nie do przejścia, bo gracz nie skacze.

## Tkanki (`organic_moss_world.gdshader`)

Każde pasmo ma tę samą budowę: ciemny obrys, błona (jasna od góry, ciemna od spodu), komórki, przygaszony rdzeń. Jasna górna błona znaczy „tędy się chodzi”.

| Materiał | Tkanki | Kolory |
|---|---|---|
| Korona | chloroplasty przy ścianach, spirale z porami, pęcherzyki | chlorofil, szklista mięta |
| Gęstwina | spirale, siateczka, pęcherzyki, włókna | czerwień torfowca, oliwka |
| Podłoże | grudki humusu, siateczka, pęcherzyki | indygo, brązowy fiolet |
| Filc | splecione włókna | ciemna rdza |
| Kwarc | przejrzyste fasety | chłodny błękit |

Głębię daje `pore_depth.gdshader`: trzy dalsze warstwy splotu z paralaksą i mgłą zależną od wysokości.

## Obiekty (`tools/generators/build_micro_props.py`)

| Obiekt | Czym jest | Jak go poznać |
|---|---|---|
| Pyłek, glony, okrzemki, zarodniki | po 3 odmiany, leżą w grupkach 1–3 na konturze ziemi, obrócone do zbocza | czarny obrys, własny kolor (żółty, miętowy, biały, magenta), krótki błysk co kilka sekund |
| Norka | pęknięty zlepek pęcherzyków z nitkami w środku | jedyne ciepłe światło w świecie |
| Uprawa glonów | śluzowy polip: zwinięty, z zalążkami na palcach, pełen kolonii | fiolet z miętowymi czubkami |
| Grzybnia | ozdoba | przygaszony błękit, bez obrysu |

## Do zrobienia

- Bariera, cysta i dymek pogody mają jeszcze stary styl (HUD i menu norki są już w nowym, `ART_BIBLE.md` §5).
- Test na sprzęcie docelowym: shadery były sprawdzone tylko na renderze programowym.
- Zmiana kształtu świata unieważnia edycje terenu ze starych zapisów.

---

# Część I: wcześniejszy research i koncept


Status: **propozycja do akceptacji**. W grze nic jeszcze nie zmieniono.
Plan dotyczy tła, terenu i obiektów. Woda i postać zostają takie, jakie są w Twojej nowszej, lokalnej wersji.

![Po lewej gra teraz, po prawej koncept](../obrazki/przed_po.png)

Po lewej są zrzuty z obecnej gry (seed 123). Po prawej kadry koncepcyjne w tej samej siatce 320×180. To rysunki z `tools/generators/build_world_concept.py`, a nie działająca gra.

---

## 1. Koncept w trzech zdaniach

1. **Mech to rusztowanie z listków i pędów, nie wzgórze z teksturą.** Chodzisz po osobnych, zachodzących na siebie listkach, a między nimi widać ciemne szczeliny.
2. **Każda rzecz w świecie leży, rośnie albo wisi na czymś.** Nic nie lewituje.
3. **Jasność mówi, co jest czym.** Tło jest spokojne, grunt ma ciągłą jasną krawędź, a rzeczy do zebrania mają ciemny obrys, własny kolor i błysk.

---

## 2. Co dokładnie jest nie tak

Uruchomiłem grę w Godot 4.7.2, zrobiłem zrzuty i zmierzyłem obraz.

| Co widać | Przyczyna w kodzie |
|---|---|
| **Listki wyglądają jak pióra albo lina** | **Błąd shadera**, opisany pod tabelą. |
| **Świat jest zbity** | Pole gęstości daje pod powierzchnią 59–84% litej masy, a siatka maluje ją w całości nieprzezroczystą teksturą. Gęstwina wygląda jak pagórek ziemi z namalowanymi pędami. |
| **Tło jest puste** | Tło Gęstwiny ma jasność L\* 6–7 (skala 0–100), czyli prawie czerń. Sylwetek pędów praktycznie nie widać. |
| **W tle są poziome i pionowe cięcia** | `_build_atmosphere()` rysuje prostokątne pasma o twardych granicach. |
| **Zasoby lewitują** | `TerrainChunk` stawia je na `fy - 8`, a sprite ma dodatkowe `-6`. Środek obrazka wisi 14 px nad gruntem. |
| **Norka i farma to płaskie deseczki** | `shelter_marker.png` i `grow_spot.png` mają poziomą brązową podstawę i nie dopasowują się do nachylenia. |
| **Nie wiadomo, co zbierać** | Dekoracyjna grzybnia jest żółta jak pyłek. Glony są zielone na zielonym. Pyłek i norki to jedyne „znaki”, ale wyglądają jak ikony. |

### Błąd shadera Korony

`mat_fresh_moss` w `organic_moss_world.gdshader` obraca **bezwzględną** pozycję w świecie o kąt, który zmienia się od miejsca do miejsca. Im dalej od startu, tym mocniej wzór się zgniata.

![Błąd shadera](../obrazki/blad_shadera_korony.png)

Górny rząd to obecna gra przy x = 1720, 5056 i 43 860. Dolny to te same miejsca ze stałym kątem. Poprawka na już to jedna linia:

```glsl
float ang = -0.85; // bylo: -0.85 + (vnoise(wp * 0.004 + seed * 0.13) - 0.5) * 1.3
```

Sama poprawka usuwa pióra, ale świat dalej jest zbity. Dlatego potrzebna jest reszta planu.

---

## 3. Jak wygląda prawdziwy mech w tej skali

Kotwica bez zmian: **1 px ≈ 14 µm**, ekran to ok. 4,5 mm.

> **Pewność źródeł.** Sieć tej sesji blokuje otwieranie stron, więc nowe liczby pochodzą z wyników wyszukiwania, a nie z lektury całych artykułów. **[S]** = wynik wyszukiwania, **[D]** = nasze wcześniejsze dokumenty, **[P]** = decyzja projektowa.

| Fakt | W grze |
|---|---|
| Listek *Grimmia pulvinata*: 1–2,4 mm × 0,3–0,6 mm [S1, S2] | 70–170 px długości, 20–40 px szerokości. Widziany z boku jest znacznie cieńszy: 12–20 px. |
| Listek kończy się **szklistym włoskiem**, do 1,9 mm [S1] | Biała nitka 1 px, 8–40 px. Znak rozpoznawczy Korony. |
| Komórki listka 5–14 µm, przy nasadzie do 70 µm [S1] | Siatka komórek ma ok. 1 px, więc rysujemy ją symbolicznie i tylko pod światło. |
| Dolne listki w poduszce tracą światło, obumierają i tworzą szczątki [S3] | Przejście zielony → żółty → brązowy to ten sam pęd, a nie inny materiał. |
| Ryzoidy są nieliczne, rudobrązowe, przy nasadzie [S1] | Rude nitki tylko nisko. W Koronie ich nie ma. |
| Porowatość torfowca ok. 0,95–0,97 [S4] | To inny mech niż nasz, ale kierunek jest jasny: poduszka to głównie pusta przestrzeń. |
| Suchy listek *Syntrichia* owija się wokół łodygi, mokry się rozchyla [S5] | Susza zmienia sylwetkę świata, nie tylko kolor. |
| Woda trzyma się w kącie między listkiem a łodygą [D] | Tam jest norka. |
| Pyłek sosny: 51–100 µm, **dwa worki powietrzne** [S6] | 4–7 px. Kształt z dwoma „uszami”, od razu rozpoznawalny. |
| Kolonie *Nostoc* na mchu: 30–88 µm, galaretowate [S7] | Koraliki 2–6 px w kępce. To nasze „glony” (ściśle: sinice). |
| Skorupka ameby *Arcella*: do 300 µm, żółta, z wiekiem brązowa [S8] | Miseczka do 21 px. Naturalna doniczka. |

---

## 4. Trzy strefy

### Korona
![Korona](../obrazki/concept_korona.png)

- **Tło:** jasna, chłodna mgła i 2 warstwy sylwetek pędów. Dalej znaczy jaśniej.
- **Grunt:** pomost z zielonych listków 66–104 px, każdy z ciemnym obrysem 1 px.
- **Pod gruntem:** opadające listki, łodygi i ciemne szczeliny.
- **Akcenty:** szkliste włoski, krople rosy na czubkach.

### Gęstwina
![Gęstwina](../obrazki/concept_gestwina.png)

- **Tło:** ciemniejsze niż w Koronie, ale sylwetki nadal czytelne.
- **Grunt:** żółknące, oliwkowe listki. Pionowe łodygi z listkami dają rytm.
- **Do poprawy względem konceptu:** listki są tu za blisko koloru bohatera (różnica L\* tylko 3). W grze przesuwamy je w stronę oliwki i przyciemniamy do L\* najwyżej 50.

### Podłoże
![Podłoże](../obrazki/concept_podloze.png)

- **Tło:** prawie czarne, z cieniami wielkich ziaren.
- **Grunt:** zwinięte martwe listki, okruchy humusu, ziarna piasku 13–60 px.
- **Skały:** kanciaste ziarna kwarcu (chłodne) i skalenia (ciepłe) z dużymi, płaskimi ściankami. Leżą na gruncie i w nim tkwią, zamiast równomiernie go wypełniać.
- **Sufit:** rude ryzoidy.

### Zasady nieregularności
- Trzy skale naraz: duża bryła (60–170 px), średnia (15–40 px), drobiazg (2–8 px).
- Rozmieszczenie skupiskami: gęsto, potem pusto. Nigdy co stałą odległość.
- Co 1–2 ekrany jeden **punkt charakterystyczny**: wielkie ziarno, zwalony pęd, kropla, pusta skorupka.
- Co najmniej 1/3 kadru to spokojne tło.

---

## 5. Kontrast: co jest czym

### Drabina jasności (L\* 0–100)

| Warstwa | Korona | Gęstwina | Podłoże | Zasada |
|---|---|---|---|---|
| Tło | 24–41 | 14–22 | 10–19 | Bez jasnych punktów i obrysów |
| Szczeliny w masie | 5–18 | 4–12 | 2–10 | Zawsze ciemniejsze niż tło, więc nie wyglądają na przejście |
| Grunt | 30–60 | 28–50 | 18–40 | Obrys 1 px między listkami |
| Krawędź chodzenia | 75–82 | 70–78 | 45–60 | **Ciągła** linia, tylko tam, gdzie da się stać |
| Do zebrania | 80–97 | 80–97 | 80–97 | Obrys + własny kolor + błysk |

Górny limit tła `#3E6A58` z `ART_BIBLE.md` zostaje bez zmian.

### Cztery klasy obiektów

| Klasa | Wygląd | Ruch |
|---|---|---|
| **Zbierasz** (pyłek, glony) | Ciemny obrys 1 px, biały punkt światła, kolor zarezerwowany | Błysk co 3–5 s. W zasięgu jasny obrys |
| **Używasz** (norka, uprawa) | Ciepłe światło albo woda, sylwetka większa niż bohater | Powolny puls |
| **Niszczysz** (zator) | Splot rudych ryzoidów w poprzek przejścia, bez jasnej krawędzi | Drży po trafieniu |
| **Ozdoba** | Brak obrysu, białego punktu i kolorów zarezerwowanych | Tylko lekkie kołysanie |

### Kolory zarezerwowane

| Kolor | Znaczy tylko |
|---|---|
| Cytrynowy `#FFE36E` | Pyłek |
| Mięta `#5CF0B4` | Glony |
| Bursztynowe światło | Norka |
| Turkus + biała krawędź | Woda |

- **Dekoracyjna grzybnia traci żółty i miętowy.** Zostaje blada, `#AABAA4`, bez światła.
- **Obrys jest konieczny, nie ozdobny.** Sam pyłek na listku ma kontrast tylko 2,3–2,7:1, a glony 2,4–5,0:1. Z obrysem to 14,6:1 i 11,4:1.
- **Kolor nigdy nie jest jedyną wskazówką** (zgodnie z Xbox Accessibility Guideline 103 [S9]). Pyłek ma „uszy”, glony to kępka koralików.

---

## 6. Obiekty od nowa

![Obiekty](../obrazki/concept_obiekty.png)

Od lewej: pyłek, glony i trzy etapy uprawy: pusta, zasadzona, gotowa.

### Zbieranie z ziemi
- **Leży naprawdę.** Obiekt jest obrócony do nachylenia i wciśnięty w grunt na 1–3 px. Pyłek jest często częściowo zasłonięty listkiem, ale **co najmniej 60% zawsze widać**.
- **Losowe grupy:** 45% pojedyncze, 35% po 2–3, 20% po 4–6 sztuk.
- **Miejsca z sensem:**
  - pyłek: zagłębienia listków, czubki, powierzchnia wody, czasem ziarno piasku;
  - glony: brzeg wody, mokre ściany, spód listka.
- **Zbieranie:** podchodzisz, obiekt dostaje jasny obrys, używasz sztyletów jak teraz. Grupa ubywa po ziarnku, a brzuch zmienia kolor.
- **Odnowa:** pyłek spada z góry po cyklu pogody i osiada w nowym miejscu. Glony odrastają tam, gdzie jest mokro.
- **Ilość jedzenia na chunk zostaje taka jak dziś** (1–2 pyłku, 2–3 glonów). Zmienia się układ, nie balans.

### Norka zamiast „łóżka”
- Wielki, zżółknięty listek zwinięty przy łodydze, a pod nim ciepły cień. W kącie stoi woda.
- Posłanie to **zrzucona wylinka i puch z ryzoidów**, żadnych desek.
- Rozmiar ok. 80×70 px, więc widać ją z drugiego końca ekranu.
- Stany: *wolna* (szara, mało wody) → *Twoja* (bursztynowe światło, pełna woda, posłanie).

### Uprawa zamiast „farmy alg”
- Miseczka to **pusta skorupka ameby**, wrośnięta w listek i pełna wody.
- Stany: *pusta* (lustro wody) → *zasadzona* (3 koraliki) → *gotowa* (duża kolonia i kropla).
- Stoi przy norce albo w wilgotnym miejscu, nigdy na przypadkowym zboczu.

### Pozostałe rekwizyty
Skrzynka, belka, dywanik, lampa i słoiki nie pasują do skali 0,5 mm. Nie wchodzą do nowego świata.

---

## 7. Jak to zbudować

**Najważniejsza decyzja: kształt świata i kolizje zostają, zmienia się tylko rysowanie.** `WorldGen.density()` steruje chodzeniem, zalewaniem, basenami i norkami. Ruszenie go zepsułoby działające mechaniki.

### Warstwy, od tyłu

| Z | Warstwa | Co to |
|---|---|---|
| −30 | `BackParallax` | Mgła strefy i dalekie sylwetki |
| −14 / −12 | `MossBackdropGenerator` | Bliższe pędy, jaśniejsze niż dziś |
| −5 | **Wnętrze** (nowe) | Siatka masy z prostym, ciemnym shaderem |
| −3 | **Rusztowanie** (nowe) | Łodygi i przygaszone listki wewnątrz masy |
| 0 | **Pomost** (nowe) | Listki wzdłuż konturu kolizji + krawędź chodzenia |
| +1 | Obiekty i bohater | |
| +2 | **Zasłona** (nowe) | Rzadkie czubki listków przed łapkami, najwyżej 6 px |

Wartości Z trzeba uzgodnić z wodą z Twojej wersji. Dziś woda ma −1.

### Nowe pliki
- `src/world/gen/MossScaffold.gd`: układa listki, łodygi i ziarna. Losuje z hasza komórki świata, jak obecny `TerrainDetailer`, więc chunki się zszywają.
- `src/world/gen/SurfaceAnchor.gd`: zwraca punkt na widocznym konturze, nachylenie i rodzaj podłoża. **Z niego korzysta każdy obiekt.** To usuwa lewitowanie u źródła.
- `assets/sprites/world/moss_atlas.png`: ok. 40 elementów:
  - 12 listków (3 strefy × 4 kształty), 6 łodyg, 8 ziaren;
  - 6 martwych listków, 4 kępki ryzoidów, 4 drobiazgi.
- `assets/shaders/moss_piece.gdshader`: kołysanie, wysychanie i światło od tyłu.

### Zmiany w istniejących

| Plik | Zmiana |
|---|---|
| `TerrainChunk.gd` | Etap 2 buduje pomost i rusztowanie. Etap 3 stawia obiekty przez `SurfaceAnchor` |
| `organic_moss_world.gdshader` | Upraszcza się do ciemnego wnętrza |
| `MossBackdropGenerator.gd` | Nowa jasność, granice stref falują zamiast ciąć poziomo |
| `ResourceNode`, `GrowSpot`, `ShelterSpot` | Nowe sprite'y, stany, obrys w zasięgu. Logika bez zmian |
| `GlowSpore.gd` | Blada dekoracja bez światła, poza norką |

### Wydajność
- Elementy jednego typu idą z jednego atlasu w jednej siatce na warstwę chunka: 3–4 wywołania rysowania zamiast osobnych węzłów. Dziś każda nitka to osobny `Line2D`.
- Limit: ok. 250 elementów na chunk.
- **Istniejący problem:** próbkowanie i siatka chunka zajęły w moim kontenerze ok. 35 i 28 ms, a budżet klatki to 7 ms. Na Twoim komputerze będzie inaczej, ale etapów nie da się przerwać w środku, więc mogą dawać szarpnięcia. Warto podzielić je na części.

---

## 8. Kolejność prac

Po każdym etapie gra działa i można ocenić efekt.

| Etap | Zakres | Gotowe, gdy |
|---|---|---|
| **0. Baza** | Wgranie Twojej najnowszej wersji na repo. Poprawka shadera Korony | Listki wyglądają tak samo przy x = 0 i x = 40 000 |
| **1. Obiekty na ziemi** | `SurfaceAnchor`, skupiska, obrót do nachylenia | Żaden obiekt nie wisi: odstęp od gruntu ≤ 1 px na 20 seedach |
| **2. Czytelność** | Drabina jasności, tło, kolory zarezerwowane, obrysy | Pomiar L\* mieści się w tabeli z §5 |
| **3. Próbka świata** | Atlas i pomost **tylko dla Korony** | **Twoja akceptacja wyglądu**, zanim robimy resztę |
| **4. Pozostałe strefy** | Gęstwina, Podłoże, płynne przejścia | Każdą strefę poznajesz po samym kadrze |
| **5. Norka, uprawa, zator** | Nowe sprite'y i stany | Rozpoznajesz stan bez czytania podpowiedzi |
| **6. Życie** | Susza zwija listki, pyłek opada, kołysanie | Suszę widać po kształcie świata |
| **7. Szlif** | Wydajność, wersja Web, aktualizacja dokumentów | Brak spadku FPS względem etapu 0 |

Etapy 1 i 2 dają największą poprawę najmniejszym kosztem. Etap 3 to punkt kontrolny: jeśli styl nie siądzie, zmieniamy go na jednej strefie, nie na trzech.

### Jak sprawdzamy
- **Te same kadry:** seedy 1, 123 i 777, stałe miejsca, przed i po. Bazą jest `CaptureInfinite`.
- **Test mrużenia:** kadr zmniejszony do 80×45 w szarości. Bohater, grunt i zasoby muszą być widoczne.
- **Daltonizm:** symulacja deuteranopii i protanopii dla pyłku i glonów.
- **Testy gry:** `VerifyFixes` daje dziś 129/129. `VerifyMVP` jest **niestabilny już teraz**: w dwóch przebiegach dał 1 i 6 błędów. Trzeba go ustabilizować na etapie 0, żeby nie mylić starych błędów z nowymi.

### Ryzyka

| Ryzyko | Co robimy |
|---|---|
| Szczeliny w masie wyglądają jak przejścia | Są ciemniejsze niż tło, węższe niż 10 px i nie przecinają krawędzi chodzenia |
| Pomost wygląda jak warkocz (widać to trochę w koncepcie) | Zmienna długość i kąt, przerwy z humusem, ziarnami i kępkami |
| Łapki nie trafiają w widoczny listek | Górna krawędź listka idzie po konturze kolizji, odchyłka ≤ 2 px |
| Konflikt z Twoją wersją wody i postaci | Etap 0 przed jakąkolwiek zmianą |

---

## 9. Co zmieni się w wytycznych

Po akceptacji aktualizujemy:
- **`ART_BIBLE.md` §2b, §4:** „masa zawsze gruba i włóknista” → „pomost z listków i ciemne szczeliny”. Dochodzą drabina jasności i kolory zarezerwowane.
- **`WORLDGEN.md`:** nowe warstwy i `SurfaceAnchor`.
- **`GDD.md`:** norka, uprawa, zasady zbierania.
- **`HABITAT_RESEARCH.md` §2:** wymiary listka, włosek, *Nostoc*, *Arcella*.

---

## 10. Do Twojej decyzji

1. **Styl:** czy koncept z góry strony to właściwy kierunek?
2. **Najnowsza wersja:** wgrasz ją na repo przed startem? Bez tego grozi nam ręczne łączenie zmian w wodzie.
3. **Sprite'y listków:** proponuję wygenerować je skryptem i zapisać do Aseprite, jak przy niesporczaku. Potem możesz je poprawiać ręcznie.

---

## Źródła
- [S1] *Grimmia pulvinata*, VicFlora: https://vicflora.rbg.vic.gov.au/flora/taxon/da6b5402-73c1-43a6-944a-93292c4c533c
- [S2] *Grimmia pulvinata*, Flora of North America: https://floranorthamerica.org/Grimmia_pulvinata (British Bryological Society podaje 3–4 mm, więc źródła się różnią)
- [S3] Ekologia mszaków, Australian National Botanic Gardens: https://anbg.gov.au/bryophyte/ecology.html
- [S4] Porowatość dwóch gatunków *Sphagnum*: https://www.researchgate.net/publication/354326638
- [S5] *Syntrichia ruralis*: https://en.wikipedia.org/wiki/Syntrichia_ruralis · woda w kątach listków: https://pmc.ncbi.nlm.nih.gov/articles/PMC10244898
- [S6] *Pinus sylvestris*, PalDat: https://www.paldat.org/pub/Pinus_sylvestris
- [S7] *Nostoc interbryum*: https://tb.plazi.org/GgServer/html/8A0B8B74886AFF90FF5E48FCCA59FCA5
- [S8] Ameby skorupkowe (wymiary wg wyniku wyszukiwania): https://en.wikipedia.org/wiki/Testate_amoeba · https://www.micrographia.com/specbiol/protis/homamoeb/amts0100.htm
- [S9] Xbox Accessibility Guideline 103: https://learn.microsoft.com/en-us/gaming/accessibility/xbox-accessibility-guidelines/103
- Rozdzielanie planów w *Hollow Knight*: https://medium.com/3d-environmental-art/the-art-of-hollow-knight-f4c05dda3882
- MultiMesh w Godot: https://docs.godotengine.org/en/4.7/tutorials/performance/using_multimesh.html
