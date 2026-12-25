# Postać i ekwipunek

## Kreator

- `scripts/figures/creator.gd`, scena `scenes/creator.tscn` (`Travel.CREATOR`). Najpierw płeć i rola, potem karty
  Sylwetka, Twarz, Usta, Oczy, Włosy, Kolory. „Losuj” zmienia wygląd, nie rolę. Wraca się tu z gry przez Menu, „Wygląd i rola”.
- Panel ma być czytelny na telefonie: ciemny tekst na kremowym tle, napisy od 28 px, przyciski od 72 px (przy 1280×720).
  Układ zmienia się sam na pionowy.
- Wybór: 2 płcie, 4 role (strój to zarazem **rola**), budowa ciała, biust (u kobiet), 5 twarzy, 8 ust, 4 kształty i 8 kolorów
  oczu, 10 fryzur, kolory włosów, skóry i ubrania. Liczby i zapis: `scripts/character/appearance.gd` (`COUNTS`).
- Nowe kształty dodaje się w `tools/blender3d/vroid.py` (`MOUTHS`, `HAIRS`), zob. [grafika.md](grafika.md).

## Ekwipunek

- 10 miejsc na postaci, plecak 24. Każda rola ma własny zestaw (`scripts/items/equipment.gd`).
- Początek jest skromny: proste ubranie, drewniany miecz z tarczą z desek, kawał patyka, prosty łuk albo stary nóż.
  Łowca ma też amulet „Świetliki lasu” (starsze zapisy dostają go raz). Światło łowcy działa także bez amuletu,
  zob. [walka.md](walka.md). Plecak jest pusty.
- Spis przedmiotów i zestawy startowe (`STARTING`): `scripts/items/items.gd`. Ekran: `scripts/ui/inventory_screen.gd`.
- **Założone rzeczy widać na postaci** w ekwipunku, na portrecie i w świecie (poza pierścieniem). `model` to nazwa części
  z `people.py`, `colors` to jej trzy barwy. Hełm chowa fryzurę, chyba że przedmiot ma `keeps_hair`.
- Ikona to rysunek tej samej części (`assets/items/<id>.png`). Nowy przedmiot to wpis w `items.gd` i `tools/bake_icons.gd`.
- Statystyki przedmiotów liczą się w walce (`Hero.stats()`), rzecz z plecaka można rozbić na złoto.

## Przedmioty a role

- `classes` w `items.gd` mówi, kto może nosić rzecz (bez tego pola każdy). Każda rola ma swoją broń, nakrycie głowy
  i ubranie: rycerz płyty i tarcze, mag szaty, kapelusze i kostury, łowca łuki i kaptur, łotrzyk sztylet, chustę i skórę.
- Łup pasuje do roli gracza (`scripts/loot/loot.gd`). Dopóki na którymś miejscu jest pustka albo rzecz startowa, przedmioty
  wypadają częściej (40% zamiast 16%) i trafiają właśnie w to miejsce: najpierw broń, ubranie, nakrycie głowy.
  Od poziomu 8 co piąty łup jest dla innej roli, na sprzedaż.
