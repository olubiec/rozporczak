# Project: Tardigrade (tytuł roboczy: Kępka)

Przytulna gra eksploracyjno-survivalowa 2D w rzucie z góry 3/4 (w klimacie *Core Keeper* i *Stardew Valley*), osadzona w mikroskali — wewnątrz gęstej, ciasnej sieci tuneli i jam w pojedynczej kępce mchu. Wcielasz się w bursztynowego niesporczaka, który eksploruje splątane korytarze z ziemi, gałązek i korzeni, urządza ciepłą, bogatą w drewniane detale norkę i przetrwa cykle suszy, wykorzystując prawdziwą biologię tego gatunku.

## Filary projektu
- **Ciasny, żywy mikroświat w 3/4:** Gęste tunele z ziemi, korzeni, kory i zwisającego mchu, rozświetlane plamami słońca, świecącymi grzybami i ciepłymi lampami z kloszami.
- **Prawdziwa biologia jako mechanika:** Poziom nawilżenia jako warunek sprawnego ruchu, zwijanie się w beczułkę (`TUN`) na czas przed suszą, timelapse w stanie uśpienia oraz ryzyko porwania przez wiatr na otwartej koronie mchu.
- **Miękki survival (cozy, bez frustracji):** Spóźnienie ze zwinięciem nie kasuje gry (szok osmotyczny), a porwanie przez wiatr tworzy naturalną przygodę — wracasz po śladzie do starej norki albo urządzasz nowy dom w nieznanym rejonie kępki.
- **Estetyka „Mikro-Chaty Przyrodnika”:** Miękki, bogaty w detale pixel art (`480x270`) łączący naturalny mrok ciasnych jam z ciepłem starego drewna, rzeźbionych mebli, lamp z kloszami i rzemieślniczego interfejsu.

## Stack technologiczny
- **Silnik:** Godot 4.3+ (GDScript)
- **Grafika 2D:** Aseprite (źródła `.aseprite` + eksport PNG do `assets/sprites/`)
- **Język projektu:** dokumentacja po polsku (`docs/`), kod, sceny i zasoby po angielsku (`src/`, `assets/`).

## Dokumentacja projektu
- [`docs/GDD.md`](docs/GDD.md) — pełny projekt mechanik, biologii, pogody, warstw kępki mchu i pętli rozgrywki.
- [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) — wytyczne pixel artu 3/4, przebudowany projekt niesporczaka (Aseprite), paleta barw, wystrój bazy (stare drewno, lampy) oraz styl menu/HUD.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — ustawienia Godot 4 (`MOTION_MODE_FLOATING`, `Y-Sort`), struktura katalogów, autoloady, sygnały i maszyna stanów gracza.
- [`docs/MVP_ROADMAP.md`](docs/MVP_ROADMAP.md) — plan wdrożenia grywalnego MVP (kamienie milowe M1–M4) i lista świadomych cięć.

## Sterowanie (MVP)
| Akcja | Klawisz | Opis |
| :--- | :--- | :--- |
| Ruch / Pływanie | `W` `A` `S` `D` lub Strzałki | Swobodne poruszanie w 8 kierunkach po tunelach i płynne pływanie w kieszeniach wody |
| Sztylety / Interakcja | `E` lub `LPM` | Nakłuwanie komórek, zbieranie zasobów, kruszenie miękkich zatorów, sadzenie i interakcja z bazą |
| Zwijanie w beczułkę | Przytrzymanie `Space` lub `Shift` (1.5 s) | Przejście w stan kryptobiozy (`TUN`) przed suszą lub w celu przeczekania |
| Zmysł powrotu (puls) | `Q` | Krótki impuls kierunkowy wskazujący drogę do aktywnej norki |
