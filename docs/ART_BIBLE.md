# Art Bible — Low-Res Cozy Pixel Art (`320x180`) i Dzika Natura

> **Wygląd terenu, tła, znajdziek, norki i uprawy** opisuje teraz [`WORLD_REDESIGN.md`](WORLD_REDESIGN.md), część II. Zastępuje sekcje 2b (tkanki, tło) i 4 (środowisko) tam, gdzie się różnią.

## 1. Filozofia stylu: dlaczego niższa rozdzielczość (`320x180`)
Przy próbie rysowania niesporczaka w wysokiej rozdzielczości (`48x32` lub proceduralny rig wielosegmentowy) na pierwszy plan wychodzą mięsiste, robakowe detale. Obniżenie siatki gry do **`320x180 px`** i zamknięcie bohatera w zwartej, grubopikselowej ramce **`32x32 px`** (ciało ok. `28x17 px`) rozwiązuje ten problem u źródła:
- Niesporczak pozostaje **w 100% wierny biologii** (wewnętrzna plamka oczna 1 px pod oskórkiem, warstwa `OcellusSprite`, prześwit zależny od światła; charakterystyczny okrągły ryjek; 4 pary grubych łapek z tylną skierowaną do tyłu), ale dzięki grubym pikselom jest **pulchny, misiowaty, ciepły i natychmiast sympatyczny**.
- Organiczne, nieregularne ściany z gęstej tkanki mchu skwantowane do pikseli `320x180` nabierają spójnego, rzemieślniczego uroku.

---

## 2. Parametry techniczne (Godot 4 + Aseprite)
- **Rozdzielczość natywna viewportu:** `320 x 180 px` (16:9; czyste skalowanie całkowite: `x4` = 720p, `x6` = 1080p, `x8` = 1440p, `x12` = 4K).
- **Filtr tekstur:** `Nearest` (wszystkie sprajty i czcionki idealnie ostre na siatce `320x180`).
- **Płótno bohatera w Aseprite:** `32 x 32 px` (optyczne ciało niesporczaka ok. `28 x 17 px` — wyraźny, pękaty bohater zajmujący ok. 9% szerokości ekranu).
- **Zero kwadratowej siatki w terenie:** Teren nie używa `TileMapLayer` — budowany jest z wielokątów (`OrganicMass`) teksturowanych w World-Space na siatce pikseli `320x180`.

---

## 2a. Skala świata (z researchu: `docs/HABITAT_RESEARCH.md`)
**Kotwica:** ciało bohatera `28 px` ≈ `0,4 mm` (*Macrobiotus*), więc **`1 px ≈ 14 µm`**. Ekran `320 px` pokazuje ok. **`4,5 mm`** mchu. To świadomie bliski kadr: pojedynczy listek mchu często nie mieści się w całości na ekranie, i właśnie to sprzedaje skalę.

| Element | Realnie | W grze (px) | Jak to rysować |
|---|---|---|---|
| Ciało niesporczaka | 0,3–0,5 mm | **28** (ramka 32×32) | bohater |
| Listek mchu (długość) | 0,5–3 mm | **35–215** | wielka, wygięta, półprzezroczysta płyta: kładka albo dach |
| Listek (grubość) | 1 warstwa komórek | 1, rysowane **2–3** | cienka krawędź, witraż pod światło |
| Komórki liścia | ~10–20 × 20–80 µm | stylizowane **4×6 – 4×10** | siatka widoczna tylko pod światło |
| Łodyżka | 0,1–0,3 mm | **7–21** | gruby słup, szkielet korytarzy |
| Ryzoid / strzępka grzyba | 2–25 µm | **1** | jedyne 1-pikselowe linie na mapie |
| Ziarno piasku | 0,1–1 mm | **7–70** | kanciasty kwarc z fasetami, głaz |
| Pyłek, okrzemka | 20–100 µm | **2–7** | zasób albo znajdźka |
| Kropla rosy | 0,1–1 mm | **7–70** | kula z soczewkowym zniekształceniem |
| Kapelusz grzyba | mm–cm | > ekran | **nie rysujemy kapeluszy**, tylko świecącą grzybnię i zarodniki |

**Materiały `OrganicMass.material_type` a biologia:** `FreshMoss` to żywe, zielone listki Korony. `TangledThicket` to łodyżki i żółknące listki Gęstwiny. `RhizoidMat` to rudy filc chwytników (mech nie ma korzeni!) w dolnej części pędów. `WetPeat` to obumarłe listki, torf i ziarna kwarcu Podłoża.
**Reguła kontrastu:** najjaśniejsza krawędź należy tylko do powierzchni, po których można chodzić. Tło nie ma jasnych kropek ani szumu.

---

## 2b. Paleta „Aura” i shadery świata

Paleta z researchu (`HABITAT_RESEARCH.md` §7) dopracowana pod grę. Klimat budują **chłodne, turkusowe cienie** i **ciepłe, złote światło**. Każda strefa ma własną dominantę, a bursztynowy niesporczak zawsze jest najcieplejszym obiektem w kadrze.

| Rola | Kolory | Uwagi |
|---|---|---|
| Głębia / pustka | `#0A1416` `#0F1E1E` `#16292A` | turkusowa czerń zamiast czystej czerni |
| Sylwetki tła | `#1B3330` `#24433C` `#2E5249`, krawędź max `#3E6A58` | tło nigdy jaśniejsze niż `#3E6A58` |
| Korona (żywy liść) | `#0E2418` `#1E4A2E` `#2F6B3A` `#4F9A45` `#8CCB52`, refleks `#C8EC7A` | siatka komórek tylko na oświetlonej połowie liścia |
| Gęstwina (żółknący liść) | `#3E4A22` `#6B6A2A` `#A8862E`, blask `#E0B85A` | łodyżki `#34341A` `#4A4A22` `#616028` |
| Ryzoidy | `#5A2A14` `#8A3F1A` `#C26A2E` | jedyne rude linie 1 px |
| Torf / martwy liść | `#18120E` `#2E241C` `#4A3424` `#6B4A2E` | płaskie plamy, zero „kaszy” |
| Kwarc / skaleń | `#4E5A55` `#7E8C86` `#B9C4B4`, krawędź `#EAF2DE` | jasna krawędź tylko od strony światła; co trzecie ziarno cieplejsze (skaleń) |
| Woda | `#123E4C` `#2B8CA0` `#7FE3EE`, menisk `#D6FBFF` | woda w kątach liściowych też tym kolorem |
| Grzybnia / zarodniki | strzępki `#AABAA4`, blask `#FFB648` / `#6FF0D8` | jedyne ciepłe punkty Podłoża |
| Słońce | `#FFE6A0` → susza `#FFB84A` | smugi światła, drobiny w świetle |

**Krawędź chodzenia:** każda górna powierzchnia `OrganicMass` dostaje linię 1 px w kolorze `rim` swojego materiału (`#8CCB52`, `#E0B85A`, `#C26A2E`, `#B9C4B4`). To najjaśniejszy element terenu w kadrze.

**Shadery (`assets/shaders/`):**
- `organic_moss_earth.gdshader`: teren w 4 materiałach. FreshMoss to zachodzące na siebie listki 65–100 px z żeberkiem i siatką komórek. TangledThicket to łodyżki 9–18 px z liśćmi odchodzącymi spiralnie i wodą kapilarną w części kątów liściowych. RhizoidMat to filc rudych ryzoidów wokół starych łodyżek. WetPeat to torf, martwe liście i fasetowane ziarna kwarcu (6–42 px). Głębia od krawędzi gasi kontrast w 3 ditherowanych stopniach.
- `moss_sway.gdshader`: pędy w tle bujają się od korzenia (przesunięcie zaokrąglone do pełnych pikseli). Kolor mgły zależy od strefy; liście Korony dostają prześwit.
- `light_shafts.gdshader`: ukośne smugi słońca przez Koronę (addytywnie). Mają 3 progi jasności, dither tylko przy progach i drobiny pyłku widoczne wyłącznie w świetle. Pogoda zmienia kolor i siłę.
- `atmosphere_grade.gdshader`: pełnoekranowy grading (`AtmosphereLayer/AmbientVignette`), czyli split-toning cienie→turkus i światła→złoto, lekka krzywa S oraz winieta okularu mikroskopu kwantyzowana do 4 stopni. Parametr `dryness` (susza) odbarwia i ociepla obraz.
- `water.gdshader`: bez zmian (refrakcja 1 px, kaustyki, menisk tylko na styku z powietrzem).

**Tło (`src/world/MossBackdropGenerator.gd`):** pędy mchu przechodzą przez wszystkie strefy, od zielonych listków u góry, przez żółknące, do brązowych z filcem ryzoidów na dole. Warstwy:
- daleka sylwetka w `BackParallax`;
- `DeepShoots` i `NearShoots`;
- głazy kwarcu, martwe liście, ryzoidy i strzępki na Podłożu;
- ogromne, nieostre liście 120–240 px w `ForeParallax`.

## 3. Wytyczne sprajtu niesporczaka (Aseprite, `32x32 px`)

Sprajt rysowany ręcznie w Aseprite (czysty, zwarty pixel art — **bez** proceduralnego, wiotkiego riga Verlet).

### Zasady anatomii i czytelności
1. **Wewnętrzna plamka oczna (ocellus):** brak oczu malowanych na stałe na głównym sprajcie — zamiast tego **wewnętrzna plamka oczna (1 px pod oskórkiem, warstwa `OcellusSprite`, prześwit zależny od światła)**. Prześwit wynosi `0.58` w Koronie, `0.36` w Gęstwinie i `0.20` na Podłożu; plamka zanika podczas `curl_in` i jest ukryta w `tun_idle` oraz `dehydrated`.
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
1. `idle.png` (4 klatki, 4 FPS) — spokojne „oddychanie” grzbietu o `1 px` + minimalne drgnięcie przedniego ryjka i przedniej łapki (efekt ostrożnego macania).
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
  - Chłodny półmrok w Gęstwinie (`CanvasModulate` w fazie `HUMID`): `#344A4C` — daje silny, przytulny kontrast z ciepłym bursztynem niesporczaka i świecącej grzybni.
  - Wnętrze poduszki mchu (`OrganicMass`) to **gęsta, mokra gąbka z łodyg, nakładających się fyloidów, ryzoidów i gnijących włókien** (skala 0.5 mm) — nie „ziemia z cienkim paskiem trawy”. Twarda paleta 5–6 kolorów na materiał: głęboka zieleń `#0E1A12`, torf `#1C1812`, oliwka `#2E4728`, `#4A6B34`, mech `#6D9142`, mineralny pył `#524B3E`.
  - Cztery materiały (`material_type`): `FreshMoss` (jasne, mokre poduszki korony), `TangledThicket` (splątana gęstwina lodyg), `RhizoidMat` (maty ryzoidów i gnijących włókien), `WetPeat` (mokry, chłodny torf podłoża).
  - Mech/fyloidy na górnych krawędziach: `#2E4728`, `#4A6B34`, `#6D9142`, jasne czubki `#8AAE55` (spiczaste kępki 3–6 px, nie linie).
  - Korona mchu (słońce / UV): `#A6CF60`, `#F2EBB1`, ciepłe snopy światła w trybie `Additive` (alpha `0.10–0.16`).
  - Woda w skali 0,4 mm nie tworzy płaskich stawów. Rysujemy ją jako film na powierzchniach, wklęsłe meniski w kątach liściowych, mostki-klepsydry między listkami i kule rosy (`HABITAT_RESEARCH.md` §4).
  - Woda (`WaterZone`): półprzezroczysty turkus `#1F5B6B` / `#449AA8` (alpha `~0.68`) z subtelnym falowaniem UV i ostrym `1 px` jasnym meniskiem `#BCEEF2` wyłącznie na wolnej powierzchni woda–powietrze (przy ścianach: ciemna, wchłonięta krawędź, bez białej ramki) oraz `1 px` refrakcją tła.
  - Naturalna norka (baza): **kąt liściowy**, czyli wklęsła kieszeń między łodyżką a nasadą żółknącego listka, z meniskiem wody, który wysycha ostatni (research: `HABITAT_RESEARCH.md` §3.2). Ciepłe światło daje słońce przesączone przez bursztynowy liść plus skupisko świecącej grzybni i zarodników (`#FFB85C`, miękki `PointLight2D`). Grzybki z kapeluszami zostały zastąpione grzybnią (`assets/sprites/props/glow_mycelium_*.png`, generator `tools/generators/build_glow_mycelium.py`), bo w tej skali kapelusz byłby większy niż ekran.
- **Reguła proceduralnej faktury (shader `organic_moss_earth`):** trzy warstwy w przestrzeni świata skwantowanej do `1 px`: (1) komórki Voronoi, (2) włókna rozciągnięte w kierunku z ziarna (domain warp), (3) ziarno + dithering Bayer `4x4` dobierający kolor z twardej palety. Zero gładkich gradientów; głębia od krawędzi tunelu (`COLOR.r`) przyciemnia wnętrze, ale zawsze zostawia szum. Przy krawędziach rzadkie, chłodne `1 px` błyski wilgoci.
- **Skala przejść (gracz ≈ `17 px`):** korytarze mają `24–38 px` prześwitu, przewężenia `20–24 px`, komory maks. `50–70 px`. Żadnych wielkich, pustych jaskiń ani cienkich, wiszących mostków — masa mchu jest zawsze gruba i włóknista.
- **Kontrola `WorldEnvironment` Glow (zakaz przepalania bohatera):**
  - Glow ustawiony bardzo powściągliwie (`glow_intensity = 0.30`, `glow_hdr_threshold = 1.10`, `glow_bloom = 0.10`), aby łapał wyłącznie świecące zarodniki grzybni, pyłki HDR i refleksy wody — **nigdy** nie może zamieniać 6-kolorowego niesporczaka w białą świecącą plamę.
  - `PointLight2D` na samym graczu bardzo subtelny (`energy = 0.20`, ciepły `#FFD699`) — ma jedynie miękko wydobywać sylwetkę z najciemniejszego torfu.
- **5 warstw głębi (`Z-index`):**
  1. `-30` (`Parallax2D` `0.35`): ciemny las odległych łodyg + snopy słońca od góry.
  2. `-15` / `-8` (`MossBackdropGenerator`): ciemna tylna ściana mchu ze ślepymi szczelinami `5–12 px` oraz dziesiątki przecinających się, zakrzywionych łodyg `2–5 px` z drobnymi liśćmi po obu stronach; `-10` pozostaje na niekolizyjne detale.
  3. `0` (Warstwa gry): bryły `OrganicMass`, naturalna norka, świecąca grzybnia, zasoby, bariery, `Player` (na `Z+5`).
  4. `+8` rzadkie zwisające fragmenty liści i nici (alpha `0.85`) oraz `+15` (Woda): organiczne kieszenie `WaterZone` nakładające się półprzezroczyście na gracza i korzenie.
  5. `+30` (`Parallax2D` `1.18` z generatora + `ForeParallax`): ciemniejsze, duże fragmenty liści mchu w narożnikach kadru i delikatnie zachodzące na krawędzie ekranu (efekt zaglądania do kępki) + `GPUParticles2D` unoszących się pyłków.

---

## 5. Interfejs „Próchno” (skala `320x180`)

Interfejs jest z drewna porośniętego mchem, widzianego z bliska przez niesporczaka: oderwane drzazgi, dziuple, słoje, krople żywicy, strzępki grzybni. **Bez** równych desek, gwoździ, mosiądzu i szkła. Zasady i uzasadnienie: [`UI_CONCEPT.md`](UI_CONCEPT.md). Ponad 90% ekranu należy do mchu.

- **Zestaw:** `assets/sprites/ui/kit/` (generator `tools/generators/build_ui_kit.py`, rysowanie drewna `ui_wood.py`, arkusz `docs/concept/ui_kit.png`). PNG nie poprawiamy ręcznie, tylko w generatorze.
- **Motyw Godota:** `assets/ui/moss_theme.tres` (generator `tools/generators/build_ui_theme.gd`). Odmiany: `PanelAlt`, `PanelDanger`, `PanelInset`, `SlotButton`, `TabButton`. Duże okna mają własną teksturę `win_*` na wymiar.
- **Mokre i suche:** elementy HUD mają bliźniaka `*_dry`; miesza je `ui_wood.gdshader` według `dryness` świata, więc drewno schnie razem z mchem.
- **Menu gry:** `src/ui/menu/GameMenu.gd` (tytuł, pauza, opcje). Makiety slotów zapisu i mapy: `tools/dev/UiKit.tscn`. Zrzuty wszystkich ekranów: `tools/dev/UiShots.tscn`.
- **Czcionka:** `pixel_8px.fnt`, krem `#F5E6B8`, cień `#0B0709`, nagłówek `#FFD77A`, przygaszony `#A58A68`.
- **Znaczenie barw:** żywica (bursztyn) = wybrane albo zdobyte, jasna zieleń = można, szare drewno = niedostępne.
- **Lewy górny róg:** pniak z wodą. **Prawy górny:** plaster gałązki, którego zewnętrzny słój gaśnie do końca fazy. **Lewy dolny:** gałązka brzucha, jedna dziupla = jeden kęs.
- **Logo:** `logo.png`, MOSSBEAR z gałązek; „O” to plaster drewna z kroplą żywicy.

## 5a. Co znaczą kolory świata

| Kolor | Znaczenie |
|---|---|
| zieleń / śliwka / indygo z humusem | strefa głębokości: Korona / Gęstwina / Podłoże |
| rdza | filc ryzoidów: twardszy, wymaga odblokowania |
| lodowy błękit | kwarc: nie da się kopać |
| oliwka i odcienie wewnątrz strefy | tylko ozdoba |

Rdza jest zarezerwowana dla filcu. Kulki na plecach mają te same barwy co materiał, z którego powstały.

---

Referencje ruchu, wyglądu i zachowań niesporczaka (dane chodu, pozy, przełożenie na animacje): [`docs/reference/NIESPORCZAK_REFERENCJE.md`](reference/NIESPORCZAK_REFERENCJE.md).


---

## 2c. Świat organiczny (skończona kępka)

Świat powstaje z seeda (szczegóły: `docs/ARCHITECTURE.md`, sekcja 5). Zasada artystyczna: **nic nie jest regularne**. Brzeg każdej bryły ma szum (gruby i drobny), nachylenia zmieniają się co kilkadziesiąt pikseli, a strefy (Korona, Gęstwina, Podłoże) przechodzą jedna w drugą po falującej granicy, nie po linii.

**Czytelność materiałów** (gracz musi bez pytania wiedzieć, co da się kopać):
- miękki torf: ciepły, miękki, bez dużych kamieni;
- filc ryzoidów: ciemny, włóknisty;
- kwarc: jasny, piaskowy, z ziarnem i rzadkim błyskiem; dźwięczy przy uderzeniu.
