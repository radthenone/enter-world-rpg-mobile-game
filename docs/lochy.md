# Lochy i łupy

- 22 wejścia przy drogach, w losowych miejscach, z poziomem na mapie. Po pokonaniu bossa loch znika,
  a nowy otwiera się gdzie indziej (`scripts/dungeon/dungeon_run.gd`, `dungeon_sites.gd`).
- Każdy loch ma **jeden styl** od góry do dna, z siedmiu: katakumby z kości, krypta, zatopione kanały, otchłań,
  pajęcza jaskinia, lodowa grota, kopalnia. Barwy, jeziora, wystrój, potwory i nazwy: `dungeon_themes.gd`.
- 11 poziomów z ziarna (`dungeon_level.gd`), rysuje je `dungeon.gd`. Poziom to 6–12 osobnych sal z litą ścianą między nimi,
  połączonych korytarzami na dwa kafelki. W wyjściach stoją bramy (`gates`), każda z dwóch połówek, żeby przejść pod łukiem.
  Styl `halls` ma sale prostokątne, `caves` nierówne pieczary.
- Każda sala dostaje jeden pomysł (`_dress`): jezioro, kolumny, rzędy pod ścianami albo coś na środku. Grupy potworów
  stoją tylko w salach, nie w korytarzach.
- **Jeziora** (krew, ściek, błoto, smoła, czarny lód, lawa) rysuje shader z maski, więc brzeg jest nierówny, z osadem i kożuchem.
  Nie rysuj cieczy kafelkami: właściciel odrzucił czarne romby.
- **Światło:** loch jest ciemny, ale czytelny (`dark` w stylu), z jednym ogniem w sali. Poziomy 6 i 10 to strefy spokoju
  (leczenie, gotowanie, sen, portal): jasne i ciepłe, z kręgiem koszy z ogniem. Po śmierci bohater budzi się w ostatniej z nich.
- **Poziom potworów** rośnie w głąb, a loch poniżej poziomu bohatera dogania go (`DungeonRun.monster_level`). Czempion grupy ma klasę wyższą o dwa.
- Mapka i interfejs lochu: `dungeon_hud.gd`.
- **Uwaga:** zmiana układu w `dungeon_level.gd` psuje zapisane lochy (skrzynie i grupy są zapisane numerami).
  Podnieś wtedy `LAYOUT` w `dungeon_run.gd`: stare znaczniki znikną, a odkryte obozy zostaną.
- Sprawdzenie układów: `godot --headless --path . -s tools/check_dungeons.gd` (ok. 15 s), z `-- kosci 3` rysuje plan poziomu.

## Łupy (`scripts/loot/`)

Złoto i losowe przedmioty z poziomem i czterema stopniami rzadkości. Leżą na ziemi, przy pełnym plecaku
pomagają towarzysze.
