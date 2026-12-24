# Postać i ekwipunek (2D)

## Wygląd

- Kreator (`scripts/creator/`): fryzura, strój, kolory skóry, włosów, stroju i dodatków. Strój to zarazem **rola**.
  Opcje i zapis: `scripts/character/appearance.gd`. Zmiana w grze: Menu, „Wygląd i rola”.
- Postać (`scripts/character/character.gd`) składa się z warstw: ciało, strój, włosy, przedmioty. Warstwy barwi
  `character.gdshader` (R to jasność, G i B to udział koloru 1 i 2). Grafiki postaci nie importuj jako lossy.
- Cios to na razie sam ruch ciała w `Character.attack()`, bez osobnych klatek zamachu.

## Ekwipunek

- 10 miejsc na postaci, plecak 24. Każda rola ma własny zestaw (`scripts/items/equipment.gd`).
- Spis przedmiotów i zestawy startowe: `scripts/items/items.gd`. Ekran: `scripts/ui/inventory_screen.gd`.
- Statystyki przedmiotów liczą się w walce (`Hero.stats()`), rzecz z plecaka można rozbić na złoto.
- Nowy przedmiot w innych kolorach nie wymaga renderu, wystarczy wpis w `items.gd`.

Po zmianie modelu lub ruchu postaci trzeba od nowa wyrenderować ekwipunek i siedzące pozy
(zob. [grafika.md](grafika.md)).
