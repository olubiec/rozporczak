# Project: Tardigrade (tytuł roboczy: Kępka)

Przytulna gra eksploracyjno-survivalowa 2D (side-view) osadzona w mikroskali, wewnątrz pojedynczej kępki mchu. Wcielasz się w niesporczaka, który przemierza plątaninę łodyg i kieszeni wodnych, zbiera mikro-zasoby, urządza wilgotną norkę i musi przetrwać cykle suszy, wykorzystując prawdziwą biologię tego gatunku (anhydrobiozę, witryfikację, sztylety gębowe).

## Filary projektu
- **Prawdziwa biologia jako mechanika:** woda jako warunek ruchu, zwijanie się w beczułkę (`TUN`) na czas przed suszą, timelapse w stanie uśpienia oraz ryzyko porwania przez wiatr na otwartej przestrzeni.
- **Jedna gęsta, połączona mapa:** pionowy przekrój przez kępkę mchu — od mrocznego, wilgotnego podłoża, przez bezpieczną gęstwinę łodyg, po nasłonecznioną, wysuszającą koronę.
- **Miękki survival (cozy, bez frustracji):** spóźnienie ze zwinięciem nie kasuje gry, a porwanie przez wiatr tworzy naturalną przygodę — wracasz po śladzie do starej norki albo zakładasz nową bazę w nieznanym rejonie.
- **Estetyka mikroskopowego pixel artu:** czytelny pixel art 2D (`480x270`) wzbogacony o głębię ostrości, snopy światła, półprzezroczystą wodę i unoszące się pyłki.

## Stack technologiczny
- **Silnik:** Godot 4.3+ (GDScript)
- **Grafika 2D:** Aseprite (źródła `.aseprite` + eksport PNG do `assets/sprites/`)
- **Język projektu:** dokumentacja po polsku (`docs/`), kod, sceny i zasoby po angielsku (`src/`, `assets/`).

## Dokumentacja projektu
- [`docs/GDD.md`](docs/GDD.md) — pełny projekt mechanik, biologii, pogody i pętli rozgrywki.
- [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md) — rozdzielczość, paleta bursztynowo-mszysta, rozmiary sprajtów, warstwy i shadery.
- [`docs/TARDIGRADE_BIOLOGY_AND_ANIMATION.md`](docs/TARDIGRADE_BIOLOGY_AND_ANIMATION.md) — pełna dokumentacja biologii, morfologii, biomechaniki ruchu, zachowań i klatkowej specyfikacji animacji niesporczaka.
- [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) — struktura folderów, autoloady, sygnały, maszyna stanów gracza i ustawienia Godot 4.
- [`docs/MVP_ROADMAP.md`](docs/MVP_ROADMAP.md) — plan wdrożenia grywalnego MVP (kamienie milowe M1–M4) i lista świadomych cięć.

## Sterowanie (MVP)
| Akcja | Klawisz | Opis |
| :--- | :--- | :--- |
| Ruch / Pływanie | `A` / `D` (+ `W` / `S` w wodzie i na łodygach) | Pełzanie po podłożu, wspinaczka po pionowych łodygach, pływanie 360° w kroplach wody |
| Sztylety / Interakcja | `E` lub `LPM` | Nakłuwanie komórek, zbieranie zasobów, przebijanie miękkich barier, sadzenie w bazie |
| Zwijanie w beczułkę | Przytrzymanie `Space` lub `Shift` (1.5 s) | Przejście w stan kryptobiozy (`TUN`) przed suszą lub w celu przeczekania |
| Zmysł powrotu (puls) | `Q` | Krótki impuls wskazujący kierunek do aktywnej bazy |
