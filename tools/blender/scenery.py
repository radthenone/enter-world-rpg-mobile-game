"""Budynki, rekwizyty, meble i pokoje: rzut izometryczny 2:1.

Użycie: python scenery.py KATALOG_WYJŚCIOWY [nazwy...]
Układ: oś gry x to x Blendera, oś gry y to -y Blendera, 1 jednostka = 1 kafelek.
"""
import json, math, os, random, sys
import bpy
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common
from common import *

PPU = 64 * math.sqrt(2) * 2      # piksele grafiki na jednostkę (gęstość 2x)
ZPX = PPU * math.cos(math.radians(30))

def P(x, y, z=0.0):
    return Vector((x, -y, z))

# ---------- materiały ----------
def stone(c="#6d6a6e"): return material(c, 0.92, 0.3, 9, 0.5, bricks=(0.34, 0.15))
def rock(c="#77737a"): return material(c, 0.9, 0.3, 5, 0.6)
def plaster(c="#9a8c78"): return material(c, 0.95, 0.28, 2.5, 0.25)
def wood(c="#4a3426"): return material(c, 0.8, 0.35, 7, 0.35, stretch=(3, 3, 0.5))
def plank(c="#5a402e"): return material(c, 0.75, 0.4, 9, 0.3, stretch=(2.5, 2.5, 0.3))
def iron(): return material("#4a4a52", 0.45, 0.2, 20, 0.2, metal=0.8)
def cloth(c): return material(c, 0.95, 0.2, 14, 0.2)
def glass():
    m = material("#5a6478", 0.95, 0.1, 3, 0) if DAY and not common.DRAWN else emission("#ff9a35", 1.5)     # w dzień w oknach odbija się niebo
    m.pass_index = 1; return m
def gold(): return material("#b38a3a", 0.4, 0.2, 20, 0.1, metal=0.9)

# ---------- elementy ściany ----------
class Face:
    """Ściana widoczna: 'l' to y=d (u rośnie z x), 'r' to x=w (u rośnie od wschodu do południa)."""
    def __init__(s, side, x0, y0, x1, y1):
        s.side = side; s.x0, s.y0, s.x1, s.y1 = x0, y0, x1, y1
        s.L = (x1 - x0) if side == "l" else (y1 - y0)
    def p(s, u, z, out=0.0):
        return P(s.x0 + u, s.y1 + out, z) if s.side == "l" else P(s.x1 + out, s.y0 + u, z)
    def box(s, u, z, w, h, depth, mat, out=0.0, bevel=0.006):
        size = (w, depth, h) if s.side == "l" else (depth, w, h)
        return box(s.p(u, z, out), size, mat, bevel=bevel)
    def beam(s, a, b, w, mat, out=0.01):
        return beam(s.p(a[0], a[1], out), s.p(b[0], b[1], out), w * 0.7, mat, w)
    def arch(s, u, z0, w, h, mat, out, n=10):
        """Wypełnienie z ostrym, gotyckim łukiem."""
        r = w / 2; sh = h - w * 0.75
        pts = [(u - r, z0), (u + r, z0), (u + r, z0 + sh)]
        for i in range(1, n):
            t = i / n
            if t <= 0.5: k = t * 2; pts.append((u + r * (1 - k * k), z0 + sh + (h - sh) * k))
            else: k = (t - 0.5) * 2; pts.append((u - r * (1 - (1 - k) ** 2), z0 + h - (h - sh) * k))
        pts.append((u - r, z0 + sh))
        mesh([s.p(a, b, out) for a, b in pts], [tuple(range(len(pts)))], mat)
        return pts
    def window(s, u, z, w=0.3, h=0.46, shutters=True, lit=True):
        frame = wood("#2e2019")
        s.arch(u, z - 0.04, w + 0.1, h + 0.1, frame, 0.012)
        s.arch(u, z, w, h, glass() if lit else material("#151822", 0.2, 0.1), 0.022)
        s.box(u, z + h * 0.42, 0.022, h * 0.84, 0.02, iron(), 0.03, 0)
        for k in (0.22, 0.5): s.box(u, z + h * k, w, 0.018, 0.02, iron(), 0.03, 0)
        s.box(u, z - 0.055, w + 0.16, 0.05, 0.09, rock(), 0.03)
        if shutters:
            for sg in (-1, 1):
                x = u + sg * (w / 2 + 0.1)
                s.box(x, z + h * 0.36, 0.11, h * 0.74, 0.03, plank("#38251f"), 0.028)
                for k in (0.14, 0.58): s.box(x, z + h * k, 0.12, 0.03, 0.02, iron(), 0.048, 0)
    def door(s, u, w=0.6, h=1.12):
        rk = rock("#85808a")
        s.arch(u, 0, w + 0.18, h + 0.13, rk, 0.014)
        s.arch(u, 0, w, h, plank("#46301f"), 0.028)
        for i in range(1, 5): s.box(u - w / 2 + w * i / 5, h * 0.36, 0.012, h * 0.7, 0.01, wood("#22170f"), 0.032, 0)
        for z in (0.2, 0.62): s.box(u - 0.04, z, w - 0.1, 0.045, 0.02, iron(), 0.04)
        ball(s.p(u + w * 0.3, 0.46, 0.06), 0.03, gold())
        s.box(u, 0.03, w + 0.24, 0.06, 0.24, rk, 0.1)
        # latarenka przy drzwiach
        x = u - w / 2 - 0.2
        s.box(x, 0.92, 0.05, 0.05, 0.12, iron(), 0.06)
        s.box(x, 0.82, 0.07, 0.12, 0.07, glass(), 0.11)
        s.box(x, 0.9, 0.1, 0.03, 0.1, iron(), 0.11)

def walls(x0, y0, x1, y1, z0, z1, mat):
    box(P((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), mat, bevel=0.012)
    return Face("l", x0, y0, x1, y1), Face("r", x0, y0, x1, y1)

def quoins(x0, y0, x1, y1, z0, z1, seed):
    r = random.Random(seed)
    for x, y in ((x1, y1), (x0, y1), (x1, y0)):
        z = z0; k = 0
        while z < z1 - 0.05:
            a, b = (0.2, 0.12) if k % 2 else (0.12, 0.2)
            box(P(x, y, z + 0.07), (a, b, 0.13), rock(r.choice(["#8a858c", "#77727a", "#958f92"])), bevel=0.015)
            z += 0.145; k += 1

def timber(f, z0, z1, bays, seed):
    r = random.Random(seed); t = wood("#3a281d"); L = f.L
    f.box(L / 2, z0 + 0.04, L + 0.04, 0.09, 0.05, t, 0.015)
    f.box(L / 2, z1 - 0.04, L + 0.04, 0.09, 0.05, t, 0.015)
    for i in range(bays + 1):
        u = 0.04 + (L - 0.08) * i / bays
        f.box(u, (z0 + z1) / 2, 0.08, z1 - z0, 0.05, t, 0.012)
    for i in range(bays):
        a = 0.04 + (L - 0.08) * i / bays; b = 0.04 + (L - 0.08) * (i + 1) / bays
        if i in (0, bays - 1):
            lo, hi = (a, b) if i == 0 else (b, a)
            f.beam((lo, z0 + 0.08), (hi, z1 - 0.08), 0.055, t)

def roof(x0, y0, x1, y1, z, rise, axis, color, over=0.24, seed=1, gable=None, row=0.11):
    """Dwuspadowy dach z pojedynczych łupków. axis: kierunek kalenicy ('x' lub 'y')."""
    r = random.Random(seed)
    if axis == "x": A0, A1, B0, B1 = x0, x1, y0, y1; q = lambda a, b, zz: P(a, b, zz)
    else: A0, A1, B0, B1 = y0, y1, x0, x1; q = lambda a, b, zz: P(b, a, zz)
    mid = (B0 + B1) / 2; half = (B1 - B0) / 2; slope = rise / half
    # szczyty
    for a in (A0, A1):
        mesh([q(a, B0, z), q(a, B1, z), q(a, mid, z + rise)], [(0, 1, 2)], gable or plaster())
    mats = [material(color, 0.7, 0.2, 8, 0.3), material(shade(color, 0.8), 0.7, 0.2, 8, 0.3), material(shade(color, 1.18), 0.65, 0.2, 8, 0.3)]
    for sg in (-1, 1):
        length = half + over
        n = int(length / row) + 1
        verts = [[], [], []]; faces = [[], [], []]
        # podbitka
        mesh([q(A0 - over * 0.6, mid, z + rise - 0.02), q(A1 + over * 0.6, mid, z + rise - 0.02),
              q(A1 + over * 0.6, mid + sg * length, z + rise - slope * length - 0.02),
              q(A0 - over * 0.6, mid + sg * length, z + rise - slope * length - 0.02)], [(0, 1, 2, 3)], wood("#2a1c14"))
        for i in range(n):
            d0 = length * i / n; d1 = min(length, d0 + length / n * 1.45)
            a = A0 - over * 0.6 - (i % 2) * 0.06
            while a < A1 + over * 0.6:
                wdt = r.uniform(0.11, 0.17)
                a0 = max(a, A0 - over * 0.62); a1 = min(a + wdt - 0.008, A1 + over * 0.62)
                a += wdt
                if a1 - a0 < 0.03: continue
                k = r.choices((0, 1, 2), (6, 3, 1))[0]
                lift = 0.022 + r.uniform(0, 0.016); tail = d1 + r.uniform(-0.012, 0.018)
                base = len(verts[k])
                verts[k] += [q(a0, mid + sg * d0, z + rise - slope * d0 + 0.006), q(a1, mid + sg * d0, z + rise - slope * d0 + 0.006),
                             q(a1, mid + sg * tail, z + rise - slope * tail + lift), q(a0, mid + sg * tail, z + rise - slope * tail + lift),
                             q(a1, mid + sg * tail, z + rise - slope * tail), q(a0, mid + sg * tail, z + rise - slope * tail)]
                faces[k] += [(base, base + 1, base + 2, base + 3), (base + 3, base + 2, base + 4, base + 5)]
        for k in range(3):
            mesh(verts[k], faces[k], mats[k])
        # deski szczytowe
        for a in (A0 - over * 0.62, A1 + over * 0.62):
            beam(q(a, mid, z + rise + 0.02), q(a, mid + sg * length, z + rise - slope * length + 0.02), 0.06, wood("#33221a"), 0.11)
    # kalenica
    a = A0 - over * 0.62
    while a < A1 + over * 0.62:
        b = min(A1 + over * 0.62, a + 0.16)
        tube(q(a, mid, z + rise + 0.03), q(b, mid, z + rise + 0.04), 0.055, 0.05, material(shade(color, 0.7), 0.7), 8)
        a = b + 0.004
    for a in (A0 - over * 0.62, A1 + over * 0.62):
        tube(q(a, mid, z + rise), q(a, mid, z + rise + 0.3), 0.022, 0.004, iron(), 6)
    return q

def shade(c, k):
    return "#" + "".join("%02x" % max(0, min(255, int(int(c[i:i + 2], 16) * k))) for i in (1, 3, 5))

def chimney(x, y, z0, z1, w=0.3):
    box(P(x, y, (z0 + z1) / 2), (w, w, z1 - z0), stone("#6b6064"), bevel=0.012)
    box(P(x, y, z1 + 0.04), (w + 0.09, w + 0.09, 0.09), rock(), bevel=0.02)
    for dx in (-0.06, 0.07):
        tube(P(x + dx, y, z1 + 0.08), P(x + dx, y, z1 + 0.26), 0.05, 0.04, material("#5a3226"), 8)

# ---------- budynki ----------
def house(w, d, axis, roof_color, plaster_color, door_side, seed):
    x0, y0, x1, y1 = -w / 2, -d / 2, w / 2, d / 2
    base, mid, top = 0.0, 0.86, 1.72
    l, r = walls(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, base, mid, stone())
    quoins(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, 0, mid, seed)
    U = walls(x0, y0, x1, y1, mid, top, plaster(plaster_color))
    for i in range(8):
        for f in U:
            f.box(0.1 + (f.L - 0.2) * i / 7, mid - 0.03, 0.08, 0.09, 0.16, wood("#2c1d14"), 0.0)
    for f in U:
        timber(f, mid, top, 4, seed)
        for u in (f.L * 0.28, f.L * 0.72): f.window(u, mid + 0.2, 0.3, 0.46, shutters=True, lit=(int(u * 10) + seed) % 4 != 0)
    front, other = (l, r) if door_side == "l" else (r, l)
    front.door(front.L / 2)
    for u in (front.L * 0.15, front.L * 0.85): front.window(u, 0.3, 0.22, 0.36, False)
    for u in (other.L * 0.3, other.L * 0.7): other.window(u, 0.28, 0.26, 0.4, False, lit=u < other.L / 2)
    rise = 1.35
    q = roof(x0, y0, x1, y1, top, rise, axis, roof_color, seed=seed, gable=plaster(plaster_color))
    # okienko i belki w szczycie
    g = Face("r" if axis == "x" else "l", x0, y0, x1, y1)
    g.window(g.L / 2, top + 0.36, 0.24, 0.4, False)
    g.beam((g.L * 0.14, top + 0.33), (g.L * 0.86, top + 0.33), 0.07, wood("#3a281d"))
    g.beam((g.L * 0.5, top + 0.86), (g.L * 0.5, top + rise - 0.06), 0.07, wood("#3a281d"))
    if axis == "x": chimney(x0 + w * 0.22, y0 + d * 0.7, top, top + rise + 0.2)
    else: chimney(x0 + w * 0.7, y0 + d * 0.22, top, top + rise + 0.2)

def karczma():
    w = d = 4; x0 = y0 = -2; x1 = y1 = 2
    l, r = walls(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, 0, 1.05, stone("#6f665f"))
    quoins(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, 0, 1.05, 3)
    U = walls(x0, y0, x1, y1, 1.05, 2.05, plaster("#a08a6a"))
    for f in U:
        for i in range(10): f.box(0.12 + (f.L - 0.24) * i / 9, 1.01, 0.09, 0.1, 0.18, wood("#2c1d14"), 0.0)
        timber(f, 1.05, 2.05, 5, 4)
        for u in (0.82, 2.0, 3.18): f.window(u, 1.3, 0.36, 0.54)
    r.door(2.0, 0.84, 1.3)
    for u in (0.6, 3.4): r.window(u, 0.34, 0.34, 0.48, False)
    for u in (0.7, 1.67, 2.62, 3.45): l.window(u, 0.34, 0.34, 0.48, False)
    q = roof(x0, y0, x1, y1, 2.05, 1.6, "x", "#4a2f2c", 0.28, 9, plaster("#a08a6a"), 0.12)
    g = Face("r", x0, y0, x1, y1)
    for u in (1.45, 2.55): g.window(u, 2.3, 0.28, 0.46, False)
    g.beam((0.6, 2.24), (3.4, 2.24), 0.08, wood("#3a281d"))
    for a in (-0.8, 0.8):   # lukarny
        b = 1.35; z = 2.05 + 1.6 * (2 - b) / 2
        roof(a - 0.3, b - 0.5, a + 0.3, b + 0.22, z + 0.28, 0.34, "y", "#4a2f2c", 0.08, 11, wood(), 0.09)
        f = walls(a - 0.26, b - 0.4, a + 0.26, b + 0.2, z - 0.25, z + 0.3, plaster("#a08a6a"))[0]
        f.window(0.26, z - 0.08, 0.22, 0.34, False)
    chimney(-1.45, 0.75, 2.4, 3.9, 0.42)
    # szyld z kuflem
    r.box(3.05, 1.58, 0.05, 0.05, 0.55, iron(), 0.28)
    r.box(3.05, 1.3, 0.06, 0.4, 0.42, plank("#6a4a30"), 0.34, 0.015)
    r.box(3.05, 1.28, 0.07, 0.19, 0.16, gold(), 0.35, 0.03)
    r.box(3.05, 1.4, 0.08, 0.07, 0.19, cloth("#d8ccb0"), 0.35, 0.02)

def ratusz():
    x0 = y0 = -2; x1 = y1 = 2
    l, r = walls(x0, y0, x1, y1, 0, 2.15, stone("#66646e"))
    quoins(x0, y0, x1, y1, 0, 2.15, 5)
    for f in (l, r):
        f.box(f.L / 2, 2.16, f.L + 0.12, 0.12, 0.12, rock(), 0.0)
        f.box(f.L / 2, 0.14, f.L + 0.1, 0.28, 0.1, rock("#55525a"), 0.0)
        for u in (0.08, 1.05, 2.95, f.L - 0.08):     # przypory
            f.box(u, 0.7, 0.2, 1.4, 0.22, stone("#77747c"), 0.09, 0.02)
            f.box(u, 1.55, 0.15, 0.32, 0.14, stone("#77747c"), 0.05, 0.03)
    for u in (0.56, 3.44): l.window(u, 0.62, 0.4, 1.12, False)
    for u in (0.56, 2.0, 3.44): r.window(u, 0.62, 0.4, 1.12, False)
    l.door(2.0, 0.92, 1.45)
    for u in (1.36, 2.64):
        l.box(u, 1.38, 0.3, 1.0, 0.03, cloth("#6e1a20"), 0.14)
        l.box(u, 1.9, 0.4, 0.05, 0.05, iron(), 0.15)
        l.box(u, 1.5, 0.12, 0.12, 0.02, gold(), 0.17)
    roof(x0, y0, x1, y1, 2.2, 1.55, "y", "#2e3846", 0.2, 12, stone("#66646e"), 0.12)
    g = Face("l", x0, y0, x1, y1)
    tube(g.p(2, 2.82, -0.02), g.p(2, 2.82, 0.06), 0.34, 0.34, rock(), 24, smooth=False)
    tube(g.p(2, 2.82, 0.05), g.p(2, 2.82, 0.08), 0.27, 0.27, emission("#c9b88a", 0.55), 24)
    g.beam((2, 2.82), (2, 3.03), 0.03, iron(), 0.1); g.beam((2, 2.82), (2.14, 2.76), 0.03, iron(), 0.1)
    # wieża z iglicą
    T = walls(-0.5, -0.75, 0.5, 0.25, 2.6, 4.35, stone("#6b6872"))
    quoins(-0.5, -0.75, 0.5, 0.25, 2.6, 4.35, 8)
    for f in T: f.window(0.5, 3.7, 0.3, 0.55, False)
    box(P(0, -0.25, 4.4), (1.18, 1.18, 0.12), rock(), bevel=0.02)
    apex = P(0, -0.25, 6.05)
    cs = [P(-0.56, -0.81, 4.45), P(0.56, -0.81, 4.45), P(0.56, 0.31, 4.45), P(-0.56, 0.31, 4.45)]
    for i in range(4):
        mesh([cs[i], cs[(i + 1) % 4], apex], [(0, 1, 2)], material("#2b3442", 0.6, 0.3, 14, 0.4))
        beam(cs[i], apex, 0.035, iron())
    tube(apex, apex + Vector((0, 0, 0.42)), 0.025, 0.006, iron()); ball(apex + Vector((0, 0, 0.12)), 0.07, gold())

def kuznia():
    x0 = y0 = -1.5; x1 = y1 = 1.5
    l, r = walls(x0, y0, x1, y1, 0, 1.45, stone("#57535a"))
    quoins(x0, y0, x1, y1, 0, 1.45, 7)
    l.arch(1.0, 0, 1.45, 1.3, rock(), 0.012)
    l.arch(1.0, 0, 1.22, 1.16, material("#0d0809", 0.9, 0.2), 0.02)
    l.box(1.0, 0.2, 0.75, 0.4, 0.14, stone("#5a4640"), 0.06)
    l.box(1.0, 0.43, 0.52, 0.06, 0.1, emission("#ff5a12", 3.0), 0.08)
    r2 = random.Random(2)
    for i in range(9):
        u = 1.0 + r2.uniform(-0.17, 0.17); h = r2.uniform(0.1, 0.34)
        mesh([l.p(u - 0.07, 0.45, 0.13), l.p(u + 0.07, 0.45, 0.13), l.p(u + r2.uniform(-0.04, 0.04), 0.45 + h, 0.13)], [(0, 1, 2)], emission(r2.choice(["#ff7a18", "#ffb030", "#ff4a0a"]), 2.2))
    l.window(2.35, 0.55, 0.34, 0.5, False)
    for u in (0.8, 2.2): r.window(u, 0.55, 0.34, 0.5, True, lit=u < 1)
    r.door(1.5, 0.56, 1.05)
    roof(x0, y0, x1, y1, 1.48, 1.15, "x", "#34303a", 0.3, 14, wood("#4a3022"))
    chimney(-0.7, 0.45, 1.6, 3.2, 0.5)
    # kowadło na pieńku przed wejściem
    anvil(-0.05, 1.75)

def anvil(x, y, z=0.0):
    tube(P(x, y, z), P(x, y, z + 0.24), 0.14, 0.13, wood("#4a3020"), 10)
    box(P(x, y, z + 0.28), (0.16, 0.13, 0.08), iron(), bevel=0.01)
    box(P(x, y, z + 0.36), (0.36, 0.15, 0.09), iron(), bevel=0.02)
    tube(P(x + 0.17, y, z + 0.37), P(x + 0.34, y, z + 0.38), 0.055, 0.008, iron(), 8)

# ---------- rekwizyty ----------
def barrel(x, y, z=0.0, s=1.0):
    r = random.Random(int(x * 100 + y * 17))
    for i in range(12):
        a0 = 2 * math.pi * i / 12; a1 = 2 * math.pi * (i + 0.93) / 12
        pts = []
        for hz, rr in ((0, 0.15), (0.22, 0.19), (0.44, 0.15)):
            for a in (a0, a1): pts.append(P(x + math.cos(a) * rr * s, y + math.sin(a) * rr * s, z + hz * s))
        mesh(pts, [(0, 1, 3, 2), (2, 3, 5, 4)], plank(r.choice(["#5c3d27", "#4d3322", "#68452b"])))
    tube(P(x, y, z + 0.40 * s), P(x, y, z + 0.425 * s), 0.14 * s, 0.14 * s, plank("#6a4a30"), 14, smooth=False)
    for hz, rr in ((0.07, 0.172), (0.36, 0.177)):
        tube(P(x, y, z + hz * s), P(x, y, z + (hz + 0.045) * s), rr * s, rr * s, iron(), 16, caps=False)

def crate(x, y, z, s, rot=0.0):
    box(P(x, y, z + s / 2), (s, s, s), plank("#6a4c30"), (0, 0, rot), 0.01)
    c, sn = math.cos(rot), math.sin(rot)
    def q(a, b, h): return Vector((x + a * c - b * sn, -y + a * sn + b * c, z + h))
    h = s / 2 + 0.008
    for a, b in ((-h, -h), (h, -h), (h, h), (-h, h)): beam(q(a, b, 0), q(a, b, s), 0.045, wood())
    for zz in (0.03, s - 0.03):
        for p0, p1 in (((-h, -h), (h, -h)), ((h, -h), (h, h)), ((h, h), (-h, h)), ((-h, h), (-h, -h))):
            beam(q(*p0, zz), q(*p1, zz), 0.045, wood())
    beam(q(-h, -h, 0.05), q(h, -h, s - 0.05), 0.035, wood()); beam(q(h, -h, 0.05), q(h, h, s - 0.05), 0.035, wood())

def dead_tree(seed, height):
    r = random.Random(seed); bark = material("#3b3035", 0.95, 0.4, 14, 0.8, stretch=(2, 2, 0.4))
    def br(p, d, ln, rad, depth):
        mid = p + d * ln * 0.55 + Vector((r.uniform(-.07, .07), r.uniform(-.07, .07), 0))
        end = p + d * ln + Vector((r.uniform(-.09, .09), r.uniform(-.09, .09), 0))
        tube(p, mid, rad, rad * 0.82, bark, 8, caps=False); tube(mid, end, rad * 0.82, rad * 0.62, bark, 8, caps=False)
        if depth >= 4: tube(end, end + d * 0.16, rad * 0.62, 0.002, bark, 5); return
        for k in range(3 if depth < 2 else 2):
            nd = (d + Vector((r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-0.15, 0.75)))).normalized()
            br(end if k < 2 else mid, nd, ln * r.uniform(0.6, 0.8), rad * 0.55, depth + 1)
    br(Vector((0, 0, 0)), Vector((0, 0, 1)), height, 0.13, 0)
    for i in range(6):
        a = i * 1.05 + r.random()
        tube(Vector((0, 0, 0.16)), Vector((math.cos(a) * 0.34, math.sin(a) * 0.34, -0.02)), 0.075, 0.008, bark, 6)

def leafy_tree(seed, height, colors, spread=0.62):
    """Drzewo liściaste: krótki pień i kilka kęp liści. colors: od jasnego do ciemnego."""
    r = random.Random(seed); bark = wood("#5a3c28"); top = Vector((r.uniform(-.05, .05), 0, height))
    tube((0, 0, 0), top * 0.6, 0.12, 0.085, bark, 9, caps=False); tube(top * 0.6, top, 0.085, 0.05, bark, 9, caps=False)
    for i in range(5):
        a = i * 1.26 + r.random(); tube(Vector((0, 0, 0.12)), Vector((math.cos(a) * 0.27, math.sin(a) * 0.27, -0.02)), 0.06, 0.008, bark, 6)
    puffs = [(Vector((0, 0, height + 0.52)), 0.5)]
    for i in range(6):
        a = i * 1.047 + r.uniform(-.2, .2); q = Vector((math.cos(a) * spread * r.uniform(.8, 1), math.sin(a) * spread * r.uniform(.8, 1), height + r.uniform(-.04, .24)))
        puffs.append((q, r.uniform(0.36, 0.46))); tube(top * 0.72, q, 0.05, 0.02, bark, 6, caps=False)
    leaves = [[], []], [[], []], [[], []]
    for c, size in puffs:
        ball(c, size * 0.9, material(colors[1], var=0.1), 3)
        for i in range(420):
            z = 1 - 2 * (i + 0.5) / 420; a = i * 2.39996; n = Vector((math.cos(a) * math.sqrt(1 - z * z), math.sin(a) * math.sqrt(1 - z * z), z)); q = c + n * size * r.uniform(.9, 1.08)
            t = n.cross(Vector((0, 0, 1))); t = t.normalized() if t.length > .1 else Vector((1, 0, 0)); d = (n.cross(t) * -1 + n * r.uniform(.1, .5) + t * r.uniform(-.7, .7)).normalized(); t = n.cross(d).normalized(); w = size * r.uniform(.11, .17)
            tone = 0 if n.z + n.x * -.25 + r.uniform(-.3, .3) > 0.5 else 1 if n.z + r.uniform(-.3, .3) > -0.2 else 2
            V, F = leaves[tone]; k = len(V); V += [q + d * w * x + t * w * y for x, y in ((-1, 0), (-.45, .52), (.35, .5), (1.05, 0), (.35, -.5), (-.45, -.52))]; F.append(tuple(range(k, k + 6)))
    for (V, F), color in zip(leaves, colors): mesh(V, F, material(color, var=0.15, scale=3))

GREEN = ("#5f8a2c", "#3f6a28", "#2a4a26"); LIME = ("#7d9a34", "#567a2c", "#36552a"); PINK = ("#e8b4bc", "#c98a98", "#9a5a70")

def pine():
    r = random.Random(4)
    tube((0, 0, 0), (0, 0, 2.1), 0.1, 0.02, wood("#32231c"), 8)
    greens = [material(c, 0.95, 0.3, 20, 0.3) for c in ("#2c4a30", "#35572f", "#24402c")]
    for i in range(190):
        t = i / 190; z = 0.42 + t * 1.75; a = i * 2.4 + r.random(); ln = (1 - t) * 0.72 + 0.1
        tip = Vector((math.cos(a) * ln, math.sin(a) * ln, z - ln * 0.42))
        side = Vector((-math.sin(a), math.cos(a), 0)) * ln * 0.24
        root = Vector((0, 0, z + 0.08)); m = root.lerp(tip, 0.55)
        mesh([root, m + side, tip, m - side, m + Vector((0, 0, 0.07))], [(0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)], r.choice(greens))

def stall(color):
    W, D = 0.9, 0.5
    for x in (-W, W):
        for y, h in ((-D, 1.55), (D, 1.15)):
            beam(P(x, y, 0), P(x, y, h), 0.08, wood())
    box(P(0, 0.04, 0.24), (2 * W - 0.05, 2 * D - 0.16, 0.48), plank("#54392a"), bevel=0.015)
    for i in range(13): box(P(-W + 0.1 + i * 0.135, D - 0.04, 0.24), (0.012, 0.01, 0.46), wood("#241811"))
    box(P(0, 0.04, 0.5), (2 * W + 0.05, 2 * D, 0.05), plank("#6b4c33"), bevel=0.008)
    r = random.Random(5)
    for i, c in enumerate(("#7a1f22", "#5d6a2a", "#a0672a", "#4a2d55")):
        x = -0.66 + i * 0.44
        box(P(x, 0.1, 0.56), (0.36, 0.5, 0.09), plank("#4a3222"), bevel=0.01)
        for k in range(16):
            ball(P(x + r.uniform(-.13, .13), 0.1 + r.uniform(-.19, .19), 0.62 + r.uniform(0, .05)), 0.052, material(c, 0.6, 0.3, 30, 0.1), 2)
    n = 10
    for i in range(n):
        a = -W - 0.14 + (2 * W + 0.28) * i / n; b = a + (2 * W + 0.28) / n
        c = cloth(color if i % 2 == 0 else "#a89a7c")
        mesh([P(a, -D - 0.12, 1.62), P(b, -D - 0.12, 1.62), P(b, 0, 1.43), P(a, 0, 1.43)], [(0, 1, 2, 3)], c)
        mesh([P(a, 0, 1.43), P(b, 0, 1.43), P(b, D + 0.14, 1.17), P(a, D + 0.14, 1.17)], [(0, 1, 2, 3)], c)
        mesh([P(a, D + 0.14, 1.17), P(b, D + 0.14, 1.17), P((a + b) / 2, D + 0.15, 1.01)], [(0, 1, 2)], c)
    beam(P(-W, D + 0.02, 1.14), P(W, D + 0.02, 1.14), 0.05, wood())

def well():
    r = random.Random(6)
    for row in range(3):
        for i in range(13):
            a = 2 * math.pi * (i + 0.5 * (row % 2)) / 13
            box(P(math.cos(a) * 0.42, math.sin(a) * 0.42, 0.07 + row * 0.14), (0.15, 0.2, 0.135), rock(r.choice(["#77737a", "#65616a", "#86818a"])), (0, 0, -a), 0.025)
    tube((0, 0, 0.1), (0, 0, 0.3), 0.34, 0.34, material("#0b141c", 0.15, 0.1), 20)
    for x in (-0.44, 0.44): beam(P(x, 0, 0), P(x, 0, 1.45), 0.09, wood())
    tube(P(-0.44, 0, 1.08), P(0.44, 0, 1.08), 0.05, 0.05, wood("#5a3e2a"))
    tube(P(0.05, 0, 0.66), P(0.05, 0, 1.08), 0.008, 0.008, cloth("#8a7a58"), 6)
    tube(P(0.05, 0, 0.5), P(0.05, 0, 0.68), 0.08, 0.1, plank(), 12)
    roof(-0.5, -0.34, 0.5, 0.34, 1.42, 0.4, "x", "#3c2a2c", 0.14, 3, wood(), 0.09)

def lamp():
    tube((0, 0, 0), (0, 0, 0.14), 0.13, 0.08, rock(), 8, smooth=False)
    tube((0, 0, 0.1), (0, 0, 1.12), 0.035, 0.028, iron(), 8)
    box((0, 0, 1.25), (0.15, 0.15, 0.22), material("#b08a4a", 0.95, 0.1, 3, 0))     # w dzień zgaszona, blask dodaje gra
    for x in (-0.08, 0.08):
        for y in (-0.08, 0.08): beam((x, y, 1.13), (x, y, 1.37), 0.018, iron())
    for z, a, b in ((1.14, 0.09, 0.12), (1.38, 0.17, 0.0)):
        tube((0, 0, z - 0.02), (0, 0, z + (0.14 if b == 0 else 0.0)), a, b or 0.01, iron(), 4, smooth=False)
    tube((-0.14, 0, 0.98), (0.14, 0, 0.98), 0.012, 0.012, iron(), 6)

def bench():
    for x in (-0.32, 0.32):
        box(P(x, 0, 0.09), (0.09, 0.24, 0.18), rock(), bevel=0.015)
    for y in (-0.08, 0.06): box(P(0, y, 0.205), (0.9, 0.12, 0.045), plank("#5e422d"), bevel=0.01)

def fence(axis):
    def q(t, o, z): return P(t, o, z) if axis == "x" else P(o, t, z)
    r = random.Random(8 if axis == "x" else 9)
    for t in (-0.375, -0.125, 0.125, 0.375):
        h = 0.56 + r.uniform(-0.05, 0.05)
        beam(q(t, 0, 0), q(t + r.uniform(-.02, .02), 0, h), 0.055, iron())
        tube(q(t, 0, h), q(t, 0, h + 0.14), 0.05, 0.002, iron(), 4, smooth=False)
    for z in (0.14, 0.44): beam(q(-0.5, 0, z), q(0.5, 0, z), 0.035, iron())
    box(q(-0.5, 0, 0.3), (0.13, 0.13, 0.6), stone("#5d5a62"), bevel=0.015)
    box(q(-0.5, 0, 0.63), (0.17, 0.17, 0.07), rock(), bevel=0.02)

def gate():
    for y in (-1.1, 1.1):
        box(P(0, y, 0.8), (0.42, 0.42, 1.6), stone("#605d66"), bevel=0.02)
        box(P(0, y, 1.66), (0.54, 0.54, 0.14), rock(), bevel=0.03)
        tube(P(0, y, 1.73), P(0, y, 2.2), 0.24, 0.005, material("#2b3442", 0.6, 0.3, 14, 0.4), 4, smooth=False)
        ball(P(0.24, y, 1.32), 0.075, emission("#ff9a30", 2.5))
    for a, b in ((-0.88, -0.02), (0.02, 0.88)):
        for i in range(7):
            t = a + (b - a) * (i + 0.5) / 7
            h = 1.0 + 0.28 * (1 - abs(t))
            beam(P(0, t, 0.05), P(0, t, h), 0.04, iron()); tube(P(0, t, h), P(0, t, h + 0.12), 0.035, 0.002, iron(), 4)
        for z in (0.2, 0.82): beam(P(0, a, z), P(0, b, z), 0.05, iron())

def rubble():
    r = random.Random(3)
    ball(P(0, 0, 0.09), 0.2, rock(), 2, 0.28, (1.1, 0.9, 0.7), r)
    for i in range(5):
        a = r.random() * 6.28
        ball(P(math.cos(a) * 0.27, math.sin(a) * 0.22, 0.02), r.uniform(0.04, 0.08), rock("#605c64"), 1, 0.3, rng=r)

def bush():
    r = random.Random(11); stem = wood("#5a3c28")
    for x, y, z, q in ((0, 0, .24, .26), (.2, .06, .16, .19), (-.18, .1, .17, .2), (.02, -.17, .17, .19)):
        ball(P(x, y, z), q, material("#3f6a28"), 3); V, F = [], []
        for i in range(170):
            h = 1 - 1.5 * (i + 0.5) / 170; a = i * 2.39996; n = Vector((math.cos(a) * math.sqrt(1 - h * h), math.sin(a) * math.sqrt(1 - h * h), h)); c = P(x, y, z) + n * q * r.uniform(1, 1.12)
            t = n.cross(Vector((0.1, 0, 1))).normalized(); d = (n.cross(t) * -1 + n * .3 + t * r.uniform(-.7, .7)).normalized(); t = n.cross(d).normalized(); w = r.uniform(.03, .045); k = len(V)
            V += [c + d * w * e + t * w * f for e, f in ((-1, 0), (-.45, .52), (.35, .5), (1.05, 0), (.35, -.5), (-.45, -.52))]; F.append(tuple(range(k, k + 6)))
        mesh(V, F, material(r.choice(["#5f8a2c", "#55802c"])))
        for i in range(9):
            a, h = r.random() * 6.28, r.uniform(.1, .9); n = Vector((math.cos(a) * math.sqrt(1 - h * h), math.sin(a) * math.sqrt(1 - h * h), h)); ball(P(x, y, z) + n * q * 1.1, 0.026, material("#b02a34", var=0), 2)
    for i in range(0):
        a = r.random() * 6.28; rr = r.uniform(0.08, 0.36)
        end = Vector((math.cos(a) * rr, math.sin(a) * rr, r.uniform(0.14, 0.46)))
        tube((0, 0, 0.02), end, 0.014, 0.003, stem, 5)
        if i % 2 == 0: ball(end, 0.028, material("#681a22", 0.5, 0.2), 1)
        else: ball(end, 0.07, material(r.choice(["#2c3528", "#353a26"]), 0.9, 0.3, 20, 0.2), 1, 0.4, (1, 1, 0.55), r)

def flowers(seed, color):
    r = random.Random(seed)
    for i in range(45):
        x, y = r.uniform(-.32, .32), r.uniform(-.24, .24)
        top = Vector((x + r.uniform(-.05, .05), y + r.uniform(-.05, .05), r.uniform(.06, .17)))
        tube((x, y, 0), top, 0.008, 0.002, material("#4a6a2c"), 4)
        if i % 3 == 0:
            for k in range(5): a = k * 1.2566; ball(top + Vector((math.cos(a) * .024, math.sin(a) * .024, .004)), 0.018, material(color, 0.6, 0.1), 1, 0, (1, 1, .5))
            ball(top + Vector((0, 0, .012)), 0.013, material("#d8a83a", 0.6, 0), 1)

def hay():
    r = random.Random(12)
    box((0, 0, 0.21), (0.7, 0.54, 0.42), material("#8a7236", 0.95, 0.5, 30, 0.8, stretch=(0.4, 3, 3)), bevel=0.07)
    for i in range(260):
        p = Vector((r.uniform(-.36, .36), r.uniform(-.28, .28), r.uniform(.02, .43)))
        ax = r.randrange(3); p[ax] = (-1, 1)[r.random() < .5] * (0.36, 0.28, 0.43)[ax] if ax < 2 else 0.43
        tube(p, p + Vector((r.uniform(-.1, .1), r.uniform(-.1, .1), r.uniform(-.03, .05))), 0.006, 0.002, material(r.choice(["#a88c42", "#7a6430"])), 4)
    for x in (-0.2, 0.2): box((x, 0, 0.21), (0.035, 0.56, 0.44), cloth("#4a2a20"), bevel=0.02)

def signpost():
    beam((0, 0, 0), (0, 0, 1.05), 0.09, wood())
    for z, a in ((0.92, -0.3), (0.68, 2.6)):
        c, s = math.cos(a), math.sin(a)
        box((c * 0.22, s * 0.22, z), (0.46, 0.045, 0.14), plank("#665038"), (0, 0, a), 0.012)
    tube((0, 0, 1.05), (0, 0, 1.16), 0.07, 0.002, iron(), 4, smooth=False)

# ---------- meble ----------
def bed():
    box(P(0, 0, 0.16), (0.8, 1.3, 0.14), wood(), bevel=0.02)
    for x in (-0.38, 0.38):
        for y, h in ((-0.63, 0.75), (0.63, 0.45)): beam(P(x, y, 0), P(x, y, h), 0.08, wood("#3a281d"))
    box(P(0, -0.63, 0.45), (0.76, 0.06, 0.35), plank(), bevel=0.02)
    box(P(0, 0.02, 0.27), (0.74, 1.2, 0.12), cloth("#8f8470"), bevel=0.05)
    box(P(0, 0.2, 0.32), (0.78, 0.82, 0.1), cloth("#5c2226"), bevel=0.045)
    box(P(0, -0.43, 0.37), (0.55, 0.25, 0.12), cloth("#b0a58c"), bevel=0.06)

def table(w=0.95, d=0.62, food=True):
    box((0, 0, 0.45), (w, d, 0.07), plank("#62442e"), bevel=0.015)
    for x in (-w / 2 + 0.08, w / 2 - 0.08):
        for y in (-d / 2 + 0.08, d / 2 - 0.08): beam((x, y, 0), (x, y, 0.45), 0.07, wood())
    if food:
        r = random.Random(int(w * 100))
        for i in range(int(w * 3)):
            x = -w / 2 + 0.2 + i * 0.3
            tube((x, r.uniform(-.1, .1), 0.485), (x, r.uniform(-.1, .1), 0.5), 0.09, 0.1, iron(), 14)
            tube((x + 0.11, 0.12, 0.485), (x + 0.11, 0.12, 0.59), 0.04, 0.045, material("#7a6a50", 0.4), 10)
        tube((0, -0.14, 0.485), (0, -0.14, 0.62), 0.022, 0.018, cloth("#c8bc98"), 8)
        ball((0, -0.14, 0.66), 0.03, emission("#ffb040", 5), 1, scale=(1, 1, 1.6))

def stool():
    tube((0, 0, 0.27), (0, 0, 0.32), 0.15, 0.15, plank("#5a402e"), 12)
    for a in (0.5, 2.6, 4.7): beam((math.cos(a) * .13, math.sin(a) * .13, 0), (math.cos(a) * .07, math.sin(a) * .07, .28), 0.04, wood())

def shelf():
    for x in (-0.45, 0.45): box(P(x, 0, 0.6), (0.07, 0.3, 1.2), wood(), bevel=0.01)
    box(P(0, -0.14, 0.6), (0.9, 0.03, 1.2), plank("#2c1e16"))
    r = random.Random(21)
    for z in (0.08, 0.46, 0.84, 1.18):
        box(P(0, 0, z), (0.92, 0.3, 0.045), plank(), bevel=0.008)
        x = -0.38
        while z < 1.1 and x < 0.36:
            wdt = r.uniform(.04, .09); h = r.uniform(.16, .3)
            if r.random() < 0.18:
                tube(P(x + .06, 0.02, z + .02), P(x + .06, 0.02, z + .16), 0.055, 0.03, material(r.choice(["#3a5a48", "#6a3a20", "#2a3a5a"]), 0.25), 10); wdt = 0.13
            else:
                box(P(x + wdt / 2, 0.02, z + h / 2 + .02), (wdt - .008, 0.2, h), cloth(r.choice(["#5c2226", "#27402f", "#2d3050", "#6a5030"])), bevel=0.006)
            x += wdt

def chest():
    box((0, 0, 0.17), (0.62, 0.4, 0.3), plank("#4c3222"), bevel=0.015)
    tube((-0.314, 0, 0.32), (0.314, 0, 0.32), 0.2, 0.2, plank("#5a3b27"), 14, smooth=False)
    for x in (-0.22, 0.22):
        box((x, 0, 0.17), (0.05, 0.42, 0.32), iron()); tube((x - .025, 0, 0.32), (x + .025, 0, 0.32), 0.21, 0.21, iron(), 16)
    box(P(0, 0.205, 0.3), (0.08, 0.03, 0.1), gold(), bevel=0.01)

def fireplace():
    s = stone("#5a555c")
    for x in (-0.55, 0.55): box(P(x, 0, 0.4), (0.3, 0.45, 0.8), s, bevel=0.02)
    box(P(0, 0, 0.92), (1.45, 0.5, 0.24), rock(), bevel=0.03)
    box(P(0, -0.06, 1.55), (1.0, 0.34, 1.05), s, bevel=0.02)
    box(P(0, -0.18, 0.4), (0.82, 0.08, 0.8), material("#0b0707", 0.9))
    box(P(0, 0.22, 0.03), (1.5, 0.3, 0.06), rock("#4a474e"), bevel=0.01)
    for a in (-0.5, 0.45): beam(P(-0.25, 0.05 + a * .1, 0.1), P(0.25, 0.05 - a * .1, 0.12), 0.09, wood("#2a1a12"))
    r = random.Random(22)
    for i in range(14):
        x = r.uniform(-.26, .26); h = r.uniform(.14, .45)
        mesh([P(x - .08, 0.04, 0.14), P(x + .08, 0.04, 0.14), P(x + r.uniform(-.05, .05), 0.04, 0.14 + h)], [(0, 1, 2)], emission(r.choice(["#ff7a18", "#ffb030", "#ff4a0a"]), 2.4))
    tube(P(-0.5, 0.12, 1.04), P(-0.5, 0.12, 1.24), 0.05, 0.02, gold()); tube(P(0.48, 0.12, 1.04), P(0.48, 0.12, 1.3), 0.025, 0.02, cloth("#c8bc98"))
    ball(P(0.48, 0.12, 1.34), 0.03, emission("#ffb040", 6), 1, scale=(1, 1, 1.6))

def counter():
    box(P(0, 0, 0.3), (2.1, 0.45, 0.6), plank("#4a3022"), bevel=0.02)
    for i in range(8): box(P(-0.91 + i * 0.26, 0.235, 0.3), (0.16, 0.02, 0.42), wood("#38241a"), bevel=0.008)
    box(P(0, 0, 0.63), (2.24, 0.58, 0.07), plank("#6a4830"), bevel=0.015)
    for x in (-0.7, -0.45, 0.6):
        tube(P(x, 0, 0.66), P(x, 0, 0.82), 0.06, 0.065, plank(), 10)
    barrel(0.15, 0.0, 0.66, 0.6)

def rack():
    barrel(-0.21, 0); barrel(0.21, 0); barrel(0.0, 0, 0.45)

def forge():
    box(P(0, 0, 0.24), (1.1, 0.8, 0.48), stone("#57494a"), bevel=0.03)
    box(P(0, 0, 0.5), (0.8, 0.55, 0.05), emission("#ff4a0a", 1.6))
    r = random.Random(23)
    for i in range(90):
        ball(P(r.uniform(-.38, .38), r.uniform(-.25, .25), 0.53), r.uniform(.025, .055), emission("#ff8a20", r.uniform(1, 3)) if i % 4 == 0 else rock("#201a1c"), 1, 0.3, rng=r)
    for x in (-0.5, 0.5): beam(P(x, -0.34, 0.45), P(x, -0.34, 1.3), 0.07, iron())
    tube(P(0, -0.12, 1.25), P(0, -0.3, 1.95), 0.6, 0.16, material("#38343c", 0.5, 0.2, 10, 0.2, metal=0.6), 4, smooth=False)
    tube(P(0, -0.3, 1.9), P(0, -0.3, 2.3), 0.15, 0.15, iron(), 8)

def weapons():
    for x in (-0.5, 0.5): beam(P(x, 0, 0), P(x, 0, 1.1), 0.07, wood())
    for z in (0.35, 0.95): beam(P(-0.55, 0, z), P(0.55, 0, z), 0.06, wood())
    steel = material("#9a9aa6", 0.3, 0.15, 30, 0.1, metal=0.9)
    for i, x in enumerate((-0.32, -0.08, 0.16, 0.38)):
        if i % 2 == 0:
            box(P(x, 0.07, 0.72), (0.06, 0.02, 0.62), steel, bevel=0.006)
            box(P(x, 0.07, 0.38), (0.2, 0.04, 0.04), gold()); tube(P(x, 0.07, 0.22), P(x, 0.07, 0.38), 0.022, 0.022, cloth("#3a2418"))
        else:
            tube(P(x, 0.07, 0.15), P(x, 0.07, 1.05), 0.022, 0.022, wood("#5a3e2a"))
            box(P(x, 0.07, 0.98), (0.22, 0.05, 0.14), iron(), bevel=0.02)

def candelabra():
    tube((0, 0, 0), (0, 0, 0.05), 0.16, 0.12, iron(), 10)
    tube((0, 0, 0.03), (0, 0, 0.95), 0.025, 0.02, iron(), 8)
    beam((-0.17, 0, 0.9), (0.17, 0, 0.9), 0.025, iron())
    for x, z in ((-0.17, 0.9), (0, 0.98), (0.17, 0.9)):
        tube((x, 0, z), (x, 0, z + 0.14), 0.022, 0.022, cloth("#c8bc98"), 8)
        ball((x, 0, z + 0.19), 0.03, emission("#ffb040", 7), 1, scale=(1, 1, 1.7))

def rug(w, d, color):
    box((0, 0, 0.008), (w, d, 0.012), cloth(color))
    box((0, 0, 0.012), (w - 0.14, d - 0.14, 0.012), cloth(shade(color, 0.6)))
    box((0, 0, 0.016), (w - 0.26, d - 0.26, 0.012), cloth(color))

# ---------- wnętrza ----------
def room(w, d, wall_mat, floor_color, windows, extra=None, H=2.1, win=(0.8, 0.36, 0.62), stained=False):
    """Podłoga i dwie tylne ściany. Punkt (0,0) to tylny (północny) róg pokoju."""
    r = random.Random(w * 10 + d)
    if floor_color:
        n = int(w / 0.25)
        for i in range(n):
            y = 0.0
            while y < d:
                ln = min(d - y, r.uniform(0.7, 1.6))
                box(P(i * w / n + w / n / 2, y + ln / 2, -0.05), (w / n - 0.012, ln - 0.012, 0.1), plank(r.choice([floor_color, shade(floor_color, 0.82), shade(floor_color, 1.14)])), bevel=0.006)
                y += ln
    else:
        box(P(w / 2, d / 2, -0.09), (w, d, 0.1), material("#1c191c", 0.9))
        for i in range(w * 2):
            for j in range(d * 2):
                box(P((i + 0.5) / 2, (j + 0.5) / 2, -0.04), (0.47, 0.47, 0.08), rock(r.choice(["#5c5862", "#6a656c", "#504c56"])), bevel=0.02)
    box(P(w / 2 - 0.12, -0.12, H / 2 - 0.1), (w + 0.24, 0.24, H), wall_mat, bevel=0.01)
    box(P(-0.12, d / 2, H / 2 - 0.1), (0.24, d, H), wall_mat, bevel=0.01)
    t = wood("#32221a")
    for x in range(0, w + 1, 1):
        beam(P(min(x, w - 0.05) + 0.03, 0.03, 0), P(min(x, w - 0.05) + 0.03, 0.03, H - 0.1), 0.09, t)
    for y in range(1, d + 1):
        beam(P(0.03, min(y, d - 0.04), 0), P(0.03, min(y, d - 0.04), H - 0.1), 0.09, t)
    beam(P(0, 0.03, H - 0.16), P(w, 0.03, H - 0.16), 0.11, t); beam(P(0.03, 0, H - 0.16), P(0.03, d, H - 0.16), 0.11, t)
    for side, u in windows:
        if side == "n":
            f = Face("l", 0, -1, w, 0)
        else:
            f = Face("r", -1, 0, 0, d)
        z, ww, wh = win
        if stained:      # witraż: kolorowe, świecące szybki w ostrym łuku
            f.arch(u, z - 0.06, ww + 0.14, wh + 0.14, rock(), 0.012)
            f.arch(u, z, ww, wh, material("#141018", 0.3), 0.02)
            for i in range(3):
                for j in range(int(wh / 0.2) - 1):
                    c = r.choice(["#b0202c", "#2a50a8", "#c89028", "#2c7a50", "#6a2c8a"])
                    f.box(u - ww / 3 + i * ww / 3, z + 0.12 + j * 0.2, ww / 3 - 0.035, 0.165, 0.01, emission(c, 1.1), 0.03, 0.0)
        else:
            f.window(u, z, ww, wh, False, lit=False)
    if extra: extra(w, d)
    # próg i wycieraczka przy wyjściu
    box(P(w / 2, d - 0.16, 0.012), (0.9, 0.3, 0.02), cloth("#4a1c1c"))
    box(P(w / 2, d + 0.03, 0.0), (1.1, 0.1, 0.06), rock(), bevel=0.01)

def banners(w, d):
    for x in (1.2, w - 1.2):
        box(P(x, 0.04, 1.2), (0.5, 0.03, 1.15), cloth("#6e1a20")); beam(P(x - .32, 0.06, 1.8), P(x + .32, 0.06, 1.8), 0.05, iron())
        box(P(x, 0.065, 1.35), (0.18, 0.02, 0.18), gold(), (0, math.pi / 4, 0))

def trophies(w, d):
    box(P(w - 1.0, 0.08, 1.35), (0.9, 0.16, 0.06), plank()); 
    for i in range(4):
        tube(P(w - 1.3 + i * .2, 0.09, 1.38), P(w - 1.3 + i * .2, 0.09, 1.55), 0.05, 0.035, material(["#3a5a48", "#6a3a20", "#2a3a5a", "#5a1c20"][i], 0.2), 10)


# ---------- duże wnętrza ----------
def pillar(h=3.0):
    box((0, 0, 0.09), (0.5, 0.5, 0.18), rock("#55525a"), bevel=0.02)
    tube((0, 0, 0.15), (0, 0, h - 0.2), 0.16, 0.15, stone("#77747c"), 10)
    box((0, 0, h - 0.12), (0.44, 0.44, 0.16), rock(), bevel=0.03)

def post():
    box((0, 0, 0.06), (0.3, 0.3, 0.12), rock(), bevel=0.02)
    beam((0, 0, 0), (0, 0, 2.5), 0.17, wood("#3a281d"))
    for a in (-0.35, 0.35): beam((0, 0, 2.0), (a, 0, 2.45), 0.09, wood("#3a281d"))
    box((0.0, -0.1, 1.5), (0.08, 0.08, 0.18), emission("#ffb040", 2.6))

def stairs():
    """Schody na piętro, wznoszą się wzdłuż ściany północnej."""
    for i in range(9):
        x = -1.1 + i * 0.27; h = (i + 1) * 0.22
        box(P(x, 0, h - 0.04), (0.3, 0.8, 0.08), plank("#5a402e"), bevel=0.01)
        box(P(x, -0.02, (h - 0.08) / 2), (0.27, 0.74, max(0.02, h - 0.08)), wood("#3a281d"), bevel=0.01)
        if i % 2 == 0: beam(P(x, 0.38, h), P(x, 0.38, h + 0.55), 0.05, wood())
    beam(P(-1.1, 0.38, 0.77), P(1.06, 0.38, 2.53), 0.07, plank())

def altar():
    box(P(0, 0, 0.07), (2.0, 1.0, 0.14), rock("#55525a"), bevel=0.02)
    box(P(0, -0.1, 0.45), (1.35, 0.55, 0.62), stone("#77747c"), bevel=0.03)
    box(P(0, -0.1, 0.79), (1.5, 0.65, 0.07), cloth("#d8ccb0"), bevel=0.015)
    box(P(0, 0.2, 0.55), (0.5, 0.03, 0.5), cloth("#6e1a20"))
    for x in (-0.6, -0.45, 0.45, 0.6):
        tube(P(x, -0.1, 0.82), P(x, -0.1, 1.08), 0.022, 0.022, cloth("#c8bc98"), 8)
        ball(P(x, -0.1, 1.13), 0.032, emission("#ffb040", 7), 1, scale=(1, 1, 1.7))
    beam(P(0, -0.2, 0.82), P(0, -0.2, 1.75), 0.08, gold()); beam(P(-0.26, -0.2, 1.48), P(0.26, -0.2, 1.48), 0.08, gold())

def pew():
    for x in (-0.6, 0.6): box(P(x, 0, 0.27), (0.09, 0.4, 0.54), wood("#3a281d"), bevel=0.02)
    box(P(0, 0, 0.27), (1.2, 0.34, 0.07), plank("#4c3222"), bevel=0.012)
    box(P(0, 0.17, 0.5), (1.2, 0.06, 0.3), plank("#4c3222"), bevel=0.012)

def throne():
    box(P(0, 0, 0.06), (1.0, 0.9, 0.12), rock("#55525a"), bevel=0.02)
    box(P(0, 0, 0.36), (0.6, 0.5, 0.14), wood("#3a281d"), bevel=0.02)
    for x in (-0.3, 0.3):
        box(P(x, 0, 0.45), (0.1, 0.55, 0.35), wood("#3a281d"), bevel=0.02)
        ball(P(x, 0.27, 0.68), 0.06, gold())
    box(P(0, -0.26, 0.9), (0.7, 0.1, 1.0), wood("#2c1d14"), bevel=0.03)
    box(P(0, -0.19, 0.85), (0.46, 0.03, 0.75), cloth("#6e1a20"), bevel=0.03)
    box(P(0, 0.02, 0.45), (0.45, 0.44, 0.05), cloth("#6e1a20"), bevel=0.02)

def armor_stand():
    steel, trim, cape = material("#4a4d5c", 0.35, 0.2, 20, 0.15, metal=0.85), gold(), cloth("#7a1e24")
    tube((0, 0, 0), (0, 0, 0.06), 0.2, 0.18, wood(), 10); tube((0, 0, 0), (0, 0, 0.75), 0.035, 0.035, wood(), 8)
    tube((0, 0, 0.56), (0, 0, 0.78), 0.21, 0.13, cape, 10, smooth=False)                      # fartuch z materiału
    tube((0, 0, 0.74), (0, 0, 0.79), 0.15, 0.15, trim, 14)                                    # pas
    tube((0, 0, 0.78), (0, 0, 1.02), 0.13, 0.215, steel, 14); tube((0, 0, 1.02), (0, 0, 1.13), 0.215, 0.09, steel, 14)
    tube((0, 0, 1.12), (0, 0, 1.17), 0.095, 0.105, trim, 12)
    for x in (-1, 1):
        ball((x * 0.25, 0, 1.07), 0.1, steel, 3, scale=(1.05, 1, 0.75)); tube((x * 0.27, 0, 1.0), (x * 0.29, 0, 0.8), 0.055, 0.045, steel, 10)
        tube((x * 0.29, 0, 0.8), (x * 0.24, 0.05, 0.62), 0.055, 0.04, steel, 10); ball((x * 0.23, 0.06, 0.58), 0.045, steel, 2)
    tube((0, 0, 1.16), (0, 0, 1.3), 0.1, 0.115, steel, 14); ball((0, 0, 1.3), 0.115, steel, 3, scale=(1, 1, 0.95))
    box(P(0, 0.1, 1.28), (0.16, 0.05, 0.03), material("#0c0a0c", 0.8)); box(P(0, 0.11, 1.22), (0.02, 0.03, 0.12), trim)
    tube((0, 0, 1.4), (0, -0.1, 1.55), 0.045, 0.02, cape, 8)

def trough():
    box(P(0, 0, 0.2), (1.0, 0.45, 0.4), wood("#3a281d"), bevel=0.02)
    box(P(0, 0, 0.405), (0.88, 0.34, 0.01), material("#1a3040", 0.08, 0.05, 6, 0.1, metal=0.4))
    for x in (-0.35, 0.35): box(P(x, 0, 0.2), (0.07, 0.48, 0.43), iron())

def coal():
    r = random.Random(31)
    for i in range(130):
        a, q = r.uniform(0, 6.28), r.random()
        ball((math.cos(a) * q * 0.45, math.sin(a) * q * 0.4, (1 - q) * 0.3 + 0.03), r.uniform(.04, .09), rock(r.choice(["#17141a", "#201c22"])), 1, 0.3, rng=r)

def kitchen():
    """Regał kuchenny z garnkami i wiszącymi szynkami."""
    box(P(0, 0, 0.35), (1.5, 0.45, 0.7), plank("#4a3022"), bevel=0.02)
    for i in range(5):
        x = -0.55 + i * 0.27
        tube(P(x, 0, 0.7), P(x, 0, 0.86 + (i % 2) * 0.06), 0.09, 0.06, material(["#6a3a28", "#4a4a52", "#8a6a48"][i % 3], 0.5), 12)
    for x in (-0.7, 0.7): beam(P(x, -0.18, 0.7), P(x, -0.18, 1.7), 0.06, wood())
    beam(P(-0.75, -0.18, 1.65), P(0.75, -0.18, 1.65), 0.06, wood())
    for x in (-0.4, 0.05, 0.45):
        beam(P(x, -0.18, 1.65), P(x, -0.18, 1.45), 0.01, iron())
        ball(P(x, -0.18, 1.3), 0.09, cloth("#7a3a2a"), 2, scale=(1, 1, 1.6))

def sconce_banner(f, u, z, color):
    f.box(u, z, 0.5, 1.3, 0.025, cloth(color), 0.06)
    f.box(u, z + 0.68, 0.64, 0.05, 0.05, iron(), 0.07)
    f.box(u, z + 0.15, 0.2, 0.2, 0.02, gold(), 0.09)

def wall_torch(f, u, z=1.45):
    f.box(u, z - 0.14, 0.07, 0.28, 0.07, iron(), 0.06)
    ball(f.p(u, z + 0.1, 0.12), 0.08, emission("#ff8a20", 6), 1, scale=(1, 1, 1.8))

def walls_of(w, d):
    return Face("l", 0, -1, w, 0), Face("r", -1, 0, 0, d)

def deco_hall(banner_color, north, west):
    def extra(w, d):
        n, we = walls_of(w, d)
        for u in north: sconce_banner(n, u, 1.6, banner_color)
        for u in west: sconce_banner(we, u, 1.6, banner_color)
        for u in (0.5, w - 0.5): wall_torch(n, u)
        for u in (d * 0.5, d - 0.6): wall_torch(we, u)
    return extra

def deco_tavern(w, d):
    n, we = walls_of(w, d)
    n.box(2.4, 1.6, 2.6, 0.07, 0.24, plank(), 0.1); n.box(2.4, 2.05, 2.6, 0.07, 0.24, plank(), 0.1)
    r = random.Random(41)
    for z in (1.64, 2.09):
        for i in range(12):
            u = 1.25 + i * 0.21
            tube(n.p(u, z, 0.1), n.p(u, z + r.uniform(.14, .26), 0.1), 0.055, 0.03, material(r.choice(["#3a5a48", "#6a3a20", "#2a3a5a", "#5a1c20"]), 0.2), 10)
    for u in (4.6, d - 1.0): wall_torch(we, u)
    for u in (4.2, 8.3): wall_torch(n, u)
    for u in (2.2, 3.0):     # poroże nad oknami
        for k in (-1, 1):
            beam(we.p(u, 1.95, 0.05), we.p(u + k * 0.3, 2.25, 0.15), 0.035, material("#b0a080", 0.6))
            beam(we.p(u + k * 0.18, 2.13, 0.1), we.p(u + k * 0.14, 2.35, 0.14), 0.025, material("#b0a080", 0.6))

def deco_forge(w, d):
    n, we = walls_of(w, d)
    for f, u0 in ((n, 3.9), (we, 0.6)):
        f.box(u0 + 0.6, 1.55, 1.5, 0.08, 0.08, wood(), 0.06)
        for i in range(6):
            u = u0 + i * 0.24
            f.box(u, 1.3, 0.035, 0.45, 0.04, iron(), 0.11)
            f.box(u, 1.05 + (i % 2) * 0.04, 0.14 if i % 3 else 0.09, 0.09, 0.05, iron(), 0.12)
    wall_torch(n, 6.4); wall_torch(we, 4.6)

def notice_board():
    """Tablica zleceń gildii."""
    for x in (-0.55, 0.55): box(P(x, 0, 0.75), (0.08, 0.08, 1.5), wood(), bevel=0.01)
    box(P(0, 0.02, 0.95), (1.1, 0.05, 0.8), plank("#5a4030"), bevel=0.01)
    box(P(0, 0.02, 1.42), (1.3, 0.16, 0.07), wood("#3a281d"), bevel=0.015)
    r = random.Random(17)
    for i in range(9):
        x, z = -0.4 + (i % 4) * 0.26 + r.uniform(-.03, .03), 0.75 + (i // 4) * 0.2 + r.uniform(-.03, .03)
        box(P(x, 0.055, z), (r.uniform(.14, .2), 0.006, r.uniform(.15, .22)), cloth(r.choice(["#c8b88e", "#b8a67c", "#d2c6a4"])), (0, r.uniform(-.12, .12), 0))
        ball(P(x, 0.065, z + 0.07), 0.014, cloth("#8a1e22"), 1)

def deco_guild(w, d):
    n, we = walls_of(w, d)
    for u in (4.5, 5.6): sconce_banner(n, u, 1.7, "#1e3a3a")
    for u in (2.0, 5.8): sconce_banner(we, u, 1.6, "#1e3a3a")
    n.box(5.05, 1.75, 0.5, 0.6, 0.05, gold(), 0.07); n.box(5.05, 1.75, 0.38, 0.46, 0.05, cloth("#5a1e22"), 0.09)
    for u in (2.6, 8.5): wall_torch(n, u)
    for u in (4.0, 7.4): wall_torch(we, u)

ROOMS = {
    "pokoj_gildia": lambda: room(9, 8, plaster("#6f6658"), "#3e2a1c", [("w", 0.9), ("w", 4.9)], deco_guild, H=2.9, win=(0.9, 0.5, 1.0)),
    "pokoj_pokoik": lambda: room(4, 4, plaster("#7d6650"), "#4c3424", [("n", 1.1), ("w", 3.0)]),
    "pokoj_dom": lambda: room(4, 4, plaster("#8a7c68"), "#4c3424", [("n", 3.2), ("w", 2.4)]),
    "pokoj_karczma": lambda: room(9, 8, plaster("#86684c"), "#46301f", [("n", 6.9), ("n", 8.3), ("w", 1.2), ("w", 3.9), ("w", 5.9)], deco_tavern, H=2.7, win=(0.9, 0.46, 0.8)),
    "pokoj_kuznia": lambda: room(7, 6, stone("#514c54"), None, [("w", 3.2)], deco_forge, H=2.5),
    "pokoj_ratusz": lambda: room(10, 9, stone("#5b5962"), None, [("n", 2.0), ("n", 8.0), ("w", 1.6), ("w", 4.5), ("w", 7.4)],
                                 deco_hall("#6e1a20", (3.5, 6.5), (3.0, 6.0)), H=3.2, win=(0.8, 0.55, 1.5)),
    "pokoj_katedra": lambda: room(10, 12, stone("#56545f"), None, [("n", 2.0), ("n", 5.0), ("n", 8.0), ("w", 2.0), ("w", 4.6), ("w", 7.2), ("w", 9.8)],
                                  None, H=3.6, win=(0.7, 0.7, 2.1), stained=True),
    "pokoj_warownia": lambda: room(9, 9, stone("#4e4a50"), None, [("w", 2.4), ("w", 6.4)],
                                   deco_hall("#22304e", (1.8, 4.5, 7.2), (4.4,)), H=3.1, win=(1.1, 0.3, 0.9)),
}

BUILD = {
    "dom_czerwony": lambda: house(3, 3, "x", "#57262a", "#97866e", "l", 3),
    "dom_niebieski": lambda: house(3, 3, "y", "#2c3a50", "#8f8880", "r", 5),
    "dom_zielony": lambda: house(3, 3, "x", "#2f4034", "#8c8068", "l", 8),
    "dom_fioletowy": lambda: house(3, 3, "y", "#3f2e48", "#988674", "l", 11),
    "karczma": karczma, "ratusz": ratusz, "kuznia": kuznia,
    "beczka": lambda: barrel(0, 0, 0, 1.15),
    "beczki": lambda: (barrel(-0.17, -0.1), barrel(0.18, 0.08, 0, 1.08)),
    "skrzynie": lambda: (crate(-0.12, -0.16, 0, 0.42, 0.15), crate(0.24, 0.2, 0, 0.32, -0.2), crate(-0.12, -0.16, 0.42, 0.28, 0.5)),
    "brama": gate, "drogowskaz": signpost,
    "drzewo_1": lambda: dead_tree(1, 0.85), "drzewo_2": lambda: dead_tree(7, 0.74), "drzewo_3": lambda: dead_tree(12, 0.8),
    "drzewo_4": lambda: leafy_tree(3, 1.05, GREEN), "drzewo_5": lambda: leafy_tree(8, 0.92, LIME, 0.56), "drzewo_6": lambda: leafy_tree(5, 0.95, PINK),
    "sosna": pine, "kamien": rubble, "krzak": bush,
    "kwiaty_1": lambda: flowers(1, "#8a2430"), "kwiaty_2": lambda: flowers(2, "#8a86b0"),
    "latarnia": lamp, "lawka": bench, "plot_x": lambda: fence("x"), "plot_y": lambda: fence("y"),
    "siano": hay, "stragan_czerwony": lambda: stall("#6e2226"), "stragan_niebieski": lambda: stall("#26405a"), "studnia": well,
    "lozko": bed, "stol": lambda: table(), "stol_dlugi": lambda: table(2.2, 0.7), "stolek": stool, "regal": shelf,
    "kufer": chest, "kominek": fireplace, "lada": counter, "stojak_beczek": rack, "palenisko": forge,
    "bron": weapons, "kowadlo": lambda: anvil(0, 0), "swiecznik": candelabra,
    "dywan": lambda: rug(1.8, 1.3, "#5a1e22"), "chodnik": lambda: rug(1.1, 3.6, "#4a1a30"),
    "chodnik_dlugi": lambda: rug(1.2, 7.4, "#5a1620"), "filar": lambda: pillar(3.0), "slup": post, "schody": stairs,
    "oltarz": altar, "lawa": pew, "tron": throne, "zbroja": armor_stand, "koryto": trough, "wegiel": coal, "kuchnia": kitchen, "tablica": notice_board,
}
BUILD.update(ROOMS)

FURNITURE = ["lozko", "stol", "stol_dlugi", "stolek", "regal", "kufer", "kominek", "lada", "stojak_beczek", "palenisko", "bron", "kowadlo",
             "swiecznik", "dywan", "chodnik", "chodnik_dlugi", "filar", "slup", "schody", "oltarz", "lawa", "tron", "zbroja", "koryto", "wegiel", "kuchnia", "tablica", "szafka", "zyrandol", "krzeslo", "warsztat"]
SNOWY = ["sosna_snieg", "sosna_snieg_2"]

def render(name, out):
    reset(24 if name in ROOMS or name in ("karczma", "ratusz", "kuznia") or name.startswith("dom_") else 16)
    BUILD[name]()
    s = bpy.context.scene
    interior = name in ROOMS
    lights(2.3 if interior else 3.3, 0.9 if interior else 0.7)
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co
    co.rotation_euler = (math.radians(60), 0, math.radians(45))
    bpy.context.view_layer.update()
    R = co.rotation_euler.to_matrix(); Ri = R.transposed()
    pts = [Ri @ (o.matrix_world @ v.co) for o in s.collection.objects if o.type == "MESH" for v in o.data.vertices]
    ground = None if interior or name in ("dywan", "chodnik", "chodnik_dlugi", "dywan_dwor", "zyrandol") else box((0, 0, -0.02), (60, 60, 0.04), material("#808080"))     # zbiera cień
    pad = 0.06
    minx = min(p.x for p in pts) - pad; maxx = max(p.x for p in pts) + pad
    miny = min(p.y for p in pts) - pad; maxy = max(p.y for p in pts) + pad
    if ground:               # cały cień mieści się w obrazku
        far = [Ri @ shade_reach(o.matrix_world @ v.co) for o in s.collection.objects if o.type == "MESH" and o != ground for v in o.data.vertices]
        minx = min(minx, min(p.x for p in far) - 0.12); maxx = max(maxx, max(p.x for p in far) + 0.12); miny = min(miny, min(p.y for p in far) - 0.1)
    W = int(math.ceil((maxx - minx) * PPU)); H = int(math.ceil((maxy - miny) * PPU))
    maxx = minx + W / PPU; miny = maxy - H / PPU
    s.render.resolution_x = W; s.render.resolution_y = H
    cam.sensor_fit = "HORIZONTAL" if W >= H else "VERTICAL"
    cam.ortho_scale = max(W, H) / PPU
    co.location = R @ Vector(((minx + maxx) / 2, (miny + maxy) / 2, 30))
    golden(os.path.join(out, name + ".png"), ground, interior or name in FURNITURE, name in SNOWY,
           0.4 if name.startswith(("drzewo", "sosna")) else 0.62)      # w lesie cienie nakładają się na siebie
    # piksel, w który rzutuje się punkt (0,0,0)
    json.dump({"origin": [-minx * PPU, maxy * PPU], "size": [W, H]}, open(os.path.join(out, name + ".json"), "w"))

if __name__ == "__main__":
    import kit
    BUILD.update({n: f for n, f in kit.BUILD_TOWN.items()})
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    for n in sys.argv[2:] or BUILD:
        render(n, out); print("gotowe", n, flush=True)
