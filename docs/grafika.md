# Grafika i licencje

Repozytorium jest publiczne: tylko własne zasoby (MIT) albo z licencją pozwalającą na udostępnianie.
Ludzie w 2D powstają na modelu MakeHuman CC0 (`tools/blender/makehuman/LICENSE.md`). Styl może przypominać
mobilne ARPG, ale bez zasobów z cudzych gier.

## 2D (`tools/blender/`)

Polecenia, kolejność i format arkuszy: [tools/blender/README.md](../tools/blender/README.md). Najważniejsze:

- po zmianie postaci: `characters.py`, potem `equipment.py` i `poses.py` (inaczej rzeczy nie pasują do ciała);
  po dużej zmianie wyglądu także `npc.py`;
- lochy: `dungeon.py` (potem `--install`), ikony skilli: `tools/skill_icons.py`.

Czasy przy 4 procesach: ekwipunek ok. 15 min, lochy ok. 12 min, NPC ok. 10 min, pozy ok. 3 min. Renderuj w tle.
Arkusze NPC mają gęstość 1.2 i 1.0 (przy 1.6 zajmowały 184 MB pamięci), golem i demon mają inną gęstość niż reszta
potworów, zapisaną też w `scripts/rpg/monsters.gd`.

## 3D (`tools/blender3d/`)

Moduł `bpy` 5.x oraz numpy, scipy i Pillow. Kolejność:

```sh
python tools/blender3d/textures.py assets/3d/textures
python tools/blender3d/hero.py assets/3d/models                # ok. 4 min
python tools/blender3d/monsters.py assets/3d/models/monsters   # ok. 10 min
python tools/blender3d/nature.py assets/3d/models assets/3d/textures
python tools/blender3d/town.py assets/3d/models 64             # ok. 8 min, używa posągu z hero.py
```
