"""Budynki i rekwizyty dużej mapy (port, twierdza, opactwo, dzicz).

Użycie: python world.py KATALOG_ROBOCZY [nazwy...]      renderuje
        python world.py --install KATALOG_ROBOCZY        przenosi do assets/world
"""
import glob, json, math, os, random, sys
import bpy
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from common import *
import scenery
from scenery import (P, Face, anvil, barrel, chimney, cloth, crate, glass, gold, iron, plank, plaster, quoins, rock,
                     roof, stone, timber, walls, wood)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

def crenels(x0, y0, x1, y1, z, mat, step=0.36, w=0.2, h=0.2):
    """Blanki na obwodzie prostokąta."""
    for a0, a1, fixed, along_x in ((x0, x1, y0, True), (x0, x1, y1, True), (y0, y1, x0, False), (y0, y1, x1, False)):
        n = max(1, round((a1 - a0) / step))
        for i in range(0 if along_x else 1, n + 1 if along_x else n):   # rogi tylko raz
            a = a0 + (a1 - a0) * i / n
            box(P(*((a, fixed) if along_x else (fixed, a)), z + h / 2), (w, w, h), mat, bevel=0.015)

def spire(x, y, half, z, height, color):
    apex = P(x, y, z + height)
    cs = [P(x + a * half, y + b * half, z) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for i in range(4):
        mesh([cs[i], cs[(i + 1) % 4], apex], [(0, 1, 2)], material(color, 0.6, 0.3, 14, 0.4))
        beam(cs[i], apex, 0.035, iron())
    tube(apex, apex + Vector((0, 0, 0.36)), 0.025, 0.006, iron())

def cross(x, y, z, h, mat, w=0.08):
    box(P(x, y, z + h / 2), (w, w, h), mat, bevel=0.012)
    box(P(x, y, z + h * 0.68), (h * 0.55, w * 1.08, w), mat, bevel=0.012)

def boulder(x, y, z, r, scale, seed, color="#5c5a64", jitter=0.13):
    return ball(P(x, y, z), r, rock(color), 2, jitter, scale, random.Random(seed))

# ---------- port ----------
def hut(axis, side, color, seed):
    h = 1.36; x0 = y0 = -h; x1 = y1 = h
    walls(x0 + 0.04, y0 + 0.04, x1 - 0.04, y1 - 0.04, 0, 0.2, stone("#565558"))
    faces = walls(x0, y0, x1, y1, 0.2, 1.6, wood("#4c4238"))
    r = random.Random(seed)
    for f in faces:
        n = 17
        for i in range(n):
            f.box(f.L * (i + 0.5) / n, 0.9, f.L / n - 0.012, 1.4, 0.03,
                  plank(r.choice(["#5b5046", "#4b4540", "#655544", "#50483f"])), 0.012, 0.004)
        for u in (0.05, f.L - 0.05): f.box(u, 0.8, 0.12, 1.6, 0.12, wood("#33291f"), 0.02)
        f.box(f.L / 2, 1.56, f.L, 0.1, 0.07, wood("#33291f"), 0.02)
    front, other = faces if side == "l" else faces[::-1]
    front.door(front.L / 2)
    for u in (0.42, front.L - 0.42): front.window(u, 0.5, 0.28, 0.42, False)
    for u in (0.75, other.L - 0.75): other.window(u, 0.5, 0.32, 0.42, True, lit=u < 1)
    roof(x0, y0, x1, y1, 1.6, 1.4, axis, color, 0.2, seed, plank("#4b4540"), 0.13)
    g = Face("r" if axis == "x" else "l", x0, y0, x1, y1)
    g.window(g.L / 2, 1.9, 0.26, 0.4, False)
    # koło ratunkowe z liny i wiosła przy ścianie
    for i in range(14):
        a, b = 2 * math.pi * i / 14, 2 * math.pi * (i + 1) / 14
        tube(other.p(other.L / 2 + math.cos(a) * 0.17, 0.76 + math.sin(a) * 0.17, 0.07),
             other.p(other.L / 2 + math.cos(b) * 0.17, 0.76 + math.sin(b) * 0.17, 0.07), 0.04, 0.04, cloth("#9a8a68"), 7)
    for u in (0.16, 0.26):
        other.beam((u, 0.02), (u + 0.12, 1.25), 0.035, plank("#7a6448"), 0.12)
    if axis == "x": chimney(-0.5, 0.4, 1.9, 3.2, 0.28)
    else: chimney(0.4, -0.5, 1.9, 3.2, 0.28)

def lighthouse():
    box(P(0, 0, 0.12), (1.9, 1.9, 0.24), rock("#5b5960"), bevel=0.04)
    n = 9
    for i in range(n):
        z0 = 0.24 + i * 0.42; ra = 0.8 - 0.035 * i
        tube(P(0, 0, z0), P(0, 0, z0 + 0.42), ra, ra - 0.035,
             material("#7d3a34" if i % 3 == 1 else "#8b8780", 0.92, 0.3, 9, 0.5, bricks=(0.34, 0.14)), 28, smooth=False)
    z = 0.24 + n * 0.42
    tube(P(0, 0, z), P(0, 0, z + 0.12), 0.68, 0.72, rock(), 28, smooth=False)
    for i in range(16):
        a = math.tau * i / 16; b = math.tau * (i + 1) / 16
        p = lambda t, h: P(math.cos(t) * 0.66, math.sin(t) * 0.66, z + h)
        beam(p(a, 0.1), p(a, 0.42), 0.03, iron()); beam(p(a, 0.42), p(b, 0.42), 0.03, iron())
    tube(P(0, 0, z + 0.12), P(0, 0, z + 0.75), 0.36, 0.36, emission("#ffb84a", 2.6), 12, smooth=False)
    for i in range(8):
        a = math.tau * i / 8
        beam(P(math.cos(a) * 0.38, math.sin(a) * 0.38, z + 0.1), P(math.cos(a) * 0.38, math.sin(a) * 0.38, z + 0.78), 0.04, iron())
    tube(P(0, 0, z + 0.75), P(0, 0, z + 1.35), 0.52, 0.01, material("#2b3442", 0.6, 0.3, 14, 0.4), 16, smooth=False)
    tube(P(0, 0, z + 1.3), P(0, 0, z + 1.7), 0.02, 0.005, iron())
    f = Face("l", -0.75, -0.75, 0.75, 0.72)
    f.box(0.75, 0.5, 0.62, 1.0, 0.22, stone("#77747c"), 0.0); f.arch(0.75, 0.24, 0.42, 0.72, plank("#46301f"), 0.12)
    for h in (1.9, 3.0): f.window(0.75, h, 0.2, 0.36, False)

def pier():
    r = random.Random(3)
    for i in range(6):
        box(P((i + 0.5) / 6 - 0.5, r.uniform(-.02, .02), 0.03), (0.155, 1.04, 0.06), plank(r.choice(["#5b4a3a", "#4f4338", "#665240"])), bevel=0.008)
    for y in (-0.5, 0.5):
        tube(P(-0.42, y, -0.05), P(-0.42, y, 0.24), 0.06, 0.055, wood("#33291f"), 9)

def boat():
    secs = []
    n = 12
    for i in range(n + 1):
        t = i / n * 2 - 1
        w = 0.42 * (1 - abs(t) ** 2.4) + 0.01; lift = 0.16 * t * t
        secs.append([P(t * 1.15, s * w * k, z + lift) for s, k, z in ((-1, 1, .42), (-1, .82, .16), (0, 0, .02), (1, .82, .16), (1, 1, .42))])
    vs = [v for s in secs for v in s]; fs = []
    for i in range(n):
        for k in range(4): fs.append((i * 5 + k, i * 5 + k + 1, i * 5 + k + 6, i * 5 + k + 5))
    mesh(vs, fs, plank("#5d4330"))
    for k in (0, 4):
        for i in range(n): beam(secs[i][k], secs[i + 1][k], 0.05, wood("#33251a"))
    for x in (-0.45, 0.1, 0.6): box(P(x, 0, 0.32), (0.16, 0.7, 0.04), plank("#6d523a"))
    for s in (-1, 1): beam(P(-0.5, s * 0.1, 0.38), P(0.95, s * 0.3, 0.46), 0.035, plank("#83694a"))
    crate(-0.72, 0, 0.16, 0.24, 0.3)

def nets():
    for x in (-0.6, 0.6): tube(P(x, 0, 0), P(x, 0, 1.15), 0.045, 0.035, wood("#3a2e24"), 8)
    beam(P(-0.68, 0, 1.08), P(0.68, 0, 1.08), 0.05, wood("#3a2e24"))
    def q(u, v): return P(-0.56 + 1.12 * u, 0.12 * math.sin(v * 3), 1.06 - 0.86 * v - 0.14 * math.sin(u * math.pi) * v)
    rope = cloth("#8c8468")
    for i in range(13):
        for k in range(8):
            a, b = i / 12, k / 8
            beam(q(a, b), q(a, b + 1 / 8), 0.011, rope, bevel=0)
            if i < 12: beam(q(a, b + 1 / 8), q(a + 1 / 12, b + 1 / 8), 0.011, rope, bevel=0)
    for u in (0.2, 0.5, 0.85): ball(q(u, 1), 0.045, cloth("#7a3028"))

# ---------- twierdza ----------
SLATE = "#69737f"

def stone_house(axis, side, seed):
    x0 = y0 = -1.45; x1 = y1 = 1.45
    l, r = walls(x0, y0, x1, y1, 0, 1.55, stone("#63616a"))
    quoins(x0, y0, x1, y1, 0, 1.55, seed)
    front, other = (l, r) if side == "l" else (r, l)
    front.door(front.L / 2, 0.62, 1.14)
    for u in (0.5, front.L - 0.5): front.window(u, 0.6, 0.26, 0.46, True)
    for u in (0.75, other.L - 0.75): other.window(u, 0.6, 0.26, 0.46, True, lit=u > 1)
    for f in (l, r): f.box(f.L / 2, 1.52, f.L + 0.06, 0.1, 0.08, wood("#2c211a"), 0.01)
    roof(x0, y0, x1, y1, 1.55, 1.45, axis, SLATE, 0.24, seed, stone("#63616a"), 0.13)
    g = Face("r" if axis == "x" else "l", x0, y0, x1, y1)
    g.window(g.L / 2, 1.9, 0.24, 0.44, False)
    if axis == "x": chimney(-0.7, 0.6, 1.8, 3.3, 0.36)
    else: chimney(0.6, -0.7, 1.8, 3.3, 0.36)

def keep():
    st = stone("#5d5b65"); x0 = y0 = -1.9; x1 = y1 = 1.9
    l, r = walls(x0, y0, x1, y1, 0, 3.1, st)
    for f in (l, r):
        f.box(f.L / 2, 0.16, f.L + 0.1, 0.32, 0.12, rock("#4d4a52"))
        f.box(f.L / 2, 3.08, f.L + 0.16, 0.14, 0.16, rock())
        for u in (0.95, 1.9, 2.85): f.window(u, 1.95, 0.26, 0.66, False)
    for u in (1.0, 2.8): r.window(u, 0.7, 0.24, 0.62, False)
    l.door(1.9, 0.95, 1.4)
    for u in (1.12, 2.68):
        l.box(u, 1.25, 0.32, 1.15, 0.03, cloth("#1f3350"), 0.12); l.box(u, 1.84, 0.42, 0.05, 0.05, iron(), 0.13)
        l.box(u, 1.38, 0.13, 0.13, 0.02, gold(), 0.15)
    crenels(x0, y0, x1, y1, 3.14, rock("#6a6871"))
    box(P(0, 0, 3.1), (3.7, 3.7, 0.06), rock("#4b4a55"))
    for x, y in ((x0, y0), (x1, y0), (x0, y1), (x1, y1)):
        walls(x - 0.36, y - 0.36, x + 0.36, y + 0.36, 0, 3.75, st)
        box(P(x, y, 3.78), (0.86, 0.86, 0.1), rock(), bevel=0.02)
        spire(x, y, 0.44, 3.83, 1.15, SLATE)
    T = walls(-0.75, -0.95, 0.75, 0.55, 3.1, 4.7, stone("#66646e"))
    for f in T: f.window(0.75, 3.85, 0.3, 0.5, False)
    crenels(-0.75, -0.95, 0.75, 0.55, 4.7, rock("#6a6871"), 0.37)
    tube(P(0, -0.2, 4.7), P(0, -0.2, 6.2), 0.035, 0.02, iron())
    mesh([P(0, -0.2, 6.15), P(0.75, -0.2, 6.0), P(0.6, -0.2, 5.82), P(0.78, -0.2, 5.62), P(0, -0.2, 5.6)], [(0, 1, 2, 3, 4)], cloth("#26406a"))

def tower():
    h = 0.62
    l, r = walls(-h, -h, h, h, 0, 2.7, stone("#5a5862"))
    quoins(-h, -h, h, h, 0, 2.7, 4)
    for f in (l, r):
        f.box(h, 0.13, 2 * h + 0.1, 0.26, 0.1, rock("#4d4a52")); f.window(h, 1.7, 0.2, 0.5, False)
        f.box(h, 2.7, 2 * h + 0.14, 0.12, 0.14, rock())
    box(P(0, 0, 2.7), (1.24, 1.24, 0.06), rock("#4b4a55"))
    crenels(-h, -h, h, h, 2.75, rock("#6a6871"), 0.41)
    spire(0, 0, 0.5, 2.78, 1.1, SLATE)

def wall(axis):
    m = material("#5d5b65", 0.92, 0.3, 9, 0.5, bricks=(0.25, 0.15)); top = rock("#6a6871")
    def q(t, o, z): return P(t, o, z) if axis == "x" else P(o, t, z)
    def s(a, b, c): return (a, b, c) if axis == "x" else (b, a, c)
    box(q(0, 0, 0.75), s(1.0, 0.34, 1.5), m)
    box(q(0, 0, 0.1), s(0.998, 0.44, 0.2), rock("#4d4a52"))
    box(q(0, 0, 1.52), s(0.998, 0.44, 0.08), top)
    for t in (-0.25, 0.25): box(q(t, 0.12, 1.67), s(0.27, 0.16, 0.24), top, bevel=0.015)

def gate_arch():
    m = stone("#5d5b65")
    box(P(0, 0, 2.05), (2.0, 0.6, 0.7), m)
    box(P(0, 0, 2.42), (2.0, 0.72, 0.1), rock())
    for i in range(5): box(P(-0.8 + i * 0.4, 0.26, 2.57), (0.22, 0.18, 0.22), rock("#6a6871"), bevel=0.015)
    for i in range(9): beam(P(-0.88 + i * 0.22, 0.1, 1.42), P(-0.88 + i * 0.22, 0.1, 1.75), 0.05, iron())
    beam(P(-1, 0.1, 1.6), P(1, 0.1, 1.6), 0.05, iron())
    for i in range(9): tube(P(-0.88 + i * 0.22, 0.1, 1.42), P(-0.88 + i * 0.22, 0.1, 1.3), 0.03, 0.002, iron(), 4)
    box(P(0, 0.32, 2.05), (0.5, 0.03, 0.6), cloth("#1f3350")); box(P(0, 0.34, 2.1), (0.16, 0.02, 0.16), gold())

def portcullis():
    """Opuszczona krata w bramie zamku (mur wzdłuż osi x). Gra podnosi ją po wpuszczeniu gracza."""
    for i in range(9):
        x = -0.96 + i * 0.24
        beam(P(x, 0, 0.1), P(x, 0, 1.75), 0.055, iron()); tube(P(x, 0, 0.12), P(x, 0, 0), 0.035, 0.002, iron(), 4)
    for z in (0.3, 0.72, 1.14, 1.56): beam(P(-1.05, 0.02, z), P(1.05, 0.02, z), 0.06, iron())
    for i in range(1, 9, 2):
        for z in (0.3, 0.72, 1.14, 1.56): ball(P(-0.96 + i * 0.24, 0.05, z), 0.04, gold())

def gate_post():
    """Słup bramy miejskiej z otwartym skrzydłem; brama to dwa takie słupy."""
    box(P(0, 0, 0.8), (0.42, 0.42, 1.6), stone("#605d66"), bevel=0.02)
    box(P(0, 0, 1.66), (0.54, 0.54, 0.14), rock(), bevel=0.03)
    tube(P(0, 0, 1.73), P(0, 0, 2.2), 0.24, 0.005, material("#2b3442", 0.6, 0.3, 14, 0.4), 4, smooth=False)
    ball(P(0.24, 0, 1.32), 0.075, emission("#ff9a30", 2.5))
    for i in range(7):
        t = 0.22 + 0.86 * (i + 0.5) / 7; h = 1.28 - 0.28 * abs(t - 0.22)
        beam(P(t, 0, 0.05), P(t, 0, h), 0.04, iron()); tube(P(t, 0, h), P(t, 0, h + 0.12), 0.035, 0.002, iron(), 4)
    for z in (0.2, 0.82): beam(P(0.2, 0, z), P(1.08, 0, z), 0.05, iron())

def mine():
    r = random.Random(5)
    for x, y, z, s in ((-0.75, -0.5, 0.6, 1.0), (0.6, -0.6, 0.8, 1.15), (0, -0.9, 1.5, 1.05), (-1.0, 0.35, 0.3, 0.75), (1.05, 0.3, 0.35, 0.8), (0, -0.2, 1.35, 0.85)):
        boulder(x, y, z, s, (1, 0.9, 1.05), r.random(), "#565560")
    box(P(0, 0.62, 0.62), (0.94, 0.5, 1.24), material("#08070a", 0.95, 0.1))
    for x in (-0.52, 0.52): box(P(x, 0.95, 0.65), (0.15, 0.15, 1.3), wood("#4a3626"), bevel=0.015)
    box(P(0, 0.95, 1.36), (1.4, 0.18, 0.17), wood("#4a3626"), bevel=0.015)
    for y in (0.95, 1.2, 1.45): box(P(0, y, 0.02), (0.62, 0.09, 0.04), wood())
    for x in (-0.2, 0.2): beam(P(x, 0.7, 0.06), P(x, 1.6, 0.06), 0.035, iron())
    box(P(0, 1.3, 0.3), (0.5, 0.56, 0.32), plank("#54402f"), bevel=0.02)
    for i in range(10): boulder(r.uniform(-.16, .16), 1.3 + r.uniform(-.18, .18), 0.47, 0.09, (1, 1, 1), i, "#7a5a3a", 0.25)
    ball(P(0.62, 1.05, 1.08), 0.07, emission("#ff9a30", 2.5))

# ---------- opactwo ----------
def stained(f, u, z, w, h, color="#7a6ae0"):
    f.arch(u, z - 0.05, w + 0.13, h + 0.13, rock("#8a858c"), 0.012)
    f.arch(u, z, w, h, emission(color, 0.95), 0.024)
    f.box(u, z + h * 0.45, 0.03, h * 0.9, 0.02, iron(), 0.035)
    for k in (0.2, 0.4, 0.6): f.box(u, z + h * k, w, 0.022, 0.02, iron(), 0.035)

def cathedral():
    st = stone("#625f6b"); dark = "#2a2d3a"
    # nawy boczne
    l, r = walls(-2.2, -2.4, 2.2, 1.9, 0, 1.5, st)
    for i in range(4):
        u = 0.6 + i * 1.0
        stained(r, u, 0.42, 0.34, 0.86, "#c8783a" if i % 2 else "#6a78d8")
    for i in range(5):
        u = 0.12 + i * 1.0
        r.box(u, 0.85, 0.2, 1.7, 0.4, stone("#74717c"), 0.12, 0.02); r.box(u, 1.75, 0.16, 0.22, 0.26, rock(), 0.08, 0.02)
        tube(r.p(u, 1.84, 0.12), r.p(u, 2.2, 0.12), 0.08, 0.004, rock(), 4, smooth=False)
        beam(r.p(u, 1.66, 0.1), P(1.2, -2.4 + u, 2.5), 0.09, rock(), 0.14)
    for sg in (-1, 1):
        mesh([P(sg * 2.36, -2.45, 1.46), P(sg * 2.36, 1.95, 1.46), P(sg * 1.2, 1.95, 2.1), P(sg * 1.2, -2.45, 2.1)], [(0, 1, 2, 3)],
             material(dark, 0.7, 0.3, 14, 0.5, bricks=(0.2, 0.14)))
    # nawa główna
    L, R = walls(-1.2, -2.4, 1.2, 2.2, 0, 3.0, st)
    for i in range(4): stained(R, 0.6 + i * 1.0, 2.18, 0.26, 0.6, "#e0a050")
    roof(-1.2, -2.4, 1.2, 2.2, 3.0, 1.75, "y", dark, 0.16, 21, st, 0.13)
    L.door(1.2, 0.92, 1.5)
    L.arch(1.2, 0, 1.3, 1.95, rock("#85808a"), 0.008)
    # rozeta
    c = 2.62
    tube(L.p(1.2, c, -0.02), L.p(1.2, c, 0.06), 0.52, 0.52, rock("#8a858c"), 32, smooth=False)
    for i in range(12):
        a, b = math.tau * i / 12, math.tau * (i + 1) / 12
        mesh([L.p(1.2, c, 0.075)] + [L.p(1.2 + math.cos(t) * 0.44, c + math.sin(t) * 0.44, 0.075) for t in (a, (a + b) / 2, b)],
             [(0, 1, 2, 3)], emission(["#b04050", "#5a6ad8", "#d89a40"][i % 3], 1.0))
        L.beam((1.2, c), (1.2 + math.cos(a) * 0.45, c + math.sin(a) * 0.45), 0.03, iron(), 0.09)
    L.window(1.2, 3.42, 0.24, 0.5, False)
    # dwie wieże
    for x in (-1.75, 1.75):
        a = walls(x - 0.55, 1.3, x + 0.55, 2.4, 0, 4.6, stone("#6a6772"))
        quoins(x - 0.55, 1.3, x + 0.55, 2.4, 0, 4.6, 9)
        for f in a:
            f.window(0.55, 0.6, 0.24, 0.7, False); stained(f, 0.55, 1.95, 0.28, 0.8); f.window(0.55, 3.5, 0.42, 0.8, False)
            for z in (1.6, 3.15, 4.6): f.box(0.55, z, 1.2, 0.1, 0.1, rock())
        for dx, dy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            tube(P(x + dx * 0.5, 1.85 + dy * 0.5, 4.6), P(x + dx * 0.5, 1.85 + dy * 0.5, 5.25), 0.1, 0.004, rock(), 4, smooth=False)
        spire(x, 1.85, 0.52, 4.62, 2.3, dark)
    cross(0, 2.3, 4.7, 0.6, iron(), 0.06)

def crypt():
    l, r = walls(-0.85, -0.85, 0.85, 0.85, 0.12, 1.15, stone("#65626c"))
    box(P(0, 0, 0.08), (2.0, 2.0, 0.16), rock("#55525a"), bevel=0.03)
    quoins(-0.85, -0.85, 0.85, 0.85, 0.14, 1.1, 5)
    l.arch(0.85, 0.12, 0.66, 0.98, rock("#85808a"), 0.012); l.arch(0.85, 0.12, 0.5, 0.86, material("#0b0a0e", 0.9, 0.1), 0.02)
    for i in range(5): l.box(0.65 + i * 0.1, 0.48, 0.025, 0.7, 0.02, iron(), 0.04)
    stained(r, 0.85, 0.42, 0.24, 0.5, "#58b088")
    roof(-0.85, -0.85, 0.85, 0.85, 1.15, 0.8, "y", "#4c4a56", 0.14, 6, stone("#65626c"), 0.16)
    cross(0, 0.95, 1.95, 0.5, rock("#8a858c"), 0.08)

def grave(kind):
    r = random.Random(kind); m = rock("#77747e")
    ball(P(0, 0.34, 0), 0.3, material("#3a2f26", 0.95, 0.4, 12, 0.6), 3, 0.04, (0.7, 1.25, 0.32), r)
    if kind == 0:
        box(P(0, -0.12, 0.3), (0.4, 0.12, 0.6), m, (0.1, 0.05, 0), 0.02)
        tube(P(0, -0.2, 0.58), P(0, -0.06, 0.6), 0.2, 0.2, m, 18, smooth=False)
        box(P(0, -0.04, 0.42), (0.2, 0.02, 0.03), rock("#3c3a42")); box(P(0, -0.04, 0.34), (0.24, 0.02, 0.03), rock("#3c3a42"))
    elif kind == 1:
        box(P(0, -0.12, 0.06), (0.36, 0.26, 0.12), m, bevel=0.02); cross(0, -0.12, 0.1, 0.78, m, 0.1)
    else:
        for x, h in ((-0.32, 0.42), (0.34, 0.6)):
            box(P(x, -0.12, h / 2), (0.3, 0.1, h), rock("#6a6770"), (0.12, r.uniform(-.16, .16), 0), 0.03)

def monument():
    for i in range(3): box(P(0, 0, 0.08 + i * 0.15), (1.3 - i * 0.34, 1.3 - i * 0.34, 0.16), rock("#605d66"), bevel=0.02)
    cross(0, 0, 0.5, 1.75, rock("#85828c"), 0.2)
    for i in range(16):
        a, b = math.tau * i / 16, math.tau * (i + 1) / 16
        beam(P(math.cos(a) * 0.34, 0, 1.69 + math.sin(a) * 0.34), P(math.cos(b) * 0.34, 0, 1.69 + math.sin(b) * 0.34), 0.08, rock("#85828c"))
    for x in (-0.4, 0.4): tube(P(x, 0.4, 0.16), P(x, 0.4, 0.3), 0.04, 0.035, cloth("#d8ccb0"), 8); ball(P(x, 0.4, 0.35), 0.045, emission("#ffa040", 2.4))

# ---------- dzicz ----------
def ruin():
    r = random.Random(17); n = 8; h = 1.3
    def height(x, y):
        k = (-(x + y) / (2 * h) + 1) / 2       # wyższe z tyłu, niższe z przodu
        return max(0.18, 0.25 + 2.5 * k ** 1.4 + r.uniform(-.35, .35))
    for i in range(n):
        t = -h + 2 * h * (i + 0.5) / n; w = 2 * h / n
        for x, y in ((t, -h), (-h, t), (t, h), (h, t)):
            if y == h and i in (3, 4): continue
            z = height(x, y)
            box(P(x, y, z / 2), (w + 0.02 if abs(y) == h else 0.34, w + 0.02 if abs(x) == h else 0.34, z), stone("#5f5c66"), bevel=0.012)
            if r.random() < 0.6: boulder(x, y, z, 0.13, (1, 1, 0.7), i, "#74717c", 0.2)
    for i in range(26):
        a = r.random() * 6.28; d = r.uniform(0.3, 1.75)
        boulder(math.cos(a) * d, math.sin(a) * d, 0.02, r.uniform(0.06, 0.17), (1, 1, 0.7), i, "#605c66", 0.22)
    beam(P(-1, -0.9, 0.1), P(0.6, 0.3, 1.0), 0.13, wood("#33271e"))

def menhir(seed):
    r = random.Random(seed); h = 1.5 + r.uniform(-.2, .25); n = 7; vs = []
    lean = r.uniform(-.12, .12)
    for k in range(5):
        t = k / 4; w = (0.34 - 0.13 * t * t) * (1 if k < 4 else 0.62)
        for i in range(n):
            a = math.tau * i / n; q = 1 + r.uniform(-.12, .12)
            vs.append(P(math.cos(a) * w * q + lean * t, math.sin(a) * w * 0.75 * q, h * t))
    fs = [(k * n + i, k * n + (i + 1) % n, (k + 1) * n + (i + 1) % n, (k + 1) * n + i) for k in range(4) for i in range(n)]
    mesh(vs, fs + [tuple(range(4 * n, 5 * n))], rock("#66646f"))
    glow = emission("#5ad8c8", 1.5)
    for a, b in (((-.07, .62), (.07, .8)), ((.07, .8), (-.05, .98)), ((0, .55), (0, 1.05)), ((-.08, .5), (.06, .42))):
        beam(P(a[0] + lean * .5, 0.3, a[1]), P(b[0] + lean * .5, 0.27, b[1]), 0.026, glow)
    for i in range(4): boulder(r.uniform(-.4, .4), r.uniform(.1, .4), 0.02, 0.08, (1, 1, .7), i, "#5c5a64", 0.2)

def campfire():
    r = random.Random(6)
    for i in range(10):
        a = math.tau * i / 10; boulder(math.cos(a) * 0.32, math.sin(a) * 0.32, 0.05, 0.095, (1, 1, .8), i, "#5c5a64", 0.18)
    for i in range(5):
        a = math.tau * i / 5; beam(P(math.cos(a) * 0.24, math.sin(a) * 0.24, 0.04), P(0, 0, 0.3), 0.07, wood("#2a1c14"))
    for i in range(12):
        x, y, h = r.uniform(-.13, .13), r.uniform(-.13, .13), r.uniform(0.25, 0.62)
        d = P(0.05, -0.05) ; p = P(x, y, 0.1)
        mesh([p - d, p + d, p + Vector((r.uniform(-.05, .05), 0, h))], [(0, 1, 2)], emission(r.choice(["#ff7a18", "#ffb030", "#ff4a0a"]), 2.2))

def wagon():
    for y in (-0.36, 0.36): box(P(0, y, 0.56), (1.4, 0.05, 0.3), plank("#5b4330"), bevel=0.01)
    box(P(0, 0, 0.42), (1.4, 0.72, 0.06), plank("#4d3a2a"))
    for x in (-0.7, 0.7): box(P(x, 0, 0.56), (0.05, 0.72, 0.3), plank("#5b4330"), bevel=0.01)
    for x in (-0.45, 0.45):
        for y in (-0.44, 0.44):
            for i in range(16):
                a, b = math.tau * i / 16, math.tau * (i + 1) / 16
                beam(P(x + math.cos(a) * 0.29, y, 0.3 + math.sin(a) * 0.29), P(x + math.cos(b) * 0.29, y, 0.3 + math.sin(b) * 0.29), 0.06, wood("#33251a"))
                if i % 2 == 0: beam(P(x, y, 0.3), P(x + math.cos(a) * 0.28, y, 0.3 + math.sin(a) * 0.28), 0.03, wood("#44321f"))
    c = cloth("#83785f"); n = 9; vs = []
    for x in (-0.66, -0.2, 0.3, 0.66):
        for i in range(n):
            a = math.pi * i / (n - 1); k = 1 if abs(x) > 0.5 else 0.94
            vs.append(P(x, math.cos(a) * 0.39, 0.7 + math.sin(a) * 0.55 * k))
    mesh(vs, [(j * n + i, j * n + i + 1, (j + 1) * n + i + 1, (j + 1) * n + i) for j in range(3) for i in range(n - 1)], c)
    for y in (-0.14, 0.14): beam(P(0.7, y, 0.42), P(1.35, y, 0.06), 0.05, wood("#44321f"))

def tent():
    c = cloth("#6a5a48"); d = cloth("#5a4c3e")
    a = [P(-0.7, -0.6, 0), P(0.7, -0.6, 0), P(0.7, 0.6, 0), P(-0.7, 0.6, 0), P(-0.62, 0, 1.0), P(0.62, 0, 1.0)]
    mesh(a, [(3, 2, 5, 4), (0, 1, 5, 4)], c); mesh(a, [(0, 3, 4)], d)
    mesh([P(0.7, 0.6, 0), P(0.7, 0.16, 0), P(0.62, 0, 1.0)], [(0, 1, 2)], d); mesh([P(0.7, -0.6, 0), P(0.7, -0.16, 0), P(0.62, 0, 1.0)], [(0, 1, 2)], d)
    beam(P(-0.75, 0, 1.0), P(0.78, 0, 1.0), 0.04, wood()); beam(P(0.66, 0, 0), P(0.66, 0, 1.1), 0.045, wood())
    box(P(0.1, 0, 0.03), (1.0, 0.6, 0.05), cloth("#4a2024"))

def bridge(axis):
    """Most 4 na 2 kafelki, leży płasko pod postacią."""
    def q(t, o, z): return P(t, o, z) if axis == "x" else P(o, t, z)
    def s(a, b, c): return (a, b, c) if axis == "x" else (b, a, c)
    r = random.Random(4); n = 22
    for i in range(n):
        box(q(-2 + 4 * (i + 0.5) / n, r.uniform(-.03, .03), 0.02), s(4 / n - 0.015, 2.1, 0.06), plank(r.choice(["#5b4632", "#4d3c2c", "#69513a"])), bevel=0.008)
    for o in (-1.06, 1.06):
        box(q(0, o, 0.06), s(4.0, 0.14, 0.14), wood("#36281d"), bevel=0.015)
        for t in (-1.95, 1.95): box(q(t, o, 0.16), s(0.24, 0.24, 0.36), stone("#605d66"), bevel=0.03)

def crag(seed, big):
    r = random.Random(seed); k = 1.0 if big else 0.62
    for i in range(8 if big else 5):
        a = r.random() * 6.28; d = r.uniform(0, 0.75) * k
        s = r.uniform(0.45, 0.85) * k; z = (1.5 - d) * 0.7 * k * r.uniform(.6, 1.2)
        boulder(math.cos(a) * d, math.sin(a) * d, z * 0.6, s, (0.85, 0.85, 1.5), seed * 31 + i, r.choice(["#54535e", "#5f5d68", "#4b4a56"]), 0.12)

def snow_pine():
    pine_colors = {"#1f3330": "#3c5052", "#263b34": "#93a2ac", "#19292b": "#2a3c42"}
    old = scenery.material
    scenery.material = lambda c, *a, **k: old(pine_colors.get(c, c), *a, **k)
    try: scenery.pine()
    finally: scenery.material = old

# ---------- duże miasta ----------
def castle():
    st = stone("#5d5b65"); top = rock("#6a6871"); h = 3.3
    l, r = walls(-h, -h, h, h, 0, 2.3, st)
    for f in (l, r):
        f.box(f.L / 2, 0.18, f.L + 0.1, 0.36, 0.14, rock("#4d4a52")); f.box(f.L / 2, 2.28, f.L + 0.14, 0.13, 0.16, rock())
    for u in (1.35, 2.1, 4.5, 5.25):
        r.window(u, 1.05, 0.22, 0.6, False)
    crenels(-h, -h, h, h, 2.34, top, 0.4)
    box(P(0, 0, 2.24), (2 * h - 0.1, 2 * h - 0.1, 0.06), rock("#46454f"))
    # wieże narożne
    for x, y in ((-h, -h), (h, -h), (-h, h), (h, h)):
        a = walls(x - 0.72, y - 0.72, x + 0.72, y + 0.72, 0, 3.9, stone("#63616b"))
        for f in a:
            f.window(0.72, 2.7, 0.28, 0.6, False); f.window(0.72, 1.3, 0.2, 0.5, False, lit=False); f.box(0.72, 3.88, 1.6, 0.14, 0.14, rock())
        crenels(x - 0.72, y - 0.72, x + 0.72, y + 0.72, 3.95, top, 0.36); spire(x, y, 0.62, 4.0, 1.9, "#39455a")
    # dom bramny
    g = walls(-1.15, h - 0.5, 1.15, h + 0.45, 0, 3.0, stone("#66646e"))[0]
    g.arch(1.15, 0, 1.3, 1.95, rock("#85808a"), 0.012); g.door(1.15, 1.05, 1.65)
    for u in (0.3, 2.0):
        g.box(u, 1.5, 0.34, 1.35, 0.03, cloth("#6e1a20"), 0.12); g.box(u, 2.2, 0.44, 0.05, 0.05, iron(), 0.13); g.box(u, 1.62, 0.14, 0.14, 0.02, gold(), 0.15)
    g.window(1.15, 2.15, 0.34, 0.56, False)
    crenels(-1.15, h - 0.5, 1.15, h + 0.45, 3.0, top, 0.38)
    # wielki stołp z wieżyczkami i najwyższą wieżą
    K = walls(-1.95, -1.95, 1.75, 1.45, 2.2, 5.1, stone("#6a6872"))
    for f in K:
        for u in (0.75, f.L / 2, f.L - 0.75): f.window(u, 3.0, 0.3, 0.72, False); f.window(u, 4.15, 0.26, 0.52, False)
        f.box(f.L / 2, 5.08, f.L + 0.16, 0.14, 0.16, rock())
    crenels(-1.95, -1.95, 1.75, 1.45, 5.15, top, 0.38)
    roof(-1.55, -1.55, 1.35, 1.05, 5.15, 1.3, "x", "#39455a", 0.1, 5, stone("#6a6872"), 0.14)
    for x, y in ((1.75, 1.45), (-1.95, 1.45), (1.75, -1.95)):
        walls(x - 0.34, y - 0.34, x + 0.34, y + 0.34, 2.2, 5.9, stone("#63616b")); spire(x, y, 0.42, 5.9, 1.3, "#39455a")
    T = walls(-2.2, -2.2, -0.9, -0.9, 5.0, 8.0, stone("#706e78"))
    for f in T: f.window(0.65, 6.9, 0.3, 0.6, False); f.box(0.65, 7.98, 1.46, 0.14, 0.14, rock())
    crenels(-2.2, -2.2, -0.9, -0.9, 8.05, top, 0.33); spire(-1.55, -1.55, 0.55, 8.05, 1.9, "#39455a")
    apex = P(-1.55, -1.55, 9.9)
    mesh([apex, apex + Vector((0.7, 0, -0.12)), apex + Vector((0.55, 0, -0.27)), apex + Vector((0.7, 0, -0.42)), apex + Vector((0, 0, -0.5))], [(0, 1, 2, 3, 4)], cloth("#7a1c22"))

def guild():
    x0 = y0 = -2; x1 = y1 = 2
    l, r = walls(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, 0, 1.45, stone("#5f5c64")); quoins(x0 + 0.05, y0 + 0.05, x1 - 0.05, y1 - 0.05, 0, 1.45, 6)
    U = walls(x0, y0, x1, y1, 1.45, 2.75, plaster("#7d7264"))
    for f in U:
        for i in range(10): f.box(0.12 + (f.L - 0.24) * i / 9, 1.41, 0.09, 0.1, 0.18, wood("#2c1d14"), 0.0)
        timber(f, 1.45, 2.75, 5, 4)
        for u in (0.85, 2.0, 3.15): f.window(u, 1.78, 0.4, 0.68)
    l.door(2.0, 1.0, 1.5)
    for u in (0.75, 3.25): l.window(u, 0.5, 0.36, 0.66, False)
    for u in (0.8, 2.0, 3.2): r.window(u, 0.5, 0.36, 0.66, False)
    roof(x0, y0, x1, y1, 2.75, 1.75, "y", "#3a4034", 0.28, 15, plaster("#7d7264"), 0.12)
    g = Face("l", x0, y0, x1, y1)
    # herb gildii: tarcza i skrzyżowane miecze
    g.box(2.0, 3.3, 0.72, 0.8, 0.08, iron(), 0.06, 0.03); g.box(2.0, 3.3, 0.6, 0.68, 0.1, cloth("#1f5a45"), 0.07, 0.03)
    for a, b in (((1.62, 2.95), (2.38, 3.68)), ((2.38, 2.95), (1.62, 3.68))): g.beam(a, b, 0.07, material("#b8bcc8", 0.35, 0.1, 20, 0.1, metal=0.9), 0.17)
    ball(g.p(2.0, 3.31, 0.19), 0.09, gold())
    for u in (1.2, 2.8):
        l.box(u, 1.02, 0.3, 1.0, 0.03, cloth("#1f5a45"), 0.14); l.box(u, 1.54, 0.4, 0.05, 0.05, iron(), 0.15); l.box(u, 1.14, 0.12, 0.12, 0.02, gold(), 0.17)
    # wieżyczka na rogu
    tube(P(x0, y1, 0), P(x0, y1, 3.5), 0.55, 0.55, stone("#66636c"), 20, smooth=False)
    tube(P(x0, y1, 3.5), P(x0, y1, 3.62), 0.64, 0.64, rock(), 20, smooth=False)
    tube(P(x0, y1, 3.62), P(x0, y1, 5.0), 0.66, 0.01, material("#3a4034", 0.7, 0.3, 14, 0.5), 20, smooth=False)
    tube(P(x0, y1, 4.95), P(x0, y1, 5.4), 0.022, 0.005, iron())
    for z in (1.0, 2.5):
        box(P(x0 + 0.02, y1 + 0.56, z), (0.2, 0.05, 0.5), glass()); box(P(x0 + 0.02, y1 + 0.57, z), (0.03, 0.06, 0.5), iron())
    chimney(1.2, -1.0, 3.0, 4.7, 0.4)

def townhouse(axis, side, plaster_color, roof_color, seed):
    k = 1.35
    l, r = walls(-k + 0.08, -k + 0.08, k - 0.08, k - 0.08, 0, 1.2, stone("#625f64")); quoins(-k + 0.08, -k + 0.08, k - 0.08, k - 0.08, 0, 1.2, seed)
    front, other = (l, r) if side == "l" else (r, l)
    front.door(front.L * 0.32, 0.62, 1.1); front.window(front.L * 0.74, 0.36, 0.62, 0.62, False)
    for u in (0.7, other.L - 0.7): other.window(u, 0.38, 0.32, 0.5, False, lit=u > 1)
    for z0, z1, g in ((1.2, 2.15, 0.0), (2.15, 3.05, 0.08)):
        U = walls(-k - g, -k - g, k + g, k + g, z0, z1, plaster(plaster_color))
        for f in U:
            for i in range(7): f.box(0.1 + (f.L - 0.2) * i / 6, z0 - 0.03, 0.09, 0.1, 0.16, wood("#2c1d14"), 0.0)
            timber(f, z0, z1, 4, seed)
            for u in (f.L * 0.27, f.L * 0.73): f.window(u, z0 + 0.24, 0.32, 0.46, True, lit=(int(u * 9) + seed + int(z0)) % 3 != 0)
    g = k + 0.08
    roof(-g, -g, g, g, 3.05, 1.7, axis, roof_color, 0.2, seed, plaster(plaster_color), 0.12)
    f = Face("r" if axis == "x" else "l", -g, -g, g, g)
    f.window(f.L / 2, 3.35, 0.28, 0.46, False); f.beam((0.4, 3.28), (f.L - 0.4, 3.28), 0.07, wood("#3a281d"))
    if axis == "x": chimney(-0.7, 0.4, 3.3, 5.0, 0.32)
    else: chimney(0.4, -0.7, 3.3, 5.0, 0.32)

def stable():
    x0 = y0 = -1.9; x1 = y1 = 1.9
    faces = walls(x0, y0, x1, y1, 0, 1.6, wood("#4c4238")); r = random.Random(12)
    for f in faces:
        n = 22
        for i in range(n): f.box(f.L * (i + 0.5) / n, 0.8, f.L / n - 0.012, 1.6, 0.03, plank(r.choice(["#5b4533", "#4b3a2c", "#65503a"])), 0.012, 0.004)
        for u in (0.06, f.L / 2, f.L - 0.06): f.box(u, 0.8, 0.14, 1.6, 0.12, wood("#33291f"), 0.02)
    l, rr = faces
    for u in (0.98, 2.82):    # boksy z otwartymi wrotami
        l.box(u, 0.66, 1.2, 1.32, 0.02, material("#0d0a09", 0.95, 0.1), 0.045); l.box(u, 0.34, 1.2, 0.1, 0.06, wood("#5a4330"), 0.07); l.box(u, 0.68, 1.2, 0.1, 0.06, wood("#5a4330"), 0.07)
        l.box(u, 1.36, 1.36, 0.1, 0.1, wood("#33291f"), 0.05)
        ball(l.p(u, 0.0, 0.3), 0.3, material("#8a7038", 0.95, 0.4, 24, 0.7), 2, 0.12, (1.2, 0.7, 0.6), r)
    for u in (0.95, 2.85): rr.window(u, 0.7, 0.34, 0.42, True, lit=u < 2)
    roof(x0, y0, x1, y1, 1.6, 1.5, "x", "#4a3a2a", 0.3, 17, plank("#4b3a2c"), 0.14)
    g = Face("r", x0, y0, x1, y1); g.box(1.9, 2.15, 0.7, 0.72, 0.04, material("#0d0a09", 0.95, 0.1), 0.02); g.box(1.9, 2.0, 0.6, 0.34, 0.12, material("#8a7038", 0.95, 0.4, 24, 0.7), 0.04)
    # podkowa
    for i in range(9):
        a = math.pi * (i / 9 * 1.5 - 0.25); b = math.pi * ((i + 1) / 9 * 1.5 - 0.25)
        tube(l.p(1.9 + math.cos(a) * 0.17, 1.52 - math.sin(a) * -0.17, 0.14), l.p(1.9 + math.cos(b) * 0.17, 1.52 - math.sin(b) * -0.17, 0.14), 0.035, 0.035, gold(), 6)

def fountain():
    water = material("#2f6076", 0.12, 0.25, 7, 0.2)
    tube(P(0, 0, 0), P(0, 0, 0.12), 1.25, 1.22, rock("#5b5960"), 8, smooth=False)
    tube(P(0, 0, 0.12), P(0, 0, 0.46), 1.02, 1.05, stone("#6d6a72"), 24, smooth=False); tube(P(0, 0, 0.46), P(0, 0, 0.54), 1.12, 1.12, rock(), 24, smooth=False)
    tube(P(0, 0, 0.5), P(0, 0, 0.55), 0.93, 0.93, water, 24, smooth=False)
    tube(P(0, 0, 0.5), P(0, 0, 1.15), 0.17, 0.13, rock("#85828c"), 12); tube(P(0, 0, 1.1), P(0, 0, 1.24), 0.2, 0.5, rock("#77747e"), 18)
    tube(P(0, 0, 1.21), P(0, 0, 1.25), 0.44, 0.44, water, 18, smooth=False)
    tube(P(0, 0, 1.2), P(0, 0, 1.62), 0.1, 0.08, rock("#85828c"), 10); ball(P(0, 0, 1.75), 0.17, rock("#908d97"), 3)
    for i in range(8):
        a = math.tau * i / 8 + 0.2; c, s_ = math.cos(a), math.sin(a)
        for t0, t1, z0, z1 in ((0.46, 0.58, 1.24, 1.08), (0.58, 0.66, 1.08, 0.56)): tube(P(c * t0, s_ * t0, z0), P(c * t1, s_ * t1, z1), 0.022, 0.028, emission("#7fb4cc", 0.5), 5)

def windmill():
    n = 8
    for i in range(n):
        tube(P(0, 0, i * 0.4), P(0, 0, i * 0.4 + 0.4), 1.15 - 0.06 * i, 1.09 - 0.06 * i, stone("#77716c") if i < 3 else plaster("#8f8370"), 20, smooth=False)
    tube(P(0, 0, 3.2), P(0, 0, 4.2), 0.82, 0.02, material("#3d3230", 0.8, 0.3, 14, 0.5), 20, smooth=False)
    f = Face("l", -0.9, -0.9, 0.9, 1.08); f.box(0.9, 0.55, 0.8, 1.1, 0.24, stone("#77716c"), -0.06); f.door(0.9, 0.56, 1.0)
    f2 = Face("l", -0.8, -0.8, 0.8, 0.86); f2.window(0.8, 1.9, 0.26, 0.42, False)
    hub = P(0, 1.12, 3.05); tube(P(0, 0.5, 3.05), hub, 0.09, 0.08, wood(), 10)
    for k in range(4):
        a = math.radians(28 + 90 * k); d = Vector((math.cos(a), 0, math.sin(a))); q = Vector((-math.sin(a), 0, math.cos(a)))
        beam(hub, hub + d * 1.9, 0.07, wood("#4a3626"))
        for t in range(9): beam(hub + d * (0.45 + t * 0.18), hub + d * (0.45 + t * 0.18) + q * 0.42, 0.025, wood("#5a4330"))
        beam(hub + d * 0.45 + q * 0.42, hub + d * 1.9 + q * 0.42, 0.03, wood("#5a4330"))
        mesh([hub + d * 0.5 + q * 0.04, hub + d * 1.86 + q * 0.04, hub + d * 1.86 + q * 0.39, hub + d * 0.5 + q * 0.39], [(0, 1, 2, 3)], cloth("#9c9078"))

def gate_arch_y():
    """Łuk bramy w murze wzdłuż osi y (przejście wzdłuż x)."""
    m = stone("#5d5b65")
    box(P(0, 0, 2.05), (0.6, 2.0, 0.7), m); box(P(0, 0, 2.42), (0.72, 2.0, 0.1), rock())
    for i in range(5): box(P(0.26, -0.8 + i * 0.4, 2.57), (0.18, 0.22, 0.22), rock("#6a6871"), bevel=0.015)
    for i in range(9):
        y = -0.88 + i * 0.22; beam(P(0.1, y, 1.42), P(0.1, y, 1.75), 0.05, iron()); tube(P(0.1, y, 1.42), P(0.1, y, 1.3), 0.03, 0.002, iron(), 4)
    beam(P(0.1, -1, 1.6), P(0.1, 1, 1.6), 0.05, iron())
    box(P(0.32, 0, 2.05), (0.03, 0.5, 0.6), cloth("#1f3350")); box(P(0.34, 0, 2.1), (0.02, 0.16, 0.16), gold())

BUILD = {
    "zamek": castle, "gildia": guild, "stajnia": stable, "fontanna": fountain, "wiatrak": windmill, "luk_bramy_y": gate_arch_y,
    "stara_1": lambda: townhouse("x", "l", "#94866f", "#4a302c", 51), "stara_2": lambda: townhouse("y", "r", "#8a8580", "#333c4c", 52),
    "stara_3": lambda: townhouse("y", "l", "#8f7a66", "#463a48", 53), "stara_4": lambda: townhouse("x", "r", "#7f8478", "#3a4034", 54),
    "stary_dom": lambda: scenery.house(3, 3, "x", "#3c4032", "#8c8068", "l", 8),
    "chata_1": lambda: hut("x", "l", "#3f4238", 31), "chata_2": lambda: hut("y", "r", "#3a3f46", 32),
    "latarnia_morska": lighthouse, "molo": pier, "lodz": boat, "sieci": nets,
    "dom_kamienny_1": lambda: stone_house("x", "l", 41), "dom_kamienny_2": lambda: stone_house("y", "r", 42),
    "warownia": keep, "baszta": tower, "mur_x": lambda: wall("x"), "mur_y": lambda: wall("y"), "luk_bramy": gate_arch, "krata": portcullis, "kopalnia": mine, "brama_slup": gate_post,
    "katedra": cathedral, "krypta": crypt, "nagrobek_1": lambda: grave(0), "nagrobek_2": lambda: grave(1), "nagrobek_3": lambda: grave(2),
    "pomnik": monument, "ruina": ruin, "menhir_1": lambda: menhir(1), "menhir_2": lambda: menhir(2), "ognisko": campfire,
    "woz": wagon, "namiot": tent, "most_x": lambda: bridge("x"), "most_y": lambda: bridge("y"),
    "skala_1": lambda: crag(3, True), "skala_2": lambda: crag(8, True), "skala_3": lambda: crag(5, False), "sosna_snieg": snow_pine,
}

def soften(img, reach=70):
    """Cień sięga poza obrazek, więc wygaszamy go przy krawędziach zamiast ucinać."""
    import numpy as np
    from PIL import Image
    a = np.asarray(img).astype(np.float32); h, w = a.shape[:2]
    reach = min(reach, w // 5, h // 4)
    edge = np.minimum(np.minimum(np.arange(w), np.arange(w)[::-1])[None, :], np.arange(h)[::-1][:, None]) / reach
    shadow = (a[..., 3] < 247) & (a[..., :3].max(2) < 30)
    a[..., 3] = np.where(shadow, a[..., 3] * np.clip(edge, 0, 1), a[..., 3])
    return Image.fromarray(a.astype(np.uint8), "RGBA")

def install(src):
    from PIL import Image
    out = os.path.join(ROOT, "assets/world"); os.makedirs(out, exist_ok=True)
    path = os.path.join(out, "offsets.json")
    offsets = json.load(open(path)) if os.path.exists(path) else {}
    for meta in sorted(glob.glob(os.path.join(src, "*.json"))):
        name = os.path.basename(meta)[:-5]
        ox, oy = json.load(open(meta))["origin"]
        img = Image.open(os.path.join(src, name + ".png"))
        offsets[name] = [round(-ox), round(-oy)]
        if img.width > 1400:    # największe budynki w mniejszej gęstości, żeby oszczędzać pamięć telefonu
            k = 0.65
            img = img.resize((round(img.width * k), round(img.height * k)))
            offsets[name] = [round(-ox * k), round(-oy * k), k]
        img.save(os.path.join(out, name + ".png"))
    json.dump(dict(sorted(offsets.items())), open(path, "w"), indent=1)

if __name__ == "__main__":
    if sys.argv[1] == "--install":
        install(sys.argv[2])
    else:
        import kit
        BUILD.update(kit.BUILD_WORLD); scenery.BUILD.update(BUILD)
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in sys.argv[2:] or BUILD:
            scenery.material.__globals__["_cache"].clear()   # materiały znikają przy resecie sceny
            scenery.render(n, sys.argv[1]); print("gotowe", n, flush=True)
