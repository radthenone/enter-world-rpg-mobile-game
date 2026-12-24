# Generator grafiki postaci

Grafika w `assets/characters/` powstaje z prostych brył 3D (`figure.gd`), renderowanych
w rzucie izometrycznym (kamera ortograficzna, 30°). Nie używa żadnych cudzych plików,
więc jest objęta licencją MIT repozytorium.

```sh
godot --path . --audio-driver Dummy -s res://tools/character_renderer/render.gd
# tylko wybrane warstwy:
godot --path . -s res://tools/character_renderer/render.gd -- hair_long outfit_mage
```

Potrzebne jest okno z OpenGL (w kontenerze: `xvfb-run -a`), tryb `--headless` nie renderuje.

## Format

- `world/<warstwa>.png`: klatki 192×240 (2 px na piksel świata), 12 kolumn (4 postoju, 8 chodu),
  8 wierszy (kierunki, od „w dół ekranu” zgodnie z ruchem wskazówek zegara).
- `portrait/<warstwa>.png`: klatki 480×600 do kreatora, 4×2, po jednej na kierunek.
- To nie są gotowe kolory: R to jasność (0 = kontur), G i B to udział koloru 1 i 2.
  Barwi je `scripts/character/character.gdshader`.

Nowa fryzura lub strój: dodaj bryły w `figure.gd`, nazwę warstwy w `render.gd`
oraz pozycję na liście w `scripts/character/appearance.gd` (razem z `COUNTS`).
