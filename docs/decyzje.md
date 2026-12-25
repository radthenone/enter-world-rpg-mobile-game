# Decyzje

## Czego chce właściciel (Radek)

- Mobilne fantasy RPG w Godot: konfigurowalna postać, duży świat z miastami i zamkami, NPC, konie i karety,
  tawerny, gildie, walka, role i skille, towarzysze, misje, głód i obóz, lochy w stylu Diablo 2.
- Widok 2D izometryczny. **Wzorem mapy i działania jest wersja 2D** (dyliżanse, zamki, ulice, NPC, wchodzenie do budynków),
  a jej wygląd ma być z Blendera i w formie anime. Osobny świat 3D był „za bardzo 3D” i odpadł (2026-12-24).
- Kamera o 15% bliżej niż w dawnej próbce 3D. Panel kreatora ma być czytelny na telefonie.
- Założone przedmioty mają być widoczne na postaci i pasować do ról, a na początku mają wypadać rzeczy dla roli gracza.
- Mapa świata ma być ostra i podpisana: od razu widać, gdzie jest gildia, karczma i inne ważne budynki (2026-12-25).
- Nastrój mobilnego ARPG (bez cudzych zasobów).
- Najpierw wersja do sprawdzenia w przeglądarce.
- Lochy: 11 poziomów, odpoczynek na 6. i przed bossem, losowe miejsca poza miastami, losowi bossowie,
  coraz trudniej, różne wyglądy.
- **Styl:** lekki w renderowaniu, postacie w stylu anime, domyślnie dzień, ciemniejsze
  strefy z potworami, bandyci w jasnych. Klimat fantasy o poszukiwaczach przygód, bez kopiowania istniejących anime.
- **Wygląd świata (2026-12-25):** jasna wersja była „cukierkowa”. Przyjęty styl to „malowana złota godzina” na modelach
  Quaternius, z ciemniejszym kontrastem. Mapa zostaje ta sama, tylko dopasowana. Najsłabsze były ścieżki, wnętrza, puste miejsca
  w zamkach oraz lasy i łąki. Postacie anime i panele zostają bez zmian.
- **Miasta (2026-12-25):** ścieżka ma dochodzić pod drzwi każdego domu. Zamek zawsze w ukośnym rzucie 3D jak reszta gry,
  nigdy płasko od przodu. Nowe wnętrza i lasy podobają się.
- **Mieszanie stylów (2026-12-25):** nie zastępować wszystkiego nowymi modelami. Dotychczasowe budynki właściciela stoją obok nowych.
  Zamek zostaje jego: z kamienia, z bramą zamkową, ma się wyróżniać na tle miasta.
- **Światło gracza (2026-12-25):** wojownik ma pochodnię w drugiej ręce, mag kulkę nad głową, z tyłu po lewej (jest praworęczny),
  łowca świecący amulet ze świetlikami jako stały czar pod przyciskiem światła, bo potrzebuje obu rąk.
- **Wnętrza (2026-12-25):** kamera jak na zewnątrz, każdy budynek inny, wchodzi się na piętra, w zamku komnaty, korytarze i ogród.
  Pokoje niedostępne istnieją za drzwiami na klucz. Gildia ma okienka jak w banku (bez szyb) i bardzo dużą tablicę.
  Zamki i pomieszczenia mają być pełne ludzi z dopasowanymi dialogami.
- **Gildia (2026-12-25):** zlecenia bierze się z tablicy jako kartki i zgłasza w okienku. Kategorie od F do S zależą od poziomu postaci,
  w każdej gildii 20–30 ogłoszeń, które się odnawiają, najwyżej 3 naraz.
- **Lochy (2026-12-25):** każdy w jednym własnym stylu, np. jaskinia szkieletów jak mroczne katakumby z kości i krwi. Brzydkie, także jeziora,
  bez czarnych kwadratów. Ciemne, ale widać, co się dzieje; bezpieczne piętra rozjaśnia ogień. Pomieszczenia z przejściami
  jak w Diablo 2, nie jedna wielka jaskinia (taka może być najwyżej na niskich poziomach).
- **Potwory (2026-12-25):** więcej rodzajów z ciekawymi mechanikami i ruchami, także z gotowych modeli fantasy; klasy od F do SSS obok
  poziomów. Świat potworów rośnie razem z postacią, a doświadczenie wpada dużo wolniej. Potwory odradzają się po czasie, w rejonie misji
  jest ich zawsze więcej, niż wymaga misja, i mają tam otwartą przestrzeń do walki, a nie gęsty las.
- **Kupcy i misje (2026-12-25):** w miastach mają być kupcy i sprzedawcy. Więcej misji, także w zamkach i pomieszczeniach, z dopasowanymi
  dialogami. Każda misja zaznacza jeden lub kilka znaczników, a strzałka wewnątrz obręczy mapki pokazuje kierunek.
- **Pory dnia (2026-12-25):** jasny dzień „złotej godziny” ze zgaszonymi ogniskami, potem mroczny zmierzch i pełna noc ze światłem okien,
  latarni i ognisk. Cmentarze i lochy zawsze ciemne. Nocą mieszkańcy idą do domów i znikają, rano wychodzą.
- Bez „Zrywu”. Gra tylko na pełnym ekranie w poziomie.
- **Postacie:** zaakceptowane 2026-12-24. Rozbudowany kreator: najpierw płeć i rola, potem sylwetka, twarz, oczy, usta,
  włosy i kolory. Skromny ekwipunek na start (proste szaty lub ubranie, drewniana broń).

## Wybory Claude’a, jeszcze niepotwierdzone

- Godot 4.8, orientacja pozioma, 1280×720, renderer Compatibility, nazwa „Enter World”.
- Światło zapala się samo po ciemku; łotrzyk też ma pochodnię; tarcza przy pochodni jest na plecach.
- Doba trwa 20 minut, sen kończy się o 7:00, u karczmarza i w obozie można poczekać do wieczora.
- Mieszkańcy wracają do domów od 19:30 do 22 i wychodzą między 5 a 7. Nocą chodzi tylko straż, kupca budzi się dzwonkiem, a śpiących przyciskiem „Obudź”.
- Rola to strój z kreatora; poziomy odblokowań skilli; kara za śmierć 10%.
- Sen przyspiesza skille o 20% (dawniej Zryw). Czerwony dywan i plac ćwiczeń na dziedzińcach zamków.
- Które drzwi są zamknięte i skąd jest klucz; komnata gościnna w zamku za 40 zł.
- Progi poziomów dla kategorii zleceń (1, 5, 10, 16, 23, 31, 40) i odnawianie kartek co 20 minut.
- Najwyżej 6 misji od mieszkańców naraz, przerwy między nimi, ceny u kupców i skup za 1,5× wartości, napary zielarki.
- Kto niesie przesyłkę do zamku, wchodzi bez opłaty.
- Ceny, nagrody, rangi gildii, działanie jedzenia i snu.
- Nazwy i charakter miast, brak szybkiej podróży poza dorożką.
- Głód tylko spowalnia; obóz tylko poza miastem.
- Mapa i budynki jako rysunki 2D z Blendera, postacie i potwory jako żywe modele (zob. [3d.md](3d.md)).
- Szansa na łup na początku 40%, od poziomu 8 co piąty przedmiot dla innej roli.
- Baza postaci z modeli VRoid Studio (zob. [grafika.md](grafika.md)).
- 22 lochy naraz, znikanie po bossie; siedem stylów lochów i nazwy; jedna wielka jaskinia nie trafia się nigdzie.
- Które potwory są w której klasie, cechy od klasy B, tempo awansu, czasy powrotu (2,5 min las, 14 s pola i cmentarze).

Potwierdzenie lub zmianę przenieś do listy wyżej albo popraw wpis.
