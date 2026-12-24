"""Kawałek miasteczka: rynek, karczma z wnętrzem, kościół, domy, cmentarz, las i wypalone światło dnia.

Użycie: python town.py KATALOG_MODELI [próbki]
Układ: metry, x na wschód, y na północ, z w górę. Kamera gry patrzy z południowego wschodu,
więc widać ściany południowe i wschodnie.
Zapisuje town.glb (kolor wierzchołka: r słońce bez cienia, g otwarte niebo, b lampy, alfa to odcień),
ground_light.png (to samo dla ziemi, alfa to mrok strefy), town.json (lampy, rośliny i kolizje).
Posąg na rynku to gotowa siatka statue.npz.
"""
import json, math, os, random, sys, time
import numpy as np
import bpy
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from geo import Geo, R3

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
SAMPLES = int(sys.argv[2]) if len(sys.argv) > 2 else 256
GROUND = 132.0           # bok kwadratu ziemi, środek w (0, 0)
LIGHT_SIDE = 1536        # bok tekstury światła na ziemi
bpy.ops.wm.read_factory_settings(use_empty=True)
G = Geo(7); rng = random.Random(11)
LIGHTS, COLS = [], []    # lampy do gry i do wypalania; pudełka kolizji

def light(kind, at, energy, color=(1, 0.55, 0.22), radius=0.12, reach=7.0):
    p = G.M @ np.array(at, float) + G.T
    LIGHTS.append(dict(kind=kind, at=[round(float(v), 3) for v in p], energy=energy, color=color, radius=radius, reach=reach))

def col(c, size, rz=0.0):
    p = G.M @ np.array(c, float) + G.T
    COLS.append(dict(at=[round(float(v), 3) for v in p], size=[float(v) for v in size], rz=rz + math.atan2(G.M[1, 0], G.M[0, 0])))

# ---------- elementy ----------
def arch(w, h, n=8, point=0.8):
    """Obrys ostrołuku od lewego dołu przez szczyt do prawego dołu."""
    r = w / 2; k = w * point; pts = [(-r, 0.0)]
    for i in range(n + 1):
        a = i / n; pts.append((-r * (1 - a ** 1.7) if a else -r, h - k + k * math.sin(a * math.pi / 2) ** 0.9))
    return pts + [(-x, z) for x, z in reversed(pts[:-1])]

class Wall:
    """Lokalny układ na ścianie: u w poziomie, z w górę, o na zewnątrz. side: S, E, N, W."""
    def __init__(s, side, at, u0=0.0):
        s.n = dict(S=(0, -1), E=(1, 0), N=(0, 1), W=(-1, 0))[side]; s.side = side; s.at = at
        s.t = (-s.n[1], s.n[0])
    def p(s, u, z, o=0.0):
        x = s.t[0] * u + s.n[0] * o; y = s.t[1] * u + s.n[1] * o
        return (x + (s.at if s.n[0] else 0), y + (s.at if s.n[1] else 0), z)
    def box(s, u, z, w, h, d, mat, o=0.0, **k):
        G.box(s.p(u, z, o), (w, d, h) if s.n[1] else (d, w, h), mat, **k)
    def beam(s, a, b, w, mat, d=0.12, o=0.0, **k):
        A, B = np.array(s.p(*a, o)), np.array(s.p(*b, o)); G.beam(A, B, w, mat, d, **k)
    def fill(s, u, z, pts, mat, o, tint=None):
        P = [s.p(u + a, z + b, o) for a, b in pts][::-1]
        U = [(a, b) for a, b in pts][::-1]
        c = np.mean(P, 0); V = [c] + P; n = np.array([s.n[0], s.n[1], 0.0])
        F = [(0, i + 1, (i + 1) % len(P) + 1) for i in range(len(P))]
        G.add(mat, V, [n] * len(V), [np.mean(U, 0)] + U, F, tint)
    def band(s, u, z, a, b, mat, o0, o1, tint=None):
        """Obramowanie między obrysami a (wewn.) i b (zewn.), od głębokości o0 do o1."""
        n = np.array([s.n[0], s.n[1], 0.0]); ln = 0.0
        for i in range(len(a) - 1):
            q = [np.array(s.p(u + x, z + y, o)) for (x, y), o in ((a[i], o1), (a[i + 1], o1), (b[i + 1], o1), (b[i], o1), (b[i], o0), (b[i + 1], o0), (a[i], o0), (a[i + 1], o0))]
            l = np.linalg.norm(q[1] - q[0]); th = np.linalg.norm(q[3] - q[0]); d = abs(o1 - o0)
            for f, wdt in (((0, 1, 2, 3), th), ((3, 2, 5, 4), d), ((6, 7, 1, 0), d)):
                Q = [q[k] for k in f]; m = np.cross(Q[1] - Q[0], Q[2] - Q[0])
                want = n if f[0] == 0 else (Q[0] - q[0] if f[0] == 3 else q[0] - q[3])
                uv = [(ln, 0), (ln + l, 0), (ln + l, wdt), (ln, wdt)]
                if m @ want < 0: Q = Q[::-1]; uv = uv[::-1]; m = -m
                m /= np.linalg.norm(m) + 1e-9
                G.add(mat, Q, [m] * 4, uv, [(0, 1, 2, 3)], tint)
            ln += l
    def window(s, u, z, w, h, frame="rock", glass="glass", spill=1.0, bars=True):
        a = arch(w, h); b = [(x * (w + 0.26) / w, y * (h + 0.16) / h) for x, y in a]
        s.band(u, z, a, b, frame, -0.05, 0.1, 0.62); s.fill(u, z, a, glass, 0.015)
        s.box(u, z - 0.06, w + 0.42, 0.12, 0.24, frame, 0.06, tint=0.6)
        if bars:
            s.box(u, z + h * 0.45, 0.05, h * 0.9, 0.05, "iron", 0.04, bevel=0.01)
            s.box(u, z + h * 0.5, w, 0.05, 0.05, "iron", 0.04, bevel=0.01)
        if spill: light("window", s.p(u, z + h * 0.45, 0.35), 14 * spill * w * h, (1, 0.6, 0.27), 0.25, 4)
    def door(s, u, z, w, h, frame="ashlar", leaf=True):
        a = arch(w, h, 8, 0.55); b = [(x * (w + 0.6) / w, y * (h + 0.32) / h) for x, y in a]
        s.band(u, z, a, b, frame, -0.05, 0.2, 0.6)
        c = [(x * (w + 0.2) / w, y * (h + 0.1) / h) for x, y in a]; s.band(u, z, a, c, "rock", 0, 0.27, 0.75)
        if leaf:
            s.fill(u, z, a, "beam", 0.01, 0.25)
            k = max(3, round(w / 0.24))
            for i in range(k):
                x = -w / 2 + w * (i + 0.5) / k; t = min(range(len(a)), key=lambda q: abs(a[q][0] - x) + (0 if a[q][1] > h * 0.4 else 9))
                s.box(u + x, z + a[t][1] * 0.49, w / k - 0.025, a[t][1] * 0.96, 0.07, "plank", 0.05)
            for zz in (0.22, 0.6): s.box(u, z + h * zz, w * 0.94, 0.09, 0.03, "iron", 0.1, bevel=0.01)
            G.tube([s.p(u + w * 0.3 + 0.07 * math.cos(q), z + h * 0.42 + 0.07 * math.sin(q), 0.14) for q in np.linspace(0, 6.28, 9)], 0.014, "iron", 5)

def wall_x(x0, x1, y, z0, z1, t, mat, doors=()):
    """Ściana wzdłuż x o grubości t z otworami [(środek, szerokość, wysokość)]."""
    cur = x0
    for c, w, h in sorted(doors):
        G.wall(((cur + c - w / 2) / 2, y, (z0 + z1) / 2), (c - w / 2 - cur, t, z1 - z0), mat, bevel=0)
        G.wall((c, y, (z0 + h + z1) / 2), (w, t, z1 - z0 - h), mat, bevel=0); cur = c + w / 2
    G.wall(((cur + x1) / 2, y, (z0 + z1) / 2), (x1 - cur, t, z1 - z0), mat, bevel=0)

def quoins(x, y, z0, z1, mat="ashlar", k=1.0):
    z = z0; i = 0
    while z < z1 - 0.1:
        h = min(rng.uniform(0.26, 0.34) * k, z1 - z); a, b = ((0.62, 0.44) if i % 2 else (0.44, 0.62))
        G.box((x, y, z + h / 2), (a * k, b * k, h - 0.015), "rock", bevel=0.03, tint=rng.uniform(0.45, 0.8)); z += h; i += 1

def roof(x0, y0, x1, y1, z, rise, axis="x", over=0.45, mat="slate", gable="plaster", row=0.3, ends=(1, 1)):
    """Stromy dach z osobnych łupków, lekko zapadnięta kalenica."""
    if axis == "x": A0, A1, B0, B1 = x0, x1, y0, y1; q = lambda a, b, h: np.array([a, b, h])
    else: A0, A1, B0, B1 = y0, y1, x0, x1; q = lambda a, b, h: np.array([b, a, h])
    mid, half = (B0 + B1) / 2, (B1 - B0) / 2; sl = rise / half; L = A1 - A0
    sag = lambda a, d: -0.16 * math.sin(math.pi * min(1, max(0, (a - A0) / L))) * (1 - 0.6 * d / half)
    norm = math.hypot(1, sl)
    for a, e in zip((A0, A1), ends):
        if gable and e:
            for k in range(6):
                f0, f1 = k / 6, (k + 1) / 6
                P = [q(a, mid - half * (1 - f0), z + rise * f0), q(a, mid + half * (1 - f0), z + rise * f0), q(a, mid + half * (1 - f1), z + rise * f1), q(a, mid - half * (1 - f1), z + rise * f1)]
                m = np.cross(P[1] - P[0], P[2] - P[0]); out = q(a, mid, 0) - q((A0 + A1) / 2, mid, 0)
                if m @ out < 0: P = P[::-1]
                if k == 5: P = [p for i, p in enumerate(P) if not any(np.allclose(p, P[j]) for j in range(i))]
                G.poly(P, gable, uv=[(p[0] + p[1], p[2]) for p in P], tint=0.5)
    for sg in (-1, 1):
        ln = half + over; n = int(ln / row) + 1; nv = q(0, sg * sl, 1); nv = (nv - q(0, 0, 0)) / norm
        P = lambda a, d, up: q(a, mid + sg * d, z + rise - sl * d + sag(a, d)) + nv * up
        for a0 in np.linspace(A0 - over, A1 + over, 9)[:-1]:    # spód
            a1 = a0 + (L + 2 * over) / 8; Q = [P(a0, 0, -0.05), P(a1, 0, -0.05), P(a1, ln, -0.05), P(a0, ln, -0.05)]
            m = np.cross(Q[1] - Q[0], Q[2] - Q[0]); Q = Q if m[2] < 0 else Q[::-1]; G.poly(Q, "beam", tint=0.2)
        for i in range(n):
            d0 = ln * i / n; d1 = d0 + ln / n * 1.35; a = A0 - over - (i % 2) * 0.12
            while a < A1 + over:
                w = rng.uniform(0.2, 0.36); a0, a1 = max(a, A0 - over), min(a + w - 0.012, A1 + over); a += w
                if a1 - a0 < 0.06 or rng.random() < 0.006: continue
                tail = min(ln + 0.08, d1 + rng.uniform(-0.03, 0.035)); up = 0.05 + rng.uniform(0, 0.03); t = rng.uniform(0.2, 0.75) if rng.random() < 0.9 else 0.95
                V = [P(a0, d0, 0.0), P(a1, d0, 0.0), P(a1, tail, up), P(a0, tail, up), P(a1, tail, -0.02), P(a0, tail, -0.02)]
                e = q(0, sg, -sl) - q(0, 0, 0); e = e / np.linalg.norm(e)
                N = [nv, nv, nv * 0.8 + e * 0.6, nv * 0.8 + e * 0.6, e, e]
                F = [(0, 1, 2, 3), (3, 2, 4, 5)]
                if np.cross(V[1] - V[0], V[2] - V[0]) @ nv < 0: F = [f[::-1] for f in F]
                ou = rng.uniform(0, 5); G.add(mat, V, N, [(a0 + ou, d0), (a1 + ou, d0), (a1 + ou, tail), (a0 + ou, tail), (a1 + ou, tail + .06), (a0 + ou, tail + .06)], F, t)
        for a in (A0 - over, A1 + over):
            G.beam(P(a, -0.05, 0.03), P(a, ln + 0.05, 0.03), 0.12, "beam", 0.26, tint=0.35)
            G.beam(P(a, ln * 0.5, 0.09), P(a, ln + 0.05, 0.09), 0.16, "beam", 0.05, tint=0.3)
    a = A0 - over
    while a < A1 + over:
        b = min(A1 + over, a + 0.42); G.tube([q(a, mid, z + rise + 0.05 + sag(a, 0)), q(b, mid, z + rise + 0.08 + sag(b, 0))], [0.14, 0.125], mat, 8, tint=rng.uniform(0.3, 0.6)); a = b
    for a in (A0 - over, A1 + over):
        G.tube([q(a, mid, z + rise), q(a, mid, z + rise + 0.45), q(a, mid, z + rise + 0.95)], [0.06, 0.045, 0.006], "iron", 6); G.ball(q(a, mid, z + rise + 0.45), 0.09, "iron", 8)

def timber(W, u0, u1, z0, z1, bays, windows=(), o=0.03):
    for z in (z0 + 0.12, z1 - 0.12): W.box((u0 + u1) / 2, z, u1 - u0 + 0.1, 0.24, 0.16, "beam", o)
    st = (u1 - u0 - 0.22) / bays
    for i in range(bays + 1): W.box(u0 + 0.11 + st * i, (z0 + z1) / 2, 0.22, z1 - z0 - 0.4, 0.14, "beam", o)
    for i in range(bays):
        a = u0 + 0.22 + st * i; b = a + st - 0.22
        if i in windows:
            W.box((a + b) / 2, z0 + 0.72, b - a, 0.16, 0.13, "beam", o); continue
        m = (z0 + z1) / 2
        W.box((a + b) / 2, m, b - a, 0.15, 0.12, "beam", o)
        if i % 2: W.beam((a, z0 + 0.24), (b, m - 0.06), 0.13, "beam", 0.1, o); W.beam((b, m + 0.06), (a, z1 - 0.24), 0.13, "beam", 0.1, o)
        else: W.beam((b, z0 + 0.24), (a, m - 0.06), 0.13, "beam", 0.1, o); W.beam((a, m + 0.06), (b, z1 - 0.24), 0.13, "beam", 0.1, o)

def lantern(at, energy=60, arm=None):
    x, y, z = at
    if arm: G.tube([(x - arm[0], y - arm[1], z + 0.1), (x - arm[0] * .5, y - arm[1] * .5, z + 0.42), (x, y, z + 0.4), (x, y, z + 0.24)], 0.022, "iron", 6)
    G.lathe((x, y, z), [(0.02, -0.2), (0.12, -0.18), (0.1, -0.14)], "iron", 6)
    G.lathe((x, y, z), [(0.085, -0.14), (0.115, 0.12)], "glow", 6)
    G.lathe((x, y, z), [(0.17, 0.12), (0.1, 0.2), (0.03, 0.26), (0.03, 0.3), (0.0, 0.3)], "iron", 6)
    for q in range(6): G.beam((x + 0.09 * math.cos(q * 1.047), y + 0.09 * math.sin(q * 1.047), z - 0.15), (x + 0.12 * math.cos(q * 1.047), y + 0.12 * math.sin(q * 1.047), z + 0.13), 0.014, "iron", bevel=0)
    light("lamp", (x + (arm[0] * .5 if arm else 0), y + (arm[1] * .5 if arm else 0), z - .32), energy)   # pod latarnią, żeby jej spód nie rzucał plamy

def lamp_post(x, y, a=0.0):
    G.box((x, y, 0.12), (0.5, 0.5, 0.24), "rock"); G.lathe((x, y, 0.24), [(0.16, 0), (0.13, 0.1), (0.07, 0.2), (0.055, 2.5), (0.09, 2.55), (0.09, 2.62), (0.04, 2.7), (0.03, 3.0)], "iron", 8)
    dx, dy = math.cos(a) * 0.55, math.sin(a) * 0.55
    G.tube([(x, y, 2.75), (x + dx * .5, y + dy * .5, 3.12), (x + dx, y + dy, 3.1)], 0.028, "iron", 6)
    lantern((x + dx, y + dy, 2.8), 95); col((x, y, 1), (0.4, 0.4, 2))

def barrel(x, y, z=0.0, s=1.0, rot=(0, 0, 0), solid=True):
    P = [(0.30, 0), (0.35, 0.22), (0.375, 0.45), (0.35, 0.68), (0.30, 0.9), (0.27, 0.9), (0.27, 0.86)]
    G.lathe((x, y, z), [(r * s, h * s) for r, h in P], "plank", 16, sharp=False, rot=rot, tint=rng.uniform(.35, .65)); R = R3(rot)
    for h, r in ((0.1, 0.335), (0.3, 0.372), (0.6, 0.372), (0.8, 0.335)):
        G.lathe((x, y, z), [(r * s, (h - 0.03) * s), ((r + 0.004) * s, (h + 0.03) * s)], "iron", 16, rot=rot)
    for h, sg in ((0.86, 1), (0.04, -1)):
        ring = [np.array((x, y, z)) + R @ np.array([0.3 * s * math.cos(q), 0.3 * s * math.sin(q), h * s]) for q in np.linspace(0, 6.283, 16, endpoint=False)]
        G.poly(ring[::sg], "plank", tint=0.4)
    if solid: col((x, y, 0.5), (0.65 * s, 0.65 * s, 1))

def crate(x, y, z=0.0, s=0.8, rz=0.0, solid=True):
    c = np.array((x, y, z + s / 2)); R = R3((0, 0, rz))
    G.box(c, (s * 0.94,) * 3, "plank", (0, 0, rz), 0.01, tint=0.4)
    for a in (-1, 1):
        for b in (-1, 1):
            e = s / 2 - 0.045
            for off, sz in (((a * e, b * e, 0), (0.1, 0.1, s)), ((a * e, 0, b * e), (0.1, s, 0.1)), ((0, a * e, b * e), (s, 0.1, 0.1))):
                G.box(c + R @ np.array(off), sz, "beam", (0, 0, rz), 0.015)
    if solid: col((x, y, 0.5), (s, s, 1), rz)

def sack(x, y, z=0.0, r=0.32):
    G.ball((x, y, z + r * 0.75), r, "cloth.sack", 12, (1, 0.85, 0.95), 0.08); G.lathe((x, y, z + r * 1.5), [(r * .3, 0), (r * .2, .06), (r * .38, .16), (0, .12)], "cloth.sack", 8)

def candle(x, y, z, h=0.14, e=5):
    G.lathe((x, y, z), [(0.035, 0), (0.03, h), (0, h)], "wax", 7)
    G.lathe((x, y, z + h), [(0.0, 0), (0.016, 0.025), (0.0, 0.075)], "glow", 6)
    if e: light("candle", (x, y, z + h + 0.12), e, (1, 0.62, 0.28), 0.04, 2.5)

def rock(x, y, r):
    G.ball((x, y, r * 0.25), r, "rock", 9, (rng.uniform(.8, 1.3), rng.uniform(.8, 1.2), 0.65), 0.16)

def fence(a, b, gate=None):
    a, b = np.array(a, float), np.array(b, float); L = np.linalg.norm(b - a); d = (b - a) / L; n = int(round(L / 3))
    ang = math.atan2(d[1], d[0]); mid = (a + b) / 2
    G.box((*mid, 0.16), (L, 0.4, 0.44), "rock", (0, 0, ang), 0.04)
    for i in range(n + 1):
        p = a + d * L * i / n
        G.wall((*p, 0.75), (0.55, 0.55, 1.5), "ashlar", bevel=0.03); G.box((*p, 1.55), (0.72, 0.72, 0.14), "rock", bevel=0.04); G.lathe((*p, 1.62), [(0.3, 0), (0.0, 0.32)], "rock", 4)
    k = int(L / 0.19)
    for i in range(k):
        p = a + d * L * (i + 0.5) / k; h = 1.35 + 0.06 * math.sin(i * 1.7)
        G.tube([(*p, 0.35), (*p, h)], 0.014, "iron", 4, cap=False); G.lathe((*p, h), [(0.03, 0), (0.0, 0.13)], "iron", 4)
    for z in (0.5, 1.2): G.box((*mid, z), (L, 0.03, 0.045), "iron", (0, 0, ang), 0.005)
    col((*mid, 1), (L + 0.5, 0.5, 2), ang)

def grave(x, y, k, rz=0.0):
    keep = (G.M, G.T); G.place((x, y, 0), rz); t = rng.uniform(-.09, .09)
    if k % 3 == 0:
        W = Wall("S", -0.09); a = arch(0.62, 1.0, 6, 0.6); W.fill(0, 0, a, "rock", 0.0, .6); W.band(0, 0, [(p * .8, q * .88) for p, q in a], a, "rock", -.18, 0.03, .7)
        Wall("N", 0.09).fill(0, 0, a, "rock", 0, .6)
    elif k % 3 == 1:
        G.box((0, 0, 0.65), (0.17, 0.15, 1.3), "rock", (t, 0, 0), 0.03); G.box((0, 0, 0.92), (0.72, 0.14, 0.17), "rock", (t, 0, 0), 0.03)
    else: G.box((0, 0, 0.42), (0.68, 0.17, 0.9), "rock", (t, t, 0), 0.05)
    G.box((0, -0.05, 0.04), (0.9, 0.45, 0.16), "rock", (0, 0, 0), 0.04)
    G.ball((0, -1.0, -0.12), 0.5, "dirt", 12, (0.9, 1.7, 0.6), 0.05, tint=0.5)
    if k % 2 == 0: candle(0.3, -0.5, 0.05, 0.12, 5); candle(0.18, -0.42, 0.05, 0.08, 0)
    col((0, 0, .6), (0.8, 0.4, 1.2)); G.M, G.T = keep

# ---------- karczma ----------
IX0, IX1, IY0, IY1, IH, IT = -13.0, -3.5, 4.0, 11.5, 3.1, 0.4
DOOR = -6.6
def inn():
    x0, x1, y0, y1, H, T = IX0, IX1, IY0, IY1, IH, IT; S, E = Wall("S", y0), Wall("E", x1); cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    G.obj = "inn_low"
    wall_x(x0, x1, y1 - T / 2, 0, H, T, "stone"); G.wall((x0 + T / 2, cy, H / 2), (T, y1 - y0 - 2 * T, H), "stone", bevel=0)
    # podłoga z desek
    n = 26; w = (y1 - y0 - 2 * T) / n
    for i in range(n):
        x = x0 + T
        while x < x1 - T - 0.01:
            l = min(rng.uniform(1.8, 3.4), x1 - T - x); G.box((x + l / 2, y0 + T + w * (i + .5), 0.05 + rng.uniform(-.006, .006)), (l - .012, w - .012, 0.1), "floor", bevel=0.012); x += l
    G.box((DOOR, y0 + 0.05, 0.04), (1.7, 0.9, 0.12), "rock", tint=.7); G.box((DOOR, y0 - 0.7, 0.0), (2.1, 0.7, 0.1), "rock", tint=.6)
    # wnętrze ścian: lamperia i belki
    for i in range(int((x1 - x0 - 2 * T) / 0.3)):
        x = x0 + T + 0.15 + i * 0.3
        if not -9.9 < x < -7.1: G.box((x, y1 - T - 0.03, 0.6), (0.28, 0.06, 1.1), "plank", bevel=0.012)
    G.box((cx, y1 - T - 0.05, 1.19), (x1 - x0 - 2 * T, 0.12, 0.09), "beam")
    for i in range(int((y1 - y0 - 2 * T) / 0.3)): G.box((x0 + T + 0.03, y0 + T + 0.15 + i * 0.3, 0.6), (0.06, 0.28, 1.1), "plank", bevel=0.012)
    G.box((x0 + T + 0.05, cy, 1.19), (0.12, y1 - y0 - 2 * T, 0.09), "beam")
    for x in np.linspace(x0 + T + 0.12, x1 - T - 0.12, 5): G.box((x, y1 - T - 0.1, H / 2), (0.24, 0.22, H), "beam")
    for y in (y0 + T + 0.12, cy, y1 - T - .12): G.box((x0 + T + 0.1, y, H / 2), (0.22, 0.24, H), "beam")
    fireplace(-8.5, y1 - T); bar(x0 + T, y0 + T); tables(); stairs(x1 - T, y1 - T)
    for lx, ly in ((-10.6, 6.4), (-7.2, 6.4), (-5.0, 9.2)): light("candle", (lx, ly, 2.75), 115, (1, .58, .28), .5, 4)    # żyrandole
    nw = Wall("S", y1 - T)      # widok od środka na ścianę północną
    nw.window(-11.4, 1.5, 0.7, 1.05, "beam", "nightglass", 0)
    G.obj = "inn_near"
    wall_x(x0, x1, y0 + T / 2, 0, H, T, "stone", [(DOOR, 1.4, 2.35)]); G.wall((x1 - T / 2, cy, H / 2), (T, y1 - y0 - 2 * T, H), "stone", bevel=0)
    for z in (0.18,): S.box((x0 + DOOR - .7) / 2, z, DOOR - .7 - x0, .36, .14, "rock", .05); S.box((x1 + DOOR + .7) / 2, z, x1 - DOOR - .7, .36, .14, "rock", .05); E.box(cy, z, y1 - y0, .36, .14, "rock", .05)
    for x, y in ((x0, y0), (x1, y0), (x1, y1)): quoins(x + (.12 if x == x0 else -.12), y + (.12 if y == y0 else -.12), 0, H)
    S.door(DOOR, 0, 1.4, 2.35, leaf=False)
    for u in (-11.6, -9.4, -4.75): S.window(u, 1.0, 0.8, 1.25)
    for u in (5.6, 7.75, 9.9): E.window(u, 1.0, 0.8, 1.25)
    # otwarte skrzydło
    for k in range(5): G.box((DOOR + 0.68, y0 + T + 0.12 + k * 0.255, 1.12), (0.07, 0.245, 2.1), "plank", bevel=0.012)
    for z in (0.4, 1.0, 1.75): G.box((DOOR + 0.63, y0 + T + 0.62, z), (0.03, 1.2, 0.09), "iron", bevel=.01)
    lantern((DOOR - 1.35, y0 - 0.42, 2.2), 75, (0, -0.42)); lantern((DOOR + 1.35, y0 - 0.42, 2.2), 75, (0, -0.42))
    G.obj = "inn_top"
    # strop, piętro wysunięte przed parter
    j = 0.42; X0, X1, Y0, Y1, Z0, Z1 = x0 - .1, x1 + j, y0 - j, y1 + .1, H, H + 2.9
    G.box((cx + .16, cy - .16, H + .06), (X1 - X0, Y1 - Y0, 0.14), "plank", bevel=0)
    for x in np.arange(X0 + .3, X1, .62): G.box((x, Y0 + .35, H - .1), (.2, 1.1, .24), "beam")
    for y in np.arange(Y0 + .5, Y1, .62): G.box((X1 - .35, y, H - .1), (1.1, .2, .24), "beam")
    wall_x(X0, X1, Y0 + .15, Z0, Z1, .3, "plaster"); wall_x(X0, X1, Y1 - .15, Z0, Z1, .3, "plaster")
    G.wall((X1 - .15, (Y0 + Y1) / 2, (Z0 + Z1) / 2), (.3, Y1 - Y0 - .6, Z1 - Z0), "plaster", bevel=0); G.wall((X0 + .15, (Y0 + Y1) / 2, (Z0 + Z1) / 2), (.3, Y1 - Y0 - .6, Z1 - Z0), "plaster", bevel=0)
    TS, TE = Wall("S", Y0), Wall("E", X1)
    timber(TS, X0, X1, Z0, Z1, 8, (1, 3, 4, 6)); timber(TE, Y0, Y1, Z0, Z1, 6, (1, 4))
    st = (X1 - X0 - .22) / 8
    for i in (1, 3, 4, 6): TS.window(X0 + .11 + st * (i + .5), Z0 + .86, .66, 1.25, "beam", "glass" if i != 3 else "nightglass", .5 if i != 3 else 0)
    st = (Y1 - Y0 - .22) / 6
    for i in (1, 4): TE.window(Y0 + .11 + st * (i + .5), Z0 + .86, .66, 1.25, "beam", "glass", .5)
    roof(X0, Y0, X1, Y1, Z1, 5.0, "x")
    ge = Wall("E", X1); m = (Y0 + Y1) / 2
    ge.window(m, Z1 + 1.1, .7, 1.4, "beam"); 
    for a, b in (((-2.9, .95), (2.9, .95)), ((-1.7, 2.75), (1.7, 2.75))): ge.beam((m + a[0], Z1 + a[1]), (m + b[0], Z1 + b[1]), .2, "beam", .12, .03)
    for q in (-1, 1): ge.beam((m + q * 2.4, Z1 + 1.05), (m + q * 1.0, Z1 + 2.7), .16, "beam", .12, .03); ge.beam((m + q * 1.1, Z1), (m + q * 1.1, Z1 + 2.7), .2, "beam", .12, .03)
    for x in (-10.4, -6.2):     # lukarny
        w, b = 1.7, Y0 + .55
        G.wall((x, b + .9, Z1 + 1.15), (w, 1.8, 1.7), "plaster", bevel=0); DW = Wall("S", b)
        for q in (-1, 1): DW.box(x + q * (w / 2 - .08), Z1 + 1.15, .17, 1.7, .12, "beam", .02)
        DW.box(x, Z1 + 1.94, w, .17, .12, "beam", .02); DW.window(x, Z1 + .75, .68, 1.05, "beam", "glass", .35)
        roof(x - w / 2, b, x + w / 2, b + 3.0, Z1 + 2.0, 1.25, "y", .22, row=.24, ends=(1, 0))
    chimney(-8.5, y1 - .2, H, Z1 + 6.3); 
    # szyld
    G.beam((DOOR + 2.0, Y0 + .1, Z0 + .55), (DOOR + 2.0, Y0 - 1.15, Z0 + .55), .1, "beam"); 
    for y in (-.35, -.95): G.tube([(DOOR + 2.0, Y0 + y, Z0 + .5), (DOOR + 2.0, Y0 + y, Z0 + .28)], .012, "iron", 5)
    G.box((DOOR + 2.0, Y0 - .65, Z0 - .02), (.07, .9, .6), "plank", tint=.6); 
    for sx in (-1, 1): G.ball((DOOR + 2.0 + sx * .05, Y0 - .65, Z0 - .02), .17, "gold", 10, (.25, 1, 1.1))
    G.obj = "town"
    # kolizje: ściany
    for a, b in ((x0, DOOR - .7), (DOOR + .7, x1)): col(((a + b) / 2, y0 + T / 2, 1.5), (b - a, T + .1, 3))
    col((cx, y1 - T / 2, 1.5), (x1 - x0, T, 3)); col((x0 + T / 2, cy, 1.5), (T, y1 - y0, 3)); col((x1 - T / 2, cy, 1.5), (T + .1, y1 - y0, 3)); col((DOOR + .7, y0 + T + .6, 1.5), (.1, 1.2, 3))

def chimney(x, y, z0, z1):
    G.wall((x, y, (z0 + z1) / 2), (1.15, .85, z1 - z0), "stone", bevel=.02); G.box((x, y, z1 + .06), (1.4, 1.1, .16), "rock", bevel=.04)
    for d in (-.27, .27): G.lathe((x + d, y, z1 + .12), [(.17, 0), (.14, .42), (.17, .46), (.1, .47)], "rock", 9, tint=.3)

def fireplace(x, y):
    """Duży kominek przy ścianie północnej."""
    for q in (-1, 1): G.wall((x + q * 1.05, y - .35, .75), (.5, .8, 1.5), "ashlar", bevel=.03, tint=.6)
    G.box((x, y - .42, 1.62), (2.9, 1.0, .26), "beam", bevel=.04, tint=.6); G.box((x, y - .45, .08), (2.9, 1.3, .16), "rock", bevel=.04)
    for k in range(5): w = 2.4 - k * .28; G.wall((x, y - .32 + k * .03, 1.92 + k * .27), (w, .66 - k * .06, .27), "ashlar", bevel=.015, tint=.55)
    G.box((x, y - .03, .75), (1.7, .06, 1.4), "soot", bevel=0)
    for a, z, l in ((.35, .28, 1.0), (-.4, .3, .95), (.1, .42, .9)): G.tube([(x - l / 2 * math.cos(a), y - .4 - l / 2 * math.sin(a), z), (x + l / 2 * math.cos(a), y - .4 + l / 2 * math.sin(a), z + .03)], .085, "bark", 7)
    G.ball((x, y - .42, .2), .42, "embers", 12, (1.2, .7, .28), .1); light("fire", (x, y - .75, .75), 260, (1, .45, .14), .28, 8)
    G.lathe((x, y - .1, 2.35), [(.001, 0), (.36, .02), (.38, .05), (.3, .09), (.0, .13)], "iron", 16, rot=(math.pi / 2, 0, 0))   # tarcza
    for q in (-1, 1): G.beam((x - q * .55, y - .62, 1.95), (x + q * .55, y - .5, 2.9), .07, "iron", .02)
    for q in (-1.15, 1.15): candle(x + q, y - .6, 1.75, .16, 6)
    G.box((x + 1.75, y - .5, .3), (.5, .55, .5), "plank"); 
    for k in range(6): G.tube([(x + 1.45, y - .7 + (k % 3) * .19, .62 + (k // 3) * .16), (x + 2.05, y - .7 + (k % 3) * .19, .62 + (k // 3) * .16)], .08, "bark", 6)
    col((x, y - .45, .8), (2.9, 1.1, 1.6)); col((x + 1.75, y - .5, .8), (.6, .6, 1.6))

def mug(x, y, z):
    G.lathe((x, y, z), [(.055, 0), (.05, .13), (.04, .13), (.04, .1), (0, .1)], "plank", 8); G.tube([(x + .05, y, z + .1), (x + .1, y, z + .08), (x + .1, y, z + .04), (x + .05, y, z + .025)], .01, "iron", 4)

def bottle(x, y, z, t="bottle"):
    k = rng.uniform(.85, 1.2); G.lathe((x, y, z), [(.045, 0), (.05, .02 * k), (.05, .16 * k), (.018, .22 * k), (.018, .3 * k), (0, .3 * k)], t, 8, sharp=False)

def bar(x, y):
    """Szynkwas wzdłuż ściany zachodniej."""
    X = x + 1.75; y0, y1 = y + .2, y + 4.3; m = (y0 + y1) / 2
    G.box((X, m, 1.08), (.75, y1 - y0 + .2, .1), "beam", tint=.75); G.box((X, m, .56), (.5, y1 - y0, .95), "plank", tint=.45)
    for k in range(7): G.box((X + .28, y0 + (y1 - y0) * k / 6, .56), (.08, .13, .95), "beam")
    G.box((X + .28, m, .16), (.1, y1 - y0, .14), "beam"); col((X, m, .6), (.8, y1 - y0 + .2, 1.2))
    for k in range(4): mug(X + rng.uniform(-.2, .25), y0 + .5 + k * .95, 1.13)
    candle(X - .1, y0 + .9, 1.13, .18, 10); candle(X - .05, y1 - .4, 1.13, .14, 10); bottle(X, y1 - 1.0, 1.13); bottle(X - .12, y1 - 1.13, 1.13)
    for z in (1.45, 1.95, 2.45):
        G.box((x + .22, m, z), (.36, y1 - y0, .06), "beam"); yy = y0 + .15
        while yy < y1 - .1: (bottle if rng.random() < .75 else mug)(x + rng.uniform(.18, .3), yy, z + .03); yy += rng.uniform(.13, .24)
    for k in range(4): barrel(x + .05, y0 + .5 + k * 1.02, .55, .85, (0, math.pi / 2, 0), False)
    for k in range(5): G.box((x + .4, y0 + k * 1.02, .2), (.7, .12, .4), "beam")
    for k in range(3): stool(X + .85, y0 + .7 + k * 1.3)

def stool(x, y):
    G.lathe((x, y, .5), [(.0, -.01), (.2, 0), (.21, .05), (.0, .06)], "plank", 10)
    for q in (.5, 2.6, 4.7): G.beam((x + .1 * math.cos(q), y + .1 * math.sin(q), .5), (x + .2 * math.cos(q), y + .2 * math.sin(q), .1), .05, "beam")
    col((x, y, .4), (.4, .4, .8))

def table(x, y, rz, benches=True):
    keep = (G.M, G.T); G.place((x, y, .1), rz)
    for k in range(4): G.box((0, -.36 + k * .24, .8), (2.1, .225, .07), "floor", tint=rng.uniform(.5, .85))
    for q in (-.75, .75):
        G.box((q, 0, .72), (.12, .9, .1), "beam")
        for t in (-1, 1): G.beam((q, t * .12, .7), (q, t * .36, 0), .11, "beam")
    G.box((0, 0, .3), (1.5, .08, .1), "beam")
    for t in (-1, 1):
        G.box((0, t * .82, .46), (1.9, .3, .07), "plank")
        for q in (-.7, .7): G.box((q, t * .82, .22), (.09, .26, .44), "beam")
    candle(.1, .02, .83, .15, 14); mug(-.5, .22, .83); mug(.6, -.2, .83); mug(-.7, -.25, .83)
    G.lathe((.45, .2, .83), [(.0, .005), (.13, .01), (.15, .03)], "iron", 12); G.ball((.45, .2, .87), .075, "bread", 8, (1.3, .9, .7)); G.lathe((-.2, -.18, .83), [(.06, 0), (.1, .06), (.09, .06), (0, .03)], "plank", 10)
    col((0, 0, .5), (2.1, 1.9, 1)); G.M, G.T = keep

def tables():
    table(-9.0, 7.0, .08); table(-5.1, 6.9, math.pi / 2 + .05)
    G.grid(lambda u, v: (-8.6 + (u - .5) * 3.2, 9.35 + (v - .5) * 1.7, .115 + .008 * math.sin(u * 9) * math.sin(v * 7)), 14, 8, "cloth.red", lambda u, v: (u * 3.2, v * 1.7), .5)
    for v in (-.72, .72): G.box((-8.6, 9.35 + v, .122), (3.1, .09, .015), "cloth.gold", bevel=0)
    for x, y in ((-4.35, 4.8), (-4.4, 5.55)): barrel(x, y, .1)
    crate(-5.1, 4.8, .1, .62, .2); sack(-5.15, 4.8, .72, .2)

def stairs(x, y):
    """Schody przy ścianie północnej w stronę wschodnią."""
    for k in range(11):
        z = .1 + (k + 1) * .27; X = x - 3.0 + k * .27
        G.box((X, y - .55, z), (.32, 1.05, .06), "floor", tint=.6); G.box((X + .13, y - .55, z - .14), (.04, 1.0, .24), "plank", tint=.3)
    G.beam((x - 3.1, y - 1.08, .2), (x - .1, y - 1.08, 3.1), .08, "beam", .3)
    for k in range(4): G.box((x - 2.9 + k * .8, y - 1.1, .85 + k * .8), (.07, .07, .95), "beam")
    G.beam((x - 2.95, y - 1.1, 1.3), (x - .3, y - 1.1, 3.92 + .0), .09, "beam"); col((x - 1.4, y - .55, 1), (3.0, 1.15, 2)); barrel(x - .45, y - 1.7, .1, .9)

# ---------- kościół ----------
def church():
    x0, x1, y0, y1, H = 2.5, 10.5, 8.0, 21.0, 7.0; cx = (x0 + x1) / 2; S, E = Wall("S", y0), Wall("E", x1)
    G.wall((cx, (y0 + y1) / 2, H / 2), (x1 - x0, y1 - y0, H), "ashlar", bevel=0, sub=.8)
    for W, a, b in ((S, x0, x1), (E, y0, y1)):
        W.box((a + b) / 2, .3, b - a + .3, .6, .3, "rock", .1, tint=.6); W.box((a + b) / 2, H - .1, b - a + .3, .28, .34, "rock", .1, tint=.65); W.box((a + b) / 2, H * .5, b - a, .14, .2, "rock", .05, tint=.65)
    roof(x0, y0 + .4, x1, y1, H, 6.2, "y", .3, "slate.blue", gable=None)
    # fronton
    for k in range(10):
        f = k / 10; w = (x1 - x0) * (1 - f) + .2; G.wall((cx, y0 + .3, H + 6.6 * (f + .05)), (w, .6, .66), "ashlar", bevel=0)
    for q in (-1, 1):
        for k in range(9): f = (k + .5) / 9; G.box((cx + q * ((x1 - x0) / 2 * (1 - f) + .1), y0 + .25, H + 6.6 * f + .15), (.62, .85, .28), "rock", bevel=.04, tint=.7)
    G.box((cx, y0 + .3, H + 7.35), (.18, .16, 1.5), "rock"); G.box((cx, y0 + .3, H + 7.6), (.8, .15, .18), "rock")
    # portal
    for k in range(3): G.box((cx, y0 - .5 - k * .4, .36 - k * .14), (4.4 + k * .7, 1.0 + k * .1, .16), "rock", bevel=.03, tint=.65)
    for k, o in ((0, .0), (1, .25), (2, .5)): 
        a = arch(2.3 + k * .5, 3.6 + k * .34, 8, .7); b = [(p * (2.3 + (k + 1) * .5) / (2.3 + k * .5), q * (3.6 + (k + 1) * .34) / (3.6 + k * .34)) for p, q in a]; S.band(cx, .4, a, b, "ashlar" if k % 2 else "rock", 0, .25 + o, .55 + .1 * k)
    S.door(cx, .4, 2.3, 3.6); col((cx, y0 - .4, 1), (4.0, .5, 2))
    # rozeta
    R = 1.35; zc = H + 1.3; ring = lambda r: [(r * math.sin(t), r * math.cos(t)) for t in np.linspace(0, 2 * math.pi, 33)]
    S.fill(cx, zc, ring(R)[:-1], "glass.red", .03); S.band(cx, zc, ring(R), ring(R + .3), "rock", 0, .22, .75); S.band(cx, zc, ring(.3), ring(.42), "rock", 0, .12, .75)
    for k in range(12):
        t = k * math.pi / 6; S.beam((cx + .4 * math.sin(t), zc + .4 * math.cos(t)), (cx + R * math.sin(t), zc + R * math.cos(t)), .08, "rock", .1, .08, tint=.7)
        t += math.pi / 12; S.band(cx + 1.02 * math.sin(t), zc + 1.02 * math.cos(t), [(p * .2, q * .2) for p, q in ring(1)[::4]], [(p * .27, q * .27) for p, q in ring(1)[::4]], "rock", 0, .11, .7)
    light("window", S.p(cx, zc, .8), 60, (1, .3, .16), .5, 6)
    for q in (-2.9, 2.9): S.window(cx + q, 1.7, .8, 3.0, "rock", "glass.red", .6)
    for u in np.arange(y0 + 2.2, y1, 2.9): E.window(u, 1.8, 1.0, 3.6, "rock", "glass", .7)
    # przypory z pinaklami
    def buttress(x, y, dx, dy):
        for k, (h, d) in enumerate(((3.2, 1.0), (5.2, .7), (H + .2, .4))): G.wall((x + dx * d / 2, y + dy * d / 2, h / 2), (d if dx else .75 - k * .05, d if dy else .75 - k * .05, h), "ashlar", bevel=.02); G.box((x + dx * d / 2, y + dy * d / 2, h + .05), (d + .14 if dx else .85, d + .14 if dy else .85, .14), "rock", (0, 0, 0), .04, tint=.7)
        px, py = x + dx * .3, y + dy * .3; G.box((px, py, H + .8), (.5, .5, 1.3), "ashlar"); G.lathe((px, py, H + 1.45), [(.42, 0), (.36, .1), (.0, 1.7)], "rock", 4); G.ball((px, py, H + 3.1), .1, "rock", 6)
        col((x + dx * .4, y + dy * .4, 1), (.9, .9, 2))
    for u in np.arange(y0 + .7, y1 + .5, 2.9): buttress(x1, u, 1, 0)
    for x in (x0 + .4, x1 - .4): buttress(x, y0, 0, -1)
    col((cx, (y0 + y1) / 2, 2), (x1 - x0, y1 - y0, 4))
    # wieża
    tx, ty, w, h = x0 - .3, y0 + 4.2, 4.2, 14.0; G.wall((tx, ty, h / 2), (w, w, h), "ashlar", bevel=.02, sub=.8)
    TS, TE = Wall("S", ty - w / 2), Wall("E", tx + w / 2)
    for z in (4.6, 9.0, h): G.box((tx, ty, z), (w + .5, w + .5, .3), "rock", bevel=.06, tint=.65)
    for W, u in ((TS, tx), (TE, ty)):
        for q in (-.85, .85): W.window(u + q, 9.8, 1.0, 3.2, "rock", "glass", .8)
        W.window(u, 6.0, .7, 2.0, "rock", "glass", .4)
    TS.window(tx, 1.6, .8, 2.2, "rock", "glass", .6)
    for a in (-1, 1):
        for b in (-1, 1): G.box((tx + a * w / 2, ty + b * w / 2, h + .8), (.6, .6, 1.5), "ashlar"); G.lathe((tx + a * w / 2, ty + b * w / 2, h + 1.55), [(.5, 0), (.0, 2.1)], "rock", 4)
    for k in range(16):
        f0, f1 = k / 16, (k + 1) / 16; r = lambda f: 2.75 * (1 - f) ** 1.12; G.lathe((tx, ty, h + .15), [(r(f0) + .06, 9 * f0), (r(f1) + .0, 9 * f1)], "slate.blue", 8, tint=rng.uniform(.35, .65))
    G.tube([(tx, ty, h + 8.9), (tx, ty, h + 10.6)], .05, "iron", 6); G.beam((tx - .45, ty, h + 10.1), (tx + .45, ty, h + 10.1), .08, "iron")
    col((tx, ty, 2), (w, w, 4))

# ---------- domy ----------
def house(x0, y0, x1, y1, axis, h1=2.7, h2=2.5, rise=4.2, door=None, dark=()):
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2; S, E = Wall("S", y0), Wall("E", x1); j = .3
    G.wall((cx, cy, h1 / 2), (x1 - x0, y1 - y0, h1), "stone", bevel=0)
    for x, y in ((x0, y0), (x1, y0), (x1, y1)): quoins(x + (.1 if x == x0 else -.1), y + (.1 if y == y0 else -.1), 0, h1)
    X0, X1, Y0, Y1, Z0, Z1 = x0, x1 + j, y0 - j, y1, h1, h1 + h2
    G.wall(((X0 + X1) / 2, (Y0 + Y1) / 2, (Z0 + Z1) / 2), (X1 - X0, Y1 - Y0, h2), "plaster", bevel=0)
    for x in np.arange(X0 + .3, X1, .7): G.box((x, Y0 + .3, h1 - .1), (.18, .9, .22), "beam")
    for y in np.arange(Y0 + .4, Y1, .7): G.box((X1 - .3, y, h1 - .1), (.9, .18, .22), "beam")
    k = 0
    for W, a, b in ((Wall("S", Y0), X0, X1), (Wall("E", X1), Y0, Y1)):
        n = max(3, round((b - a) / 1.25)); wi = tuple(i for i in range(n) if i % 3 == 1); timber(W, a, b, Z0, Z1, n, wi); st = (b - a - .22) / n
        for i in wi: lit = k not in dark; W.window(a + .11 + st * (i + .5), Z0 + .82, .62, 1.1, "beam", "glass" if lit else "nightglass", .5 if lit else 0); k += 1
    for W, a, b, nm in ((S, x0, x1, "S"), (E, y0, y1, "E")):
        n = max(2, round((b - a) / 2.2))
        for i in range(n):
            u = a + (b - a) * (i + .5) / n
            if door == nm and i == n // 2:
                W.door(u, 0, 1.15, 2.1); p = W.p(u + 1.05, 2.05, .4); lantern(p, 60, (W.n[0] * .4, W.n[1] * .4)); W.box(u, .05, 1.8, .16, .7, "rock", .3)
            else: lit = k not in dark; W.window(u, .95, .72, 1.05, "rock", "glass" if lit else "nightglass", .7 if lit else 0); k += 1
    roof(X0, Y0, X1, Y1, Z1, rise, axis)
    W, a, b = (Wall("E", X1), Y0, Y1) if axis == "x" else (Wall("S", Y0), X0, X1); m = (a + b) / 2; hw = (b - a) / 2
    W.window(m, Z1 + rise * .25, .6, 1.1, "beam", "nightglass", 0); W.beam((m - hw * .8, Z1 + rise * .19), (m + hw * .8, Z1 + rise * .19), .18, "beam", .12, .03); W.beam((m, Z1 + rise * .6), (m, Z1 + rise * .96), .18, "beam", .12, .03); W.beam((m - hw * .42, Z1 + rise * .58), (m + hw * .42, Z1 + rise * .58), .18, "beam", .12, .03)
    if axis == "x": chimney(X0 + 1.3, cy + 1.0, Z1, Z1 + rise + .8)
    else: chimney(cx - 1.0, Y1 - 1.6, Z1, Z1 + rise + .8)
    col((cx, cy, 2), (x1 - x0, y1 - y0, 4))

# ---------- rynek ----------
def monument():
    for k, (r, h) in enumerate(((3.0, .22), (2.5, .22), (2.0, .22))): G.lathe((0, -3.5, k * .22), [(r, 0), (r, h - .04), (r - .04, h), (0, h)], "ashlar", 8, tint=.55 + .05 * k)
    G.wall((0, -3.5, 1.1), (1.5, 1.5, 1.0), "ashlar", bevel=.05, tint=.6); G.box((0, -3.5, .78), (1.85, 1.85, .28), "rock", bevel=.07, tint=.65); G.box((0, -3.5, 1.64), (1.8, 1.8, .2), "rock", bevel=.06, tint=.7); G.box((0, -3.5, 1.8), (1.4, 1.4, .14), "rock", bevel=.04, tint=.7)
    G.box((0, -4.27, 1.22), (.9, .05, .5), "iron", bevel=.02); G.box((.77, -3.5, 1.22), (.05, .9, .5), "iron", bevel=.02)
    st = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../assets/3d/models/statue.npz")); sv = st["V"] * 1.45; sv = sv @ R3((0, 0, .62)).T + (0, -3.5, 1.87 + .18); sn = st["N"] @ R3((0, 0, .62)).T
    G.add("rock", sv, sn, np.stack([sv[:, 0] + sv[:, 1], sv[:, 2]], 1), st["F"].tolist(), .8)
    for i in range(14):
        a = rng.uniform(-2.6, .9); r = rng.uniform(1.15, 1.9); candle(r * math.cos(a), -3.5 + r * math.sin(a), .66, rng.uniform(.08, .26), 6 if i % 3 == 0 else 0)
    col((0, -3.5, 1), (3.9, 3.9, 2)); col((0, -3.5, 1), (3.9, 3.9, 2), math.pi / 4)

def brazier(x, y):
    for q in range(3): a = q * 2.094; G.tube([(x + .42 * math.cos(a), y + .42 * math.sin(a), 0), (x + .2 * math.cos(a), y + .2 * math.sin(a), .5), (x + .36 * math.cos(a), y + .36 * math.sin(a), .95)], .03, "iron", 6)
    G.lathe((x, y, .7), [(.05, 0), (.28, .08), (.4, .28), (.43, .3), (.36, .3), (.0, .16)], "iron", 14); G.ball((x, y, .92), .32, "embers", 10, (1, 1, .4), .15)
    light("fire", (x, y, 1.75), 130, (1, .47, .15), .22, 7); col((x, y, .6), (.8, .8, 1.2))

def stall(x, y, rz, cl="cloth.red"):
    keep = (G.M, G.T); G.place((x, y, 0), rz)
    for a in (-1.5, 1.5):
        for b, h in ((-.9, 2.25), (.9, 2.75)): G.box((a, b, h / 2), (.12, .12, h), "beam")
    G.box((0, -.55, .9), (3.1, .95, .08), "plank"); 
    for k in range(11): G.box((-1.45 + k * .29, -1.0, .45), (.27, .05, .85), "plank", bevel=.01)
    n = 10
    for i in range(n):      # pasiasty daszek
        a0, a1 = -1.75 + 3.5 * i / n, -1.75 + 3.5 * (i + 1) / n; m = cl if i % 2 else "cloth.bone"
        f = lambda u, v, a0=a0, a1=a1: (a0 + (a1 - a0) * u, 1.15 - 2.7 * v, 2.85 - .62 * v - .13 * math.sin(math.pi * v) + (0 if v < .999 else 0))
        g = lambda u, v, f=f: np.array(f(u, v)) - (0, .004, .02); uv = lambda u, v, a0=a0: (a0 + u * .35, v * 2.8); G.grid(lambda u, v, f=f: f(u, 1 - v), 1, 7, m, uv, .5); G.grid(g, 1, 7, m, uv, .35)
        P = [(a0, -1.55, 2.23), (a1, -1.55, 2.23), ((a0 + a1) / 2 + .1, -1.56, 1.93), ((a0 + a1) / 2 - .1, -1.56, 1.93)]; G.poly([P[0], P[3], P[2], P[1]], m, tint=.5); G.poly(P, m, tint=.3)
    for k in range(4):
        cx = -1.1 + k * .74; G.box((cx, -.55, 1.0), (.62, .7, .14), "plank", tint=.6)
        for t in range(14): G.ball((cx + rng.uniform(-.24, .24), -.55 + rng.uniform(-.28, .28), 1.1 + rng.uniform(0, .05)), .07, ("fruit.red", "bread", "fruit.green", "fruit.gold")[k], 6)
    lantern((0, -.9, 1.95), 45); col((0, -.2, 1), (3.3, 1.9, 2)); G.M, G.T = keep

def cart(x, y, rz):
    keep = (G.M, G.T); G.place((x, y, 0), rz)
    for k in range(6): G.box((0, -.6 + k * .24, .85), (2.3, .23, .06), "plank")
    for t in (-.74, .74):
        for z in (1.0, 1.22): G.box((0, t, z), (2.3, .05, .18), "plank")
        for q in (-1, 0, 1): G.box((q, t * 1.03, 1.08), (.08, .07, .55), "beam")
        for r, w, m in ((.56, .1, "beam"), (.6, .11, "iron")): G.lathe((0, t * 1.22, .6), [(r - .07, -w / 2), (r, -w / 2), (r, w / 2), (r - .07, w / 2), (r - .07, -w / 2)] if m == "beam" else [(r - .035, -w / 2), (r - .02, 0), (r - .035, w / 2)], m, 20, rot=(math.pi / 2, 0, 0))
        G.tube([(0, t * 1.13, .6), (0, t * 1.36, .6)], .09, "beam", 8)
        for k in range(8): a = k * math.pi / 4; G.beam((.05 * math.cos(a), t * 1.22, .6 + .05 * math.sin(a)), (.52 * math.cos(a), t * 1.22, .6 + .52 * math.sin(a)), .05, "beam")
        G.beam((1.0, t * .7, .8), (2.9, t * .55, .45), .09, "beam")
    G.tube([(0, -.95, .6), (0, .95, .6)], .05, "iron", 6); G.ball((-.1, 0, .95), .75, "hay", 16, (1.4, .9, .5), .1); barrel(-.75, .3, .88, .8, solid=False)
    col((0, 0, .8), (2.5, 1.9, 1.6)); G.M, G.T = keep

def bench(x, y, rz):
    keep = (G.M, G.T); G.place((x, y, 0), rz); G.box((0, 0, .46), (1.8, .42, .09), "plank")
    for q in (-.65, .65): G.box((q, 0, .21), (.16, .38, .42), "rock")
    col((0, 0, .4), (1.8, .45, .8)); G.M, G.T = keep

EAST, WEST, SOUTH = 33.0, -31.0, -48.0
# mroczne strefy: prostokąty (x0, x1, y0, y1) i koła (x, y, promień)
DARK_BOXES = [(10.5, 33.5, -21.5, -5.0), (11.5, 40.0, -52.0, -21.0)]
DARK_SPOTS = [(-1.0, -43.5, 7.5), (-24.0, -45.0, 7.0)]
def gloom(x, y):
    """0 w jasnym dniu, 1 w środku mrocznej strefy; brzeg przechodzi łagodnie na kilku metrach."""
    x, y = np.asarray(x, float), np.asarray(y, float); d = np.full(np.broadcast(x, y).shape, 99.0); wave = .9 * np.sin(x * .55 + 1) + .8 * np.sin(y * .47 + x * .21)
    for a, b, c, e in DARK_BOXES: d = np.minimum(d, np.maximum(np.maximum(a - x, x - b), np.maximum(c - y, y - e)))
    for a, b, r in DARK_SPOTS: d = np.minimum(d, np.hypot(x - a, y - b) - r)
    t = np.clip((2.4 - d - wave) / 5.0, 0, 1); return t * t * (3 - 2 * t)
CLEAR = []       # polany bez drzew: (x, y, promień)
PLANTS = []      # rozsiewa je gra: [model, x, y, obrót, wielkość]

def gate(x, y, w, s, a, h=2.4):
    """Uchylone skrzydło żelaznej bramy; s: w którą stronę biegnie od zawiasu."""
    keep = (G.M, G.T); G.place((x, y, 0), a); n = max(3, round(w / .18))
    for k in range(n): q = s * w * (k + .5) / n; t = h * (.86 + .14 * math.sin(math.pi / 2 * (k + .5) / n)); G.tube([(q, 0, .1), (q, 0, t)], .018, "iron", 5); G.lathe((q, 0, t), [(.035, 0), (0, .16)], "iron", 4)
    for z in (.3, h * .5, h * .83): G.box((s * w / 2, 0, z), (w, .04, .07), "iron", bevel=.01)
    col((s * w / 2, 0, 1), (w, .2, 2)); G.M, G.T = keep

def crypt(x, y):
    """Grobowiec z portykiem; zza uchylonych drzwi sączy się zielone światło."""
    G.box((x, y, .12), (6.6, 6.0, .3), "rock", bevel=.05); G.wall((x, y + .5, 1.9), (5.2, 4.4, 3.4), "ashlar", bevel=.04)
    for z, w in ((.42, .28), (3.55, .34)): G.box((x, y + .5, z), (5.2 + w, 4.4 + w, .26), "rock", bevel=.05)
    for sx in (-2.35, -1.15, 1.15, 2.35):
        G.lathe((x + sx, y - 2.35, .26), [(.34, 0), (.34, .16), (.25, .24), (.22, 2.85), (.33, 3.02), (.33, 3.2)], "ashlar", 12)
    G.box((x, y - 2.2, 3.62), (5.5, 1.1, .34), "rock", bevel=.04); roof(x - 2.75, y - 2.75, x + 2.75, y + 2.7, 3.8, 1.5, "y", .25, "slate.blue", "ashlar", .34)
    G.box((x, y - 1.72, 1.45), (1.7, .1, 2.6), "soot"); G.box((x, y - 1.8, 1.4), (.9, .06, 2.4), "glow.green"); gate(x - .8, y - 1.86, .78, 1, math.radians(-38), 2.5); gate(x + .8, y - 1.86, .78, -1, math.radians(24), 2.5)
    for k in range(3): G.box((x, y - 3.1 - k * .34, .2 - k * .07), (3.2 + k * .3, .4, .14), "rock", bevel=.03)
    light("lamp", (x, y - 2.5, 1.3), 90, (.25, 1, .45), .3, 7); col((x, y + .2, 1), (5.6, 5.0, 2))
    for sx in (-2.35, 2.35): col((x + sx, y - 2.35, 1), (.7, .7, 2))
    for sx in (-3.0, 3.0): brazier(x + sx, y - 3.9)

def cemetery():
    fence((9.0, -4.0), (9.0, -7.3)); fence((9.0, -10.1), (9.0, -22.0)); fence((9.0, -4.0), (EAST, -4.0)); fence((9.0, -22.0), (EAST, -22.0)); fence((EAST, -4.0), (EAST, -22.0)); k = 0
    gate(9.0, -7.55, 1.1, 1, math.radians(18)); gate(9.0, -9.85, 1.1, 1, math.radians(-22))
    for gx in (11.6, 14.1, 16.6, 19.1, 21.6, 24.1):
        for gy in (-6.0, -11.9, -14.9, -17.9):
            if (gx, gy) not in ((19.1, -6.0), (24.1, -6.0), (21.6, -14.9)): grave(gx + rng.uniform(-.25, .25), gy + rng.uniform(-.2, .2), k, rng.uniform(-.12, .12)); k += 1
    crypt(28.6, -8.4); lamp_post(20.6, -9.6, 1.0); lamp_post(13.0, -19.9, 1.6); sarcophagus(21.6, -14.9, .15)

def sarcophagus(x, y, rz):
    keep = (G.M, G.T); G.place((x, y, 0), rz); G.box((0, 0, .5), (1.1, 2.3, .8), "ashlar", bevel=.04); G.box((0, 0, .1), (1.4, 2.6, .2), "rock", bevel=.04); G.box((.3, .1, 1.0), (1.25, 2.4, .2), "rock", (.02, .1, .16), .05); G.box((0, 0, .91), (.9, 2.1, .02), "soot")
    for q in (-.9, .9): candle(-.45, q, .9, .16, 5)
    col((0, 0, 1), (1.4, 2.6, 2)); G.M, G.T = keep

def tent(x, y, rz):
    keep = (G.M, G.T); G.place((x, y, 0), rz)
    def side(s, inner=0.0): return lambda u, v: (s * (1.35 * (1 - v) + .03 + .07 * math.sin(math.pi * v) * (-1)) - s * inner, -1.7 + 3.4 * u, 1.95 * v + .1 * math.sin(math.pi * u) * -(v ** 2) - inner * .5)
    for s in (-1, 1):
        G.grid(side(s), 8, 6, "cloth.sack", lambda u, v: (u * 3.4, v * 2.3), .4, flip=s < 0); G.grid(side(s, .012), 8, 6, "cloth.sack", lambda u, v: (u * 3.4, v * 2.3), .2, flip=s > 0)
        for q in (-1.75, 1.75): G.beam((s * 1.45, q, 0), (-s * .18, q, 2.25), .07, "beam")
    G.beam((0, -1.9, 1.98), (0, 1.9, 1.98), .07, "beam"); G.poly([(-1.3, 1.68, .02), (1.3, 1.68, .02), (0, 1.68, 1.9)][::-1], "cloth.sack", tint=.3); G.ball((0, .3, .06), .5, "hay", 12, (1.1, 2.0, .25), .1)
    col((0, 0, 1), (2.5, 3.4, 2)); G.M, G.T = keep

def camp(x, y):
    """Obóz bandytów: ognisko, namioty i zrabowane skrzynie."""
    for k in range(9): a = k * .698; G.ball((x + .62 * math.cos(a), y + .62 * math.sin(a), .08), .17, "rock", 7, (1, 1, .8), .14)
    for k in range(5): a = k * 1.256; G.beam((x + .42 * math.cos(a), y + .42 * math.sin(a), .06), (x - .1 * math.cos(a), y - .1 * math.sin(a), .5), .1, "beam")
    G.ball((x, y, .05), .36, "embers", 10, (1, 1, .4), .15); light("fire", (x, y, .72), 190, (1, .47, .15), .26, 8); col((x, y, .5), (1.1, 1.1, 1))
    tent(x - 3.6, y + 1.8, .9); tent(x + .6, y + 4.4, -.12); tent(x + 4.2, y + 1.4, -1.0)
    for a, q in ((-2.3, 1.9), (-.9, 2.0), (3.9, 2.0)): c = (x + q * math.cos(a), y + q * math.sin(a)); d = (-math.sin(a) * .8, math.cos(a) * .8); G.tube([(c[0] - d[0], c[1] - d[1], .2), (c[0] + d[0], c[1] + d[1], .22)], .2, "bark", 9); col((*c, .3), (.45, 1.7, .6), a)
    crate(x + 3.0, y + 4.2, 0, .8, .4); crate(x + 3.7, y + 3.7, 0, .7, .1); barrel(x - 2.2, y + 4.2); sack(x + 2.4, y + 3.6); sack(x + 2.5, y + 4.7); CLEAR.append((x, y + 1.5, 7.5))

def ruin(x, y):
    """Krąg starych głazów z niebieskimi runami i zawaloną bramą."""
    for k in range(9):
        a = k * .698 + .2; h = (2.6, 1.9, 2.9, 1.1, 2.4, .8, 2.7, 2.1, 1.6)[k]; p = (x + 4.6 * math.cos(a), y + 4.6 * math.sin(a)); G.box((*p, h / 2 - .1), (1.0, .55, h), "rock", (rng.uniform(-.08, .08), rng.uniform(-.1, .1), a + math.pi / 2), .12, tint=.6); col((*p, 1), (1.1, .7, 2), a + math.pi / 2)
        if h > 1.8: q = (x + 4.3 * math.cos(a), y + 4.3 * math.sin(a)); G.box((*q, h * .55), (.09, .06, .6), "glow.blue", (0, 0, a + math.pi / 2), bevel=.01); G.box((*q, h * .62), (.34, .06, .08), "glow.blue", (0, .5, a + math.pi / 2), bevel=.01)
    G.lathe((x, y, 0), [(1.7, 0), (1.7, .22), (1.55, .3), (0, .3)], "ashlar", 10); G.box((x, y, .55), (1.5, .9, .5), "rock", (0, 0, .4), .08); light("lamp", (x, y, 1.3), 120, (.3, .6, 1), .5, 8); col((x, y, .5), (2.4, 2.4, 1), .4); CLEAR.append((x, y, 7.5))

def ruined_wall(x, y, rz, L):
    keep = (G.M, G.T); G.place((x, y, 0), rz); q = -L / 2
    while q < L / 2: w = rng.uniform(.9, 1.4); h = rng.uniform(.5, 2.3); G.wall((q + w / 2, 0, h / 2), (w, .6, h), "stone", bevel=.05, tint=rng.uniform(.4, .6)); q += w
    for _ in range(6): G.ball((rng.uniform(-L / 2, L / 2), rng.uniform(-1.4, 1.4), .1), rng.uniform(.15, .3), "rock", 7, (1.2, 1, .7), .16)
    col((0, 0, 1), (L, .7, 2)); G.M, G.T = keep

def road(y): return 1.7 * math.sin((y + 15) * .16) + .1

def wood():
    """Las na południe od bramy: droga, obóz, krąg głazów i miejsca na drzewa."""
    camp(-17.0, -33.0); ruin(20.0, -34.5); CLEAR.append((-1.0, -42.0, 5.0)); CLEAR.append((-6, -24.5, 3.5)); CLEAR.append((12, -26, 3.0)); ruined_wall(6.2, -39.5, .5, 5.0); ruined_wall(-8.5, -28.0, 1.9, 4.0); lamp_post(3.6, -19.5, 2.6); r = random.Random(77); spots = []
    def free(x, y, gap):
        if y > -16.4 and -31 < x < 34: return x > 24 and y > 3 or x < -25.5 or y > 26 or (x > 23 and y > -2)
        if 8 < x < EAST + 1 and y > -23.2 or (-17.2 < x < -6.8 and y > -22.4): return False
        if abs(x - road(y)) < 2.6 and y < -14: return False
        return all((x - a) ** 2 + (y - b) ** 2 > c * c for a, b, c in CLEAR) and all((x - a) ** 2 + (y - b) ** 2 > gap * gap for a, b in spots)
    for _ in range(9000):
        x, y = r.uniform(-48, 50), r.uniform(-64, 40); inside = WEST < x < EAST and SOUTH < y < -15; gap = 3.0 if inside else 2.1
        if free(x, y, gap):
            g = float(gloom(x, y)); spots.append((x, y)); kind = r.choice(("dead_a", "dead_b", "spruce_dark", "dead_a", "spruce_dark") if g > .55 else ("oak_a", "oak_b", "oak_a", "birch", "spruce", "birch", "oak_b", "sakura")); PLANTS.append([kind, x, y, r.uniform(0, 6.28), r.uniform(.85, 1.2)])
            if inside: col((x, y, 1), (.55, .55, 2))
    for kind, count in (("grass", 2300), ("flower_a", 330), ("flower_b", 260), ("fern", 260), ("bush", 230), ("rock_b", 110), ("rock_a", 60), ("rock_c", 24), ("stump", 16), ("mushroom", 420)):
        for _ in range(count):
            x, y = r.uniform(-40, 42), r.uniform(-58, -15.8) if r.random() < .82 else r.uniform(-22, 20)
            town = -14 < x < 9 and -15 < y < 26 or (-25 < x < 22 and y > -2) or (-24 < x < -7.4 and y > -22) or (-1.6 < y - (-8.7) < 1.8 and 9 < x < 27) or (25 < x < 32.4 and -13.5 < y < -5)
            if town or (y < -14 and abs(x - road(y)) < (1.3 if kind == "grass" else 2.0)) or (kind != "grass" and any((x - a) ** 2 + (y - b) ** 2 < (c * .8) ** 2 for a, b, c in CLEAR)): continue
            if kind in ("rock_c", "stump") and not all((x - a) ** 2 + (y - b) ** 2 > 2.2 for a, b in spots) or (kind == "rock_c" and 8 < x < 34 and y > -23): continue
            g = float(gloom(x, y))
            if (kind == "mushroom") != (g > .5) and kind in ("mushroom", "flower_a", "flower_b", "bush") or (kind == "fern" and g > .5 and r.random() < .6): continue
            PLANTS.append([kind + "_dark" if kind == "grass" and g > .5 else kind, x, y, r.uniform(0, 6.28), r.uniform(.7, 1.35)])
            if kind == "rock_c" and SOUTH < y < -16: col((x, y, 1), (1.7, 1.7, 2)); spots.append((x, y))

def scene():
    inn(); church(); monument()
    house(-23, -8.5, -15.5, -1.0, "y", door="E", dark=(1, 4))
    house(-16, -21, -8.0, -15.0, "x", rise=4.0, door="E", dark=(0, 2, 5))
    house(-24.5, 4.0, -16.0, 12.0, "x", h2=2.8, rise=4.8, dark=(2, 3))
    house(-7.5, 17.0, -.8, 24.0, "y", dark=(0, 3)); house(14.5, 9.5, 21.5, 17.0, "x", door="S", dark=(1,))
    for x, y, a in ((-3.0, 2.6, -1.2), (4.7, .8, -2.0), (-13.5, -3.6, 0.0), (-5.2, -9.4, .6), (6.6, -9.6, 2.2), (-.6, 13.0, 0.0)): lamp_post(x, y, a)
    brazier(3.0, 5.7); brazier(-1.8, 7.0)
    stall(8.7, 1.4, 0.0); stall(-10.6, -7.2, .35, "cloth.blue"); cart(4.6, -11.2, .5); bench(-3.6, -4.9, 1.45); bench(1.1, .5, .05)
    for x, y in ((-12.2, 3.2), (-11.5, 3.25), (-2.9, 4.6), (11.3, 3.1), (-14.8, -6.9), (6.9, 3.4)): barrel(x, y, s=rng.uniform(.95, 1.08))
    barrel(-11.85, 3.2, .92, .95, solid=False)
    crate(-10.6, 3.1, 0, .8, .15); crate(-10.7, 3.15, .8, .55, .5, False); crate(11.2, 2.1, 0, .9, .3); crate(12.0, 1.7, 0, .7, .1); crate(-14.5, -8.0, 0, .85, .2); crate(6.6, -12.0, 0, .8, .9)
    for x, y in ((-9.8, 3.1), (-9.4, 3.35), (10.5, 1.9), (6.5, -10.9), (-12.4, -5.9)): sack(x, y)
    # cmentarz na południowym wschodzie
    cemetery()
    for kind, x, y, k in (("dead_a", 19.9, -6.2, 1.1), ("dead_b", 12.3, -20.2, 1.1), ("dead_a", 29.6, -19.4, 1.1), ("oak_a", 12.9, 6.2, 1.1), ("sakura", -15.0, -11.4, 1.0), ("oak_b", 24.0, 5.0, 1.2), ("sakura", -14.6, 14.5, 1.1), ("sakura", 7.4, -5.2, .8)):
        PLANTS.append([kind, x, y, x, k]); col((x, y, 1), (.6, .6, 2))
    for x, y, n in ((-13.6, 2.6, 5), (-15.0, -9.6, 4), (6.7, 4.0, 4), (-7.0, -14.2, 7), (6.0, -14.2, 7), (12.6, 2.9, 4), (-14.6, 5.0, 4)):
        for k in range(n): PLANTS.append([("flower_a", "grass", "flower_b", "bush")[k % 4], x + rng.uniform(-.9, .9), y + rng.uniform(-.35, .35), rng.uniform(0, 6), rng.uniform(.6, .9)])
    # granica od południa: niski mur
    for a, b in (((-8, -15.2), (-1.8, -15.2)), ((2.0, -15.2), (9.0, -15.2))):
        G.wall(((a[0] + b[0]) / 2, a[1], .55), (b[0] - a[0], .55, 1.1), "stone", bevel=.03); x = a[0]
        while x < b[0]: w = rng.uniform(.5, .8); G.box((x + w / 2, a[1], 1.16), (w - .02, .72, .16), "rock", (0, rng.uniform(-.02, .02), 0), .04); x += w
        col(((a[0] + b[0]) / 2, a[1], 1), (b[0] - a[0], .7, 2))
    for x in (-1.8, 2.0):
        G.wall((x, -15.2, 1.5), (.95, .95, 3.0), "ashlar", bevel=.04); G.box((x, -15.2, 3.08), (1.25, 1.25, .2), "rock", bevel=.05); G.lathe((x, -15.2, 3.18), [(.55, 0), (0, .6)], "rock", 4); lantern((x, -15.85, 2.3), 60, (0, -.38)); col((x, -15.2, 1), (1, 1, 2))
    gate(-1.3, -15.2, 1.4, 1, math.radians(-104)); gate(1.5, -15.2, 1.4, -1, math.radians(98)); wood()
    for i in range(70):
        x, y = rng.uniform(-25, 25), rng.uniform(-22, 22)
        if not (-14 < x < 13 and -14.5 < y < 14) or rng.random() < .12:
            if not (-13.5 < x < -3 and 3 < y < 12) and not (1 < x < 11 and 7 < y < 22): rock(x, y, rng.uniform(.08, .28))
    # niewidzialne granice
    for c, s in (((13.5, 3, 1), (.4, 14, 2)), ((-15.3, 1.5, 1), (.4, 6, 2)), ((-14.2, -12.5, 1), (6, .4, 2)), ((-1.0, 8.6, 1), (8, .4, 2)), ((-14.2, 3.5, 1), (3, .4, 2)), ((-3.2, 13.5, 1), (.4, 5, 2)), ((-8, -14.5, 1), (.4, 3, 2)), ((-12.9, -12.6, 1), (.4, 4, 2)),
                 ((EAST + .2, -26, 1), (.4, 48, 2)), ((WEST - .2, -31, 1), (.4, 36, 2)), ((1.5, SOUTH - .2, 1), (68, .4, 2)), ((-23.5, -14.8, 1), (17, .4, 2))): col(c, s)

# ---------- wypalanie światła ----------
SUN = np.array([-.42, -.62, .66]); SUN /= np.linalg.norm(SUN)      # kierunek do słońca, ten sam w toon.gdshaderinc

def crowns():
    """Uproszczone korony drzew, żeby rzucały cień na ziemię. Do gry nie trafiają."""
    V, F = [], []
    for kind, x, y, _, k in PLANTS:
        if kind.startswith("dead"): shape = [(0, 3.4, 1.0)]
        elif kind.startswith("spruce"): shape = [(0, 1.8, 1.5), (0, 3.2, 1.15), (0, 4.5, .75)]
        elif kind in ("oak_a", "oak_b", "birch", "sakura"): shape = [(0, 3.5, 1.7)]
        elif kind in ("bush", "rock_c"): shape = [(0, .5, .6)]
        else: continue
        for _, z, r in shape:
            o = len(V); V += [(x + r * k * a, y + r * k * b, z * k + r * k * c * .8) for a, b, c in OCTA[0]]; F += [tuple(o + i for i in f) for f in OCTA[1]]
    me = bpy.data.meshes.new("crowns"); me.from_pydata(V, [], F); ob = bpy.data.objects.new("crowns", me); bpy.context.scene.collection.objects.link(ob); return ob
def _sphere():
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1); r = ([tuple(v.co) for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]); bm.free(); return r
OCTA = _sphere()

def bake(objs):
    """Trzy wypalenia białego świata: samo słońce, samo niebo i same lampy."""
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; c = sc.cycles; c.samples = SAMPLES; c.max_bounces = 3; c.diffuse_bounces = 2; c.use_denoising = False; sc.render.threads_mode = "AUTO"
    w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]; bg.inputs[0].default_value = (1, 1, 1, 1); bg.inputs[1].default_value = 0
    trees = crowns(); trees.data.materials.append(bpy.data.materials.new("crown"))
    me = bpy.data.meshes.new("ground"); h = GROUND / 2; me.from_pydata([(-h, -h, 0), (h, -h, 0), (h, h, 0), (-h, h, 0)], [], [(0, 1, 2, 3)]); uv = me.uv_layers.new(name="UVMap")
    for i, p in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))): uv.data[i].uv = p
    g = bpy.data.objects.new("ground", me); sc.collection.objects.link(g); gm = bpy.data.materials.new("g"); me.materials.append(gm)
    for m in bpy.data.materials:
        m.use_nodes = True; b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (.5, .5, .5, 1); b.inputs["Roughness"].default_value = 1; b.inputs["Specular IOR Level"].default_value = 0
    img = bpy.data.images.new("lm", LIGHT_SIDE, LIGHT_SIDE, float_buffer=True); t = gm.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img; gm.node_tree.nodes.active = t; obs = [o for o, _ in objs.values()]
    def run(flt):
        out = {}; t0 = time.time()
        for target, sel in (("VERTEX_COLORS", obs), ("IMAGE_TEXTURES", [g])):
            for o in sc.objects: o.select_set(o in sel)
            bpy.context.view_layer.objects.active = sel[0]; bpy.ops.object.bake(type="DIFFUSE", pass_filter=flt, target=target, margin=4, use_clear=True)
        for n, (o, _) in objs.items(): a = np.empty(len(o.data.vertices) * 4, np.float32); o.data.color_attributes["light"].data.foreach_get("color", a); out[n] = a.reshape(-1, 4)[:, :3].mean(1)
        a = np.empty(LIGHT_SIDE * LIGHT_SIDE * 4, np.float32); img.pixels.foreach_get(a); out[None] = a.reshape(LIGHT_SIDE, LIGHT_SIDE, 4)[..., :3].mean(-1).copy(); print("bake", flt, round(time.time() - t0), "s", flush=True); return out
    from mathutils import Vector
    d = bpy.data.lights.new("s", "SUN"); d.energy = math.pi; d.angle = .012; sun = bpy.data.objects.new("s", d); sun.rotation_euler = Vector(SUN).to_track_quat("Z", "Y").to_euler(); sc.collection.objects.link(sun); full = run({"DIRECT"}); bpy.data.objects.remove(sun)
    bg.inputs[1].default_value = 1; sky = run({"DIRECT"}); bg.inputs[1].default_value = 0
    for l in LIGHTS: d = bpy.data.lights.new("l", "POINT"); d.energy = l["energy"]; d.shadow_soft_size = l["radius"]; o = bpy.data.objects.new("l", d); o.location = l["at"]; sc.collection.objects.link(o)
    lamp = run({"DIRECT", "INDIRECT"}); L = {}; print("maksima", full[None].max(), sky[None].max(), np.percentile(lamp[None], 99.9))
    for n in list(objs) + [None]:
        if n is None: nl = SUN[2]
        else: o = objs[n][0]; nn = np.empty(len(o.data.vertices) * 3, np.float32); o.data.vertices.foreach_get("normal", nn); nl = nn.reshape(-1, 3) @ SUN
        vis = np.where(np.asarray(nl) > .06, full[n] / np.maximum(nl, .06), .8 if n else 0); L[n] = np.stack([np.clip(vis, 0, 1), np.clip(sky[n], 0, 1), np.sqrt(np.clip(lamp[n] / 6, 0, 1))], -1)
    bpy.data.objects.remove(g); bpy.data.objects.remove(trees); return L, L.pop(None)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); t0 = time.time(); scene(); objs = G.build()
    print({n: (len(o.data.vertices), sum(len(p.vertices) - 2 for p in o.data.polygons)) for n, (o, _) in objs.items()}, round(time.time() - t0), "s", len(LIGHTS), "świateł", flush=True)
    L, ground = bake(objs)
    for n, (o, tint) in objs.items(): o.data.color_attributes["light"].data.foreach_set("color", np.concatenate([L[n], tint[:, None]], 1).astype(np.float32).ravel())
    from PIL import Image
    from scipy.ndimage import gaussian_filter
    ground = np.stack([gaussian_filter(ground[..., k], q) for k, q in enumerate((.7, 1.5, 1.2))], -1)[::-1]; q = (np.arange(LIGHT_SIDE) + .5) / LIGHT_SIDE * GROUND - GROUND / 2; dark = gloom(q[None], -q[:, None])
    Image.fromarray((np.dstack([ground, dark]) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, "ground_light.png"))
    json.dump(dict(plants=[[k] + [round(q, 2) for q in p] for k, *p in PLANTS], clear=CLEAR, lights=LIGHTS, cols=COLS, ground=GROUND, inn=[IX0, IX1, IY0, IY1, IH]), open(os.path.join(OUT, "town.json"), "w"))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "town.glb"), export_format="GLB", export_yup=True, export_materials="EXPORT", export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False, export_tangents=False)
    print("gotowe", round(time.time() - t0), "s", os.path.getsize(os.path.join(OUT, "town.glb")))
