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

- Spis i statystyki: `scripts/rpg/monsters.gd` (wilk, pająk, szkielet, łucznik, ghul, upiór, bandyta, golem, demon).
  Zachowanie: `monster.gd`; wspólna zdolność walki gracza, towarzyszy i potworów: `fighter.gd`.
- Rozmieszczenie na dużej mapie: `scripts/world/wilds.gd`. Poziom rośnie z odległością od Popielnego Rynku (1–30).
- W miastach jest bezpiecznie. Grupy wracają po 4 min (las) lub 2 min (pola, cmentarze).

## HUD i sterowanie

- `scripts/ui/hud.gd`: portret, mapka, stały joystick w lewym dolnym rogu, 8 kwadratów skilli w prawym dolnym
  (`skill_pad.gd`), Zryw, ekran Postać (`hero_screen.gd`).
- Układ i wielkość przycisków ustawia się w Menu (`pad_layout.gd`).
- **Nie zmniejszaj** przycisków (przy 1280×720: skill 114 px, joystick 290, kulka 136) i nie stawiaj na nich
  nowych elementów: właściciel nie trafiał w mniejsze. Przycisk działania jest na dole na środku.
- Klawiatura: WASD/strzałki, 1–8, spacja, Shift (Zryw), E, K, I, M.

## Efekty

`scripts/rpg/fx.gd` rysuje cięcia, kręgi i pociski pełnym kolorem z ciemną obwódką. Nie używaj sumowania świateł
(`BLEND_MODE_ADD`): na jasnej trawie takie efekty znikają. `Fx.vivid()` nasyca kolor skilla.
