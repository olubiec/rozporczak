# Dźwięk Rozporczaka: sztywne wytyczne (muzyka, efekty, tło, interfejs)

Dla wykonawcy w Anti-Gravity. Zadania: AG-18 (efekty i tło), AG-19 (muzyka).
Zastępuje listę dźwięków z `TASKS.md`. **Nazwy plików i długości są kontraktem.**

Stan dziś: gra szuka plików o nazwach z tej specyfikacji (`src/audio/`). Jest plik → gra plik, brak → stara
synteza albo `.wav`, a gdzie nic dotąd nie grało, cisza. Braki i format sprawdza `tools/check_audio.sh`.
`herbarium_new` nie ma jeszcze zdarzenia w grze. **Nie zmieniaj kodu w `src/`**, dostarczasz tylko pliki
w `assets/audio/`.

---

## 1. Charakter

Świat wielkości kropli: blisko, miękko, wilgotno, drewno i woda. Przytulnie w domu, niepokój tylko na zewnątrz.

| Wolno | Nie wolno |
|---|---|
| kalimba, marimba, filcowe pianino, miękki klarnet, pocierane szkło, bęben wodny, pizzicato, nagrania drewna, mchu, papieru, wody, żelu | perkusja z zestawu, talerze, wokal i mowa, syntezatory 8-bit, elektryczna gitara, „epickie” smyczki, dźwięki metalu i broni, typowe „kliki” z telefonu |

Tylko materiał własny albo z licencją pozwalającą na użycie w grze (CC0 lub komercyjną). Bez naśladowania
konkretnych utworów i artystów. Źródło i licencję każdego pliku wpisz do `assets/audio/CREDITS.md`.

---

## 2. Format (dotyczy wszystkiego)

| | Muzyka i tło | Efekty i interfejs |
|---|---|---|
| Format | OGG Vorbis, q6 | OGG Vorbis, q6 |
| Próbkowanie | 44 100 Hz | 44 100 Hz |
| Kanały | stereo, musi brzmieć poprawnie po zsumowaniu do mono | mono |
| Początek | od pierwszej próbki | atak do 5 ms od startu, bez ciszy |
| Koniec | pętla bez szwu | wybrzmienie do zera, bez kliku |
| Dół pasma | filtr poniżej 40 Hz | filtr poniżej 60 Hz |

- Głośnik laptopa musi przenieść każdy dźwięk: nic nie może istnieć tylko poniżej 150 Hz.
- Muzyka i tło zostawiają miejsce efektom: w paśmie 2–5 kHz co najmniej 4 dB ciszej niż w środku.
- Zero przesterowań. Szczyt „true peak” nigdy powyżej −1 dBTP.
- Bez efektów zależnych od miejsca (długi pogłos, echo jaskini) wpieczonych w efekty. Pogłos do 0,3 s wolno.

### Pętle

Długość **co do próbki** (tabele niżej). Ogon pogłosu zawinięty na początek: wyrenderuj dwa obiegi i wytnij drugi.
Test: sklejone trzy kopie nie mogą mieć słyszalnego ani widocznego szwu.

---

## 3. Muzyka (`assets/audio/music/`)

### 3.1 Sztywne parametry

- Tempo **72 BPM**, metrum 4/4. Jeden takt = **147 000 próbek** (3,333 s).
- Strój A = 440 Hz. Bez zmian tempa, bez rubato w siatce (mikroprzesunięcia nut do ±15 ms wolno).
- Dzień i zmierzch: **D-dur pentatonika** (D E F♯ A B). Susza: **d-moll dorycki** (D E F G A B C).
- **Motyw gry** (musi wracać): D4 – F♯4 – A4 – B4, rytm: ósemka, ósemka, ćwierćnuta, półnuta. W suszy: D4 – F4 – A4 – B4.
- Warstwy grają jednocześnie i zsynchronizowane, więc wszystkie dzienne mają **tę samą progresję i długość**.

Progresja dzienna, 32 takty (po 2 takty na akord):

| Takty | Akordy |
|---|---|
| 1–8 | Dadd9 · Bm7 · Gmaj7 · Asus4 |
| 9–16 | Dadd9 · F♯m7 · Gmaj7 · A |
| 17–24 | Bm7 · Gmaj7 · Dadd9/F♯ · Asus4 |
| 25–32 | Gmaj7 · Em7 · Asus4 · Dadd9 |

Susza, 16 taktów: Dm (4) · G/D (4) · Dm (4) · C (2) · Am (2).

### 3.2 Pliki

| Plik | Takty / próbki | Zawartość | Kiedy gra |
|---|---|---|---|
| `mus_base.ogg` | 32 / 4 704 000 | ciepły pad + pojedyncze niskie nuty, bardzo spokojnie, bez melodii | cały dzień |
| `mus_home.ogg` | 32 / 4 704 000 | kalimba z motywem, rzadko: najwyżej 1 nuta na ćwierćnutę, co najmniej 8 pustych taktów | w norce i obok |
| `mus_explore_a.ogg` | 32 / 4 704 000 | marimba i pizzicato, lekki puls ósemkowy, bęben wodny cicho | na wyprawie |
| `mus_explore_b.ogg` | 32 / 4 704 000 | ta sama rola, klarnet z inną melodią, puls rzadszy | na zmianę z A |
| `mus_dusk.ogg` | 32 / 4 704 000 | pocierane szkło, opadające frazy, bez pulsu | ostatnie 60 s doby, dokładane |
| `mus_drought.ogg` | 16 / 2 352 000 | niski burdon D, suche pizzicato jak tykanie, motyw mollowy w taktach 9–12 | Wielka Susza |
| `mus_title.ogg` | 32 / 4 704 000 | pełny temat: pianino + kalimba, motyw wyraźnie | menu startowe |

Gra sama miesza warstwy, robi przejścia na granicy taktu i wstawia przerwy z samym tłem.
**Nie nagrywaj wyciszeń ani przejść w pętlach.**

### 3.3 Krótkie frazy (jednorazowe, stereo)

Muszą pasować nad dowolną warstwą: tylko dźwięki D, E, F♯, A, B.

| Plik | Długość | Charakter |
|---|---|---|
| `sting_morning.ogg` | 3–4 s | jasne wejście, motyw w górę |
| `sting_night.ogg` | 3,5 s ±0,1 | kołysanka, gaśnie (dokładnie tyle trwa przeskok snu) |
| `sting_molt.ogg` | 4,0 s ±0,1 | napięcie 2,5 s, potem rozwiązanie i błysk |
| `sting_hatch.ogg` | 2,5 s | małe, wysokie, radosne |
| `sting_awaken.ogg` | 4–5 s | powolne przeciągnięcie, motyw na klarnecie |
| `sting_source.ogg` | 7–8 s | największy moment gry: narastanie, rozlanie, pełny temat |
| `sting_survived.ogg` | 6 s | ulga po suszy, pełny akord D |

### 3.4 Głośność muzyki

Każda warstwa osobno: `mus_base` −26 LUFS, `mus_home` i `mus_explore_*` −24, `mus_dusk` −28, `mus_drought` −22,
`mus_title` −18, frazy −18 LUFS. Suma `base` + jedna melodia + `dusk` nie może przekroczyć −3 dBTP.

---

## 4. Tło (`assets/audio/ambience/`)

Mono nie wystarczy: stereo, bez melodii, bez wyrazistych pojedynczych zdarzeń (ptak, trzask), które zdradzają pętlę.

| Plik | Długość (próbki) | Zawartość | Głośność |
|---|---|---|---|
| `amb_moss_day.ogg` | 60 s / 2 646 000 | oddech mchu, drobne krople daleko, lekki szelest | −30 LUFS |
| `amb_moss_night.ogg` | 60 s / 2 646 000 | ciszej, niżej, rzadkie ciche „tik” wilgoci | −34 LUFS |
| `amb_rain.ogg` | 45 s / 1 984 500 | deszcz widziany z wnętrza mchu, miękki, bez grzmotów | −24 LUFS |
| `amb_drought.ogg` | 45 s / 1 984 500 | suchy wiatr, trzeszczenie, pustka | −26 LUFS |
| `amb_burrow.ogg` | 30 s / 1 323 000 | przytłumione wnętrze, ciepły szum | −32 LUFS |

---

## 5. Efekty (`assets/audio/sfx/`)

**Warianty** to osobne nagrania, nie ten sam plik w innej tonacji: `nazwa_1.ogg`, `nazwa_2.ogg`…
Gra sama losuje wariant i odstraja ±6%, więc **nie odstrajaj**.

Szczyty: **ciche** −18 dBFS, **zwykłe** −12 dBFS, **mocne** −6 dBFS. Warianty w grupie różnią się najwyżej o 1 dB.

### 5.1 Ruch

Niesporczak waży mikrogram: miękkie, mokre „pac”, nie buty. Krok słychać kilka razy na sekundę, więc ma być
krótki, nienatrętny i bez wyraźnej wysokości dźwięku.

| Nazwa | Wariantów | Długość | Głośność | Opis |
|---|---|---|---|---|
| `step_soft` | 4 | 40–80 ms | ciche | torf: miękkie stąpnięcie |
| `step_moss` | 4 | 40–80 ms | ciche | mech: delikatny szelest |
| `step_felt` | 4 | 40–80 ms | ciche | filc: głuche, włókniste |
| `step_quartz` | 4 | 30–60 ms | ciche | kwarc: drobne szkliste „tyk” |
| `step_path` | 4 | 40–70 ms | ciche | ubita ścieżka: gładsze, szybsze |
| `climb` | 3 | 60–100 ms | ciche | zaczepienie pazurków |
| `land_soft` | 2 | 100–150 ms | zwykłe | miękkie klapnięcie |
| `land_hard` | 2 | 200–300 ms | zwykłe | pełne „plask” z obłoczkiem |
| `squeeze` | 3 | 250–400 ms | ciche | cichy gumowy skrzyp w ciasnej szczelinie |
| `curl_tun` | 1 | 400 ms | zwykłe | zwijanie, suchnąca błonka |
| `wake` | 1 | 500 ms | zwykłe | rozprostowanie z westchnięciem wilgoci |

### 5.2 Woda

| Nazwa | Wariantów | Długość | Głośność | Opis |
|---|---|---|---|---|
| `splash_in` | 3 | 200–300 ms | zwykłe | wejście w kroplę przez napiętą błonę |
| `splash_out` | 3 | 200–300 ms | zwykłe | oderwanie się od tafli |
| `swim` | 4 | 150–250 ms | ciche | ruch nóżek w wodzie |
| `bubble` | 4 | 60–120 ms | ciche | bąbelek |
| `drip` | 4 | 80–150 ms | ciche | pojedyncza kropla |
| `water_breach` | 2 | 1,2–1,5 s | mocne | **0,1 s ciszy na początku jest tu dozwolone**, potem narastający przelew |
| `water_trickle_loop` | 1 | 4 s / 176 400 | ciche | pętla: płynący strumyk |
| `slide_loop` | 1 | 2 s / 88 200 | ciche | pętla: ślizg rynną |

### 5.3 Kopanie i lepienie

| Nazwa | Wariantów | Długość | Głośność | Opis |
|---|---|---|---|---|
| `dig_soft` | 4 | 60–100 ms | zwykłe | torf: mięsiste wybranie |
| `dig_moss` | 4 | 60–100 ms | zwykłe | mech: darcie drobnych listków |
| `dig_felt` | 4 | 80–120 ms | zwykłe | filc: rwanie włókien, wyraźnie cięższe |
| `quartz_bounce` | 3 | 120–180 ms | zwykłe | odbicie od kwarcu, czyste „dzyń” szkła |
| `pile` | 4 | 80–120 ms | zwykłe | przyklepanie grudki |
| `lump_spill` | 2 | 300 ms | zwykłe | osypanie ziemi |
| `shell_refuse` | 2 | 250 ms | zwykłe | głuche stuknięcie w skorupę komory |

### 5.4 Jedzenie, farma, zbieranie

| Nazwa | Wariantów | Długość | Głośność | Opis |
|---|---|---|---|---|
| `bite` | 4 | 80–150 ms | zwykłe | chrupnięcie soczystej komórki |
| `bite_smack` | 2 | 200 ms | zwykłe | trzeci kęs z rzędu: zadowolone „mlask” |
| `pickup_pollen` | 3 | 120 ms | zwykłe | puszyste „puf” z dzwoneczkiem |
| `pickup_diatom` | 3 | 120 ms | zwykłe | szkliste |
| `pickup_spore` | 3 | 200 ms | zwykłe | świetliste, lekko rozedrgane |
| `seedling_pick` | 1 | 200 ms | zwykłe | delikatne wyjęcie zalążka |
| `plant` | 2 | 250 ms | zwykłe | wciśnięcie w mokry torf |
| `seedling_ready` | 1 | 400 ms | ciche | dwie nuty w górę: D, A |
| `patch_die` | 1 | 500 ms | ciche | suche zwiędnięcie |
| `deposit` | 4 | 80–120 ms | zwykłe | kulka wpada do spiżarni (gra w serii) |
| `pantry_full` | 1 | 300 ms | zwykłe | pełne, drewniane „puk-puk” |
| `cyst_crack` | 2 | 300 ms | mocne | pęknięcie szklistej cysty |
| `barrier_break` | 2 | 400 ms | mocne | przerwanie zapory |
| `pierce` | 3 | 120 ms | zwykłe | ukłucie sztyletem |
| `sense_pulse` | 1 | 600 ms | ciche | miękki impuls zmysłu |

### 5.5 Postęp, domownicy, dzień

| Nazwa | Wariantów | Długość | Głośność | Opis |
|---|---|---|---|---|
| `molt_crack` | 3 | 200–300 ms | zwykłe | pękanie oskórka |
| `egg_tap` | 2 | 150 ms | ciche | stuknięcie z wnętrza jaja |
| `egg_hatch` | 1 | 500 ms | zwykłe | jajo pęka |
| `young_chirp` | 4 | 150 ms | ciche | młode: pisk bez słów |
| `resident_hello` | 3 | 300 ms | ciche | domownik wita |
| `resident_sleep` | 1 | 500 ms | ciche | ziewnięcie, zasypia z głodu |
| `tun_awaken` | 1 | 1,0 s | mocne | napęczniała beczułka |
| `source_unclog` | 1 | 2,0 s | mocne | korek wyskakuje, rusza woda |
| `drying_warn` | 1 | 700 ms | zwykłe | suche trzeszczenie, ostrzeżenie |
| `wind` | 2 | 1,5 s | zwykłe | podmuch |
| `morning_dew` | 1 | 800 ms | ciche | krople rosy |
| `drought_start` | 1 | 1,5 s | mocne | głębokie pęknięcie ziemi |
| `drought_end` | 1 | 1,5 s | mocne | pierwsze ciężkie krople |
| `heartbeat_loop` | 1 | 1,2 s / 52 920 | ciche | pętla: serce przy resztce wilgoci |
| `dehydrate` | 1 | 800 ms | zwykłe | wyschnięcie: smutne, nie straszne |

### 5.6 Interfejs i klikanie

Materiał: drewno, papier, kropla. Najkrótsze i najcichsze dźwięki w grze, bez wyraźnego ataku powyżej 6 kHz.

| Nazwa | Wariantów | Długość | Głośność | Opis |
|---|---|---|---|---|
| `ui_move` | 3 | 30–50 ms | ciche | zmiana zaznaczenia (pad, klawisze, mysz) |
| `ui_click` | 2 | 60–90 ms | zwykłe | zatwierdzenie: drewniane „tok” |
| `ui_back` | 1 | 80 ms | ciche | cofnięcie, o ton niżej niż `ui_click` |
| `ui_toggle_on` | 1 | 90 ms | ciche | dwie krople w górę |
| `ui_toggle_off` | 1 | 90 ms | ciche | dwie krople w dół |
| `ui_slider` | 1 | 30 ms | ciche | pojedynczy tik |
| `menu_open` | 1 | 200 ms | ciche | rozwinięcie kory |
| `menu_close` | 1 | 150 ms | ciche | zwinięcie |
| `map_open` | 1 | 300 ms | zwykłe | rozłożenie liścia |
| `map_close` | 1 | 200 ms | zwykłe | złożenie liścia |
| `marker_place` | 1 | 150 ms | zwykłe | wbicie igiełki |
| `marker_remove` | 1 | 120 ms | ciche | wyjęcie igiełki |
| `refuse` | 2 | 180 ms | zwykłe | **jeden dźwięk każdej odmowy**: dwa miękkie, niskie „nu-nu” |
| `belly_full` | 1 | 200 ms | zwykłe | stłumione „bulg” |
| `belly_empty` | 1 | 200 ms | zwykłe | ciche burczenie |
| `year_result` | 1 | 1,5 s | zwykłe | rozwinięcie karty |
| `herbarium_new` | 1 | 600 ms | zwykłe | nowa karta księgi mchu |

---

## 6. Jak gra to miesza (dla kontekstu i testów w DAW)

- Szyny: `Master` → `Music` (nowa), `Effects`, `Ambience`. Każda z suwakiem.
- Przy frazach (`sting_*`) muzyka schodzi o 8 dB na czas frazy; tło o 4 dB przy wodzie i przebiciu tamy.
- Najwyżej 3 kopie tego samego efektu naraz.
- Muzyka nie gra bez przerwy: po pełnym obiegu 32 taktów bywa 8–16 taktów samego tła.

## 7. Kolejność dostawy

1. Kroki, lądowania, interfejs (`ui_*`, `refuse`): słychać je najczęściej.
2. Kopanie, woda, jedzenie.
3. Tło (5 plików).
4. `mus_base`, `mus_home`, `mus_explore_a`: **najpierw jako próbka do akceptacji**, potem reszta muzyki.
5. Frazy, postęp, dzień.

## 8. Kontrola przed oddaniem

- [ ] Nazwa i katalog zgodne z tabelą, liczba wariantów pełna.
- [ ] Format z rozdziału 2; pętle mają dokładną liczbę próbek.
- [ ] Trzy sklejone kopie pętli bez szwu.
- [ ] Warstwy dzienne puszczone razem w dowolnych parach nie gryzą się i nie przesterowują.
- [ ] Głośność zmierzona: `ffmpeg -i plik.ogg -af ebur128=peak=true -f null -`
- [ ] Liczba próbek: `ffprobe -v error -show_entries stream=duration_ts,sample_rate,channels plik.ogg`
- [ ] 10 minut odsłuchu kroków z kopaniem nie męczy.
- [ ] Wpis w `assets/audio/CREDITS.md`.
