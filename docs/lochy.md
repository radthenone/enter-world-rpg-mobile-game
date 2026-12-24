# Lochy i łupy

- 22 wejścia przy drogach, w losowych miejscach, z poziomem na mapie. Po pokonaniu bossa loch znika,
  a nowy otwiera się gdzie indziej (`scripts/dungeon/dungeon_run.gd`, `dungeon_sites.gd`).
- 11 poziomów z ziarna (`dungeon_level.gd`), rysuje je `dungeon.gd`. Poziomy 6 i 10 to strefy spokoju
  (leczenie, gotowanie, sen, portal). Po śmierci bohater budzi się w ostatniej z nich.
- Dwa wyglądy na loch (1–6 i 7–11) z sześciu; wyglądy i bossowie: `dungeon_themes.gd`.
- Mapka i interfejs lochu: `dungeon_hud.gd`.
- **Uwaga:** zmiana `_build` w `dungeon_level.gd` psuje zapisane lochy (skrzynie i grupy są zapisane numerami).

## Łupy (`scripts/loot/`)

Złoto i losowe przedmioty z poziomem i czterema stopniami rzadkości. Leżą na ziemi, przy pełnym plecaku
pomagają towarzysze.
