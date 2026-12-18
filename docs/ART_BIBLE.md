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

## 5. Niesporczak — „wodny miś” (Side-View, ok. `30 x 17 px` z obrysem)
Proceduralny, sprężysty rig (`src/player/TardigradeRig.gd`) rasteryzowany w natywnej rozdzielczości do `SubViewport` i wyświetlany przez `assets/shaders/tardigrade_pixel.gdshader`.

- **Sylwetka:** pękata, jędrna beczułka (turgor) — korpus ok. `27 x 12 px`, proporcja długość:wysokość ≈ `2.1:1`. Głowa + 3 segmenty tułowia + segment tylny tworzą JEDNĄ ciągłą bryłę z miękkimi „poduszkowymi” fałdkami (płytkie wcięcia grzbietu, krótkie bruzdy tylko w górnej połowie — nigdy pierścienie dżdżownicy).
- **ZERO OCZU:** przód głowy jest tępy i zaokrąglony, zakończony mięsistym teleskopowym stożkiem gębowym z ciemniejszym pierścieniem i ciemnym otworem `#3E1D0E`. Wewnątrz głowy tylko delikatny kształt `V` sztyletów i okrągła gardziel (wyraźniejsze w `PierceState`; końcówki sztyletów wysuwają się z otworu). Żadnych jasnych kropek na głowie.
- **Łapki:** 4 pary krótkich, grubych, stożkowatych łapek: 4 bliżej kamery (pełny kolor + ciepła krawędź `#9C5022` na dolnej połowie), 4 dalsze przyciemnione i przesunięte do przodu. 3 przednie pary w dół/lekko w przód, 4. para wyrasta z końca ciała i jest skierowana do tyłu (kotwica). Mleczne opuszki `#EDD8B5`, pazurki `#FFF5DC` jako „miękkie” piksele (bez obrysu).
- **Paleta:** baza `#D98A36`, światło grzbietu `#F2BC63`, mokry połysk `#FFF0C2` (oszczędnie, 1 px), bruzdy `#A9581F`, brzuch `#B9692B` / `#8F4A1E`, obrys `#3E1D0E` (bez czerni). Jelito `#B26A28` prześwituje subtelnie i przyjmuje odcień z `EventBus.player_gut_color_changed`. Tun: matowy bursztyn `#A8622A` / `#6E3816` / `#C98A45`.
- **Render:** jeden 1-px obrys wokół całej złożonej bryły (shader), mokry górny rim, jasność ograniczona do `0.94` (brak przepalenia Glow). Shader jest `unshaded`, a `CanvasModulate` sceny działa częściowo (`scene_light_influence`), żeby bohater był zawsze czytelny.
- **Ruch:** sztywny kręgosłup (stałe długości ogniw, sprężynowe kąty z twardym limitem), max ~1 px kompresji na krok, spokojny chód `~38 px/s`, macanie głową i 1. parą łapek na postoju/krawędzi, niezdarne wiosłowanie w toni, zwijanie w beczułkę z wciągnięciem 8 łapek.
- **Strojenie:** wszystkie parametry kształtu, sztywności, chodu, łapek i kolorów są `@export` w inspektorze `TardigradeRig`. Podgląd: `tools/rig_capture/rig_capture.gd` (zrzuty klatek przez `xvfb-run`).

## 6. HUD („Stare drewno” — maksymalnie kompaktowy)
- Ostra czcionka pikselowa `pixel_8px.fnt` bez wygładzania na siatce `480 x 270`.
- Bardzo kompaktowe panele z ciemnego drewna i mosiężnych nitów w skrajnych rogach: mała fiolka wilgoci (lewy górny róg), mały medalion pogody (prawy górny róg) oraz wąski pasek glonów/pyłku (lewy dolny róg).
