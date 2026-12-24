"""Bezszwowe tekstury materiałów próbki 3D, liczone z mapy wysokości.

Użycie: python textures.py KATALOG_WYJŚCIOWY
Każdy materiał to dwa pliki: NAZWA_a.png (kolor) i NAZWA_n.png
(R, G: normalna, B: szorstkość, A: zacienienie szczelin).
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

OUT = sys.argv[1] if len(sys.argv) > 1 else "."

def noise(n, beta=2.0, seed=0, lo=1, hi=None, stretch=(1, 1)):
    """Szum okresowy o widmie 1/f^beta, wartości około -1..1. stretch > 1 wydłuża wzór w osi (x, y)."""
    r = np.random.default_rng(seed)
    f = np.fft.fft2(r.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None] * n * stretch[1]; fx = np.fft.fftfreq(n)[None] * n * stretch[0]
    k = np.hypot(fx, fy); k[0, 0] = 1
    a = k ** (-beta / 2) * (k >= lo)
    if hi: a = a * np.exp(-(k / hi) ** 2)
    a[0, 0] = 0
    x = np.fft.ifft2(f * a).real
    return x / (x.std() * 2.2)

def sm(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)

def mix(a, b, t):
    return a + (b - a) * t[..., None] if np.ndim(t) else a + (b - a) * t

def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])

def blur(h, s): return gaussian_filter(h, s, mode="wrap")

def warp(h, dx, dy):
    n = len(h); y, x = np.mgrid[0:n, 0:n].astype(float)
    return map_coordinates(h, [y + dy, x + dx], order=1, mode="grid-wrap")

def save(name, color, height, rough, strength, ao_k=1.0, size=None):
    """height w pikselach (przy rozdzielczości roboczej)."""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2 * strength
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2 * strength
    l = np.sqrt(gx * gx + gy * gy + 1)
    ao = np.ones_like(height)
    for s in (3, 9, 24): ao -= ao_k * np.clip(blur(height, s) - height, 0, None) / (s * 1.6)
    ao = np.clip(ao, 0.12, 1)
    nm = np.stack([-gx / l * 0.5 + 0.5, gy / l * 0.5 + 0.5, np.clip(rough, 0.04, 1), ao], -1)
    for suffix, a in (("a", color), ("n", nm)):
        im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
        if size: im = im.resize((size, size), Image.LANCZOS)
        im.save(os.path.join(OUT, "%s_%s.png" % (name, suffix)))

def voronoi(n, pts):
    """pts w 0..1; zwraca F1, F2 (piksele) i numer komórki."""
    P = np.concatenate([pts + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)])
    y, x = (np.mgrid[0:n, 0:n] + 0.5) / n
    d, i = cKDTree(P).query(np.stack([x.ravel(), y.ravel()], 1), k=2, workers=-1)
    return d[:, 0].reshape(n, n) * n, d[:, 1].reshape(n, n) * n, (i[:, 0] % len(pts)).reshape(n, n)

def cobble(n=1024):
    r = np.random.default_rng(3); rows = 12
    pts = np.array([((c + (0.5 if k % 2 else 0) + r.uniform(-.33, .33)) / 10 % 1, (k + 0.5 + r.uniform(-.24, .24)) / rows) for k in range(rows) for c in range(10) if r.random() > .07])
    f1, f2, cid = voronoi(n, pts)
    w = noise(n, 2.2, 1, 6)
    e = warp(f2 - f1, 5 * w, 5 * noise(n, 2.2, 2, 6))
    cid = np.round(map_coordinates(cid, [(np.mgrid[0:n, 0:n][0] + 5 * noise(n, 2.2, 2, 6)), np.mgrid[0:n, 0:n][1] + 5 * w], order=0, mode="grid-wrap")).astype(int)
    m = len(pts); top = sm(1.5, 20, e)
    y, x = np.mgrid[0:n, 0:n] / n
    dx = (x - pts[cid, 0] + 0.5) % 1 - 0.5; dy = (y - pts[cid, 1] + 0.5) % 1 - 0.5
    tilt = (dx * r.uniform(-1, 1, m)[cid] + dy * r.uniform(-1, 1, m)[cid]) * 110
    fine = noise(n, 1.7, 5, 8)
    h = top * (15 + r.uniform(-4, 4, m)[cid] + tilt) + fine * 2.2 * top + noise(n, 2.4, 6, 20) * 1.6 * (1 - top) - sm(0.75, 1.1, noise(n, 2.2, 8, 12)) * 4 * top
    base = np.array([rgb("#5b5654"), rgb("#4b484a"), rgb("#635a50"), rgb("#524c46"), rgb("#6a645e")])[r.integers(0, 5, m)][cid]
    c = base * (0.86 + 0.22 * fine + 0.1 * r.uniform(-1, 1, m)[cid])[..., None]
    c = mix(c, rgb("#8d8880"), 0.35 * sm(0.55, 0.95, top) * sm(0.1, 0.8, noise(n, 1.6, 9, 10)))
    gap = rgb("#1f1a15") * (1 + 0.5 * noise(n, 1.4, 10, 20))[..., None]
    moss = sm(0.1, 0.7, noise(n, 2.4, 11, 2))
    gap = mix(gap, rgb("#2b3119"), moss * 0.8)
    c = mix(gap, c, sm(0.1, 0.6, top))
    save("cobble", c, h, 0.62 + 0.12 * fine + 0.25 * (1 - top), 0.55, 1.1)

def rects(n, rows, cols, seed, gap, jit=0.28):
    """Układ cegieł: odległość od krawędzi i numer."""
    r = np.random.default_rng(seed)
    hs = r.uniform(0.75, 1.25, rows); ys = np.concatenate([[0], np.cumsum(hs / hs.sum())]) * n
    dist = np.zeros((n, n)); cid = np.zeros((n, n), int); u = np.zeros((n, n)); k = 0
    for j in range(rows):
        a, b = int(round(ys[j])), int(round(ys[j + 1]))
        ws = 1 + r.uniform(-jit, jit, cols); xs = np.concatenate([[0], np.cumsum(ws / ws.sum())]) * n
        off = r.uniform(0, n / cols) + (j % 2) * n / cols / 2
        x = (np.arange(n) - off) % n
        c = np.clip(np.searchsorted(xs, x, "right") - 1, 0, cols - 1)
        dx = np.minimum(x - xs[c], xs[c + 1] - x)
        yy = np.arange(a, b); dy = np.minimum(yy - ys[j], ys[j + 1] - yy)
        q = 14.0
        ex, ey = np.clip(q - dx, 0, q)[None], np.clip(q - dy, 0, q)[:, None]
        dist[a:b] = q - np.hypot(ex, ey) - gap
        cid[a:b] = k + c; k += cols
    return dist, cid, k

def blocks(name, rows, cols, colors, seed, n=1024, depth=11, mortar="#2c2723", size=None):
    r = np.random.default_rng(seed)
    d, cid, m = rects(n, rows, cols, seed, 1.5)
    wx, wy = 5 * noise(n, 2.4, seed + 1, 5), 5 * noise(n, 2.4, seed + 2, 5)
    d = warp(d, wx, wy)
    yy, xx = np.mgrid[0:n, 0:n]
    cid = map_coordinates(cid, [yy + wy, xx + wx], order=0, mode="grid-wrap")
    fine = noise(n, 1.8, seed + 3, 6); chip = sm(0.7, 1.2, noise(n, 2.0, seed + 4, 14))
    top = sm(-1, 9, d - chip * 7)
    h = top * (depth + r.uniform(-3, 3, m)[cid]) + (fine * 2.2 + noise(n, 2.6, seed + 5, 4) * 3) * top + noise(n, 1.8, seed + 6, 20) * (1 - top)
    pal = np.array([rgb(c) for c in colors])
    c = pal[r.integers(0, len(pal), m)][cid] * (0.88 + 0.2 * fine + 0.1 * r.uniform(-1, 1, m)[cid])[..., None]
    c = mix(c, c * 1.45, 0.5 * sm(0.3, 0.8, top) * (1 - sm(0.8, 1, top)))
    c = mix(rgb(mortar) * (1 + 0.3 * noise(n, 1.4, seed + 7, 20))[..., None], c, sm(0.05, 0.6, top))
    grime = sm(0.1, 1.1, noise(n, 2.6, seed + 8, 1)); c = c * (1 - 0.4 * grime)[..., None]
    save(name, c, h, 0.8 + 0.1 * fine, 0.6, 1.0, size)

def plaster(n=1024):
    f = noise(n, 2.0, 21, 4); big = noise(n, 2.8, 22, 1)
    pts = np.random.default_rng(5).uniform(0, 1, (26, 2))
    f1, f2, _ = voronoi(n, pts); e = warp(f2 - f1, 22 * noise(n, 2.2, 23, 4), 22 * noise(n, 2.2, 24, 4))
    crack = (1 - sm(0.5, 3.2, e)) * sm(0.0, 0.5, noise(n, 2.4, 25, 2))
    hole = sm(0.72, 0.8, big + 0.25 * f)
    d, cid, m = rects(n, 18, 7, 9, 1.0)
    br = sm(0, 5, d); r = np.random.default_rng(8)
    h = (1 - hole) * (9 + 2.2 * f + noise(n, 2.6, 26, 3) * 4) + hole * br * 4 - crack * 5
    c = rgb("#8f806a") * (0.92 + 0.16 * f)[..., None]
    c = mix(c, rgb("#5b4a3a"), 0.65 * sm(0.0, 1.2, big)); c = mix(c, rgb("#a99a82"), 0.4 * sm(0.2, 1.0, -big))
    c = mix(c, rgb("#544432"), 0.45 * sm(0.2, 1, noise(n, 2.0, 27, 2, stretch=(1, 0.18))))
    bc = rgb("#5b372b") * (0.8 + 0.4 * r.uniform(0, 1, m)[cid])[..., None]; bc = mix(rgb("#4b443c") + 0 * bc, bc, br)
    c = mix(c, bc, hole) * (1 - 0.65 * crack)[..., None]
    save("plaster", c, h, 0.88 + 0.06 * f, 0.55)

def grain(n, seed, along=0.06):
    """Słoje drewna wzdłuż osi x."""
    a = noise(n, 1.7, seed, 3, stretch=(1 / along, 1)); b = noise(n, 2.2, seed + 1, 1, stretch=(1 / 0.25, 1))
    ring = np.sin(b * 9 + a * 1.2)
    return a, ring

def wood(name, boards, color, dark, seed, n=1024, size=None, rough=0.72):
    r = np.random.default_rng(seed); a, ring = grain(n, seed + 3)
    if boards:
        ys = np.arange(n); w = n / boards; k = (ys // w).astype(int); u = np.minimum(ys % w, w - ys % w)
        shift = r.integers(0, n, boards); a = np.stack([np.roll(a[y], shift[k[y]]) for y in ys]); ring = np.stack([np.roll(ring[y], shift[k[y]]) for y in ys])
        edge = np.broadcast_to(u[:, None], (n, n)) + noise(n, 2.0, seed + 5, 3) * 1.6
        # czoła desek: jedna przerwa na deskę
        xs = r.integers(0, n, boards)[k][:, None]; ex = np.abs((np.arange(n)[None] - xs + n / 2) % n - n / 2)
        top = sm(1, 8, np.minimum(edge, ex + 1.0)); tone = r.uniform(0.75, 1.2, boards)[k][:, None]; lift = r.uniform(-3, 3, boards)[k][:, None]
    else: top = np.ones((n, n)); tone = 1.0; lift = 0.0
    split = sm(0.95, 1.5, noise(n, 1.9, seed + 7, 4, stretch=(1 / 0.035, 1)))
    h = top * (9 + lift + a * 2.2 + ring * 0.8) - split * 6 * top
    c = mix(rgb(color) + np.zeros((n, n, 3)), rgb(dark), np.clip(0.42 + 0.3 * a + 0.2 * ring, 0, 1)) * (tone * (0.95 + 0.1 * noise(n, 2.5, seed + 9, 2)))[..., None]
    c = c * (0.2 + 0.8 * top)[..., None] * (1 - 0.6 * split)[..., None]
    c = mix(c, rgb("#8c7b66"), 0.16 * sm(0.4, 1.2, a))
    save(name, c, h, rough + 0.1 * a, 0.6, 1.0, size)

def simple(name, colors, seed, rough, amp=4, beta=2.0, n=512, stretch=(1, 1), strength=0.7, dr=0.1):
    f = noise(n, beta, seed, 2, stretch=stretch); g = noise(n, 2.4, seed + 1, 1, stretch=stretch); s = noise(n, 1.2, seed + 2, 24)
    c = mix(rgb(colors[0]) + np.zeros((n, n, 3)), rgb(colors[1]), sm(-0.8, 0.8, f + 0.4 * g))
    if len(colors) > 2: c = mix(c, rgb(colors[2]), 0.7 * sm(0.45, 1.0, g + 0.3 * s))
    save(name, c * (0.95 + 0.1 * s)[..., None], f * amp + s * 0.6, rough + dr * f, strength)

def dirt(n=1024):
    f = noise(n, 2.0, 41, 3); g = noise(n, 2.8, 42, 1); r = np.random.default_rng(4)
    pts = r.uniform(0, 1, (900, 2)); f1, f2, cid = voronoi(n, pts); rad = r.uniform(-6, 11, 900)[cid]
    st = sm(0, 1, np.clip((rad - f1) / 5, 0, 1)) * (rad > 2)
    h = f * 6 + g * 8 + st * 6 + noise(n, 1.4, 44, 20) * 1.0
    c = mix(rgb("#33291f") + np.zeros((n, n, 3)), rgb("#4b3d2c"), sm(-1, 1, f)); c = mix(c, rgb("#241c16"), 0.7 * sm(0, 1, -g))
    grass = sm(0.05, 0.7, noise(n, 2.2, 45, 3)); blades = noise(n, 1.2, 46, 30)
    c = mix(c, rgb("#3a3d20") * (1 + 0.5 * blades)[..., None], 0.75 * grass); h += grass * blades * 2.5
    c = mix(c, rgb("#6a635b") * r.uniform(0.7, 1.2, 900)[cid][..., None], st)
    save("dirt", c, h, 0.9 - 0.15 * sm(0, 1, -g), 0.5)

def cloth(n=512):
    y, x = np.mgrid[0:n, 0:n]
    weave = np.sin(x * 2 * np.pi * 64 / n) * np.sin(y * 2 * np.pi * 64 / n); f = noise(n, 2.2, 51, 2)
    c = np.ones((n, n, 3)) * (0.62 + 0.12 * f + 0.06 * weave)[..., None]
    save("cloth", c, weave * 0.8 + f * 5, 0.93 + 0 * f, 0.6)

def glass(n=512):
    """Witraż z ołowianą kratą w romby; kolor to świecenie."""
    y, x = np.mgrid[0:n, 0:n] / n; k = 8
    a = ((x + y) * k / 2) % 1; b = ((x - y) * k / 2) % 1
    e = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)) * n / k * 1.4
    cid = (np.floor((x + y) * k / 2) * 7 + np.floor((x - y) * k / 2) * 13).astype(int) % 64
    tone = np.random.default_rng(2).uniform(0.45, 1.1, 64)[cid]; lead = 1 - sm(3, 6, e)
    c = mix(rgb("#d9772a") + np.zeros((n, n, 3)), rgb("#ffc06a"), sm(-0.6, 0.8, noise(n, 2.4, 61, 1))) * tone[..., None]
    save("glass", c * (1 - 0.95 * lead)[..., None], lead * 5 + noise(n, 2.2, 62, 4), 0.25 + 0.4 * lead, 0.7)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    cobble(); plaster(); dirt()
    blocks("stone", 9, 5, ["#6a676a", "#5a585d", "#746c64", "#625e5c", "#7d7671"], 12)
    blocks("ashlar", 4, 2, ["#77747a", "#6b696f", "#827c78"], 31, depth=7, size=1024)
    wood("plank", 7, "#5b4230", "#2c1d13", 70)
    wood("floor", 6, "#6b4c33", "#38251a", 90, rough=0.6)
    wood("beam", 0, "#4b3626", "#23170f", 80, size=512)
    simple("rock", ["#4e4c50", "#75706e", "#38372f"], 100, 0.85, 6)
    simple("slate", ["#2e323c", "#454851", "#3b3f2c"], 110, 0.6, 3.5, stretch=(1, 0.5))
    simple("iron", ["#2b2b2f", "#4a4847", "#4d3322"], 120, 0.5, 2.2, 1.6, dr=0.2)
    simple("bark", ["#2a221d", "#4b4038", "#23201b"], 130, 0.9, 9, 1.9, stretch=(1, 0.14))
    cloth(); glass()
