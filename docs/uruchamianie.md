# Uruchamianie, testy, buildy

## Godot 4.8-stable

W chmurowym kontenerze `godotengine.org` bywa zablokowane; działa GitHub:
`https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip`
(szablony eksportu: `..._export_templates.tpz` z tego samego wydania).

## Testy

Testów automatycznych nie ma. Sprawdzenie:

```sh
tools/check.sh      # import i krótkie uruchomienie gry 2D
tools/check.sh 3d   # to samo dla wersji 3D
```

Skrypt sam pobiera Godota (albo używa zmiennej `GODOT`), wypisuje tylko błędy, a pełne logi zostawia w `build/logs/`.

- Zrzuty i testy dotyku: `xvfb-run -s "-screen 0 1280x720x24"` z `--resolution 1280x720`
  (w `--headless` dotyk nie trafia w joystick).
- Ostrzeżenie o V-Sync pochodzi z kontenera.

## Przeglądarka

`GODOT=/ścieżka/godot tools/build_web.sh` buduje 2D do `build/web`, z argumentem `3d` wersję 3D do `build/web3d`.
Log eksportu jest obok (`build/web.log`, `build/web3d.log`), na ekran idą tylko błędy.
Paczka gry jest dzielona na `pckNN.js`. Obie wersje są publikowane jako osobne artefakty (podmieniaj pliki
w istniejącym artefakcie, linki są w pamięci projektu). Limity artefaktu: 32 MB na plik i 64 MiB na jedną publikację,
więc paczkę 3D wysyłaj na raty (najpierw nowe `pckNN`, potem `index.html` i reszta).

## Android

`.github/workflows/android.yml` buduje debugowy APK (tylko 2D) przy zmianach innych niż `*.md`, a z `main`
publikuje go w wydaniu `test-apk`. Ustawienia: `export_presets.cfg`. Instrukcja dla ludzi: [README.md](../README.md).

## Ustawienia projektu

Orientacja pozioma, baza 1280×720 (`canvas_items`, `expand`), renderer Compatibility, tekstury ETC2/ASTC,
mysz udaje dotyk.
