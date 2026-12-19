# MVP Roadmap — Plan realizacji (`320x180`, 2D Side-View, Kroki M1–M4)

Celem MVP jest zbudowanie jednej, w pełni organicznej, przytulnej mapy przekroju mchu (`MossCrossSection.tscn`) w niskiej rozdzielczości `320x180` z czystym, sympatycznym sprajtem niesporczaka `32x32 px` i kompletną 5-minutową pętlą rozgrywki.

---

## Kamień milowy M1: Fizyka 2D w `320x180`, pochyłości i „chodzenie w wodzie”
**Cel:** Spokojny, sprężysty ruch po krzywych korzeniach, realistyczne zachowanie w wodzie i działający cykl zwijania.

- [ ] Ustawienia `project.godot`: viewport `320x180`, `integer` scaling, filtr `Nearest`, `default_clear_color = #080E0B`, grawitacja `280.0`, warstwy kolizji 1–5.
- [ ] Autoloady `EventBus.gd`, `GameState.gd`, `WeatherManager.gd`.
- [ ] `Player.tscn` z czystym `AnimatedSprite2D` + `GutTintSprite` (bez wiotkiego riga Verlet), `StateMachine.gd` oraz `VisualPivot` dopasowującym kąt do `get_floor_normal()`.
- [ ] Stany `CrawlState` (`floor_max_angle = 62°`, spokojne tempo `~30 px/s`) i `SwimState` (rozróżnienie: niezdarny dryf w otwartej toni vs pewny chwyt przy ścianie przez `WaterGripDetector` + `0.22 s` oporu napięcia powierzchniowego).
- [ ] System `hydration`, `CurlingState` (`1.5 s`) -> `TunState` (turlanie jako kulka, pauza wysychania) + kara `DehydratedState` przy spóźnieniu (`hydration == 0`).
- **Kryterium zaliczenia (DoD):** Niesporczak płynnie pełza po krzywych korzeniach, miękko pochyla się do stoku, inaczej zachowuje się w otwartej wodzie niż przy ścianie i reaguje na zwijanie na czas vs spóźnienie.

---

## Kamień milowy M2: Sprajt `32x32`, organiczny teren i klimat dzikiej kępki
**Cel:** Jeden ekran ma przytulny, dziki klimat: ciepły bursztyn bohatera na tle chłodnego, organicznego mchu i świecących grzybków.

- [ ] Sprajt niesporczaka `32x32 px` w Aseprite (6 kolorów, wg `ART_BIBLE.md`): `idle`, `crawl`, `swim`, `curl_in`, `tun_idle`, `dehydrated` + osobny `gut_tint`.
- [ ] `OrganicMass.gd` + shader `organic_moss_earth.gdshader` (World-Space `1 px`) oraz `WaterZone` z `water.gdshader`.
- [ ] Naturalna norka startowa (`ShelterSpot`) pod łukiem korzenia, `GlowMushroom.tscn` z ciepłym `PointLight2D`.
- [ ] Mapa `MossCrossSection.tscn`: Korona, Gęstwina, fragment Podłoża, 2 kieszenie wody, skrót zablokowany miękkim zatorem, oddalona strefa zrzutu z alternatywną wnęką.
- [ ] 5 warstw głębi (`Parallax2D`, niedostępna natura, woda, pierwszy plan) oraz `CanvasModulate` + `GPUParticles2D` pyłków.
- **Kryterium zaliczenia (DoD):** Wejście z ciemnego torfu do ciepłej, rozświetlonej grzybkami norki natychmiast daje poczucie przytulności i skali.

---

## Kamień milowy M3: Susza, Timelapse i porwanie przez wiatr
**Cel:** Unikalny haczyk biologiczny — napięcie w Koronie mchu i konsekwencje porwania przez wiatr.

- [ ] Pełna logika `WeatherManager.gd`: cykl `HUMID` -> `DRYING_WARNING` -> `DROUGHT`.
- [ ] Strefy `ExposureZone` (`SHELTERED`, `PARTIAL`, `EXPOSED`).
- [ ] `TimelapseState` + `TimelapseOverlay.tscn` (3–5 s przyspieszenia cyklu pogody, losowanie porwania zależnie od ekspozycji).
- [ ] Punkty `WindDropPoint` oraz przejmowanie alternatywnej wnęki `ShelterSpot` jako nowej bazy (stara zostaje na mapie).
- [ ] Impuls zmysłowy pod `Q` wskazujący kierunek do aktywnej bazy.
- **Kryterium zaliczenia (DoD):** Zwinięcie się na otwartej Koronie podczas suszy potrafi wywiać gracza w oddalony rejon kępki, stawiając go przed wyborem: powrót po śladzie `Q` czy założenie nowej norki.

---

## Kamień milowy M4: Sztylety, mini-farming, drewniany HUD i audio
**Cel:** Zamknięcie 5-minutowej grywalnej pętli z docelowym klimatem interfejsu i dźwięku.

- [ ] `PierceState` + animacja `pierce.png` (sztylety gębowe).
- [ ] `ResourceNode` (`PollenGrain`, `AlgaeCluster`) ze zmianą koloru `GutTintSprite`.
- [ ] `SoftBarrier` blokujący skrót między strefą zrzutu a starą bazą.
- [ ] `GrowSpot` w bazie: zasadzenie glonów -> po cyklu timelapse/deszczu kępka uzupełniająca nawilżenie.
- [ ] Mikro-HUD z drewna i mosiądzu (`HUD.tscn`, skala `320x180`).
- [ ] Podstawowe audio: szum mchu, miękkie kroki, plusk i opór wody, sztylety, narastający wiatr podczas suszy.
- **Kryterium zaliczenia (DoD):** Pełny przebieg: baza, tunele, Korona, susza, porwanie przez wiatr, przebicie skrótu i uprawa glonów w norce.

---

## Kamień milowy M5: Pętla z hakiem (brzuch → norka → linienie → kolonia)
Szczegóły, liczby i plan kolejnych faz: [`CORE_LOOP.md`](CORE_LOOP.md). Regresję pilnuje `tools/tests/verify_core_loop.gd`.

## Świadome cięcia (NIE implementować w MVP)
- ~~Brak linienia~~ — linienie z 4 cechami weszło w M5 (`CORE_LOOP.md`). Nadal brak rozbudowanego craftingu.
- Okrzemki weszły w M5. Nadal brak mikroplastiku i fauny (nicienie, wrotki, skoczogonki — nicień w Fazie 2).
- Brak systemu budowania/przestawiania mebli — wystrój norki jest ułożony na stałe.
- Brak systemu zapisu/wczytywania (`SaveSystem`).

## Decyzje projektowe (otwarte pytania z planu faz A–H)

1. **Stare sceny** (MovementLabM1, VerticalSliceMVP, WorldMVP) wraz z ich builderami i testami M1/M2 zostały usunięte. Jedyną sceną główną jest `MossCrossSection`, a regresję pilnuje `tools/tests/verify_mvp.gd`.
2. **Oświetlenie**: trzymamy się kolorów z palety dosłownie (bez mnożnika ×2.6). Światło tylko dodaje nastrój przez shadery i `modulate`. Wartości dostroimy po pierwszym uruchomieniu w silniku.
3. **Klatki sprite'a**: źródłem prawdy jest generator `tools/generators/build_tardigrade_atlas.py`. Zapisuje on atlas PNG (używany w grze) i `assets/aseprite_src/tardigrade_32.aseprite` (do podglądu i ręcznej obróbki). Ręczne poprawki w Aseprite oznaczają przejście na `.aseprite` jako źródło i wyłączenie generatora.
