# Postać i ekwipunek

## Wygląd (2D)

- Kreator (`scripts/creator/`): fryzura, strój, kolory skóry, włosów, stroju i dodatków. Strój to zarazem **rola**.
  Opcje i zapis: `scripts/character/appearance.gd`. Zmiana w grze: Menu, „Wygląd i rola”.
- Postać (`scripts/character/character.gd`) składa się z warstw: ciało, strój, włosy, przedmioty. Warstwy barwi
  `character.gdshader` (R to jasność, G i B to udział koloru 1 i 2). Grafiki postaci nie importuj jako lossy.
- Cios to na razie sam ruch ciała w `Character.attack()`, bez osobnych klatek zamachu.

## Kreator 3D

- `scripts/view3d/creator_3d.gd`, scena `scenes/view3d/creator.tscn` (`Travel.CREATOR`). Najpierw płeć i rola, potem
  karty Sylwetka, Twarz, Oczy i Włosy. „Losuj” zmienia wygląd, nie rolę. Wraca się tu z gry przez Menu, „Wygląd i rola”.
- Wybór: 2 płcie, 4 role, budowa ciała, biust (u kobiet), 5 twarzy, 8 ust, 4 kształty i 8 kolorów oczu, 10 fryzur,
  kolory włosów, skóry i ubrania. Liczby są w `CharacterAppearance.COUNTS`.
- Zapis jest wspólny z 2D. Wersja 2D ma mniej fryzur i kolorów, więc bierze najbliższe (`FLAT_COUNTS`, `FLAT_HAIR`).
- Nowe kształty dodaje się w `tools/blender3d/vroid.py` (`MOUTHS`, `HAIRS`), zob. [grafika.md](grafika.md).

## Ekwipunek

- 10 miejsc na postaci, plecak 24. Każda rola ma własny zestaw (`scripts/items/equipment.gd`).
- Początek jest skromny: proste ubranie, drewniany miecz z tarczą z desek, kawał patyka, prosty łuk albo stary nóż.
  Plecak jest pusty.
- Spis przedmiotów i zestawy startowe (`STARTING`): `scripts/items/items.gd`. Ekran: `scripts/ui/inventory_screen.gd`.
- Statystyki przedmiotów liczą się w walce (`Hero.stats()`), rzecz z plecaka można rozbić na złoto.
- Nowy przedmiot w innych kolorach nie wymaga renderu, wystarczy wpis w `items.gd`.

Na modelu 3D widać na razie tylko strój i broń startową roli, zdobyte rzeczy zmieniają same statystyki.

Po zmianie modelu lub ruchu postaci 2D trzeba od nowa wyrenderować ekwipunek i siedzące pozy
(zob. [grafika.md](grafika.md)).
