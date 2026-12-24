# Enter World

Mobilna gra fantasy RPG w widoku 2D izometrycznym, tworzona w Godot.

**Etap 1:** postać, którą można konfigurować, i małe miasteczko. Bez potworów i NPC.
Na razie repozytorium zawiera szkielet projektu z pustą sceną startową.

## Uruchomienie

1. Pobierz [Godot 4.8](https://godotengine.org/download) (wersja standardowa, bez .NET).
2. W menedżerze projektów wybierz **Import** i wskaż plik `project.godot`.
3. Uruchom grę klawiszem F5. Pusta, szara scena to na tym etapie poprawny wynik.

Z terminala, gdy `godot` jest w `PATH`:

```sh
godot --path . --editor   # edytor
godot --path .            # gra
```

## Układ folderów

| Folder | Zawartość |
| --- | --- |
| `scenes/` | sceny (`.tscn`), startowa to `main.tscn` |
| `scripts/` | skrypty GDScript |
| `assets/characters/` | grafika postaci |
| `assets/tiles/` | kafelki izometryczne i budynki |
| `assets/ui/` | grafika interfejsu |

Pliki `.import` i `.uid` tworzy Godot. Trzeba je commitować razem z plikami, których dotyczą.

## Ustawienia dla telefonu

- Orientacja pozioma, obracana czujnikiem.
- Rozdzielczość bazowa 1280×720. Na ekranach o innych proporcjach widać więcej świata, bez czarnych pasów.
- Renderer Compatibility (OpenGL), który działa też na starszych telefonach.
- Kompresja tekstur ETC2/ASTC, wymagana przy eksporcie na telefony.
- Mysz udaje dotyk, więc sterowanie można testować na komputerze.

## Licencja

[MIT](LICENSE)
