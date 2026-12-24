# Generator grafiki (Blender jako moduł Pythona)

```sh
uv venv -p 3.13 /tmp/bl && uv pip install -p /tmp/bl/bin/python bpy numpy pillow
/tmp/bl/bin/python tools/blender/scenery.py /tmp/sc        # budynki, rekwizyty, meble, pokoje
/tmp/bl/bin/python tools/blender/install.py /tmp/sc        # kopiuje do assets/ i ustawia sceny
/tmp/bl/bin/python tools/blender/world.py /tmp/wr           # miasta i rekwizyty dużej mapy
/tmp/bl/bin/python tools/blender/world.py --install /tmp/wr # kopiuje je do assets/world
/tmp/bl/bin/python tools/blender/ground.py assets/tiles/podloze.png
/tmp/bl/bin/python tools/blender/characters.py assets/characters   # warstwy postaci (długo)
/tmp/bl/bin/python tools/blender/equipment.py assets/equipment    # przedmioty, zawsze po zmianie postaci
/tmp/bl/bin/python tools/blender/poses.py                         # siedząca poza postaci i przedmiotów, też po zmianie postaci
/tmp/bl/bin/python tools/blender/camp.py /tmp/camp                # śpiwory, kociołek i kłoda
/tmp/bl/bin/python tools/blender/npc.py assets/npc                # mieszkańcy, konie i pojazdy (ok. 10 min przy 4 procesach)
/tmp/bl/bin/python tools/blender/monsters.py assets/monsters      # potwory; po nazwie renderuje jednego
```

Renderowanie działa na samym procesorze. Kilka procesów naraz (po jednej nazwie) skraca czas.

## Format warstw postaci

- `world/<warstwa>.png`: klatki 192×240 (2 px na piksel świata), 12 kolumn (4 postoju, 8 chodu),
  8 wierszy (kierunki, od „w dół ekranu” zgodnie z ruchem wskazówek zegara).
- `portrait/<warstwa>.png`: klatki 480×600 do kreatora, 4×2, po jednej na kierunek.
- To nie są gotowe kolory: R to jasność, G i B to udział koloru 1 i 2.
  Barwi je `scripts/character/character.gdshader`.

## Ekwipunek

`equipment.py` bierze ciało, szkielet i ruch z `characters.py`. Warstwy przedmiotów mają ten sam układ klatek,
ale arkusze są przycięte do wspólnego prostokąta. Plik `<model>.json` mówi, gdzie wycinek leży w pełnej klatce
(x, y, szerokość, wysokość). Nowy przedmiot w innych kolorach nie wymaga renderowania, wystarczy wpis w
`scripts/items/items.gd`.

## Mieszkańcy, konie i pojazdy

`npc.py` używa ciała i strojów z `characters.py`, ale każdy NPC to jeden arkusz z gotowymi kolorami, więc gra
rysuje go jednym duszkiem. Wygląd ludzi opisuje słownik `PEOPLE`, a konie i pojazdy `OTHERS`.
Układ klatek opisuje początek pliku. Nowe arkusze importujemy jako lossy (`compress/mode=1`).

## Potwory

`monsters.py` ma własne modele. Arkusz to 20 kolumn (3 postój, 8 chód, 5 atak, 4 śmierć) i 5 kierunków,
pozostałe trzy kierunki gra robi odbiciem. Po zmianie gęstości w `SPECS` popraw `density` w `scripts/rpg/monsters.gd`.
