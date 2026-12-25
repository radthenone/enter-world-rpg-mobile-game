# Towarzysze, misje, głód, obóz, zapis

## Towarzysze (`scripts/party/`)

- Werbuje się ich w karczmach, w drużynie najwyżej 3, reszta czeka bez utraty poziomów (`roster.gd`).
- Sami atakują (`companion_body.gd`). Dwie ścieżki rozwoju na klasę, punkty automatem albo ręcznie,
  plecak 8 miejsc, zbierają łupy (`companion.gd`). Ekran: `scripts/ui/team_screen.gd`.
- XP po równo dla gracza i towarzyszy (50%, 33%, 25%). Pokonany wstaje po chwili.
- `PartyCrew.join(player)` stawia drużynę w dowolnej scenie. `gate_watch.gd` nie wypuszcza z miasta,
  dopóki drużyna się nie zbierze.

## Misje mieszkańców (`scripts/quests/`)

- **Kto zleca:** król, dworzanie, służba, straż, karczmarze i goście, domownicy, kowale, urzędnicy, kapłani, kupcy i straż przy bramach.
  Żółty wykrzyknik nad głową (`quest_badge.gd`) to nowa misja, zielony znak zapytania to coś do oddania.
- **Treść:** `errand_book.gd`. Nowa misja to jeden wpis: kto, rodzaj i własne kwestie (prośba, ponaglenie, podziękowanie, słowa odbiorcy).
  Rodzaje: potwory, teren, prowiant, przesyłka (w budynku, w mieście, do innego miasta, także z powrotem), zwiad, głębokość lochu, boss.
- **Zasady:** `errands.gd`. Najwyżej 6 naraz, niezależnie od trzech zleceń gildii. Po wykonaniu ta sama osoba odpoczywa 15 minut,
  a propozycje zmieniają się co 40 minut. Misja, której nie da się wykonać w okolicy, nie jest proponowana. Przesyłki idą tylko do osób,
  do których da się dojść bez klucza. Liczba celów i zapłata rosną z kategorią gracza, trudniejsze dają też przedmiot.
- **Potwory:** w miejscu zaznaczonym na mapie zawsze stoi wataha, której szuka misja (`Wilds._choose`).
- **Dziennik:** `scripts/ui/journal.gd` (Menu albo dotknięcie listy misji pod portretem): śledzenie i porzucanie.
- Po zmianach puść `tools/check_errands.gd`: wykonuje na próbę każdą misję.

## Zlecenia gildii (`scripts/quests/`)

- **Przebieg:** kartka z tablicy, zgłoszenie w okienku (dopiero od tej chwili liczy się postęp i schodzi się drużyna), robota, zapłata
  w okienku dowolnej gildii. List, rozkaz i wieści kończą się same w rozmowie na miejscu. Naraz najwyżej 3 (`Adventure.MAX_JOBS`),
  razem z niezgłoszonymi. Drużyna rozchodzi się po ostatnim zgłoszonym zleceniu. Kartkę można oddać na tablicę lub w okienku.
- **Kategorie F–S:** próg poziomu postaci w `Missions.GRADE_LEVELS` (1, 5, 10, 16, 23, 31, 40). Kategoria ustala zapłatę (`PAY`),
  liczbę celów, głębokość lochu i najniższy poziom potworów, które się liczą (`MONSTER_LEVELS`).
- **Rodzaje:** tabela `Missions.KINDS`. Nowy rodzaj to jeden wiersz: `monster` albo `zone` liczy zabicia (`Missions.killed()`),
  `food` zabiera prowiant z worka przy oddaniu.
- **Tablica:** `notice_board.gd` układa 26–30 kartek na gildię, więc po zdjęciu kilku wisi ich co najmniej 20. Nic nie zapisuje:
  kartka wynika z miasta, miejsca i czasu, a każde miejsce zmienia ją co 20 minut o innej porze. Zdjęta wraca jako nowa po 2 minutach.
  Większość jest z kategorii gracza lub niższych, kilka kusi wyższymi.
- **Ekran:** `scripts/ui/board_screen.gd` (filtry, przewijanie, powiększona kartka) i `notice_card.gd` (wygląd kartki).
- Po zmianie zleceń, potworów lub mapy puść `tools/check_notices.gd`: sprawdza, czy każde zlecenie da się wykonać.

## Głód i obóz (`scripts/camp/`)

- `survival.gd`: wspólny worek z jedzeniem. Głód tylko spowalnia. Mięso i zioła trafiają się po walce.
- `camp.gd`: obóz (namiot, ognisko, śpiwory) tylko poza miastem i z dala od potworów; gotowanie, sen, zapis
  (`camp_menu.gd`).

## Zapis gry

Postępy zapisują się same przy każdej zmianie. `save_point.gd` pamięta dodatkowo miejsce startu
(karczma, pokój, obóz).
