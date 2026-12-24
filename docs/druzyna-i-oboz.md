# Towarzysze, misje, głód, obóz, zapis

## Towarzysze (`scripts/party/`)

- Werbuje się ich w karczmach, w drużynie najwyżej 3, reszta czeka bez utraty poziomów (`roster.gd`).
- Sami atakują (`companion_body.gd`). Dwie ścieżki rozwoju na klasę, punkty automatem albo ręcznie,
  plecak 8 miejsc, zbierają łupy (`companion.gd`). Ekran: `scripts/ui/team_screen.gd`.
- XP po równo dla gracza i towarzyszy (50%, 33%, 25%). Pokonany wstaje po chwili.
- `PartyCrew.join(player)` stawia drużynę w dowolnej scenie. `gate_watch.gd` nie wypuszcza z miasta,
  dopóki drużyna się nie zbierze.

## Misje (`scripts/quests/missions.gd`)

Wyprawy z gildii do lasów, na pola, cmentarze i do lochów. Po wzięciu misji drużyna schodzi się do gracza,
po oddaniu się rozchodzi. Zabicia liczą się po `monster.zone`, lochy po `reached_depth()` i `advance("boss")`.

## Głód i obóz (`scripts/camp/`)

- `survival.gd`: wspólny worek z jedzeniem. Głód tylko spowalnia. Mięso i zioła trafiają się po walce.
- `camp.gd`: obóz (namiot, ognisko, śpiwory) tylko poza miastem i z dala od potworów; gotowanie, sen, zapis
  (`camp_menu.gd`).

## Zapis gry

Postępy zapisują się same przy każdej zmianie. `save_point.gd` pamięta dodatkowo miejsce startu
(karczma, pokój, obóz).
