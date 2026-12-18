# Art Bible — Organiczny Side-View 2D (Kępka Mchu)

## 1. Kierunek wizualny
Dziki mikro-ekosystem oglądany z boku w **prawdziwej skali niesporczaka (~0,35 mm)**: przekrój poduszki mchu pod mikroskopem. Bez kafelków, kątów 90° i ludzkich konstrukcji. **Świat budują rośliny, nie ziemia**: grube łodyżki mchu jako słupy, wielkie, wygięte, jednowarstwowe listki jako kładki i dachy (35–200 px), rude filce ryzoidów (mech nie ma korzeni) i ziarna piasku wielkie jak głazy. Torf i ziemia pojawiają się dopiero na dnie. Woda nie tworzy płaskich stawów, tylko filmy, meniski w kątach liściowych, mostki-klepsydry i kule rosy. Szczegóły biologiczne i tabela skali: `docs/HABITAT_RESEARCH.md`.

### 1.1 Kotwica skali (1 px ≈ 15 µm)
| Element | px | Element | px |
|---|---|---|---|
| Ciało bohatera | 22 | Łodyżka (średnica) | 8–20 |
| Listek (długość) | 35–200 | Listek (grubość, rysowana) | 2–3 |
| Ziarno piasku | 8–65 | Ryzoid / strzępka | 1–2 |
| Pyłek, okrzemka | 2–7 | Kropla rosy | 8–65 |

### 1.2 Język kształtów: 4 bryły zamiast szumu
1. **Liść** (`MossLeaf`): długa, wygięta płyta. Półprzezroczysta pod światło, z siatką komórek (stylizowane 3×6–4×10 px) i ciemniejszym żeberkiem. Kolizja jednostronna od góry.
2. **Łodyga** (`MossStem`): gruby, lekko wygięty słup. Pełna kolizja, szkielet korytarzy.
3. **Filc ryzoidów** (`RhizoidTangle`): rude linie 1–2 px. Jedyny „drobny” detal na mapie.
4. **Ziarno piasku** (`SandGrain`): kanciasty kwarc z fasetami i jasną krawędzią.

**Zakazy:** 1-pikselowy szum na dużych powierzchniach („kasza”), płaskie poziome lustra wody, grzyby z kapeluszem (w tej skali owocnik jest większy niż cały ekran, więc zamiast nich świecą grzybnia i zarodniki), jednolite brązowe tło od góry do dołu.

### 1.3 Reguła kontrastu
Najjaśniejsze krawędzie i najwyższy kontrast mają **tylko** powierzchnie, po których można chodzić. Tło nie ma krawędzi jaśniejszej niż `#344A4C`, ani kropek czy szumu (2–3 tony: `#0E1714`, `#14211E`, `#1D302B`, dalej `#284038`). Pionowy gradient jasności: Korona jasna i zielona, Gęstwina w bursztynowo-zielonym półmroku, Podłoże ciemne i chłodne z ciepłymi punktami grzybni.

---

## 2. Parametry techniczne (Godot 4.3+ / Aseprite)
- **Rozdzielczość natywna viewportu:** `480 x 270 px` (skalowanie całkowite `integer`).
- **Kolor tła silnika (`default_clear_color`):** `#080E0B` (głęboki ciemno-szmaragdowy cień — nigdy domyślna szarość).
- **Filtr tekstur:** `Nearest` (ostry pixel art, brak rozmycia sprajtów).
- **World-Space Pixel Quantization:** Shader terenu (`organic_moss_earth.gdshader`) oraz wody (`water.gdshader`) kwantuje współrzędne świata do `floor(world_pos)` — faktura ziemi, kamyczków i kaustyki ma ostrość `1 px` w siatce gry i nie rozciąga się na krzywiznach.
- **Klatka bohatera (`32 x 24 px`, czyste paski PNG w `assets/sprites/player/`):** Gotowe do bezpośredniej podmiany 1:1 z Aseprite w widoku z boku.

---

## 3. 5 Warstw głębi w przekroju mchu
1. **Warstwa -3 (`Parallax2D`, scale `0.35`):** Rozmyte sylwetki dalekich łodyg i listków (2 tony, niski kontrast) + ukośne snopy słońca przesączone przez liście (zielonkawe, `BLEND_MODE_ADD`).
2. **Warstwa -2 (`Z-index -10`, niedostępna natura):** Niekolizyjne łodygi i liście w drugim planie, ciemniejsze o 2 stopnie palety. Bez jasnych krawędzi.
3. **Warstwa 0 (grywalna):**
   - **Korona:** żywe liście `#2F5A2E`, `#4E8A48`, `#84BD58`, refleks `#C3E07A`. Siatka komórek widoczna pod światło, kule rosy na czubkach.
   - **Gęstwina:** łodygi + starzejące się liście `#6B6A2A`, `#A0852F`, `#D2B25A`. **Norka startowa = kąt liściowy**: wklęsła kieszeń między łodygą a nasadą żółknącego liścia, z meniskiem wody. Ciepłe światło daje słońce przez bursztynowy liść (witraż).
   - **Podłoże:** martwe liście i torf `#2E241C`, `#4A3424`, `#6B4A2E` (płaskie plamy), filc ryzoidów `#7A3B18`, `#A65A2A`, kwarc `#8C8A78`, `#C9C3A6`, `#EDE6C8`, strzępki `#E8F0D8` i świecące zarodniki (`GlowSpore`).
4. **Warstwa +1 (`WaterZone`, `Z-index +6`):** Film (1–2 px połysku na mokrych krawędziach), wklęsłe meniski w kątach liściowych, mostki-klepsydry między listkami, kule rosy z soczewkowym zniekształceniem. Toń `#1F5B6B`, `#3F97A6`. Jasna linia `#C7F7FA` **tylko** na styku woda–powietrze. Kształt zależy od `fill` (pogoda).
5. **Warstwa +2 (`Parallax2D`, scale `1.2`):** Rozmyte, ciemne krawędzie wielkich liści na pierwszym planie w rogach kadru.

---

## 4. Światło i proporcje Bloomu
- `WorldEnvironment` (`BG_CANVAS`) działa bardzo oszczędnie, aby NIE przepalać bohatera na biało:
  - `glow_intensity = 0.35`, `glow_strength = 0.70`, `glow_bloom = 0.12`, `glow_hdr_threshold = 1.05`.
- Bezpośrednia aura gracza (`PointLight2D`) ma niską energię (`energy = 0.25`), zachowując pełne cieniowanie bursztynowego ciała, fałdek i ciepłych konturów.

---

## 5. Paleta barw i anatomia niesporczaka (Side-View `32 x 24 px`)
- **Kontur górny:** ciepły ciemny bursztyn `#7A3B18` (zero czystej czerni `#000000`).
- **Kontur dolny i oczy:** `#421E12` (z 1-pikselowym odbiciem `#FFF0C2` w oku).
- **Korpus (półprzezroczysty bursztyn):** `#DE8B35` baza, `#F5BE62` górne światło, `#A64E22` wewnętrzne fałdki, `#FFF0C2` mokry refleks grzbietu i pazurki.
- **Anatomia:** Wydłużony, pulchny kształt wodnego misia (~22x13 px) bez ostrych kolców na grzbiecie, zaokrąglony wystający ryjek z przodu z ciemnym otworem, dwa oczka nad ryjkiem, 4 pary pulchnych zaokrąglonych łapek pod brzuchem oraz oliwkowy prześwit treści wewnątrz brzucha.
- **Animacje w `assets/sprites/player/` (`32 x 24 px` każda klatka):**
  `idle_side.png` (4 kl.), `crawl_side.png` (6 kl.), `swim_side.png` (4 kl.), `pierce_side.png` (4 kl.), `curl_in.png` (6 kl.), `tun_idle.png` (2 kl.), `dehydrated.png` (3 kl.), `gut_tint.png`, `shadow.png`.

---

## 6. HUD („Stare drewno” — maksymalnie kompaktowy)
- Ostra czcionka pikselowa `pixel_8px.fnt` bez wygładzania na siatce `480 x 270`.
- Bardzo kompaktowe panele z ciemnego drewna i mosiężnych nitów w skrajnych rogach: mała fiolka wilgoci (lewy górny róg), mały medalion pogody (prawy górny róg) oraz wąski pasek glonów/pyłku (lewy dolny róg).
