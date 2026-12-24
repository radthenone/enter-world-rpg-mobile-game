"""Bezszwowe, malowane tekstury świata 3D: płaskie barwy, kilka tonów, jasne krawędzie i ciemniejsze fugi.

Użycie: python textures.py KATALOG_WYJŚCIOWY
Bez map normalnych i połysku: cieniowanie robi shader, a tekstura daje tylko rysunek.
"""
import os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
N = 1024        # rozdzielczość robocza; zapis jest dwa razy mniejszy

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
def save(name, c, size=512): Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((size, size), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))

def bricks(edge, tone, colors, cid, gap, seed, width=5.0, round_=16.0, light=1.14, dark=.88):
    """Kamienie albo cegły: edge to odległość od fugi, światło pada z lewej od góry."""
    r = np.random.default_rng(seed); h = gaussian_filter(sm(0, round_, edge), 2.5, mode="wrap"); l = -(np.roll(h, -2, 1) - np.roll(h, 2, 1)) * -1 - (np.roll(h, 2, 0) - np.roll(h, -2, 0)) * -1
    c = np.array([rgb(q) for q in colors])[r.integers(0, len(colors), cid.max() + 1)][cid] * tone[..., None]; c = mix(c, c * light + .02, spot(l, .10, .03)); c = mix(c, c * dark, spot(-l, .10, .03))
    f = noise(2.2, seed + 1, 3, 40); c = mix(c, c * .94, spot(f, .45)); c = mix(c, c * 1.05, spot(-f, .55)); return mix(flat(gap), c, sm(width - 1.5, width + 1.5, edge))

def cobble():
    r = np.random.default_rng(3); rows = 9; pts = np.array([((c + (.5 if k % 2 else 0) + r.uniform(-.3, .3)) / 8 % 1, (k + .5 + r.uniform(-.22, .22)) / rows) for k in range(rows) for c in range(8) if r.random() > .06])
    P = np.concatenate([pts + (i, j) for i in (-1, 0, 1) for j in (-1, 0, 1)]); y, x = (np.mgrid[0:N, 0:N] + .5) / N; d, i = cKDTree(P).query(np.stack([x.ravel(), y.ravel()], 1), k=2, workers=-1); d = d.reshape(N, N, 2) * N; cid = (i[:, 0] % len(pts)).reshape(N, N)
    wx, wy = 5 * noise(2.4, 1, 3, 20), 5 * noise(2.4, 2, 3, 20); e = warp(gaussian_filter(d[..., 1] - d[..., 0], 3, mode="wrap"), wx, wy); cid = warp(cid, wx, wy, 0).astype(int)
    save("cobble", bricks(e, r.uniform(.94, 1.05, len(pts))[cid], ["#e2d3b6", "#d6c6ad", "#ecdfc6", "#cdbfb2", "#dccbb0"], cid, "#a3937f", 4, 8, 34))

def rects(name, rows, cols, colors, gap, seed, width=5, tone=.06):
    r = np.random.default_rng(seed); hs = r.uniform(.85, 1.15, rows); ys = np.concatenate([[0], np.cumsum(hs / hs.sum())]) * N; dist = np.zeros((N, N)); cid = np.zeros((N, N), int)
    for j in range(rows):
        a, b = int(round(ys[j])), int(round(ys[j + 1])); ws = 1 + r.uniform(-.25, .25, cols); xs = np.concatenate([[0], np.cumsum(ws / ws.sum())]) * N; x = (np.arange(N) - (j % 2) * N / cols / 2 - r.uniform(0, 30)) % N; c = np.clip(np.searchsorted(xs, x, "right") - 1, 0, cols - 1)
        dx = np.minimum(x - xs[c], xs[c + 1] - x)[None]; yy = np.arange(a, b); dy = np.minimum(yy - ys[j], ys[j + 1] - yy)[:, None]; q = 22.0; dist[a:b] = q - np.hypot(np.clip(q - dx, 0, q), np.clip(q - dy, 0, q)); cid[a:b] = j * cols + c
    wx, wy = 4 * noise(2.4, seed + 5, 3, 16), 4 * noise(2.4, seed + 6, 3, 16); e = warp(dist, wx, wy); cid = warp(cid, wx, wy, 0).astype(int); save(name, bricks(e, r.uniform(1 - tone, 1 + tone, rows * cols)[cid], colors, cid, gap, seed, width, 20))

def wood(name, boards, colors, gap, seed):
    r = np.random.default_rng(seed); g = noise(1.8, seed, 2, 60, (18, 1)); y = np.arange(N); w = N / max(boards, 1); k = (y // w).astype(int); c = np.array([rgb(colors[i % len(colors)]) for i in range(max(boards, 1))])[k][:, None] * np.ones((1, N, 1))
    c = c * r.uniform(.95, 1.05, max(boards, 1))[k][:, None, None]; c = mix(c, c * .86, spot(g, .55, .04)); c = mix(c, c * 1.09, spot(-g, .7, .04))
    if boards: u = np.minimum(y % w, w - y % w)[:, None] + 2 * noise(2, seed + 2, 2, 12); c = mix(c, c * 1.14, (1 - sm(8, 12, u)) * ((y % w)[:, None] < w / 2)); c = mix(flat(gap), c, sm(3, 6, u))
    save(name, c)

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

def glass():
    y, x = np.mgrid[0:N, 0:N] / N; k = 6; a, b = ((x + y) * k / 2) % 1, ((x - y) * k / 2) % 1; e = np.minimum(np.minimum(a, 1 - a), np.minimum(b, 1 - b)); c = mix(flat("#8fd2ee"), rgb("#d6f3ff"), spot(noise(2.6, 61, 1, 6) + (x - y) * .3, .2, .1)); save("glass", mix(c, rgb("#5a5f7c"), 1 - sm(.045, .06, e)), 256)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); cobble(); path(); glass()
    rects("stone", 8, 4, ["#cfc6c4", "#c0b7bb", "#ddd3c8", "#b7b0ba"], "#8b8292", 12); rects("ashlar", 4, 2, ["#e9e2d8", "#ded6d0", "#f1eadd"], "#b3a9ad", 31, 4, .03)
    wood("plank", 6, ["#c98f55", "#bd824a", "#d59c62"], "#7a4d33", 70); wood("floor", 6, ["#d8a469", "#cc965a", "#e0b077"], "#8c5c3b", 90); wood("beam", 0, ["#94603f"], "#5e3b2a", 80)
    blotch("plaster", "#f6ead0", "#fff6e2", "#ead9b8", 21); blotch("grass", "#83c653", "#a0d964", "#6db24d", 45, strokes=900); blotch("rock", "#cdc7cf", "#e0dade", "#b4adbd", 15); blotch("slate", "#ffffff", "#ffffff", "#e2e2e2", 25, stretch=(1, 3))
    blotch("iron", "#5f6884", "#7d88a6", "#4c5470", 35); blotch("bark", "#9a6845", "#ae7a52", "#7e5338", 55, stretch=(5, 1)); blotch("cloth", "#ffffff", "#ffffff", "#ebebeb", 65, stretch=(1, 2))
