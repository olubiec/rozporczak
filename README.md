# Project: Tardigrade (tytuł roboczy: Kępka)

Przytulna gra eksploracyjno-survivalowa 2D (side-view) w niskiej, grubopikselowej rozdzielczości (`320x180`), osadzona w mikroskali wewnątrz dzikiej kępki mchu. Wcielasz się w pękatego, bursztynowego niesporczaka, który przemierza naturalne, kręte jamy i korzenie, urządza ukrytą pod korzeniem norkę i musi przetrwać cykle suszy, wykorzystując prawdziwą biologię tego gatunku.

## Filary projektu
- **Przyjazny, niski pixel art (`320x180`):** Grubsze piksele sprawiają, że anatomicznie wierny niesporczak (brak oczu, rurkowaty aparat gębowy, 4 pary grubych łapek z tylną parą skierowaną do tyłu) wygląda przytulnie, „misiowo” i czytelnie — nigdy robakowo ani odpychająco.
- **Dzika, częściowo niedostępna natura bez kwadratów:** Przekrój kępki mchu zbudowany wyłącznie na krzywych i wielokątach (`OrganicMass`), z wielowarstwową głębią ślepych szczelin, zwisających korzonków i rozmytych liści na pierwszym planie — zero kwadratowych kafli i ludzkich konstrukcji.
- **Prawdziwa biologia jako mechanika:** Poziom nawilżenia jako warunek sprawnego ruchu, zwijanie się w beczułkę (`TUN`) na czas przed suszą, timelapse w stanie uśpienia, ryzyko porwania przez wiatr na otwartej koronie oraz realistyczne „chodzenie w wodzie”.
- **Miękki survival (cozy, bez frustracji):** Spóźnienie ze zwinięciem wywołuje szok osmotyczny zamiast końca gry, a porwanie przez wiatr tworzy naturalną przygodę — wracasz po śladzie do starej norki albo zakładasz nowy dom w nieznanym rejonie kępki.

## Stack technologiczny
- **Silnik:** Godot 4.3+ (GDScript)
- **Grafika 2D:** Aseprite (źródła `.aseprite` w `32x32 px` + eksport PNG do `assets/sprites/`)
- **Język projektu:** dokumentacja po polsku (`docs/`), kod, sceny i zasoby po angielsku (`src/`, `assets/`).

## Dokumentacja projektu
- [`docs/GDD.md`](docs/GDD.md) — pełny projekt mechanik, biologii, pogody, ruchu i pętli rozgrywki.
- [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) — rozdzielczość `320x180`, 6-kolorowa paleta bursztynu, anatomia sprajtu `32x32 px`, organiczne środowisko i mikro-HUD ze starego drewna.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — ustawienia Godot 4, generator organicznego terenu `OrganicMass`, warstwy kolizji, autoloady i maszyna stanów gracza.
- [`docs/MVP_ROADMAP.md`](docs/MVP_ROADMAP.md) — kamienie milowe M1–M4 i lista świadomych cięć.

## Sterowanie (MVP)
| Akcja | Klawisz | Opis |
| :--- | :--- | :--- |
| Pełzanie / Chód w wodzie | `A` / `D` (+ `W` / `S` w wodzie) | Powolne pełzanie po falujących korzeniach i stokach; w kieszeniach wody ruch w 360° |
| Sztylety / Interakcja | `E` lub `LPM` | Wysunięcie sztyletów gębowych: zbieranie zasobów, kruszenie miękkich zatorów, sadzenie w bazie |
| Zwijanie w beczułkę | Przytrzymanie `Space` lub `Shift` (1.5 s) | Przejście w kryptobiozę (`TUN`) przed suszą lub w celu przeczekania |
| Zmysł powrotu (puls) | `Q` | Krótki impuls wskazujący kierunek do aktywnej norki |
