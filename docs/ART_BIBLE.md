# Art Bible — Organiczny Side-View 2D (Kępka Mchu)

## 1. Kierunek wizualny
Dziki, nieuporządkowany mikro-ekosystem oglądany z boku jak przekrój prawdziwej poduszki mchu pod szkłem powiększającym — ZERO kafelkowych kwadratów, kątów 90° oraz jakichkolwiek ludzkich konstrukcji (zero cegieł, desek, półek czy skrzynek). Cały teren budują organiczne krzywe (`OrganicMass`), porowaty torf, splątane korzonki, miękkie dywany mchu oraz żywa, półprzezroczysta woda.

---

## 2. Parametry techniczne (Godot 4.3+ / Aseprite)
- **Rozdzielczość natywna viewportu:** `480 x 270 px` (skalowanie całkowite `integer`).
- **Kolor tła silnika (`default_clear_color`):** `#080E0B` (głęboki ciemno-szmaragdowy cień — nigdy domyślna szarość).
- **Filtr tekstur:** `Nearest` (ostry pixel art, brak rozmycia sprajtów).
- **World-Space Pixel Quantization:** Shader terenu (`organic_moss_earth.gdshader`) oraz wody (`water.gdshader`) kwantuje współrzędne świata do `floor(world_pos)` — faktura ziemi, kamyczków i kaustyki ma ostrość `1 px` w siatce gry i nie rozciąga się na krzywiznach.
- **Klatka bohatera (`32 x 24 px`, czyste paski PNG w `assets/sprites/player/`):** Gotowe do bezpośredniej podmiany 1:1 z Aseprite w widoku z boku.

---

## 3. 5 Warstw głębi w przekroju mchu
1. **Warstwa -3 (`Parallax2D`, scale `0.35`):** Miękkie sylwetki dalekich łodyg i liści mchu na ciemno-szmaragdowym tle + ukośne, subtelne snopy słońca z góry (`BLEND_MODE_ADD`).
2. **Warstwa -2 (`Z-index -10` — Niedostępna natura):** Niekolizyjna plątanina ciemnych korzeni, ślepych szczelin, dalekich kieszeni jam i wiszących kropel w tle za trasą gracza.
3. **Warstwa 0 (Grywalny przekrój `OrganicMass`):**
   - Wnętrze ziemi i torfu w głębokich barwach `#131A14`, `#1F241B`, `#2E241C`, `#3F3024`.
   - Górne pochyłości obrośnięte nierówną warstwą mchu, listkami i pędami (`#2D5935`, `#4E8A48`, `#84BD58`).
   - Dolne krawędzie i stropy jam wykończone ciemnym cieniem i zwisającymi chwytnikami/korzonkami.
   - Naturalna norka startowa pod grubym łukiem korzenia oświetlona wyłącznie świecącymi grzybkami (`GlowSpore`).
4. **Warstwa +1 (`WaterZone`, `Z-index +6`):** Półprzezroczyste kieszenie i krople wody o krzywym obrysie (`#1F5B6B`, `#3F97A6`) z kaustyką `#8EE0E8`, wyraźnym pikselowym meniskiem `#C7F7FA` oraz drobnymi bąbelkami.
5. **Warstwa +2 (`Parallax2D`, scale `1.2`):** Ciemne liście mchu i grubsze łodygi na pierwszym planie w rogach kadru.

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
