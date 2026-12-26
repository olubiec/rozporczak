# Plan: linienie i wylinka (wdrożone: `MoltState`, `Exuvia`)

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

## Dlaczego wylinka wygląda jak klon

`Player._spawn_peeling_skin()` i `BurrowColony._spawn_exuvia()` biorą klatkę 0 ze starego arkusza
`tardigrade_sheet.png`, rozjaśniają ją i robią półprzezroczystą. To cały niesporczak (z oczami, nogami i tym samym
obrysem), tylko blady. Do tego stary arkusz nie pasuje do obecnej, rysowanej w locie postaci.

## Jak ma wyglądać wylinka

Pusty, pognieciony oskórek, którego nie da się pomylić z żywym zwierzęciem:

- tylko cienki kontur 1 px i kilka fałd, środek prawie przezroczysty;
- bez oczu, pyska i brzucha; z przodu rozcięcie, którym niesporczak wyszedł;
- oklapnięty do ok. 60% wysokości, leży na podłożu (dopasowany do jego kształtu);
- puste rurki nóg z pazurkami (prawdziwe niesporczaki zostawiają w wylince także pazurki);
- jaja widoczne w środku jak teraz;
- z czasem coraz bledszy i bardziej pomarszczony (starsze wylinki).

Wylinka powstaje z tego samego obrysu, co żywe ciało (`TardigradeBody`), więc po zmianie grafiki postaci
pasuje sama. Nie potrzebuje nowych plików graficznych.

## Animacja (ok. 4 s, da się pominąć przytrzymaniem przycisku po pierwszym razie)

| Krok | Czas | Co widać | Dźwięk i pad |
|---|---|---|---|
| 1. Zacisze | 0,6 s | kamera podjeżdża, świat przygasa, niesporczak przysiada | cichnie otoczenie |
| 2. Sztywnienie | 0,8 s | nogi się podkurczają, skóra matowieje, lekkie dreszcze | niskie pulsowanie, słabe wibracje |
| 3. Pęknięcie | 0,3 s | jasna szpara nad głową, krótkie zatrzymanie klatki | trzask, mocniejsza wibracja |
| 4. Wychodzenie | 1,4 s | głowa, potem para po parze nóg; nowe ciało trochę jaśniejsze i ciaśniejsze, rozpręża się | miękkie mlaśnięcia przy każdej parze |
| 5. Oskórek opada | 0,5 s | pusta skóra zapada się i układa na ziemi, wsuwają się do niej jaja | szelest |
| 6. Otrząśnięcie | 0,4 s | nowy niesporczak otrzepuje się, pojawia się nazwa cechy | dzwonek |

Nowa cecha jest od razu widoczna: większy brzuch rośnie w kroku 4, grubsza kutykula błyska, sztylety wysuwają
się na próbę, biolumen zapala się na końcu.

## Kolejność prac

1. **Nowa wylinka** (statyczna, w norce i przy linieniu). Tu oceniasz wygląd, zanim powstanie ruch.
2. **Kroki 2–5** jako nowy stan `MoltState` i tryb `molt` w `TardigradeSprite`; sterowanie zablokowane.
3. **Kamera, dźwięki, wibracje, pomijanie, efekty cech.**

Liczby (czasy, przezroczystość) idą do `data/tuning/feel.tres`. Testy: linienie kończy się w stanie `Crawl`,
wylinka zostaje w norce, pominięcie daje ten sam wynik w grze, pauza w trakcie niczego nie psuje.

## Do decyzji

- Czy 4 s to nie za długo?
- Czy stare wylinki mają znikać (jak teraz: najwyżej 4), czy zostawać jako zapis postępu?
