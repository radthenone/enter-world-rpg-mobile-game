# Enter World

Mobilna gra fantasy RPG w widoku 2D izometrycznym, tworzona w Godot.

**Etap 1:** postać, którą można konfigurować, i małe miasteczko. Bez potworów i NPC.
Jest już miasteczko do zwiedzania (ratusz, karczma, kuźnia, cztery domy, rynek, staw i pole).
Przy pierwszym uruchomieniu otwiera się **kreator wyglądu** (fryzura, strój, kolory skóry, włosów,
stroju i dodatków). Wygląd zapisuje się na urządzeniu, a w miasteczku zmienisz go przyciskiem **Wygląd**.

## Sterowanie

Przytrzymaj palec w lewej części ekranu i przesuń: joystick pojawia się w miejscu dotknięcia.
Na komputerze działa mysz oraz WASD i strzałki.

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
| `assets/tiles/` | kafelki izometryczne i budynki |
| `assets/ui/` | grafika interfejsu |

Pliki `.import` i `.uid` tworzy Godot. Trzeba je commitować razem z plikami, których dotyczą.

## Grafika i licencje

Cała grafika w `assets/` (kafelki, budynki, rekwizyty) powstała na potrzeby tego projektu
bez cudzych materiałów, i jest objęta tą samą licencją MIT co kod. Kafelki i budynki to pliki SVG,
a grafikę postaci w `assets/characters/` generuje skrypt opisany w
[tools/character_renderer](tools/character_renderer/README.md).

## Ustawienia dla telefonu

- Orientacja pozioma, obracana czujnikiem.
- Rozdzielczość bazowa 1280×720. Na ekranach o innych proporcjach widać więcej świata, bez czarnych pasów.
- Renderer Compatibility (OpenGL), który działa też na starszych telefonach.
- Kompresja tekstur ETC2/ASTC, wymagana przy eksporcie na telefony.
- Mysz udaje dotyk, więc sterowanie można testować na komputerze.

## Licencja

[MIT](LICENSE)
