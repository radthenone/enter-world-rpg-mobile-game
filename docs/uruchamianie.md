# Uruchamianie, testy, buildy

## Godot 4.8-stable

W chmurowym kontenerze `godotengine.org` bywa zablokowane; działa GitHub:
`https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip`
(szablony eksportu: `..._export_templates.tpz` z tego samego wydania).

## Testy

Testów automatycznych nie ma. Sprawdzenie:

```sh
tools/check.sh      # import i krótkie uruchomienie gry
```

Skrypt sam pobiera Godota (albo używa zmiennej `GODOT`), wypisuje tylko błędy, a pełne logi zostawia w `build/logs/`.

- Wnętrza: `godot --headless --path . -s tools/check_interiors.gd` (dojście do wszystkich pokoi).
- Lochy: `godot --headless --path . -s tools/check_dungeons.gd` (sale, bramy, dojście do schodów i bossa).
- Potwory: `godot --headless --path . -s tools/check_monsters.gd` (modele, ruchy, skille, klasy, otwarte polany).
- Zlecenia gildii: `godot --headless --path . -s tools/check_notices.gd` (liczba kartek, limit, wykonalność).
- Misje mieszkańców i kupcy: `godot --headless --path . -s tools/check_errands.gd` (zlecenie, znacznik, wykonanie, zapłata, towar, dojście do straganów).
- Pory dnia: `godot --headless --path . -s tools/check_day.gd` (przebieg doby, zapis, okna, liczba świateł).
- Noc mieszkańców: `godot --headless --fixed-fps 30 --path . -s tools/check_night.gd` (drogi do domów, straż, dzwonki, śpiący zleceniodawcy).
- Zrzuty i testy dotyku: `xvfb-run -s "-screen 0 1280x720x24"` z `--resolution 1280x720`
  (w `--headless` dotyk nie trafia w joystick).
- Ostrzeżenie o V-Sync pochodzi z kontenera.

## Przeglądarka

`GODOT=/ścieżka/godot tools/build_web.sh` buduje grę do `build/web`.
Log eksportu jest obok (`build/web.log`), na ekran idą tylko błędy.
Paczka gry jest dzielona na `pckNN.js`. Podmieniaj pliki w artefakcie „Enter World 3D”; artefakt dawnej
gry 2D zostaje bez zmian (linki są w pamięci projektu). Strona (`web/index.html`) wpuszcza do gry dopiero na pełnym ekranie i blokuje poziom;
gdzie przeglądarka tego nie umie (iPhone), prosi tylko o obrócenie telefonu. Limity artefaktu: 32 MB na plik i 64 MiB na jedną publikację,
więc paczkę wysyłaj na raty (najpierw nowe `pckNN`, potem `index.html` i reszta).

## Android

`.github/workflows/android.yml` buduje debugowy APK przy zmianach innych niż `*.md`, a z `main`
publikuje go w wydaniu `test-apk`. Ustawienia: `export_presets.cfg`. Instrukcja dla ludzi: [README.md](../README.md).

## Ustawienia projektu

Orientacja pozioma, baza 1280×720 (`canvas_items`, `expand`), renderer Compatibility, tekstury ETC2/ASTC,
mysz udaje dotyk.
