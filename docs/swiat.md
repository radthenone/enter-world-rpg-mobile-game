# Świat, miasta, mieszkańcy

## Mapa

- Jedna mapa 400×320 kafelków: 7 dużych miast z murami i zamkiem, 8 wiosek, 4 mniejsze miasta, pola i cmentarze.
  Dane: `scripts/world/world_map.gd` (zawsze z tego samego ziarna), rysowanie kawałkami: `world.gd`. Popielny Rynek (kafelki 0–22) to osobna scena `scenes/town/town.tscn`.
- **Pory dnia:** zob. niżej. Cmentarze i bagna (`WorldMap.gloom`) są ciemne o każdej porze: rosną tam suche drzewa, świecą lampy i lata żar.
- Duże miasta mają wspólny układ (`_city`), różnią się domami, kolorem i krainą. Dziedziniec zamku jest zabudowany: po lewej
  plac ćwiczeń, po prawej kuchnia i warsztaty, od bramy do drzwi czerwony dywan. Puste place zapełniaj przez `_scatter`.
- **Lasy i łąki:** gęstość lasu daje `WorldMap.thicket`, drzewa i krzaki mają odmiany (`World.VARIANTS`), a trawę, paprocie, kwiaty
  i kamyki przy drogach rysuje `undergrowth.gd`, jeden węzeł na kawałek mapy, płasko pod postaciami.
- **Mapa świata:** `scripts/ui/big_map.gd` (duża: przesuwanie, szczypanie, przyciski „znajdź najbliższą karczmę”) i
  `map_view.gd` (okrągła mapka). Obraz to miniatura prawdziwej gry w `assets/map`, trzy wielkości, wczytywana po
  kawałku (`map_art.gd`). **Po każdej zmianie wyglądu świata zrób go od nowa** (zob. [grafika.md](grafika.md)).
- **Podpisy:** `WorldMap.marks()` to wspólna lista miejsc (karczma, gildia, kuźnia, ratusz, katedra, zamek, stajnia, dorożka, targ).
  Nowy rodzaj budynku dopisz do `MARK_NAMES` i narysuj mu znaczek w `tools/map_icons.py`. Te same znaczki są na szyldach
  nad drzwiami (`scripts/town/sign_board.gd`, stawia je `doors.gd`). Zwykłe domy nie mają podpisu.
- **Strzałka:** wewnątrz obręczy mapki wskazuje kierunek, a obok jest nazwa i odległość. Prowadzi do miejsca dotkniętego na dużej mapie
  (`MapView.goal`, znika po dojściu), a bez niego do najbliższego znacznika śledzonej misji.
- **Znaczniki misji** liczy `scripts/quests/quest_marks.gd`: jeden lub kilka na misję (do trzech najbliższych legowisk, pól, lochów itd.).
  Widać je na mapce, na dużej mapie (dotknięcie włącza śledzenie) i w świecie nad miejscem (`quest_pins.gd`). Żółty wykrzyknik to cel,
  zielony znak zapytania to powrót po nagrodę. Rozbite legowisko znika z listy, dopóki potwory nie wrócą.
- Ścieżki pod drzwi liczy `_trails()` w `world_map.gd`: od każdego wejścia z `BUILDINGS` do najbliższej ulicy, z ominięciem
  budynków, murów i straganów. Drobiazgi z `MOVABLE` znikają z przejścia. Nowy dom dostaje ścieżkę sam. Popielny Rynek ma
  własną scenę, więc jego ścieżki są wpisane w `HOME_TRAILS`.
- Po większej zmianie mapy sprawdź po drogach, czy z Popielnego Rynku da się dojść do wszystkich drzwi i bram.
- Budynki importujemy jako lossy (`compress/mode=1`, jakość 0.85).
- `building.gd` robi budynek albo drzewo przezroczystym, gdy zasłania postać. Sortowanie po Y działa dla podstaw o bokach
  różniących się najwyżej o kafelek.

## Pory dnia

- `scripts/world/day_time.gd` (`DayTime`): doba trwa 20 minut gry. Dzień od ok. 7 do 18, zmierzch do 21, noc do 5, potem świt. Kolory nieba,
  mrok i gaśnięcie okien to tabele godzin `SKY`, `DARK` i `ASLEEP`. Zegar chodzi w świecie, wnętrzach i lochach, a stoi, gdy stoi gra.
- Sen (pokój, zamek, obóz, ognisko w lochu) kończy się o 7:00. W dzień można „Posiedzieć do wieczora” u karczmarza i w obozie.
- `scripts/town/atmosphere.gd` barwi świat i zapala światła według `Atmosphere.dark` (noc albo złe miejsce). W dzień wszystkie lampy są zgaszone.
- **Okna:** `NightGlow` (`night_glow.gd`) nakłada na budynek obrazek z `assets/glow`: szyby i odblask na ścianie. Nie używa świateł silnika.
  Po 21 okna gasną po kolei, w karczmie najpóźniej, a po 1 w nocy świeci się ich mało. Latarnie i ogień świecą do rana.
- **Ogniska:** `ognisko.png` jest zgaszone, płomień rysuje `Flame`. W świecie pali się po ciemku, w obozie i lochach zawsze.
- Silnik rysuje najwyżej 16 świateł na jednej rzeczy, dlatego ziemia jest dzielona na płaty 5×5 kafelków. Limit pilnuje `tools/check_day.gd`.
- Szyldy i znaczki nad głowami mają `Fx.unshaded()`, żeby były czytelne w nocy. Zegar jest przy mapce (`map_view.gd`).

## Wnętrza

- **Plany** są w `scripts/world/floor_plans.gd`: piętra, pokoje (prostokąty z przeznaczeniem), przejścia, schody i klucze. Ten sam rodzaj
  budynku ma kilka planów i kilka wystrojów (`PLANS`, `LOOKS`), przydzielanych po kolei według mapy, więc sąsiednie miasta się różnią.
  Zamek ma krużganki wokół ogrodu, salę tronową, skarbiec, bibliotekę, kaplicę, kuchnię, zbrojownię i komnaty na piętrze.
- **Umeblowanie i ludzie** zależą od przeznaczenia pokoju: jedna funkcja na rodzaj w `scripts/world/room_decor.gd` (`_kuchnia`, `_tron`…).
  Losuje z ziarna budynku, omija drzwi i schody. Kwestie postaci: `scripts/npc/indoor_lines.gd`, według roli.
- **Składanie:** `scripts/world/interior.gd` buduje piętro z modułów (`assets/interiors/walls`, `floors`, `props`). Kamera jest taka jak na
  zewnątrz. Ściana albo wysoki mebel, które zasłoniłyby pokój gracza, znikają do niskiego skrawka. Inne pokoje są przyciemnione.
- **Przejścia:** drzwi (`room_door.gd`) otwierają się same. Zamknięte mają kłódkę i mówią, skąd wziąć klucz (`FloorPlans.KEYS`),
  a decyduje `Adventure.opens()`: pokój w karczmie po opłaceniu nocy, archiwum gildii od drugiej rangi, komnata gościnna za klucz
  od szambelana (40 zł). Do reszty kluczy jeszcze nie ma. Schodami wchodzi się pieszo, w połowie biegu zmienia się piętro.
- **Gildia:** okienka to przejścia rodzaju `okienko` w ścianie kantoru, a miejsce tablicy podaje `board` w planie. Miejsca rozmowy:
  „Tablica zleceń” otwiera `BoardScreen`, „Okienko” `GuildMenu.open`, a „Mistrz gildii” `GuildMenu.master`.
- Po zmianie planów lub mebli puść `godot --headless --path . -s tools/check_interiors.gd`: sprawdza wszystkie budynki,
  czy da się dojść do każdego pokoju i miejsca rozmowy.
- Drzwi budynków Popielnego Rynku: `scripts/town/doors.gd`.

## Mieszkańcy i pojazdy (`scripts/npc/`)

- `crowd.gd` tworzy NPC tylko blisko gracza (do 72 mieszkańców i 4 pojazdów). Straż przy bramach, na drogach
  jeźdźcy, wozy, dorożki i karety. Trasy (`routes.gd`) wynikają z `WorldMap`, więc nowe miasta działają same.
- **Noc:** część osób na dworze podaje `DayTime.outside()`. Od 19:30 mieszkańcy idą najbliższą drogą do drzwi (`home_ways.gd`) i w nich
  znikają, po 22 na ulicach zostaje kilku strażników, a między 5 i 7 ludzie wychodzą z domów. Straż przy bramach i dorożki stoją całą dobę.
- **We wnętrzach** noc trwa od 22 do 6 (`DayTime.bedtime()`). Kto ma w pokoju łóżko (`IndoorLines.IN_BED`), leży w nim, karczma, straż i okienka
  pracują (`NIGHT_SHIFT`), a reszta znika, chyba że może mieć misję albo sklep: wtedy drzemie na stojąco. Śpiącego budzi przycisk „Obudź”.
- **Noc nie może blokować postępu:** każdy zleceniodawca i odbiorca musi być osiągalny o każdej porze. Pilnuje tego `tools/check_night.gd`.
- Arkusze robi `tools/bake_people.gd` z modeli postaci (zob. [grafika.md](grafika.md)). Mają celowo małą gęstość i brak mipmap (pamięć telefonu).

## Kupcy (`scripts/tavern/shops.gd`, `scripts/ui/shop_screen.gd`)

- Każdy stragan na mapie ma kupca i szyld. Siedem rodzajów (`Shops.KINDS`): broń, zioła, zbroje, jadło, biżuteria, stroje, starocie.
  Duże miasto ma wszystkie, a miejsce z jednym straganem dostaje starocie, czyli po trochu wszystkiego. W kuźni kowal sprzedaje broń,
  a płatnerz zbroje. Nowy stragan wystarczy dopisać w `world_map.gd` (potem zrób na nowo obraz mapy).
- Stragan to `StallPost` (`scripts/npc/stall_post.gd`). Wieczorem kupiec idzie spać, a przycisk „Zadzwoń” go budzi: nocą też handluje
  i przyjmuje misje. Znaczek misji widać nad pustym straganem.
- Towar jest dla roli i poziomu gracza, zmienia się co 20 minut. Zapisujemy tylko, co kupiono (`Adventure.bought`).
- Zakup kosztuje 4× wartość przedmiotu, skup daje 1,5× (rozbicie w plecaku 1×). Umiejętność „Kupiec” poprawia obie ceny.
- Zielarka ma napary, które działają od razu (życie i mana, wypoczynek, szybszy bieg).
- Po zmianach puść `tools/check_errands.gd`.

## Karczma, gildia, zamek (`scripts/tavern/`)

- Karczmarz: jedzenie (szybszy bieg), pokój na noc na piętrze (skille odnawiają się o 20% szybciej), najemnicy.
- Gildia: kartkę bierze się z tablicy, zgłasza w okienku i tam odbiera zapłatę. Mistrz mówi o randze (4 rangi, każda +10% zapłaty)
  i kategorii. Zlecenia opisuje [druzyna-i-oboz.md](druzyna-i-oboz.md).
- Dorożka przed bramą: płatny przejazd do innego miasta.
- Zamek: krata (`scripts/npc/castle_gate.gd`) otwiera się za opłatę za wizytę, przepustkę (płatną albo za zlecenie
  dla straży), misję związaną z tym zamkiem lub umiejętność „Kupiec”.
- Złoto, ceny i zapis: `adventure.gd` (start: 60 złota).
