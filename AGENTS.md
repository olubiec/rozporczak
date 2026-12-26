# AGENTS.md: zasady dla Anti-Gravity

Pracujesz nad grą **Rozporczak** (Godot 4.7, GDScript, 320×180). Ten plik czytasz przed każdym zadaniem.

## Co robisz

- **Twoje zadania:** [`docs/TASKS.md` → sekcja „Anti-Gravity”](docs/TASKS.md#anti-gravity). Teraz otwarte są AG-17, AG-18 i AG-19.
- Bierz je z góry listy.
- Feel, ruch, pędzel, wodę i kamerę robi Claude (zadania `C-xx`). **Nie zmieniaj** jego katalogów (tabela „Własność katalogów” w TASKS.md).

## Źródła prawdy

1. [`docs/SPEC.md`](docs/SPEC.md): reguły (najpierw §0.4: co gra robi inaczej) i przypadki brzegowe `M#-E#`. Każdy przypadek brzegowy Twojego systemu musi mieć asercję w teście.
2. [`docs/LOOPS.md`](docs/LOOPS.md): wytyczne W1–W11. Nie wolno ich łamać.
3. [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md): mapa kodu i teren.
4. [`docs/ART_BIBLE.md`](docs/ART_BIBLE.md): grafika.

Gdy SPEC jest niejasny albo się sprzeciwia sam sobie, **nie zgaduj**. Dopisz pytanie pod zadaniem w TASKS.md (`> PYTANIE: ...`) i weź inne zadanie.

## Twarde zasady

1. **Zero liczb na sztywno.** Czytaj z `Tuning.feel` / `Tuning.economy` / `Tuning.world`. Nowe liczby dopisuj tylko do `src/resources/tuning/WorldTuning.gd` (nadpisania w `data/tuning/world.tres`).
2. **Emituj sygnały z SPEC §17**, nie wołaj `Juice` ani drgań kamery. Efekty dokłada Claude.
3. Wodę dotykasz tylko przez API `WaterSim` (TASKS, kontrakt, punkt 3).
4. Jedzenie liczysz w **kęsach** (SPEC §0.4), jako `int`.
5. Kod, nazwy plików i zasoby po angielsku. Dokumentacja i komentarze w `docs/` po polsku.
6. Przed usunięciem pliku: `grep -rn "<NazwaPliku>" src tools` i usuń odwołania.
7. Przed commitem przejdź wszystkie testy: `tools/run_tests.sh`.
8. Jedno zadanie = jeden commit lub mała seria. Tytuł commita zaczyna się od ID: `AG-02: algae patch system`.
9. Zaktualizuj status w TASKS.md: `[ ]` → `[~]` → `[x]`. Zadanie jest `[x]` dopiero po przeglądzie feelu przez Claude (C-11). Do tego czasu zostaw `[~]` i dopisz `> GOTOWE DO PRZEGLĄDU`.
10. Dokumenty: dziewięć obowiązujących plików jest w `docs/`, spis w [`docs/README.md`](docs/README.md). Wykonany plan przenieś do `_archiwum/plany/`, nie zostawiaj go obok zasad.
11. Grafiki, która wypada z gry, nie usuwaj: przenieś ją do `_archiwum/grafika/<data>_<co to>/`. Gra nie może niczego ładować z `_archiwum/`.
