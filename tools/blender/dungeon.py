"""Lochy: ściany i podłogi sześciu krain, rekwizyty, schody i wejścia na mapie świata.

Użycie: python dungeon.py KATALOG_ROBOCZY [nazwy...]   renderuje
        python dungeon.py --install KATALOG_ROBOCZY    składa atlasy w assets/dungeon
Nazwy: KRAINA:h0..h3 (wysoka ściana), KRAINA:n0..n1 (niska), KRAINA:p (podłoga) i klucze PROPS.
"""
import glob, json, math, os, random, sys
import bpy
from mathutils import Vector
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common
from common import *
common.DRAWN = True
from scenery import P, PPU, ZPX, Face, cloth, gold, iron, plank, rock, wood

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TALL, LOW = 1.45, 0.34
HIGH_VARIANTS, LOW_VARIANTS = 4, 2
FLOOR = 8          # bok powtarzalnej podłogi w kafelkach
FLOOR_PX = 1024
MARGIN = 20        # zapas na wystające kamienie w atlasie ścian


def brick(c, var=0.3):
    # szerokość cegły dzieli kafelek bez reszty, więc rząd ścian nie ma szwów
    return material(c, 0.92, var, 9, 0.55, bricks=(1 / 3, 0.145))

def frost(c="#7fa6c4", rough=0.25): return material(c, rough, 0.3, 4, 0.35)

THEMES = {
    "krypta": {"stone": "#5e5a62", "trim": "#7d7880", "top": "#26232a", "floor": "slabs", "slabs": ["#59555c", "#4f4c54", "#646068"]},
    "zatopione": {"stone": "#4c5a5a", "trim": "#66777a", "top": "#1b2422", "floor": "slabs", "slabs": ["#4a5856", "#414f4e", "#56645f"]},
    "otchlan": {"stone": "#3d2c2e", "trim": "#5b3a36", "top": "#170f12", "floor": "slabs", "slabs": ["#3b2b2d", "#322528", "#463132"]},
    "jaskinia": {"rock": ["#5a4c42", "#66574a", "#4d4139"], "top": "#1f1a18", "floor": "earth", "earth": "#4a3d33", "pebble": "#6a5c4e"},
    "lod": {"rock": ["#5b7d9c", "#7299b5", "#4a6788"], "top": "#1b2a3a", "floor": "ice", "earth": "#7f9db5", "pebble": "#a9c4d6"},
    "kopalnia": {"rock": ["#4c4a50", "#58545a", "#403e45"], "top": "#19181c", "floor": "earth", "earth": "#443c36", "pebble": "#5d5850"},
}

# ---------- ściany ----------
def masonry(name, h, variant, high):
    t = THEMES[name]; r = random.Random(variant * 7 + len(name)); m = brick(t["stone"]); tr = rock(t["trim"])
    box(P(0, 0, h / 2), (1, 1, h), m)
    l, f = Face("l", -.5, -.5, .5, .5), Face("r", -.5, -.5, .5, .5)
    box(P(0, 0, h - 0.03), (1.0, 1.0, 0.1), rock(t["top"]))
    for s in (l, f):
        s.box(0.5, 0.07, 1.0, 0.14, 0.09, tr, 0, 0)
        s.box(0.5, h - 0.05, 1.0, 0.12, 0.08, tr, 0, 0)
        for _ in range(3 if high else 0):   # pojedyncze wystające cegły
            s.box(r.randrange(3) / 3 + 1 / 6, 0.145 * (r.randrange(2, 8) + 0.5), 0.3, 0.12, 0.05, rock(t["trim"]), 0, 0.012)
    if not high:
        for i in range(3): ball(P(r.uniform(-.35, .35), r.uniform(-.35, .35), h), r.uniform(.05, .1), tr, 1, .25, rng=r)
        return
    for s in (l, f):
        if variant == 1:      # wnęka z czaszkami, kratą odpływu albo żarem
            s.arch(0.5, 0.3, 0.5, 0.72, tr, 0.012); s.arch(0.5, 0.34, 0.38, 0.6, material("#07060a", 0.95, 0.1), 0.02)
            if name == "krypta":
                for u, z in ((.4, .4), (.52, .4), (.62, .41), (.46, .5), (.57, .5)): skull(s.p(u, z, 0.03), 0.062)
            elif name == "zatopione":
                for i in range(4): s.box(0.38 + i * 0.08, 0.58, 0.02, 0.5, 0.02, iron(), 0.03, 0)
                s.box(0.5, 0.2, 0.2, 0.36, 0.015, material("#2e5a3a", 0.3, 0.4, 12, 0.3), 0.05, 0)
            else:
                s.arch(0.5, 0.34, 0.3, 0.46, emission("#ff5a14", 1.6), 0.026)
                for i in range(3): s.box(0.42 + i * 0.08, 0.58, 0.02, 0.5, 0.02, iron(), 0.035, 0)
        elif variant == 2:    # półfilar
            s.box(0.5, h / 2, 0.26, h, 0.12, brick(t["trim"], 0.2), 0.03)
            s.box(0.5, 0.12, 0.36, 0.24, 0.18, tr, 0.03); s.box(0.5, h - 0.14, 0.36, 0.16, 0.18, tr, 0.03)
        elif variant == 3:    # pęknięcie, mech, łańcuchy
            if name == "otchlan":
                z = 0.12; u = 0.5
                while z < 1.2:
                    nu, nz = u + r.uniform(-.12, .12), z + r.uniform(.1, .2)
                    s.beam((u, z), (nu, nz), 0.035, emission("#ff4a10", 1.8), 0.012); u, z = min(.85, max(.15, nu)), nz
            elif name == "zatopione":
                for i in range(12): ball(s.p(r.random(), r.uniform(.05, 1.3), 0.0), r.uniform(.04, .1), material("#3c6a3c", 0.95, 0.4, 20, 0.6), 2, .2, rng=r)
            else:
                for u in (0.32, 0.68):
                    for k in range(9): s.box(u, 1.15 - k * 0.07, 0.03 if k % 2 else 0.05, 0.075, 0.03, iron(), 0.03, 0)
                    s.box(u, 0.5, 0.12, 0.05, 0.05, iron(), 0.04)

def rubble_wall(name, h, variant, high):
    t = THEMES[name]; r = random.Random(variant * 13 + len(name)); ice = name == "lod"
    def m(): c = r.choice(t["rock"]); return frost(c, 0.3) if ice else rock(c)
    box(P(0, 0, h / 2 - 0.05), (0.98, 0.98, h - 0.1), rock(t["top"]) if not ice else frost("#35506c", 0.4))
    for side in ("l", "r"):
        f = Face(side, -.5, -.5, .5, .5)
        for row in range(4 if high else 1):
            for i in range(3):
                z = (row + 0.45) * h / (4 if high else 1.2); s = r.uniform(.2, .27) if high else r.uniform(.17, .22)
                p = f.p(i / 3 + 1 / 6 + r.uniform(-.05, .05), z + r.uniform(-.05, .05), -0.1)
                ball(p, s, m(), 2, 0.1, (1, 1, 1.15), r)
    for i in range(7):
        ball(P(r.uniform(-.38, .38), r.uniform(-.38, .38), h - 0.1), r.uniform(.14, .24), rock(t["top"]) if not ice else frost("#3f5f80", .4), 2, 0.12, (1, 1, .8), r)
    if ice and variant in (1, 2):
        for i in range(5):
            a = r.choice(((r.uniform(-.4, .4), .5), (.5, r.uniform(-.4, .4)))); z = h * r.uniform(.5, .9) if high else h
            tube(P(a[0], a[1], z), P(a[0] * 1.08, a[1] * 1.08, z - r.uniform(.25, .5) if high else z + .2), 0.06, 0.004, frost("#c4e2f2", 0.08), 5, smooth=False)
    if name == "kopalnia" and high and variant in (1, 3):
        for side in ("l", "r"):
            f = Face(side, -.5, -.5, .5, .5)
            f.box(0.5, h / 2, 0.15, h, 0.15, wood("#5a4330"), 0.1); f.box(0.5, h - 0.1, 1.0, 0.14, 0.14, wood("#4a3626"), 0.1)
    if name == "kopalnia" and high and variant == 2:
        for side in ("l", "r"):
            f = Face(side, -.5, -.5, .5, .5)
            for i in range(5): ball(f.p(r.uniform(.2, .8), r.uniform(.3, 1.0), 0.08), r.uniform(.04, .07), material("#d8a53a", 0.3, 0.2, 20, 0.2, metal=0.9), 1, .25, rng=r)
    if name == "jaskinia" and high and variant == 2:
        for i in range(6): mushroom(r.uniform(-.4, .4), .56, r.uniform(.1, .7), r.uniform(.5, .9), r)

def wall_block(name, kind, variant):
    high = kind == "h"
    (rubble_wall if "rock" in THEMES[name] else masonry)(name, TALL if high else LOW, variant, high)

# ---------- podłogi ----------
def floor(name):
    """Płaty 8x8 widziane z góry. Kształty zawijają się na brzegach, więc tekstura się powtarza."""
    t = THEMES[name]; r = random.Random(len(name) * 3); n = FLOOR
    def wrapped(x, y, reach, make):
        for dx in (-n, 0, n):
            for dy in (-n, 0, n):
                if -reach < x + dx < n + reach + 1 and -reach < y + dy < n + reach + 1: make(x + dx, y + dy)
    base = t.get("earth", "#141216")
    box(P(n / 2, n / 2, -0.1), (n + 4, n + 4, 0.1), material(base, 0.35 if name == "lod" else 0.95, 0.35, 1.6, 0.5))
    if t["floor"] == "slabs":
        taken = set()
        for y in range(n):
            for x in range(n):
                if (x, y) in taken: continue
                w = 2 if r.random() < .3 and (x + 1) % n and (x + 1, y) not in taken else 1
                d = 2 if w == 1 and r.random() < .3 and (y + 1) % n and (x, y + 1) not in taken else 1
                for i in range(w):
                    for j in range(d): taken.add((x + i, y + j))
                split = w * d == 1 and r.random() < .3
                parts = [(x, y, w, d)] if not split else [(x + a / 2, y + b / 2, .5, .5) for a in (0, 1) for b in (0, 1)]
                for px, py, pw, pd in parts:
                    m = material(r.choice(t["slabs"]), 0.85, 0.3, r.choice((3, 4, 5)), 0.5); lift = r.uniform(-.02, .02); tilt = (r.uniform(-.015, .015), r.uniform(-.015, .015), 0)
                    wrapped(px, py, 2, lambda a, b: box(P(a + pw / 2, b + pd / 2, lift), (pw - .045, pd - .045, .1), m, tilt, 0.018))
        extra = {"krypta": ("#6f695f", 26), "zatopione": ("#3c6a3c", 90), "otchlan": ("#231a1c", 40)}[name]
        for i in range(extra[1]):
            s = r.uniform(.02, .06); m = material(extra[0], 0.95, 0.4, 14, 0.5); seed = r.random()
            wrapped(r.uniform(0, n), r.uniform(0, n), 1, lambda a, b: ball(P(a, b, .05), s, m, 1, .2, (1, 1, .5), random.Random(seed)))
        if name == "otchlan":
            for i in range(9):   # świecące szczeliny
                x, y = r.uniform(0, n), r.uniform(0, n); a = r.random() * 6.28; path = [(x, y)]
                for k in range(6): a += r.uniform(-.7, .7); path.append((path[-1][0] + math.cos(a) * .22, path[-1][1] + math.sin(a) * .22))
                hot = emission("#ff4a10", 1.3)
                for (ax, ay), (bx, by) in zip(path, path[1:]):
                    for dx in (-n, 0, n):
                        for dy in (-n, 0, n): beam(P(ax + dx, ay + dy, .06), P(bx + dx, by + dy, .06), r.uniform(.015, .035), hot, bevel=0)
    else:
        ice = t["floor"] == "ice"
        for i in range(230 if not ice else 90):
            s = r.uniform(.03, .11) if r.random() < .85 else r.uniform(.12, .24); seed = r.random()
            m = frost(t["pebble"], .5) if ice else rock(r.choice((t["pebble"], t["earth"])))
            wrapped(r.uniform(0, n), r.uniform(0, n), 1, lambda a, b: ball(P(a, b, -.05), s, m, 1, .15, (1, 1, .45), random.Random(seed)))
        if ice:
            for i in range(16):
                x, y = r.uniform(0, n), r.uniform(0, n); a = r.random() * 6.28; path = [(x, y)]
                for k in range(7): a += r.uniform(-.6, .6); path.append((path[-1][0] + math.cos(a) * .3, path[-1][1] + math.sin(a) * .3))
                for (ax, ay), (bx, by) in zip(path, path[1:]):
                    for dx in (-n, 0, n):
                        for dy in (-n, 0, n): beam(P(ax + dx, ay + dy, -.05), P(bx + dx, by + dy, -.05), .02, frost("#d5ecf7", .2), .01, bevel=0)
        if name == "kopalnia":
            for i in range(9):
                x, y = r.uniform(0, n), r.uniform(0, n); a = r.random() * 3.14; m = plank(r.choice(("#54402f", "#48382b")))
                wrapped(x, y, 1, lambda p, q: box(P(p, q, -.03), (r.uniform(.8, 1.0), .15, .05), m, (0, 0, a), .008))

# ---------- rekwizyty ----------
def bone(c="#b9ae97"): return material(c, 0.7, 0.2, 12, 0.2)

def skull(at, s):
    ball(at, s, bone(), 2, 0.0, (0.9, 1, 1))
    ball(Vector(at) + Vector((0, 0, -s * .75)), s * .62, bone("#a89d86"), 2)
    for dx, dy in ((.75, -.35), (.35, -.75)):   # oczodoły zwrócone do kamery
        ball(Vector(at) + Vector((dx * s, dy * s, 0.0)), s * .3, material("#0a0809", .9, .1), 1)

def mushroom(x, y, z, k, r):
    tube(P(x, y, z), P(x, y, z + .13 * k), .018 * k, .014 * k, bone("#8fa79a"), 6)
    tube(P(x, y, z + .11 * k), P(x, y, z + .17 * k), .075 * k, .01, emission(r.choice(("#38b8a0", "#4ac7d8")), 1.0), 10)

def bones():
    r = random.Random(4)
    for i in range(13):
        a = r.random() * 6.28; d = r.uniform(0, .26); q = r.random() * 3.14; w = r.uniform(.09, .16)
        c = P(math.cos(a) * d, math.sin(a) * d, .03 + (.26 - d) * .3); v = Vector((math.cos(q) * w, math.sin(q) * w, r.uniform(-.02, .04)))
        tube(c - v, c + v, .018, .018, bone(), 6); ball(c - v, .03, bone(), 1); ball(c + v, .03, bone(), 1)
    skull(P(.05, .1, .13), .085); skull(P(-.16, .16, .08), .075); skull(P(.22, -.06, .08), .07)

def sarcophagus():
    st = rock("#6b6770")
    box(P(0, 0, .06), (.7, 1.36, .12), rock("#55525a"), bevel=.02); box(P(0, 0, .3), (.56, 1.2, .4), st, bevel=.02)
    box(P(.05, .03, .55), (.66, 1.3, .12), rock("#7b7680"), (0, 0, .07), .03)
    box(P(.05, .03, .63), (.12, .8, .05), rock("#8a858c"), (0, 0, .07), .015); box(P(.05, -.16, .63), (.36, .12, .05), rock("#8a858c"), (0, 0, .07), .015)
    f = Face("r", -.28, -.6, .28, .6)
    for u in (.3, .6, .9): f.box(u, .3, .18, .26, .02, rock("#8a858c"), .005)

def urns():
    for x, y, k, c in ((-.14, -.08, 1, "#6e4a34"), (.16, .06, .8, "#5a4a40"), (-.08, .2, .62, "#7a5a3c")):
        prof = [(.05, 0), (.13, .12), (.15, .24), (.09, .34), (.06, .4), (.09, .44)]
        for (r0, z0), (r1, z1) in zip(prof, prof[1:]): tube(P(x, y, z0 * k), P(x, y, z1 * k), r0 * k, r1 * k, material(c, .7, .25, 9, .2), 14, caps=False)
        tube(P(x, y, .42 * k), P(x, y, .425 * k), .07 * k, .07 * k, material("#0a0809", .9, .1), 12)

def stalagmites(colors, icy=False):
    r = random.Random(9 if icy else 5)
    for i in range(6):
        a = i * 1.05 + r.uniform(-.2, .2); d = 0 if i == 0 else r.uniform(.17, .34); h = 1.0 if i == 0 else r.uniform(.3, .7)
        x, y = math.cos(a) * d, math.sin(a) * d; m = frost(r.choice(colors), .1) if icy else rock(r.choice(colors)); lean = d * .5 if icy else 0
        if icy: tube(P(x, y, 0), P(x + math.cos(a) * lean, y + math.sin(a) * lean, h * .75), .11, .09, m, 6, smooth=False); tube(P(x + math.cos(a) * lean, y + math.sin(a) * lean, h * .75), P(x + math.cos(a) * lean * 1.3, y + math.sin(a) * lean * 1.3, h), .09, .004, m, 6, smooth=False)
        else:
            for k in range(4): tube(P(x, y, h * k / 4), P(x, y, h * (k + 1) / 4), .15 * (1 - k / 4) + .01, .15 * (1 - (k + 1) / 4) + .012, m, 9)

def mushrooms():
    r = random.Random(2)
    for i in range(9): a = r.random() * 6.28; d = r.uniform(0, .28); mushroom(math.cos(a) * d, math.sin(a) * d, 0, r.uniform(1.0, 2.6), r)
    for i in range(4): ball(P(r.uniform(-.25, .25), r.uniform(-.25, .25), 0), .09, rock("#574a40"), 1, .2, rng=r)

def cart():
    for x in (-.3, .3):
        for y in (-.24, .24): tube(P(x, y - .03, .11), P(x, y + .03, .11), .11, .11, iron(), 14)
    for x, y, a, b in ((0, -.27, .9, .05), (0, .27, .9, .05), (-.43, 0, .05, .56), (.43, 0, .05, .56)): box(P(x, y, .38), (a, b, .4), plank("#5b4330"), bevel=.012)
    box(P(0, 0, .2), (.86, .54, .05), wood())
    for z in (.22, .54): 
        for y in (-.3, .3): box(P(0, y, z), (.94, .02, .05), iron())
    r = random.Random(8)
    for i in range(22): ball(P(r.uniform(-.35, .35), r.uniform(-.2, .2), .5 + r.uniform(0, .12)), r.uniform(.06, .1), material("#d8a53a", .35, .2, 20, .2, metal=.9) if i % 4 == 0 else rock("#565259"), 1, .2, rng=r)

def broken_pillar():
    r = random.Random(3)
    box(P(0, 0, .09), (.62, .62, .18), rock("#6f6b74"), bevel=.03)
    for k in range(4): tube(P(0, 0, .18 + k * .22), P(0, 0, .39 + k * .22), .22, .215, rock(("#77737c", "#6a666f")[k % 2]), 14, smooth=False)
    ball(P(0.02, 0, 1.05), .17, rock("#77737c"), 1, .25, (1, 1, .6), r)
    for i in range(6): a = r.random() * 6.28; ball(P(math.cos(a) * .42, math.sin(a) * .42, .03), r.uniform(.05, .12), rock("#6a666f"), 1, .25, rng=r)

def brazier():
    for i in range(3):
        a = math.tau * i / 3 + .3; beam(P(math.cos(a) * .2, math.sin(a) * .2, 0), P(math.cos(a) * .07, math.sin(a) * .07, .55), .035, iron())
    tube(P(0, 0, .5), P(0, 0, .72), .1, .22, iron(), 12); tube(P(0, 0, .69), P(0, 0, .72), .19, .19, emission("#ff6a18", 1.6), 12)
    r = random.Random(6)
    for i in range(12):
        x, y, h = r.uniform(-.13, .13), r.uniform(-.13, .13), r.uniform(.15, .42); d = P(.05, -.05); p = P(x, y, .7)
        mesh([p - d, p + d, p + Vector((r.uniform(-.04, .04), 0, h))], [(0, 1, 2)], emission(r.choice(("#ff7a18", "#ffb030", "#ff4a0a")), 2.2))

def coffer(opened):
    w = plank("#4c3222")
    box(P(0, 0, .17), (.62, .4, .3), w, bevel=.015)
    for x in (-.24, 0, .24): box(P(x, 0, .17), (.05, .43, .32), iron())
    if opened:
        box(P(0, 0, .325), (.54, .32, .01), material("#0a0706", .9, .1)); r = random.Random(1)
        for i in range(26): ball(P(r.uniform(-.23, .23), r.uniform(-.12, .12), .33), .03, gold(), 1, .1, (1, 1, .5), r)
        for i in range(9):
            a = math.pi * i / 8; box(P(0, -.24 - math.sin(a) * .12, .36 + (1 - math.cos(a)) * .19), (.62, .06, .1), w, (-a + 1.57, 0, 0), .008)
    else:
        tube(P(-.325, 0, .32), P(.325, 0, .32), .2, .2, plank("#5a3b27"), 14, smooth=False)
        for x in (-.24, 0, .24): tube(P(x - .025, 0, .32), P(x + .025, 0, .32), .212, .212, iron(), 16)
        box(P(0, .215, .3), (.1, .03, .13), gold(), bevel=.01)

def hole(half):
    """Zasłona podłogi wokół otworu: wycina to, co jest pod ziemią."""
    for x, y, a, b in ((0, -half - 3, 12, 6), (0, half + 3, 12, 6), (-half - 3, 0, 6, half * 2), (half + 3, 0, 6, half * 2)):
        box(P(x, y, -.005), (a, b, .01), material("#404040")).is_holdout = True

def stairs_down():
    st = rock("#6a666e"); h = .82
    for i in range(7): box(P(-h + (i + .5) * h * 2 / 7, 0, -.09 - i * .2 - 1), (h * 2 / 7 + .01, h * 2, 2), rock(shade_down("#77727a", i)), bevel=.012)
    box(P(0, -h - .06, -1), (h * 2, .1, 2), brick("#4a464e"))
    hole(h)
    for x, y, a, b in ((0, -h - .1, 2 * h + .4, .2), (0, h + .1, 2 * h + .4, .2), (h + .1, 0, .2, 2 * h)): box(P(x, y, .05), (a, b, .12), st, bevel=.02)
    for y in (-h - .1, h + .1):
        box(P(-h - .1, y, .2), (.24, .24, .42), st, bevel=.02); skull(P(-h - .1, y, .5), .1)

def shade_down(c, i):
    k = max(.12, 1 - i * .15); return "#%02x%02x%02x" % tuple(int(int(c[j:j + 2], 16) * k) for j in (1, 3, 5))

def stairs_up():
    st = brick("#625e66"); tr = rock("#7d7880")
    for i in range(6): box(P(0, .62 - i * .2, .09 + i * .09), (1.1, .2, .18 + i * .18), rock("#74707a"), bevel=.012)
    for x in (-.7, .7): box(P(x, -.05, .85), (.3, 1.5, 1.7), st, bevel=.012); box(P(x, -.05, 1.72), (.38, 1.58, .1), tr, bevel=.015)
    box(P(0, -.7, 1.0), (1.2, .2, 2.0), st); box(P(0, -.72, 2.0), (1.7, .34, .14), tr, bevel=.02)
    f = Face("l", -.55, -1, .55, -.6); f.arch(.55, .9, .84, 1.0, tr, .01); f.arch(.55, .9, .7, .9, emission("#9fc0e8", 1.1), .02)

def portal_ring():
    tr = rock("#6f6b78")
    box(P(0, 0, .05), (1.3, .7, .1), tr, bevel=.02); r = random.Random(5)
    for i in range(15):
        a = -1.0 + (math.pi + 2.0) * i / 14; c = P(math.cos(a) * .62, 0, .82 + math.sin(a) * .72)
        box(c, (.2, .24, .2), rock(r.choice(("#6f6b78", "#5d5966", "#7f7a88"))), (0, a, 0), .025)
        if i % 2: box(c + P(0, .125, 0), (.05, .02, .1), emission("#5a9cff", 1.8), (0, a, 0))

# ---------- wejścia na mapie świata ----------
def torch(x, y, h=.95):
    tube(P(x, y, 0), P(x, y, h), .035, .045, wood("#33251a"), 8); tube(P(x, y, h - .05), P(x, y, h + .06), .05, .07, iron(), 8)
    r = random.Random(int(x * 10))
    for i in range(6): d = P(.04, -.04); p = P(x + r.uniform(-.03, .03), y, h + .04); mesh([p - d, p + d, p + Vector((r.uniform(-.03, .03), 0, r.uniform(.14, .28)))], [(0, 1, 2)], emission(r.choice(("#ff7a18", "#ffb030")), 2.2))

def cave_mouth():
    r = random.Random(12); cs = ("#4f4b50", "#5b565c", "#444148")
    for i in range(9):
        a = math.pi * i / 8; ball(P(math.cos(a) * 1.0, .25 - abs(math.sin(a)) * .15, .1 + math.sin(a) * 1.25), r.uniform(.38, .5), rock(r.choice(cs)), 2, .1, rng=r)
    for x, y, z, s in ((-.7, -.6, .5, .95), (.7, -.6, .5, .95), (0, -.8, 1.0, 1.05), (0, -.25, 1.55, .6), (-1.2, -.2, .2, .55), (1.2, -.2, .2, .55)): ball(P(x, y, z), s, rock(r.choice(cs)), 2, .1, (1, .8, 1), r)
    box(P(0, .3, .55), (1.4, .3, 1.2), material("#050407", .95, .1))
    for i, x in enumerate((-.5, -.28, 0, .28, .5)): tube(P(x, .62, 1.28 - abs(x) * .3), P(x, .64, .98 - (i % 2) * .1), .075, .004, rock("#6e6a70"), 6)   # zęby
    skull(P(0, .62, 1.62), .2)
    for x in (-1.0, 1.0): torch(x, .85)
    for i in range(3): box(P(0, .62 + i * .22, .03 - i * .008), (1.0 - i * .1, .2, .07), rock("#625e64"), bevel=.02)

def sunken_gate():
    m = brick("#57535c"); tr = rock("#7d7880")
    for x in (-.85, .85):
        box(P(x, 0, .95), (.5, .7, 1.9), m, bevel=.012); box(P(x, 0, .1), (.62, .82, .2), tr, bevel=.02); box(P(x, 0, 1.92), (.62, .82, .12), tr, bevel=.02)
        tube(P(x, 0, 1.98), P(x, 0, 2.5), .26, .01, rock("#3a3742"), 4, smooth=False)
    box(P(0, 0, 1.72), (1.3, .6, .42), m); box(P(0, 0, 1.96), (1.4, .7, .1), tr, bevel=.02)
    box(P(0, -.2, .75), (1.2, .2, 1.5), material("#050407", .95, .1))
    f = Face("l", -.6, -.4, .6, -.1); f.arch(.6, .02, .8, 1.2, emission("#3fae86", .45), .012); f.arch(.6, .02, .66, 1.05, material("#06100d", .95, .1), .02)
    skull(P(0, .36, 1.74), .15)
    for x in (-.45, .45): skull(P(x, .34, 1.72), .09)
    for x in (-.95, .95): torch(x, .75)
    r = random.Random(3)
    for i in range(12): a = r.random() * 6.28; ball(P(math.cos(a) * 1.2, math.sin(a) * .8, .02), r.uniform(.05, .14), tr, 1, .25, rng=r)
    for i in range(3): box(P(0, .4 + i * .24, .05 - i * .012), (1.1 - i * .08, .22, .09), tr, bevel=.02)

PROPS = {
    "kosci": bones, "sarkofag": sarcophagus, "urny": urns, "stalagmit": lambda: stalagmites(("#64574b", "#57493f", "#716255")),
    "krysztal": lambda: stalagmites(("#8fc4e4", "#b7def0", "#6aa2cc"), True), "obsydian": lambda: stalagmites(("#2c2026", "#3a262a", "#21191e")),
    "grzyby": mushrooms, "wozek": cart, "zlamany_filar": broken_pillar, "kosz_ognia": brazier, "skrzynia": lambda: coffer(False),
    "skrzynia_otwarta": lambda: coffer(True), "schody_dol": stairs_down, "schody_gora": stairs_up, "portal": portal_ring,
    "wejscie_jaskinia": cave_mouth, "wejscie_brama": sunken_gate,
}
NO_SHADOW = ("schody_dol",)

def names():
    walls = [f"{t}:{k}{i}" for t in THEMES for k, n in (("h", HIGH_VARIANTS), ("n", LOW_VARIANTS)) for i in range(n)]
    return walls + [f"{t}:p" for t in THEMES] + list(PROPS)

def camera(rot):
    s = bpy.context.scene; cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
    o = bpy.data.objects.new("c", cam); s.collection.objects.link(o); s.camera = o; o.rotation_euler = rot
    return s, cam, o

def shoot(s, cam, o, minx, maxy, W, H, ppu, path, rim=True):
    s.render.resolution_x = W; s.render.resolution_y = H
    cam.sensor_fit = "HORIZONTAL" if W >= H else "VERTICAL"; cam.ortho_scale = max(W, H) / ppu
    o.location = o.rotation_euler.to_matrix() @ Vector((minx + W / ppu / 2, maxy - H / ppu / 2, 30))
    render_drawn(path, .2, .85, rim)

def render(name, out):
    import common
    common._cache.clear()
    iso = (math.radians(60), 0, math.radians(45)); path = os.path.join(out, name.replace(":", "_"))
    if name.endswith(":p"):
        reset(32); floor(name[:-2]); lights(2.6, 0.8)
        # jeden kafelek zapasu na zszycie szumu materiałów
        s, cam, o = camera((0, 0, 0)); ppu = FLOOR_PX / FLOOR; side = FLOOR_PX + int(ppu)
        return shoot(s, cam, o, 0, 0, side, side, ppu, path + ".png")
    if ":" in name:
        theme, k = name.split(":"); variant = int(k[1:]); h = TALL if k[0] == "h" else LOW
        reset(40); wall_block(theme, k[0], variant)
        shift = Vector((3.0 * variant, 0, 0))   # inny wycinek szumu, te same cegły
        for ob in bpy.context.scene.collection.objects: ob.location += shift
        lights(2.6, 0.8); s, cam, o = camera(iso)
        at = o.rotation_euler.to_matrix().transposed() @ shift
        W = 256 + 2 * MARGIN; H = 128 + math.ceil(h * ZPX) + 2 * MARGIN
        return shoot(s, cam, o, at.x - W / PPU / 2, at.y + (64 + math.ceil(h * ZPX) + MARGIN) / PPU, W, H, PPU, path + ".png", False)      # bez konturu z zewnątrz, bo klocki stoją jeden przy drugim
    reset(40); PROPS[name](); lights(2.9, 0.75); s, cam, o = camera(iso); bpy.context.view_layer.update()
    Ri = o.rotation_euler.to_matrix().transposed()
    pts = [Ri @ (ob.matrix_world @ v.co) for ob in s.collection.objects if ob.type == "MESH" and not ob.is_holdout for v in ob.data.vertices]
    if name not in NO_SHADOW: box((0, 0, -.02), (14, 14, .04), material("#404040")).is_shadow_catcher = True
    pad = .06; minx = min(p.x for p in pts) - pad; maxx = max(p.x for p in pts) + pad + .3
    maxy = max(p.y for p in pts) + pad; miny = min(p.y for p in pts) - pad - .08
    if name in NO_SHADOW: miny = max(miny, -1.0)
    W, H = math.ceil((maxx - minx) * PPU), math.ceil((maxy - miny) * PPU)
    shoot(s, cam, o, minx, maxy, W, H, PPU, path + ".png")
    json.dump({"origin": [-minx * PPU, maxy * PPU]}, open(path + ".json", "w"))

def install(src):
    import numpy as np
    from PIL import Image
    from install import clean
    from world import soften
    out = os.path.join(ROOT, "assets/dungeon"); os.makedirs(out, exist_ok=True)
    for t in THEMES:
        for k, n in (("h", HIGH_VARIANTS), ("n", LOW_VARIANTS)):
            imgs = [Image.open(os.path.join(src, f"{t}_{k}{i}.png")).convert("RGBA") for i in range(n)]
            atlas = Image.new("RGBA", (imgs[0].width * n, imgs[0].height))
            for i, im in enumerate(imgs): atlas.paste(im, (i * im.width, 0))
            atlas.save(os.path.join(out, f"{t}_{'sciana' if k == 'h' else 'murek'}.png"))
        a = np.asarray(Image.open(os.path.join(src, f"{t}_p.png")).convert("RGB")).astype(np.float32)
        n = FLOOR_PX; e = a.shape[0] - n; w = np.linspace(0, 1, e)
        a[:, :e] = a[:, :e] * w[None, :, None] + a[:, n:n + e] * (1 - w[None, :, None])
        a[:e, :] = a[:e, :] * w[:, None, None] + a[n:n + e, :] * (1 - w[:, None, None])
        a *= 0.6 if t == "lod" else 1.0    # lód w świetle ognia byłby prześwietlony
        Image.fromarray(a[:n, :n].astype(np.uint8)).save(os.path.join(out, f"{t}_podloga.png"))
    offsets = {}
    for name in PROPS:
        ox, oy = json.load(open(os.path.join(src, name + ".json")))["origin"]
        img = Image.open(os.path.join(src, name + ".png")).convert("RGBA") if name in NO_SHADOW else soften(clean(os.path.join(src, name + ".png")), 30)
        img.save(os.path.join(out, name + ".png")); offsets[name] = [round(-ox), round(-oy)]
    json.dump(offsets, open(os.path.join(out, "offsets.json"), "w"), indent=1)

if __name__ == "__main__":
    if sys.argv[1] == "--install": install(sys.argv[2])
    else:
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in sys.argv[2:] or names(): render(n, sys.argv[1]); print("gotowe", n, flush=True)
