# Enter World

Mobilna gra fantasy RPG w widoku 2D izometrycznym, tworzona w Godot.

**Etap 1:** postać, którą można konfigurować, i świat do zwiedzania. W miastach mieszkają NPC, a w lasach, na polach i cmentarzach czekają potwory.
Za bramą Popielnego Rynku jest jedna duża mapa (400x320 kafelków): siedem dużych miast z murami, bramami,
zamkiem, gildią i tawerną, osiem wiosek oraz mniejsze miasta. Dotknij mapki w rogu (albo naciśnij M), żeby zobaczyć mapę świata
z podpisanymi karczmami, gildiami, kuźniami i zamkami. Dotknij miejsca, a strzałka na mapce cię tam zaprowadzi.
Na targach czekają kupcy, a ludzie z wykrzyknikiem nad głową mają dla ciebie misje. Ich cele są zaznaczone na mapie.
Świat opisuje `scripts/world/world_map.gd`, a rysuje `scripts/world/world.gd`.

Popielny Rynek to miasteczko (ratusz, karczma, kuźnia, cztery domy, rynek, staw i pole).
Przy pierwszym uruchomieniu otwiera się **kreator wyglądu** (fryzura, strój, kolory skóry, włosów,
stroju i dodatków). Wygląd zapisuje się na urządzeniu, a w miasteczku zmienisz go w **Menu** („Wygląd i rola”).

Przycisk **Ekwipunek** (na komputerze klawisz I) otwiera dziesięć miejsc na postaci i plecak na 24 rzeczy.
Dotknij przedmiotu, żeby zobaczyć statystyki i porównanie, a potem **Załóż** albo **Zdejmij**. Działa też
drugie dotknięcie i przeciąganie. Rzeczy widać na postaci, a zestaw zapisuje się na urządzeniu.
Spis przedmiotów jest w `scripts/items/items.gd`. Statystyki liczą się w walce,
a rzecz z plecaka można też **rozbić** na złoto.

## Walka, role i potwory

- **Role:** rycerz, mag, łowca i łotrzyk. Rolę wybiera się w kreatorze razem ze strojem, a każda ma własny poziom i ekwipunek.
- **Skille:** każda rola ma osiem, odblokowują się na poziomach 1, 1, 3, 5, 7, 10, 13 i 16. Skill sam celuje w najbliższego wroga,
  a przytrzymany kwadracik powtarza cios.
- **Ekran Postać** (klawisz K): statystyki, kolejność skilli na kwadracikach i umiejętności za punkty (po jednym za poziom), w tym Kupiec.
- **Potwory:** wilki, pająki, bandyci, szkielety, ghule, upiory, golemy i demony. Im dalej od Popielnego Rynku, tym silniejsze.
  Pola i cmentarze są zaznaczone na dużej mapie na czerwono. W miastach jest bezpiecznie.
- **Potwory:** 21 rodzajów, od goblinów i dzików po smoki, każdy walczy inaczej. Oprócz poziomu mają klasę od F do SSS, widoczną nad głową.
  Ich poziom rośnie razem z postacią, a pokonane po pewnym czasie wracają.
- **Śmierć:** postać budzi się w najbliższym mieście i traci część doświadczenia z bieżącego poziomu.

Kod: `scripts/rpg/` (role w `classes.gd`, skille w `skills.gd`, potwory w `monsters.gd`), rozmieszczenie potworów
w `scripts/world/wilds.gd`. Modele potworów robią `tools/blender3d/monsters.py` i `import_monsters.py`, ikony skilli `tools/skill_icons.py`.

## Mieszkańcy, tawerny i gildie

- Po ulicach chodzą mieszkańcy, przy bramach stoi straż, a po drogach jeżdżą jeźdźcy, wozy, dorożki i karety.
  Istnieją tylko w pobliżu gracza (`scripts/npc/crowd.gd`), a trasy wynikają z `WorldMap`, więc nowe miasta działają same.
- Gdy podejdziesz do kogoś lub czegoś, pojawia się okrągły przycisk działania (na komputerze klawisz E).
- **Tawerna:** karczmarz sprzedaje jedzenie (szybszy bieg) i pokój na noc. Do pokoju wchodzi się schodami,
  a sen przyspiesza odnawianie skilli.
- **Zamek:** krata w bramie podnosi się po opłacie za jedną wizytę, za stałą przepustkę (płatną albo za rozkaz
  dla straży z gildii) lub dzięki umiejętności kupca (`scripts/npc/castle_gate.gd`, `scripts/tavern/castle_menu.gd`).
- **Gildia:** na dużej tablicy wisi ponad 20 ogłoszeń kategorii od F do S. Wyższe odblokowuje poziom postaci. Zdejmij kartkę
  (najwyżej trzy naraz), zgłoś ją w okienku i tam wróć po zapłatę. Wykonane zlecenia podnoszą rangę.
- **Dorożka** przed bramą zawozi za złoto do innego miasta.

Ceny, nagrody i zapis postępu są w `scripts/tavern/`.

## Towarzysze, misje i obóz

- **Towarzysze:** w każdej karczmie karczmarz przedstawi trzy osoby szukające pracy. Do drużyny wchodzą najwyżej trzy,
  reszta czeka w karczmie i nie traci poziomów. Przycisk **Drużyna** pokazuje ścieżkę rozwoju, punkty (automat albo ręcznie)
  i plecak. Doświadczenie dzieli się po równo: z jednym towarzyszem po 50%, z dwoma po 33%, z trzema po 25%.
- **Misje:** na tablicy gildii są też wyprawy do lasów, na pola, na cmentarze i do lochów. Po zgłoszeniu zlecenia w okienku drużyna schodzi się
  do gracza, a do tego czasu nie da się wyjść z miasta. Po ostatnim zleceniu towarzysze się rozchodzą.
- **Głód:** sytość spada w drodze. Prowiant kupisz w karczmie, a mięso i zioła trafiają się też po walce.
- **Obóz:** poza miastem, z dala od potworów, przycisk **Obóz** rozbija namiot i ognisko. Można tam ugotować gulasz,
  usiąść, przespać się i zapisać grę. W karczmie też można usiąść, zjeść, spać i zapisać.

Kod: `scripts/party/`, `scripts/quests/`, `scripts/camp/`. Śpiwory i kociołek robi `tools/blender/camp.py`,
rzeczy obozowe `tools/blender/camp.py`.

## Lochy

- Poza miastami, przy drogach, czekają 22 wejścia w losowych miejscach. Na mapie oznacza je czaszka z poziomem potworów.
  Im dalej od Popielnego Rynku, tym trudniej. Po pokonaniu bossa loch znika, a nowy otwiera się gdzie indziej.
- Każdy loch ma 11 losowo układanych poziomów i jeden z siedmiu stylów: katakumby z kości, krypta, zatopione kanały, otchłań,
  pajęcza jaskinia, lodowa grota, kopalnia. Poziom to osobne sale połączone korytarzami i bramami. Potwory są silniejsze z każdym poziomem.
- Poziomy 6 i 10 to strefy spokoju: ogień leczy, można gotować i spać, portal prowadzi na powierzchnię.
  Po śmierci bohater budzi się w ostatniej z nich, a z mapy można do niej od razu wrócić.
- Na poziomie 11 jest losowy boss: inny rodzaj, imię i zestaw ataków.
- Łupy (`scripts/loot/`) to złoto i losowe przedmioty z poziomem i czterema stopniami rzadkości.

Kod: `scripts/dungeon/` (`dungeon_level.gd` układa poziom, `dungeon.gd` go rysuje, `dungeon_run.gd` pamięta wejścia
i postęp, `dungeon_themes.gd` opisuje wyglądy i bossów). Grafikę robi `tools/blender/dungeon.py`.

## Sterowanie

Joystick jest na stałe w lewym dolnym rogu, a osiem kwadracików skilli w prawym dolnym.
W **Menu**, w „Układ przycisków”, można je przesunąć i zmienić ich wielkość.

Na komputerze działa mysz oraz klawisze: WASD albo strzałki (ruch), 1–8 (skille), spacja (podstawowy cios),
E (rozmowa), K (postać), I (ekwipunek), M (mapa).

## Uruchomienie

1. Pobierz [Godot 4.8](https://godotengine.org/download) (wersja standardowa, bez .NET).
2. W menedżerze projektów wybierz **Import** i wskaż plik `project.godot`.
3. Uruchom grę klawiszem F5.

Z terminala, gdy `godot` jest w `PATH`:

```sh
godot --path . --editor   # edytor
godot --path .            # gra
```

## Układ folderów

| Folder | Zawartość |
| --- | --- |
| `scenes/` | sceny (`.tscn`), startowa to `boot.tscn`, miasteczko to `main.tscn` |
| `scripts/` | skrypty GDScript |
| `assets/3d/` | modele postaci, przedmiotów i potworów |
| `assets/items/` | ikony przedmiotów |
| `assets/npc/` | mieszkańcy, straż, konie i pojazdy |
| `assets/tiles/` | kafelki izometryczne i budynki |
| `assets/interiors/` | pokoje i meble |
| `assets/ui/` | grafika interfejsu |

Pliki `.import` i `.uid` tworzy Godot. Trzeba je commitować razem z plikami, których dotyczą.

## Grafika i licencje

Budynki, rekwizyty, wnętrza i podłoże powstają z własnych modeli renderowanych skryptami
w `tools/blender/` (licencja MIT jak kod). Postacie powstały z przykładowych modeli VRoid Studio (pixiv Inc.)
na ich własnej licencji (`assets/3d/models/hero/LICENSE.md`), stroje i przedmioty są własne.
Część potworów to modele CC0 z OpenGameArt (`assets/3d/models/monsters/LICENSE.md`).

## Ustawienia dla telefonu

- Orientacja pozioma, obracana czujnikiem.
- Rozdzielczość bazowa 1280×720. Na ekranach o innych proporcjach widać więcej świata, bez czarnych pasów.
- Renderer Compatibility (OpenGL), który działa też na starszych telefonach.
- Kompresja tekstur ETC2/ASTC, wymagana przy eksporcie na telefony.
- Mysz udaje dotyk, więc sterowanie można testować na komputerze.

## Wersja w przeglądarce

`GODOT=/ścieżka/do/godot tools/build_web.sh` buduje grę do `build/web`.

## Testowa wersja na Androida

Gotowy plik do pobrania na telefon: [enter-world-debug.apk](https://github.com/radthenone/enter-world-rpg-mobile-game/releases/download/test-apk/enter-world-debug.apk).
GitHub Actions buduje go od nowa po każdej zmianie gry na `main` (`.github/workflows/android.yml`).

Ustawienia eksportu są w `export_presets.cfg` (preset `Android`, pakiet `com.radthenone.enterworld`, procesory ARM 64- i 32-bitowe).

### Przygotowanie komputera (raz)

1. W Godot otwórz **Editor > Manage Export Templates** i pobierz szablony dla wersji 4.8.
2. Zainstaluj JDK 17 lub nowszy oraz Android SDK, na przykład przez [Android Studio](https://developer.android.com/studio). Potrzebne pakiety SDK:

   ```sh
   sdkmanager "platform-tools" "build-tools;36.1.0" "platforms;android-36"
   ```

3. W **Editor > Editor Settings > Export > Android** ustaw `Java SDK Path` i `Android SDK Path`.

Klucz debug Godot tworzy sam, poza repozytorium. Repozytorium jest publiczne, więc nie dodawaj do niego żadnych kluczy ani haseł.

### Budowanie

W edytorze: **Project > Export > Android > Export Project** z włączonym **Export With Debug**. Albo z terminala:

```sh
mkdir -p build
godot --headless --path . --import
godot --headless --path . --export-debug Android build/enter-world-debug.apk
```

Folder `build/` i pliki `.apk` są ignorowane przez Git.

### Instalacja na telefonie

- **Bez kabla:** skopiuj plik APK na telefon, otwórz go i zezwól na instalację z tego źródła, gdy Android o to zapyta.
- **Przez USB:** włącz w telefonie debugowanie USB, podłącz go i uruchom `adb install -r build/enter-world-debug.apk`.

Jeśli Android odmówi aktualizacji z powodu innego podpisu, najpierw odinstaluj poprzednią wersję. Każdy komputer ma własny klucz debug. Odinstalowanie usuwa też dane gry z telefonu.

## Licencja

[MIT](LICENSE)
