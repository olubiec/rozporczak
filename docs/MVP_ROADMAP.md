# MVP Roadmap — Plan realizacji (Rzut 3/4, Kroki M1–M4)

Celem MVP jest zbudowanie gęstego, klimatycznego wycinka kępki mchu (Gęstwina + mały wycinek Korony mchu) oferującego 5 minut kompletnej, grywalnej pętli. Po ukończeniu M4 weryfikujemy *vibe*, wygląd sprajtu i *feeling* przed dodawaniem dalszych systemów.

---

## Kamień milowy M1: Laboratorium ruchu 3/4 i fizyki wody (Greybox)
**Cel:** Płynne, przyjemne poruszanie się po ciasnych korytarzach bez zacinania na rogach i wyczuwalna różnica między gruntem a wodą.

- [ ] Inicjalizacja projektu Godot 4.3+ (`480x270`, filtr `Nearest`, grawitacja `0.0`, warstwy kolizji 1–6).
- [ ] Autoloady `EventBus.gd`, `GameState.gd` oraz szkielet `WeatherManager.gd`.
- [ ] `Player.tscn` (`MOTION_MODE_FLOATING`, mały hitbox u podstawy, `Y-Sort`) + `StateMachine.gd`.
- [ ] Stany `CrawlState` (8 kierunków) i `SwimState` (bezwładność w `WaterZone` + `0.22 s` oporu napięcia powierzchniowego przy wyjściu na brzeg).
- [ ] Zmienna `hydration` malejąca w terenie i regenerująca się w wodzie + testowy pasek w HUD.
- [ ] Stany `CurlingState` (`1.5 s` przytrzymania) -> `TunState` (pauza wysychania) oraz `DehydratedState` przy spóźnieniu (`hydration == 0`).
- **Kryterium zaliczenia (DoD):** Niesporczak gładko zawraca w ciasnych tunelach o szerokości 2 kafelków, przyjemnie pływa w kieszeniach wody i reaguje na zwijanie na czas vs spóźnienie.

---

## Kamień milowy M2: Nowy sprajt, ciasne jamy i klimat „Mikro-Chaty”
**Cel:** Gra na jednym screenie ma przytulny, bogaty w detale klimat *Core Keepera* połączony ze starym drewnem i ciepłymi lampami.

- [ ] Przebudowany sprajt niesporczaka `32x32 px` w Aseprite (wg `ART_BIBLE.md`: pulchna sylwetka bez ostrych garbów, kolorowy bursztynowy kontur, pazurki, 1-pikselowe kołysanie chodu w 3 kierunkach: `down`, `up`, `side`, plus `curl_in`, `tun_idle`, `dehydrated`).
- [ ] Tileset `16x16` w rzucie 3/4: podłoże z ziemi i mchu, grube frontowe ścianki tuneli z korzonkami i gałązkami, deseczki z kory do bazy.
- [ ] Propsy bazy: `CozyLamp.tscn` (lampa z grzybowym kloszem i ciepłym migoczącym `PointLight2D`), belki stropowe, drobne półki/łupiny.
- [ ] Zbudowanie mapy `WorldMVP.tscn`:
  - **Sekcja Gęstwiny (`Thicket`):** przytulna, oświetlona lampami norka startowa, ciasne korytarze z korzeni i mchu, 2 kieszenie wodne, skrót zablokowany miękkim zatorem oraz oddalony prawy rejon mapy z alternatywną wnęką (`ShelterSpot`).
  - **Sekcja Korony (`Canopy`):** połączona przez `StrataPassage`; jasna, słoneczna strefa `EXPOSED` ze snopami światła i ziarnami pyłku.
- [ ] Oświetlenie (`CanvasModulate` + `PointLight2D`), `GPUParticles2D` (pyłki w powietrzu) oraz `water.gdshader`.
- **Kryterium zaliczenia (DoD):** Wejście z ciemnych, ciasnych tuneli do ciepłej, rozświetlonej lampą norki z kory natychmiast daje poczucie przytulności i skali.

---

## Kamień milowy M3: Susza, Timelapse i porwanie przez wiatr
**Cel:** Wdrożenie unikalnego haczyka biologicznego — napięcia w Koronie mchu i konsekwencji porwania przez wiatr.

- [ ] Pełna logika `WeatherManager.gd`: cykl `HUMID` -> `DRYING_WARNING` (cieplejszy filtr światła, narastający szum wiatru) -> `DROUGHT`.
- [ ] Strefy `ExposureZone` (`SHELTERED` w bazie i głębokich jamach, `PARTIAL` przy wyjściach, `EXPOSED` w Koronie).
- [ ] `TimelapseState` + `TimelapseOverlay.tscn` (3–5 s przyspieszenia cyklu pogody, losowanie porwania przez wiatr zależnie od ekspozycji).
- [ ] Punkty `WindDropPoint` (kieszenie wody z dala od startowej norki) oraz przejmowanie alternatywnej wnęki `ShelterSpot` jako nowej bazy (stara zostaje na mapie).
- [ ] Impuls zmysłowy pod klawiszem `Q` wskazujący kierunek do aktywnej bazy.
- **Kryterium zaliczenia (DoD):** Zwinięcie się na otwartej Koronie podczas suszy potrafi wywiać gracza w oddalony rejon Gęstwiny, stawiając go przed wyborem: powrót po śladzie `Q` czy założenie nowej norki.

---

## Kamień milowy M4: Sztylety, mini-farming, drewniany HUD i audio
**Cel:** Zamknięcie 5-minutowej grywalnej pętli z docelowym klimatem interfejsu i dźwięku.

- [ ] `PierceState` + animacja wysuwania sztyletów gębowych (`pierce_down/up/side`).
- [ ] Obiekty `ResourceNode` (`PollenGrain` w Koronie, `AlgaeCluster` w wilgotnych tunelach) ze zmianą koloru prześwitu w brzuchu (`GutTintSprite`).
- [ ] `SoftBarrier` blokujący skrót między strefą zrzutu po wietrze a starą bazą (do przekucia sztyletami).
- [ ] `GrowSpot` w bazie: zasadzenie glonów -> po jednym cyklu timelapse/deszczu pojawia się kępka uzupełniająca nawilżenie.
- [ ] Docelowy HUD w stylu starego drewna i mosiądzu (`HUD.tscn`: szklana fiolka wilgoci, medalion pogody, minimalistyczne ikony ekwipunku z ramką `NinePatchRect`).
- [ ] Podstawowe audio: stłumiony szum mchu w tle, miękkie kroki, wyraźny plusk i opór wody, dźwięk sztyletów, narastający wiatr podczas suszy.
- **Kryterium zaliczenia (DoD):** Pełny, klimatyczny przebieg od bazy, przez ciasne tunele i Koronę, aż po suszę, porwanie przez wiatr, przebicie skrótu i uprawę glonów w oświetlonej lampami norce.

---

## Świadome cięcia (NIE implementować w MVP)
- Brak drzewka rozwoju, linienia i rozbudowanego craftingu z wieloma recepturami.
- Brak pełnej warstwy Podłoża (okrzemki, mikroplastik) i przeciwników/fauny (nicienie, wrotki, skoczogonki).
- Brak systemu budowania/przestawiania dowolnych mebli przez gracza (w MVP wystrój norki jest ułożony na stałe na mapie).
- Brak systemu zapisu/wczytywania (`SaveSystem`).
