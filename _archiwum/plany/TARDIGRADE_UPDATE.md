# Niesporczak 2.0: koncept zmiany ruchu i wyglądu

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

**Status: wdrożone (C-14), poprzedni, ręcznie rysowany niesporczak na nowym szkielecie.** Wariant A był za płaski i odpadł. Czeka na ocenę gracza. Dane chodu i pozy: [`../../docs/research/NIESPORCZAK_REFERENCJE.md`](../../docs/research/NIESPORCZAK_REFERENCJE.md).

![W grze](../obrazki/niesporczak_w_grze.gif)

## 0. Co powstało

| Cecha | Przed | Po |
|---|---|---|
| Poślizg stojącej stopy: ziemia / ściana | 41% / 61% | **0% / 0%** (test: < 0,02 px na takt) |
| Ciało na pionowej ścianie | najwyżej 40° | równolegle, błąd < 10° |
| Sufit, krawędź, kąt | nie było | jest |
| Widoczne nogi | 8 | 8, dalsze w przerwach między bliższymi |

![Stary i nowy](../obrazki/niesporczak_stary_nowy.png)

*Po lewej stary, po prawej nowy.*

**Wygląd:** oryginalne piksele poprzedniego niesporczaka, pocięte na tułów i nogi. Poprawki pod realizm:
- 4 pełne pary nóg w równych odstępach, dalsze w cieniu,
- pierwsza bliższa noga jest bursztynowa i wychodzi spod brody,
- ciemne oko w miejscu dawnej plamki,
- brzuch prześwituje spod fałd.

**Głowy i pyska nie wydłużać:** wychodzi wtedy szczur.

**Zmiana rysunku:** literki w `tools/generators/build_tardigrade_skin.py`, uruchomić skrypt, potem `BakeTardigradeSheet.tscn`.

Kod: `src/player/SurfacePath.gd`, `TardigradeSprite.gd`, `TardigradeBody.gd`, `assets/shaders/tardigrade_body.gdshader`. Test: `VerifyTardigrade`. Podgląd: `tools/dev/TardigradePoses.tscn`, `tools/dev/TardigradeShots.tscn`.

**Młode w norce:** osobny rysunek 18×12 (`tools/generators/build_tardigrade_baby.py`), bledsze od dorosłego, w brzuchu widać glony. Chodzą po podłożu, nie wchodzą na dach, zawracają przed ścianą i dziurą. Widać najwyżej 7. Kod: `src/world/BurrowColony.gd`.

![Młode](../obrazki/niesporczak_mlode.png)

**Plamy na grzbiecie:** gracz wybrał wersję bez plam. Porównanie: [`../obrazki/niesporczak_plamy.png`](../obrazki/niesporczak_plamy.png).

**Poprawki ruchu (po pierwszym nagraniu):**

| Było | Jest |
|---|---|
| Sięganie do ściany: ciało leci w górę, nogi machają w powietrzu | tylne nogi stoją na ziemi, ciało się wyciąga, przednie łapią chwyt |
| Skakanie lewo-prawo między dwiema ścianami | cel wybrany raz; z klawiszem w bok tylko ta strona; po porażce 0,7 s przerwy |
| Na stromej ścianie cofało gracza o 40 px w dół (fałszywe „zasypanie”) | przy chwycie liczy się tylko środek ciała |
| Na pochyłej ścianie „w górę + w bok” puszczało i łapało na przemian | z klawiszem w górę nigdy nie puszcza |
| Ciało łamało się w dolinach i rogach | oś ciała ma granicę zgięcia (`_smooth_axis`, `_limit_bend`) |
| Zwrot i zmiana podłoża w jednej klatce | ciało kurczy się przy zwrocie, a na rogu obraca się stopniowo |
| Równe sunięcie po ścianie | równe tempo zostaje, brzuch bliżej ściany (falowanie prędkości wyglądało jak drżenie) |

**Chód wrócił do rysowanego pierwowzoru** (gracz: nowy był chaotyczny). Z niego są: kolejność nóg (trzecia para, druga, pierwsza), sztywne nogi przesuwane razem ze stopą, uniesienie o 1 px, spokojny tułów. Dalsza noga idzie razem z bliższą. Z nowego szkieletu zostaje trzymanie się każdego podłoża. Drobnych nierówności tułów nie powtarza (`CALM_BEND`, `CALM_TURN`).

**Bez drżenia** (gracz: „nerwowo, drży wszystko, nogi niezależne od ciała”):
- kamera przeskakuje o piksel w tej samej klatce co postać; wcześniej postać drgała na ekranie ponad 20 razy na sekundę,
- prędkość chodu jest równa, tułów osiada o 1 px raz na cykl, a nie trzy razy,
- obrys zmienia się dopiero, gdy podłoże odejdzie o `SETTLE` px,
- biodro siedzi w ciele (`SLIDE` 1 px).

**Nogi się nie ciągną** (gracz: „jakby nogi się ciągnęły”):
- stojąca stopa znów nie rusza się z miejsca; próba z lekkim poślizgiem (`CREEP`) wyglądała jak suwanie i wypadła,
- proporcje ze starego rysowanego chodu: 6 px podparcia, cykl ok. 0,48 s (`CYCLE` 10,6, `DUTY` 0,57),
- noga najpierw się unosi (2 px, `LIFT`), potem idzie do przodu, na końcu staje,
- ostatnia para stawia stopy bliżej tułowia (`HIND_TUCK`), więc nie zostaje z tyłu.
- noga, która została za daleko (`SLIP_LIMIT`) albo przestała sięgać do ziemi, robi krok; nad dołkiem staje obok (`_reachable`), a para rusza razem.

Liczby: `Tuning.feel` (`reach_*`) i stałe na górze `TardigradeSprite.gd`. Nagranie i pomiary: `tools/dev/RecordTardigrade.tscn`.

Zostało na później: wolniejszy krok na błocie, pancerny i drapieżny niesporczak, stan bez tlenu.

---

*Dalej jest koncept sprzed wdrożenia.*

## Tułów pracuje z nogami

- **Noga w kroku jest niesiona przez ciało.** Wcześniej ciało odjeżdżało jej jeszcze na początku kroku, więc zostawała za zadem.
- **Ostatnia para pracuje za zadem**, jak na dawnych klatkach: stopa zostaje za biodrem, krok jest krótki i niski (`HIND_TUCK` 1,7, `HIND_LIFT` 1,2, stoi 44% cyklu). Przy `HIND_TUCK` 4 noga zawijała się pod brzuch (42% klatek chodu na płaskim ze stopą przed biodrem, teraz 0%). Na zgięciu podłoża stopa staje najdalej 2,2 px przed biodrem (`HIND_AHEAD`).
- **Skóra stoi.** Próba przesuwania fałd za nogą (`push`) dawała migotanie całego tułowia, więc została usunięta.
- **Tułów kołysze się powoli.** Raz na dwa cykle kroków osiada o 1 px zad, potem cały przód z głową (`sway`, `FLOW_LOW`). Cięcie leży za biodrem (`SWAY_CUT`), więc grzbiet nie ma ząbka, a głowa nigdy nie jest przecięta.
- **Krok jest dłuższy i wolniejszy** (`CYCLE` 12 px zamiast 10,6), a po zmianie obrysu tułów stoi co najmniej 0,14 s (`SHAPE_HOLD`).
- **Celownik pędzla** znika 1,5 s po ostatnim celowaniu, a pierścień odmowy nie rysuje się na niesporczaku.
- **Pomiar na płaskim:** w tułowiu zmienia się 78 pikseli/s zamiast 529 (celownik wliczony w starą liczbę).
- **Pazurki się nie pochylają**, pochyla się tylko noga nad nimi.
- **Przy sięganiu** tylna noga puszcza podłoże, zanim się rozciągnie (`HOLD_LEN`).
- **Głowa jak w pierwowzorze**, piksel w piksel, z okiem. W chodzie tułów stał w ułamku piksela, więc pysk się zniekształcał, a oko znikało. Teraz środek osi leży na pełnym pikselu (`_settle`).
- **Nogi wyraźniejsze:** brzuch o 1 px wyżej, każda bliższa noga ma własny kontur także na tułowiu, stopa unosi się niżej (`LIFT` 1,7) i dłużej stoi (`DUTY` 61%).
- **Rytm chodu jest celowy:** fala od tyłu do przodu, para po parze, tak chodzi prawdziwy niesporczak i tak było w pierwowzorze.

## Szczeliny i pętle

Pomiar: 384 próby po 6 s ze stałym klawiszem w 4 światach. Wcześniej 35 pętli, teraz 1 (sama się kończy).

- **Wąska szczelina** była brana za zasypanie i gracz był wyrzucany w górę w kółko. Teraz zasypanie wymaga materiału w środku ciała (`is_buried`).
- **Na dnie szczeliny albo zaklinowany** niesporczak łapie ścianę po stronie, w którą idzie, i wychodzi (`detect_crevice`, `crevice_width`, `wedge_time`). Z klawiszem w dół nie łapie.
- **Na krawędzi** trzyma chwyt, aż ma pod sobą grunt (`_ground_below`).
- **Pod nawisem** ten sam klawisz nie zawraca kierunku wspinania (`_cling_want`).
- **Ślepy kąt:** po sekundzie bez postępu stoi spokojnie, aż gracz zmieni kierunek (`cling_rest_time`, `cling_rest_dist`).

## 1. Wniosek

Kolor, tempo i pomysł na postać są dobre. Wymiany wymaga **budowa ciała** (dziś bliżej jej do pancernika niż do niesporczaka) i **sposób animacji nóg** (stopy się ślizgają, a na ścianie wiszą w powietrzu).

![Ruch: teraz i propozycja](../obrazki/niesporczak_ruch.gif)

*Lewa strona: obecne klatki z atlasu, tempo i kąt według pomiaru z gry, scena odtworzona. Kreski na podłożu są co 8 px, więc widać po nich poślizg stóp.*

## 2. Co jest dziś, a co w naturze

Pomiar w grze: seed 123, 14 miejsc po 8 s, prosty bot.

| Cecha | Dziś w grze | Natura | Ocena |
|---|---|---|---|
| Poślizg na ziemi | ciało 19,9 px/s, stopy 11,7 px/s: **41% za wolno** | stopa trzyma podłoże pazurami | do poprawy |
| Poślizg na ścianie | ciało 19,1 px/s, stopy 7,4 px/s: **61% za wolno** | jw. | **błąd**: tempo nóg liczy się tylko z ruchu w poziomie |
| Kąt ciała na pionie | najwyżej **40°**, ściany dotyka pysk | ciało równolegle do podłoża, chodzi też do góry nogami | do wymiany |
| Długość widocznej nogi | ok. 20% ciała | ok. **8%**, krótkie stożki [1] | do wymiany |
| Wysokość tułowia / długość | ok. 0,4 | ok. **0,34** [1] | spłaszczyć |
| Głowa | opuszczona, schowana w garbie | tępy stożek skierowany do przodu [1] | do wymiany |
| Segmenty | cienkie kreski na gładkiej bryle | wałeczki widoczne w obrysie, jasne fałdy [1] | do wymiany |
| Wzór | jednolity bursztyn | czerwonobrązowe plamy w rzędach, „tygrys” [1][2] | dodać |
| Kolejność nóg | fala od tyłu, co 1/3 cyklu | ta sama [3][4] | zostaje |
| Tylna para nóg | skierowana w tył | w tył, głównie kotwica [3] | zostaje, wzmocnić |
| Prędkość | 22 px/s, ok. 0,8 długości ciała/s | średnio 0,24–0,48 [3][4] | zostaje, prawdziwe tempo byłoby nudne |
| Miękkie podłoże | tak samo jak twarde | ok. **2× wolniej**, czasem „galop” parami [3] | pomysł na grę |

Przyczyna poślizgu na ziemi: klatki narysowano pod 16 px/s, a prędkość podniesiono później do 22 px/s.

**Oko.** *Ramazzottius oberhaeuseri*, wzór naszego koloru, nie ma widocznych oczu [1][2]. Mają je inne gatunki, np. *Hypsibius*, od którego bierzemy chód. Zostawiamy 1 piksel, bo pokazuje kierunek i dodaje charakteru. To świadoma stylizacja.

## 3. Nowy wygląd

![Warianty](../obrazki/niesporczak_warianty.png)

- **A. Miś mchowy (polecany).** Te same kolory co dziś, więc postać dalej odcina się od chłodnego tła. Pięć wałeczków, krótkie nóżki z dwoma pazurkami, tygrysie plamy, mały okrągły pysk. Jelito widać przez skórę i nadal pokazuje, co zjadł.
- **B. Szkiełko.** Przezroczyste ciało ma większość gatunków, ale szarość zlewa się z jasnymi krawędziami mchu i odbiera grze jej kolor. Dobre dla **młodych** (są bledsze [2]) i dla choroby.
- **Pancerny i drapieżny** korzystają z tego samego szkieletu. To tani sposób na sąsiadów i wroga.

## 4. Nowy ruch

![Pozy](../obrazki/niesporczak_pozy.png)

1. **Stopa stoi, ciało płynie.** Każda noga chwyta punkt podłoża i trzyma go, aż ciało przejdzie dalej. Wtedy robi krok.
2. **Ciało układa się na podłożu.** Na ścianie idzie pionowo, na krawędzi się przegina, pod gałązką wisi na pazurach.
3. **Trzy pchnięcia na krok.** Ciało lekko się kurczy i wydłuża, jak dziś, ale widać to na wałeczkach.
4. **Zwrot przez zgięcie** zamiast odbicia obrazka.
5. **Beczułka z tych samych części.** Wałeczki zsuwają się, a nogi chowają. Tak wygląda to naprawdę: ciało skraca się do ok. 62%.
6. **Pobudka:** najpierw nieskładne drgania nóg, potem chód.
7. **Bez tlenu** (na później): odwrotność beczułki, czyli ciało spuchnięte i sztywne. Osobny znak zagrożenia, inny niż susza.

Chodzenie po suficie zmienia rozgrywkę, bo daje nowe drogi. Najpierw sprawdzamy sam wygląd na ścianach, a sufit dopiero po teście.

## 5. Jak to zbudować

**5 wałeczków i 8 nóg jako małe rysunki, składane co klatkę w pełnych pikselach.** Pozycje wynikają wprost z podłoża.

Wcześniejszy proceduralny model był wiotki i robakowaty, dlatego przeszliśmy na klatki (`ART_BIBLE.md` §1). Ten wariant omija tamte problemy:
- nie ma sprężyn ani łańcucha, więc ciało nie faluje samo z siebie,
- długość ciała jest stała,
- każdy wałeczek to narysowany kształt z tej samej 6-kolorowej palety,
- nic nie jest obracane przez kartę graficzną: części mają gotowe obroty.

Trzeba przepiąć: film wody na ciele, minerały na grzbiecie, kulki w brzuchu, oko, cień i podgląd animacji w panelu testowym. Kolizja (16×11 px) zostaje, więc tunele i skoki się nie zmieniają. Rysunek jest dłuższy niż dziś (34 zamiast 28 px razem z tylną nogą) i niższy o 2 px. Trzeba sprawdzić, czy nie wchodzi w ściany ciasnych miejsc.

## 6. Kolejność

| Krok | Zakres | Gotowe, gdy | Ryzyko |
|---|---|---|---|
| **1. Lekki** | tempo nóg z prawdziwej drogi (także w pionie), kroki dopasowane do 22 px/s | poślizg na ziemi i ścianie ≤ 10% | małe, stary wygląd zostaje |
| **2. Duży** | nowe ciało i nogi: chód, ściana, krawędź, zwrot, beczułka, jedzenie, woda | ciało równolegle do ściany (±10°), stopy stoją, woda i minerały pasują do ciała, wszystkie testy przechodzą | średnie: dużo rzeczy zależy od starego obrazka |
| **3. Dodatki** | sufit, wolniejszy krok na błocie, młode, pancerny, drapieżny, stan bez tlenu | osobny test frajdy dla każdego | zależy od projektu gry |

Polecam **krok 1 od razu, potem krok 2 w wariancie A**. Do końca kroku 2 stara postać powinna dać się włączyć w panelu testowym, żeby porównać je w ruchu.

## 7. Do decyzji

1. Wariant A, B czy obecny wygląd z poprawionymi nogami?
2. Czy gracz ma chodzić po suficie?
3. Czy zostaje oko?

## Źródła

1. M. Mach, Bärtierchen-Journal, *Ramazzottius* (zdjęcie żywego osobnika z profilu): https://www.baertierchen.de/wb_okt04.html. Proporcje zmierzone przez nas na tym zdjęciu, więc przybliżone. Zdjęcia są chronione, nie kopiujemy ich do repo.
2. M. Mach, R. Schuster, *Ramazzottius oberhaeuseri*: https://baertierchen.de/wb_nov24.html
3. Nirody i in. 2021, PNAS: https://pmc.ncbi.nlm.nih.gov/articles/PMC8536314/
4. Anderson i in. 2024, PLOS ONE: https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0310738
5. Film chodu z góry (B. Goldstein): https://en.wikipedia.org/wiki/Tardigrade
