# Research: realne środowisko niesporczaków → świat gry

Dokument źródłowy dla `ART_BIBLE.md`, `GDD.md` i generatora mapy. Oznaczenia pewności:
**[✔]** potwierdzone w źródłach · **[~]** wiedza ogólna z botaniki/zoologii, niecytowana tutaj · **[?]** hipoteza projektowa (dobra dla gry, niepotwierdzona badaniem).

---

## 1. Najważniejsze wnioski (TL;DR)

1. **Świat to rośliny, nie ziemia.** Przez większość kępki gracz chodzi po łodyżkach i listkach mchu, a nie po glebie. Ziemia pojawia się dopiero na samym dnie. Mech nie ma korzeni, ma **chwytniki (ryzoidy)**: cienkie, rude nitki. W dokumentach zamieniamy więc „korzenie” na „ryzoidy/łodygi”.
2. **Niesporczak jest aktywny tylko w filmie wody** [✔]. To nie jest zwierzę wodne ani lądowe, tylko „limnoterrestryczne”: chodzi w cienkiej warstwie wody oblepiającej rośliny. Gdy mech wysycha, zwija się w beczułkę na miejscu [✔].
3. **Niesporczaki słabo pływają** [~]. Nawet w wodzie chodzą pazurkami po podłożu i niezgrabnie machają łapkami. Swobodne pływanie 360° to licentia poetica. Lepsza mechanika: **w wodzie można wspinać się po każdej ścianie**, a w otwartej toni ruch jest tylko powolnym dryfem.
4. **W badaniu terenowym niesporczaki nie migrowały w kępce w odpowiedzi na wysychanie** [✔] (Nelson & Adkins 2001). Przetrwały w beczułce i w górnej, i w dolnej warstwie. Wniosek dla gry: ucieczka do schronu to mechanika ryzyka, a nie biologii. Uzasadnienie w fikcji: w kątach liściowych woda zostaje najdłużej, a beczułki rozwiewa wiatr i rozmywa woda. Bierne roznoszenie beczułek jest realnym mechanizmem rozprzestrzeniania [~], więc to dobrze uzasadnia porwanie przez wiatr.
5. **Oczy zależą od mikrosiedliska** [✔]. Matsko i in. 2026 (Applied Soil Ecology 226: 107308, preprint z 20.07.2026, 546 prób mchów) piszą, że struktura mikrosiedliska przewiduje obecność oczu. Ślepe taksony skupiają się przestrzennie, a światło zależy od formy wzrostu mchu. Uwaga: związek z preferencją świetlną mchu był „słabszy, ale w tym samym kierunku”. To nie jest twarde „ślepe żyją tylko w ciemnych kępkach”. Dla gry to świetny pretekst, żeby Podłoże było strefą zmysłów innych niż wzrok (patrz §6).
6. **Rozmieszczenie jest plamiste nawet w jednej kępce** [✔]. Na torfowiskach w kopcach (dalej od lustra wody) było więcej niesporczaków niż w dolinkach. Mapa nie powinna więc być jednolita: trzeba ją budować z wyraźnych „mikroświatów”.

---

## 2. Skala: kotwica pikselowa

Sprite bohatera ma ramkę 32×32, a ciało ok. **28 px** długości przy realnych ~0,3–0,5 mm (*Macrobiotus* ~0,4 mm). Przyjmujemy **1 px ≈ 14 µm**.
Ekran **320×180** pokazuje ok. **4,5 × 2,5 mm** mchu. Wartości px poniżej przeliczone z tej kotwicy (zaokrąglenia ±10%).

| Obiekt | Realny rozmiar | W grze (px) | Jak wygląda w tej skali |
|---|---|---|---|
| Niesporczak (Macrobiotus/Ramazzottius) | 0,3–0,5 mm | 28 (ciało) | bohater |
| Listek mchu: długość | ~0,5–3 mm [~] | **35–215** | wielka wygięta kładka lub dach |
| Listek: grubość | 1 warstwa komórek (~10–20 µm) [✔] | **1–2** (rysować 2–3) | cienka, półprzezroczysta płyta-witraż |
| Komórka liścia | ~10–20 × 20–80 µm [~] | 1×2 – 1×5 → **stylizacja 3×6 – 4×10** | siatka „cegiełek” widoczna pod światło |
| Żeberko (costa) | <1/5 szerokości liścia [✔] | 2–4 | ciemniejszy grzbiet przez środek liścia |
| Łodyżka mchu | ~0,1–0,3 mm [~] | **7–21** | gruby, pionowo-ukośny pień: główna ściana/słup |
| Ryzoid (chwytnik) | ~10–25 µm średnicy [~] | **1–2** | rude liny, splątane w filc |
| Strzępka grzyba | 2–10 µm [~] | 1 (jasna) | cieniutka biała nitka, pajęczyna |
| Ziarno piasku (drobny–gruby) | 0,1–1 mm [~] | **7–70** | kanciasty, półprzezroczysty głaz kwarcu |
| Ziarno pyłku | 20–100 µm [~] | 2–7 | kulka z ornamentem, zasób |
| Okrzemka | 10–100 µm [~] | 2–7 | szklane pudełeczko z prążkami |
| Komórka glonu / kolonia | 5–20 µm / kolonie większe | 1 / 6–20 | zielone grona na mokrych ścianach |
| Wrotek | 0,1–0,5 mm [~] | 7–35 | fauna: konkurent/ofiara Milnesium |
| Nicień | 0,3–1 mm × ~20 µm [~] | 21–70 × 1–2 | długi wijący się „wąż”: zagrożenie |
| Ameba skorupkowa (skorupka) | 30–150 µm [~] | 2–11 | puste urny: rekwizyt, kryjówka |
| Kropla rosy na czubku liścia | 0,1–1 mm [~] | 7–70 | perfekcyjna kula: soczewka światła |

**Konsekwencje:**
- Korytarz 24–38 px ≈ 0,34–0,53 mm. To realna szerokość szczelin między listkami.
- Ziarna piasku to **7–70 px, nie 1 px**. Na Podłożu są głazami i ścianami.
- Ryzoidy i strzępki to **jedyne** elementy rysowane 1–2 px liniami. Wszystko inne to duże, czytelne bryły.

---

## 3. Anatomia kępki mchu jako 3 strefy gry

Przekrój pionowy poduszki mchu (np. *Bryum*, *Grimmia*, *Hypnum* na kamieniu/korze):

### 3.1 Korona (`Canopy`): żywe wierzchołki pędów
- Ciasno upakowane, spiralnie ułożone, **jednowarstwowe** listki [✔], zielone i półprzezroczyste. Pod słońce widać w nich siatkę komórek z żeberkiem.
- Krople rosy jak kule na czubkach liści. Pyłek i zarodniki opadają z góry.
- Najjaśniej, największe wahania wilgotności, UV i wiatr → `EXPOSED`.
- Mieszkańcy: niesporczaki z oczami. W pełnej wersji także opancerzone heterotardigrady w typie *Echiniscus*, typowe dla suchych, wystawionych mchów i porostów [~].

### 3.2 Gęstwina (`Thicket`): starsze pędy i kąty liściowe
- Grube łodyżki jako słupy, liście odchylone od łodygi jak dachówki. W **kątach liściowych** (wklęsłej nasadzie liścia przy łodydze) magazynuje się woda kapilarna. **[✔]** Badanie *Syntrichia* (AoB Plants 2023) pokazuje, że pochwiaste nasady liści tworzą sieć przestrzeni kapilarnych, a pojemność zależy od kąta i wklęsłości liścia względem łodygi. Woda płynie od podstawy łodygi w górę. Że niesporczaki *wybierają* te miejsca na kryjówkę, to nadal **[?] hipoteza projektowa**.
- Liście zaczynają żółknąć. Między pędami są mostki wodne i błony.
- `PARTIAL`. Tu jest **norka startowa = kąt liściowy**, nie jama w ziemi.
- Mieszkańcy: *Macrobiotus*, *Ramazzottius* (wszystkożerne i roślinożerne, przekłuwają komórki mchu i glonów).

### 3.3 Podłoże (`Substrate`): warstwa obumierająca + filc ryzoidów + ziemia
- Brązowe, pomarszczone, półprzezroczyste stare liście. Łodygi owinięte gęstym filcem rudych ryzoidów, które podciągają wodę jak knot [~].
- Strzępki grzybów, ziarna piasku jak głazy, kawałki kory i liści drzew, okrzemki, puste skorupki ameb.
- Najciemniej i najwilgotniej → `SHELTERED`. Tu skupiają się taksony bez oczu (Matsko i in. 2026 [✔], przy zastrzeżeniu z §1.5).
- Mieszkańcy i zagrożenia: drapieżny *Milnesium* (je wrotki, nicienie, glony i **mniejsze niesporczaki**, np. *Diphascon*, *Hypsibius* [✔]), nicienie, ameby (drapieżniki niesporczaków [✔]).

---

## 4. Woda w skali 0,5 mm

W tej skali dominuje napięcie powierzchniowe [~]. Woda nie tworzy płaskich stawów. Rysujemy ją jako:

| Forma | Gdzie | Kształt w grze | Mechanika |
|---|---|---|---|
| **Film** | na każdej mokrej powierzchni | 1–2 px błyszcząca krawędź na listku/łodydze | w filmie wilgotność nie spada. To „ścieżka życia” |
| **Menisk w kącie liściowym** | nasada liścia przy łodydze | wklęsła soczewka, wypukła ku powietrzu | schron i regeneracja. Kurczy się ostatni |
| **Mostek kapilarny** | między dwoma blisko leżącymi listkami | pionowa „klepsydra” z wciętą talią | pionowe przejście (wspinanie w wodzie) |
| **Kropla rosy** | czubki liści w Koronie | kula, refleks + soczewkowe zniekształcenie tła | szybka regeneracja, znika w suszy |
| **Zalanie (deszcz)** | cała kępka nasiąka jak gąbka | mostki łączą się w duże komory | otwiera skróty, które w suszy znikają |
| **Bąbel powietrza** | uwięziony w wodzie między liśćmi | jasna kula z ciemną obwódką | przeszkoda / tymczasowa „kieszeń suszy” |

**Kluczowy pomysł spinający:** pogoda zmienia geometrię wody, a geometria wody zmienia mapę.
- `HUMID` (po deszczu): mostki pełne, komory połączone, wiele tras.
- `DRYING_WARNING`: mostki chudną (talia klepsydry się zwęża), kropelki rosy znikają.
- `DROUGHT`: zostają tylko meniski w kątach liściowych. To dosłownie mapa schronień.

`WaterZone` dostaje parametr `fill: 0..1` (sterowany przez `WeatherManager`). Wielokąt kurczy się do punktu kotwicy (kąt liściowy), a mostki o `fill < próg` rozrywają się na dwie soczewki.

---

## 5. Różne niesporczaki i ich środowiska: pula na postacie, NPC i przyszłe biomy

| Siedlisko | Przykładowe rodzaje | Charakter | Użycie w grze |
|---|---|---|---|
| Mchy i porosty na kamieniach/korze | *Macrobiotus*, *Ramazzottius*, *Milnesium*, *Echiniscus* [✔/~] | najbogatsze; więcej niesporczaków w mchu niż w porostach [✔] | **MVP: kępka mchu** |
| Ściółka i gleba | *Hypsibius*, *Diphascon* [~] | ciemno, wilgotno, gęsto | rozszerzenie Podłoża |
| Torfowisko (*Sphagnum*) | różne | liście z wielkimi, martwymi komórkami wodonośnymi z porami [✔]; więcej niesporczaków w kopcach [✔] | biom 2: „labirynt w szklanych komórkach” |
| Osady słodkowodne | *Hypsibius exemplaris* (gatunek laboratoryjny) [~] | stała woda, mniej suszy | biom: staw, inne zagrożenia |
| Lodowiec, otwory krioknitowe | *Hypsibius klebelsbergi* (dominujący na lodowcu Forni) [✔] | zimno, ciemny pył na lodzie | biom końcowy / ciekawostka |
| Morze, piasek międzyziarnowy | *Batillipes*, *Echiniscoides* (kotwiczą się w piasku, także na pąklach) [✔] | ruch między ziarnami, fale | biom: „plaża pod mikroskopem” |

**NPC i fauna w kępce (po MVP):** *Milnesium* jako drapieżny „boss” Podłoża, nicienie jako patrolujące zagrożenie, wrotki jako neutralna fauna (pokarm Milnesium, więc odciągają drapieżnika), ameby skorupkowe jako puste skorupki-kryjówki, *Echiniscus* jako opancerzony NPC w Koronie.

---

## 6. Jak to spina grę (rekomendacje)

1. **Język kształtów: 4 bryły zamiast szumu.**
   - *Liść*: długa, wygięta, cienka płyta, półprzezroczysta, z siatką komórek i żeberkiem. **Kolizja jednostronna (one-way) od góry** oraz dach od dołu.
   - *Łodyga*: gruby, lekko wygięty słup. Pełna kolizja, główny szkielet tuneli.
   - *Filc ryzoidów*: rude liny 1–2 px. Na Podłożu dają kolizję „miękką” (spowolnienie) i są materiałem dla `SoftBarrier`.
   - *Ziarno piasku*: kanciasty, półprzezroczysty głaz 8–65 px. Pełna kolizja na Podłożu.
2. **Wilgotność = film, a nie strefa.** Hydration zależy od tego, czy powierzchnia pod łapkami jest mokra (film), plus od ekspozycji strefy. Gracz czyta mapę po połysku krawędzi.
3. **Woda = pion.** Zamiast swobodnego pływania: w wodzie przyczepność do każdej ściany (wspinaczka po łodydze wewnątrz mostka) i wolny dryf w toni. Pionowe przejścia między strefami to mostki kapilarne, które pogoda otwiera i zamyka.
4. **Norka = kąt liściowy z meniskiem.** Ciepłe światło daje słońce przefiltrowane przez żółknący liść (bursztynowy witraż), a w Podłożu bioluminescencja grzybni. Grzybki kapeluszowe są w tej skali za duże: owocnik ma milimetry–centymetry, czyli większy niż cały ekran. Zastępujemy je **świecącą grzybnią i zarodnikami** (`GlowSpore` = skupisko zarodników/strzępek). Bioluminescencja grzybów istnieje w realu, ale w mchu to licentia poetica [?].
5. **Pokarm z biologii:** przekłuwanie **komórek liścia mchu** (zielone, w Koronie i Gęstwinie), kolonii glonów (mokre ściany) i pyłku (Korona, opadający). Treść barwi brzuch (`GutTint`): zielony, żółty, oliwkowy.
6. **Podłoże jako strefa „ślepa”:** ciemno, sylwetki ledwie widoczne. Zmysł `Q` (wibracja / chemia) pokazuje ścieżkę do bazy i pozycje nicieni pulsującymi konturami. Uzasadnienie w Matsko i in. 2026.
7. **Susza jako wyścig do menisku:** biologicznie niesporczak zwija się tam, gdzie stoi, i to nadal działa (beczułka przeżyje). Wybór gracza dotyczy tego, gdzie się obudzi: w kącie liściowym zostaje, na otwartym liściu wiatr lub deszcz go przeniosą.

---

## 6a. Dodatkowe fakty → mechaniki
Pełna tabela (prędkość chodu, śliski kwarc, powolne wysychanie jako uzasadnienie schronu, transport ślimakiem, linienie i stylety, jaja w wylinkach) jest w `docs/REFERENCES.md` §3.

---

## 7. Paleta i kontrast (zasada czytelności)

| Rola | Kolory | Zasada |
|---|---|---|
| Tło głębokie (niedostępne pędy) | `#0E1714`, `#14211E`, `#1D302B` | 2–3 odcienie, zero jasnych kropek i szumu |
| Tło bliższe (sylwetki liści) | `#284038`, `#344A4C` | chłodny półmrok, niski kontrast |
| Liść żywy (Korona) | `#2F5A2E`, `#4E8A48`, `#84BD58`, `#C3E07A` (refleks) | siatka komórek tylko w świetle |
| Liść starzejący (Gęstwina→Podłoże) | `#6B6A2A`, `#A0852F`, `#D2B25A` | bursztynowy witraż norki |
| Martwy liść / torf | `#2E241C`, `#4A3424`, `#6B4A2E` | płaskie plamy, nie „kasza” |
| Ryzoidy | `#7A3B18`, `#A65A2A` | linie 1–2 px |
| Kwarc (piasek) | `#8C8A78`, `#C9C3A6`, `#EDE6C8` (krawędź) | duże fasety, półprzezroczysty środek |
| Woda | `#1F5B6B` (toń), `#3F97A6`, `#C7F7FA` (tylko styk woda–powietrze) | jasna linia **wyłącznie** na menisku |
| Grzybnia / zarodniki | `#E8F0D8` (strzępki), `#F5BE62` / `#8EE0E8` (blask) | jedyne ciepłe punkty w Podłożu |

**Reguła kontrastu:** najwyższy kontrast i najjaśniejsza krawędź mają tylko powierzchnie, po których można chodzić. Tło nigdy nie ma krawędzi jaśniejszej niż `#344A4C`.

---

## 8. Decyzje (zamknięte)

- **Rozdzielczość: `320×180`** (tak jest w `project.godot`). Sprite niesporczaka 32×32 (ciało 28 px) jest zaprojektowany pod tę siatkę i zajmuje ok. 9% szerokości ekranu. Przy 480×270 zrobiłby się za mały i stracił czytelność. Koszt: na ekranie mieści się ok. 4,5 mm mchu, więc pojedyncze listki (35–215 px) często wychodzą poza kadr. To zaleta: sprzedaje skalę, jakby kamera była przyklejona do mikroskopu.
- **Materiały: `FreshMoss / TangledThicket / RhizoidMat / WetPeat`** istnieją w kodzie (`OrganicMass.material_type` → shader `biome_mode`). Biologiczne przypisanie: FreshMoss = żywe listki Korony, TangledThicket = łodyżki i żółknące listki Gęstwiny, RhizoidMat = filc chwytników w dole pędów, WetPeat = martwe listki, torf i kwarc Podłoża. Szczegóły w `ART_BIBLE.md` §2a.

---

## 9. Plan wdrożenia (techniczny, kolejność)

1. `MossStem` (`@tool`, splajn + grubość, pełna kolizja) zamiast części `OrganicMass` w Koronie i Gęstwinie.
2. `MossLeaf` (`@tool`, krzywa Béziera + grubość 2–3 px, `one_way_collision`, shader siatki komórek + translucencja od tylnego światła).
3. `SandGrain` (wielokąt 5–8 wierzchołków, fasety, kolizja) i `RhizoidTangle` (`Line2D`, bez kolizji albo jako strefa spowolnienia).
4. `WaterZone.fill` + kotwica + rozrywanie mostków. Podpięcie pod `WeatherManager`.
5. `SwimState` → `WaterCrawlState` (przyczepność do ścian w wodzie, dryf w toni).
6. `OrganicMass` zostaje tylko dla dna (torf, martwe liście). Shader bez 1-pikselowego szumu: 3 płaskie tony + rzadkie plamy.

---

## Źródła
- Nelson & Adkins 2001, *Distribution of tardigrades within a moss cushion: do tardigrades migrate in response to changing moisture conditions?*: https://dc.etsu.edu/etsu-works/19180
- Matsko i in. 2026, *Microhabitat structure predicts eye presence in bryophyte-dwelling tardigrade communities*, Applied Soil Ecology 226: 107308; preprint: https://ecoevorxiv.org/repository/view/14012/
- Mäenpää i in., tardigrady na torfowisku boreal (kopce vs dolinki): https://helda.helsinki.fi/server/api/core/bitstreams/c05ba131-8d30-44d4-a3af-c9d150dfb1af/content
- Limnoterrestryczność, film wody, beczułka: https://pmc.ncbi.nlm.nih.gov/articles/PMC6952461 · https://winvertebrates.uwsp.edu/lockwood_361_2015.html
- Siedliska, drapieżniki (ameby, nicienie), mech vs porost: https://serc.carleton.edu/microbelife/topics/tardigrade/index.html · https://en.wikipedia.org/wiki/Tardigrade
- Krioknit, *Hypsibius klebelsbergi* (lodowiec Forni): https://link.springer.com/10.1007/s00300-016-2063-2
- *Echiniscoides*, siedliska morskie: https://microbewiki.kenyon.edu/index.php/Tardigrade_Ecology
- *Milnesium tardigradum*, dieta: https://animaldiversity.org/accounts/Milnesium_tardigradum · https://bioinfo.bioimages.org.uk/html/Milnesium_tardigradum.htm
- Morfologia mchu (liście jednowarstwowe, costa): https://www3.botany.ubc.ca/bryophyte/mossintro.html · https://life.illinois.edu/moss-guide/subguide-acrocarps.html
- *Sphagnum*, komórki wodonośne z porami: https://ucmp.berkeley.edu/plants/bryophyta/sphagnomm.html
