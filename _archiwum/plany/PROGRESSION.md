# Długość i trudność gry: analiza i wdrożenie

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

**Stan:** wybrane 2–3 godziny i wdrożone. Czasów jeszcze nie potwierdził playtest.

## Co weszło

- Zapis gry (`src/systems/SaveGame.gd`): jeden slot, autozapis po deszczu, linieniu i oddaniu jedzenia do norki oraz przy
  wyjściu do tytułu i zamknięciu okna. Tytuł pokazuje „Continue” i „New moss”.
- 6 linień. Koszt = jedzenie stadium + koszt cechy. Liczby: `EconomyTuning.molt_stages`.
- Doba 300 s (jak w SPEC), więc Wielkie Susze wypadają ok. 40, 90 i 150 minuty.
- Cele czasowe stadiów II–VII: ok. 5, 15, 25, 45, 90 i 150 min.
- Jaja od V stadium, młode zbierają po 2 dobach i tylko co drugą dobę.
- Dzikie jedzenie odrasta po 3 dobach.
- Wysychanie drenuje 1,4×, Susza 4×, Wielka Susza 6× (poprzednio 2/5/7 przy krótszych fazach).
- Czas każdego linienia trafia do konsoli (`[Progress] ...`) i do zapisu.

**Nie weszło:** mniej jedzenia tuż przy norce (z propozycji „Trudność”).

Poniżej analiza stanu sprzed zmian i pierwotna propozycja.

## Jak jest teraz (z kodu)

| Co | Wartość | Skutek |
|---|---|---|
| Doba | 70 + 25 + 22 = 117 s (`WeatherManager.PHASE_DURATIONS`, na sztywno) | SPEC mówi o 300 s |
| Koszt pierwszego linienia | 2–3 kęsy, brzuch mieści 3 | jedna wyprawa |
| Jaja | zawsze 2, przy każdym linieniu, od pierwszego | młode w kilka minut (szacunek, nie pomiar) |
| Liczba linień | 11 (tyle jest poziomów cech), razem 51 kęsów | całe drzewko to kilkanaście wypraw |
| Młode | każde przynosi 1 kęs po każdym deszczu | 10 młodych = 10 darmowych kęsów na dobę, gra gra się sama |
| Dzikie jedzenie | odrasta w całości po każdym deszczu (`wild_regrow_days = 3` nie jest używane) | brak powodu, by iść dalej |
| Wielka Susza | po 8 deszczach, potem co 10, 12… | pierwsza po ok. 16 min |
| Zapis | brak | dłuższej gry nie da się przerwać i wznowić |

## Propozycja

**Cel:** pierwsze młode po 45–60 min, całość 2–3 godziny. Doba ok. 4 min.

Linień jest **6 zamiast 11**. Cech nadal jest 11 poziomów, więc nie da się mieć wszystkiego i wybór coś znaczy.
Każde stadium wymaga jedzenia **i** czegoś, czego nie da się nazbierać przy norce.

| Stadium | Wymaga (poza cechą) | Jaja | Orientacyjnie |
|---|---|---|---|
| I (start) | | | 0 min |
| II | 8 glonów, 1 przeżyta doba | 0 | 8 min |
| III | 10 glonów i 6 pyłku z Korony | 0 | 15 min |
| IV | 8 okrzemek z Podłoża (trzeba zejść głęboko) | 0 | 25 min |
| V (dojrzałość) | przeżyta 1. Wielka Susza, zarodniki z cyst | 1 | 45 min |
| VI | przeżyta 2. Wielka Susza | 2–3 | 75 min |
| VII | przeżyta 3. Wielka Susza | 3–4 | 2 h |

Liczba jaj zależy od kondycji: +1 przy zapasie w spiżarni, −1, gdy od ostatniego linienia było odwodnienie.

**Młode przestają być darmową fabryką:**
- dorastają 2 doby, zanim zaczną zbierać;
- przynoszą 1 kęs co drugą dobę na osobnika;
- w Wielką Suszę jedzą jak teraz, więc duża kolonia bez zapasów ginie.

**Trudność:**
- dzikie jedzenie odrasta po 3 dobach, przy norce jest go mało;
- kolejne sezony: mocniejsze wysychanie (jest) i rzadsze jedzenie blisko domu;
- kara zostaje miękka (LOOPS W11): tracisz brzuch i czas, nie postęp.

## Kolejność prac

1. **Zapis gry.** Bez niego 2–3 godziny nie mają sensu.
2. Stadia, wymagania i jaja (`GameState`, ekran norki pokazuje, czego brakuje). Liczby w `data/tuning`, doba też.
3. Odrastanie jedzenia i balans młodych.
4. Dziennik czasu (kiedy padło każde stadium) i strojenie po Twoim teście.

Czasy w tabeli to cele, nie pomiary. Sprawdzi je dopiero gra.
