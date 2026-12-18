# Art Bible — Low-Res Cozy Pixel Art (`320x180`) i Dzika Natura

## 1. Filozofia stylu: dlaczego niższa rozdzielczość (`320x180`)
Przy próbie rysowania niesporczaka w wysokiej rozdzielczości (`48x32` lub proceduralny rig wielosegmentowy) na pierwszy plan wychodzą mięsiste, robakowe detale. Obniżenie siatki gry do **`320x180 px`** i zamknięcie bohatera w zwartej, grubopikselowej ramce **`32x32 px`** (ciało ok. `28x17 px`) rozwiązuje ten problem u źródła:
- Niesporczak pozostaje **w 100% wierny biologii** (brak oczu, charakterystyczny okrągły ryjek, 4 pary grubych łapek z tylną skierowaną do tyłu), ale dzięki grubym pikselom jest **pulchny, misiowaty, ciepły i natychmiast sympatyczny**.
- Organiczne, nieregularne ściany z ziemi i mchu skwantowane do pikseli `320x180` nabierają spójnego, rzemieślniczego uroku.

---

## 2. Parametry techniczne (Godot 4 + Aseprite)
- **Rozdzielczość natywna viewportu:** `320 x 180 px` (16:9; czyste skalowanie całkowite: `x4` = 720p, `x6` = 1080p, `x8` = 1440p, `x12` = 4K).
- **Filtr tekstur:** `Nearest` (wszystkie sprajty i czcionki idealnie ostre na siatce `320x180`).
- **Płótno bohatera w Aseprite:** `32 x 32 px` (optyczne ciało niesporczaka ok. `28 x 17 px` — wyraźny, pękaty bohater zajmujący ok. 9% szerokości ekranu).
- **Zero kwadratowej siatki w terenie:** Teren nie używa `TileMapLayer` — budowany jest z wielokątów (`OrganicMass`) teksturowanych w World-Space na siatce pikseli `320x180`.

---

## 3. Wytyczne sprajtu niesporczaka (Aseprite, `32x32 px`)

Sprajt rysowany ręcznie w Aseprite (czysty, zwarty pixel art — **bez** proceduralnego, wiotkiego riga Verlet).

### Zasady anatomii i czytelności
1. **ZERO OCZU:** Brak jakichkolwiek kropek udających oczy.
2. **Wyraźny aparat gębowy („ryjek”):** Przód głowy łagodnie zwężony i zakończony okrągłym, rurkowatym otworem gębowym z ciemniejszym wnętrzem (`#421E12` / `#A64E22`) i jasną miodową krawędzią u góry (`#F5BE62`).
3. **Pękata, misiowata sylwetka (proporcje ok. `1.7:1`):** Gładko zaokrąglony, ciągły łuk grzbietu bez ostrych garbów gąsienicy. 4 miękkie segmenty zaznaczone **wyłącznie wewnątrz bryły** czystymi, 1-pikselowymi pionowymi liniami cienia (`#A64E22`).
4. **4 pary grubych, stożkowatych łapek + równe pazurki:**
   - 4 bliższe łapki w kolorze bazowym (`#DE8B35`), dalsze łapki cofnięte i zacienione (`#421E12` / ciemny brąz) pod brzuchem (bez żadnych obcych kolorowych pikseli w prześwitach między nogami!).
   - 3 przednie pary skierowane w dół/lekko w przód; **4. para (tylna) skierowana wyraźnie do tyłu** jako tylna kotwica.
   - Na samym dole każdej łapki 1–2 czyste kremowe piksele pazurków (`#FFF0C2`), wyraźnie odcięte od konturu.
5. **Półprzezroczyste wnętrze jako osobna warstwa:**
   - Główny sprajt ciała jest w 100% bursztynowy (bez namalowanej na stałe zielonej plamy).
   - Prześwit jelita (`GutTintSprite`) to oddzielny, mały półprzezroczysty owal PNG (krycie ok. `45–55%`, delikatnie „pod” linią fałdy segmentu) wyświetlany w środku tułowia i barwiony w Godocie zależnie od zjedzonego zasobu.

### Ścisła 6-kolorowa paleta bohatera (zero pośrednich półtonów i czystej czerni)
| Rola koloru | Hex | Zastosowanie |
| :--- | :--- | :--- |
| Kontur i głębokie cienie | `#421E12` | 1-pikselowy obrys zewnętrzny, dalsze łapki w cieniu, wnętrze ryjka |
| Cień bursztynu (fałdy) | `#A64E22` | Pionowe załamania segmentów, spód brzucha, zaokrąglenie ryjka |
| Bursztyn bazowy | `#DE8B35` | Cały korpus i bliższe łapki |
| Jasny miód (światło) | `#F5BE62` | Górna linia grzbietu i górna krawędź ryjka |
| Mleczne pazurki / połysk | `#FFF0C2` | Równe końcówki pazurków (1–2 px) i subtelny 2–3 px błysk na grzbiecie |
| Prześwit brzucha (osobna warstwa) | `#7EA84E` / `#FFE36E` | Miękka, półprzezroczysta plamka w centrum tułowia (glony / pyłek) |

### Zestaw animacji w Aseprite (`assets/sprites/player/`)
Wszystkie animacje eksportowane jako czyste PNG (`32x32 px` na klatkę, postać zwrócona w prawo, w lewo odbijana przez `flip_h`):
1. `idle.png` (4 klatki, 4 FPS) — spokojne „oddychanie” grzbietu o `1 px` + minimalne drgnięcie przedniego ryjka i przedniej łapki (efekt ślepego macania).
2. `crawl.png` (6 klatek, 7 FPS) — powolne, miśkowate drepczenie: naprzemienne unoszenie łapek o `1–2 px` + opadanie i lekkie kołysanie całego grzbietu o `1 px`.
3. `swim.png` (4 klatki, 6 FPS) — powolne, niezdarne wiosłowanie wszystkimi łapkami w zawieszeniu.
4. `pierce.png` (4 klatki, 12 FPS) — minimalne cofnięcie ciała i błysk dwóch jasnych (`#FFF0C2`) sztyletów gębowych wysuwających się z ryjka.
5. `curl_in.png` (6 klatek, rozłożone na `1.5 s`) — płynne wciąganie łapek pod brzuch, kurczenie korpusu w zwartą kulkę i matowienie barwy do głębszego bursztynu (`#9C5422` / `#6E3816`).
6. `tun_idle.png` (2 klatki, 2 FPS) — twarda, sympatyczna, pomarszczona bursztynowa beczułka (`~15x14 px`), obracana kodem podczas staczania.
7. `dehydrated.png` (3 klatki) — przyklapnięta, wysuszona postać po szoku osmotycznym.

---

## 4. Środowisko — dzika natura, światło i brak sztuczności

- **Paleta środowiska (chłodny półmrok vs ciepłe ogniska światła):**
  - Puste tło za światem (`default_clear_color`): `#080E0B`.
  - Chłodny półmrok w Gęstwinie (`CanvasModulate` w fazie `HUMID`): `#344A4C` — daje silny, przytulny kontrast z ciepłym bursztynem niesporczaka i lampionowych grzybków.
  - Przekrój torfu i korzeni (`OrganicMass`): `#131A14`, `#1F241B`, `#2E241C`, `#3F3024` (ciągła faktura World-Space, zero szachownicy i krawędzi kafli).
  - Mech obrastający górne krawędzie: `#2B5434`, `#4B8546`, `#82BA56`.
  - Korona mchu (słońce / UV): `#A6CF60`, `#F2EBB1`, ciepłe snopy światła w trybie `Additive` (alpha `0.10–0.16`).
  - Woda (`WaterZone`): półprzezroczysty turkus `#1F5B6B` / `#449AA8` (alpha `~0.68`) z subtelnym falowaniem UV i ostrym `1 px` jasnym meniskiem `#C7F7FA` na krawędzi.
  - Naturalna norka (baza): miękka jama pod łukiem korzenia, gęstsza poduszka mchu i skupisko świecących, dzikich grzybków z kapeluszami-kloszami (`#FFB85C`, miękki `PointLight2D`).
- **Kontrola `WorldEnvironment` Glow (zakaz przepalania bohatera):**
  - Glow ustawiony bardzo powściągliwie (`glow_intensity = 0.30`, `glow_hdr_threshold = 1.10`, `glow_bloom = 0.10`), aby łapał wyłącznie kapelusze świecących grzybków, pyłki HDR i refleksy wody — **nigdy** nie może zamieniać 6-kolorowego niesporczaka w białą świecącą plamę.
  - `PointLight2D` na samym graczu bardzo subtelny (`energy = 0.20`, ciepły `#FFD699`) — ma jedynie miękko wydobywać sylwetkę z najciemniejszego torfu.
- **5 warstw głębi (`Z-index`):**
  1. `-30` (`Parallax2D` `0.35`): ciemny las odległych łodyg + snopy słońca od góry.
  2. `-10` (Niedostępna natura): ciemniejsze, niekolizyjne łodygi, ślepe szczeliny w torfie i odległe krople wody za ścieżką gracza.
  3. `0` (Warstwa gry): bryły `OrganicMass`, naturalna norka, grzybki, zasoby, bariery, `Player` (na `Z+5`).
  4. `+15` (Woda): organiczne kieszenie `WaterZone` nakładające się półprzezroczyście na gracza i korzenie.
  5. `+30` (`Parallax2D` `1.20`): ciemniejsze, duże fragmenty liści mchu w narożnikach kadru i delikatnie zachodzące na krawędzie ekranu (efekt zaglądania do kępki) + `GPUParticles2D` unoszących się pyłków.

---

## 5. Mikro-HUD ze starego drewna i mosiądzu (skala `320x180`)

W `320x180` każdy piksel interfejsu jest na wagę złota — HUD zachowuje klimat starego, rzeźbionego drewna i mosiądzu, ale jest **ultrakompaktowy**, aby 90%+ ekranu należało do dzikiego mchu:
- **Czcionka:** ostra, malutka czcionka pikselowa `5–6 px` wysokości (np. `m3x6` / bitmapowa bez antyaliasingu).
- **Kolory drewna i mosiądzu:** drewno `#24160E`, `#3D2518`, `#5E3B26`; mosiężne nity `1x1 px` `#DFB75B`; tekst `#EBDCB9`.
- **Lewy górny róg (Fiolka wilgoci):** smukła szklana fiolka w mosiężnej oprawie (~`18 x 38 px`) z płynem i małym napisem procentowym pod spodem.
- **Prawy górny róg (Medalion pogody):** wąski pasek dopasowany do treści (~`58 x 16 px`) z ikoną `8x8 px` (kropla / słońce / susza) i krótkim napisem.
- **Lewy dolny róg (Ekwipunek):** cieniutki, dopasowany pasek (~`46 x 15 px`) na ikony pyłku i glonów + liczby.
