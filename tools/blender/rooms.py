"""Części, z których gra składa wnętrza budynków: moduły ścian, podłogi, schody, drzwi i dodatkowe meble.

Układ jak w scenery.py. Ściana to moduł jednego kafelka, stoi na krawędzi y = 0, a jej lico patrzy na południe (+y).
Nazwa z końcówką `_w` to ten sam model obrócony licem na wschód (+x). `niski_*` to dolny skrawek ściany, który gra
pokazuje, gdy pełna ściana zasłaniałaby postać. Podłogi (`podloga_*`) to kwadraty 4 na 4 kafelki widziane z góry,
bez widocznego szwu przy powtarzaniu. Składa je scripts/world/interior.gd według scripts/world/floor_plans.gd.

    python tools/blender/rooms.py KATALOG [nazwy...]
    python tools/blender/rooms.py --install KATALOG
"""
import glob, json, math, os, random, shutil, sys
import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector
from PIL import Image, ImageDraw
import common, kit, scenery
from common import ball, beam, box, emission, golden, layers, lights, material, mesh, reset, tube
from kit import K, M, N, V
from scenery import P, PPU, cloth, gold, iron, plank, plaster, rock, stone, wood

H, T, LOW = 2.6, 0.14, 0.3            # wysokość i grubość ściany, wysokość skrawka
GAP, TOP = 0.42, 1.78                 # połowa szerokości i wysokość przejścia
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))

def cut(objects, x=None, z=None):
    """Zostawia z modeli tylko część w podanym zakresie x i z."""
    bpy.context.view_layer.update()
    for o in objects:
        data = o.data.copy(); data.transform(o.matrix_world); o.data = data; o.matrix_world = Matrix.Identity(4)
        bm = bmesh.new(); bm.from_mesh(data)
        for axis, span in ((0, x), (2, z)):
            if span:
                for value, sign in ((span[0], -1), (span[1], 1)):
                    co, no = Vector((0, 0, 0)), Vector((0, 0, 0)); co[axis] = value; no[axis] = sign
                    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no, clear_outer=True)
        bm.to_mesh(data); bm.free()

# ---------- ściany ----------
def _kit_rows(*rows):
    def face():
        tall = H / len(rows); out = []
        for i, kind in enumerate(rows):
            out += V(f"Wall_{kind}" if "_" in kind else f"Wall_{kind}_Straight", 0, -0.02, i * tall, (M, M, tall / 3))
        return out
    return face

def _castle():
    return [box(P(0, -0.03, H / 2), (1, 0.06, H), stone("#8a8790")), box(P(0, 0.0, 0.14), (1, 0.06, 0.28), rock("#6f6c76"), bevel=0.012),
            box(P(0, 0.0, 2.2), (1, 0.05, 0.09), rock("#96929c"), bevel=0.012)]

def _panels():
    out = [box(P(0, -0.03, H / 2), (1, 0.06, H), plaster("#a89878")), box(P(0, 0, 1.12), (1, 0.07, 0.08), wood("#3a2618"), bevel=0.012), box(P(0, 0, 0.07), (1, 0.06, 0.14), wood("#33210f"), bevel=0.01)]
    for i in range(4): out.append(box(P(-0.375 + i * 0.25, -0.005, 0.6), (0.236, 0.03, 0.98), plank(("#5a3a24", "#523420", "#61402a", "#553722")[i]), bevel=0.012))
    return out

STYLES = {     # lico ściany, kolor korpusu widocznego od góry, kolor obramowań
    "tynk": (_kit_rows("Plaster"), "#4a3022", "#4a3022"), "krata": (_kit_rows("Plaster_WoodGrid"), "#4a3022", "#4a3022"),
    "karczma": (_kit_rows("UnevenBrick", "Plaster_WoodGrid"), "#4a3022", "#3e281b"), "mur": (_kit_rows("UnevenBrick", "Plaster"), "#5a4a3c", "#4a3022"),
    "kamien": (_kit_rows("UnevenBrick", "UnevenBrick"), "#6a6468", "#77737a"), "zamek": (_castle, "#7d7a84", "#96929c"), "boazeria": (_panels, "#3a2618", "#3a2618"),
}
STONY = ("kamien", "zamek")

def _trim(style): return rock(STYLES[style][2]) if style in STONY else wood(STYLES[style][2])

def _body(style):
    """Pełny moduł: lico, grubość i belka na wierzchu."""
    face, core, _ = STYLES[style]; top = rock(core) if style in STONY else wood(core)
    return face() + [box(P(0, -T / 2 - 0.03, H / 2), (1, T - 0.06, H), top), box(P(0, -T / 2 + 0.01, H + 0.03), (1.0, T + 0.05, 0.07), _trim(style))]

def full(style): _body(style)

def low(style, gate=False):
    parts = _body(style)
    if gate:
        copy = [o.copy() for o in parts]
        for o in copy: bpy.context.scene.collection.objects.link(o)
        cut(parts, (-0.5, -GAP), (0, LOW)); cut(copy, (GAP, 0.5), (0, LOW))
        for s in (-1, 1): box(P(s * (0.5 + GAP) / 2, -T / 2 + 0.01, LOW + 0.02), (0.5 - GAP + 0.02, T + 0.05, 0.05), _trim(style))
    else:
        cut(parts, (-0.5, 0.5), (0, LOW)); box(P(0, -T / 2 + 0.01, LOW + 0.02), (1.0, T + 0.05, 0.05), _trim(style))

def _opened(style, bottom, top, half):
    """Ściana z otworem: cztery wycinki tego samego modułu."""
    for x, z in (((-0.5, -half), None), ((half, 0.5), None), ((-half, half), (top, H + 1))) + ((((-half, half), (0, bottom)),) if bottom else ()): cut(_body(style), x, z)

def _arch(half, spring, top, mat, front=0.03, back=-T):
    """Wypełnienie rogów nad łukiem i ościeże."""
    n = 12; arc = [(half * math.cos(math.pi * i / n), spring + (top - spring) * math.sin(math.pi * i / n)) for i in range(n + 1)]
    outer = [(max(-half, min(half, x * 1.6)), top) if i not in (0, n) else (x, z) for i, (x, z) in enumerate(arc)]
    for i in range(n):
        a, b, c, d = arc[i], arc[i + 1], outer[i + 1], outer[i]
        q = [P(x, y, z) for y in (front, back) for x, z in (a, b, c, d)]
        mesh(q, [(0, 1, 2, 3), (7, 6, 5, 4), (0, 4, 5, 1), (3, 2, 6, 7)], mat)
    for i in range(n): beam(P(arc[i][0], front, arc[i][1]), P(arc[i + 1][0], front, arc[i + 1][1]), 0.05, mat, 0.06)

def door(style):
    _opened(style, 0, TOP, GAP); t = _trim(style); _arch(GAP, TOP - 0.34, TOP, t)
    for s in (-1, 1): box(P(s * (GAP + 0.02), -T / 2 + 0.02, (TOP - 0.3) / 2), (0.08, T + 0.07, TOP - 0.3), t, bevel=0.01)
    box(P(0, 0.02, TOP + 0.05), (GAP * 2 + 0.14, 0.09, 0.1), t, bevel=0.012)

def window(style):
    if style in STONY:
        _opened(style, 0.95, 2.05, 0.24); t = _trim(style); _arch(0.24, 1.7, 2.05, t, 0.02); pane = 0.22
    else:
        _opened(style, 0.95, 1.9, 0.3); t = _trim(style); _arch(0.3, 1.65, 1.9, t, 0.02); pane = 0.28
    glass = material("#9fb6d8", 0.3, 0.1); glass.pass_index = 1
    box(P(0, -T + 0.03, 1.5), (pane * 2 + 0.06, 0.02, 1.1), emission("#c9dcf2", 0.75)); lead = wood("#2a1d15")
    box(P(0, -T + 0.06, 1.5), (0.03, 0.03, 1.1), lead)
    for z in (1.2, 1.5, 1.78): box(P(0, -T + 0.06, z), (pane * 2, 0.03, 0.025), lead)
    box(P(0, 0.04, 0.94), (pane * 2 + 0.2, 0.16, 0.06), t, bevel=0.012)

def counter_window(style):
    """Okienko gildii: otwór nad ladą, bez szyby, z daszkiem i pergaminem."""
    _opened(style, 0.72, 1.72, 0.43); t = wood("#4a2f1c")
    box(P(0, 0.05, 0.75), (1.0, 0.42, 0.07), plank("#6a4527"), bevel=0.015); box(P(0, 0.05, 0.36), (0.98, 0.12, 0.7), plank("#4a2f1d"), bevel=0.01)
    for x in (-0.24, 0.24): box(P(x, 0.115, 0.38), (0.38, 0.02, 0.5), plank("#5d3c25"), bevel=0.012)
    for s in (-1, 1): box(P(s * 0.46, 0.0, 1.24), (0.08, 0.2, 1.0), t, bevel=0.012); box(P(s * 0.36, 0.02, 1.66), (0.18, 0.05, 0.05), t, (0, s * 0.8, 0))
    box(P(0, 0.12, 1.78), (1.06, 0.34, 0.07), plank("#5d3c25"), (0.3, 0, 0), bevel=0.012)
    box(P(0, 0.06, 2.12), (0.62, 0.05, 0.36), plank("#33210f"), bevel=0.015); box(P(0, 0.09, 2.12), (0.26, 0.02, 0.24), cloth("#d8c79a"), bevel=0.006)
    ball(P(0.0, 0.11, 2.02), 0.035, cloth("#8a1e22"), 2); box(P(-0.2, 0.12, 0.795), (0.2, 0.15, 0.012), cloth("#d8c79a"), (0, 0, 0.2)); K("Candle_1", 0.33, 0.12, 0.785, 0.6)

def post(tall): box(P(-T / 2, -T / 2, tall / 2), (T + 0.07, T + 0.07, tall), POST, bevel=0.015)
def make_post(style, tall):
    global POST
    POST = rock(STYLES[style][1]) if style in STONY else wood(STYLES[style][2]); post(tall)

def leaf(kind, state):
    """Skrzydło drzwi: zamknięte, otwarte (przy ościeżu) albo jego dolny skrawek."""
    w = GAP * 2 - 0.02; r = random.Random(5); start = len(bpy.data.objects); made = []
    if kind == "krata":
        for i in range(6): made.append(tube(P(-0.35 + i * 0.14, 0, 0), P(-0.35 + i * 0.14, 0, 1.6), 0.02, 0.02, iron(), 6))
        for z in (0.25, 0.8, 1.35): made.append(box(P(0, 0, z), (w, 0.05, 0.06), iron()))
    else:
        tones = ("#6a4326", "#5f3b21", "#70492b") if kind == "drewno" else ("#4a2c1c", "#422718", "#523222")
        for i in range(6):
            x = -w / 2 + (i + 0.5) * w / 6; tall = TOP - 0.34 + 0.32 * math.sqrt(max(0.0, 1 - (x / (w / 2)) ** 2))
            made.append(box(P(x, 0, tall / 2), (w / 6 - 0.006, 0.05, tall), plank(r.choice(tones)), bevel=0.006))
        for z in (0.3, 1.2): made.append(box(P(0, 0.035, z), (w * 0.94, 0.025, 0.07), iron() if kind == "drewno" else gold(), bevel=0.006))
        made.append(ball(P(w * 0.36, 0.06, 0.78), 0.035, gold(), 2)); made.append(box(P(w * 0.36, 0.035, 0.68), (0.09, 0.02, 0.18), iron()))
    bpy.context.view_layer.update()
    if state == "niski": cut(made, None, (0, LOW)); return
    turn = Matrix.Translation(P(-w / 2, -T / 2, 0)) @ Matrix.Rotation(math.radians(80 if state == "otwarte" else 0), 4, "Z") @ Matrix.Translation(Vector((w / 2, 0, 0)))
    for o in made: o.matrix_world = turn @ o.matrix_world

# ---------- schody ----------
def stairs_up(stony):
    """Bieg w górę na północ: x od -0.5 do 0.5, y od 0 (ściana) do 2.4."""
    n = 10; body = (lambda: rock("#77737a")) if stony else (lambda: wood("#3a281d")); tread = (lambda: rock("#8d8992")) if stony else (lambda: plank("#6a4a30"))
    for i in range(n):
        y = 2.4 - (i + 0.5) * 0.24; h = (i + 1) * 0.19
        box(P(0, y, (h - 0.05) / 2), (0.96, 0.24, h - 0.05), body()); box(P(0, y + 0.015, h - 0.025), (1.0, 0.27, 0.05), tread(), bevel=0.01)
    rail = rock("#8d8992") if stony else wood("#4a3022")
    for i in range(0, n, 3): y = 2.3 - i * 0.24; beam(P(0.47, y, i * 0.19), P(0.47, y, i * 0.19 + 0.8), 0.07, rail)
    beam(P(0.47, 2.34, 0.78), P(0.47, 0.1, 2.52), 0.08, rail)

def stairs_down(stony):
    """Otwór w podłodze: x od -0.5 do 0.5, y od 0 do 2, stopnie schodzą na południe. Wystaje tylko obramowanie."""
    n = 9; side = rock("#5a565e") if stony else wood("#33210f")
    box(P(-0.53, 1, -1.0), (0.06, 2, 2.0), side); box(P(0, -0.03, -1.0), (1.06, 0.06, 2), side); box(P(0, 1, -2.1), (1, 2, 0.1), material("#08070a"))
    for i in range(n):
        h = -(i + 1) * 0.2; y = (i + 0.5) * 0.222
        box(P(0, y, h - 0.4), (1, 0.222, 0.8), rock("#77737a") if stony else plank("#6a4a30"), bevel=0.008)

def rail(length):
    t = wood("#4a3022"); n = round(length / 0.5)
    for i in range(n + 1): beam(P(-length / 2 + i * length / n, 0, 0), P(-length / 2 + i * length / n, 0, 0.62), 0.07, t)
    beam(P(-length / 2 - 0.05, 0, 0.62), P(length / 2 + 0.05, 0, 0.62), 0.07, t); beam(P(-length / 2, 0, 0.3), P(length / 2, 0, 0.3), 0.045, t)

# ---------- podłogi (rzut z góry, 4 x 4 kafelki) ----------
def planks(tones, n=22, seed=3, turned=False):
    r = random.Random(seed); w = 4 / n; box((0, 0, -0.1), (4.4, 4.4, 0.08), material("#120b07"))
    for i in range(n):
        start = r.uniform(0, 1.3); x = (i + 0.5) * w - 2; mats = [wood(r.choice(tones)) for _ in range(3)]
        for k in range(-1, 4):      # trzy deski na długość 4, więc deska przechodzi przez brzeg kwadratu
            size = (w - 0.014, 4 / 3 - 0.014, 0.04); at = (x, start + (k + 0.5) * 4 / 3 - 2, -0.02)
            box((at[1], at[0], at[2]) if turned else at, (size[1], size[0], size[2]) if turned else size, mats[k % 3], bevel=0.005)

def parquet():
    r = random.Random(8); box((0, 0, -0.1), (4.4, 4.4, 0.08), material("#120b07"))
    for i in range(8):
        for j in range(8):
            for k in range(3):
                a, b = i * 0.5 - 1.75, j * 0.5 - 1.75 + (k - 1) / 6; across = (i + j) % 2; tone = wood(r.choice(("#6a4022", "#5c361c", "#754a2a")))
                box((a, b, -0.02) if across else (i * 0.5 - 1.75 + (k - 1) / 6, j * 0.5 - 1.75, -0.02), (0.488, 0.155, 0.04) if across else (0.155, 0.488, 0.04), tone, bevel=0.004)

def slabs(tones, step=1.0, seed=2, gap=0.016):
    r = random.Random(seed); n = round(4 / step); box((0, 0, -0.1), (4.4, 4.4, 0.08), material("#17141a"))
    for i in range(n):
        for j in range(n): box((-2 + (i + 0.5) * step, -2 + (j + 0.5) * step, -0.03 + r.uniform(-.004, .004)), (step - gap, step - gap, 0.06), rock(tones[(i + j) % 2] if len(tones) == 2 else r.choice(tones)), bevel=0.012)

def modules(name):
    for i in range(4):
        for j in range(4): V(name, i - 1.5, j - 1.5, 0, M, 90 * ((i * 7 + j * 3) % 4))

FLOORS = {
    "podloga_deski": lambda: planks(("#38220f", "#2e1c0e", "#432912", "#33200f")), "podloga_jasna": lambda: planks(("#6b4a2a", "#5f4024", "#765432"), 18, 6, True),
    "podloga_parkiet": parquet, "podloga_kamien": lambda: modules("Floor_UnevenBrick"), "podloga_cegla": lambda: modules("Floor_RedBrick"),
    "podloga_plyty": lambda: slabs(("#6f6c76", "#77747e", "#69666f", "#7d7983")), "podloga_szachy": lambda: slabs(("#8f8a86", "#4a4650"), 0.5),
    "podloga_sukno": lambda: box((0, 0, -0.02), (4.4, 4.4, 0.04), cloth("#d8d0c4")),
}

# ---------- meble ----------
def big_board():
    """Wielka tablica zleceń na ścianę: 4 kafelki, pełna kartek w siedmiu kolorach pieczęci."""
    z0, z1 = 0.62, 2.3; w = 3.9; mid = (z0 + z1) / 2
    for i in range(7): box(P(0, 0.03, z0 + (i + 0.5) * (z1 - z0) / 7), (w, 0.04, (z1 - z0) / 7 - 0.008), plank(("#5a3c26", "#50341f", "#62432b")[i % 3]), bevel=0.006)
    t = wood("#33210f")
    for x in (-w / 2, w / 2): box(P(x, 0.05, mid), (0.12, 0.1, z1 - z0 + 0.16), t, bevel=0.015)
    for z in (z0 - 0.03, z1 + 0.03): box(P(0, 0.05, z), (w + 0.2, 0.1, 0.11), t, bevel=0.015)
    box(P(0, 0.08, z1 + 0.16), (1.3, 0.06, 0.2), plank("#3e2817"), bevel=0.02); box(P(0, 0.12, z1 + 0.16), (0.9, 0.012, 0.08), gold())
    r = random.Random(17); seals = ("#8a8a8a", "#5a8a4a", "#3a78a8", "#6a4aa8", "#b87a2a", "#a83232", "#d8b040")
    for row in range(4):
        for i in range(11):
            if r.random() < 0.09: continue
            x, z = -1.78 + i * 0.356 + r.uniform(-.05, .05), z0 + 0.22 + row * 0.405 + r.uniform(-.04, .04); pw, ph = r.uniform(.23, .3), r.uniform(.28, .35); out = 0.058 + r.uniform(0, .012)
            box(P(x, out, z), (pw, 0.006, ph), cloth(r.choice(("#d8c79a", "#cdb98a", "#e2d4ac"))), (0, r.uniform(-.1, .1), 0))
            for k in range(3): box(P(x, out + 0.006, z + 0.06 - k * 0.045), (pw * r.uniform(.5, .75), 0.004, 0.009), cloth("#5a4632"))
            ball(P(x + pw * 0.28, out + 0.008, z - ph * 0.32), 0.026, cloth(r.choice(seals)), 1); ball(P(x, out + 0.01, z + ph * 0.42), 0.016, iron(), 1)

def royal_bed():
    t = wood("#3a2216"); box(P(0, 0, 0.2), (1.5, 1.8, 0.2), t, bevel=0.02); box(P(0, 0.02, 0.37), (1.4, 1.7, 0.18), cloth("#cfc4ae"), bevel=0.05)
    box(P(0, 0.3, 0.45), (1.46, 1.15, 0.12), cloth("#6e1a26"), bevel=0.05); box(P(0, -0.24, 0.49), (1.46, 0.14, 0.08), cloth("#c9a24a"), bevel=0.03)
    for x in (-0.36, 0.36): box(P(x, -0.6, 0.52), (0.55, 0.32, 0.15), cloth("#e0d8c8"), bevel=0.06)
    box(P(0, -0.9, 0.75), (1.5, 0.08, 1.1), plank("#5a3420"), bevel=0.02)
    for x in (-0.74, 0.74):
        for y in (-0.88, 0.88): tube(P(x, y, 0), P(x, y, 2.05), 0.05, 0.04, t, 10)
    for y in (-0.88, 0.88): box(P(0, y, 2.05), (1.6, 0.08, 0.1), t, bevel=0.01)
    for x in (-0.74, 0.74): box(P(x, 0, 2.05), (0.08, 1.8, 0.1), t, bevel=0.01)
    box(P(0, -0.84, 1.45), (1.4, 0.03, 1.15), cloth("#7a1e2c")); box(P(-0.76, -0.62, 1.1), (0.05, 0.42, 1.8), cloth("#7a1e2c"), bevel=0.02)

def desk():
    K("Table_Large", 0, 0, 0, (1.15 / 2.84, 0.6 / 1.09, 0.5)); K("BookGroup_Small_2", -0.4, -0.1, 0.405, 0.5); K("Scroll_1", 0.05, 0.05, 0.41, 0.6, 30); K("CandleStick", 0.42, -0.12, 0.405, 0.6)
    box(P(-0.05, 0.12, 0.415), (0.3, 0.2, 0.008), cloth("#d8c79a"), (0, 0, 0.2)); K("Book_Simplified_Single", 0.25, 0.1, 0.41, 0.5, 70)

def wardrobe():
    t = wood("#3a2616"); box(P(0, 0, 0.8), (0.9, 0.4, 1.5), plank("#50331f"), bevel=0.015); box(P(0, 0, 1.6), (1.0, 0.48, 0.1), t, bevel=0.02); box(P(0, 0, 0.05), (0.96, 0.44, 0.1), t, bevel=0.015)
    for x in (-0.22, 0.22): box(P(x, 0.21, 0.82), (0.38, 0.03, 1.3), plank("#5f3e27"), bevel=0.012); box(P(x, 0.23, 0.82), (0.24, 0.02, 1.0), plank("#6a472d"), bevel=0.012); ball(P(x * 0.35, 0.25, 0.8), 0.025, gold(), 1)

def treasure():
    K("Chest_Wood", -0.25, -0.1, 0, 0.42); K("Coin_Pile_2", 0.3, 0.05, 0, 0.6); K("Coin_Pile", 0.05, 0.32, 0, 0.6, 40); K("Chalice", 0.42, -0.2, 0, 0.6); K("Chalice", -0.42, 0.34, 0, 0.55); K("Coin_Pile", -0.35, 0.3, 0, 0.45, 70)

def cauldron():
    for i in range(7): a = math.tau * i / 7; ball(P(math.cos(a) * 0.3, math.sin(a) * 0.3, 0.05), 0.1, rock(), 2, 0.12)
    for a in (0.4, 1.5, 2.6): tube(P(-math.cos(a) * 0.22, -math.sin(a) * 0.22, 0.05), P(math.cos(a) * 0.22, math.sin(a) * 0.22, 0.09), 0.045, 0.045, wood("#2a1a10"), 7)
    for i in range(5): a = math.tau * i / 5; ball(P(math.cos(a) * 0.12, math.sin(a) * 0.12, 0.14), 0.07, emission("#ff8a24", 1.4), 1, scale=(0.8, 0.8, 1.6))
    K("Cauldron", 0, 0, 0.2, 0.42)

def planter():
    tube(P(0, 0, 0), P(0, 0, 0.3), 0.17, 0.22, rock("#a0663e"), 12); tube(P(0, 0, 0.28), P(0, 0, 0.34), 0.24, 0.24, rock("#a0663e"), 12); N("Plant_7", 0, 0, 0.3, 0.42, 20)

def hedge():
    r = random.Random(3)
    for i in range(3): N("Bush_Common", -0.33 + i * 0.33, 0, 0, (0.26, 0.2, 0.24), r.uniform(0, 360), (0.3, 0.7, 0.75), "Leaves")

def cages():
    K("Cage_Small", 0, 0, 0, 0.55); K("Chain_Coil", 0.35, 0.2, 0, 0.5)

def lectern(): K("BookStand", 0, 0, 0, 0.55)
def nightstand(): K("Nightstand_Shelf", 0, 0, 0, 0.5); K("CandleStick", 0, 0, 0.36, 0.5)
def wine_rack(): K("Barrel_Holder", 0, 0, 0, 0.6); K("Barrel_Holder", 0.86, 0, 0, 0.6)
def cot(): K("Bed_Twin2", 0, 0, 0, (0.42, 0.5, 0.45))
def food(): K("FarmCrate_Apple", -0.22, 0, 0, 0.5); K("FarmCrate_Carrot", 0.24, 0.05, 0, 0.5, 8); K("Bag", 0.02, 0.36, 0, 0.42)
def tomb():
    box(P(0, 0, 0.1), (1.0, 1.9, 0.2), rock("#6a6670"), bevel=0.02); box(P(0, 0, 0.42), (0.8, 1.7, 0.46), stone("#85818c"), bevel=0.02); box(P(0, 0, 0.7), (0.92, 1.8, 0.12), rock("#96929c"), bevel=0.03)
    box(P(0, 0.05, 0.78), (0.09, 1.0, 0.04), gold()); box(P(0, -0.2, 0.78), (0.5, 0.09, 0.04), gold())
def lock():
    """Kłódka nad zamkniętymi drzwiami."""
    box(P(0, 0, 0.11), (0.2, 0.09, 0.17), gold(), bevel=0.02); box(P(0, 0.05, 0.1), (0.035, 0.01, 0.07), material("#1a1210"))
    for i in range(8):
        a, b = math.pi * i / 8, math.pi * (i + 1) / 8; beam(P(math.cos(a) * 0.065, 0, 0.2 + math.sin(a) * 0.09), P(math.cos(b) * 0.065, 0, 0.2 + math.sin(b) * 0.09), 0.03, iron())
def pool():
    """Sadzawka w ogrodzie zamkowym."""
    for i in range(16):
        a = math.tau * (i + 0.5) / 16; box(P(math.cos(a) * 1.0, math.sin(a) * 1.0, 0.13), (0.24, 0.41, 0.26), rock("#96929c"), (0, 0, -a), bevel=0.02)
    tube(P(0, 0, 0.05), P(0, 0, 0.15), 0.95, 0.95, material("#4a8a9a", 0.2, 0.2, 5), 32); tube(P(0, 0, 0), P(0, 0, 0.75), 0.12, 0.09, rock("#a09ca6"), 12)
    tube(P(0, 0, 0.7), P(0, 0, 0.84), 0.18, 0.42, rock("#a09ca6"), 20); tube(P(0, 0, 0.82), P(0, 0, 0.845), 0.37, 0.37, material("#6ab0bc", 0.2, 0.2, 5), 20); ball(P(0, 0, 0.95), 0.1, rock("#a09ca6"), 2)

# ozdoby na ścianę: punkt (0,0) to środek modułu na podłodze
def d_torch(): K("Torch_Metal", 0, 0.09, 1.3, 0.62); ball(P(0, 0.2, 1.56), 0.055, emission("#ff9a30", 1.5), 1, scale=(1, 1, 1.8))
def d_banner(): K("Banner_1_Cloth", 0, 0.1, 2.3, 0.72, 0, dye=(0, 0.05, 1.7), only="Banner")
def d_pennant(): K("Banner_2_Cloth", 0, 0.1, 2.15, 0.62, 0, dye=(0, 0.05, 1.7), only="Banner")
def d_shield():
    K("Shield_Wooden", 0, 0.1, 1.6, 0.85)
    for s in (-1, 1): beam(P(s * 0.34, 0.07, 1.28), P(-s * 0.34, 0.07, 1.98), 0.035, iron())
def d_shelf(goods=("Pot_1", "Mug", "Vase_4", "Mug")):
    K("Shelf_Simple", 0, 0.1, 1.4, 0.62)
    for i, n in enumerate(goods): K(n, -0.26 + i * 0.17, 0.2, 1.47, 0.6, i * 25)
def d_painting():
    box(P(0, 0.04, 1.55), (0.72, 0.05, 0.56), gold(), bevel=0.015); box(P(0, 0.07, 1.55), (0.6, 0.02, 0.44), material("#5a86a8", 0.9, 0.2, 3)); box(P(0, 0.083, 1.42), (0.6, 0.008, 0.17), material("#4a6a34", 0.9, 0.4, 6))
    ball(P(0.16, 0.08, 1.66), 0.045, material("#e8d08a"), 2, scale=(1, 0.2, 1)); ball(P(-0.12, 0.08, 1.5), 0.1, material("#6a6a7a"), 2, scale=(1.3, 0.1, 1))
def d_map():
    box(P(0, 0.03, 1.55), (0.8, 0.02, 0.58), cloth("#cdb98a"), bevel=0.006)
    for x, z, s in ((-0.2, 1.62, 0.1), (0.12, 1.5, 0.13), (0.24, 1.7, 0.06)): ball(P(x, 0.04, z), s, material("#8a7a4a"), 2, 0.1, (1.2, 0.05, 0.8))
    for z in (1.27, 1.83): beam(P(-0.45, 0.04, z), P(0.45, 0.04, z), 0.04, wood("#33210f"))
def d_pegs(): K("Peg_Rack", 0, 0.05, 1.45, 0.62)

FURNITURE = {
    "tablica_duza": big_board, "lozko_krolewskie": royal_bed, "biurko": desk, "szafa": wardrobe, "skarb": treasure, "kociol": cauldron, "donica": planter, "zywoplot": hedge,
    "klatka": cages, "pulpit": lectern, "szafka_nocna": nightstand, "beczki_wino": wine_rack, "prycza": cot, "jedzenie": food, "grobowiec": tomb, "sadzawka": pool, "manekin": lambda: K("Dummy", 0, 0, 0, 0.55),
    "regal_butelki": lambda: K("Shelf_Small_Bottles", 0, 0, 0, 0.6), "slup_zamek": lambda: scenery.pillar(2.7), "schody_drewno": lambda: stairs_up(False), "schody_kamien": lambda: stairs_up(True),
    "porecz": lambda: rail(1.0), "porecz_dluga": lambda: rail(2.0),
}
DECOR = {"d_pochodnia": d_torch, "d_sztandar": d_banner, "d_proporzec": d_pennant, "d_tarcza": d_shield, "d_polka": d_shelf, "d_butelki": lambda: d_shelf(kit.BOTTLES), "d_obraz": d_painting, "d_mapa": d_map, "d_wieszak": d_pegs}
HOLES = {"otwor_drewno": lambda: stairs_down(False), "otwor_kamien": lambda: stairs_down(True)}

BUILD = {**FURNITURE, **DECOR, **HOLES, **FLOORS, "klodka": lock}
for _s in STYLES:
    BUILD[f"mur_{_s}"] = lambda s=_s: full(s); BUILD[f"okno_{_s}"] = lambda s=_s: window(s); BUILD[f"przejscie_{_s}"] = lambda s=_s: door(s)
    BUILD[f"niski_{_s}"] = lambda s=_s: low(s); BUILD[f"niskie_przejscie_{_s}"] = lambda s=_s: low(s, True)
    BUILD[f"slupek_{_s}"] = lambda s=_s: make_post(s, H + 0.08); BUILD[f"niski_slupek_{_s}"] = lambda s=_s: make_post(s, LOW + 0.06)
for _s in ("krata", "boazeria"): BUILD[f"okienko_{_s}"] = lambda s=_s: counter_window(s)
for _k in ("drewno", "ozdobne", "krata"):
    for _t in ("zamkniete", "otwarte", "niski"): BUILD[f"drzwi_{_k}_{_t}"] = lambda k=_k, t=_t: leaf(k, t)
SHADED = set(FURNITURE) - {"tablica_duza", "kociol"}
# meble, które stoją też przy ścianie zachodniej: ten sam model odwrócony licem na wschód
TURNED = ["lozko", "regal", "szafka", "kominek", "lada", "stol", "stol_dlugi", "krzeslo", "lawa", "bron", "kufer", "stojak_beczek", "kuchnia", "warsztat", "zbroja", "tron", "lozko_krolewskie", "biurko", "szafa",
          "beczki_wino", "prycza", "szafka_nocna", "porecz", "porecz_dluga", "regal_butelki", "zywoplot", "lawka", "tablica_duza"] + list(DECOR)
NAMES = list(BUILD) + [n + "_w" for n in BUILD if n.startswith(("mur_", "okno_", "przejscie_", "niski_", "niskie_", "drzwi_")) and "slupek" not in n] + [n + "_w" for n in TURNED]

def source(name):
    return BUILD.get(name) or kit.BUILD_TOWN.get(name) or scenery.BUILD[name]

def _wrapped_noise(pos, scale, seed):
    """Szum farby, który powtarza się co 4 kafelki, więc podłoga nie ma szwu."""
    n = max(2, round(8 / scale)); r = np.random.default_rng(seed).random((n, n)).astype(np.float32); p = pos * n / 4
    return common.map_coordinates(r, [p[..., 1] % n, p[..., 0] % n], order=1, mode="grid-wrap") - 0.5

def floor(name, out):
    s = reset(16); FLOORS[name](); lights(2.3, 0.9); cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = 4
    co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co; co.location = (0, 0, 30); s.render.resolution_x = s.render.resolution_y = 768
    keep = common._noise; common._noise = _wrapped_noise; path = os.path.join(out, name + ".png")
    try: golden(path, None, True)
    finally: common._noise = keep
    Image.open(path).convert("RGB").save(path)

def render(name, out):
    if name in FLOORS: return floor(name, out)
    s = reset(16); turned = name.endswith("_w") and name not in BUILD; base = name[:-2] if turned else name; source(base)()
    bpy.context.view_layer.update()
    if turned:
        spin = Matrix.Rotation(math.pi / 2, 4, "Z")
        for o in s.collection.objects:
            if o.type == "MESH": o.matrix_world = spin @ o.matrix_world
    lights(2.3, 0.9); cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co
    co.rotation_euler = (math.radians(60), 0, math.radians(45)); bpy.context.view_layer.update(); R = co.rotation_euler.to_matrix(); Ri = R.transposed()
    meshes = [o for o in s.collection.objects if o.type == "MESH"]; pts = [Ri @ (o.matrix_world @ v.co) for o in meshes for v in o.data.vertices]; pad = 0.03
    minx, maxx, miny, maxy = min(p.x for p in pts) - pad, max(p.x for p in pts) + pad, min(p.y for p in pts) - pad, max(p.y for p in pts) + pad
    ground = None
    if base in SHADED or (base not in BUILD):
        ground = box((0, 0, -0.02), (60, 60, 0.04), material("#808080"))
        far = [Ri @ scenery.shade_reach(o.matrix_world @ v.co) for o in meshes for v in o.data.vertices]
        minx = min(minx, min(p.x for p in far) - 0.12); maxx = max(maxx, max(p.x for p in far) + 0.12); miny = min(miny, min(p.y for p in far) - 0.1)
    W, Hh = math.ceil((maxx - minx) * PPU), math.ceil((maxy - miny) * PPU); maxx = minx + W / PPU; miny = maxy - Hh / PPU
    s.render.resolution_x, s.render.resolution_y = W, Hh; cam.sensor_fit = "HORIZONTAL" if W >= Hh else "VERTICAL"; cam.ortho_scale = max(W, Hh) / PPU
    co.location = R @ Vector(((minx + maxx) / 2, (miny + maxy) / 2, 30)); path = os.path.join(out, name + ".png"); golden(path, ground, True)
    ox, oy = -minx * PPU, maxy * PPU
    if name in HOLES:       # widać tylko to, co wpada w obrys otworu
        img = Image.open(path); mask = Image.new("L", img.size, 0); corner = [Ri @ P(x, y) for x, y in ((-0.5, 0), (0.5, 0), (0.5, 2), (-0.5, 2))]
        ImageDraw.Draw(mask).polygon([(ox + p.x * PPU, oy - p.y * PPU) for p in corner], fill=255); a = np.array(img); a[..., 3] = np.minimum(a[..., 3], np.array(mask)); Image.fromarray(a).save(path)
    json.dump({"origin": [ox, oy], "size": [W, Hh]}, open(os.path.join(out, name + ".json"), "w"))

def install(src):
    """Kopiuje do assets/interiors: podłogi do floors, ściany i drzwi do walls, resztę do props."""
    path = os.path.join(ROOT, "assets/interiors/offsets.json"); offsets = json.load(open(path))
    for png in glob.glob(os.path.join(src, "*.png")):
        name = os.path.basename(png)[:-4]
        folder = "floors" if name in FLOORS else "walls" if name.startswith(("mur_", "okno_", "okienko_", "przejscie_", "niski", "slupek_", "drzwi_")) else "props"
        os.makedirs(os.path.join(ROOT, "assets/interiors", folder), exist_ok=True); shutil.copy(png, os.path.join(ROOT, "assets/interiors", folder, name + ".png"))
        if name not in FLOORS: ox, oy = json.load(open(png[:-4] + ".json"))["origin"]; offsets[name] = [round(-ox), round(-oy)]
    json.dump(dict(sorted(offsets.items())), open(path, "w"), indent=1)

if __name__ == "__main__":
    if sys.argv[1] == "--install": install(sys.argv[2])
    else:
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in sys.argv[2:] or NAMES:
            render(n, sys.argv[1]); print("gotowe", n, flush=True)
