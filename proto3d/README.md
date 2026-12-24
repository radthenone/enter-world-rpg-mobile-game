# Próbka 3D

Osobny projekt Godota 4.8 do sprawdzenia kierunku: modele i animacje z Blendera, gra w prawdziwym 3D,
kamera dokładnie jak w wersji 2D (rzut równoległy 2:1, 30 stopni, bohater tej samej wielkości na ekranie). Nie zależy od głównej gry i jej nie zmienia.

- `blender/hero.py`: bohater (ciało MakeHuman na licencji CC0, własna zbroja), szkielet, animacje, tekstury
- `blender/town.py`: rynek, karczma z wnętrzem, kościół, domy, cmentarz, kolizje i wypalone światło
- `blender/textures.py`: tekstury materiałów; `blender/geo.py`: budowanie brył
- `scripts/`: scena, bohater z kamerą, interfejs, efekty

## Budowanie modeli

Blender działa jako moduł Pythona (`pip install bpy numpy scipy pillow`, Python 3.13). Kolejność ma znaczenie,
bo miasteczko używa posągu zapisanego przez `hero.py`:

```sh
python blender/textures.py assets/textures
python blender/hero.py assets/models          # ok. 3 min
python blender/town.py assets/models 96       # ok. 5 min, liczba to próbki światła
```

## Uruchomienie

`godot --path proto3d` albo `GODOT=/ścieżka/do/godot proto3d/build_web.sh` (wersja przeglądarkowa w `proto3d/build/web`).

Sterowanie: joystick, Atak, Zryw, zbliżenie dwoma palcami. Na komputerze WASD, spacja, Shift i kółko myszy.
