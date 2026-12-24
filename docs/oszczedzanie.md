# Oszczędzanie tokenów

Każde wywołanie narzędzia wysyła ponownie całą dotychczasową rozmowę, więc najwięcej kosztują długie wątki
i duże wyniki, które w nich zostają.

## Zasady dla Claude

- **Sprawdzanie gry:** `tools/check.sh` (3D: `tools/check.sh 3d`) zamiast ręcznego importu. Sam import bez cache
  wypisuje ponad 80 KB, skrypt tylko błędy. Pełne logi są w `build/logs/`, czytaj je przez `grep` lub `tail`.
- **Inne głośne polecenia** (rendery Blendera, pip, eksport): wyjście do pliku, na ekran `tail -n 20` albo same błędy.
- **Czytanie:** najpierw `rg -n`, potem potrzebny fragment. Plików ponad 400 linii (`world_map.gd`, `dungeon.gd`,
  większość `tools/blender*/`) nie czytaj w całości bez potrzeby.
- **Szukaj przez `rg` ze ścieżką** (`rg -n wzór .`): pomija pliki z `.ignore`. `grep -r` ich nie pomija, a jedno
  trafienie w `assets/3d/models/town.json` to ponad 200 KB w jednej linii. Tak samo działa linia `tile_map_data`
  w `scenes/town/town.tscn`, więc wyniki z tego pliku przycinaj (`cut -c1-200`).
- **Obrazy:** kilka ujęć sklej w jeden arkusz i oglądaj raz. Nie otwieraj po kolei arkuszy i tekstur z `assets/`.
- **Czekanie:** długi render puść w tle i sprawdź po zakończeniu, bez odpytywania.
- **Dokumentacja:** czytaj tylko pliki z tabeli w `CLAUDE.md`, które dotyczą zadania. W pamięci projektu trzymaj
  tylko to, czego nie ma w `docs/` (linki, ustalenia robocze), nie kopie dokumentacji.
- **Wątki:** nowy temat to nowy wątek. Subagentów używaj tylko na prośbę właściciela.

## Czego nie robić

`.claude/settings.json` (hooki, uprawnienia, `env`) nie działa w chmurowych wątkach projektu
([opis](https://code.claude.com/docs/en/settings#settings-in-cloud-sessions)), więc oszczędności opieraj na skryptach,
`.ignore` i tym pliku.
