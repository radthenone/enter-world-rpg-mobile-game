"""Lochy: ściany, bramy i podłogi siedmiu krain, rekwizyty, schody i wejścia na mapie świata.

Użycie: python dungeon.py KATALOG_ROBOCZY [nazwy...]   renderuje
        python dungeon.py --install KATALOG_ROBOCZY    składa w assets/dungeon to, co jest w katalogu
Nazwy: KRAINA:h0..h3 (wysoka ściana), KRAINA:n0..n1 (niska), KRAINA:g0..g3 (połówki bramy), KRAINA:p (podłoga) i klucze PROPS.
Lochy są brudne i ponure: materiały idą wprost z mrocznej palety (`common.DAY = False` przy budowie), z konturem jak reszta gry.
Tylko wejścia na mapie świata (DAYLIGHT) mają barwy dzienne.
"""
import glob, json, math, os, random, sys
import bpy
from mathutils import Vector, noise
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import common
from common import *
common.DRAWN = True
from scenery import P, PPU, ZPX, Face, cloth, gold, iron, plank, rock, wood

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
TALL, LOW, GATE = 1.45, 0.34, 1.95
HIGH_VARIANTS, LOW_VARIANTS = 4, 2
FLOOR = 8          # bok powtarzalnej podłogi w kafelkach
FLOOR_PX = 1024
MARGIN = 20        # zapas na wystające kamienie w atlasie ścian


def brick(c, var=0.3):
    # szerokość cegły dzieli kafelek bez reszty, więc rząd ścian nie ma szwów
    return material(c, 0.92, var, 9, 0.55, bricks=(1 / 3, 0.145))

def frost(c="#7fa6c4", rough=0.25): return material(c, rough, 0.3, 4, 0.35)
def bone(c="#a2937a"): return material(c, 0.8, 0.32, 9, 0.3)
def gore(): return material("#5a0a08", 0.3, 0.4, 7, 0.3)
def silk(): return material("#a8a698", 0.9, 0.12, 12, 0.1)

THEMES = {
    "kosci": {"stone": "#4b4038", "trim": "#5d5045", "top": "#0f0b0a", "floor": "earth", "earth": "#3f322a", "pebble": "#57473a"},
    "krypta": {"stone": "#5c5a64", "trim": "#73707c", "top": "#100f14", "floor": "slabs", "slabs": ["#55525b", "#494650", "#605d66"]},
    "zatopione": {"stone": "#4b5246", "trim": "#5d6455", "top": "#0c100c", "floor": "slabs", "slabs": ["#4a5145", "#3f463b", "#545b4c"]},
    "otchlan": {"stone": "#38292a", "trim": "#4e3330", "top": "#0c0708", "floor": "slabs", "slabs": ["#3b2c2d", "#312627", "#453233"]},
    "jaskinia": {"rock": ["#594b40", "#4a3e35"], "top": "#100d0b", "floor": "earth", "earth": "#4a3e33", "pebble": "#65574a"},
    "lod": {"rock": ["#4c6678", "#3a5162"], "top": "#0a1016", "floor": "ice", "earth": "#43586a", "pebble": "#667d8e"},
    "kopalnia": {"rock": ["#4d4a4e", "#3f3c41"], "top": "#0e0d0f", "floor": "earth", "earth": "#463d35", "pebble": "#5e5750"},
}

# ---------- ściany ----------
def skull(at, s, turn=None, tint=None):
    """Czaszka; turn: "l" patrzy na południe, "r" na wschód, bez niego prosto w kamerę."""
    b = bone(tint or "#a99a80"); at = Vector(at)
    out, side = {"l": (P(0, 1), P(1, 0)), "r": (P(1, 0), P(0, 1))}.get(turn, (P(.71, .71), P(.71, -.71)))
    up = Vector((0, 0, 1)); dark = material("#0a0706", .95, .1)
    ball(at, s, b, 2)
    ball(at + out * s * .42 - up * s * .62, s * .58, b, 2, 0, (1, 1, .85))
    for k in (-1, 1): ball(at + out * s * .82 + side * k * s * .38 - up * s * .1, s * .29, dark, 1)
    ball(at + out * s * .98 - up * s * .42, s * .13, dark, 1)
    for k in range(4): box(at + out * s * .98 + side * (k - 1.5) * s * .2 - up * s * .8, (s * .1, s * .1, s * .22), dark)

def femur(a, b, w=.026, tint=None):
    m = bone(tint or "#9a8b72"); a = Vector(a); b = Vector(b); tube(a, b, w, w, m, 6)
    d = (b - a).normalized(); n = d.orthogonal() * w * .7
    for e in (a, b):
        for k in (-1, 1): ball(e + n * k, w * 1.35, m, 1)

def drip(f, u, z, r, mat):
    """Zaciek na ścianie: plama i kilka strużek."""
    ball(f.p(u, z, .02), .13, mat, 2, .15, (1, .25, .8) if f.side == "l" else (.25, 1, .8), r)
    for k in range(5):
        x = u + (k - 2) * .045 + r.uniform(-.01, .01); low = z - r.uniform(.15, .6)
        tube(f.p(x, z, .03), f.p(x + r.uniform(-.01, .01), low, .03), .03, .014, mat, 6); ball(f.p(x, low, .03), .024, mat, 1)

def web(f, u, z, s, right):
    """Pajęczyna w narożniku ściany."""
    k = 1 if right else -1; ends = [(u + k * s * math.cos(a), z - s * math.sin(a)) for a in (0, .4, .8, 1.2, 1.57)]
    for e in ends: tube(f.p(u, z, .03), f.p(*e, .02), .006, .004, silk(), 4)
    for q in (.35, .6, .85):
        pts = [(u + (x - u) * q, z + (y - z) * q) for x, y in ends]
        for a, b in zip(pts, pts[1:]): tube(f.p(*a, .025), f.p(*b, .025), .004, .004, silk(), 4)

def bone_wall(h, variant, high):
    """Ossuarium: rzędy główek kości udowych i czaszek wmurowane w ziemię."""
    r = random.Random(variant * 11 + 3); t = THEMES["kosci"]
    box(P(0, 0, h / 2), (.94, .94, h), rock("#2b221d")); box(P(0, 0, h - .02), (1.0, 1.0, .08), rock(t["top"]))
    tints = ("#8f8069", "#a2937a", "#7d6d58", "#94846a", "#6e5d4a")
    for side in ("l", "r"):
        f = Face(side, -.5, -.5, .5, .5)
        if not high:
            for i in range(9): ball(f.p((i + .5) / 9, .09 + r.uniform(-.02, .02), -.02), .06, bone(r.choice(tints)), 1, .1, rng=r)
            for i in range(4): skull(f.p((i + .5) / 4, .24, -.02), .092, side, r.choice(tints))
            continue
        z = .06
        for row, kind in enumerate(("b", "b", "s", "b", "b", "s", "b", "b", "b")):
            if kind == "s":
                for i in range(5):
                    u = (i + .5) / 5
                    if not (variant == 1 and .22 < u < .78 and row == 2): skull(f.p(u, z + .085, -.02), .088, side, r.choice(tints))
                z += .2
            else:
                for i in range(11):
                    u = (i + .5 + (row % 2) * .5) / 11
                    if u < 1 and not (variant == 1 and .22 < u < .78 and row < 5): ball(f.p(u, z + .04 + r.uniform(-.01, .01), -.01), r.uniform(.045, .056), bone(r.choice(tints)), 1, .12, rng=r)
                z += .115
        f.box(.5, h - .06, 1.0, .1, .1, rock(t["stone"]), 0, 0)
        if variant == 1:     # wnęka z siedzącym szkieletem
            f.arch(.5, .02, .56, .98, rock(t["trim"]), .03); f.arch(.5, .06, .44, .84, material("#060404", .95, .1), .04)
            skull(f.p(.5, .56, .08), .1, side)
            femur(f.p(.5, .16, .08), f.p(.5, .46, .06), .024)
            for k in range(4):
                for g in (-1, 1): tube(f.p(.5, .42 - k * .06, .08), f.p(.5 + g * (.12 - k * .012), .37 - k * .06, .1), .014, .012, bone(), 5)
            for g in (-1, 1): femur(f.p(.5 + g * .06, .12, .08), f.p(.5 + g * .19, .1, .14), .022)
        elif variant == 2:   # słup z czaszek
            for k in range(7): skull(f.p(.5 + (k % 2 - .5) * .05, .12 + k * .185, .05), .115, side, r.choice(tints))
        elif variant == 3: drip(f, .36, 1.12, r, gore()); drip(f, .7, .8, r, gore())

def masonry(name, h, variant, high):
    t = THEMES[name]; r = random.Random(variant * 7 + len(name)); m = brick(t["stone"]); tr = rock(t["trim"])
    box(P(0, 0, h / 2), (1, 1, h), m)
    l, f = Face("l", -.5, -.5, .5, .5), Face("r", -.5, -.5, .5, .5)
    box(P(0, 0, h - 0.03), (1.0, 1.0, 0.1), rock(t["top"]))
    slime = lambda: material("#3d4f1c", .25, .4, 9, .4)
    for s in (l, f):
        s.box(0.5, 0.07, 1.0, 0.14, 0.09, tr, 0, 0)
        s.box(0.5, h - 0.05, 1.0, 0.12, 0.08, tr, 0, 0)
        for _ in range(3 if high else 0):   # pojedyncze wystające cegły
            s.box(r.randrange(3) / 3 + 1 / 6, 0.145 * (r.randrange(2, 8) + 0.5), 0.3, 0.12, 0.05, rock(t["trim"]), 0, 0.012)
        if name == "zatopione":             # osad po wodzie na wszystkich ścianach
            for i in range(9 if high else 5): ball(s.p((i + .5) / (9 if high else 5), r.uniform(.02, .3 if high else .2), -.01), r.uniform(.04, .09), slime(), 2, .2, rng=r)
    if not high:
        for i in range(4): ball(P(r.uniform(-.35, .35), r.uniform(-.35, .35), h), r.uniform(.05, .1), tr, 1, .25, rng=r)
        return
    for s in (l, f):
        if variant == 1:
            if name == "krypta":      # półki z pochówkami
                for z in (.24, .72):
                    s.box(.5, z + .17, .82, .36, .02, material("#07060a", .95, .1), .005, 0); s.box(.5, z - .03, .9, .06, .1, tr, .02)
                    skull(s.p(.2, z + .09, .02), .075, s.side)
                    for k in range(3): femur(s.p(.36 + k * .02, z + .03 + k * .045, .03), s.p(.8 - k * .03, z + .03 + k * .045, .03), .018)
            elif name == "zatopione": # rura ściekowa
                s.arch(.5, .5, .5, .5, tr, .012); tube(s.p(.5, .7, -.05), s.p(.5, .7, .12), .17, .17, iron(), 16); tube(s.p(.5, .7, .1), s.p(.5, .7, .125), .13, .13, material("#050705", .9, .1), 16)
                for k in range(5): tube(s.p(.42 + k * .04, .62, .12), s.p(.42 + k * .04, .0, .1), .03, .045, slime(), 6)
            else:                     # piec za kratą
                s.arch(.5, .24, .54, .8, tr, .012); s.arch(.5, .3, .4, .64, emission("#c23405", .9), .026)
                for i in range(4): s.box(.36 + i * .093, .56, .025, .56, .03, iron(), .04, 0)
        elif variant == 2:    # półfilar
            s.box(0.5, h / 2, 0.26, h, 0.12, brick(t["trim"], 0.2), 0.03)
            s.box(0.5, 0.12, 0.36, 0.24, 0.18, tr, 0.03); s.box(0.5, h - 0.14, 0.36, 0.16, 0.18, tr, 0.03)
            if name == "krypta": skull(s.p(.5, .95, .12), .1, s.side)
            if name == "otchlan":
                for z in (.5, .75, 1.0): tube(s.p(.5, z, .08), s.p(.5, z + .1, .24), .035, .003, iron(), 6)
        elif variant == 3:
            if name == "otchlan":     # pęknięcia z żarem
                z = 0.12; u = 0.5
                while z < 1.2:
                    nu, nz = u + r.uniform(-.12, .12), z + r.uniform(.1, .2)
                    s.beam((u, z), (nu, nz), 0.035, emission("#d8380a", 1.3), 0.012); u, z = min(.85, max(.15, nu)), nz
            elif name == "zatopione":
                drip(s, .3, 1.2, r, slime()); drip(s, .72, 1.0, r, slime())
            else:                     # łańcuchy i pajęczyna
                for u in (0.32, 0.68):
                    for k in range(9): s.box(u, 1.15 - k * 0.07, 0.03 if k % 2 else 0.05, 0.075, 0.03, iron(), 0.03, 0)
                    s.box(u, 0.5, 0.12, 0.05, 0.05, iron(), 0.04)
                web(s, .02, 1.3, .3, True)

def cliff(name, h, variant, high):
    """Lita, poszarpana skała. Wypukłość na brzegach jest wspólna dla wszystkich wariantów, więc rząd nie ma szwów."""
    t = THEMES[name]; ice = name == "lod"; nu, nz = 9, 11 if high else 4
    def bulge(u, z, v):
        ring = Vector((math.cos(u * math.tau) * .55, math.sin(u * math.tau) * .55, z * 2.3))
        own = noise.noise(Vector((u * 4 + v * 9.1, v * 3.7, z * 3.6))) * math.sin(math.pi * u)
        ledge = .035 * math.sin(z * 13 + noise.noise(ring) * 3)
        return .035 + .11 * noise.noise(ring * 1.7) + .16 * own + ledge
    r = random.Random(variant * 13 + len(name)); vs, fs = [], []
    cols = 2 * nu + 1
    for k in range(nz + 1):
        for i in range(cols):
            u = i / nu; e = 0 < i % nu; z = h * k / nz + (r.uniform(-.03, .03) if e and 0 < k < nz else 0)
            out = max(-.06, min(.1, bulge(u % 1, z, variant + (i >= nu) * 5))) + (.03 if k == 0 else -.05 * (k == nz))
            uu = u + (r.uniform(-.03, .03) if e else 0)
            if i < nu: p = P(-.5 + uu, .5 + out, z)
            elif i == nu: p = P(.5 + out * .8, .5 + out * .8, z)
            else: p = P(.5 + out, .5 - (uu - 1), z)
            vs.append(p)
    for k in range(nz):
        for i in range(cols - 1):
            a = k * cols + i; q = (a, a + 1, a + cols + 1, a + cols)
            fs += [(q[0], q[1], q[2]), (q[0], q[2], q[3])] if (i + k) % 2 else [(q[0], q[1], q[3]), (q[1], q[2], q[3])]
    mats = [frost(c, .35) if ice else material(c, .95, .34, 5, .7) for c in t["rock"]]
    o = mesh(vs, fs, mats[0]); o.data.materials.append(mats[1]); o.data.materials.append(rock(t["top"]))
    for i, f in enumerate(o.data.polygons): f.material_index = 2 if i // 2 >= (nz - 1) * (cols - 1) else int(noise.noise(Vector((i // 2 * .37, variant, 0))) > .12)     # górny rząd ginie w mroku, więc nie widać siatki kafelków
    top = rock(t["top"])
    box(P(-.08, -.08, h / 2 - .06), (.8, .8, h - .12), top)
    for i in range(16): ball(P((i % 4 - 1.5) * .23 - .04 + r.uniform(-.03, .03), (i // 4 - 1.5) * .23 - .04 + r.uniform(-.03, .03), h - (.14 if high else .1)), r.uniform(.15, .2), top, 1, .15, (1, 1, .7), r)
    sides = [Face(s, -.5, -.5, .5, .5) for s in ("l", "r")]
    if not high: return
    for f in sides:
        if ice and variant in (1, 3):      # sople
            for i in range(7): u, z = r.uniform(.08, .92), r.uniform(.8, 1.3); tube(f.p(u, z, .1), f.p(u, z - r.uniform(.2, .5), .13), .05, .003, frost("#9dbccd", .1), 5, smooth=False)
        if ice and variant == 2:           # ciało w lodzie
            f.arch(.5, .08, .5, 1.1, frost("#24394a", .08), .12); skull(f.p(.5, .86, .1), .09, f.side, "#7e95a2")
            tube(f.p(.5, .35, .11), f.p(.5, .74, .1), .11, .13, material("#38424e", .7, .3), 8)
            for g in (-1, 1): tube(f.p(.5 + g * .11, .7, .11), f.p(.5 + g * .17, .4, .12), .04, .03, material("#4a5966", .7, .3), 6)
        if name == "jaskinia" and variant == 1: web(f, .04, 1.32, .5, True); web(f, .96, 1.36, .38, False)
        if name == "jaskinia" and variant == 2:   # szczelina z oczami i oprzędem
            f.arch(.5, .1, .5, .8, material("#050404", .95, .1), .11)
            for a, b in ((.44, .42), (.54, .42), (.46, .48), (.52, .48)): ball(f.p(a, b, .12), .014, emission("#c81e10", 1.4), 1)
            web(f, .24, .9, .46, True)
        if name == "jaskinia" and variant == 3:
            for i in range(6): ball(f.p(r.uniform(.2, .8), r.uniform(.5, 1.2), .08), r.uniform(.05, .09), silk(), 2, .08, (1, 1, 1.4), r)
        if name == "kopalnia" and variant in (1, 3):
            f.box(0.5, h / 2, 0.15, h, 0.15, wood("#4a382a"), 0.13); f.box(0.5, h - 0.1, 1.0, 0.14, 0.14, wood("#3d2d21"), 0.13)
            if variant == 3: f.beam((.1, .3), (.5, .95), .09, wood("#3d2d21"), .16); f.beam((.9, .3), (.5, .95), .09, wood("#3d2d21"), .16)
        if name == "kopalnia" and variant == 2:
            for i in range(9): ball(f.p(.5 + (i - 4) * .06 + r.uniform(-.03, .03), .35 + i * .08 + r.uniform(-.06, .06), .08), r.uniform(.03, .06), material("#a87a2a", .35, .3, 20, .2, metal=.8), 1, .3, rng=r)

def wall_block(name, kind, variant):
    high = kind == "h"; h = TALL if high else LOW
    if name == "kosci": bone_wall(h, variant, high)
    elif "rock" in THEMES[name]: cliff(name, h, variant, high)
    else: masonry(name, h, variant, high)

# ---------- bramy ----------
def gate(name, k):
    """Połówka bramy na jeden kafelek przejścia szerokiego na dwa: 0, 1 w poprzek osi x (zachodnia, wschodnia), 2, 3 w poprzek osi y."""
    t = THEMES[name]; g = 1 if k % 2 == 0 else -1; r = random.Random(k + len(name))
    def q(u, v, z): return P(g * u, v, z) if k < 2 else P(v, g * u, z)      # u od słupa (-.5) do środka przejścia (.5)
    def size(a, b, c): return (a, b, c) if k < 2 else (b, a, c)
    arc = [(-.44 + .94 * (1 - math.cos(a)), 1.05 + .6 * math.sin(a)) for a in [math.pi / 2 * i / 5 for i in range(6)]]
    look = "l" if k < 2 else "r"
    if name == "kopalnia":
        w = wood("#4a382a"); box(q(-.44, 0, .8), size(.2, .2, 1.6), w, bevel=.02); box(q(.03, 0, 1.66), size(1.14, .24, .2), w, bevel=.02)
        beam(q(-.4, 0, 1.15), q(-.02, 0, 1.58), .12, w); box(q(-.44, 0, .5), size(.23, .23, .05), iron())
    elif name == "kosci":     # łuk z żeber na słupie czaszek
        box(q(-.44, 0, .5), size(.2, .2, 1.0), rock("#2b221d"))
        for i in range(6): skull(q(-.44 + r.uniform(-.02, .02), .08, .1 + i * .18), .125, look); skull(q(-.36, 0, .1 + i * .18), .11, "r" if k < 2 else "l")
        for v in (-.09, 0.09):
            for a, b in zip(arc, arc[1:]): tube(q(a[0], v, a[1]), q(b[0], v, b[1]), .07 - .03 * (b[0] + .5), .07 - .03 * (b[0] + .5), bone("#8f8069"), 8)
        for a in arc[1:5]: tube(q(a[0], .09, a[1]), q(a[0] + .06, .12, a[1] - .26), .028, .004, bone(), 6)
        if g > 0: skull(q(.5, .12, 1.68), .17, look)
    elif "rock" in t:
        m = [frost(c, .35) if name == "lod" else material(c, .95, .34, 5, .7) for c in t["rock"]]
        for i in range(6): ball(q(-.46 + r.uniform(-.03, .03), r.uniform(-.05, .05), .08 + i * .2), r.uniform(.19, .24), m[i % 2], 1, .16, rng=r)
        for i, a in enumerate(arc): ball(q(a[0], r.uniform(-.03, .03), a[1] + .1), r.uniform(.17, .22), m[i % 2], 1, .16, rng=r)
        for a in arc[1:]:
            if name == "lod" or r.random() < .5: tube(q(a[0], .05, a[1]), q(a[0], .05, a[1] - r.uniform(.15, .4)), .05, .003, frost("#9dbccd", .1) if name == "lod" else m[0], 6, smooth=False)
        if name == "jaskinia":
            ends = [(-.4 + .62 * math.cos(w), 1.5 - .62 * math.sin(w)) for w in (.25, .55, .9, 1.25, 1.5)]
            for e in ends: tube(q(-.4, .14, 1.5), q(e[0], .14, e[1]), .006, .004, silk(), 4)
            for w in (.35, .6, .85):
                pts = [(-.4 + (x + .4) * w, 1.5 + (z - 1.5) * w) for x, z in ends]
                for c, d in zip(pts, pts[1:]): tube(q(c[0], .14, c[1]), q(d[0], .14, d[1]), .004, .004, silk(), 4)
    else:
        m = brick(t["trim"], .25); tr = rock(t["trim"])
        box(q(-.46, 0, .55), size(.24, .34, 1.1), m, bevel=.012); box(q(-.46, 0, .08), size(.32, .42, .16), tr, bevel=.02); box(q(-.46, 0, 1.08), size(.3, .4, .1), tr, bevel=.02)
        for i, (a, b) in enumerate(zip(arc, arc[1:])):
            beam(q(a[0], 0, a[1] + .12), q(b[0], 0, b[1] + .12), .32, rock(t["trim"] if i % 2 else t["stone"]), .26, .02)
        if name == "krypta" and g > 0: skull(q(.48, .18, 1.72), .15, look)
        if name == "otchlan":
            for i in range(3): tube(q(-.46 + i * .4, 0, 1.4 + i * .16), q(-.46 + i * .4, 0, 1.75 + i * .1), .06, .003, iron(), 6)
        if name == "zatopione":
            for a in arc[1:]: tube(q(a[0], .16, a[1]), q(a[0] + .01, .16, a[1] - r.uniform(.1, .45)), .03, .008, material("#3d4f1c", .25, .4, 9, .4), 6)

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
        extra = {"krypta": ("#6f695f", 26), "zatopione": ("#3d4f1c", 130), "otchlan": ("#231a1c", 40)}[name]
        for i in range(extra[1]):
            s = r.uniform(.02, .06); m = material(extra[0], 0.95, 0.4, 14, 0.5); seed = r.random()
            wrapped(r.uniform(0, n), r.uniform(0, n), 1, lambda a, b: ball(P(a, b, .05), s, m, 1, .2, (1, 1, .5), random.Random(seed)))
        if name == "otchlan":
            for i in range(9):   # świecące szczeliny
                x, y = r.uniform(0, n), r.uniform(0, n); a = r.random() * 6.28; path = [(x, y)]
                for k in range(6): a += r.uniform(-.7, .7); path.append((path[-1][0] + math.cos(a) * .22, path[-1][1] + math.sin(a) * .22))
                hot = emission("#c8330a", .9)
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
                        for dy in (-n, 0, n): beam(P(ax + dx, ay + dy, -.05), P(bx + dx, by + dy, -.05), .02, frost("#86a0b0", .2), .01, bevel=0)
        if name == "kosci":      # wdeptane kości, żebra i czaszki
            for i in range(210):
                x, y, a, w = r.uniform(0, n), r.uniform(0, n), r.random() * 3.14, r.uniform(.08, .2); c = r.choice(("#7a6b56", "#8f8069", "#665746"))
                wrapped(x, y, 1, lambda p, q: femur(P(p - math.cos(a) * w, q - math.sin(a) * w, -.04), P(p + math.cos(a) * w, q + math.sin(a) * w, -.035), .022, c))
            for i in range(44):
                c = r.choice(("#7a6b56", "#8f8069")); s = r.uniform(.08, .115)
                wrapped(r.uniform(0, n), r.uniform(0, n), 1, lambda p, q: skull(P(p, q, -.03), s, None, c))
        if name == "kopalnia":
            for i in range(9):
                x, y = r.uniform(0, n), r.uniform(0, n); a = r.random() * 3.14; m = plank(r.choice(("#54402f", "#48382b")))
                wrapped(x, y, 1, lambda p, q: box(P(p, q, -.03), (r.uniform(.8, 1.0), .15, .05), m, (0, 0, a), .008))

def mushroom(x, y, z, k, r):
    tube(P(x, y, z), P(x, y, z + .13 * k), .018 * k, .014 * k, bone("#8f9a78"), 6)
    tube(P(x, y, z + .11 * k), P(x, y, z + .17 * k), .075 * k, .01, emission(r.choice(("#5f8a3a", "#7d9a42")), .7), 10)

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

def skull_pile():
    r = random.Random(7); tints = ("#8f8069", "#a2937a", "#7d6d58")
    for ring, (n, d, z) in enumerate(((9, .36, .07), (6, .24, .19), (4, .13, .31), (1, 0, .43))):
        for i in range(n): a = math.tau * i / n + ring * .5; skull(P(math.cos(a) * d, math.sin(a) * d, z), .105, r.choice((None, "l", "r")), r.choice(tints))
    for i in range(7): a = r.random() * 6.28; femur(P(math.cos(a) * .3, math.sin(a) * .3, .04), P(math.cos(a) * .52, math.sin(a) * .52 , .02), .022)

def stake():
    """Pal z nabitą czaszką i szmatą we krwi."""
    tube(P(0, 0, 0), P(.03, 0, 1.1), .05, .025, wood("#33261c"), 7); skull(P(.03, .02, 1.1), .13); femur(P(-.2, .02, .78), P(.24, .02, .84), .026)
    mesh([P(-.14, .05, .8), P(.16, .05, .82), P(.12, .07, .38), P(-.02, .07, .5), P(-.1, .07, .34)], [(0, 1, 2, 3, 4)], cloth("#4a1512"))
    for i in range(5): a = i * 1.3; ball(P(math.cos(a) * .12, math.sin(a) * .12, .02), .08, rock("#3f342c"), 1, .25, rng=random.Random(i))

def altar():
    st = rock("#4b4038"); r = random.Random(4)
    box(P(0, 0, .07), (1.3, .92, .14), rock("#3b322c"), bevel=.03); box(P(0, 0, .3), (.9, .54, .36), st, bevel=.03); box(P(0, 0, .53), (1.12, .72, .12), rock("#5d5045"), bevel=.03)
    ball(P(0, 0, .59), .28, gore(), 2, .1, (1.4, .8, .06), r); skull(P(-.38, .1, .69), .1); skull(P(.4, -.12, .69), .09)
    for u in (-.3, -.12, .1, .26): tube(P(u, .365, .58), P(u, .37, .58 - r.uniform(.15, .4)), .035, .015, gore(), 6)
    for x, y, h in ((-.46, -.2, .16), (.46, .22, .12), (.3, -.26, .2), (-.2, -.26, .1)):
        tube(P(x, y, .58), P(x, y, .58 + h), .035, .03, bone("#b5a888"), 8); ball(P(x, y, .62 + h), .026, emission("#ffb040", 2.0), 1, 0, (1, 1, 1.8))

def column(m, trim, extra=None):
    box(P(0, 0, .1), (.62, .62, .2), rock(trim), bevel=.03); tube(P(0, 0, .2), P(0, 0, 1.75), .2, .18, m, 14); box(P(0, 0, 1.8), (.56, .56, .16), rock(trim), bevel=.03)
    if extra: extra()

def bone_column():
    r = random.Random(3); tube(P(0, 0, 0), P(0, 0, 1.8), .17, .14, rock("#2b221d"), 12)
    for k in range(10):
        for i in range(8):
            a = math.tau * (i + (k % 2) * .5) / 8; at = P(math.cos(a) * .19, math.sin(a) * .19, .1 + k * .175)
            if math.cos(a) + math.sin(a) < -.6: continue
            if k % 3 == 1: skull(at, .092, None, r.choice(("#8f8069", "#a2937a")))
            else: ball(at, .062, bone(r.choice(("#8f8069", "#7d6d58"))), 1, .1, rng=r)
    for i in range(6): a = math.tau * i / 6 + .3; femur(P(math.cos(a) * .24, math.sin(a) * .24, .3), P(math.cos(a) * .36, math.sin(a) * .36, .0), .03)

def coffin():
    w = plank("#3b2a20"); pts = ((-.17, -.62), (.17, -.62), (.28, -.28), (.15, .62), (-.15, .62), (-.28, -.28)); n = len(pts)
    for i in range(n): a, b = pts[i], pts[(i + 1) % n]; beam(P(*a, .17), P(*b, .17), .04, w, .32)
    mesh([P(x, y, .05) for x, y in pts], [tuple(reversed(range(n)))], material("#0a0706", .95, .1))
    skull(P(0, -.42, .2), .1); femur(P(0, -.28, .16), P(0, .05, .14), .03)
    for k in range(4): tube(P(-.13, -.24 + k * .07, .17), P(.13, -.24 + k * .07, .17), .017, .017, bone(), 5)
    for x in (-.06, .06): femur(P(x, .08, .14), P(x, .46, .12), .024)
    o = mesh([P(x * 1.05 + .42, y * 1.02 + .1, z) for z in (.03, .09) for x, y in pts], [tuple(range(n)), tuple(range(n, 2 * n))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], w)

def candles():
    r = random.Random(2)
    for i in range(8):
        a = r.random() * 6.28; d = r.uniform(.04, .26); x, y, h = math.cos(a) * d, math.sin(a) * d, r.uniform(.08, .34)
        tube(P(x, y, 0), P(x, y, h), .045, .038, bone("#b5a888"), 9); ball(P(x, y, .01), .07, bone("#a5987a"), 1, 0, (1, 1, .3)); ball(P(x, y, h + .05), .026, emission("#ffb040", 2.2), 1, 0, (1, 1, 1.9))
    skull(P(.02, .12, .08), .09)

def cage():
    """Żelazna klatka na słupie ze szczątkami."""
    w = wood("#2e231b"); beam(P(-.3, 0, 0), P(-.3, 0, 1.9), .12, w); beam(P(-.36, 0, 1.84), P(.24, 0, 1.84), .1, w); beam(P(-.28, 0, 1.45), P(.0, 0, 1.8), .07, w)
    tube(P(.12, 0, 1.5), P(.12, 0, 1.82), .014, .014, iron(), 6)
    for z, q in ((.55, .2), (.95, .22), (1.32, .16)):
        for i in range(10): a, b = math.tau * i / 10, math.tau * (i + 1) / 10; tube(P(.12 + math.cos(a) * q, math.sin(a) * q, z), P(.12 + math.cos(b) * q, math.sin(b) * q, z), .018, .018, iron(), 5)
    for i in range(10):
        a = math.tau * i / 10; pts = [P(.12 + math.cos(a) * q, math.sin(a) * q, z) for z, q in ((.55, .2), (.95, .22), (1.32, .16), (1.5, .01))]
        for p, q in zip(pts, pts[1:]): tube(p, q, .011, .011, iron(), 5)
    tube(P(.12, 0, .54), P(.12, 0, .57), .2, .2, iron(), 12); skull(P(.14, .06, .96), .095); femur(P(.12, 0, .6), P(.13, .03, .86), .03); femur(P(.03, .05, .6), P(.22, .1, .62), .025)

def cocoon():
    r = random.Random(5)
    ball(P(0, 0, .5), .25, silk(), 3, .05, (1, 1, 2.0), r); ball(P(.02, .02, .98), .15, silk(), 2, .06, (1, 1, 1.1), r)
    for i in range(14): a = r.random() * 6.28; z = r.uniform(.25, 1.0); tube(P(math.cos(a) * .2, math.sin(a) * .2, z), P(math.cos(a) * r.uniform(.4, .6), math.sin(a) * r.uniform(.4, .6), 0), .008, .006, silk(), 4)
    for i in range(9): z = .2 + i * .09; a = i * .9; tube(P(math.cos(a) * .27, math.sin(a) * .27, z), P(math.cos(a + 1.6) * .27, math.sin(a + 1.6) * .27, z + .05), .012, .012, material("#8a8878", .9, .1), 4)
    tube(P(.2, .16, .34), P(.33, .26, .22), .035, .03, material("#6a5546", .8, .2), 6)      # ręka ofiary

def eggs():
    r = random.Random(8)
    for i in range(11): a = i * 2.4; d = .09 * math.sqrt(i) ; k = r.uniform(.09, .14); ball(P(math.cos(a) * d, math.sin(a) * d, k * .9), k, material(r.choice(("#8f9a78", "#a0a68a", "#7c8a68")), .3, .25, 8, .2), 2, .03, (1, 1, 1.35), r)
    for i in range(12): a = r.random() * 6.28; tube(P(math.cos(a) * .2, math.sin(a) * .2, .16), P(math.cos(a) * .46, math.sin(a) * .46, 0), .007, .005, silk(), 4)

def frozen():
    r = random.Random(4); ice = frost("#6d8fa6", .1)
    for x, y, h, w in ((0, 0, 1.25, .3), (-.2, .12, .8, .2), (.22, .06, .7, .2), (.05, .26, .45, .18)): tube(P(x, y, 0), P(x * 1.15, y * 1.1, h), w, w * .55, ice, 6, smooth=False)
    skull(P(.1, .16, .98), .1, None, "#8ba0ac"); tube(P(.09, .16, .5), P(.1, .15, .88), .12, .13, material("#3a4652", .6, .3), 8)
    tube(P(.2, .2, .82), P(.36, .3, .6), .04, .03, material("#5a6a76", .6, .3), 6)

def timbers():
    r = random.Random(3)
    for i, (y, z) in enumerate(((-.22, .09), (0, .09), (.22, .09), (-.11, .26), (.11, .26), (0, .43))): tube(P(-.55 + r.uniform(-.06, .06), y, z), P(.55 + r.uniform(-.06, .06), y, z), .1, .095, wood(r.choice(("#4a382a", "#3d2d21"))), 9)

def mine_lamp():
    w = wood("#3d2d21"); beam(P(0, 0, 0), P(0, 0, 1.35), .1, w); beam(P(-.04, 0, 1.3), P(.32, 0, 1.3), .07, w); beam(P(.02, 0, 1.05), P(.2, 0, 1.28), .05, w)
    tube(P(.28, 0, 1.16), P(.28, 0, 1.28), .012, .012, iron(), 5); tube(P(.28, 0, .92), P(.28, 0, .96), .08, .08, iron(), 10); tube(P(.28, 0, 1.12), P(.28, 0, 1.18), .085, .02, iron(), 10); ball(P(.28, 0, 1.04), .07, emission("#ffa63a", 2.0), 2, 0, (1, 1, 1.25))

def moss_column():
    r = random.Random(6)
    for i in range(26): a = r.uniform(-.8, 2.4); z = r.uniform(.15, .8); ball(P(math.cos(a) * .2, math.sin(a) * .2, z), r.uniform(.04, .08), material("#3d4f1c", .25, .4, 9, .4), 2, .2, rng=r)

def spike_column():
    for z in (.55, .95, 1.35):
        tube(P(0, 0, z - .03), P(0, 0, z + .03), .225, .225, iron(), 14)
        for i in range(8): a = math.tau * i / 8; tube(P(math.cos(a) * .2, math.sin(a) * .2, z), P(math.cos(a) * .36, math.sin(a) * .36, z + .06), .03, .002, iron(), 5)

PROPS = {
    "stos_czaszek": skull_pile, "pal": stake, "oltarz": altar, "kolumna_kosci": bone_column, "trumna": coffin, "swiece": candles, "klatka": cage,
    "kokon": cocoon, "jaja": eggs, "zamarzniety": frozen, "belki": timbers, "lampa_gornicza": mine_lamp,
    "kolumna": lambda: column(brick("#5c5a64"), "#73707c"), "kolumna_mech": lambda: column(brick("#4b5246"), "#5d6455", moss_column),
    "kolumna_otchlan": lambda: column(rock("#38292a"), "#4e3330", spike_column),
    "kosci": bones, "sarkofag": sarcophagus, "urny": urns, "stalagmit": lambda: stalagmites(("#64574b", "#57493f", "#716255")),
    "krysztal": lambda: stalagmites(("#8fc4e4", "#b7def0", "#6aa2cc"), True), "obsydian": lambda: stalagmites(("#2c2026", "#3a262a", "#21191e")),
    "grzyby": mushrooms, "wozek": cart, "zlamany_filar": broken_pillar, "kosz_ognia": brazier, "skrzynia": lambda: coffer(False),
    "skrzynia_otwarta": lambda: coffer(True), "schody_dol": stairs_down, "schody_gora": stairs_up, "portal": portal_ring,
    "wejscie_jaskinia": cave_mouth, "wejscie_brama": sunken_gate,
}
NO_SHADOW = ("schody_dol",)
DAYLIGHT = ("wejscie_jaskinia", "wejscie_brama")

def names():
    walls = [f"{t}:{k}{i}" for t in THEMES for k, n in (("h", HIGH_VARIANTS), ("n", LOW_VARIANTS), ("g", 4)) for i in range(n)]
    return walls + [f"{t}:p" for t in THEMES] + list(PROPS)

def camera(rot):
    s = bpy.context.scene; cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
    o = bpy.data.objects.new("c", cam); s.collection.objects.link(o); s.camera = o; o.rotation_euler = rot
    return s, cam, o

def gloom(sun, ambient, day=False):
    """Światło jak w całej grze, tylko w lochach niebo jest szare zamiast niebieskiego."""
    lights(sun, ambient)
    if not day: bpy.context.scene.world.node_tree.nodes["Background"].inputs[0].default_value = (.62, .6, .66, 1)

def shoot(s, cam, o, minx, maxy, W, H, ppu, path, rim=True):
    s.render.resolution_x = W; s.render.resolution_y = H
    cam.sensor_fit = "HORIZONTAL" if W >= H else "VERTICAL"; cam.ortho_scale = max(W, H) / ppu
    o.location = o.rotation_euler.to_matrix() @ Vector((minx + W / ppu / 2, maxy - H / ppu / 2, 30))
    render_drawn(path, .2, .85, rim)

def render(name, out):
    import common
    common._cache.clear(); day = name in DAYLIGHT
    def build(make, *args):      # kolory lochu są mroczne, a oświetlenie i kontur jak w całej grze
        common.DAY = day; make(*args); common.DAY = True
    iso = (math.radians(60), 0, math.radians(45)); path = os.path.join(out, name.replace(":", "_"))
    if name.endswith(":p"):
        reset(32); build(floor, name[:-2]); gloom(3.4, 0.95)
        # jeden kafelek zapasu na zszycie szumu materiałów
        s, cam, o = camera((0, 0, 0)); ppu = FLOOR_PX / FLOOR; side = FLOOR_PX + int(ppu)
        return shoot(s, cam, o, 0, 0, side, side, ppu, path + ".png")
    if ":" in name:
        theme, k = name.split(":"); variant = int(k[1:]); h = {"h": TALL, "n": LOW, "g": GATE}[k[0]]
        reset(40); build(*((gate, theme, variant) if k[0] == "g" else (wall_block, theme, k[0], variant)))
        shift = Vector((3.0 * variant if k[0] != "g" else 0, 0, 0))   # inny wycinek szumu, te same cegły
        for ob in bpy.context.scene.collection.objects: ob.location += shift
        gloom(3.4, 0.95); s, cam, o = camera(iso)
        at = o.rotation_euler.to_matrix().transposed() @ shift
        W = 256 + 2 * MARGIN; H = 128 + math.ceil(h * ZPX) + 2 * MARGIN
        return shoot(s, cam, o, at.x - W / PPU / 2, at.y + (64 + math.ceil(h * ZPX) + MARGIN) / PPU, W, H, PPU, path + ".png", False)      # bez konturu z zewnątrz, bo klocki stoją jeden przy drugim
    reset(40); build(PROPS[name]); gloom(*((2.9, 0.75, True) if day else (3.6, 0.9))); s, cam, o = camera(iso); bpy.context.view_layer.update()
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
    """Podmienia tylko to, co jest wyrenderowane w katalogu roboczym."""
    import numpy as np
    from PIL import Image
    from install import clean
    from world import soften
    out = os.path.join(ROOT, "assets/dungeon"); os.makedirs(out, exist_ok=True)
    has = lambda name: os.path.exists(os.path.join(src, name + ".png"))
    for t in THEMES:
        for k, n, part in (("h", HIGH_VARIANTS, "sciana"), ("n", LOW_VARIANTS, "murek"), ("g", 4, "brama")):
            if not all(has(f"{t}_{k}{i}") for i in range(n)): continue
            imgs = [Image.open(os.path.join(src, f"{t}_{k}{i}.png")).convert("RGBA") for i in range(n)]
            atlas = Image.new("RGBA", (imgs[0].width * n, imgs[0].height))
            for i, im in enumerate(imgs): atlas.paste(im, (i * im.width, 0))
            atlas.save(os.path.join(out, f"{t}_{part}.png"))
        if not has(t + "_p"): continue
        a = np.asarray(Image.open(os.path.join(src, f"{t}_p.png")).convert("RGB")).astype(np.float32)
        n = FLOOR_PX; e = a.shape[0] - n; w = np.linspace(0, 1, e)
        a[:, :e] = a[:, :e] * w[None, :, None] + a[:, n:n + e] * (1 - w[None, :, None])
        a[:e, :] = a[:e, :] * w[:, None, None] + a[n:n + e, :] * (1 - w[:, None, None])
        Image.fromarray(a[:n, :n].astype(np.uint8)).save(os.path.join(out, f"{t}_podloga.png"))
    path = os.path.join(out, "offsets.json"); offsets = json.load(open(path)) if os.path.exists(path) else {}
    for name in PROPS:
        if not has(name): continue
        ox, oy = json.load(open(os.path.join(src, name + ".json")))["origin"]
        img = Image.open(os.path.join(src, name + ".png")).convert("RGBA") if name in NO_SHADOW else soften(clean(os.path.join(src, name + ".png")), 30)
        img.save(os.path.join(out, name + ".png")); offsets[name] = [round(-ox), round(-oy)]
    json.dump(offsets, open(path, "w"), indent=1)

if __name__ == "__main__":
    if sys.argv[1] == "--install": install(sys.argv[2])
    else:
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in sys.argv[2:] or names(): render(n, sys.argv[1]); print("gotowe", n, flush=True)
