# Enter World

Mobilna gra fantasy RPG w widoku 2D izometrycznym, tworzona w Godot.

**Etap 1:** postać, którą można konfigurować, i świat do zwiedzania. W miastach mieszkają NPC, a w lasach, na polach i cmentarzach czekają potwory.
Za bramą Popielnego Rynku jest jedna duża mapa (400x320 kafelków): siedem dużych miast z murami, bramami,
zamkiem, gildią i tawerną, osiem wiosek oraz mniejsze miasta. Dotknij mapki w rogu (albo naciśnij M), żeby zobaczyć cały świat.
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
- **Śmierć:** postać budzi się w najbliższym mieście i traci część doświadczenia z bieżącego poziomu.

Kod: `scripts/rpg/` (role w `classes.gd`, skille w `skills.gd`, potwory w `monsters.gd`), rozmieszczenie potworów
w `scripts/world/wilds.gd`. Modele potworów robi `tools/blender/monsters.py`, ikony skilli `tools/skill_icons.py`.

## Mieszkańcy, tawerny i gildie

- Po ulicach chodzą mieszkańcy, przy bramach stoi straż, a po drogach jeżdżą jeźdźcy, wozy, dorożki i karety.
  Istnieją tylko w pobliżu gracza (`scripts/npc/crowd.gd`), a trasy wynikają z `WorldMap`, więc nowe miasta działają same.
- Gdy podejdziesz do kogoś lub czegoś, pojawia się okrągły przycisk działania (na komputerze klawisz E).
- **Tawerna:** karczmarz sprzedaje jedzenie (szybszy bieg) i pokój na noc. Do pokoju wchodzi się schodami,
  a sen skraca odnawianie Zrywu.
- **Zamek:** krata w bramie podnosi się po opłacie za jedną wizytę, za stałą przepustkę (płatną albo za rozkaz
  dla straży z gildii) lub dzięki umiejętności kupca (`scripts/npc/castle_gate.gd`, `scripts/tavern/castle_menu.gd`).
- **Gildia:** mistrz daje zlecenia za złoto (list, rozkaz dla straży, wieści), a wykonane zlecenia podnoszą rangę.
- **Dorożka** przed bramą zawozi za złoto do innego miasta.

Ceny, nagrody i zapis postępu są w `scripts/tavern/`.

## Towarzysze, misje i obóz

- **Towarzysze:** w każdej karczmie karczmarz przedstawi trzy osoby szukające pracy. Do drużyny wchodzą najwyżej trzy,
  reszta czeka w karczmie i nie traci poziomów. Przycisk **Drużyna** pokazuje ścieżkę rozwoju, punkty (automat albo ręcznie)
  i plecak. Doświadczenie dzieli się po równo: z jednym towarzyszem po 50%, z dwoma po 33%, z trzema po 25%.
- **Misje:** mistrz gildii daje wyprawy do lasów, na pola, na cmentarze i do lochów. Po wzięciu misji drużyna schodzi się
  do gracza, a do tego czasu nie da się wyjść z miasta. Po oddaniu misji towarzysze się rozchodzą.
- **Głód:** sytość spada w drodze. Prowiant kupisz w karczmie, a mięso i zioła trafiają się też po walce.
- **Obóz:** poza miastem, z dala od potworów, przycisk **Obóz** rozbija namiot i ognisko. Można tam ugotować gulasz,
  usiąść, przespać się i zapisać grę. W karczmie też można usiąść, zjeść, spać i zapisać.

Kod: `scripts/party/`, `scripts/quests/`, `scripts/camp/`. Siedzące postacie robi `tools/blender/poses.py`,
rzeczy obozowe `tools/blender/camp.py`.

## Lochy

- Poza miastami, przy drogach, czekają 22 wejścia w losowych miejscach. Na mapie oznacza je czaszka z poziomem potworów.
  Im dalej od Popielnego Rynku, tym trudniej. Po pokonaniu bossa loch znika, a nowy otwiera się gdzie indziej.
- Każdy loch ma 11 losowo układanych poziomów i dwa z sześciu wyglądów: krypta, zatopione ruiny, otchłań, jaskinia,
  lodowa grota, kopalnia. Potwory są silniejsze z każdym poziomem.
- Poziomy 6 i 10 to strefy spokoju: ogień leczy, można gotować i spać, portal prowadzi na powierzchnię.
  Po śmierci bohater budzi się w ostatniej z nich, a z mapy można do niej od razu wrócić.
- Na poziomie 11 jest losowy boss: inny rodzaj, imię i zestaw ataków.
- Łupy (`scripts/loot/`) to złoto i losowe przedmioty z poziomem i czterema stopniami rzadkości.

Kod: `scripts/dungeon/` (`dungeon_level.gd` układa poziom, `dungeon.gd` go rysuje, `dungeon_run.gd` pamięta wejścia
i postęp, `dungeon_themes.gd` opisuje wyglądy i bossów). Grafikę robi `tools/blender/dungeon.py`.

## Sterowanie

Joystick jest na stałe w lewym dolnym rogu, a osiem kwadracików skilli w prawym dolnym.
W **Menu**, w „Układ przycisków”, można je przesunąć i zmienić ich wielkość.

Na komputerze działa mysz oraz klawisze: WASD albo strzałki (ruch), 1–8 (skille), spacja (podstawowy cios), Shift (Zryw),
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
| `assets/characters/` | grafika postaci |
| `assets/equipment/` | przedmioty: warstwy na postać i ikony |
| `assets/npc/` | mieszkańcy, straż, konie i pojazdy |
| `assets/monsters/` | potwory |
| `assets/tiles/` | kafelki izometryczne i budynki |
| `assets/interiors/` | pokoje i meble |
| `assets/ui/` | grafika interfejsu |
| `assets/3d/` | modele i tekstury wersji 3D |

Pliki `.import` i `.uid` tworzy Godot. Trzeba je commitować razem z plikami, których dotyczą.

## Grafika i licencje

Budynki, rekwizyty, wnętrza i podłoże powstają z własnych modeli renderowanych skryptami
w `tools/blender/` (licencja MIT jak kod). Postacie zbudowane są na modelu człowieka
MakeHuman na licencji CC0 (`tools/blender/makehuman/LICENSE.md`); stroje i włosy są własne.

## Ustawienia dla telefonu

- Orientacja pozioma, obracana czujnikiem.
- Rozdzielczość bazowa 1280×720. Na ekranach o innych proporcjach widać więcej świata, bez czarnych pasów.
- Renderer Compatibility (OpenGL), który działa też na starszych telefonach.
- Kompresja tekstur ETC2/ASTC, wymagana przy eksporcie na telefony.
- Mysz udaje dotyk, więc sterowanie można testować na komputerze.

## Wersja 3D

Gra przechodzi etapami na 3D z modelami z Blendera. Logika (ruch, walka, skille, łupy, interfejs) jest wspólna
i dalej liczy wszystko w pikselach rzutu izometrycznego, a `scripts/view3d/` pokazuje to jako scenę 3D z takim samym
kadrem kamery. Dopóki 3D nie dorówna wersji 2D, są to dwa osobne eksporty.

- Uruchomienie na komputerze: `godot --path . -- --3d`. Paczka przeglądarkowa: `tools/build_web.sh 3d` (do `build/web3d`).
- `scenes/view3d/town.tscn` i `scripts/view3d/stage.gd`: scena główna. Każdy węzeł 2D z logiki dostaje kukiełkę
  (`hero_puppet.gd`, `monster_puppet.gd`, `shot_puppet.gd`, `loot_puppet.gd`), a efekty `Fx` trafiają do `spells.gd`.
- `scripts/view3d/iso.gd` przelicza piksele świata na metry i z powrotem.
- `scripts/view3d/camps.gd`: gdzie i jakie potwory stoją.
- Etap 1 (gotowy): rynek z karczmą, cmentarz i las za bramą, Wojownik, osiem potworów, wszystkie skille.
  Następne etapy: pozostałe role, ekwipunek na postaci, mieszkańcy, duża mapa i miasta, wnętrza, towarzysze i lochy.

Modele i tekstury powstają w `tools/blender3d/` (moduł `bpy` 5.x oraz numpy, scipy i Pillow). Kolejność:

```
python tools/blender3d/textures.py assets/3d/textures
python tools/blender3d/hero.py assets/3d/models            # ok. 4 min
python tools/blender3d/monsters.py assets/3d/models/monsters  # ok. 10 min
python tools/blender3d/nature.py assets/3d/models assets/3d/textures
python tools/blender3d/town.py assets/3d/models 64         # ok. 8 min, używa posągu z hero.py
```

Światło lamp i nieba jest wypalone w kolorach wierzchołków `town.glb` i w `ground_light.png`, więc po zmianie układu
trzeba puścić `town.py` jeszcze raz. Księżyc świeci na żywo i rzuca ruchome cienie.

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
