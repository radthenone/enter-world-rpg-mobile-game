"""Mieszkańcy, straż, konie i pojazdy: gotowe arkusze klatek w assets/npc.

Użycie: python npc.py KATALOG_WYJŚCIOWY [nazwy...]

Inaczej niż postać gracza, każdy NPC to jeden obrazek z gotowymi kolorami, więc gra rysuje
go jednym duszkiem. Kolumny: 1 klatka postoju i 8 ruchu (pojazdy: 4 klatki obrotu kół).
Wiersze: 5 kierunków od „w dół ekranu” do „w górę”; pozostałe trzy to lustrzane odbicia.
Plik <nazwa>.json podaje wielkość klatki, punkt między stopami i gęstość pikseli.
"""
import json, math, os, random, sys, tempfile
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import bpy
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import characters as C
from common import reset, lights, lin, mesh, box, beam, tube, ball

ROWS, STEPS = 5, 8
PITCH = math.radians(30)
PPU = 100.0 / (1.7 * math.cos(PITCH))   # piksele świata na metr, jak w characters.py
NOTHING = {"c1": "#808080", "c2": "#808080", "fix": "#808080"}
_colors = dict(NOTHING)

# ---------- materiały ----------
def paint(color, gray=0.7, rough=0.85, metal=0.0, grain=0.25, scale=22.0):
    """Materiał jak w characters.py, ale maska od razu niesie docelowy kolor."""
    old = C.CHANNEL.get("npc")
    C.CHANNEL["npc"] = tuple(lin(color)[:3])
    m = _mat("npc", gray, rough, metal, grain, scale)
    C.CHANNEL["npc"] = old
    return m

_mat = C.mat
def _layer_mat(channel, gray=0.7, rough=0.85, metal=0.0, grain=0.25, scale=22.0):
    return paint(_colors[channel], gray, rough, metal, grain, scale)

# ---------- ludzie ----------
def slim(body):
    """Drobniejsza, kobieca sylwetka: węższe barki i talia, mniejsza głowa."""
    zs = np.array([0.0, 0.5, 0.85, 0.98, 1.1, 1.3, 1.42, 1.5, 1.8]) * C.HEIGHT / 1.7
    kx = np.array([0.86, 0.9, 1.0, 0.94, 0.78, 0.78, 0.80, 0.9, 0.92])
    ky = np.array([0.9, 0.9, 0.98, 0.95, 0.82, 0.84, 0.84, 0.93, 0.94])
    def f(p):
        p = np.array(p, float); z = p[..., 2]
        p[..., 0] *= np.interp(z, zs, kx); p[..., 1] *= np.interp(z, zs, ky); p[..., 2] = z * 0.955
        return p
    body.V = f(body.V)
    body.heads = {k: f(v) for k, v in body.heads.items()}

def skeleton(body, ang, lift):
    G = {}
    for n in body.order:
        R = np.eye(3)
        for axis, deg in ang.get(n, []): R = (deg if axis == "m" else C.rot(axis, deg)) @ R
        h = body.heads[n]; t = h - R @ h
        p = body.parents[n]
        PR, Pt = G[p] if p else (np.eye(3), lift)
        G[n] = (PR @ R, PR @ t + Pt)
    out = np.zeros_like(body.V)
    for j, n in enumerate(body.names):
        idx = np.nonzero(body.W[:, j])[0]
        if len(idx):
            R, t = G[n]
            out[idx] += body.W[idx, j:j + 1] * (body.V[idx] @ R.T + t)
    return out, G

def pose(body, walk, hold="", seat=False, stride=1.0):
    """walk: faza kroku 0..1 albo None. hold: "r"/"l"/"rl", ręce zgięte przed sobą."""
    def elbow(side, deg):
        d = body.drop * side
        return [("m", body.straight[side]), ("y", d), ("x", deg), ("y", -d)]
    a = c = 0.0
    if walk is not None:
        a, c = math.sin(walk * 2 * math.pi), math.cos(walk * 2 * math.pi)
    ang, lift = {}, np.zeros(3)
    for n in body.names:
        if n.split("_")[0] in ("index", "middle", "ring", "pinky"):
            ang[n] = [("y", 28 if n.endswith("_l") else -28)]
    for side, k, s in ((1, "l", 1), (-1, "r", -1)):
        if k in hold:
            ang["upperarm_" + k] = [("y", body.drop * side), ("x", 14 + 3 * s * a)]; ang["lowerarm_" + k] = elbow(side, -88)
        elif seat:
            ang["upperarm_" + k] = [("y", body.drop * side), ("x", -30)]; ang["lowerarm_" + k] = elbow(side, -48)
        else:
            ang["upperarm_" + k] = [("y", body.drop * side), ("x", 15 * s * a + 2)]
            ang["lowerarm_" + k] = elbow(side, -12 - 12 * max(0, -s * a))
        if seat:
            ang["thigh_" + k] = [("x", -78), ("z", seat * side)]; ang["calf_" + k] = [("x", 80)]
        elif walk is not None:
            ang["thigh_" + k] = [("x", -21 * stride * s * a - 3)]; ang["calf_" + k] = [("x", 7 + 44 * stride * max(0, s * c))]
    if walk is not None and not seat:
        ang["spine_01"] = [("x", 3), ("z", 4 * a)]; ang["spine_03"] = [("z", -7 * a)]
        lift[2] = 0.022 * abs(c) - 0.024
    return skeleton(body, ang, lift)

class Held:
    """Rzecz niesiona w dłoni: idzie za dłonią, ale stoi pionowo."""
    def __init__(s, obj, bone):
        s.obj, s.bone = obj, bone
        s.base = np.array([v.co[:] for v in obj.data.vertices])
    def update(s, G, M):
        R, t = G[s.bone]
        P = (s.base + R @ s.at + t) @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()

class Gown:
    """Pełny dół sukni: przód i tył idą za udami, a boki łagodnie łączą obie nogi."""
    def __init__(s, obj, top, bottom):
        s.obj = obj; s.base = np.array([v.co[:] for v in obj.data.vertices])
        s.w = np.clip((top - s.base[:, 2]) / (top - bottom), 0, 1)[:, None] * 0.8
        s.left = np.clip(s.base[:, :1] / 0.3 + 0.5, 0, 1)
    def update(s, G, M):
        at = lambda bone: s.base @ G[bone][0].T + G[bone][1]
        P = at("pelvis") * (1 - s.w) + (at("thigh_l") * s.left + at("thigh_r") * (1 - s.left)) * s.w
        P = P @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()

def extras(body, name, color):
    """Ubrania i rzeczy, których nie ma w kreatorze gracza."""
    V, dom, hd = body.V, body.dom, body.heads
    faces = body.groups["body"]
    has = lambda i, *keys: any(dom[i].startswith(k) for k in keys)
    pick = lambda pred: [f for f in faces if all(pred(i, V[i]) for i in f)]
    parts, rigid = [], []
    put = lambda o, bone: rigid.append(C.Rigid(o, bone))
    def shell(pred, off, m, **k):
        f = pick(pred)
        if f: parts.append(C.Shell(body, f, off, m, **k))
    waist, neck, hip, knee = hd["spine_01"][2], hd["neck_01"][2], hd["thigh_l"][2], hd["calf_l"][2]
    top = V[[i for f in faces for i in f], 2].max()
    head = np.array([0, hd["head"][1], (hd["head"][2] + top) / 2 + 0.01])
    front = min(V[i, 1] for f in faces for i in f if has(i, "head"))
    def ring_at(z, off):
        ids = [i for f in faces for i in f if has(i, "pelvis", "thigh", "spine") and abs(V[i, 2] - z) < 0.05]
        x = max(abs(V[ids, 0])) + off; y0, y1 = V[ids, 1].min() - off, V[ids, 1].max() + off
        return x, (y0 + y1) / 2, (y1 - y0) / 2
    def skirt(m, length, flare, off, part=(-1.0, 1.0), gown=False):
        rx, cy, ry = ring_at(waist, off)
        for side, bone in ((1, "thigh_l"), (-1, "thigh_r")):
            vs, fs, w, levels = [], [], 17, 7
            for k in range(levels + 1):
                u = k / levels; g = 1 + flare * u ** 0.8
                for j in range(w):
                    t = -math.pi / 2 + math.pi * (part[0] + (part[1] - part[0]) * j / (w - 1) + 1) / 2
                    fold = 1 + 0.06 * u * math.sin(j * 2.4)
                    vs.append((side * math.cos(t) * rx * g * fold, cy + math.sin(t) * ry * g * fold, waist + 0.03 - (waist - length) * u))
            for k in range(levels):
                for j in range(w - 1):
                    a = k * w + j; fs.append((a, a + 1, a + w + 1, a + w))
            o = mesh(vs, fs, m, True)
            rigid.append(Gown(o, waist, 0.06) if gown else C.Skirt(o, bone, waist, length))
    def sash(m, r=0.026):
        rx, cy, ry = ring_at(waist, 0.04)
        pts = [(math.cos(t) * rx, cy + math.sin(t) * ry, waist + 0.02) for t in np.linspace(0, 2 * math.pi, 25)]
        for a, b in zip(pts, pts[1:]): put(tube(a, b, r, r, m, 6), "pelvis")
    m = paint(color, 0.6, grain=0.35)

    if name == "suknia":
        shell(lambda i, p: has(i, "spine", "pelvis", "clavicle", "breast", "upperarm") and p[2] < neck - 0.045, 0.02, m)
        for x in (-1, 1): put(ball((x * 0.066, V[:, 1].min() * 0 + ring_at(waist + 0.2, 0)[1] - ring_at(waist + 0.2, 0)[2] * 0.86, waist + 0.225), 0.066, m, 3), "spine_03")
        shell(lambda i, p: has(i, "lowerarm"), 0.022, paint("#cfc3a8", 0.6))
        shell(lambda i, p: has(i, "foot", "ball"), 0.018, paint("#3a281d", 0.45), relax=4)
        rx, cy, ry = ring_at(waist, 0.03)
        vs, fs, w, levels = [], [], 40, 9
        for k in range(levels + 1):
            u = k / levels; g = 1 + 0.95 * u ** 0.8
            for j in range(w):
                t = 2 * math.pi * j / w; fold = 1 + 0.05 * u * math.sin(j * 2.2)
                vs.append((math.cos(t) * rx * g * fold, cy + math.sin(t) * ry * (g + 0.25 * u) * fold, waist + 0.03 - (waist - 0.06) * u))
        for k in range(levels):
            for j in range(w): fs.append((k * w + j, k * w + (j + 1) % w, (k + 1) * w + (j + 1) % w, (k + 1) * w + j))
        rigid.append(Gown(mesh(vs, fs, m, True), waist, 0.06)); body.gown = True
    elif name == "tunika":
        shell(lambda i, p: has(i, "spine", "pelvis", "clavicle", "breast", "upperarm") and p[2] < neck - 0.03, 0.022, m, noise=0.004)
        shell(lambda i, p: has(i, "lowerarm"), 0.016, paint("#b9ab8c", 0.55), noise=0.004)
        shell(lambda i, p: has(i, "thigh", "calf", "pelvis") and p[2] < waist, 0.014, paint("#4a3d30", 0.42))
        shell(lambda i, p: has(i, "calf", "foot", "ball") and p[2] < knee * 0.62, 0.026, paint("#4e3423", 0.45, 0.6), relax=4)
        skirt(m, hip - 0.2, 0.28, 0.034); sash(paint("#3c281c", 0.4))
    elif name == "fartuch":
        x = 0.155
        f = ring_at(waist, 0)[1] - ring_at(waist, 0)[2]
        put(box((0, f - 0.045, waist + 0.16), (x * 1.5, 0.02, 0.3), m, bevel=0.008), "spine_02")
        dress = getattr(body, "gown", False)
        skirt(m, knee - 0.02, 0.8 if dress else 0.33, 0.06, (-1.0, -0.2), dress); sash(m, 0.014)
    elif name == "kapelusz":
        for r0, r1, z0, z1 in ((0.25, 0.24, 0.07, 0.085), (0.125, 0.09, 0.08, 0.19)):
            put(tube((0, head[1], head[2] + z0), (0, head[1] + 0.01, head[2] + z1), r0, r1, m, 20), "head")
        put(tube((0, head[1], head[2] + 0.085), (0, head[1], head[2] + 0.11), 0.13, 0.126, paint("#3a2418", 0.4), 20), "head")
    elif name == "beret":
        put(ball((0.02, head[1] + 0.02, head[2] + 0.095), 0.135, m, 3, scale=(1.1, 1.1, 0.42)), "head")
        put(tube((0, head[1], head[2] + 0.045), (0, head[1], head[2] + 0.08), 0.118, 0.122, m, 18), "head")
        put(tube((0.08, head[1], head[2] + 0.1), (0.15, head[1] + 0.12, head[2] + 0.2), 0.014, 0.004, paint("#d8cfb8", 0.8), 5), "head")
    elif name == "chusta":
        vs, fs, nu, nv = [], [], 22, 12
        for j in range(nv + 1):
            lat = -0.95 + (math.pi / 2 + 0.95) * j / nv
            for i in range(nu + 1):
                lon = math.radians(-90 + 52 + (360 - 104) * i / nu)
                vs.append((math.cos(lat) * math.cos(lon) * 0.125, head[1] + math.cos(lat) * math.sin(lon) * 0.135 + 0.006, head[2] + math.sin(lat) * 0.15))
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i; fs.append((a, a + 1, a + nu + 2, a + nu + 1))
        put(mesh(vs, fs, m, True), "head")
        put(ball((0, hd["spine_03"][1] + 0.0, neck - 0.05), 0.17, m, 3, scale=(1.15, 0.85, 0.5)), "spine_03")
    elif name == "broda":
        r = random.Random(3)
        for _ in range(130):
            a = r.uniform(-1.15, 1.15)
            p = Vector((math.sin(a) * 0.066, front + 0.036 + (1 - math.cos(a)) * 0.085, head[2] - 0.062 - r.uniform(0, 0.03)))
            put(tube(p, p + Vector((math.sin(a) * 0.014, -0.02, -r.uniform(0.05, 0.1))), 0.012, 0.003, m, 5), "head")
    elif name == "szyszak":
        steel = paint(color, 0.75, 0.25, 0.85, 0.15)
        put(ball((0, head[1] + 0.004, head[2] + 0.03), 0.132, steel, 4, scale=(0.94, 1.06, 1.0)), "head")
        put(tube((0, head[1], head[2] + 0.02), (0, head[1], head[2] + 0.035), 0.185, 0.14, steel, 24), "head")
        put(tube((0, head[1], head[2] + 0.15), (0, head[1], head[2] + 0.23), 0.02, 0.003, steel, 8), "head")
        for f in (0.115, -0.115): put(box((f * 0.98, head[1], head[2] - 0.055), (0.018, 0.12, 0.13), steel, bevel=0.006), "head")
    elif name == "lancuch":
        for t in np.linspace(math.pi * 1.02, math.pi * 1.98, 13):
            put(ball((math.cos(t) * 0.13, hd["spine_03"][1] - 0.145 - 0.02 * abs(math.sin(t)), neck - 0.07 + math.sin(t) * 0.16), 0.016, m, 2), "spine_03")
        put(ball((0, hd["spine_03"][1] - 0.175, neck - 0.25), 0.036, m, 2, scale=(1, 0.4, 1)), "spine_03")
    elif name in ("halabarda", "koszyk", "kij", "kufel"):
        side = "l" if name == "koszyk" else "r"
        w = paint("#5a4030", 0.5); objs = []
        if name == "halabarda":
            steel = paint("#b4b8c4", 0.8, 0.25, 0.8, 0.1); z = 1.0
            objs = [tube((0, 0, -1.02), (0, 0, z), 0.016, 0.016, w, 8), tube((0, 0, z), (0, 0, z + 0.3), 0.024, 0.002, steel, 6),
                    mesh([(x, y, q) for x in (-0.01, 0.01) for y, q in ((0, z - 0.14), (-0.16, z - 0.18), (-0.2, z - 0.02), (-0.15, z + 0.08), (0, z + 0.02), (0.11, z - 0.05))],
                         [(5, 4, 3, 2, 1, 0), (6, 7, 8, 9, 10, 11)] + [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)], steel)]
        elif name == "kij":
            objs = [tube((0, 0, -0.98), (0, 0.01, 0.42), 0.017, 0.022, w, 8), ball((0, 0, 0.44), 0.034, w, 2, 0.15)]
        elif name == "kufel":
            objs = [tube((0, -0.02, -0.04), (0, -0.02, 0.09), 0.045, 0.042, w, 12), ball((0, -0.02, 0.09), 0.044, paint("#efe6cf", 0.85), 2, scale=(1, 1, 0.5))]
        else:
            wick = paint("#8a6a3c", 0.55, grain=0.5, scale=60)
            objs = [tube((0, -0.02, -0.26), (0, -0.02, -0.12), 0.1, 0.14, wick, 16)]
            pts = [(math.cos(t) * 0.13, -0.02, -0.13 + math.sin(t) * 0.14) for t in np.linspace(0, math.pi, 10)]
            objs += [tube(a, b, 0.011, 0.011, wick, 5) for a, b in zip(pts, pts[1:])]
            for k, col in enumerate(("#a23a2a", "#c9a24a", "#6f8a3c", "#a23a2a", "#d8c69a")):
                objs.append(ball((math.cos(k * 1.3) * 0.065, -0.02 + math.sin(k * 1.3) * 0.065, -0.11), 0.05, paint(col, 0.65), 2))
        for o in objs:
            h = Held(o, "hand_" + side); h.at = (hd["hand_" + side] + hd["middle_01_" + side]) / 2; rigid.append(h)
    return parts, rigid

BROWN, BLACK, GREY, RED, FAIR = "#46301f", "#231d1c", "#a5a19c", "#6e2f1c", "#b09a68"
SKIN = ["#dcb294", "#c8956f", "#b37e5c", "#754c33"]
def look(outfit, skin=0, hair=None, more=(), female=False, hold=""):
    return dict(outfit=outfit, skin=SKIN[skin], hair=hair, more=more, female=female, hold=hold)

## strój: (warstwa z characters.py, kolor główny, ozdoby, skóra) albo None
PEOPLE = {
    "mieszczanin": look(None, 0, ("short", BROWN), [("tunika", "#3f5a63")]),
    "rzemieslnik": look(None, 1, ("short", BLACK), [("tunika", "#6b4a2c"), ("fartuch", "#5a3c28"), ("broda", BLACK)]),
    "chlop": look(None, 1, ("short", FAIR), [("tunika", "#6f6a42"), ("kapelusz", "#a88a4c"), ("kij", "")], hold="r"),
    "kupiec": look(("outfit_traveler", "#5b2338", "#b08a40", "#4a3222"), 0, ("short", GREY), [("beret", "#5b2338"), ("broda", GREY), ("lancuch", "#c9a24a")]),
    "wedrowiec": look(("outfit_ranger", "#39482f", "#7a6a44", "#5a3f2b"), 2),
    "mnich": look(("outfit_mage", "#4a3b30", "#8a7a58", "#4a3222"), 0),
    "mieszczka": look(None, 0, ("bun", RED), [("suknia", "#7a2f34"), ("koszyk", "")], True, "l"),
    "panna": look(None, 0, ("long", FAIR), [("suknia", "#35506e")], True),
    "gospodyni": look(None, 1, ("bun", BROWN), [("suknia", "#4f5f3a"), ("fartuch", "#c8bca2"), ("chusta", "#8c5a32")], True),
    "staruszka": look(None, 0, None, [("suknia", "#4b4350"), ("chusta", "#6a6470"), ("kij", "")], True, "r"),
    "straznik": look(("outfit_knight", "#6e1f26", "#9298a6", "#4a3a30"), 1, None, [("szyszak", "#9aa0ae"), ("halabarda", "")], hold="r"),
    "karczmarz": look(None, 0, ("short", RED), [("tunika", "#7a3f2c"), ("fartuch", "#cdc1a6"), ("broda", RED), ("kufel", "")], hold="r"),
    "mistrz": look(("outfit_mage", "#2b3a5e", "#c09a48", "#4a3222"), 0, None, [("broda", GREY), ("lancuch", "#d0a850")], hold="l"),
}

class Person:
    def __init__(s, spec, seat=False):
        s.body = C.Body(); s.hold = spec["hold"]; s.seat = seat; s.stride = 0.55 if spec["female"] else 1.0
        if spec["female"]: slim(s.body)
        C.TRIS = np.array([t for f in s.body.groups["body"] for t in ((f[0], f[1], f[2]), (f[0], f[2], f[3]))])
        s.items = []
        layers = [("body", (spec["skin"], spec["skin"], "#cfc3a8"))]
        if spec["outfit"]: layers.append((spec["outfit"][0], spec["outfit"][1:]))
        if spec["hair"]: layers.append(("hair_" + spec["hair"][0], (spec["hair"][1],) * 3))
        for name, colors in layers:
            _colors.update(zip(("c1", "c2", "fix"), colors))
            s.items.append(C.build(s.body, name))
        for name, color in spec["more"]: s.items.append(extras(s.body, name, color or "#808080"))
        s.at = np.zeros(3)

    def frame(s, walk, M):
        V, G = pose(s.body, walk, s.hold, s.seat, s.stride)
        V = V + s.at; G = {k: (R, t + s.at) for k, (R, t) in G.items()}
        N = C.normals(V, C.TRIS)
        for parts, rigid in s.items:
            for p in parts: p.update(V, N, M)
            for p in rigid: p.update(G, M)

# ---------- koń ----------
class Horse:
    """Koń z kapsuł zlanych w jedną gładką siatkę, budowany osobno dla każdej klatki kłusa."""
    def __init__(s, coat, mane, saddle=None):
        s.coat = paint(coat, 0.62, 0.55, grain=0.18, scale=7); s.mane = paint(mane, 0.45, 0.7, grain=0.5, scale=40)
        s.hoof = paint("#2a211c", 0.35); s.eye = paint("#0c0808", 0.05, 0.2, grain=0)
        s.leather = paint("#3a2418", 0.45, 0.5); s.metal = paint("#b9a46a", 0.8, 0.3, 0.8)
        s.cloth = paint(saddle, 0.6) if saddle else None
        s.objs = []

    def frame(s, walk, M):
        for o in s.objs: bpy.data.meshes.remove(o.data)
        s.objs = []
        ph = 0.0 if walk is None else walk * 2 * math.pi
        go = 0.0 if walk is None else 1.0
        bob = 0.028 * go * abs(math.cos(ph))
        up = Vector((0, 0, bob)); nod = 0.03 * go * math.sin(2 * ph)
        caps = []
        def cap(a, b, r0, r1): caps.append((Vector(a), Vector(b), r0, r1))
        def add(o): s.objs.append(o); return o
        cap((0, -0.38, 1.16), (0, 0.42, 1.18), 0.285, 0.285); cap((0, 0.4, 1.23), (0, 0.6, 1.2), 0.27, 0.25)
        cap((0, -0.36, 1.36), (0, -0.05, 1.33), 0.13, 0.13); cap((0, -0.52, 1.14), (0, -0.4, 1.2), 0.22, 0.27)
        poll = Vector((0, -0.93, 1.83 + nod))
        cap((0, -0.5, 1.26), poll, 0.235, 0.115); cap((0, -0.62, 1.24), (0, -0.88, 1.66 + nod), 0.15, 0.1)
        nose = Vector((0, -1.27, 1.5 + nod))
        cap(poll, nose, 0.118, 0.07); cap((0, -0.98, 1.72 + nod), (0, -1.1, 1.62 + nod), 0.115, 0.09); cap(nose, nose + Vector((0, -0.03, -0.02)), 0.074, 0.066)
        for x in (-1, 1): cap(poll + Vector((x * 0.05, 0.02, 0.08)), poll + Vector((x * 0.075, 0.0, 0.24)), 0.036, 0.008)
        def rotate(d, deg):
            a = math.radians(deg); return Vector((d.x, d.y * math.cos(a) - d.z * math.sin(a), d.y * math.sin(a) + d.z * math.cos(a)))
        for x, front, phase in ((-1, 1, 0), (1, 1, math.pi), (1, 0, 0), (-1, 0, math.pi)):
            sw = math.sin(ph + phase) * go; fl = max(0.0, math.cos(ph + phase)) * go
            if front:      # dodatni kąt to noga wysunięta w tył
                p = Vector((x * 0.13, -0.42, 1.02)); q = p + rotate(Vector((0, -0.02, -0.46)), 24 * -sw)
                k = q + rotate(Vector((0, 0, -0.38)), 22 * -sw + 58 * fl); f = k + rotate(Vector((0, -0.05, -0.1)), 20 * -sw + 70 * fl)
                cap(p, q, 0.135, 0.068); cap(q, k, 0.064, 0.042)
            else:
                p = Vector((x * 0.14, 0.5, 1.08)); st = p + rotate(Vector((0, -0.06, -0.26)), 20 * -sw)
                q = st + rotate(Vector((0, 0.2, -0.28)), 20 * -sw - 14 * fl); k = q + rotate(Vector((0, -0.02, -0.4)), 20 * -sw + 40 * fl)
                f = k + rotate(Vector((0, -0.05, -0.1)), 18 * -sw + 55 * fl)
                cap(p, st, 0.2, 0.14); cap(st, q, 0.125, 0.062); cap(q, k, 0.06, 0.043)
            cap(k, f, 0.046, 0.05)
            d = (f - k).normalized()
            add(tube(f - d * 0.01 + up, f + d * 0.055 + up, 0.056, 0.072, s.hoof, 12))
        verts, faces = [], []
        for a, b, r0, r1 in caps:
            d = b - a; q = d.to_track_quat("Z", "Y"); n, base = 14, len(verts); rings = []
            for c, r, lats in ((a, r0, (-80, -50, -20, 0)), (b, r1, (0, 20, 50, 80))):
                for lat in lats:
                    t = math.radians(lat)
                    for i in range(n):
                        w = 2 * math.pi * i / n
                        verts.append(c + up + q @ Vector((math.cos(w) * math.cos(t) * r, math.sin(w) * math.cos(t) * r, math.sin(t) * r)))
            for k in range(7):
                for i in range(n):
                    j = (i + 1) % n; faces.append((base + k * n + i, base + k * n + j, base + (k + 1) * n + j, base + (k + 1) * n + i))
            faces.append(tuple(base + i for i in reversed(range(n)))); faces.append(tuple(base + 7 * n + i for i in range(n)))
        o = add(mesh(verts, faces, s.coat))
        rm = o.modifiers.new("r", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = 0.02; rm.use_smooth_shade = True
        sm = o.modifiers.new("s", "SMOOTH"); sm.factor = 0.5; sm.iterations = 7
        r = random.Random(5)
        crest0, crest1 = Vector((0, -0.38, 1.5)), poll + Vector((0, 0.07, 0.1))
        for i in range(90):
            p = crest0.lerp(crest1, r.random()); sag = math.sin(ph + p.y * 3) * 0.02 * go
            e = p + Vector((0.13 + r.uniform(-.02, .05), 0.05 + r.uniform(0, .05) + sag, -r.uniform(.14, .26)))
            add(tube(p + up, p.lerp(e, 0.5) + Vector((0.045, 0, 0.03)) + up, 0.024, 0.02, s.mane, 5)); add(tube(p.lerp(e, 0.5) + Vector((0.045, 0, 0.03)) + up, e + up, 0.02, 0.004, s.mane, 5))
        for i in range(14):
            p = poll + Vector((r.uniform(-.03, .03), -0.02, 0.1)); add(tube(p + up, p + Vector((r.uniform(-.04, .04), -.1, -.14)) + up, 0.016, 0.003, s.mane, 5))
        sway = 0.06 * math.sin(ph) * go
        for i in range(60):
            a = Vector((r.uniform(-.03, .03), 0.82, 1.36)); b = Vector((r.uniform(-.06, .06) + sway * .5, 0.98 + 0.06 * go + r.uniform(-.03, .03), 1.12)); c = Vector((r.uniform(-.08, .08) + sway, 0.98 + 0.12 * go + r.uniform(-.06, .06), r.uniform(.5, .72)))
            add(tube(a + up, b + up, 0.024, 0.03, s.mane, 5)); add(tube(b + up, c + up, 0.03, 0.004, s.mane, 5))
        for x in (-1, 1): add(ball(Vector((x * 0.088, -1.0, 1.765 + nod)) + up, 0.02, s.eye, 2))
        def strap(y, z, rx, rz, w=0.02, t0=0, t1=2 * math.pi):
            pts = [Vector((math.cos(t) * rx, y, z + math.sin(t) * rz)) + up for t in np.linspace(t0, t1, 20)]
            for a, b in zip(pts, pts[1:]): add(tube(a, b, w, w, s.leather, 5))
        for t, k in ((0.35, 1.03), (0.78, 1.06)):      # ogłowie
            c = poll.lerp(nose, t); d = (nose - poll).normalized(); u = Vector((1, 0, 0)); v = d.cross(u); rr = (0.125 - 0.045 * t) * k
            pts = [c + (u * math.cos(w) + v * math.sin(w)) * rr + up for w in np.linspace(0, 2 * math.pi, 14)]
            for a, b in zip(pts, pts[1:]): add(tube(a, b, 0.011, 0.011, s.leather, 5))
        rein = nose.lerp(poll, 0.25)
        for x in (-1, 1): add(tube(rein + Vector((x * 0.085, 0, 0)) + up, Vector((x * 0.1, -0.2, 1.52)) + up, 0.008, 0.008, s.leather, 5))
        if s.cloth:
            vs, fs = [], []
            for j in range(9):
                y = -0.24 + 0.62 * j / 8
                for i in range(17):
                    t = math.radians(-22 + 224 * i / 16); vs.append(Vector((math.cos(t) * 0.315, y, 1.18 + math.sin(t) * 0.315)) + up)
            for j in range(8):
                for i in range(16): a = j * 17 + i; fs.append((a, a + 1, a + 18, a + 17))
            add(mesh(vs, fs, s.cloth, True)); strap(0.0, 1.17, 0.305, 0.31)
            add(ball(Vector((0, 0.03, 1.49)) + up, 0.2, s.leather, 3, scale=(0.85, 1.25, 0.35))); add(ball(Vector((0, 0.27, 1.55)) + up, 0.12, s.leather, 3, scale=(1.2, 0.35, 0.7)))
        else:
            strap(-0.28, 1.17, 0.305, 0.315, 0.026); strap(0.12, 1.17, 0.3, 0.3)
            pts = [Vector((math.cos(t) * 0.27, -0.55 + 0.02 * math.sin(t), 1.24 + math.sin(t) * 0.31)) + up for t in np.linspace(0, 2 * math.pi, 22)]
            for a, b in zip(pts, pts[1:]): add(tube(a, b, 0.042, 0.042, s.leather, 6))
            for x in (-1, 1): add(ball(Vector((x * 0.28, -0.55, 1.3)) + up, 0.035, s.metal, 2))
        turn = Matrix([list(row) for row in M]).to_4x4()
        for o in s.objs: o.matrix_world = turn
        s.up = bob

# ---------- pojazdy ----------
class Wagon:
    """Kareta, dorożka i wóz. Koń lub konie to osobny duszek, dostawiany w grze."""
    def __init__(s, kind):
        s.fixed, s.wheels, s.people = [], [], []
        add = s.fixed.append
        wood, dark, iron = paint("#5a3f2a", 0.55, grain=0.4), paint("#2a1c16", 0.4, 0.4), paint("#5b5a60", 0.6, 0.4, 0.7)
        gold = paint("#c39a48", 0.8, 0.3, 0.8, 0.1)
        def wheel(x, y, r, rim):
            m = [ball((0, 0, 0), 0.075, rim, 2, scale=(1.5, 1, 1))]
            pts = [(0, math.cos(t) * r, math.sin(t) * r) for t in np.linspace(0, 2 * math.pi, 33)]
            for a, b in zip(pts, pts[1:]): m.append(tube(a, b, 0.036, 0.036, rim, 6))
            for k in range(8):
                t = math.pi * k / 4; m.append(tube((0, 0, 0), (0, math.cos(t) * r, math.sin(t) * r), 0.026, 0.02, rim, 6))
            s.wheels.append((m, Vector((x, y, r + 0.03))))
        if kind == "kareta":
            body, trim, inside = paint("#5a1c26", 0.6, 0.35, grain=0.12), gold, paint("#ffbf62", 0.95, grain=0.05)
            s.reach = 2.75
            # pudło zwężone ku dołowi
            vs = [Vector(p) for p in ((-.5, -.62, .62), (.5, -.62, .62), (.5, .62, .62), (-.5, .62, .62), (-.66, -.86, 1.3), (.66, -.86, 1.3), (.66, .86, 1.3), (-.66, .86, 1.3), (-.62, -.8, 2.02), (.62, -.8, 2.02), (.62, .8, 2.02), (-.62, .8, 2.02))]
            fs = [(3, 2, 1, 0), (8, 9, 10, 11)] + [(a + k, (a + 1) % 4 + k, (a + 1) % 4 + k + 4, a + k + 4) for k in (0, 4) for a in range(4)]
            add(mesh(vs, fs, body))
            add(box((0, 0, 2.05), (1.42, 1.78, 0.08), dark, bevel=0.03)); add(box((0, 0, 2.13), (1.1, 1.4, 0.1), dark, bevel=0.045))
            for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
                for lvl, w in ((4, 0.03), (8, 0.026)): add(tube(vs[a + lvl], vs[b + lvl], w, w, trim, 6))
            for a in range(4): add(tube(vs[a + 4], vs[a + 8], 0.026, 0.026, trim, 6)); add(tube(vs[a], vs[a + 4], 0.026, 0.026, trim, 6))
            for x in (-1, 1):
                for y in (-0.56, 0, 0.56):
                    add(box((x * 0.645, y, 1.67), (0.02, 0.34, 0.46), inside)); add(box((x * 0.66, y, 1.67), (0.02, 0.025, 0.46), dark))
                    for dy in (-0.18, 0.18): add(box((x * 0.655, y + dy, 1.67), (0.03, 0.025, 0.5), trim))
                for y in (-0.24, 0.24): add(tube((x * 0.6, y, 0.72), (x * 0.665, y, 1.95), 0.014, 0.014, trim, 5))
                add(ball((x * 0.68, 0.16, 1.32), 0.025, trim, 2)); add(ball((x * 0.62, 0, 1.08), 0.09, trim, 2, scale=(0.3, 1, 1.2)))
                add(box((x * 0.62, 0, 0.5), (0.2, 0.4, 0.03), iron)); add(box((x * 0.72, -0.9, 1.72), (0.13, 0.13, 0.2), inside)); add(box((x * 0.72, -0.9, 1.84), (0.17, 0.17, 0.05), dark))
                add(box((x * 0.72, -0.9, 1.6), (0.17, 0.17, 0.05), dark))
            add(box((0, -0.81, 1.68), (0.7, 0.02, 0.4), inside)); add(box((0, 0.83, 1.68), (0.5, 0.02, 0.34), inside))
            add(box((0, 1.05, 0.95), (0.95, 0.4, 0.42), wood, bevel=0.03))
            for x in (-1, 1): add(tube((x * 0.42, -1.3, 0.62), (x * 0.42, 1.15, 0.62), 0.04, 0.04, dark, 8))
            add(box((0, -1.22, 1.22), (0.95, 0.45, 0.1), dark, bevel=0.03)); add(box((0, -1.22, 0.9), (0.85, 0.4, 0.55), body, bevel=0.03)); add(box((0, -1.6, 0.86), (0.9, 0.35, 0.05), wood))
            add(tube((0, -1.3, 0.62), (0, -3.6, 0.95), 0.035, 0.03, wood, 8)); add(tube((-0.7, -1.95, 0.72), (0.7, -1.95, 0.72), 0.028, 0.028, wood, 8))
            for x in (-0.68, 0.68): wheel(x, -1.05, 0.4, dark); wheel(x, 0.85, 0.56, dark)
            s.seat(look(("outfit_traveler", "#26304a", "#c39a48", "#2a1c16"), 0, ("short", BROWN), [("beret", "#26304a")]), (0, -1.22, 1.27))
        elif kind == "dorozka":
            body, seat = paint("#24423c", 0.6, 0.35, grain=0.12), paint("#6e2a26", 0.6)
            s.reach = 2.35
            add(box((0, 0.35, 0.72), (1.0, 1.5, 0.12), body, bevel=0.03)); add(box((0, 0.62, 0.95), (1.0, 0.55, 0.4), body, bevel=0.05)); add(box((0, 0.6, 1.18), (0.92, 0.55, 0.12), seat, bevel=0.05))
            add(box((0, 0.93, 1.45), (0.96, 0.12, 0.65), seat, (-0.16, 0, 0), 0.05))
            for x in (-1, 1): add(box((x * 0.5, 0.62, 1.2), (0.06, 0.68, 0.5), body, bevel=0.025)); add(tube((x * 0.53, 0.28, 1.46), (x * 0.53, 0.95, 1.46), 0.025, 0.025, gold, 6))
            # skórzana buda nad siedzeniem
            vs, fs = [], []
            for j in range(9):
                t = math.radians(-8 + 118 * j / 8)
                for i in range(13):
                    u = -1 + 2 * i / 12; arch = 1 - 0.22 * abs(u) ** 3
                    vs.append(Vector((u * 0.57, 0.72 + math.cos(t) * 0.5 * arch, 1.42 + math.sin(t) * 0.92 * arch)))
            for j in range(8):
                for i in range(12): a = j * 13 + i; fs.append((a, a + 1, a + 14, a + 13))
            hood = mesh(vs, fs, dark, True); md = hood.modifiers.new("t", "SOLIDIFY"); md.thickness = 0.03; add(hood)
            for x in (-0.57, 0.57):
                add(mesh([(x, 0.72, 1.42)] + [vs[j * 13 + (12 if x > 0 else 0)] for j in range(9)], [(0, j, j + 1) for j in range(1, 9)], dark))
                for j in (0, 4, 8): add(tube((x, 0.72, 1.42), vs[j * 13 + (12 if x > 0 else 0)], 0.018, 0.018, iron, 5))
            add(box((0, -0.62, 1.12), (0.85, 0.4, 0.1), seat, bevel=0.03)); add(box((0, -0.62, 0.86), (0.78, 0.36, 0.45), body, bevel=0.03)); add(box((0, -1.0, 0.78), (0.8, 0.4, 0.05), wood)); add(box((0, -1.2, 0.98), (0.8, 0.04, 0.4), body, (-0.25, 0, 0), 0.02))
            for x in (-1, 1):
                add(tube((x * 0.36, -0.8, 0.6), (x * 0.36, -2.75, 1.02), 0.03, 0.026, wood, 8))
                add(box((x * 0.56, -0.42, 1.3), (0.11, 0.11, 0.17), paint("#ffc56a", 0.95, grain=0.05))); add(box((x * 0.56, -0.42, 1.41), (0.15, 0.15, 0.05), dark))
            for x in (-0.6, 0.6): wheel(x, -0.62, 0.36, wood); wheel(x, 0.68, 0.52, wood)
            s.seat(look(None, 1, None, [("tunika", "#3a3a44"), ("kapelusz", "#2b2626"), ("broda", GREY)]), (0, -0.62, 1.17))
            s.seat(look(("outfit_traveler", "#5a3f6e", "#c39a48", "#4a3222"), 0, ("short", GREY), [("beret", "#5a3f6e"), ("broda", GREY)]), (0.02, 0.6, 1.24))
        else:
            s.reach = 2.45
            add(box((0, 0.1, 0.78), (1.05, 2.2, 0.08), wood))
            for x in (-1, 1):
                for z in (0.95, 1.15): add(box((x * (0.53 + (z - .95) * .3), 0.1, z), (0.04, 2.2, 0.14), wood, bevel=0.01))
                for y in (-0.9, 0.1, 1.1): add(box((x * 0.58, y, 1.05), (0.05, 0.07, 0.5), dark))
                add(tube((x * 0.36, -0.95, 0.66), (x * 0.36, -2.85, 1.02), 0.034, 0.028, wood, 8))
            for y in (-0.98, 1.18): add(box((0, y, 1.0), (1.05, 0.05, 0.4), wood))
            hay = paint("#a8894a", 0.6, grain=0.5, scale=45); r = random.Random(4)
            for y in (-0.25, 0.3, 0.8): add(ball((r.uniform(-.06, .06), y, 1.12), 0.5, hay, 4, 0.05, scale=(1.0, 0.95, 0.85), rng=r))
            for _ in range(160):
                a, y = r.uniform(0.1, 3.0), r.uniform(-.6, 1.1); p = Vector((math.cos(a) * 0.46, y, 1.12 + math.sin(a) * 0.4)); add(tube(p, p + Vector((r.uniform(-.1, .1), r.uniform(-.16, .16), r.uniform(-.04, .1))), 0.008, 0.004, hay, 4))
            add(box((0, -0.8, 1.22), (1.1, 0.3, 0.05), wood))
            for x in (-0.68, 0.68): wheel(x, -0.62, 0.42, wood); wheel(x, 0.82, 0.48, wood)
            s.seat(look(None, 1, ("short", BROWN), [("tunika", "#6f6a42"), ("kapelusz", "#a88a4c")]), (0, -0.8, 1.24))

    def seat(s, spec, at):
        p = Person(spec, seat=2)
        hip = p.body.heads["thigh_l"]
        p.at = np.array([at[0], at[1] - hip[1], at[2] - hip[2] + 0.09]); s.people.append(p)

    def frame(s, walk, M):
        turn = Matrix([list(row) for row in M]).to_4x4()
        for o in s.fixed: o.matrix_world = turn
        for objs, at in s.wheels:
            spin = Matrix.Translation(at) @ Matrix.Rotation((walk or 0) * math.pi / 4, 4, "X")
            for o in objs: o.matrix_world = turn @ spin
        for p in s.people: p.frame(None, M)

class Guest:
    """Gość karczmy siedzący na stołku (bez ruchu)."""
    def __init__(s, spec):
        s.man = Person(spec, seat=12)
        hip = s.man.body.heads["thigh_l"]; s.man.at = np.array([0, -0.02 - hip[1], 0.7 - hip[2]])
    def frame(s, walk, M): s.man.frame(None, M)

class Rider:
    def __init__(s, spec, coat, mane, cloth):
        s.horse = Horse(coat, mane, cloth); s.man = Person(spec, seat=26)
    def frame(s, walk, M):
        s.horse.frame(walk, M)
        hip = s.man.body.heads["thigh_l"]
        s.man.at = np.array([0, 0.05 - hip[1], 1.56 - hip[2] + s.horse.up * 1.4]); s.man.frame(None, M)

ROBE = look(("outfit_ranger", "#4a2a3a", "#b08a40", "#4a3222"), 0)
KNIGHT = look(("outfit_knight", "#22304e", "#9298a6", "#4a3a30"), 1, None, [("szyszak", "#9aa0ae")])
## nazwa: (twórca, klatka w pikselach świata (szer., wys.), stopy nad dołem, gęstość, kolumny, cień (pół szer., pół dł., przesunięcie))
OTHERS = {
    "kon_gniady": (lambda: Horse("#57341f", "#1a1210"), (200, 190), 48, 1.35, 9, (0.3, 0.85, 0)),
    "kon_siwy": (lambda: Horse("#a7a29c", "#5a565a"), (200, 190), 48, 1.35, 9, (0.3, 0.85, 0)),
    "jezdziec": (lambda: Rider(ROBE, "#4a2c1c", "#17100e", "#5b2338"), (200, 220), 48, 1.35, 9, (0.32, 0.85, 0)),
    "rycerz_konny": (lambda: Rider(KNIGHT, "#8f8a86", "#3a373b", "#22304e"), (200, 220), 48, 1.35, 9, (0.32, 0.85, 0)),
    "gosc_1": (lambda: Guest(PEOPLE["kupiec"]), (110, 170), 24, 1.6, 1, (0.3, 0.3, 0)),
    "gosc_2": (lambda: Guest(PEOPLE["chlop"] | dict(more=[("tunika", "#54603f"), ("kufel", "")])), (110, 170), 24, 1.6, 1, (0.3, 0.3, 0)),
    "gosc_3": (lambda: Guest(PEOPLE["rzemieslnik"] | dict(more=[("tunika", "#7a4a30"), ("broda", BLACK), ("kufel", "")], hold="r")), (110, 170), 24, 1.6, 1, (0.3, 0.3, 0)),
    "kareta": (lambda: Wagon("kareta"), (400, 330), 125, 1.35, 4, (0.75, 1.35, 0)),
    "dorozka": (lambda: Wagon("dorozka"), (340, 300), 105, 1.35, 4, (0.62, 1.1, 0)),
    "woz": (lambda: Wagon("woz"), (340, 300), 105, 1.35, 4, (0.62, 1.25, 0)),
}
SPECS = {**{k: (lambda v=v: Person(v), (110, 180), 24, 1.6, 9, (0.26, 0.24, 0)) for k, v in PEOPLE.items()}, **OTHERS}

def render(name, out):
    make, size, foot, density, columns, blob = SPECS[name]
    reset(8); C.MATS.clear()
    s = bpy.context.scene
    lights(3.0, 0.55)
    for x, y, power, color in ((-3.0, 2.5, 4.5, (0.6, 0.7, 1.0)), (3.0, 2.0, 2.5, (1.0, 0.65, 0.35))):
        sun = bpy.data.lights.new("rim", "SUN"); sun.energy = power; sun.color = color
        o = bpy.data.objects.new("rim", sun); s.collection.objects.link(o)
        o.rotation_euler = Vector((-x, -y, -1.2)).to_track_quat("-Z", "Y").to_euler()
    C.mat = _layer_mat
    model = make()
    w, h = int(size[0] * density) // 2 * 2, int(size[1] * density) // 2 * 2
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co
    co.rotation_euler = (math.radians(90) - PITCH, 0, 0)
    s.render.resolution_x, s.render.resolution_y = w * 2, h * 2
    hu = h / density / PPU
    cam.sensor_fit = "VERTICAL"; cam.ortho_scale = hu
    up = Vector((0, math.sin(PITCH), math.cos(PITCH)))
    co.location = up * (hu / 2 - foot / PPU) + Vector((0, -math.cos(PITCH), math.sin(PITCH))) * 9
    tmp = os.path.join(tempfile.mkdtemp(), "f.png")
    def shot(mask):
        C.mask_mode(mask)
        s.cycles.samples = 3 if mask else 10
        s.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        return np.asarray(Image.open(tmp).convert("RGBA").resize((w, h), Image.BOX), np.float32) / 255
    outline, shade, lit = np.array([.063, .039, .055]), np.array([.62, .55, .68]), np.array([1.10, 1.07, 1.0])
    rows = range(ROWS) if not os.environ.get("TEST") else [int(c) for c in os.environ["TEST"]]
    cols = range(columns) if not os.environ.get("TEST") else (0, 3)
    cells = {}
    for d in rows:
        M = C.rot("z", -d * 45)
        for f in cols:
            walk = f / 4 if columns == 4 else None if f == 0 else (f - 1) / STEPS
            model.frame(walk, M)
            beauty, color = shot(False), shot(True)
            a = beauty[..., 3]
            # ten sam wzór co w character.gdshader, tylko policzony raz
            r = np.clip(beauty[..., :3] @ np.array([.3, .59, .11]) * 1.12 + .06, 0, 1)[..., None]
            rgb = np.clip(outline + (color[..., :3] * (shade + (lit - shade) * np.clip((r - .5) * 2, 0, 1)) - outline) * np.clip(r * 2, 0, 1), 0, 1)
            img = np.dstack([rgb, a])
            solid = Image.fromarray(((a > .4) * 255).astype(np.uint8))
            edge = (np.asarray(solid.filter(ImageFilter.MaxFilter(3))) > 0) & (a < .5)
            img[edge] = (*outline, .88)
            shadow = Image.new("L", (w, h))
            ell = [M @ np.array([math.cos(t) * blob[0], math.sin(t) * blob[1], 0]) for t in np.linspace(0, 2 * math.pi, 40)]
            ImageDraw.Draw(shadow).polygon([(w / 2 + p[0] * PPU * density, h - foot * density - p[1] * math.sin(PITCH) * PPU * density) for p in ell], fill=105)
            sh = np.asarray(shadow.filter(ImageFilter.GaussianBlur(3 * density)), np.float32) / 255
            al = img[..., 3] + sh * (1 - img[..., 3])
            img[..., :3] = np.where(al[..., None] > 0, img[..., :3] * (img[..., 3:] / np.maximum(al[..., None], 1e-6)), 0)
            img[..., 3] = al
            cells[d, f] = (img * 255 + .5).astype(np.uint8)
    seen = np.max([c[..., 3] for c in cells.values()], 0) > 6
    ys, xs = np.nonzero(seen.any(1))[0], np.nonzero(seen.any(0))[0]
    # wspólny wycinek, symetryczny w poziomie, żeby odbicie lustrzane trafiało w to samo miejsce
    half = int(min(w // 2, max(w // 2 - xs[0], xs[-1] + 1 - w // 2) + 1))
    y0, y1 = int(max(0, ys[0] - 1)), int(min(h, ys[-1] + 2))
    fw, fh = half * 2, y1 - y0
    sheet = Image.new("RGBA", (fw * len(cols), fh * len(rows)))
    for i, d in enumerate(rows):
        for j, f in enumerate(cols):
            sheet.paste(Image.fromarray(cells[d, f][y0:y1, w // 2 - half:w // 2 + half], "RGBA"), (j * fw, i * fh))
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, name + ".png"))
    info = {"frame": [fw, fh], "foot": [half, round(h - foot * density) - y0], "density": density, "columns": columns}
    if isinstance(model, Wagon): info["reach"] = round(model.reach * PPU, 1)
    json.dump(info, open(os.path.join(out, name + ".json"), "w"))

if __name__ == "__main__":
    for n in sys.argv[2:] or SPECS:
        render(n, sys.argv[1]); print("gotowe", n, flush=True)
