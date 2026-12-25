# Walka, role, potwory, sterowanie

## Role i rozwój

- Rycerz (`knight`), mag (`mage`), łowca (`ranger`), łotrzyk (`traveler`): `scripts/rpg/classes.gd`.
  Każda rola ma osobny poziom (maks. 60), skille i ekwipunek.
- 8 skilli na rolę, odblokowania na poziomach 1, 1, 3, 5, 7, 10, 13, 16. Pierwszy to podstawowy atak bez many.
- Skille: `scripts/rpg/skills.gd` (rodzaje opisane w nagłówku; nowy skill to zwykle tylko wpis w `ALL`).
  Celują same w najbliższego wroga, przytrzymany przycisk powtarza cios.
- Umiejętności bierne za punkty (1 na poziom od drugiego), w tym „Kupiec”: `scripts/rpg/hero.gd`.
- Śmierć zabiera 10% doświadczenia bieżącego poziomu i budzi w najbliższym mieście (w lochu: w ostatnim obozie).

## Potwory

- Spis 21 rodzajów, statystyki i klasy: `scripts/rpg/monsters.gd`. Zachowanie: `monster.gd`; wspólna zdolność walki gracza,
  towarzyszy i potworów: `fighter.gd`. Nowy rodzaj to wpis w `ALL` i model w `assets/3d/models/monsters`.
- **Klasy F–SSS** (`RANKS`) są obok poziomów: mnożą życie, obrażenia, doświadczenie i łupy względem klasy podstawowej rodzaju.
  Na wyższych poziomach częściej trafia się lepszy okaz. Od klasy B potwór ma cechy (`TRAITS`: szybki, pancerny, ognisty, mroźny,
  krwiopijca, miażdżący), od A zawsze zostawia przedmiot. Klasa i poziom są nad głową, kolor mówi, jak groźny.
  Klasa bossa tylko ostrzega, jego siła jest w opcji `boss`.
- **Ruch i nawyki** to pola w `ALL`: krążenie (`circle`), uderz i odskocz (`skirmish`), lot zygzakiem (`weave`), ucieczka rannego
  (`coward`), gojenie (`regen`), powstanie z martwych (`rise`), młode po śmierci (`split`), wybuch albo opary ciała (`burst`).
  Wręcz bije jeden cel najwyżej trzech naraz (`CROWD`), reszta krąży.
- Skille potworów mają zapowiedź na ziemi (`wind`, `delay`), żeby dało się uskoczyć. Nowe rodzaje: `pool`, `breath`, `burrow`.
- **Poziom świata** (`Monsters.world_level`): 1–30 według odległości od Popielnego Rynku, ale okolica dogania bohatera
  (jego poziom minus 2, dalej od domu więcej). To samo robią lochy (`DungeonRun.monster_level`).
- **Doświadczenie** (`Progress.xp_to_next`): ok. 15 potworów swojego poziomu na pierwszy awans, 75 na dziesiątym, 210 na trzydziestym.

## Rozmieszczenie na mapie (`scripts/world/wilds.gd`)

- Watahy mieszkają na leśnych polanach (`WorldMap.lair`: jeden kwadrat 16×16 kafelków, polana o promieniu 5–6 bez drzew i krzaków).
  Rozbita wraca po 2,5 min.
- Na polach i cmentarzach oraz w pasie 6 kafelków wokół nich (też bez drzew) chodzi stado 14 potworów, a przy zleceniu zawsze
  o 5 więcej, niż zostało do wybicia (najwyżej 24). Co 14 s przychodzą dwa nowe, poza zasięgiem wzroku.
- Gdy bohater ma zlecenie na konkretny rodzaj, w okolicach, w których on żyje, trafia się częściej.
- Zmiana polan przesuwa drzewa, więc puść od nowa zdjęcie mapy ([grafika.md](grafika.md)).
- W miastach jest bezpiecznie.
- Sprawdzenie: `tools/check_monsters.gd` i `tools/check_notices.gd` ([uruchamianie.md](uruchamianie.md)).

## HUD i sterowanie

- `scripts/ui/hud.gd`: portret, mapka, stały joystick w lewym dolnym rogu, 8 kwadratów skilli w prawym dolnym
  (`skill_pad.gd`), przycisk światła, ekran Postać (`hero_screen.gd`).
- Układ i wielkość przycisków ustawia się w Menu (`pad_layout.gd`).
- **Nie zmniejszaj** przycisków (przy 1280×720: skill 114 px, joystick 290, kulka 136) i nie stawiaj na nich
  nowych elementów: właściciel nie trafiał w mniejsze. Przycisk działania jest na dole na środku.
- Klawiatura: WASD/strzałki, 1–8, spacja, E, K, I, M.

## Światło gracza

- `scripts/character/hero_lamp.gd` (`Player.lamp`), stały czar bez many: rycerz i łotrzyk trzymają w lewej ręce pochodnię
  (tarcza wędruje na plecy, statystyki bez zmian), nad magiem z tyłu po lewej wisi kulka, łowcę oświetlają amulet i świetliki,
  bo potrzebuje obu rąk. Barwa, siła i zasięg: `KINDS`.
- Po ciemku zapala się samo. Przycisk zapala i gasi, a wybór obowiązuje do najbliższej zmiany z dnia w mrok lub odwrotnie.
- Scena podaje mrok przez `lamp.dark` (świat: `atmosphere.gd`, loch: zawsze 1, wnętrza: 1 w kryptach i piwnicach) i słabą
  poświatę przy zgaszonym świetle przez `lamp.ambient`. Nie dodawaj graczowi osobnego `PointLight2D`.
- Na siedząco pochodnia jest odłożona i nie świeci.

## Efekty

`scripts/rpg/fx.gd` rysuje cięcia, kręgi i pociski pełnym kolorem z ciemną obwódką. Nie używaj sumowania świateł
(`BLEND_MODE_ADD`): na jasnej trawie takie efekty znikają. `Fx.vivid()` nasyca kolor skilla.
