# Art Bible — Miękki Pixel Art 3/4 i „Mikro-Chata Przyrodnika”

## 1. Kierunek wizualny i referencje
Estetyka łączy trzy konkretne filary:
1. **Ciasny, bogaty w detale podziemny pixel art 3/4 (*Core Keeper* / *Eastward*):** Gęste, organiczne ściany tuneli z wyraźnym przekrojem (górna krawędź + frontowa ścianka z ziemi, korzonków i zwisającego mchu). Półmrok korytarzy rozbijają ciepłe ogniska światła.
2. **Przytulny, miękki bohater z wyraźnymi detalami (*Core Keeper* / *Stardew Valley*):** Pulchny, sympatyczny niesporczak w ciepłym bursztynie, na tyle duży, by było widać miękkie fałdki skóry, 8 krótkich łapek z pazurkami i półprzezroczyste wnętrze.
3. **Rzemiosło starego domu w bazie i interfejsie (klimat starych wnętrz z *Wiedźmina* w mikroskali):** Ciemne, usłojone drewno, mosiężne okucia, postarzany papier, bogate detale mebli oraz ciepłe lampy z ozdobnymi kloszami (w skali niesporczaka zbudowane z kory, gałązek, kapeluszy grzybów i łupin).

---

## 2. Parametry techniczne (Godot 4 + Aseprite)
- **Rozdzielczość natywna viewportu:** `480 x 270 px` (16:9, czyste skalowanie całkowite x4 do 1080p).
- **Rozmiar kafla świata (`TileMapLayer`):** `16 x 16 px`.
- **Wysokość frontowej ścianki 3/4:** `16 px` (1 kafel wysokości widocznego przekroju ziemi/korzeni pod górną krawędzią ściany).
- **Filtr tekstur:** `Nearest` (ostre, czytelne piksele; miękkość budowana przez paletę barw, przesunięcie odcieni i oświetlenie 2D, nie przez rozmycie sprajtów).
- **Klatka robocza bohatera w Aseprite:** `32 x 32 px` (optyczny rozmiar ciała ok. `22 x 16 px` w widoku bocznym i `18 x 22 px` w widoku przód/tył — bohater zajmuje ok. 1.3–1.5 kafla, dzięki czemu detale są w pełni czytelne).

---

## 3. Wytyczne przebudowy sprajtu niesporczaka (Aseprite)

Aby bohater był miękki, „misiowy” i przyjemny dla oka (a nie kanciasty jak gąsienica), obowiązują ścisłe zasady rysowania:

1. **Sylwetka „wodnego misia”, nie robaka:**
   - Krótszy, grubszy, mocno zaokrąglony owal ciała.
   - **Zakaz ostrych garbów na obrysie grzbietu:** Grzbiet tworzy jedną płynną, łagodną linię. Fałdki i segmentację ciała zaznaczamy *wewnątrz* bryły za pomocą delikatnych linii cienia i wcięcia na max 1 piksel.
   - **Łapki i pazurki:** 4 pary krótkich, zaokrąglonych, pulchnych łapek (nie ostrych kolców). Na końcach każdej łapki 1–2 piksele jasnego kremu (`#FFF0C2`) sugerujące drobne pazurki.
   - **Pyszczek i oczka:** Wyraźny, zaokrąglony, lekko wysunięty pyszczek; oczka jako czytelne ciemne koraliki (`1x2` lub `2x2 px` z jasnym 1-pikselowym odbiciem światła w widoku z przodu/3/4).
2. **Kolorowy kontur i Hue Shifting (zakaz czystej czerni `#000000`):**
   - Górny obrys (od strony światła) rysowany ciepłym, nasyconym brązem/ciemnym bursztynem (`#7A3B18`).
   - Najciemniejszy kontur (`#421E12`) występuje **tylko** pod brzuchem, między łapkami i w najgłębszych cieniach.
   - Unikamy *pillow shadingu* (ciemnego obramowania równego dookoła) — światło pada miękko z góry-przodu, tworząc mokry, jasnomiodowy refleks na grzbiecie.
3. **Naturalny prześwit w brzuchu (efekt żelki):**
   - Zamiast jednej jednolitej zielonej plamy, treść jelita malowana jest 2–3 odcieniami przygaszonej, ciepłej oliwki wtopionej w bursztyn i przykrytej półprzezroczystym, jasnym blikiem na powierzchni oskórka.
4. **Stan `TUN` (beczułka) i odwodnienie:**
   - W beczułce kolor **nie ucieka w brudny szarobrąz** — staje się głębszym, szlachetnym, matowo-miedzianym bursztynem z wyraźnymi, przytulnymi zmarszczkami zwiniętych segmentów.
5. **Żywa animacja (efekt „waddle”):**
   - Podczas chodu tułów **nie stoi sztywno** — kołysze się i opada o `1 px` w rytm naprzemiennego ruchu łapek, z delikatnym `1 px` rozciągnięciem w przód.

### Wymagane animacje bohatera (3 kierunki: `down`, `up`, `side` odbijany lustrzanie)
1. `idle_down`, `idle_up`, `idle_side` (4 klatki, 5 FPS) — lekkie „oddychanie” ciała (`1 px` w pionie) i drobny ruch przednich pazurków.
2. `crawl_down`, `crawl_up`, `crawl_side` (6 klatek, 8 FPS) — miękkie, kołyszące drepczenie z wyraźną pracą 8 łapek.
3. `swim_down`, `swim_up`, `swim_side` (4 klatki, 6 FPS) — powolne wiosłowanie i rozciągnięta sylwetka w wodzie.
4. `pierce_down`, `pierce_up`, `pierce_side` (4 klatki, 12 FPS) — krótkie cofnięcie tułowia i błysk dwóch jasnych sztyletów gębowych z pyszczka.
5. `curl_in` (6 klatek, czas łączny `1.5 s`, uniwersalna lub z `side`) — wciąganie łapek pod brzuch i zwijanie w bursztynową kulkę.
6. `tun_idle` (2 klatki, 2 FPS) — nieruchoma, zwarta beczułka z minimalnym połyskiem.
7. `dehydrated` (3 klatki) — przyklapnięta, wysuszona sylwetka po szoku osmotycznym.

---

## 4. Paleta barw (Bursztyn, Gęsty Mech i Stare Drewno)

### Bohater — Bursztynowy Niesporczak
| Rola | Hex | Zastosowanie |
| :--- | :--- | :--- |
| Mokry refleks / pazurki | `#FFF0C2` | Połysk grzbietu, końcówki pazurków, sztylety |
| Jasny miód | `#F5BE62` | Górna część ciała, światło na fałdkach |
| Ciepły bursztyn (baza) | `#DE8B35` | Główny odcień oskórka |
| Rdzawy cień | `#A64E22` | Fałdki wewnętrzne, łapki w cieniu, podbrzusze |
| Kontur górny | `#7A3B18` | Miękki obrys od strony światła |
| Kontur dolny / akcent oczu | `#421E12` | Podstawa łapek, dół brzucha, oczy |
| Beczułka (`TUN`) | `#B86628` / `#7D3D19` | Szlachetny, matowy ciemny bursztyn (bez szarego błota) |
| Prześwit brzucha (glony / pyłek) | `#7EA84E` / `#FFE36E` | Delikatna poświata wewnątrz ciała |

### Środowisko — Tunele, Mech i Woda
| Strefa / Element | Hex (od cienia do światła) | Uwagi |
| :--- | :--- | :--- |
| **Głęboki cień ścian (void/tło)** | `#0D120F`, `#16201A` | Pusta masa ziemi/mchu poza korytarzami |
| **Podłoże tuneli (ziemia, torf)** | `#291F19`, `#3D2E24`, `#574233` | Ciepłe, organiczne brązy; dużo drobnych korzonków i kamyczków |
| **Ściany mchu i gałązek** | `#1B3325`, `#2E5438`, `#4E7D48`, `#78A856` | Gęste sploty na frontowych ściankach 3/4 |
| **Korona mchu (słońce / UV)** | `#85B851`, `#BED968`, `#F5EFA8` | Ciepłe, jasne, lekko prześwietlone plamy słońca |
| **Woda (kieszenie i kałuże)** | `#255E6E`, `#489EAD`, `#B3EAEF` | Półprzezroczysta tafla z jasną krawędzią menisku |
| **Ciepłe światło lamp / grzybów** | `#FFAE42`, `#FFE099` | Miękkie plamy `PointLight2D` rozbijające półmrok tuneli |

### Baza (Stare Drewno) i UI („Gabinet Przyrodnika”)
| Element | Hex (od cienia do światła) | Zastosowanie |
| :--- | :--- | :--- |
| **Stare, rzeźbione drewno** | `#24160E`, `#3D2518`, `#5E3B26`, `#82563A` | Ramki menu, belki stropowe norki, deseczki z kory, meble |
| **Postarzany mosiądz / okucia** | `#6E4E20`, `#A87C32`, `#DFB75B` | Narożniki ramek HUD, oprawa fiolki wilgoci, zawiasy |
| **Pergamin / karty menu** | `#B89E72`, `#D6C198`, `#EBDCB9` | Tło paneli ekwipunku i kart opisowych |
| **Atrament (tekst UI)** | `#291A12` | Czytelny tekst na pergaminie (zamiast czystej czerni) |

---

## 5. Wystrój norki i styl interfejsu (Szczegółowość i klimat)

### Wnętrze norki (mikro-rzemiosło)
W przeciwieństwie do dzikich tuneli, przestrzeń bazy ma wyglądać jak ręcznie urządzone, przytulne wnętrze starej chaty:
- **Podłoga i ściany:** Ułożone deseczki z gładkiej kory, drewniane gałązkowe belki podtrzymujące ziemny strop, małe półeczki wciśnięte w korzenie.
- **Lampy z kloszami (`CozyLamp`):** Zwisające z gałązek lub stojące na pieńkach lampy wykonane z półprzezroczystych, karbowanych kapeluszy grzybów albo wysuszonych kielichów kwiatów z ciepłym świecącym zarodnikiem w środku. Rzucają przytulny, bursztynowo-miodowy krąg światła z delikatnym migotaniem (`PointLight2D`).
- **Drobne detale (propsy):** Mini-skrzynki z wydrążonych łupin nasion, szklane słoiczki z pancerzyków okrzemek, małe dywaniki z gęstego aksamitnego mchu, zwinięte pnącza.

### Menu i HUD (styl starego domu / gabinetu przyrodnika)
- **Ramki UI (`NinePatchRect`):** Ciemne, usłojone, ręcznie rzeźbione drewno z subtelnymi mosiężnymi narożnikami i cieniem pod ramką.
- **Wskaźnik wilgoci (HUD, lewy górny róg):** Ozdobna, mała szklana fiolka w mosiężnej oprawie wypełniona świetlistą turkusową wodą (poziom cieczy opada płynnie, a poniżej 25% fiolka delikatnie drży i wysycha).
- **Wskaźnik pogody (HUD, prawy górny róg):** Mały drewniano-mosiężny medalion/barometr z pikselową ikoną aktualnej fazy (kropla rosy -> ciepłe słońce -> rozgrzana susza/wiatr).
- **Ekran tytułowy / Menu główne:** Scena w czasie rzeczywistym (widok przytulnej, oświetlonej lampami norki w mchu) przykryta z jednej strony eleganckim panelem z ciemnego drewna i postarzanego papieru z ozdobnymi, delikatnymi ramkami.

---

## 6. Warstwy renderowania i oświetlenie (Godot 4)
1. **Z-index `-20` (Podłoże i woda):** Kafelki ziemi/mchu, deseczki z kory w bazie, kałuże z shaderem falowania wody (`water.gdshader`).
2. **Z-index `0` (`YSort` — Główna warstwa gry):** Wszystkie obiekty mają włączone `y_sort_enabled = true`: frontowe ścianki tuneli, łodygi, meble bazy, lampy, zasoby, bariery oraz `Player`. Dzięki temu niesporczak naturalnie przechodzi *za* i *przed* meblami, lampami i krawędziami ścian.
3. **Z-index `+10` (Górne sklepienie / Korony ścian):** Nakładające się na górę korytarzy liście i zwisające korzonki potęgujące uczucie ciasnej jamy.
4. **Z-index `+20` (Światło i atmosfera):** `CanvasModulate` ściemniający dzikie tunele (chłodna, głęboka zieleń `#4A594F`), przełamywany przez ciepłe `PointLight2D` lamp w bazie, snopy słońca wpadające szczelinami z góry oraz `GPUParticles2D` (unoszące się drobinki pyłku i kurzu).
5. **Z-index `+50` (`CanvasLayer` — HUD i filtry ekranu):** Subtelna winieta, dynamiczny filtr odwodnienia (suchy, ciepły odcień na krawędziach poniżej 25% wilgoci) oraz drewniany HUD.
