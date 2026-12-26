# Audyt gry i plan dopracowania

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

Stan na 25 grudnia 2026, przed poprawkami z sekcji 3. Liczby „z bota” pochodzą z `tools/playtest/`: program gra w prawdziwą grę przez te same przyciski co gracz. Bot nie ocenia frajdy i chodzi gorzej niż człowiek, więc jego wyniki pokazują tempo i usterki, a nie przyjemność.

## 1. Jak sprawdzone

| Obszar | Sposób | Wynik |
|---|---|---|
| Ruch | `MoveFuzz`: 4 mapy × 25 miejsc × 8 kierunków, po 1,5 s | 0 pułapek, 0 drżenia, 0 zasypań, 0 przeskoków; 4–6 % czasu w powietrzu |
| Pełny dzień | `PlaytestBot`: 4 mapy, jedzenie, powroty, kopanie, sen | 10–14 kęsów dziennie, na 3 z 4 map co najmniej jedno wyschnięcie |
| Wydajność | `PerfBench`: praca procesora na klatkę, bez karty graficznej | zwykle 2–3 ms z 16,7 ms; przy wejściu w nowy teren do 46 ms |
| Ekonomia | `EconomySim` (założenia, nie pomiar gracza) | VII stadium: przeciętnie 133 min, nowy gracz 240 min |
| Wygląd | 15 zrzutów: strefy, fazy dnia, wszystkie okna | uwagi w sekcji 2 |
| Pad, menu, zapis | istniejące testy automatyczne | działają; prawdziwego pada nikt nie podłączył |

## 2. Co znalezione

### Krytyczne
1. **Klawisz R kasował przebieg gry.** Jedno naciśnięcie, bez pytania. F1 przeskakiwał porę dnia, a Select z przyciskiem na padzie wywoływał deszcz. To skróty robocze, które zostały w grze.
2. **Pułapka w kulce.** Zwinięty niesporczak staczał się ze zbocza spod norki, a w Suszy nie mógł się rozwinąć. Gracz czekał ponad minutę bez żadnego wpływu.

3. **Sen w norce mógł skończyć się 1300 px od domu, bez jedzenia.** Losowe „zdmuchnięcie” działało też w schronie.
4. **Po każdej przespanej nocy padała pełna ulewa**, także w dzień rosy i wiatru, ponad zwykłą pogodę. Stąd zalewana norka i woda bez wartości.

### Odczucie i tempo
5. **Wilgoć ucieka za szybko.** Pełny pasek starcza na 55 s wilgotnego dnia, a dzień trwa 210 s. Wyprawa po 3 kęsy zjada 40–65 % paska.
6. **Ubite ścieżki nigdy nie powstają.** Kod pytał o numer dnia w miejscu, które nie istnieje. Nie było też śladu na ziemi.
7. **Kamera nie patrzy w przód.** Przy 320 px szerokości widać mało tego, dokąd się idzie.
8. **Podpowiedzi.** Długie zdania o porze dnia wracają codziennie, a o kopaniu, lepieniu i sadzeniu gra nie mówi nic.
9. **Seria trzech kęsów** liczyła się także w czasie pauzy.

### Sytuacje krańcowe
10. Przebita miękka przeszkoda wracała po wczytaniu gry.
11. Obrazek nocy pokazywał rosnącą grządkę, choć część grządek schła.

### Wygląd
12. Komunikaty na tle mchu są słabo czytelne.
13. Napisy HUD przebijają przez okna pauzy, opcji i zielnika.
14. Napis „Seed” na starcie wygląda jak pozostałość robocza.

### Wydajność
15. Woda i obiekty nowego kawałka terenu liczą się w jednej klatce (33–40 ms), co daje przycięcie przy chodzeniu.
16. Kępki rysują się od nowa co klatkę, także te daleko poza ekranem.

## 3. Plan

| Etap | Punkty | Zrobione, gdy |
|---|---|---|
| A. Bezpieczeństwo gracza | 1–4, 10 | R nic nie robi; z kulki zawsze da się wyjść; sen w norce kończy się w norce; deszcz pada tylko według pogody; przebita przeszkoda przeżywa zapis |
| B. Odczucie | 5, 6, 7, 9 | pasek starcza na około 80 s dnia; ścieżka powstaje po 3 dniach i ją widać; kamera wyprzedza ruch bez drżenia |
| C. Prowadzenie gracza | 8, 11 | każda podpowiedź raz, w chwili gdy jest potrzebna |
| D. Wygląd | 12, 13, 14 | tekst ma podkład, okna zakrywają HUD |
| E. Płynność | 15, 16 | przy chodzeniu żadna klatka ponad 16,7 ms |

## 4. Wynik po wdrożeniu

Wszystkie punkty 1–16 są w grze. Pilnuje ich test `VerifyPolish`.

| Pomiar | Przed | Po |
|---|---|---|
| Najgorsza klatka przy chodzeniu | 46 ms | 12 ms |
| Klatki ponad 16,7 ms przy chodzeniu (z 900) | 4 | 0 |
| Pełny pasek wilgoci w wilgotnym dniu | 55 s | 80 s |
| Wyschnięcia bota, 4 mapy po jednym dniu | 4 | 1 |
| Kęsy bota dziennie | 10–14 | 8–15 |
| Cała paczka testów | ok. 10 min | ok. 3 min |

Do oceny ręką: czy wilgoć nie jest teraz zbyt łagodna, jak daleko kamera wyprzedza ruch i czy ślad ścieżki jest dość widoczny. Liczby są w `FeelTuning.gd`: `air_drain_rate`, `camera_look`, `camera_look_speed`.

## 5. Płynność, runda druga (120 klatek)

Cel: gra projektowana pod **120 klatek na sekundę** (8,3 ms na klatkę), minimum 60. Ustawienie „Frame rate” w opcjach: Monitor (domyślnie, powyżej 170 Hz co drugie odświeżenie), 120 albo 60.

| Praca procesora na klatkę, `PerfBench` bez karty graficznej | Przed (60 kl./s) | Po (120 kl./s) |
|---|---|---|
| Wczytanie świata | 2708 ms | ok. 1300 ms |
| Chodzenie: średnio / najgorsza | 3,5 / 16,3 ms | 2,1 / 7,8 ms |
| Kopanie: najgorsza | – | 8,3 ms |
| Późna gra: najgorsza | 14,5 ms | 7,7 ms |
| Krok wody | 2,9 ms | 2,2 ms |

- Budowa terenu jest pocięta na kawałki po ok. 1,2 ms i omija klatki, w których liczy się woda. Świat z tego samego ziarna jest identyczny jak przed zmianą (porównane skróty dla dwóch ziaren).
- **Płynny ruch** (`SmoothView.gd`): kamera i postać przesuwają się o ułamki piksela, a grafika zostaje pikselowa. Da się wyłączyć („Smooth motion”).
- Animacje liczą się w każdej klatce z czasu, nie z listy klatek, więc przy 120 klatkach są gładsze bez rysowania nowych obrazków. Skokowo zostały celowo: tło paralaksy (całe piksele), mrugające piksele i kursor pędzla (siatka świata).

Nie sprawdzono: prawdziwej karty graficznej, telefonu, Steam Decka ani przeglądarki.

## 6. Poza zakresem

- **Telefony i sterowanie dotykiem.** Gra nie ma przycisków dotykowych. To osobne zadanie i decyzja gracza.
- **Muzyka i tło dźwiękowe.** Pliki powstają osobno według `AUDIO_SPEC.md`.
- **Wydajność w przeglądarce, plik Windows i prawdziwy pad.** Nie da się ich sprawdzić w tym środowisku.
