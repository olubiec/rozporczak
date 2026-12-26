# Gra we dwoje: prototyp i ocena

Stan: działający prototyp. Sprawdziły go testy automatyczne, **nie grały w niego jeszcze dwie osoby**.

## Czy to ma sens?

**Tak, jako wspólna opieka nad jedną kępką.** Rdzeń gry (kopanie, prowadzenie wody, skubanie, powrót do norki) dzieli się na role bez zmiany zasad.

Co działa na korzyść:

- **Podział pracy jest naturalny.** Jeden kopie rynnę, drugi stoi przy grządce. Jeden schodzi po okrzemki, drugi pilnuje wody.
- **Wspólny cel.** Jedna spiżarnia, jedna kolonia i wspólne linienie. Nie ma o co się ścigać.
- **Zmierzch robi się wspólną chwilą.** Noc mija dopiero, gdy obaj zwiną się w norce.

Co jest ryzykowne:

- **Samotność i cisza są częścią nastroju.** We dwoje gra jest weselsza, ale mniej kontemplacyjna. Dlatego to dodatek, a tryb solo zostaje wzorcem.
- **Wspólny ekran kusi, żeby się rozejść.** Kępka jest szeroka, więc ekran często będzie podzielony, a połowa to tylko 160×180 pikseli.
- **Praca idzie szybciej.** Dwa brzuchy to dwa razy więcej jedzenia. Noc kosztuje więc podwójnie, ale linienia i grządki nie są przestrojone.
- **Brakuje rzeczy, które da się zrobić tylko razem.** Bez nich druga osoba pomaga, ale nie jest potrzebna.

**Rekomendacja:** najpierw jeden ekran, potem sieć lokalna. Serwer dedykowany i gra przez internet nie mają teraz uzasadnienia.

## Jak zagrać

Pauza → **Two players**:

- **Same screen**: pierwszy gracz ma klawiaturę i mysz, drugi ostatnio podłączony pad. Bez pada opcja się nie pokazuje.
- **Host on LAN**: otwiera Twój świat, a menu pokazuje adres.
- **Join on LAN**: lista gier w sieci. Twój własny zapis zostaje nietknięty.

Porty: UDP 24690 (gra) i 24691 (szukanie). Zapora systemu może o nie zapytać.

## Co jest wspólne

| Wspólne | Osobne |
|---|---|
| teren, woda, pogoda, noc | ruch, wilgoć, ładunek na grzbiecie |
| spiżarnia, kolonia, grządki, beczułki | brzuch, zalążek w pyszczku |
| cechy i linienie (linieją obaj) | mapa i podpowiedzi (w sieci) |

## Jak to działa

- `Coop.gd` prowadzi tryb (`SOLO`, `LOCAL`, `HOST`, `GUEST`), a `PlayerControls.gd` rozdziela urządzenia.
- `SmoothView.gd` rysuje wspólny kadr, a przy większej odległości dwa. Liczby są w `data/tuning/coop.tres` i `CoopTuning.gd`.
- `WaterSim.set_foci()` liczy wodę w dwóch obszarach, w różnych klatkach.
- `LanLink.gd`: gospodarz decyduje o świecie, a każdy sam porusza swoją postacią, więc własny ruch nie ma opóźnienia. Gość dostaje świat raz, a potem zmiany. Skróty terenu i próbki wody naprawiają różnice.

## Co sprawdzono

- `VerifyCoop`: sterowanie, brzuchy, podział ekranu, woda w dwóch miejscach, wspólna noc, odejście gracza.
- `VerifyLan`: dwa procesy na jednym komputerze. Szukanie gry, dołączenie, ruch, kopanie w obie strony, naprawa zgubionej zmiany, skubanie, spiżarnia, sen, woda, rozłączenie.
- Czas procesora na klatkę, bez rysowania: solo średnio 2,6 ms, we dwoje razem 5,0 ms, z podziałem 5,4–5,7 ms. Najgorsza klatka 12 ms, czyli 60 klatek jest bezpieczne, a 120 nie zawsze.

Nie sprawdzono: prawdziwego pada, dwóch komputerów i Wi-Fi z opóźnieniem lub stratami, karty graficznej przy podzielonym ekranie.

## Znane ograniczenia

- Pełny HUD, mapa, muzyka i kompas są dla pierwszego gracza. Drugi ma mały wskaźnik wilgoci i brzucha.
- Podpowiedzi przycisków przełączają się między klawiaturą a padem, gdy obaj grają naraz.
- Zawartość brzucha drugiego gracza nie trafia do zapisu. Przy odejściu ląduje w spiżarni, ile się zmieści.
- Przeglądarka: tylko jeden ekran. Sieć wymagałaby WebRTC albo WebSocket.
- W sieci grają dwie osoby, a gra nie ma hasła ani szyfrowania.

## Następne kroki

1. Zagrać 15 minut we dwoje na jednym ekranie. Pytanie: czy druga osoba ma co robić po pierwszym dniu?
2. Jeśli tak, dodać jedną rzecz tylko na dwoje, na przykład podsadzanie albo pchanie zwiniętego kolegi.
3. Przestroić koszty linienia dla dwóch osób w symulatorze ekonomii.
4. Dopiero potem próba na dwóch komputerach po Wi-Fi.
