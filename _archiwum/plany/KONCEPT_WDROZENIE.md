# Koncept a gra: czego brakowało i jak to ma działać

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

Porównanie [`VISION.md`](../../docs/VISION.md), [`SPEC.md`](../../docs/SPEC.md) i [`TASKS.md`](../../docs/TASKS.md) z kodem. Tam, gdzie SPEC i gra
się rozeszły (linienie, jaja, kęsy zamiast µg), wygrywa nowsza decyzja gracza i ten dokument.

## Co jest, a czego nie ma

| Z konceptu | Stan przed | Teraz |
|---|---|---|
| Glony: skubanie, zalążek, sadzenie (SPEC §6) | tylko jednorazowe kęsy | wdrożone, §1 |
| Pogoda dnia: deszcz / rosa / wiatr (§8, W10) | brak, deszcz nie dolewał wody | wdrożone, §2 |
| Mapa z mgłą i znacznikami (§12) | brak | wdrożone, §3 |
| 3 uśpione beczułki i domownicy (§10, §11) | brak | wdrożone, §4 |
| Warstwa wrażeń: dźwięk, okruchy, wibracje | brak | wdrożone, §5 |
| Wylinka i animacja linienia ([plan](MOLT_ANIMATION.md)) | blada kopia postaci | wdrożone, §6 |
| Wynik roku po Wielkiej Suszy (§13) | jeden napis | wdrożone, §7 |
| Stemple komór ze skorupą (W7, AG-09) | brak | **niewdrożone**: wymaga zmian w generatorze |
| Przypisywanie klawiszy, sloty zapisu, eksport, muzyka | brak | **niewdrożone** |
| Nowe grafiki i pliki dźwięków (AG-17, AG-18) | brak | **niewdrożone**, na razie rysowane i syntezowane w kodzie |

Liczby (tempo wzrostu, ilość wody z pogody, koszty beczułek) są w `data/tuning` i nie były jeszcze sprawdzone
w normalnej grze.

## 1. Glony i farma

**Wrażenie:** skubanie ma być powolne i przyjemne, jak chrupanie, a posadzona kępka ma być „moja”. Strata kępki
przez suszę ma boleć trochę i od razu podpowiadać, co zrobić inaczej.

- Dzika kępka: kłębek nitek, 1–2 kęsy i zalążek. Przytrzymaj **interakcję**: co 0,5 s kęs, nitki ciągną się do pyska,
  kępka przysiada i maleje, chrupnięcie jest za każdym kęsem trochę wyższe. Puszczenie nie daje pół kęsa.
  **Dźgnięcie** bierze jeden kęs od razu.
- Zalążek (ostatni kęs) świeci i zatrzymuje skubanie. Do wyboru: przytrzymać jeszcze raz (zjesz, dzika kępka
  nie wróci), **dźgnąć** (bierzesz go w pyszczek) albo odejść (odrośnie).
- W pyszczku mieści się jeden. Niesiony zalążek widać przy głowie, bujający się w rytm kroków.
- Sadzenie: interakcja na miękkim torfie, nie bliżej niż 16 px od innej kępki i nie pod wodą. Odmowa mówi dlaczego.
- Posadzona rośnie do 4 kęsów po jednej wilgotnej dobie, każda kolejna wilgotna z rzędu daje +1 (do 6).
  Po 2 suchych dobach obumiera. Wilgotna błyszczy kroplami, sucha szarzeje i pęka.
- Wilgoć = woda w promieniu 2 komórek w ciągu doby. Dlatego kanały i tamy zaczynają mieć sens.
- Dzika odrasta po 3 dobach, przy wodzie po 2.

## 2. Pogoda dnia

**Wrażenie:** rano jedno spojrzenie mówi, jaki to będzie dzień: „dziś leje, nawadniam”, „dziś wiatr, pilnuję misy”.

- Deszcz (40%), rosa (40%), wiatr (20%). Doba 1 to deszcz, doba 2 rosa, najwyżej 2 doby bez deszczu z rzędu.
  Losowanie z seeda i numeru doby, więc wczytanie nic nie przelosuje.
- Deszcz i rosa naprawdę dolewają wodę do świata (krople przez 12 s). Wiatr: mało wody i parowanie ×1,5.

## 3. Mapa

**Wrażenie:** rozłożona kartka z kory. Planuję na niej drogę i widzę, co moje grządki robią beze mnie.

- **M** / pad **Select**. Czas stoi. Krzyżak lub gałka przesuwa, interakcja stawia znacznik, dźgnięcie zmienia
  przybliżenie. Odsłania się tylko to, gdzie byłeś.
- Widać: teren wg materiału, wodę, dom i norki, kępki (kropla = wilgotna, rysa = sucha), beczułki, znaczniki,
  pogodę dnia i przybliżony czas drogi do domu.

## 4. Beczułki i domownicy

**Wrażenie:** znajdujesz wyschnięty, pomarszczony kłębek. Nie wiadomo co to, dopóki nie zrobi się mokro. Obudzenie
to największa nagroda w grze: dźwięk, światło, nowy ktoś w domu.

| Beczułka | Gdzie | Czego chce | Nagroda | Bonus domownika (gdy najedzony) |
|---|---|---|---|---|
| Kropla | blisko domu | woda wokół przez 3 s | kopanie filcu | udźwig 24 → 36 |
| Mszarka | głębiej | 20 jedzenia ze spiżarni (można na raty) | lepiony torf jest szczelny | kępki wytrzymują 3 suche doby |
| Świetlik | daleko | żywa, wilgotna kępka tuż obok | szybka podróż z mapy | świeci i pokazuje jedzenie na mapie |

- Podpowiedź przy beczułce mówi **czego** brakuje, nigdy gdzie to znaleźć.
- Domownik je 1 kęs co dobę. Głodny śpi i nie daje bonusu, nagroda stała zostaje. Nikt nie umiera (W11).

## 5. Warstwa wrażeń

Każda czynność odpowiada w tej samej klatce: dźwięk (syntezowany, z losową wysokością ±6%), okruchy w kolorze
materiału, drganie kamery i pada tylko przy rzeczach dużych (przebicie tamy, przebudzenie beczułki, linienie,
Wielka Susza). Odmowa ma zawsze ten sam krótki dźwięk „nie”. Wibracje i drgania da się wyłączyć w opcjach.

## 6. Linienie

Jak w [`MOLT_ANIMATION.md`](MOLT_ANIMATION.md): przysiad, sztywnienie, pęknięcie, wyjście ze starej skóry, pusty
oskórek opada i dostaje jaja, otrząśnięcie. Ok. 4 s, od drugiego razu można pominąć przytrzymaniem interakcji.

## 7. Wynik roku

Po każdej Wielkiej Suszy kartka: ile kępek przetrwało, ilu domowników, kolonia, ile wody stoi. Potem „graj dalej”.
Bez kary poza samym wynikiem.
