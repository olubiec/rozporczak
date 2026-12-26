# Źródła i licencje dźwięku

Każdy plik dodany do `assets/audio/` dostaje tu wiersz (AUDIO_SPEC §1): tylko materiał własny albo
CC0 / licencja komercyjna pozwalająca na użycie w grze.

| Plik | Autor / narzędzie | Źródło | Licencja | Data |
|---|---|---|---|---|
| `music/mus_*.ogg`, `music/sting_*.ogg` (14 plików) | Rozporczak / `ai-music-studio` (`build_audio_spec_music.py`) | Oryginalna synteza i modelowanie fizyczne DSP + impuls `assets/impulse_responses/small_wood_room.wav` (CC0 / własny) | Własny (Original) | 2026-12-26 |
| `ambience/amb_*.ogg` (5 plików) | Rozporczak / `ai-music-studio` (`build_audio_spec_sfx_amb.py`) | Oryginalna synteza tła + próbki CC0 z `assets/foley_cc0/water/` | Własny + CC0 | 2026-12-26 |
| `sfx/*.ogg` (155 plików, 72 grupy) | Rozporczak / `ai-music-studio` (`build_audio_spec_sfx_amb.py`) | Oryginalne mikro-foley DSP + paczki CC0 (Kenney Impact/Interface/RPG Audio, Openverse CC0 `earth_moss`, `water`, `quartz_wood`) | Własny + CC0 | 2026-12-26 |

## Pliki zastane (`.wav`)

`sfx/*.wav` i `ambience/*.wav` sprzed AUDIO_SPEC: źródło do uzupełnienia.
