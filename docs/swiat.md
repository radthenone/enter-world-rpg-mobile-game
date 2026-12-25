# Świat, miasta, mieszkańcy

## Mapa

- Jedna mapa 400×320 kafelków: 7 dużych miast z murami i zamkiem, 8 wiosek, 4 mniejsze miasta, pola i cmentarze.
  Dane: `scripts/world/world_map.gd` (zawsze z tego samego ziarna), rysowanie kawałkami: `world.gd`. Popielny Rynek (kafelki 0–22) to osobna scena `scenes/town/town.tscn`.
- **Dzień i mrok:** domyślnie jest ciepły dzień „złotej godziny”. Mrok jest tylko na cmentarzach i bagnach (`WorldMap.gloom`), tam rosną
  suche drzewa, świecą lampy i lata żar. Gdzie indziej rosną zielone i jesienne drzewa, a lampy są zgaszone
  (`scripts/town/atmosphere.gd`).
- Duże miasta mają wspólny układ (`_city`), różnią się domami, kolorem i krainą. Dziedziniec zamku jest zabudowany: po lewej
  plac ćwiczeń, po prawej kuchnia i warsztaty, od bramy do drzwi czerwony dywan. Puste place zapełniaj przez `_scatter`.
- **Lasy i łąki:** gęstość lasu daje `WorldMap.thicket`, drzewa i krzaki mają odmiany (`World.VARIANTS`), a trawę, paprocie, kwiaty
  i kamyki przy drogach rysuje `undergrowth.gd`, jeden węzeł na kawałek mapy, płasko pod postaciami.
- **Mapa świata:** `scripts/ui/big_map.gd` (duża: przesuwanie, szczypanie, przyciski „znajdź najbliższą karczmę”) i
  `map_view.gd` (okrągła mapka). Obraz to miniatura prawdziwej gry w `assets/map`, trzy wielkości, wczytywana po
  kawałku (`map_art.gd`). **Po każdej zmianie wyglądu świata zrób go od nowa** (zob. [grafika.md](grafika.md)).
- **Podpisy:** `WorldMap.marks()` to wspólna lista miejsc (karczma, gildia, kuźnia, ratusz, katedra, zamek, stajnia, dorożka).
  Nowy rodzaj budynku dopisz do `MARK_NAMES` i narysuj mu znaczek w `tools/map_icons.py`. Te same znaczki są na szyldach
  nad drzwiami (`scripts/town/sign_board.gd`, stawia je `doors.gd`). Zwykłe domy nie mają podpisu.
- **Cel:** dotknięcie miejsca na mapie ustawia `MapView.goal`; mapka pokazuje strzałkę i odległość, a cel znika po dojściu.
- Ścieżki pod drzwi liczy `_trails()` w `world_map.gd`: od każdego wejścia z `BUILDINGS` do najbliższej ulicy, z ominięciem
  budynków, murów i straganów. Drobiazgi z `MOVABLE` znikają z przejścia. Nowy dom dostaje ścieżkę sam. Popielny Rynek ma
  własną scenę, więc jego ścieżki są wpisane w `HOME_TRAILS`.
- Po większej zmianie mapy sprawdź po drogach, czy z Popielnego Rynku da się dojść do wszystkich drzwi i bram.
- Budynki importujemy jako lossy (`compress/mode=1`, jakość 0.85).
- `building.gd` robi budynek albo drzewo przezroczystym, gdy zasłania postać. Sortowanie po Y działa dla podstaw o bokach
  różniących się najwyżej o kafelek.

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
- Arkusze robi `tools/bake_people.gd` z modeli postaci (zob. [grafika.md](grafika.md)). Mają celowo małą gęstość i brak mipmap (pamięć telefonu).

## Karczma, gildia, zamek (`scripts/tavern/`)

- Karczmarz: jedzenie (szybszy bieg), pokój na noc na piętrze (skille odnawiają się o 20% szybciej), najemnicy.
- Gildia: kartkę bierze się z tablicy, zgłasza w okienku i tam odbiera zapłatę. Mistrz mówi o randze (4 rangi, każda +10% zapłaty)
  i kategorii. Zlecenia opisuje [druzyna-i-oboz.md](druzyna-i-oboz.md).
- Dorożka przed bramą: płatny przejazd do innego miasta.
- Zamek: krata (`scripts/npc/castle_gate.gd`) otwiera się za opłatę za wizytę, przepustkę (płatną albo za zlecenie
  dla straży) lub umiejętność „Kupiec”.
- Złoto, ceny i zapis: `adventure.gd` (start: 60 złota).
