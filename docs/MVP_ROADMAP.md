# MVP Roadmap — Plan realizacji (Kroki M1–M4)

Celem MVP jest zbudowanie **jednego pionowego wycinka kępki mchu** (ok. 3–4 ekrany wysokości, 2–3 szerokości) dającego 5 minut kompletnej, grywalnej pętli. Po ukończeniu M4 oceniamy *vibe* i *feeling* przed pisaniem zaawansowanych systemów.

---

## Kamień milowy M1: Laboratorium ruchu i fizyki (Greybox)
**Cel:** Samo sterowanie niesporczakiem na kolorowych prostokątach ma być przyjemne i responsywne.

- [ ] Inicjalizacja projektu Godot 4.3+ z ustawieniami `480x270`, filtr `Nearest`, warstwy kolizji 1–6.
- [ ] Utworzenie autoloadów `EventBus.gd`, `GameState.gd` oraz pustego `WeatherManager.gd`.
- [ ] Implementacja `Player.tscn` z bazowym `StateMachine.gd`.
- [ ] Stany `CrawlState`, `ClimbState` (wspinaczka po `ClimbableStem`) i `SwimState` (z oporem napięcia powierzchniowego przy wychodzeniu z `WaterZone`).
- [ ] Implementacja zmiennej `hydration` + prosty pasek testowy w `HUD.tscn`.
- [ ] Stany `CurlingState` (1.5 s przytrzymania) -> `TunState` (staczanie się jako kulka, pauza wysychania) + kara `DehydratedState` przy spóźnieniu.
- **Kryterium zaliczenia (DoD):** Da się płynnie przejść z pełzania na łodygę, wpaść do kropli wody, przebić się przez jej krawędź i zwinąć w kulkę z wyraźnym wyczuciem ciężaru.

---

## Kamień milowy M2: Vertical Slice i klimat mikroskopu
**Cel:** Gra na jednym screenie od razu wygląda jak świat pod mikroskopem.

- [ ] Narysowanie w Aseprite bazowych sprajtów niesporczaka w kolorze półprzezroczystego bursztynu (`idle`, `crawl`, `climb`, `swim`, `curl_in`, `tun_idle`).
- [ ] Podstawowy tileset `16x16` (ciemny torf na dół, łodygi i liście do środka, jasna korona na górę) + grafika łodygi wspinaczkowej.
- [ ] Zbudowanie mapy `VerticalSliceMVP.tscn` z trzema strefami pionowymi:
  - Dół: ciemna szczelina z okruchem zasobów i wilgocią.
  - Środek: przytulna norka startowa (baza), 2 kieszenie wodne, korytarze łodyg.
  - Góra: nasłoneczniona korona mchu (strefa `EXPOSED`) z ziarnami pyłku i oddaloną strefą zrzutu po prawej stronie mapy.
- [ ] Warstwy paralaksy (rozmyte tło, rozmyty pierwszy plan), oświetlenie `PointLight2D` od góry, cząsteczki unoszących się pyłków (`GPUParticles2D`) oraz shader wody (`water.gdshader`).
- **Kryterium zaliczenia (DoD):** Przejście z mrocznego podłoża przez zieloną gęstwinę w jasną koronę daje natychmiastowe wrażenie miniaturowej skali.

---

## Kamień milowy M3: Susza, Timelapse i porwanie przez wiatr
**Cel:** Wdrożenie unikalnego haczyka gry — presji zwinięcia na czas i konsekwencji wiatru.

- [ ] Logika `WeatherManager.gd`: automatyczny cykl `HUMID` -> `DRYING_WARNING` (wizualne ocieplenie światła + wiatr) -> `DROUGHT`.
- [ ] Rozmieszczenie stref `ExposureZone` (`SHELTERED`, `PARTIAL`, `EXPOSED`) na mapie MVP.
- [ ] Sekwencja `TimelapseState` + `TimelapseOverlay.tscn` (przyspieszony ruch światła i chmur, losowanie porwania przez wiatr zależnie od strefy).
- [ ] Umieszczenie 2 punktów `WindDropPoint` i 1 alternatywnej wnęki `ShelterSpot` po przeciwnej stronie mapy.
- [ ] Impuls zmysłowy pod klawiszem `Q` (wskazuje kierunek do aktywnej bazy) oraz opcja przejęcia nowej wnęki jako bazy.
- **Kryterium zaliczenia (DoD):** Zwinięcie się na otwartym szczycie podczas suszy wywołuje timelapse i potrafi wyrzucić gracza w odległą kieszeń wodną; zwinięcie w norce bezpiecznie przeczekuje suszę.

---

## Kamień milowy M4: Pętla zbierania, sztylety i dźwięk
**Cel:** Zamknięcie pełnej, 5-minutowej grywalnej pętli.

- [ ] Stan `PierceState` + animacja wysuwania sztyletów gębowych.
- [ ] Obiekty `ResourceNode` (ziarno pyłku w koronie, glony w gęstwinie) z efektem zmiany koloru brzucha (`GutTintSprite`).
- [ ] Przeszkoda `SoftBarrier` blokująca skrót między punktem zrzutu po wietrze a starą bazą (do przebicia sztyletami).
- [ ] `GrowSpot` w bazie: zasadzenie glonów -> po jednym cyklu timelapse/deszczu pojawia się kępka dająca zapas nawilżenia.
- [ ] Minimum audio: delikatny szum mchu w tle, plusk przy wejściu/wyjściu z wody, miękki dźwięk przebierania łapkami, dźwięk sztyletów i narastający szum wiatru przy suszy.
- **Kryterium zaliczenia (DoD):** Gracz startuje w bazie, rusza po pyłek na szczyt, podejmuje decyzję podczas suszy, wraca (lub zakłada nową norkę po porwaniu przez wiatr), przebija skrót i sadzi glony w kryjówce.

---

## Świadome cięcia (NIE robić w MVP!)
Aby prototyp powstał szybko i nie ugrzązł w rozroście funkcji, poniższe elementy są zablokowane do czasu ukończenia M4:
- Brak drzewka rozwoju i craftingu z wieloma recepturami.
- Brak AI wrogów (nicienie, ameby) i wrotków.
- Brak symulacji przelewania wody między kafelkami.
- Brak zapisu/wczytywania gry (`SaveSystem`) i menu głównego z rozbudowanymi opcjami.
- Brak dodatkowych biomów i cyklu pór roku.
