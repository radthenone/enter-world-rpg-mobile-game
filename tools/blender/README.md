# Generator grafiki (Blender jako moduł Pythona)

```sh
uv venv -p 3.13 /tmp/bl && uv pip install -p /tmp/bl/bin/python bpy numpy pillow scipy OpenEXR
export KIT=/tmp/kit                                        # modele Quaternius: village/, nature/, props/ z plikami glTF
/tmp/bl/bin/python tools/blender/scenery.py /tmp/sc        # budynki, rekwizyty, meble
/tmp/bl/bin/python tools/blender/install.py /tmp/sc        # kopiuje do assets/ i ustawia sceny
/tmp/bl/bin/python tools/blender/rooms.py /tmp/ro          # ściany, podłogi, drzwi i meble wnętrz (ok. 4 min w 4 procesach)
/tmp/bl/bin/python tools/blender/rooms.py --install /tmp/ro
/tmp/bl/bin/python tools/blender/runo.py /tmp/sc            # atlas trawy, kwiatów i kamyków
/tmp/bl/bin/python tools/blender/world.py /tmp/wr           # miasta i rekwizyty dużej mapy
/tmp/bl/bin/python tools/blender/world.py --install /tmp/wr # kopiuje je do assets/world
/tmp/bl/bin/python tools/blender/glow.py /tmp/gl            # nocne szyby budynków (po scenery.py i world.py)
/tmp/bl/bin/python tools/blender/glow.py --install /tmp/gl  # składa je z rysunkami w assets/glow
/tmp/bl/bin/python tools/blender/ground.py assets/tiles/podloze.png        # maska dróg i wody
/tmp/bl/bin/python tools/blender/ground_textures.py assets/tiles/ground    # malowana trawa, bruk, droga, woda, pole
/tmp/bl/bin/python tools/blender/camp.py /tmp/camp                # śpiwory, kociołek i kłoda
/tmp/bl/bin/python tools/blender/dungeon.py /tmp/du && /tmp/bl/bin/python tools/blender/dungeon.py --install /tmp/du
```

Renderowanie działa na samym procesorze. Kilka procesów naraz (po jednej nazwie) skraca czas.

Obrazy importujemy jako lossy (`compress/mode=1`), poza maską `podloze.png`.

Postaci i pojazdów ten folder już nie renderuje. `characters.py`, `monsters.py` i `npc.py` zostały jako źródło kształtów
(szkielet, bryły potworów, konie i wozy) dla skryptów z `tools/blender3d/`. Opis: [docs/grafika.md](../../docs/grafika.md).
