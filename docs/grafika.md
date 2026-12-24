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
python tools/blender3d/people.py assets/3d/models/hero         # ok. 1 min, pobiera modele bazowe z npm
python tools/blender3d/monsters.py /tmp/potwory                # ok. 10 min
python tools/blender3d/flatten_monsters.py /tmp/potwory assets/3d/models/monsters   # tekstury rysunkowe
python tools/blender3d/nature.py assets/3d/models
python tools/blender3d/town.py assets/3d/models 64             # ok. 8 min, wypala światło
```

- Z `/tmp/potwory` skopiuj też `*.glb` i `glow.json`, jeśli zmieniły się modele. Plików `*_a.png` i `*_n.png` nie commituj.
- `people.py` składa postać: `vroid.py` (ciało, twarze, usta, fryzury z modeli VRoid), `hero.py` (szkielet i animacje),
  `anime.py` i `wardrobe.py` (narzędzia do ubrań). Suwaki sylwetki i kształty ust to klucze kształtu.
- **Licencja postaci:** modele VRoid wolno zmieniać i rozpowszechniać, ale nie są na MIT. Warunki:
  `assets/3d/models/hero/LICENSE.md`. Nowy model bazowy dopisz tam i do `SOURCES` w `vroid.py`.
- Import `f.glb` i `m.glb`: bez LOD-ów i bez wymuszania stycznych (`ensure_tangents=false`), inaczej części się rozjadą
  przy składaniu. Miasteczko i potwory mają LOD-y włączone.
- Wszystkie postacie są dorosłe i ubrane. Nie kopiuj postaci, strojów ani symboli z istniejących anime i gier.
