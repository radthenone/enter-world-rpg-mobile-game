# Architektura

## Start i sceny

- `scenes/boot.tscn` (`scripts/boot.gd`): bez zapisanego wyglądu otwiera kreator, inaczej ostatnio zapisane miejsce
  (`SavePoint.resume()`).
- `scenes/main.tscn`: świat. Węzły: `World` (duża mapa), `Town` (Popielny Rynek, `scenes/town/town.tscn`),
  `DungeonSites`, `Crowd`, `Wilds`, `Player`, `Atmosphere`, `HUD`, `GateWatch`, `Doors`.
- `scenes/interior.tscn` (wnętrza, układane z planów `FloorPlans`), `scenes/dungeon.tscn` (poziom lochu), `scenes/creator.tscn` (kreator).
- Przejścia między scenami zawsze przez `Travel` (`scripts/world/travel.gd`).

## Układ kodu

| Folder | Zawartość |
| --- | --- |
| `scripts/rpg/` | walka, role, skille, potwory, poziomy |
| `scripts/items/`, `scripts/loot/` | przedmioty, ekwipunek, łupy |
| `scripts/character/` | wygląd bohatera i jego zapis |
| `scripts/ui/` | HUD, ekrany, mapa |
| `scripts/world/`, `scripts/town/` | mapa świata, wnętrza, potwory w terenie, miasteczko |
| `scripts/npc/`, `scripts/tavern/` | mieszkańcy, pojazdy, karczma, gildia, zamek, złoto |
| `scripts/party/`, `scripts/quests/`, `scripts/camp/` | towarzysze, misje, obóz, głód |
| `scripts/dungeon/` | lochy |
| `scripts/figures/` | żywe modele postaci i potworów, kreator |
| `tools/` | generatory grafiki i skrypty buildów (Godot ich nie importuje) |

Klasy mają `class_name` i komentarz `##` na górze pliku. Autoloadów nie ma: stan trzymają statyczne
`current()` (np. `Hero.current()`, `Adventure.current()`, `Equipment.current()`).

## Współrzędne

Logika liczy w pikselach rzutu izometrycznego 2:1. `Travel.iso(x, y)` przelicza kafelek na piksele
(kafelek 128×64). Odległości po ziemi liczy `Combat.distance()` (pion ekranu razy 1.6).
Warstwy kolizji: 1 ściany, 2 bohaterowie, 4 potwory.

## Styki między systemami

- Porę dnia podaje `DayTime` (`hour()`, `night()`, `is_day()`, `outside()`, `bedtime()`), mrok wokół gracza `Atmosphere.dark`.
- Złoto trzyma `Adventure.current()` (`earn`, `pay`).
- `Monster.spawn(rodzic, rodzaj, poziom, miejsce, opcje)` tworzy potwora, `Combat.bus().monster_killed` zgłasza zabicie,
  `monster.zone` to „las”, „pole” albo „cmentarz” (na tym opierają się misje).
- Zlecenia gildii: `Adventure.jobs`, postęp liczy `Missions` (słucha `monster_killed`, lochy wołają `reached_depth()` i `boss_killed()`).
- Misje mieszkańców: `Adventure.errands`, zasady w `Errands`, podpięte pod te same wywołania `Missions` (zabicia, lochy).
  `Adventure.news` pokazuje ważny napis na HUD, `Adventure.tracked` to śledzona misja.
- Kto mieszka w którym budynku i czy da się do niego dojść bez klucza, mówi `Household.of()`, a listę budynków `Household.buildings()`.
- `Resident.hire(giver)` robi z postaci zleceniodawcę ze znaczkiem, `Resident.shop` kupca.
- XP rozdaje `Combat.share_xp` (ustawia je drużyna), śmierć bohatera może przejąć `Combat.on_hero_death` (lochy).
- `hud.add_menu_button(napis, działanie, opis)` dodaje pozycję do Menu, `hud.toast()` pokazuje napis.
- Przedmioty czytaj przez `Items.data(id)`, nie `Items.ALL[id]`: rzeczy z łupów mają id `wzór~poziom~rzadkość~ziarno`.
- `WorldMap` po `build()` daje `TOWNS`, `CITIES`, `GATES`, `ROADS`, `BUILDINGS`; z tego liczą się trasy NPC.

## Zapisy (`user://`)

`appearance.cfg` (wygląd), `hero.cfg` (poziomy i skille na rolę), `equipment.cfg`, `controls.cfg` (układ przycisków),
`adventure.cfg` (złoto, zlecenia, misje, przepustki, zakupy), `survival.cfg` (głód), `party.cfg`, `dungeons.cfg`,
`checkpoint.cfg` (miejsce startu), `time.cfg` (godzina).
