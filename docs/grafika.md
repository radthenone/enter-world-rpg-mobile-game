# Grafika i licencje

Repozytorium jest publiczne: tylko własne zasoby (MIT) albo z licencją pozwalającą na udostępnianie.

## Styl

Jak w anime: jasny dzień, płaskie kolory z malowanymi plamami, kontur, bez ziarna i połysku. Kolory w skryptach są jeszcze
z mrocznej palety, a na dzienne zamienia je `day()` w `tools/blender/common.py` (nie rozjaśniaj ich ręcznie w `BUILD`).
Kontur dorysowuje `render_drawn()` z drugiego, szybkiego renderu normalnych i głębi.

## Świat (`tools/blender/`)

Polecenia i kolejność: [tools/blender/README.md](../tools/blender/README.md). Czasy przy 4 procesach: budynki, rekwizyty
i pokoje ok. 40 min, lochy ok. 12 min. Renderuj w tle i przenoś częściami, `install.py` i `world.py --install` to umieją.

- **Ziemia:** `ground.py` robi tylko maskę (bruk, droga, woda, pole), `ground_textures.py` malowane tekstury,
  a łączy je shader w `scripts/world/world.gd`. Nowy rodzaj ziemi to nowa tekstura i kanał maski.
- Dwie bryły w jednej płaszczyźnie dają czarne plamy. `box()` sam je rozsuwa, przy `tube()` zostaw 2–4 mm różnicy.

## Postacie i potwory (`tools/blender3d/`)

Moduł `bpy` 5.x oraz numpy, scipy i Pillow:

```sh
python tools/blender3d/people.py assets/3d/models/hero         # ok. 3 min, pobiera modele bazowe z npm
python tools/blender3d/monsters.py /tmp/potwory                # ok. 10 min
python tools/blender3d/flatten_monsters.py /tmp/potwory assets/3d/models/monsters   # tekstury rysunkowe
python tools/blender3d/vehicles.py /tmp/pojazdy                # konie i pojazdy, 12 s
```

- Z `/tmp/potwory` skopiuj też `*.glb` i `glow.json`, jeśli zmieniły się modele. Plików `*_a.png` i `*_n.png` nie commituj.
- `people.py` składa postać: `vroid.py` (ciało, twarze, usta, fryzury), `hero.py` (szkielet i animacje),
  `anime.py` i `wardrobe.py` (narzędzia do ubrań). Przedmioty na postać robią `chests`, `hands_feet`, `hats`, `hangings`.
- Import `f.glb` i `m.glb`: bez LOD-ów i bez wymuszania stycznych (`ensure_tangents=false`), inaczej części się rozjadą
  przy składaniu.

## Arkusze z modeli (Godot)

Po zmianie postaci, ubrań albo przedmiotów puść od nowa (pod `xvfb-run`):

```sh
godot --path . -s tools/bake_people.gd -- /tmp/pojazdy    # assets/npc: ludzie, konie, pojazdy (ok. 2 min)
godot --path . -s tools/bake_icons.gd                     # assets/items: ikona każdego przedmiotu (5 s)
godot --path . -s tools/bake_map.gd -- /tmp/mapa           # zdjęcie całego świata w kwadratach (ok. 30 s; na 4 rdzeniach
                                                          # szybciej w czterech procesach: /tmp/mapa 0 4 … /tmp/mapa 3 4)
python tools/map_tiles.py /tmp/mapa                       # assets/map: trzy wielkości obrazu mapy (lossy 0.8)
python tools/map_icons.py                                 # assets/ui/map: znaczki na mapę i szyldy (z mipmapami)
```

Wygląd mieszkańców opisuje słownik `PEOPLE` w `bake_people.gd`. Ikony skilli: `tools/skill_icons.py`.

## Licencje

- **Postacie:** modele VRoid wolno zmieniać i rozpowszechniać, ale nie są na MIT. Warunki:
  `assets/3d/models/hero/LICENSE.md`. Nowy model bazowy dopisz tam i do `SOURCES` w `vroid.py`.
- Szkielet animacji korzysta z danych MakeHuman CC0 (`tools/blender/makehuman/LICENSE.md`).
- Wszystkie postacie są dorosłe i ubrane. Nie kopiuj postaci, strojów ani symboli z istniejących anime i gier.
