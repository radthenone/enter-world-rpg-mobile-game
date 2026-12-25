# Grafika i licencje

Repozytorium jest publiczne: tylko własne zasoby (MIT) albo z licencją pozwalającą na udostępnianie.

## Styl

**Malowana złota godzina:** ciepłe słońce z lewej, chłodny fioletowy cień, plamy farby, delikatny kontur, bez połysku.
Blender liczy tylko warstwy (kolor, słońce, normalne, głębia), a obraz składa z nich `golden()` w `tools/blender/common.py`.
Tam zmienia się kolory światła dla całego świata. Cień leży w tym samym pliku pod rysunkiem. Szyby i lampy są w dzień zgaszone,
a nocny blask to osobne obrazki z `glow.py`. Kolory naszych modeli są w skryptach z mrocznej palety, na dzienne zamienia je `day()`.
Lochy mają osobny, ponury rysunek (`dungeon.py`): mroczna paleta bez zamiany na dzienną, szare niebo i kontur (`common.DRAWN = True`).
Każda kraina ma ściany, bramy, podłogę i własne rekwizyty. Można wyrenderować tylko wybrane nazwy, `--install` podmienia to, co znajdzie.

## Świat (`tools/blender/`)

Polecenia i kolejność: [tools/blender/README.md](../tools/blender/README.md). Czasy przy 4 procesach: cały świat z wnętrzami
ok. 20 min, lochy ok. 6 min. Renderuj w tle i przenoś częściami, `install.py` i `world.py --install` to umieją.

- **Modele Quaternius (`kit.py`):** część domów, karczma, stajnia, rośliny, skały, meble i pokoje są składane
  z trzech paczek MegaKit Standard (CC0): Medieval Village, Stylized Nature, Fantasy Props z [quaternius.com](https://quaternius.com).
  Paczki (ponad 400 MB) nie leżą w repozytorium, linki są w pamięci projektu. `KIT` wskazuje folder z podfolderami `village`,
  `nature` i `props` z plikami glTF. Moduł ściany ma 2 m, czyli kafelek, a piętro 3 m. Dom to jedno wywołanie `house()`.
- **Nasze bryły** (zamek, katedra, warownia, mury, baszty, port, cmentarze) są w `scenery.py` i `world.py`, w tym samym świetle.
- **Wnętrza (`rooms.py`):** moduły ścian w siedmiu stylach (pełna, okno, przejście, niski skrawek), drzwi, schody, podłogi bez szwu
  i dodatkowe meble. Końcówka `_w` to model odwrócony na wschód. Meble wspólne z miasteczkiem robi nadal `scenery.py`.
- **Runo** (trawa, liście, kwiaty, kamyki): rendery `runo_*` składa `runo.py` w jeden atlas `assets/world/runo.png`.

- **Nocny blask (`glow.py`):** z modeli budynków robi maski szyb i ognia, a z gotowych rysunków odblask na ścianach (`assets/glow`).
  Po zmianie budynku puść go od nowa dla tej nazwy. Nowy budynek dopisz do `NAMES`.
- **Ziemia:** `ground_textures.py` robi malowane tekstury (światło: `GOLDEN`), a łączy je shader w `scripts/world/world.gd`
  według mapy rodzajów ziemi (piksel na kafelek, `_draw_kinds`). Stąd miękkie brzegi, pobocza i koleiny. Kafelki z `ground.py`
  dają już tylko kształt i kolizję wody.
- Dwie bryły w jednej płaszczyźnie dają czarne plamy. `box()` sam je rozsuwa, przy `tube()` zostaw 2–4 mm różnicy.

## Postacie i potwory (`tools/blender3d/`)

Moduł `bpy` 5.x oraz numpy, scipy i Pillow:

```sh
python tools/blender3d/people.py assets/3d/models/hero         # ok. 3 min, pobiera modele bazowe z npm
python tools/blender3d/monsters.py /tmp/potwory                # ok. 10 min
python tools/blender3d/flatten_monsters.py /tmp/potwory assets/3d/models/monsters   # tekstury rysunkowe
python tools/blender3d/vehicles.py /tmp/pojazdy                # konie i pojazdy, 12 s
```

- Dziesięć potworów to gotowe modele CC0 z OpenGameArt. `import_monsters.py ŹRÓDŁA WYNIK [nazwy]` (ok. 1 min) sprowadza je do jednej siatki,
  jednego obrazu i ruchów `idle`, `walk`, `attack`, `death`; rozmiar, kolor i animacje opisuje słownik `MODELS`.
  Źródła i licencje: `assets/3d/models/monsters/LICENSE.md`. Bestiary Quaterniusa ma licencję QAL, która nie pozwala
  trzymać modeli w publicznym repozytorium.
- Z `/tmp/potwory` skopiuj też `*.glb` i `glow.json`, jeśli zmieniły się modele. Plików `*_a.png` i `*_n.png` nie commituj.
- `people.py` składa postać: `vroid.py` (ciało, twarze, usta, fryzury), `hero.py` (szkielet i animacje),
  `anime.py` i `wardrobe.py` (narzędzia do ubrań). Przedmioty na postać robią `chests`, `hands_feet`, `hats`, `hangings`.
- Import `f.glb` i `m.glb`: bez LOD-ów i bez wymuszania stycznych (`ensure_tangents=false`), inaczej części się rozjadą
  przy składaniu.

## Które budynki są z czego

- Własne modele (`world.py`, `scenery.py`), w świetle złotej godziny: zamek, mury i bramy, katedra, warownia, ratusz, gildia, kuźnia,
  wiatrak, domy kamienne, `stara_1`–`stara_4`, `stary_dom`, `dom_niebieski`, `dom_fioletowy`.
- Z modeli Quaternius (`kit.py`): karczma, stajnia, chaty, `kamienica_1`–`kamienica_4`, `dom_czerwony`, `dom_zielony`.
- Ulice mieszają oba rodzaje: listy `l` i `r` w `STYLES` (`world_map.gd`) są brane po kolei, więc sąsiedzi się różnią.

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

- **Świat:** modele Quaternius na CC0 (wolno wszystko, także bez podpisu), reszta własna na MIT.
- **Postacie:** modele VRoid wolno zmieniać i rozpowszechniać, ale nie są na MIT. Warunki:
  `assets/3d/models/hero/LICENSE.md`. Nowy model bazowy dopisz tam i do `SOURCES` w `vroid.py`.
- **Potwory:** własne na MIT albo z OpenGameArt na CC0: `assets/3d/models/monsters/LICENSE.md`.
- Szkielet animacji korzysta z danych MakeHuman CC0 (`tools/blender/makehuman/LICENSE.md`).
- Wszystkie postacie są dorosłe i ubrane. Nie kopiuj postaci, strojów ani symboli z istniejących anime i gier.
