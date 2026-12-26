# Pętle gry: 30 s / 5 min / 1 h

Analiza pętli z [`VISION.md`](VISION.md). Dla każdej skali opisuję, co gracz robi, gdzie się znudzi i jaka strategia może zdominować grę. Rozdział „Wytyczne” na końcu zawiera reguły, które musi spełnić kod. Liczby są punktem startowym do strojenia na playteście, a nie prawdą objawioną.

Wspólny mianownik wszystkich problemów brzmi tak: **jedynym prawdziwym ograniczeniem farmy ma być woda.** Jeśli cokolwiek innego (czas, ruch, kopanie, sen) stanie się wąskim gardłem albo da się je obejść, pętla utrzymania się rozpada.

> Tabele poniżej liczą jeszcze w µg, a gra liczy w kęsach. Aktualne koszty: [`SPEC.md` §0.4](SPEC.md#04-co-gra-robi-inaczej). Wytyczne W1–W11 obowiązują.

---

## Ekonomia w jednym miejscu

Bez jasnego „na co idą glony” każda pętla jest pusta. Waluta jest jedna: **µg glonów**.

| Źródło | Ile | Uwagi |
|---|---|---|
| Dzika kępka | 6–14 µg (losowo) | odrasta wolno: do pełna w 3 dni, tylko jeśli jest wilgotna |
| Posadzona kępka | do 8 µg | odrasta do pełna w 1 dzień, jeśli jest wilgotna; po 2 suchych dniach obumiera |

| Wydatek | Ile | Uwagi |
|---|---|---|
| Kopanie | 0,2 µg za pociągnięcie pędzla | płacisz z brzucha; lepienie jest darmowe |
| Noc gracza | 3 µg ze spiżarni | brak jedzenia nie zabija: budzisz się z pustym brzuchem i krótszym dniem (−30 s) |
| Noc domownika (obudzona beczułka) | 2 µg | niekarmiony domownik zasypia z powrotem, a jego bonus znika |
| Beczułka 2 (grzybnia) | 20 µg jednorazowo | |

Pojemności:
- Brzuch: 12 µg, widoczny na sprajcie.
- Spiżarnia: 40 µg (w MVP bez rozbudowy).

Skąd ta budowa: rosnąca liczba domowników to rosnące koszty utrzymania. Farma musi rosnąć razem z bazą, tak jak w Stardew, gdzie pieniądze zawsze mają ujście. Karmienie odbywa się automatycznie ze spiżarni. Zadaniem gracza jest pilnowanie, żeby spiżarnia była pełna, a nie klikanie każdego domownika.

---

## 30 sekund: dotyk świata

**Co gracz robi:**
1. Pełznie (22 px/s, czyli ok. 15 s na szerokość ekranu).
2. Widzi kępkę glonów i skubie ją (przytrzymanie: kęs 1 µg co 0,5 s). Kępka widocznie maleje, brzuch się zabarwia.
3. Przekopuje przejście pędzlem, zbiera materiał i lepi z niego tamę.
4. Woda spływa w nowe miejsce.

**Co ma być przyjemne:**
- Każdy kęs ma dźwięk, cząstkę i drgnięcie kępki.
- Kopanie ma opór (miękki torf ustępuje, filc „skrzypi”, kwarc dzwoni i odbija).
- Woda rusza w ciągu sekundy po przebiciu.

| Ryzyko nudy | Dlaczego | Decyzja |
|---|---|---|
| Długie trzymanie przycisku przy skubaniu | Kępka 14 µg przy 1 µg/s to 14 s patrzenia w jeden punkt | Kęs co 0,5 s, a kępka znika w 3–7 s. Ostatnie ~20% to **zalążek** (patrz niżej) |
| Wolne pełzanie znanymi trasami | 22 px/s bawi w nowym miejscu, nudzi przy dziesiątym przejściu | **Ubita ścieżka**: przekopany tunel albo trasa przebyta 3× daje 1,5× prędkości. Prądy wody niosą. Szybka podróż dopiero w progresie |
| Kopanie bez oporu | Bezmyślne mielenie jak w Terrarii | Kopanie idzie wolniej niż pełzanie (ok. 1/3 prędkości), kosztuje brzuch, a materiał trzeba gdzieś odłożyć |

| Strategia dominująca | Skutek | Kontra |
|---|---|---|
| Wyjedzenie kępki do zera | Gracz bierze wszystko, bo „więcej to lepiej” | **Zalążek.** Ostatnie 2 µg to decyzja: zjeść (kępka ginie na zawsze) albo zostawić (odrośnie) albo zabrać i posadzić gdzie indziej. Tak działa sadzenie: bez nasion i bez sklepu |
| Usypywanie schodów do wszystkiego | Lepienie omija limit 62° i całą geografię | Lepienie oddaje tylko masę, którą wykopałeś (zachowanie masy). Nie da się lepić w komórce, w której stoisz. Bramy postępu są zamknięte w skorupie z filcu lub kwarcu (patrz 1 h) |

---

## 5 minut: jeden dzień

**Rytm dnia (300 s):**
1. Ranek (20 s): rosa lub deszcz, woda dopływa do kanałów.
2. Dzień (~190 s).
3. Wysychanie (60 s): złote światło, kałuże opadają.
4. Susza, czyli sen: w schronie przeskok, wzrost i zapis.

**Typowy dzień:** obchód upraw (mapa pokazuje stan) → zbiór → poprawka hydrauliki (przeciek, nowa półka) → wypad w nieznane w stronę celu → powrót przed suszą.

| Ryzyko nudy | Dlaczego | Decyzja |
|---|---|---|
| Identyczne dni | Ten sam obchód, te same kanały: od 4. dnia praca, nie gra | **Pogoda dnia**: deszcz / rosa / wiatr, z różną ilością wody. Na mapie widać ją rano. Inne półki są dziś mokre, więc plan dnia się zmienia. To tani parametr (objętość deszczu) z dużym efektem |
| Pusty koniec dnia | Wszystko zrobione o 2. minucie, czekanie na suszę | **Sen w każdej chwili** w schronie. Dzień jest zasobem, nie wyrokiem |
| Strach przed suszą paraliżuje eksplorację | Kara za zaskoczenie suszą = nikt nie odchodzi daleko | Zajmowanie naturalnych nisz jako schronów. Na mapie licznik „zdążysz / nie zdążysz” do najbliższego schronu. Kara jest miękka: beczułka na miejscu, brzuch przepada, budzisz się później |
| Obchód upraw to tylko spacer | Zbieranie z 6 kępek jedna po drugiej | Uprawy blisko siebie i blisko domu, bo tak każe woda. Dojrzała, pielęgnowana kępka daje więcej (cap rośnie +1 µg za każdy dzień ciągłej wilgoci, do 12) |

| Strategia dominująca | Skutek | Kontra |
|---|---|---|
| **Spam snu** | Zaraz po przebudzeniu znowu śpisz; glony rosną, a gracz nie gra | Każda noc kosztuje spiżarnię (3 µg plus domownicy). Kępki mają cap i nie rosną ponad niego. Przeskakiwanie spala jedzenie i nic nie daje, gdy uprawy są pełne |
| **Zamknięty zbiornik** | Zalana i zamknięta komora nigdy nie paruje, więc susza przestaje istnieć | **Przesiąkanie**: woda na miękkim torfie wsiąka (zbiornik traci 1 komórkę na kilka dni), na filcu i kwarcu stoi. Szczelny zbiornik da się zrobić tylko w naturalnej misie z filcu lub kwarcu, a nasiona torfowca (beczułka 2) pozwalają uszczelniać. Dobre misy stają się celem eksploracji |
| **Tylko dzikie glony** | Głębokie, wilgotne Podłoże jest pełne dzikich kępek, więc farmienie traci sens | Dzikie kępki odrastają 3× wolniej i nie rosną ponad swój cap. Są startem i zapasem, nie gospodarką. Ich prawdziwa wartość to zalążki do przesadzenia |
| **Jedna kałuża zwilża pół mapy** | Szeroki promień wilgoci = jedna kałuża daje całą farmę | Wilgoć tylko w promieniu 2 komórek (16 px) od wody, z wygasaniem przez 1 dzień po wyschnięciu. Farma to woda przy każdej grządce |

---

## 1 godzina: rok (~12 dni)

Plan rytmu pierwszej godziny. Te punkty trzeba trafić, a playtest mierzy odchyłki.

| Minuta | Wydarzenie | Co gracz czuje |
|---|---|---|
| 0–1 | pierwszy kęs | „to jest żywe” |
| 1–3 | pierwszy przekop, grudka, tama | „mogę zmieniać świat” |
| 3–5 | woda rusza przez mój kanał; pierwszy sen | „to ma konsekwencje” |
| 6–10 | posadzony zalążek odrósł na mokrej półce | **hak: „zrobiłem farmę”** |
| 10–15 | beczułka 1: doprowadzić wodę do suchej komory → Sztylety II | pierwszy wielki cel zrobiony moimi rękami |
| 15–30 | filc otwiera nowe tunele; druga nisza jako schron; pierwsze misy | świat się poszerza, utrzymanie się rozdziela na dwa miejsca |
| 30–40 | beczułka 2: grzybnia + 20 µg → nasiona torfowca | farma rośnie, bo rosną koszty |
| 40–50 | beczułka 3: odetkać Źródło głęboko → szybka podróż | duża zmiana hydrauliki całej kępki |
| 50–60 | **Wielka Susza**: 3 dni bez deszczu | egzamin z całej budowy |

| Ryzyko nudy | Dlaczego | Decyzja |
|---|---|---|
| **Środek roku (min. 15–30)** | Po Sztyletach II brak bliskiego celu; łatwo ugrzęznąć w powtórce dnia | Druga nisza i misy jako cele pośrednie, zaznaczane na mapie. Beczułka 2 widoczna (świeci zza filcu), zanim da się do niej dojść |
| Cel = liczba do wygrindowania | „Zbierz 60 µg” to 4 takie same dni | Każda beczułka to głównie **zadanie przestrzenne** (doprowadź wodę, przebij filc, odetkaj). Koszt w µg najwyżej na 1–2 dni produkcji |
| Wielka Susza jako czekanie | 3 dni spania w schronie | Susza nie testuje zapasu jedzenia, tylko **utrzymanie wilgoci**: przetrwają uprawy i domownicy w szczelnych misach i pod torfowcem. Wynik roku = ile przetrwało, a to zostaje w kolejnym roku |

| Strategia dominująca | Skutek | Kontra |
|---|---|---|
| **Ominięcie bramy** | Brama z filcu z szumu da się obejść tunelem przez miękki torf | Bramy postępu to **stemple**: komora beczułki otoczona zamkniętą skorupą filcu lub kwarcu, wstawiona w generator. Szum tylko ozdabia |
| **Przekopanie całego świata** | Gracz drąży wszystko i świat traci strukturę | Zachowanie masy (urobek trzeba gdzieś zostawić), koszt kopania, kwarc jako szkielet i wolne tempo. Mało opłacalne, nie zakazane |
| **Zapas na Wielką Suszę** | Pełna spiżarnia + spanie = susza trywialna | Spiżarnia ma limit 40 µg. Susza zagraża wilgoci (uprawom i domownikom), nie głodowi |
| **Siedzenie w domu** | Farma przy domu wystarcza, eksploracja zbędna | Woda przy domu jest skończona (jedna mała misa). Większe wody, misy i beczułki leżą dalej, a koszty domowników rosną szybciej niż domowa farma |

---

## Wytyczne (obowiązują w kodzie)

1. **W1 – Woda jest jedynym limitem farmy.** Wszystkie inne liczby stroimy tak, żeby nigdy nie były wąskim gardłem przed nią.
2. **W2 – Zachowanie masy.** Pędzel tylko przenosi materiał: kopanie daje masę (udźwig 24 jednostki), lepienie zużywa tyle, ile przybyło terenu. Przy pełnym ładunku kopanie jest odrzucane. Nic nie znika.
3. **W3 – Kopanie kosztuje.** Ok. 1/3 prędkości pełzania i szybsze wysychanie przez chwilę po kopaniu (filc mocniej). Koszt w µg usunięty ([`SPEC.md`](SPEC.md#04-co-gra-robi-inaczej)).
4. **W4 – Zalążek.** Ostatnie ~20% kępki to decyzja: zjeść, zostawić albo przesadzić. Sadzenie = przeniesienie zalążka.
5. **W5 – Wilgoć lokalna.** Promień 2 komórek od wody, 1 dzień wygasania. Woda wsiąka w miękki torf, stoi na filcu i kwarcu.
6. **W6 – Noc kosztuje.** 3 µg gracz + 2 µg każdy domownik. Uprawy mają cap. Sen można zacząć w każdej chwili w schronie.
7. **W7 – Bramy to stemple.** Komory beczułek i Źródło są autorskimi strukturami w zamkniętych skorupach. Postępu nie wolno uzależniać od szumu.
8. **W8 – Cele przestrzenne, nie liczbowe.** Koszt w µg najwyżej na 1–2 dni produkcji.
9. **W9 – Ruch nagradza budowę.** Ubite ścieżki 1,5×, prądy, szybka podróż w progresie.
10. **W10 – Każdy dzień inny.** Pogoda dnia zmienia ilość wody i widać ją rano.
11. **W11 – Kara miękka.** Nic nie kasuje bazy ani postępu. Zaskoczenie suszą kosztuje brzuch i czas.

## Co mierzyć na playteście

| Metryka | Cel | Sygnał problemu |
|---|---|---|
| Czas do pierwszego kęsu | < 60 s | gracz nie widzi glonów → czytelność |
| Czas do pierwszej odrośniętej, posadzonej kępki | < 10 min | hak nie zaskakuje |
| Bezczynność w dniu (brak ruchu i akcji) | < 10% | pusty dzień → W10 i cele pośrednie |
| Udział przejść tą samą trasą bez nowej informacji | < 40% | dojazdy nudzą → W9 |
| Sny w pierwszych 30 s dnia | ~0 | spam snu → W6 za słabe |
| Objętość przekopana / objętość „potrzebna” | < 3× | mielenie terenu → W2/W3 za słabe |
| Udział dzikich glonów w jedzeniu po 20. min | < 30% | farma zbędna → dzikie za hojne |
