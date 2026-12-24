# Generator grafiki (Blender jako moduł Pythona)

```sh
uv venv -p 3.13 /tmp/bl && uv pip install -p /tmp/bl/bin/python bpy numpy pillow
/tmp/bl/bin/python tools/blender/scenery.py /tmp/sc        # budynki, rekwizyty, meble, pokoje
/tmp/bl/bin/python tools/blender/install.py /tmp/sc        # kopiuje do assets/ i ustawia sceny
/tmp/bl/bin/python tools/blender/world.py /tmp/wr           # miasta i rekwizyty dużej mapy
/tmp/bl/bin/python tools/blender/world.py --install /tmp/wr # kopiuje je do assets/world
/tmp/bl/bin/python tools/blender/ground.py assets/tiles/podloze.png
/tmp/bl/bin/python tools/blender/characters.py assets/characters   # warstwy postaci (długo)
```

Renderowanie działa na samym procesorze. Kilka procesów naraz (po jednej nazwie) skraca czas.

## Format warstw postaci

- `world/<warstwa>.png`: klatki 192×240 (2 px na piksel świata), 12 kolumn (4 postoju, 8 chodu),
  8 wierszy (kierunki, od „w dół ekranu” zgodnie z ruchem wskazówek zegara).
- `portrait/<warstwa>.png`: klatki 480×600 do kreatora, 4×2, po jednej na kierunek.
- To nie są gotowe kolory: R to jasność, G i B to udział koloru 1 i 2.
  Barwi je `scripts/character/character.gdshader`.
