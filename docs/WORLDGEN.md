# Nieskończony świat z seeda

Główna scena to `src/world/InfiniteMoss.tscn`. Stary, ręcznie ułożony poziom (`MossCrossSection.tscn`) zostaje jako scena testowa dla `tools/tests/VerifyMVP.tscn`.

## Jak to działa (jak w Minecrafcie)
- **Seed.** Cały świat jest funkcją jednej liczby. Ten sam seed daje ten sam świat, nic nie jest zapisywane.
  `-- seed=123` w linii poleceń ustawia seed, **F5** losuje nowy świat, **F6** restartuje bieżący.
- **Nieskończony w poziomie**, pion ma 760 px (Korona < 235, Gęstwina 235–455, Ryzoidy 455–515, Podłoże > 515).
- **Chunki 256 px** (`TerrainChunk`) ładują się wokół gracza (±3) i zwalniają za jego plecami (>6).
  Budowa idzie etapami, po jednym na klatkę: próbkowanie → siatka i kolizja → detale → obiekty → tło.
- **Pole gęstości** `WorldGen.density(x, y)` (> 0 lita masa): wzgórza z 3 oktaw szumu, zniekształcenie brzegu szumem 2D
  (nawisy, nierówności), jaskinie (tunele `|szum| < r`, komory w Podłożu, regiony bez jaskiń), głazy kwarcu,
  liście zwisające z łodyg jak dachy nad norkami. Łodygi (pnie) są tylko wizualne, bez kolizji,
  bo niesporczak nie skacze i pion w poprzek drogi zablokowałby świat.
- **Marching squares** na siatce 8 px zamienia gęstość w kontur. Punkty przecięcia liczone są zawsze w tej samej kolejności,
  więc chunki zszywają się bez szwów. Brzeg wizualny dostaje drobne przesunięcie szumem (organiczny, nierówny),
  kolizja zostaje gładka.
- **Materiał z wysokości.** `organic_moss_world.gdshader` wybiera Koronę / Gęstwinę / Ryzoidy / Podłoże z `y` (granice falują),
  ten sam wzór jest w `WorldGen.biome_at`, żeby ramki i detale pasowały.
- **Detale krawędzi** (listki, ryzoidy, kwarc, krople, jasna linia chodzenia) biorą losowość z hasza komórki,
  nie z kolejności budowy, więc wyglądają tak samo bez względu na to, który chunk je tworzy.
- **Obiekty** per chunk, z seeda chunka: strefy ekspozycji, norki pod nawisami, baseny w jaskiniach, zarodniki,
  pyłek i glony, rzadko miejsce hodowli, punkty zdmuchnięcia przez wiatr.
- **Tło**: `MossBackdropGenerator` per chunk (pędy w oddali) plus dalekie sylwety w `Parallax2D` powtarzanym w nieskończoność.

## Narzędzia
- `tools/dev/world_preview.gd`: obraz kształtu świata z seeda, bez uruchamiania gry.
- `tools/dev/slope_stats.gd`: statystyka nachyleń powierzchni (czy da się przejść).
- `tools/dev/CaptureInfinite.tscn`: zrzuty z kilku miejsc świata i pomiar czasów klatek.
- `tools/dev/WalkTest.tscn`: automatyczny marsz przez szwy chunków.

## Organicznosc wizualna (bez siatek i wielokatow)
- Shader `organic_moss_world`: wspolrzedne materialow sa deformowane domain-warpem (dwie skale), wiec zadna kreska ani komorka nie zostaje prosta.
- Siatka komorek na liściach mchu i regularne zmarszczki torfu zastapione plamami z szumu.
- Ziarna kwarcu (shader) i otoczaki (`TerrainDetailer._quartz`) to obłe bryły z harmonicznych, nie wielokąty.
- Tafle wody: lekko wypukły menisk zamiast płaskiego prostokąta, poligon walidowany triangulacją.
