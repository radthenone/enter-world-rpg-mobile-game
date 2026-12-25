"""Maska podłoża (8 kolumn, pole 264x136, romb 256x128): gdzie jest bruk (R), droga (G) i woda (B).

Użycie: python ground.py PLIK_WYJŚCIOWY.png
Kanał ma 0,5 na brzegu i rośnie do 1 w głąb drogi, więc shader w world.gd sam rysuje poszarpany brzeg i cień.
Same tekstury ziemi robi ground_textures.py.
Kolejność kafelków: 8 trawy, po 16 bruku, ścieżki i wody (maska sąsiadów), pole (R i G naraz).
"""
import math, sys
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, map_coordinates

CW, CH, B = 264, 136, 0.016
yy, xx = np.mgrid[0:CH, 0:CW].astype(np.float32)
dx, dy = (xx + .5 - 132) / 128, (yy + .5 - 4) / 64
U, V = (dy + dx) / 2, (dy - dx) / 2
INSIDE = (U >= -B) & (U <= 1 + B) & (V >= -B) & (V <= 1 + B)
INSET, FADE, M = .16, .15, 200          # brzeg drogi od krawędzi kafelka, szerokość przejścia i gęstość siatki

def road(mask):
    """Odległość od brzegu drogi; bity 1, 2, 4, 8 = sąsiad z boku -y, +x, +y, -x to zwykła ziemia."""
    n, e, s, w = [bool(mask & b) for b in (1, 2, 4, 8)]; pad = M // 2; v, u = np.mgrid[-pad:M + pad, -pad:M + pad] / M; R = .24
    x0, x1, y0, y1 = INSET if w else -9, 1 - INSET if e else 9, INSET if n else -9, 1 - INSET if s else 9
    inside = (u > x0) & (u < x1) & (v > y0) & (v < y1)
    for on, cx, cy, sx, sy in ((n and w, x0, y0, 1, 1), (n and e, x1, y0, -1, 1), (s and e, x1, y1, -1, -1), (s and w, x0, y1, 1, -1)):
        if on: a, b = (u - cx) * sx, (v - cy) * sy; inside &= ~((a < R) & (b < R) & (np.hypot(a - R, b - R) > R))
    d = (distance_transform_edt(inside) - distance_transform_edt(~inside)) / M if not inside.all() else np.full(inside.shape, 9.0)
    field = np.clip(.5 + d / FADE / 2, 0, 1); return map_coordinates(field, [V * M + pad, U * M + pad], order=1, mode="nearest")

def main(out):
    zero = np.zeros(U.shape); one = np.ones(U.shape); tiles = [(zero, zero, zero)] * 8; roads = [road(m) for m in range(16)]
    for channel in range(3): tiles += [tuple(r if k == channel else zero for k in range(3)) for r in roads]
    tiles.append((one, one, zero)); sheet = Image.new("RGBA", (CW * 8, CH * math.ceil(len(tiles) / 8)))
    for i, t in enumerate(tiles): sheet.paste(Image.fromarray((np.dstack([*t, INSIDE]) * 255).astype(np.uint8), "RGBA"), (i % 8 * CW, i // 8 * CH))
    sheet.save(out)

if __name__ == "__main__":
    main(sys.argv[1])
