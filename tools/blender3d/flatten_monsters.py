"""Tekstury potworów w stylu rysunkowym: płaskie, jaśniejsze plamy zamiast realistycznego brudu.

Użycie: python flatten_monsters.py KATALOG_Z_monsters.py KATALOG_WYNIKU
Czyta RODZAJ_a.png (kolor z monsters.py), zapisuje RODZAJ.png 512 px bez map normalnych.
"""
import glob, os, sys
import numpy as np
from PIL import Image, ImageFilter
from scipy.ndimage import distance_transform_edt

for path in sorted(glob.glob(os.path.join(sys.argv[1], "*_a.png"))):
    im = Image.open(path).convert("RGB"); a = np.asarray(im, np.float32) / 255
    empty = a.max(2) < .02; i = distance_transform_edt(empty, return_distances=False, return_indices=True); a = a[i[0], i[1]]          # kolor aż pod szwy
    im = Image.fromarray((a * 255).astype(np.uint8)).filter(ImageFilter.MedianFilter(9)).resize((512, 512), Image.LANCZOS); a = np.asarray(im, np.float32) / 255
    top = a.max(2, keepdims=True); hue = a / np.maximum(top, 1e-3); hue = 1 - (1 - hue) * 1.35                                        # żywsze barwy
    v = np.clip(top * 1.25 + .16, 0, 1); v = np.round(v * 9) / 9; out = np.clip(hue, 0, 1) * v
    Image.fromarray((out * 255 + .5).astype(np.uint8)).save(os.path.join(sys.argv[2], os.path.basename(path).replace("_a.png", ".png")))
