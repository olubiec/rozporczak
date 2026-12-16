# Art Bible — Mikroskopowy Pixel Art (Bursztyn i Mech)

## 1. Kierunek wizualny
Styl łączy **czytelny, organiczny pixel art 2D** z **efektami optycznymi mikroskopu**: płytką głębią ostrości (rozmyte warstwy tła i pierwszego planu), półprzezroczystością ciał i wody, snopami światła prześwitującymi przez liście oraz drobnymi pyłkami w powietrzu.

Cel: gracz w pierwszej sekundzie ma poczuć, że patrzy przez okular na żywy, przytulny mikroświat wielkości pół milimetra — a nie na klasyczną platformówkę w zielonej jaskini.

---

## 2. Parametry techniczne (Godot 4 + Aseprite)
- **Rozdzielczość natywna gry:** `480 x 270 px` (proporcje 16:9, czyste skalowanie całkowite x4 do 1080p).
- **Rozmiar kafla (`TileMapLayer`):** `16 x 16 px`.
- **Filtr tekstur:** `Nearest` (ostre piksele na warstwie gry; miękkie rozmycie nakładane wyłącznie shaderami na warstwy tła/pierwszego planu).
- **Rozmiar sprajtu niesporczaka:**
  - Ramka robocza w Aseprite: `32 x 24 px` (z zapasem na wysuwane sztylety i rozciąganie).
  - Rzeczywiste ciało bohatera: ok. `22 x 14 px` (w stanie `TUN` kulka ok. `13 x 13 px`).

---

## 3. Paleta barw (biologiczny kontrast)

Ciepły, półprzezroczysty **bursztyn** niesporczaka (naturalna barwa lądowych gatunków bogatych w karotenoidy) stanowi główny punkt kontrastu wobec głębokiej zieleni mchu i chłodnego błękitu wody.

### Bohater — Bursztynowy Niesporczak
| Rola koloru | Hex | Zastosowanie |
| :--- | :--- | :--- |
| Jasny miód / refleks | `#FFD98A` | Grzbiet, mokry połysk oskórka, podświetlone krawędzie |
| Bursztyn bazowy | `#E89A3C` | Główny kolor ciała (lekko przezroczysty w środku) |
| Ciemny bursztyn / cień | `#A85820` | Podbrzusze, załamania segmentów, 8 łapek |
| Obrys organiczny | `#4A2312` | Miękki ciemny brąz (unikamy czystej czerni `#000000` na bohaterze) |
| Beczułka (`TUN` sucha) | `#9E6332` / `#6E3E1C` | Bardziej matowy, zwarty, „szklisty” odcień po utracie wody |
| Wnętrze (jelito — glony) | `#7CC458` | Subtelny prześwit w centrum brzucha po zjedzeniu glonów |
| Wnętrze (jelito — pyłek) | `#FFE76B` | Złocisty prześwit po zebraniu ziarna pyłku |

### Środowisko — Przekrój mchu
| Strefa / Element | Hex (od cienia do światła) | Uwagi |
| :--- | :--- | :--- |
| **Głębia (Podłoże/Torf)** | `#121714`, `#1E2922`, `#303D31` | Chłodne, wilgotne, bardzo ciemne tło dla podświetleń |
| **Gęstwina (Łodygi/Liście)** | `#1F3B2C`, `#356343`, `#5B9455` | Główna warstwa gry; łodygi do wspinaczki nieco jaśniejsze i wyraźniej prążkowane |
| **Korona mchu (Słońce)** | `#7FB858`, `#B9D96C`, `#F7F1B2` | Ciepła, limonkowa zieleń przechodząca w jasne światło słoneczne |
| **Woda (Kieszenie i rosa)** | `#2D6E7E`, `#5AB6C2`, `#C7F2F5` | Renderowana z alpha ~0.55–0.70 + jasny, biały menisk na krawędzi kropli |
| **Susza (Filtr pogody)** | `#E6B87A` (tint / modulate) | Podczas `DRYING_WARNING` i `DROUGHT` światło traci chłód i robi się suche, żółtawo-pomarańczowe |

---

## 4. Wymagane animacje w Aseprite (zakres MVP i rozszerzony zestaw biologiczny)

Szczegółowa specyfikacja anatomiczna, biomechanika chodu i opis klatka po klatce znajdują się w dokumencie [`docs/TARDIGRADE_BIOLOGY_AND_ANIMATION.md`](TARDIGRADE_BIOLOGY_AND_ANIMATION.md).

Każda animacja eksportowana jako pojedynczy spritesheet PNG (`assets/sprites/player/`). Tempo klatek dostosowane do spokojnego, „pulchnego” ruchu mikroskali:

1. `idle` (6 klatek, ~5 FPS, pętla) — spokojna fala hydrostatyczna ciała, delikatne sondowanie ryjkiem gębowym i subtelne przestępowanie przednimi pazurkami.
2. `crawl` (8 klatek, ~9 FPS, pętla) — tetrapodalny/metachronalny chód 4 par odnóży (bliska i dalsza strona w przeciwfazie, 4. tylna para kotwicząca) + perystaltyka segmentów.
3. `climb` (6 klatek, ~7 FPS, pętla) — wspinaczka w pionie wzdłuż łodygi (widok grzbietowy/3-4 z 4 parami bocznych łapek i pazurków).
4. `swim` (6 klatek, ~7 FPS, pętla) — wiosłowanie wszystkimi 8 łapkami w zawieszeniu wodnym (niska liczba Reynoldsa).
5. `pierce` (5 klatek, ~12 FPS, bez pętli) — cofnięcie głowy, wysunięcie stożka gębowego i szybkie pchnięcie dwóch jasnych sztyletów gębowych.
6. `curl_in` (8 klatek, ~5.33 FPS -> 1.5 s, bez pętli) — wciąganie głowy i 8 łapek do wnętrza fałdów, kurczenie i matowienie oskórka do żebrowanej beczułki.
7. `tun_idle` (4 klatki, ~3 FPS, pętla) — zwinięta bursztynowa beczułka `~13x13 px` z przesuwającym się refleksem witryfikacji (obracana w kodzie podczas turlania).
8. `uncurl` (6 klatek, ~6 FPS, bez pętli) — rehydratacja i rozprostowanie ze stanu `TUN` z wysunięciem głowy i 4 par odnóży.
9. `dehydrated` (4 klatek, ~4 FPS, bez pętli) — spłaszczona, pomarszczona i wysuszona postać po szoku osmotycznym.

---

## 5. Układ warstw (Z-index) i budowanie głębi mikroskopu

| Warstwa | Z-index | Paralaksa (`Parallax2D`) | Efekty |
| :--- | :--- | :--- | :--- |
| 1. Głębokie tło (mgła mchu) | `-30` | `0.3` | Ciemny gradient pionowy + rozmyte sylwetki wielkich łodyg (shader blur) |
| 2. Średnie tło + snopy światła | `-10` | `0.65` | Struktura liści w półcieniu + półprzezroczyste promienie słońca (`Additive`) |
| 3. Warstwa gry (kafelki + łodygi) | `0` | `1.0` | Ostre piksele: podłoże, ściany, kafelki wspinaczkowe, tło kryjówki |
| 4. Obiekty i Gracz | `10` | `1.0` | Niesporczak, zasoby, bariery do przebicia, uprawy |
| 5. Woda (Krople i kieszenie) | `20` | `1.0` | Shader wody: lekkie falowanie UV, półprzezroczystość, jasna krawędź napięcia powierzchniowego |
| 6. Pierwszy plan (okular) | `40` | `1.25` | 2–3 bardzo duże, mocno rozmyte krawędzie liści mchu po bokach kadru |
| 7. Cząsteczki i Post-processing | `50` | `1.0` | `GPUParticles2D` (unoszące się pyłki), delikatna winieta, dynamiczny filtr odwodnienia |
