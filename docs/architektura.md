# Architektura

## Start i sceny

- `scenes/boot.tscn` (`scripts/boot.gd`): bez zapisanego wyglądu otwiera kreator, inaczej ostatnio zapisane miejsce
  (`SavePoint.resume()`). W 3D pierwsze uruchomienie zaczyna się w kreatorze (`Travel.CREATOR`), kolejne w miasteczku.
- `scenes/main.tscn`: świat 2D. Węzły: `World` (duża mapa), `Town` (Popielny Rynek, `scenes/town/town.tscn`),
  `DungeonSites`, `Crowd`, `Wilds`, `Player`, `Atmosphere`, `HUD`, `GateWatch`, `Doors`.
- `scenes/interior.tscn` (wnętrza), `scenes/dungeon.tscn` (poziom lochu), `scenes/view3d/town.tscn` (świat 3D).
- Przejścia między scenami zawsze przez `Travel` (`scripts/world/travel.gd`). `Travel.TOWN` wybiera miasteczko 2D albo 3D.

## Układ kodu

| Folder | Zawartość |
| --- | --- |
| `scripts/rpg/` | walka, role, skille, potwory, poziomy |
| `scripts/items/`, `scripts/loot/` | przedmioty, ekwipunek, łupy |
| `scripts/character/`, `scripts/creator/` | wygląd i kreator |
| `scripts/ui/` | HUD, ekrany, mapa |
| `scripts/world/`, `scripts/town/` | mapa świata, wnętrza, potwory w terenie, miasteczko |
| `scripts/npc/`, `scripts/tavern/` | mieszkańcy, pojazdy, karczma, gildia, zamek, złoto |
| `scripts/party/`, `scripts/quests/`, `scripts/camp/` | towarzysze, misje, obóz, głód |
| `scripts/dungeon/` | lochy |
| `scripts/view3d/` | widok 3D |
| `tools/` | generatory grafiki i skrypty buildów (Godot ich nie importuje) |

Klasy mają `class_name` i komentarz `##` na górze pliku. Autoloadów nie ma: stan trzymają statyczne
`current()` (np. `Hero.current()`, `Adventure.current()`, `Equipment.current()`).

## Współrzędne

Logika liczy w pikselach rzutu izometrycznego 2:1. `Travel.iso(x, y)` przelicza kafelek na piksele
(kafelek 128×64). Odległości po ziemi liczy `Combat.distance()` (pion ekranu razy 1.6).
Warstwy kolizji: 1 ściany, 2 bohaterowie, 4 potwory.

## Styki między systemami

- Złoto trzyma `Adventure.current()` (`earn`, `pay`).
- `Monster.spawn(rodzic, rodzaj, poziom, miejsce, opcje)` tworzy potwora, `Combat.bus().monster_killed` zgłasza zabicie,
  `monster.zone` to „las”, „pole” albo „cmentarz” (na tym opierają się misje).
- XP rozdaje `Combat.share_xp` (ustawia je drużyna), śmierć bohatera może przejąć `Combat.on_hero_death` (lochy).
- `hud.add_menu_button(napis, działanie, opis)` dodaje pozycję do Menu, `hud.toast()` pokazuje napis.
- Przedmioty czytaj przez `Items.data(id)`, nie `Items.ALL[id]`: rzeczy z łupów mają id `wzór~poziom~rzadkość~ziarno`.
- `WorldMap` po `build()` daje `TOWNS`, `CITIES`, `GATES`, `ROADS`, `BUILDINGS`; z tego liczą się trasy NPC.

## Zapisy (`user://`)

`appearance.cfg` (wygląd), `hero.cfg` (poziomy i skille na rolę), `equipment.cfg`, `controls.cfg` (układ przycisków),
`adventure.cfg` (złoto, zlecenia, przepustki), `survival.cfg` (głód), `party.cfg`, `dungeons.cfg`,
`checkpoint.cfg` (miejsce startu).
