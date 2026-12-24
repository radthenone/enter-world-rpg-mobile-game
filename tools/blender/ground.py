"""Atlas podłoża (8 kolumn, pole 264x136, romb 256x128).

Użycie: python ground.py PLIK_WYJŚCIOWY.png
Kolejność kafelków: 8 ziemi z suchą trawą, po 16 bruku, ścieżki i wody (maska sąsiadów), pole.
"""
import math, random, sys
import numpy as np
from PIL import Image

CW, CH, B = 264, 136, 0.016
yy, xx = np.mgrid[0:CH, 0:CW].astype(np.float32)
dx, dy = (xx + .5 - 132) / 128, (yy + .5 - 4) / 64
U, V = (dy + dx) / 2, (dy - dx) / 2
INSIDE = (U >= -B) & (U <= 1 + B) & (V >= -B) & (V <= 1 + B)

def noise(n, seed, u=None, v=None):
    """Szum okresowy co 1 kafelek, więc sąsiednie pola się zgadzają."""
    u = U if u is None else u; v = V if v is None else v
    g = np.random.default_rng(seed).random((n, n)).astype(np.float32)
    x, y = (u * n) % n, (v * n) % n
    i, j = x.astype(int) % n, y.astype(int) % n
    fx, fy = x - np.floor(x), y - np.floor(y)
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = g[j, i] * (1 - fx) + g[j, (i + 1) % n] * fx
    b = g[(j + 1) % n, i] * (1 - fx) + g[(j + 1) % n, (i + 1) % n] * fx
    return a * (1 - fy) + b * fy

def fbm(seed, base=4):
    return (noise(base, seed) + noise(base * 3, seed + 1) * .5 + noise(base * 9, seed + 2) * .3 + noise(base * 27, seed + 3) * .2) / 2

def col(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)

def mix(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]

def relief(h, k):
    """Światło z lewej góry na mapie wysokości."""
    gy, gx = np.gradient(h)
    return 1 + np.clip((gx + gy) * k, -.45, .4)

def soil(variant):
    h = fbm(10)
    c = mix(col("2b2723"), col("3e372c"), (h - .35) * 3)
    c = mix(c, col("343a28"), (fbm(20, 3) - .48) * 5)
    c = c * relief(h, 5)[..., None]
    img = np.clip(c, 0, 255)
    r = random.Random(20 + variant)
    for _ in range([60, 25, 100, 10, 70, 35, 90, 0][variant]):
        u, v = r.uniform(.1, .9), r.uniform(.1, .9)
        x, y = 132 + (u - v) * 128, 4 + (u + v) * 64
        for k in range(r.randint(3, 6)):     # źdźbła
            tx, ty = x + r.uniform(-7, 7), y - r.uniform(5, 14)
            colr = col(r.choice(["4a4a30", "57502f", "3c4230", "665a38"]))
            for t in np.linspace(0, 1, 14):
                px, py = int(x + (tx - x) * t), int(y + (ty - y) * t)
                if 0 <= px < CW - 1 and 0 <= py < CH:
                    img[py, px:px + 2] = colr * (.7 + .5 * t)
    for _ in range(12 if variant in (1, 3, 7) else 4):   # kamyki
        u, v = r.uniform(.15, .85), r.uniform(.15, .85)
        x, y, s = 132 + (u - v) * 128, 4 + (u + v) * 64, r.uniform(2, 5)
        d = ((xx - x) / s) ** 2 + ((yy - y) / (s * .6)) ** 2
        img = np.where((d < 1)[..., None], col("5a5452") * (1.15 - .4 * np.clip((yy - y) / s + .5, 0, 1))[..., None], img)
    return img

def inset(mask, a, wob, r):
    """Obrys drogi w układzie kafelka; bity 1,2,4,8 = sąsiad z boku -y,+x,+y,-x to zwykła ziemia."""
    n, e, s, w = [bool(mask & b) for b in (1, 2, 4, 8)]
    x0 = a if w else -B; x1 = 1 - a if e else 1 + B; y0 = a if n else -B; y1 = 1 - a if s else 1 + B
    R = .22; pts = []
    def corner(cx, cy, sx, sy, t0, on):
        if on: return [(cx + sx * R + R * math.cos(math.radians(t0 + k * 22.5)), cy + sy * R + R * math.sin(math.radians(t0 + k * 22.5))) for k in range(5)]
        return [(cx, cy)]
    def edge(p, q, on, nx, ny):
        if not on: return []
        return [(p[0] + (q[0] - p[0]) * t + nx * k, p[1] + (q[1] - p[1]) * t + ny * k) for t, k in ((.35, r.uniform(-wob, wob)), (.65, r.uniform(-wob, wob)))]
    pts += corner(x0, y0, 1, 1, 180, n and w) + edge((x0, y0), (x1, y0), n, 0, 1)
    pts += corner(x1, y0, -1, 1, 270, n and e) + edge((x1, y0), (x1, y1), e, 1, 0)
    pts += corner(x1, y1, -1, -1, 0, s and e) + edge((x1, y1), (x0, y1), s, 0, 1)
    pts += corner(x0, y1, 1, -1, 90, s and w) + edge((x0, y1), (x0, y0), w, 1, 0)
    return pts

def inside(poly, wobble=0.0, seed=5):
    u = U + (noise(14, seed) - .5) * wobble; v = V + (noise(14, seed + 1) - .5) * wobble
    r = np.zeros(U.shape, bool)
    for i in range(len(poly)):
        (a, b), (c, d) = poly[i - 1], poly[i]
        if b == d: continue
        r ^= ((b > v) != (d > v)) & (u < (c - a) * (v - b) / (d - b) + a)
    return r

def cobble_surface():
    n = 6
    r = np.random.default_rng(3)
    pts = (r.random((n, n, 2)) - .5) * .65 + .5
    tone = r.random((n, n))
    u = U + (noise(12, 40) - .5) * .045; v = V + (noise(12, 41) - .5) * .045
    d1 = np.full(U.shape, 9.0); d2 = d1.copy(); t = np.zeros(U.shape)
    ci, cj = np.floor(u * n).astype(int), np.floor(v * n).astype(int)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            i, j = ci + a, cj + b
            px, py = i + pts[j % n, i % n, 0], j + pts[j % n, i % n, 1]
            d = np.hypot(u * n - px, v * n - py)
            near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); t = np.where(near, tone[j % n, i % n], t); d1 = np.where(near, d, d1)
    edge = np.clip((d2 - d1) * 4.5, 0, 1)
    h = edge ** .5 + fbm(50, 8) * .5
    c = mix(col("46414a"), col("6c6566"), t)
    c = mix(col("17151a"), c, edge * 1.6) * (0.75 + .5 * fbm(51, 6))[..., None]
    return np.clip(c * relief(h, 1.6)[..., None], 0, 255)

def dirt_surface():
    h = fbm(60, 5)
    c = mix(col("3a2c22"), col("58432f"), (h - .35) * 2.6)
    c = mix(c, col("2a201c"), (fbm(61, 3) - .55) * 5)
    return np.clip(c * relief(h, 7)[..., None], 0, 255)

def road(mask, surface, a, wob, seed, rim=None):
    r = random.Random(seed + mask)
    base = soil(mask % 8)
    pl = inset(mask, a, wob, r)
    if rim:
        r2 = random.Random(seed + mask)
        base = np.where(inside(inset(mask, a * .45, wob, r2), .04)[..., None], col(rim) * (.8 + .4 * fbm(70, 8))[..., None], base)
    return np.where(inside(pl, .05 if wob else 0)[..., None], surface, base)

def water(mask):
    h = fbm(80, 3) + noise(5, 81, U * 1.0 + V * .0, V) * .3
    c = mix(col("0b1519"), col("1b3038"), (h - .5) * 2)
    glint = np.clip(1 - np.abs(noise(6, 82) - noise(11, 83)) * 14, 0, 1) * (noise(4, 84) > .55)
    c = mix(c, col("5a7a88"), glint * .7)
    return road(mask, c, .14, .02, 300, rim="2a2420")

def field():
    ridge = np.abs(np.sin(V * math.pi * 4))
    c = mix(col("1e1612"), col("4a3426"), ridge) * (.75 + .5 * fbm(90, 8))[..., None]
    c = np.clip(c * relief(ridge + fbm(91, 9), 2)[..., None], 0, 255)
    plants = (noise(10, 92) > .68) & (ridge > .7)
    return np.where(plants[..., None], col("3f4a2a") * (.6 + .8 * noise(40, 93))[..., None], c)

def main(out):
    tiles = [soil(i) for i in range(8)]
    cs, ds = cobble_surface(), dirt_surface()
    tiles += [road(m, cs, .09, .025, 100) for m in range(16)]
    tiles += [road(m, ds, .12, .03, 200) for m in range(16)]
    tiles += [water(m) for m in range(16)]
    tiles.append(field())
    sheet = Image.new("RGBA", (CW * 8, CH * math.ceil(len(tiles) / 8)))
    for i, t in enumerate(tiles):
        a = (INSIDE * 255).astype(np.uint8)
        sheet.paste(Image.fromarray(np.dstack([np.clip(t, 0, 255).astype(np.uint8), a]), "RGBA"), (i % 8 * CW, i // 8 * CH))
    sheet.save(out)

if __name__ == "__main__":
    main(sys.argv[1])
