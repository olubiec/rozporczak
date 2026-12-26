# Niesporczak: referencje ruchu, wyglądu i zachowań

Dokument roboczy dla animacji postaci, korekt sprite'a i konceptu świata.
Oznaczenia źródeł przy każdej liczbie:

| Znacznik | Skąd | Wiarygodność |
|---|---|---|
| **[D]** | Surowe dane kroków z Anderson i in. 2024 (PLOS ONE, CC-BY), repo `enwudz/gait`: 103 osobniki *Hypsibius exemplaris*, ~13 000 kroków, 33 kl/s | wysoka, policzone przez nas |
| **[P]** | Tekst artykułów (Anderson 2024, Nirody 2021 PNAS, prace o tunie) | wysoka |
| **[M]** | Nasz pomiar klatka po klatce na surowym filmie OSF `iw_21Dec_exemplaris_tardigrade01.mp4` (1024×768, 33 kl/s, odcinek 64–72 s) | średnio-wysoka, 1 osobnik |
| **[YT]** | Obserwacja z miniatur podglądu YouTube (160×90 px, 1 klatka co ~2 s w filmie z mchu, co ~5 s w Microcosmos) oraz transkrypcja narracji Microcosmos | jakościowa, bez timingów |
| **[R]** | Zdjęcia SEM przysłane przez autora gry | kształt i szczegóły |
| **[Z]** | Nasze założenie projektowe, nie fakt biologiczny | do decyzji |

> **Ograniczenie:** pliki wideo z YouTube nie zostały pobrane, bo serwis blokuje pobieranie z tego serwera. Z trzech filmów z briefu mamy opisy, rozdziały, pełną narrację Microcosmos i miniatury podglądu. Gęste dane ruchu pochodzą z otwartych nagrań naukowych (PLOS/OSF). Są to widoki z góry na płaskim podłożu, a gra pokazuje postać z boku.

---

## 1. Skala i proporcje

| Wielkość | Wartość | Źródło |
|---|---|---|
| Długość dorosłego *H. exemplaris* | 251 ± 32 µm (192–326) | [P][D] |
| Młode tuż po wykluciu | 124–150 µm | [P] |
| Szerokość / długość | **0,315 ± 0,02** (ten sam osobnik w ruchu: 0,34) | [D][M] |
| Zakres rozmiarów gromady | 50–1200 µm, zwykle < 500 µm | [YT] Microcosmos 2:48 |
| Tun / ciało aktywne (długość) | ~0,62 (164 → 101 µm) | [P] |

**Przełożenie na grę:** ciało ma ~28 px, więc **1 px ≈ 9 µm**.
- Proporcja 0,315 daje ciało 28×9 px.
- Nasz sprite ma 28×12 (0,43) i jest pękaty jak *Milnesium* / *Richtersius* z SEM [R]. To można zostawić jako stylizację „misia”, ale grzbiet węższy o 1–2 px byłby bliższy *Hypsibiusowi*.
- Tun 16/28 = 0,57 jest blisko realnych 0,62. Można dać 17 px.

Skala obiektów w mchu przy 1 px ≈ 9 µm (wartości orientacyjne z literatury ogólnej) [Z]:

| Obiekt | Realnie | W grze |
|---|---|---|
| Komórka liścia mchu | 10–30 µm | 1–3 px, czyli liść to siatka drobnych komórek |
| Szerokość liścia mchu | 0,5–1 mm | 55–110 px |
| Glony *Chlorella* | 2–10 µm | punkt 1 px; grupy po kilka |
| Ziarno pyłku | 20–50 µm | 2–6 px |
| Wrotek (bdelloid) | 150–700 µm | porównywalny z graczem |
| Nicień | 0,3–1 mm | 35–110 px, długi, bije się w kształcie litery S |
| *Milnesium* (drapieżny niesporczak) | do ~0,7 mm | 2–3× większy od gracza |

---

## 2. Chód: twarde liczby [D]

### 2.1 Tempo

| Parametr | Wartość |
|---|---|
| Prędkość średnia | **0,235 BL/s** (body lengths/s) |
| Prędkość przy marszu ciągłym | 0,25 BL/s (p10 0,16, p90 0,34; pojedyncze kroki do ~0,45) |
| Czas w marszu ciągłym | 89 % |
| Zatrzymania | 0,09 / s (średnio co ~11 s) |
| Skręty | 0,05 / s |
| Dryf kierunku przy marszu | 12,6 °/s, czyli chodzi lekkimi łukami, nigdy idealnie prosto |
| Wzorzec zachowania | zatrzymanie → kurczy tył ciała → obraca się w nowym kierunku → rusza [P] |

### 2.2 Cykl kroku: nogi 1–3 („boczne”) i nogi 4 („tylne”)

| Parametr | Nogi 1–3 | Nogi 4 |
|---|---|---|
| Podpór (stance) | 0,72 ± 0,18 s | 0,47 ± 0,13 s |
| Przenoszenie (swing) | **0,26 ± 0,03 s**, prawie stałe | **0,38 ± 0,05 s** |
| Okres kroku | 0,99 s | 0,85 s |
| Współczynnik podporu (duty) | 0,72 | 0,54 |
| Długość kroku | **0,17 BL** | 0,11 BL |

**Kluczowa reguła:** szybciej znaczy **krótszy podpór**, a przenoszenie nogi trwa prawie tyle samo.

Nogi 1–3, zależność od prędkości [D]:

| BL/s | podpór | swing | okres | duty |
|---|---|---|---|---|
| 0,10–0,15 | 1,10 s | 0,27 s | 1,39 s | 0,80 |
| 0,15–0,20 | 0,90 | 0,27 | 1,18 | 0,77 |
| 0,20–0,25 | 0,74 | 0,27 | 1,00 | 0,74 |
| 0,25–0,30 | 0,63 | 0,25 | 0,88 | 0,72 |
| 0,30–0,40 | 0,55 | 0,24 | 0,79 | 0,69 |
| 0,40–0,60 | 0,45 | 0,24 | 0,70 | 0,65 |

Nogi 4 przy tych samych prędkościach: podpór 0,77 → 0,24 s, swing ~0,33–0,39 s, duty 0,68 → 0,43.

### 2.3 Koordynacja nóg

- **Fala od tyłu do przodu po jednej stronie.** Noga przednia zaczyna przenoszenie ~**1/3 okresu** po nodze za nią: φI = 0,41 ± 0,07, mediana 0,33. Kolejność: L3, potem L2, potem L1 [D][P].
- **Lewa i prawa strona są w przeciwfazie:** φC = 0,49–0,50 [D].
- Noga 1 rusza minimalnie później, niż wynika z fali. Przednie nogi trochę „macają” [P].
- **Nogi 4** zwykle przenoszą się razem z przeciwległą nogą 3 i jednostronną nogą 2. Noga 3 nie odrywa się, gdy jej sąsiednia noga 4 jest w powietrzu [P].
- Nogi 4 przez **17,7 %** czasu stoją obie naraz (kotwica), a przez **6,5 %** robią „hop”, czyli obie przenoszą się naraz [D].
- Ile nóg 1–3 jest naraz w powietrzu [D]:

  | Wzorzec | Udział czasu |
  |---|---|
  | 0 nóg („stand”) | 7 % |
  | 1 noga („pentapod”) | 36 % |
  | 2 nogi („tetrapod”) | 49 %, z czego 38 % to przekątne |
  | 3 nogi („tripod”) | 8 % |

  **Niesporczak prawie nigdy nie ma w powietrzu więcej niż 2 z 6 nóg bocznych.**
- Wolny chód jest mniej regularny i zdarza się wtedy φI = 2/3, czyli pozorna fala od przodu do tyłu [P].
- Na miękkim podłożu pojawia się „galop”: lewa i prawa noga z tej samej pary przenoszą się razem [P].
- Pazury działają jak **haki**. Na śliskim szkle zwierzę traci przyczepność [P].
- Diagram kroków dla 8 nóg z danych autorów: `docs/research/podogram_hypsibius.png`.

![podogram](podogram_hypsibius.png)

### 2.4 Ciało w trakcie chodu [M]

Pomiar maski ciała klatka po klatce, 264 klatki przy 0,32 BL/s:

| Zjawisko | Wartość |
|---|---|
| Pulsowanie długości | **±4,5 %**, częstotliwość **2,75 Hz** (≈ 3× częstość kroku, czyli każde pchnięcie pary nóg 1–3 daje osobny „puls”) |
| Pulsowanie szerokości | ±3–4 % w przeciwfazie, objętość zostaje stała |
| Prędkość chwilowa | **faluje** 0,18–0,45 BL/s (p10–p90) z tą samą częstością 2,75 Hz: ruch to seria drobnych pchnięć, nie płynne sunięcie |
| Kołysanie przodu (head sway) | ±2–4 % długości ciała na boki, **1,25 Hz** (≈ częstość kroku); tył kołysze się w przeciwfazie |
| Przednie nogi | na klatkach przy głowie widać pazury nóg 1 sięgające do przodu i na boki jak czułki |

Gęste klatki z pomiaru zostały w katalogu roboczym sesji, nie w repo: `osf/dense_t01_64.png` (2 s co klatkę) i `osf/dense_t01_turn.png`.

---

## 3. Giętkość i pozy [YT][R]

Z miniatur filmu z mchu (*Ramazzottius varieornatus*, Kunieda/NPG) i z Microcosmos:

| # | Poza / zachowanie | Opis | Gdzie |
|---|---|---|---|
| A1 | Chód po łodyżce z grzbietem w łuk | ciało wygięte w górę jak bochenek, nogi pod brzuchem | mech ~0:05 |
| A2/A5 | Zgięcie w „C” na liściu | zwierzę zawija się bokiem wokół krawędzi liścia | mech ~0:50, ~1:39 |
| A4 | Wejście na krawędź liścia | przód ciała przechodzi przez krawędź, tył zostaje zaczepiony | mech ~1:24 |
| A6–A8 | **Stanie dęba i szukanie** | tylne nogi trzymają, przód (≈ ⅓–½ ciała) w górze, kiwa się powoli na boki przez 20–30 s; to typowe szukanie drogi lub pokarmu na szczycie liścia | mech ~2:30–3:00 |
| — | Wspinaczka pionowa i zwisanie | chodzi po liściach w każdej orientacji, także głową w dół | mech (cały) |
| B3 | Półksiężyc | zgięcie boczne do ~90–120° łuku | Microcosmos ~0:59 |
| B4 | Głowa zawinięta do tyłu | ciało w „U”, głowa przy tylnych nogach (przy skręcie w miejscu) | Microcosmos ~1:49 |
| B6–B7 | Wiszenie na nici | trzyma się tylnymi nogami, korpus się buja i obraca | Microcosmos ~3:13, ~6:22 |
| B8 | Skręt „C” w ruchu | | Microcosmos ~6:32 |
| — | „Nie pływa, tylko chodzi” | w wolnej wodzie przebiera nogami bez skutku i dryfuje; dla niego woda jest gęsta jak miód | Microcosmos 4:15; Nirody |
| B5 | Jaja w wylince | jaja jak duże kule w porzuconej skórce | Microcosmos ~6:00, 2:43 |
| B9 | Wydalanie | | Microcosmos ~6:47 |
| B13 | **Anoksybioza** (brak tlenu) | ciało **wydęte, wyprostowane, sztywne, nogi wyprostowane**, wygląda jak martwe; odżywa po ~10 s dmuchnięcia powietrzem | Microcosmos 8:59–9:22 |
| B10–B11 | **Anhydrobioza / tun** | owalna beczułka, nogi niewidoczne, poprzeczne prążki | Microcosmos ~8:21–8:31 |
| — | Zagrożenia | ucieczka przed wielkim pierwotniakiem, spacer po hydrze (parzydełka); „poza tunem są delikatne” | Microcosmos 10:07–11:09 |

Arkusz z tymi kadrami zawiera miniatury YouTube, więc nie trafia do repo. Leży w katalogu roboczym sesji: `vid/kluczowe_klatki.png`.

---

## 4. Wygląd: co skorygować

### 4.1 Budowa [R][YT]

- **Cztery pary nóg.** Pary 1–3 są pod brzuchem, para 4 wyrasta **z samego końca ciała** i jest skierowana **do tyłu**. Ma inną budowę i działa głównie jako kotwica [P].
- **Pazury:** po 4 na nogę, ułożone w 2 podwójne haki, jak palce misia ([R] zdjęcie 1). W 32 px to **1 jasny piksel** zakrzywiony na końcu każdej nogi.
- **Grzbiet:** 4–5 poprzecznych fałd (segmentów) [R]. Nasze fałdy `cd` działają dobrze, trzeba tylko pilnować, żeby było ich 4–5.
- **Głowa:** zaokrąglona, a z przodu i lekko od spodu **stożek gębowy** z okrągłym otworem w pierścieniu płatków ([R] zdjęcie 3). Na profilu to krótki ryjek. Rysujemy go już przy przebijaniu (`pierce`).
- **Oczy:** wiele gatunków ma **2 plamki oczne, każda to jedna komórka** [YT 4:45–5:30]. W grze to **wewnętrzna plamka oczna (1 px pod oskórkiem, prześwit zależny od światła)**, umieszczona wysoko i z przodu głowy (nie myli się z gardzielą, bo gardziel jest niżej i jaśniejsza). Nie jest malowana na stałe na głównym sprajcie: prześwit wynosi `0.58` w Koronie, `0.36` w Gęstwinie i `0.20` na Podłożu, zanika podczas `curl_in` i jest ukryta w `tun_idle` oraz `dehydrated`.
- Długi włosek na głowie (cirrus A, [R] zdjęcie 1) jest typowy dla *Echiniscus* (heterotardigrady). U *Hypsibius* go nie ma. Trzeba wybrać jeden „gatunek koncepcyjny”, zob. 4.3.

### 4.2 Kolor i przezroczystość [YT][M]

- Barwa pochodzi z **kutikuli i z zawartości jelita** [YT 5:34]. Spotykane kolory: szary, niebieskawy, żółtobrązowy, czerwonawy, brązowy.
- *H. exemplaris* (OSF): ciało **półprzezroczyste i szarawe**. **Głowa i tylne ~15–20 % ciała są jaśniejsze i prześwitujące**, a jelito w środku ciemnobrązowe lub zielone. Całe ciało wypełniają okrągłe granulki (komórki zapasowe), co daje „bąbelkową” fakturę.
- *Ramazzottius* (film z mchu) jest **pomarańczowo-rudobrązowy z pręgami pigmentu** [P]. To jest nasza obecna paleta, więc pasuje.
- **Propozycja korekty:** rozjaśnić o 1 stopień palety końcówkę głowy (2–3 px) i ostatnie 3–4 px tyłu. Na środku zostaje ciemniejsze jelito. Można dodać 2–4 pojedyncze jasne piksele granulek.

### 4.3 Gatunek koncepcyjny [Z]

Rekomendacja: **rudy niesporczak mchowy w typie *Ramazzottius*/*Macrobiotus***.
- Wygląd: pomarańczowo-brązowy, pręgowany, krępy, z pazurami-hakami i wewnętrzną plamką oczną (1 px pod oskórkiem, prześwit zależny od światła).
- Uwaga: u *Ramazzottius oberhaeuseri* plamek ocznych nie widać. Oko w grze to stylizacja, zob. `_archiwum/plany/TARDIGRADE_UPDATE.md` §2.
- Ruch: chód i zachowanie wg danych *Hypsibius*, bo to ten sam typ lokomocji.
- *Ramazzottius* chodzi wolniej, rzadziej i częściej skręca [P], co pasuje do spokojnego, eksploracyjnego tempa gry.

---

## 5. Jedzenie [YT][P]

- Dwa **sztylety (stylety)** wysuwają się z ust, przebijają ścianę komórki glonu albo mchu, a **gardziel ssie** zawartość przez rurkę gębową. Sztylet działa najpierw jak igła, potem jak słomka. Pompowanie gardzieli widać pod małym powiększeniem.
- Glony są wybierane po kształcie i rozmiarze; preferowane są > 10 µm, czyli ≥ 1 px.
- Sztylety są tracone przy linieniu i odrastają.
- Częstotliwości pompowania nie znaleziono. **[Z]: 3–4 pulsy na sekundę**, każdy puls to 1 px przesunięcia gardzieli i lekkie „pociemnienie” jelita.

---

## 6. Kryptobioza [P][YT]

| Stan | Wygląd | Czas |
|---|---|---|
| **Tun (anhydrobioza)** | nogi i skórka między segmentami **wciągają się do środka**, ciało kurczy się wzdłuż do ~62 % długości, wychodzi gładka beczułka z prążkami; to aktywny ruch mięśni, nie zwykłe wysychanie | wejście: minuty do godzin (brak spójnej liczby); powrót: zwykle sprawdzany po 2–48 h, im dłużej w tunie, tym wolniej |
| **Anoksybioza** | **odwrotność tunu**: wydęty, wyprostowany, sztywny, nogi na zewnątrz; „wygląda na martwego” | wybudzenie szybkie, gdy wróci tlen |
| Powrót | pierwsze **nieskoordynowane drgnięcia nóg**, potem skoordynowany chód; przy ocenie przeżycia patrzy się, kiedy zwierzę zaczyna znowu iść | |

---

## 7. Przełożenie na grę

### 7.1 Tempo: decyzja do podjęcia

Prawdziwy marsz to **0,25 BL/s ≈ 7 px/s**, a szybki do **0,45 BL/s ≈ 12 px/s**. Obecnie `crawl_speed = 30 px/s` ≈ 1,07 BL/s, czyli ok. 4× szybciej niż natura.

Długość kroku to 0,17 BL ≈ **5 px**, więc żeby stopy nie ślizgały się po podłożu, okres kroku musi wynosić `T = 5 px / v`:

| `crawl_speed` | okres kroku | wrażenie |
|---|---|---|
| 7 px/s | 0,7 s | realistyczny spacer, ale wolny jak na grę |
| 14 px/s | 0,36 s | żwawy, ok. 2× natura |
| 30 px/s | 0,17 s (6 Hz) | nogi muszą „furkotać” albo stopy się ślizgają |

**Propozycja [Z]:** `crawl_speed` **14–16 px/s**. Długość kroku przesadzona do 6 px, co daje okres ~0,4 s i podpór ~0,25 s. Swing nóg 1–3 trwa stale ~0,12 s, a nóg 4 ~0,17 s, czyli w przybliżeniu realne proporcje przeskalowane ×0,47 w czasie. To przyspieszenie natury ok. 2×, dalej czytelne.

### 7.2 Nogi: z atlasu na model fazowy [Z]

Obecny atlas ma 2 grupy nóg w przeciwfazie, co przypomina kłus. Realny chód to fala o przesunięciu 1/3 okresu. Dwie drogi:

1. **Proceduralne nogi (rekomendowane).**
   - Sprite korpusu bez nóg plus 4 nogi bliższej strony i 4 nogi dalszej strony (ciemniejsze, przesunięte o 1 px w górę). Każda noga to 2–3 px plus 1 px pazura.
   - Faza każdej nogi liczona z modelu:

     | Noga | Przesunięcie fazy |
     |---|---|
     | L3 | 0 |
     | L2 | +1/3 |
     | L1 | +2/3 (+ 0,03 opóźnienia) |
     | L4 | ~+1/3 (razem z L2), z blokadą: L3 nie odrywa się, gdy L4 jest w powietrzu |
     | R1–R4 | odpowiednia lewa noga + 1/2 |

   - Swing ma stałą długość w sekundach, a podpór wynika z prędkości: `stance = stride / v`. Stopa w podporze jest **przypięta do podłoża w pikselach świata**, więc nie ślizga się na stokach.
   - Daje też za darmo: stanie dęba (przednie nogi w powietrzu), chwyt tylnymi nogami, przebieranie nogami w wodzie, nieskoordynowane drgnięcia po tunie i zwisanie z liścia.
2. **Atlas 8–12 klatek.** Te same reguły zapisane w klatkach, z czasem trwania klatek zależnym od prędkości (podpór się wydłuża, swing nie). Prostsze, ale sztywne.

### 7.3 Miękkość ciała: korekty dawnego `TardigradeSprite.gd`

*Wdrożone w Niesporczaku 2.0 (C-14), tabela opisuje stan sprzed zmiany.*

| Obecnie | Dane | Korekta |
|---|---|---|
| squash ±5 % (`squash_limit` 0,05) | długość ±4,5 % | ✔ zostawić |
| impulsy na klatkach crawl 0 i 3 (2 na cykl) | **3 pulsy na cykl** (2,75 Hz przy ~1 Hz kroku) | impuls na każdy start podporu L1, L2, L3 |
| prędkość płynna | prędkość faluje ±40 % w rytmie pulsów | modulować prędkość albo offset sprite'a o ±0,5 px w rytmie pulsów |
| brak kołysania przodu | kołysanie głowy ±2–4 % BL w rytmie kroku, tył w przeciwfazie | na profilu: lekkie kiwanie głową ±1 px w pionie |
| zawsze prosto | dryf 12,6 °/s, zatrzymania co ~11 s | idle: krótkie „zatrzymanie i rozejrzenie”, przy dłuższym bezruchu stanie dęba |
| obrót = flip sprite'a | zatrzymanie, ściśnięcie tyłu, przekręcenie | przed flipem 2–3 klatki: tył się kurczy, przód podnosi się i przechodzi na drugą stronę (zgięcie C) |

### 7.4 Nowe animacje i stany (priorytet)

1. **`rear_up` / szukanie:** tylne pary trzymają, przód uniesiony o 25–45°, powolne kiwanie (~0,3–0,5 Hz) [YT A6–A8]. Uruchamiane przy krawędzi platformy albo po ~3 s bezruchu. Daje świetną czytelność „zwierzątka”.
2. **Skręt przez zgięcie** zamiast natychmiastowego flipu [P][YT].
3. **Przejście przez krawędź liścia:** przód się przegina, tył trzyma [YT A4].
4. **Zwisanie / chód po spodzie** z ciałem wiszącym na pazurach [YT].
5. **Woda (`swim`):** zamiast pływania przebieranie nogami w rytmie chodu, ale bez kontaktu, z powolnym dryfem i obracaniem ciała. Szybkości z `swim_*` dalej jako ruch „czołgania w gęstej wodzie”.
6. **`feed`:** przyłożenie ryjka, wysunięcie styletów (1 px jasny), pulsowanie gardzieli 3–4 Hz, jelito stopniowo zielenieje.
7. **Anoksybioza** jako osobny stan negatywny (np. zatęchła woda): sztywny, wydęty, nogi na zewnątrz. Wizualnie odwrotność tunu.
8. **Wybudzenie z tunu:** 1–2 s nieskoordynowanych drgnięć nóg, dopiero potem fala chodu.
9. (Koncept) **Linienie z jajami w wylince** jako znacznik postępu albo zapisu gry; wylinka z jajami zostaje w świecie.

### 7.5 Koncept świata: elementy warte dodania [P][YT]

- Mieszkańcy mchu: **nicienie** (najliczniejsze, główny „ruchomy teren” i ofiara drapieżnych niesporczaków), **wrotki bdelloidalne** (ruch jak gąsienica-miernik), roztocza, skoczogonki, pierwotniaki ameboidalne (zagrożenie jak w Microcosmos 10:07).
- **Drapieżny niesporczak *Milnesium*** jako większy wróg: poluje na nicienie i wrotki.
- Woda to **cienka błonka na mchu**, a nie jezioro. Wysycha w ciągu dnia, co uzasadnia cykl suszy i tunu. Gęstość mchu i zawartość wody zwiększają liczebność życia, więc gęstsze strefy powinny być bogatsze w zasoby.

---

## 8. Źródła

Dane i nagrania:
- Anderson EM i in. 2024, *Comparative analysis of tardigrade locomotion across life stage, species, and disulfiram treatment*, PLOS ONE, CC-BY, doi 10.1371/journal.pone.0310738.
  - Artykuł: https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0310738
  - Dane i kod: https://github.com/enwudz/gait
  - Surowe filmy: https://osf.io/xbka2/
- Nirody JA i in. 2021, *Tardigrades exhibit robust interlimb coordination across walking speeds and terrains*, PNAS 118(35) e2107289118.
- Journey to the Microcosmos, *Tardigrades: Chubby, Misunderstood, & Not Immortal* (narracja i rozdziały): https://www.youtube.com/watch?v=kux1j1ccsgg
- *Real Video of a Tardigrade / Water Bear* (Kunieda / NPG Press, chód po mchu): https://www.youtube.com/watch?v=s07dQFkdrS8
- oneminmicro, *Tardigrade at 0x–400x* (10 s, skala): https://www.youtube.com/watch?v=Hv7XFq2zcRo

Tun i budowa:
- Halberg i in. 2013, *Desiccation tolerance in Richtersius coronifer relies on muscle mediated structural reorganization*, PLOS ONE (PMC3877342).
- Guidetti i in. 2012, aparat gębowo-gardzielowy, *Zoomorphology* doi 10.1007/s00435-012-0149-0.
- Mikro-CT *H. exemplaris*, *Zoological Letters* doi 10.1186/s40851-019-0130-6.
- Mikrofauna mchu: Labrador *Dicranum* (MUN, Boeckner); *Diversity* 12(3):110.
