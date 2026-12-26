# ROADMAP — etapy MVP

> **Archiwum.** Wykonany plan lub stara wersja, nie obowiązuje. Aktualny stan: [`docs/README.md`](../../docs/README.md).

Wizja: [`VISION.md`](../../docs/VISION.md). Pętle i wytyczne W1–W11: [`LOOPS.md`](../../docs/LOOPS.md).
Twarda specyfikacja i przypadki brzegowe: [`SPEC.md`](../../docs/SPEC.md). Podział zadań (Claude / Anti-Gravity): [`TASKS.md`](../../docs/TASKS.md).

| Etap | Claude (feel) | Anti-Gravity |
|---|---|---|
| 1 | C-00…C-09 | AG-01, AG-02 |
| 2 | C-10, C-11, C-13 | AG-03…AG-08 |
| 3 | C-07 (przejście mapy), C-11 | AG-09, AG-10 |
| 4 | C-11, C-12 | AG-11…AG-16 |
| cały czas | | AG-17 grafika, AG-18 dźwięki |
Etap jest skończony, gdy przechodzą jego testy headless i spełnia kryterium odbioru.

## Etap 0 — Teren ✅
Skończona kępka, gradient stref, 3 materiały, shader materiału, kolizja w blokach 64 px, API pędzla (`InfiniteMoss.apply_brush`).
- Test: `tools/tests/VerifyTerrain.tscn` (14 asercji: granice, ściana krawędzi, udziały materiałów, kopanie, lepienie, kwarc niekopalny, szwy chunków, pędzel < 12 ms).
- Udziały materiałów (seed 12345): torf 60%, filc 28%, kwarc 12%.

## Etap 1 — Test frajdy (30 s)
1. **Pędzel gracza**: celowanie myszą w zasięgu ~40 px. LPM kopie, PPM lepi.
   - Grudki trafiają do udźwigu 4 (W2); kopanie kosztuje 0,2 µg (W3).
   - Nie da się lepić w komórce gracza.
   - Filc wymaga Sztyletów II, kwarc odbija (dźwięk + iskra).
2. **Woda na siatce 8 px**: spływ, wyrównywanie poziomu, wsiąkanie w torf, stanie na filcu i kwarcu (W5). Mapa wilgoci w promieniu 2 komórek.
3. **Skubanie**: kępka z losową masą, kęs 1 µg co 0,5 s, widoczne kurczenie, zalążek (W4).
4. **Ubite ścieżki** 1,5× (W9).

Odbiór: nowa osoba w 3 minuty sama przekopuje kanał, widzi spływ wody i skubie kępkę. Pytamy ją: „chcesz grać dalej?”.

## Etap 2 — Dzień (5 min)
1. Dzień 300 s z fazami i **pogodą dnia** (W10). Sen w każdej chwili w schronie (W6).
2. Przeskok: odrost zależny od wilgoci, cap, obumieranie po 2 suchych dniach, koszt nocy.
3. Sadzenie zalążków, spiżarnia 40 µg.
4. **Zapis**: `TerrainChunk.edits` + stan wody, upraw i spiżarni.

Odbiór: 3 dni z rzędu z innym planem dnia. Spam snu się nie opłaca (test headless: 10 nocy bez zbioru = spiżarnia pusta, uprawy na capie).

## Etap 3 — Mapa
Mgła wojny, przesuwanie myszą, znaczniki, stan upraw i wody, licznik „zdążysz do schronu”, zajmowanie nisz.

Odbiór: gracz planuje dzień z mapy, a nie z pamięci.

## Etap 4 — Rok (1 h)
1. Stemple komór (W7): 3 beczułki, Źródło, 1–2 misy z filcu.
2. Domownicy z kosztem utrzymania.
3. Wielka Susza i wynik roku.

Odbiór: playtest 60 min z metrykami z [`LOOPS.md`](../../docs/LOOPS.md#co-mierzyć-na-playteście).

## Porządki w kodzie (przy okazji etapów 1–2)
Wykonuje Anti-Gravity: AG-01 (etap 1) i AG-08 (etap 2).
Kod starej pętli (linienie, jajka, kolonia, porwanie przez wiatr, ręczna mapa przekroju) jeszcze działa i ma testy. Zastępujemy go, nie łatamy.

| Co | Pliki | Kiedy |
|---|---|---|
| Ręczna mapa przekroju | `MossCrossSection.*`, `OrganicMass.*` (jeszcze używana przez `TerrainDetailer`), `tools/build_moss_cross_section.gd`, `verify_mvp.gd` | etap 1: test MVP przepisany na `InfiniteMoss` |
| Linienie, jajka, kolonia | `BurrowColony.gd`, `BurrowMenu.gd`, części `GameState` i `ShelterSpot`, `verify_core_loop.gd` | etap 2: zastępuje je spiżarnia i domownicy |
| Porwanie przez wiatr, cysty | `WindDropPoint.*`, `SilicaCyst.gd` | etap 2 |
| Stare uprawy i bariery | `GrowSpot.*`, `SoftBarrier.*` (zastępuje je pędzel i zalążki) | etap 1–2 |
