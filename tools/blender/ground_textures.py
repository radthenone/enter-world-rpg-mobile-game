"""Bezszwowe, malowane tekstury ziemi: płaskie barwy, kilka tonów, jasne krawędzie i ciemniejsze fugi.

Użycie: python textures.py KATALOG_WYJŚCIOWY
Jedna tekstura pokrywa trzy kafelki mapy, a miejsca dróg i wody daje maska z tools/blender/ground.py.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
N = 1024

def noise(beta=2.0, seed=0, lo=1, hi=None, stretch=(1, 1), n=N):
    """Szum okresowy o widmie 1/f^beta, wartości około -1..1. stretch > 1 wydłuża wzór w osi (x, y)."""
    r = np.random.default_rng(seed); f = np.fft.fft2(r.standard_normal((n, n))); fy = np.fft.fftfreq(n)[:, None] * n * stretch[1]; fx = np.fft.fftfreq(n)[None] * n * stretch[0]
    k = np.hypot(fx, fy); k[0, 0] = 1; a = k ** (-beta / 2) * (k >= lo)
    if hi: a = a * np.exp(-(k / hi) ** 2)
    a[0, 0] = 0; x = np.fft.ifft2(f * a).real; return x / (x.std() * 2.2)
def sm(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * (t[..., None] if np.ndim(t) else t)
def rgb(h): return np.array([int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)])
def flat(h): return np.zeros((N, N, 3)) + rgb(h)
def warp(h, dx, dy, order=1): y, x = np.mgrid[0:N, 0:N].astype(float); return map_coordinates(h, [y + dy, x + dx], order=order, mode="grid-wrap")
def spot(x, level, soft=.05): return sm(level - soft, level + soft, x)      # plama z ostrym, ale nie schodkowym brzegiem
# Jak w golden() z common.py: tło w słońcu złotej godziny. Pierwszy kolor przyciemnia farbę, drugi to światło.
GOLDEN = {"cobble": ((.72, .68, .64), (1.30, .98, .68)), "path": ((.72, .64, .54), (1.25, .96, .70)), "grass": ((.66, .66, .60), (1.20, .92, .66)), "field": ((.80, .74, .66), (1.25, .96, .66)), "water": ((.62, .74, .78), (1.0, .95, .85))}
def golden(name, c): paint, sun = (np.array(v) for v in GOLDEN[name]); c = (np.clip(c, 0, 1) * paint) ** 2.2 * sun; return np.clip(c, 0, 1) ** (1 / 2.2)
def save(name, c, size=1024):
    c = golden(name, c); Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))

def bricks(edge, tone, colors, cid, gap, seed, width=5.0, round_=16.0, light=1.14, dark=.88):
    """Kamienie albo cegły: edge to odległość od fugi, światło pada z lewej od góry."""
    r = np.random.default_rng(seed); h = gaussian_filter(sm(0, round_, edge), 2.5, mode="wrap"); l = -(np.roll(h, -2, 1) - np.roll(h, 2, 1)) * -1 - (np.roll(h, 2, 0) - np.roll(h, -2, 0)) * -1
    c = np.array([rgb(q) for q in colors])[r.integers(0, len(colors), cid.max() + 1)][cid] * tone[..., None]; c = mix(c, c * light + .02, spot(l, .10, .03)); c = mix(c, c * dark, spot(-l, .10, .03))
    f = noise(2.2, seed + 1, 3, 40); c = mix(c, c * .94, spot(f, .45)); c = mix(c, c * 1.05, spot(-f, .55)); return mix(flat(gap), c, sm(width - 1.5, width + 1.5, edge))

def cobble():
    r = np.random.default_rng(3); rows = 17; pts = np.array([((c + (.5 if k % 2 else 0) + r.uniform(-.3, .3)) / 15 % 1, (k + .5 + r.uniform(-.22, .22)) / rows) for k in range(rows) for c in range(15) if r.random() > .06])
    P = np.concatenate([pts + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)]); y, x = (np.mgrid[0:N, 0:N] + .5) / N; d, i = cKDTree(P).query(np.stack([x.ravel(), y.ravel()], 1), k=2, workers=-1); d = d.reshape(N, N, 2) * N; cid = (i[:, 0] % len(pts)).reshape(N, N)
    wx, wy = 4 * noise(2.4, 1, 3, 30), 4 * noise(2.4, 2, 3, 30); e = warp(gaussian_filter(d[..., 1] - d[..., 0], 3, mode="wrap"), wx, wy); cid = warp(cid, wx, wy, 0).astype(int)
    save("cobble", bricks(e, r.uniform(.94, 1.05, len(pts))[cid], ["#d9cdbd", "#cdc1b6", "#e4dacb", "#c4b9b5", "#d5c7b3"], cid, "#a08f86", 4, 5, 18))

def blotch(name, base, light, dark, seed, lo=2, hi=22, strokes=0.0, stretch=(1, 1), level=.35):
    a, b = noise(2.6, seed, lo, hi, stretch), noise(2.4, seed + 1, lo * 2, hi * 2, stretch); c = mix(flat(base), rgb(light), spot(a, level)); c = mix(c, rgb(dark), spot(-a, level + .1)); c = mix(c, c * 1.05, spot(b, .5)); c = mix(c, c * .95, spot(-b, .5))
    if strokes:
        r = np.random.default_rng(seed); s = np.zeros((N, N)); t = np.zeros((N, N))
        for x, y in r.integers(0, N, (int(strokes), 2)):       # drobne źdźbła malowane pędzlem
            h = r.integers(14, 30); lean = r.uniform(-.5, .5)
            for q in range(h): w = max(1, int(4.5 * (1 - q / h))); xs = (x + int(lean * q) + np.arange(-w, w)) % N; (s if (x + y) % 3 else t)[(y - q) % N, xs] = 1
        c = mix(c, rgb(light) * 1.05, .75 * gaussian_filter(s, .8, mode="wrap")); c = mix(c, rgb(dark) * .96, .7 * gaussian_filter(t, .8, mode="wrap"))
    save(name, c)

def path():
    r = np.random.default_rng(4); a, b = noise(2.6, 41, 2, 18), noise(2.2, 42, 5, 40); c = mix(flat("#e3c592"), rgb("#eed5a8"), spot(a, .35)); c = mix(c, rgb("#d2af7c"), spot(-a, .45)); c = mix(c, c * .95, spot(b, .5)); y, x = np.mgrid[0:N, 0:N]
    for px, py, q in zip(r.integers(0, N, 70), r.integers(0, N, 70), r.uniform(7, 20, 70)):
        dx, dy = (x - px + N / 2) % N - N / 2, (y - py + N / 2) % N - N / 2; d = np.hypot(dx, dy * 1.35) / q; m = 1 - sm(.9, 1.05, d); c = mix(c, rgb("#b8935f"), (1 - sm(.95, 1.15, np.hypot(dx - 3, (dy - 4) * 1.35) / q)) * .7); c = mix(c, mix(rgb("#cfc3b4"), rgb("#efe6d8"), spot(-(dx + dy) / q, .25)), m)
    save("path", c)

def water():
    """Spokojna tafla: szerokie, jasne pręgi. Falowanie dodaje shader."""
    a, b = noise(2.8, 51, 2, 12), noise(2.4, 52, 3, 20); c = mix(flat("#4fa3d8"), rgb("#5cb4e4"), spot(a, .2)); c = mix(c, rgb("#4392c8"), spot(-a, .45)); line = 1 - sm(.0, .07, np.abs(b)); save("water", mix(c, rgb("#9fdcf4"), line * .55))

def field():
    """Zagony: ciemna ziemia, jaśniejsze grzbiety i rzędy młodych roślin."""
    y = (np.arange(N) / N * 12) % 1; ridge = np.sin(np.pi * y)[:, None] * np.ones((N, N)); w = noise(2.4, 61, 3, 30) * .12; c = mix(flat("#8a5a3c"), rgb("#b57e52"), spot(ridge + w, .55, .06)); c = mix(c, c * .92, spot(noise(2.2, 62, 6, 60), .4)); r = np.random.default_rng(9); yy, xx = np.mgrid[0:N, 0:N]
    for k in range(12):
        for px in np.arange(18, N, 38): x0, y0 = px + r.uniform(-6, 6), (k + .5) / 12 * N + r.uniform(-4, 4); s = r.uniform(11, 15); ys = slice(max(0, int(y0 - 18)), int(y0 + 18)); xs = slice(max(0, int(x0 - 18)), int(x0 + 18)); dx, dy = xx[ys, xs] - x0, yy[ys, xs] - y0; t = np.arctan2(dy, dx); d = np.hypot(dx, dy) / (s * (.72 + .28 * np.cos(5 * t + px))); m = 1 - sm(.9, 1.0, d); c[ys, xs] = mix(c[ys, xs], mix(rgb("#4f9a3c"), rgb("#8fd158"), spot(-(dx + dy) / s, .1, .1)), m)
    save("field", c)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); cobble(); path(); water(); field(); blotch("grass", "#83c653", "#9ad662", "#6fb64f", 45, strokes=2600)
