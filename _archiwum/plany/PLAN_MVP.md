# Plan dokończenia MVP: feeling i ekonomia

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

Stan na 2026-12-24, gałąź po commicie `3e7c9d7`. Plan jest **wdrożony** (sekcje 3–7). Liczby są wyliczone z kodu i z generatora świata, ale nie z rozgrywki. Zweryfikuje je dopiero
symulator (etap 0) i Twój test.

Spis: [1. Przemyślenia i research](#1-przemyślenia-i-research) · [2. Dlaczego jest za łatwo](#2-dlaczego-jest-za-łatwo) ·
[3. Nowa ekonomia](#3-nowa-ekonomia) · [4. Feeling](#4-feeling) · [5. Mechaniki, które dodają frajdy](#5-mechaniki-które-dodają-frajdy) ·
[6. Sytuacje krańcowe](#6-sytuacje-krańcowe) · [7. Etapy](#7-etapy-wdrożenia) · [8. Test i miary](#8-test-i-miary) ·
[9. Decyzje dla Ciebie](#9-decyzje-dla-ciebie)

---

## 1. Przemyślenia i research

### Co mówią źródła i co z tego bierzemy

| Źródło | Teza | Wniosek dla Rozporczaka |
|---|---|---|
| [Pichlmair i Johansen, „Designing Game Feel: A Survey”](https://arxiv.org/abs/2011.09201) | Feel to trzy prace: strojenie (fizyka), juice (wzmacnianie) i usprawnianie (pomoc w intencji). Nadmiar juice zasłania to, co ma znaczenie w regułach. | Najpierw ruch i sterowanie, potem efekty. Efekt ma swoją „wagę”: duże drgania tylko dla dużych rzeczy. |
| [Unity, o ekonomii gry](https://unity.com/how-to/design-balanced-in-game-economy-guide-part-3) | Gdy źródła wyraźnie przewyższają ujścia, gra traci wyzwanie; odwrotnie, męczy. | Każde źródło jedzenia dostaje limit i ujście. |
| [Pętle dodatnie i ujemne](https://bugnet.io/blog/positive-and-negative-feedback-loops-in-game-design), [Cornell CS3152](https://cs.cornell.edu/courses/cs3152/2013sp/lectures/07-Balance.pdf) | Mocna pętla dodatnia robi kulę śnieżną. Hamuje ją pętla ujemna albo rosnący koszt. | U nas kulą śnieżną są: farma → linienie → większy brzuch → większa farma oraz młode, które zbierają z niczego. |
| [SDT w grach (PENS)](https://selfdeterminationtheory.org/player-experience-of-needs-satisfaction-pens/) | Motywują: poczucie kompetencji, autonomii i więzi. | Kompetencja: hydraulika działa, bo ją zbudowałem. Autonomia: wybór cechy, miejsca farmy. Więź: domownicy. |
| [Project Horseshoe, o przytulności](https://pixelpoppers.com/link/d64e95/group-report-coziness-in-games-an-exploration-of-safety-softness-and-satisfied-needs) | Przytulność to bezpieczeństwo, obfitość, miękkość. Zagrożenie ją wzmacnia, gdy jest **na zewnątrz** bezpiecznego miejsca. | Trudność ma leżeć w terenie i w przygotowaniu, nie w domu. Norka zawsze bezpieczna. |
| [Recenzje Timberborn](https://www.nme.com/features/timberborn-part-pleasant-ant-farm-part-desperate-survival-3056240), [wiki o suszy](https://timberborn.wiki.gg/wiki/Drought) | Cykl suszy daje rytm: przygotuj, przetrwaj, odbuduj z ulgą. Gdy zapasy rosną bez limitu, susza przestaje straszyć. | Wielka Susza ma testować **budowlę z wodą**, nie stos w spiżarni. |

Luki: nie znalazłem badań o nadmiarze efektów ani o „tarciu” w grach przytulnych. To, co niżej o tych sprawach,
to mój osąd do sprawdzenia w teście.

### Zasady, na których stoi plan

1. **Trudność z terenu i decyzji, nie z czekania i mielenia.** Trzygodzinna gra przez dłuższe liczniki byłaby nudna.
2. **Postęp to czyny, nie przeżyte doby.** Doby da się przespać, czynu nie.
3. **Woda jest jedynym limitem farmy** (W1 z `LOOPS.md`; dziś jest złamana).
4. **Kara miękka** (W11): tracisz brzuch, plon, czas. Nigdy stadium, nagród ani budowli.
5. **Koniec dnia ma być przyjemny, nie przeskakiwany.** Sen to nagroda po wyprawie, nie przycisk „daj jedzenie”.

---

## 2. Dlaczego jest za łatwo

Sprawdzone w kodzie:

| # | Przyczyna | Gdzie | Skutek |
|---|---|---|---|
| D1 | **Sen nic nie kosztuje i działa o każdej porze.** Przeskok dolicza dobę w 3,5 s | `TunState`, `WeatherManager._finish_timelapse` | Bramki „przeżyj N dób” z linień da się przespać w kilka minut. To obchodzi całe tempo 2–3 h |
| D2 | Sen w porze wilgotnej liczy deszcz **bez** Wielkiej Suszy | tamże | Kto śpi od razu po przebudzeniu, może nigdy jej nie zobaczyć |
| D3 | Menisk norki nawilża kępki w promieniu 44 px za darmo | `AlgaePatch.is_moist` | Farma przy domu działa bez żadnej hydrauliki |
| D4 | Posadzona, wilgotna kępka **co dobę wraca do pełna** (4–6 kęsów), limit 24 kępek | `AlgaePatch._on_new_day` | Do ok. 140 kęsów na dobę. Cała gra potrzebuje ok. 110 |
| D5 | Spiżarnia bez limitu (`pantry_cap_t` nieużywane) | `GameState.deposit_belly` | Zapas na wszystko, susza niegroźna |
| D6 | Noc nie kosztuje jedzenia (`night_cost_*` nieużywane) | brak w kodzie | Jedyne stałe ujście to 1 kęs na domownika |
| D7 | Kopanie nie kosztuje: szuka autoload `Economy`, którego nie ma | `Brush.gd:367` | Teren można mielić bez końca (W3 martwe) |
| D8 | Młode zbierają z powietrza, bez limitu liczby | `GameState.on_rain` | Darmowy dochód rosnący z kolonią |
| D9 | Wielka Susza kosztuje 1 kęs na osobnika | `resolve_great_drought` | Kilka kęsów przy setkach w spiżarni |

Zasoby świata (zmierzone na 3 seedach, cała kępka): ok. **75 kęsów glonów** w dzikich kępkach, **21 pyłku**,
**21 okrzemek**, **7–11 zarodników** (plus 3–5 cyst po 2 zarodniki). Dzikie odrasta co 3 doby. W 200 px od startu
leży już 3–10 kęsów glonów.

Wniosek: dzikie zasoby są rozsądne. Grę psują **sen, darmowa farma i brak limitów**.

---

## 3. Nowa ekonomia

Wszystkie liczby do `data/tuning`, jednostka to kęs.

### 3.1 Sen i noc

- Spać można **dopiero od Wysychania** (ostatnie 90 s doby) i tylko w norce albo w zajętej niszy. Zwinięcie w polu
  nadal chroni przed wyschnięciem, ale nie przewija czasu.
- Noc zjada ze spiżarni **2 kęsy** (Ty) i **1 na domownika**. Pusta spiżarnia: budzisz się z 60% wilgoci,
  domownicy zasypiają. Nic nie ginie.
- Przespana Wielka Susza rozlicza się tak samo jak przeżyta (koniec D2).

### 3.2 Farma

| Parametr | Jest | Ma być |
|---|---|---|
| Przyrost posadzonej, wilgotnej kępki | do pełna | **+1 kęs na dobę** |
| Pojemność | 4–6 | 3, po 3 wilgotnych dobach z rzędu 4 |
| Promień menisku norki | 44 px (kilka kępek) | 18 px (jedna kępka startowa) |
| Limit kępek | 24 | 6, +2 za każdą obudzoną beczułkę (maks. 12) |

Sześć kępek to 6 kęsów na dobę i wymaga 6 mokrych miejsc, czyli kanału albo misy.

### 3.3 Spiżarnia

Limit **40**, +15 za każdą obudzoną beczułkę (maks. 85). Nadmiar zostaje w brzuchu z dymkiem „spiżarnia pełna”.
Spiżarnię widać jako rosnący stos w norce, więc limit jest czytelny bez liczb.

### 3.4 Linienia: czyn i jedzenie

Bramki dób znikają. Każde stadium wymaga **czynu** (nie da się przespać) i jedzenia. Do tego koszt cechy jak dziś.

| Stadium | Czyn | Jedzenie | Jaja | Cel czasowy |
|---|---|---|---|---|
| II | posadzona kępka sama odrosła | 10 glonów | 0 | 10 min |
| III | obudzona Kropla (beczułka 1) | 14 glonów, 8 pyłku | 0 | 25 min |
| IV | przeżyta 1. Wielka Susza | 10 okrzemek, 8 glonów | 0 | 45 min |
| V (dojrzałość) | obudzona Mszarka, rozbita cysta | 6 zarodników, 10 pyłku, 10 glonów | 1 | 70 min |
| VI | przeżyta 2. Susza, obudzony Świetlik | 8 zarodników, 12 okrzemek, 14 glonów | 2 | 110 min |
| VII | odetkane Źródło, przeżyta 3. Susza | 10 zarodników, 14 okrzemek, 14 pyłku, 20 glonów | 3 | 150 min |

Jaja: +1, gdy po linieniu zostaje w spiżarni co najmniej 8; −1, gdy od ostatniego linienia było odwodnienie
(jak dziś). Pierwsze młode po ok. 70 minutach, wcześniej się nie da.

### 3.5 Młode i domownicy

- Młode dorasta 3 doby.
- Zbiera **z Twoich kępek**, nie z powietrza: 1 kęs co 2 doby, najwyżej 4 zbieraczy. Bez farmy nie przynosi nic.
- Domownik, który śpi z głodu, traci tylko bonus.

### 3.6 Wielka Susza

- Doby 8, 18, 30 (jak dziś licznik deszczów).
- Trwa **3 doby bez deszczu**, z wyraźnym przystankiem co noc, parowanie ×2, ×2,5, ×3 w kolejnych sezonach.
- Koszt: gracz 6, domownik 4, młode 2 kęsy.
- Kępki przeżywają tylko przy wodzie. Liczą się więc misy, tamy, cień i Źródło.
- Po niej ulewa i ekran wyniku (co przetrwało i **dlaczego**, z jedną wskazówką).

### 3.7 Kopanie

Zamiast kosztu w jedzeniu (nieprzytulne i dziś martwe): **kopanie wysusza 1,6× szybciej**, a filc 2×.
Wiąże to kopanie z wodą: długi tunel wymaga kałuży po drodze.

### 3.8 Bilans

| | Na dobę |
|---|---|
| Dochód: farma 6–10 kępek | 6–10 |
| Dochód: wyprawa (brzuch 3–7, 2–3 kursy, część czasu na budowę) | 6–12 |
| Utrzymanie (noc: 2 + domownicy) | 2–5 |
| **Zostaje na postęp** | **ok. 10–15** |

Potrzeba w całej grze: stadia 168 + cechy ok. 25 + Mszarka 20 + noce ok. 90 + trzy susze ok. 60 ≈ **365 kęsów**.
Przy 10–15 nadwyżki to 25–36 dób po 5 minut, czyli **2–3 godziny**. Margines błędu gracza jest mały, ale dodatni.
Pyłek i okrzemki (21 co 3 doby) i zarodniki (ok. 10 co 3 doby) wystarczają, jeśli wyprawa idzie po nie co kilka dób.

### 3.9 Poziomy trudności

Jedna opcja w menu, do zmiany w każdej chwili: **Spokojny** (wysychanie 0,7×, noc za darmo), **Zwykły**,
**Surowy** (wysychanie 1,3×, spiżarnia −25%). Sen nie przewija czasu przed Wysychaniem na żadnym.

---

## 4. Feeling

### 4.1 Reguły wspólne

- Reakcja na wejście w tej samej klatce: dźwięk albo ruch. Efekt świata może trwać dłużej.
- Trzy wagi efektu: **mały** (dźwięk, 3–5 okruchów), **średni** (+przysiad postaci, lekka wibracja), **duży**
  (+drganie kamery, cisza w tle przed i po). Duży najwyżej raz na kilka minut.
- Przed dużym zdarzeniem 0,3–1 s zapowiedzi. Po nim chwila spokoju, bez napisów jeden na drugim.
- Sterowanie wybacza: bufor przycisku 120 ms, przy krawędzi 80 ms łaski, cel pędzla i interakcji „przyciąga” najbliższy.
- Odmowa zawsze tym samym dźwiękiem i mówi **czego brakuje**.

### 4.2 Po kolei

| Czynność | Dziś | Ma być |
|---|---|---|
| Pełzanie | równe tempo | nóżki w rytm prędkości, lekki garb na nierównościach (tylko sprite, nie hitbox), ubita ścieżka szybsza o 25% i inaczej szeleści |
| Upadek | po poprawkach miękki | rozpłaszczenie zależne od wysokości, obłoczek w kolorze podłoża |
| Ciasna szczelina | brak ściskania (M1-E2) | ciało się spłaszcza i wydłuża, cichy „skrzyp”, tempo 0,5× |
| Woda | interpolacja prędkości | bąbelki, kółka na tafli, prąd niesie i obraca o kilka stopni (bez koziołków) |
| Kopanie | okruchy, dźwięk | każdy materiał ma inny opór, ton i kształt okruchów; przy pełnym grzbiecie kursor gęstnieje |
| Przebicie tamy | woda rusza | 0,1 s ciszy, potem szum rosnący z przepływem, piana na czole, drganie proporcjonalne do ilości wody |
| Skubanie | chrupnięcia, ton w górę | zostaje; trzeci kęs z rzędu ma „mlask” i błysk brzucha |
| Powrót do domu | kulki lecą do spiżarni | stos rośnie na oczach, domownik podchodzi i reaguje |
| Zmierzch | pasek fazy | niebo i muzyka się ściemniają, norka świeci; im mniej wilgoci, tym wolniejszy, głębszy oddech w dźwięku |
| Sen | przeskok | zwinięcie, lampka gaśnie, 3 obrazki nocy (kępka rośnie albo schnie), poranek z pogodą |
| Linienie | sekwencja 4 s | zostaje; dodać odgłos pękania, drugie pierwsze kroki w nowym rozmiarze |
| Wyklucie | licznik | jajo drga 1 dobę wcześniej, pęka o poranku przy Tobie, młode idzie za Tobą kilka kroków |

---

## 5. Mechaniki, które dodają frajdy

Wg stosunku zysku do pracy (M – mała, Ś – średnia, D – duża).

| Priorytet | Mechanika | Co daje | Praca |
|---|---|---|---|
| 1 | **Komory ze skorupą** widoczne z daleka (świecą przez filc) | cel zawsze przed oczami, „jak się tam dostać?” | D |
| 2 | **Źródło**: czop do odetkania | jedna akcja zmienia hydraulikę całego świata, finał gry | Ś |
| 3 | **Poranna niespodzianka**: deszcz przynosi coś w jedną kałużę (zarodnik, zalążek innej barwy) | powód, żeby rano obejść teren; każdy dzień inny | M |
| 4 | **Zielnik**: karta z rysunkiem za pierwsze znaleziska (gatunki, miejsca, zjawiska) | ciekawość i zbieractwo bez wpływu na balans | Ś |
| 5 | **Spływ**: rynna z wodą niesie jak zjeżdżalnia | zbudowana hydraulika jest też zabawką i skrótem | M |
| 6 | **Domownicy żyją**: witają, siadają przy wodzie, młode się bawią | więź, powód powrotu | Ś |
| 7 | **Wystrój norki** rośnie z każdym linieniem i beczułką (oskórki, kamyki, światełka) | widoczny postęp bez interfejsu | M |
| 8 | **Na styk**: ostatnie 10% wilgoci to bicie serca, winieta, a woda daje głośne „ach” | napięcie i ulga bez kary | M |

Świadomie **odrzucam**: psucie się jedzenia (karze za planowanie), wrogów (inna gra), zadania dzienne
i nagrody za logowanie (presja), losowe łupy z szansą (niszczą planowanie).

---

## 6. Sytuacje krańcowe

| Sytuacja | Dziś | Zasada |
|---|---|---|
| Gracz zjadł wszystkie dzikie zalążki, posadzone uschły | **możliwy brak glonów na stałe** (dzika „gone” nie wraca) | po deszczu, gdy w świecie żyją mniej niż 3 kępki, jedna wyrasta przy wodzie daleko od domu |
| Spiżarnia pusta w noc | nic | pobudka z 60% wilgoci, domownicy śpią |
| Spiżarnia pełna przy powrocie | brak limitu | nadmiar zostaje w brzuchu, dymek i stos „po brzegi” |
| Koszt linienia większy niż limit spiżarni | nie dotyczy | test sprawdza, że dla każdego stadium i cechy koszt mieści się w limicie przy wymaganych beczułkach |
| Kępki daleko od gracza | **woda liczy się tylko w ±1 chunku**, reszta zamrożona | sprawdzić testem, czy wilgoć i parowanie daleko działają; jeśli nie, rozliczać przy nocy z zapamiętanego stanu |
| Susza zaczyna się, gdy gracz jest daleko | tun | ostrzeżenie dobę wcześniej i przy Wysychaniu, czas drogi do domu na HUD |
| Zasypanie się albo zalanie norki | `unbury` | norka ma strefę bez lepienia; zalana norka działa dalej |
| Wykopanie ziemi spod beczułki, kępki, norki | częściowo | obiekt opada na nowe podłoże, nigdy nie wisi i nie znika |
| Zamknięcie gry w trakcie linienia, snu, budzenia | niesprawdzone | stan zmienia się raz, przed animacją; zapis po sekwencji |
| Uszkodzony albo stary zapis | wersja i suma kontrolna są | komunikat i kopia `.bak`, nigdy ciche „New moss” |
| Stary zapis po zmianie ekonomii | – | nadmiar spiżarni i kępek zostaje, tylko nie rośnie; stadium zostaje |
| Odłączony pad, utrata fokusu | częściowo | pauza i przełączenie podpowiedzi |
| Bardzo duża kolonia | rysowane wszystko | rysować najwyżej 8, reszta jako liczba |
| Świat bez drogi do komory (zły seed) | niesprawdzone | test na 50 seedach: z domu da się dojść do każdej komory i Źródła |

---

## 7. Etapy wdrożenia

Każdy etap to osobna seria commitów z testami, grywalna po zakończeniu. Kolejność ma znaczenie.

### Etap 0 — Pomiar (M)

- `tools/run_tests.sh` i CI w GitHub Actions (AG-15).
- Symulator ekonomii bez grafiki (C-10): trzy profile gracza (nowy, zwykły, optymalizator), wynik to minuta każdego
  stadium i najniższy stan spiżarni.
- Dziennik rozgrywki do pliku (stadia, susze, odwodnienia, sny).
- **Gotowe, gdy:** symulator odtwarza dzisiejszy problem (optymalizator kończy w kilkanaście minut).

### Etap 1 — Zamknięcie dziur i nowa ekonomia (Ś)

- D1–D9 według rozdziału 3; strażnik kępek z rozdziału 6.
- Ekran norki pokazuje czyn i jedzenie dla następnego stadium jako ikony z ptaszkami.
- Feel: odmowa snu („jeszcze jasno”), stos w spiżarni, pobudka po głodnej nocy.
- **Gotowe, gdy:** w symulatorze V stadium wypada w 60–80 min, VII w 130–180 min, optymalizator nie schodzi poniżej
  100 min, nowy gracz nigdy nie utyka na zawsze.

### Etap 2 — Komory, filc i Źródło (D)

- Stemple w generatorze (AG-09, W7): komora 1 (płytko, sucho), 2 (za filcem, świeci), 3 (głęboko przy Źródle).
  Skorupa niekopalna do spełnienia warunku.
- Źródło: czop z filcu w rurze nad kamieniem rosy. Odetkanie: huk, słup wody, winda, kanały się napełniają,
  Świetlik dostaje nagrodę.
- Czyny w stadiach podpięte do komór.
- Krańcowe: 50 seedów z przejściem z domu do każdej komory; zapis w każdym stanie skorupy.
- **Gotowe, gdy:** nie da się obejść żadnej skorupy tunelem i każda jest osiągalna.

### Etap 3 — Wielka Susza jako egzamin (Ś)

- 3 doby, rosnące parowanie, koszt na osobnika, zapowiedzi od doby wcześniej (domownik, niebo, popękana ziemia).
- Liczenie wody daleko od gracza (patrz rozdział 6).
- Ekran wyniku z przyczyną strat. Finał: ulewa, świat zielenieje przez 14 s.
- **Gotowe, gdy:** gracz bez mis traci większość kępek, z jedną szczelną misą ratuje połowę.

### Etap 4 — Przejście nocy, momenty i feel (Ś)

- Zmierzch, sen i poranek (C-13), wyklucie, powrót do domu (C-12).
- Tabela 4.2: ściskanie (M1-E2), woda (M1-E6), materiały, przebicie tamy.
- HUD: ikony odmowy, pogody, czasu drogi (AG-07).
- Przegląd feelu każdego systemu (C-11).
- **Gotowe, gdy:** 3 minuty gry bez żadnego napisu pomocy są przyjemne dla nowej osoby (C-09).

### Etap 5 — Frajda dodatkowa (Ś)

- Poranna niespodzianka, spływ, domownicy, wystrój norki, „na styk”, zielnik (w tej kolejności).
- **Gotowe, gdy:** żadna z nich nie zmienia wyniku symulatora o więcej niż 10%.

### Etap 6 — Dźwięk, muzyka, grafika (D)

- Muzyka w warstwach: dom, wyprawa, zmierzch, susza, deszcz; przejścia na granicy frazy.
- Pliki dźwięków zamiast syntezy (AG-18): po 3–4 warianty kroku, kęsa, kopania, wody.
- Grafiki (AG-17): beczułki, domownicy, komory, karty zielnika.
- Generowanie przez ElevenLabs albo Canva zużywa Twoje kredyty, więc najpierw podam koszt.
- **Gotowe, gdy:** każda czynność z 4.2 ma własny dźwięk, a muzyka nie zapętla się słyszalnie w 5 min.

### Etap 7 — Wydanie (Ś)

- Trzy sloty zapisu, kopia `.bak`, przypisywanie klawiszy i pada (AG-14, AG-06).
- Poziomy trudności z 3.9.
- Eksport: Windows, Linux, przeglądarka (AG-16). Przeglądarka: sprawdzić wydajność wody.
- Porządki (AG-01, AG-08): stary kod po `grep`.
- **Gotowe, gdy:** paczka uruchamia się na czystym komputerze, a zapis przetrwa aktualizację.

---

## 8. Test i miary

| Miara | Cel | Alarm |
|---|---|---|
| Pierwszy kęs | < 60 s | gracz nie widzi jedzenia |
| Pierwsza samodzielnie odrośnięta kępka | < 10 min | farma niezrozumiała |
| Pierwsze młode | 60–80 min | < 45 za łatwo, > 100 za trudno |
| Całość | 2–3 h | |
| Noce z pustą spiżarnią | 1–3 na grę | 0 = za łatwo, > 6 = frustracja |
| Sny | najwyżej 1 na dobę, z definicji | |
| Kępki po 1. Wielkiej Suszy | 30–70% przeżywa | 100% lub 0% |
| Czas bez celu | < 10% | gracz pyta „co teraz?” |

Po Twoim teście potrzebuję: minuty każdego stadium (są w dzienniku), miejsca gdzie się nudziłeś i gdzie się
zezłościłeś, oraz czy zacinało.

---

## 9. Decyzje dla Ciebie

Jeśli nic nie zmienisz, biorę pierwszą opcję.

1. **Sen tylko od zmierzchu** (rekomenduję) czy o każdej porze, ale bez zaliczania doby do postępu?
2. **Kopanie wysusza** (rekomenduję) czy kosztuje jedzenie, czy zostaje darmowe?
3. **Młode zbierają z Twoich kępek** (rekomenduję) czy tylko z dzikich, czy wcale?
4. **Trzy poziomy trudności** (rekomenduję) czy jeden?
