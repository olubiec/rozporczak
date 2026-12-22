# Koncept interfejsu: „Próchno”

**Status: propozycja, niewdrożona.** W grze nadal działa zestaw z `ART_BIBLE.md` §5. Po akceptacji ten dokument zastąpi tamten paragraf.

![Plansza](concept/ui_prochno_plansza.png)

Interfejs jest z drewna, na którym rośnie nasz mech, widzianego z bliska przez niesporczaka. Nie z desek stolarza: nic nie jest piłowane, zbijane ani toczone.

## Co zostaje z pierwszego drewnianego HUD-u, a co się zmienia

| Było | Jest | Dlaczego |
|---|---|---|
| prosta deska | oderwana drzazga: krzywe brzegi, jasny przełom na końcach | brak kątów prostych, jak w świecie |
| mosiężne nity | krople żywicy | ten sam ciepły akcent, ale z drzewa |
| szklana fiolka | dziupla w pniaku, w której stoi woda | bez rzeczy w ludzkiej skali |
| medalion pogody | plaster gałązki | słój staje się zegarem |
| ramka menu | dziupla: kora dookoła, ciemne wnętrze | tekst leży na spokojnym tle |

## Elementy

- **Wilgoć:** poziom wody w pniaku. Trzy jamki z boku to podziałka 25/50/75%.
- **Pogoda:** zewnętrzny słój świeci tyle, ile fazy zostało. W rdzeniu kropla albo słońce.
- **Brzuch:** gałązka z dziuplami po sękach, jedna dziupla = jeden kęs.
- **Przycisk:** osobna drzazga, każda trochę inna. Wiszą na strzępkach grzybni.
- **Zaznaczenie:** drzazga przesiąka żywicą i świeci. **Niedostępne:** szara, wyschnięta.
- **Suwak:** rowek wypełniony żywicą, uchwyt to plasterek gałązki.
- **Przełącznik:** ziarno leży w lewej (wyłączone) albo prawej (włączone) dziupli.
- **Poziom cechy:** krople żywicy w dziurkach po korniku.

## Drewno reaguje na pogodę

Mokro: ciemne drewno, zielony mech. Susza: drewno szarzeje, mech rudzieje, a przy wilgoci poniżej 30% pniak pęka. Kolor nie jest jedynym sygnałem: zmienia się też ikona, napis i poziom wody.

## Zasady

1. Mech tylko na górnych krawędziach, kępkami. Nigdy na tekście.
2. Żywica (bursztyn) znaczy tylko „wybrane” albo „zdobyte”. Pojedyncze krople w rogach ramek to jedyna ozdoba.
3. Drewno UI jest przygaszone i ma ciemny obrys, żeby nie mylić go z nasyconym rdzawym filcem w świecie.
4. HUD nie rośnie: zajmuje podobne miejsce co obecny.

Paleta (mokre): `#0B0709` `#1E1214` `#3A2322` `#5A382C` `#7E5239` `#AB7A4C` `#DCB377`. Żywica: `#86400F` `#B9661A` `#E8962F` `#FFC860`.

## Do przemyślenia przy wdrożeniu

- Zwykły 9-patch powtarza brzeg, więc duże ramki trzeba wygenerować osobno na każdy ekran, a drzazgi w 3–4 wariantach.
- Ikony i układ z obecnego zestawu zostają, zmienia się materiał.
- Mokry i suchy wariant to dwa zestawy tekstur albo jeden shader z podmianą palety (tańsze i płynne przejście).

Makiety robi `tools/generators/build_ui_wood_concept.py` na prawdziwych kadrach z gry.
