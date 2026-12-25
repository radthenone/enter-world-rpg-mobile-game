"""Bryły potworów (dawne arkusze 2D). Korzysta z nich tools/blender3d/monsters.py.

Użycie: python monsters.py KATALOG_WYJŚCIOWY [nazwy...]
Podgląd kilku klatek: TEST=1 python monsters.py /tmp/podglad wilk

Kolumny: 3 klatki postoju, 8 ruchu, 5 ataku i 4 śmierci. Wiersze: 5 kierunków od „w dół ekranu”
do „w górę”; pozostałe trzy to lustrzane odbicia. Stopy są 34 piksele nad dołem klatki.
"""
import math, os, random, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter
import bpy
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import characters as C
from common import reset, lights, lin, mesh, box, tube, ball, emission

IDLE, WALK, ATTACK, DEATH, ROWS = 3, 8, 5, 4, 5
PITCH = math.radians(30)
# postać gracza ma w grze 0.64 wielkości swojego arkusza
PPU = 0.64 * 100.0 / (1.7 * math.cos(PITCH))
FEET = 34

# ---------- materiały ----------
COLORS = {}
def paint(color, gray=0.7, rough=0.85, metal=0.0, grain=0.25, scale=22.0):
    m = bpy.data.materials.new("p"); m.use_nodes = True
    n, L = m.node_tree.nodes, m.node_tree.links.new
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = scale; noise.inputs["Detail"].default_value = 5
    tc = n.new("ShaderNodeTexCoord"); L(tc.outputs["Object"], noise.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB"); e = ramp.color_ramp.elements
    base = lin(color)[:3]; k = gray / 0.6
    e[0].position, e[1].position = 0.34, 0.68
    e[0].color = tuple(c * k * (1 - grain) for c in base) + (1,)
    e[1].color = tuple(min(1, c * k * (1 + grain * 0.8)) for c in base) + (1,)
    L(noise.outputs["Fac"], ramp.inputs["Fac"]); L(ramp.outputs["Color"], b.inputs["Base Color"])
    return m
C.mat = lambda channel, *a, **k: paint(COLORS[channel], *a, **k)

def bump(t): return math.sin(max(0.0, min(1.0, t)) * math.pi)
def lerp(points, t):
    """Wartość z równo rozłożonych punktów dla t w 0..1."""
    x = t * (len(points) - 1); i = min(int(x), len(points) - 2)
    return points[i] + (points[i + 1] - points[i]) * (x - i)

# ---------- istoty na szkielecie człowieka ----------
def skeleton(body, ang, lift, whole=None):
    G = {}
    for n in body.order:
        R = np.eye(3)
        for axis, deg in ang.get(n, []): R = (deg if axis == "m" else C.rot(axis, deg)) @ R
        h = body.heads[n]; t = h - R @ h; p = body.parents[n]
        PR, Pt = G[p] if p else (np.eye(3), lift)
        G[n] = (PR @ R, PR @ t + Pt)
    if whole is not None:
        W, w = whole
        G = {n: (W @ R, W @ t + w) for n, (R, t) in G.items()}
    out = np.zeros_like(body.V)
    for j, n in enumerate(body.names):
        idx = np.nonzero(body.W[:, j])[0]
        if len(idx):
            R, t = G[n]; out[idx] += body.W[idx, j:j + 1] * (body.V[idx] @ R.T + t)
    return out, G

def pose(body, kind, f, style):
    """Kąty stawów: kind to idle, walk, attack albo death, a f to faza 0..1."""
    hunch = style.get("hunch", 4); reach = style.get("reach", 0); stride = style.get("stride", 1.0); heavy = style.get("heavy", False)
    ang, lift, whole = {}, np.zeros(3), None
    def arm(side, up, elbow, out=0):
        k = "l" if side > 0 else "r"; d = body.drop * side
        ang["upperarm_" + k] = [("y", d - out * side), ("x", up)]
        ang["lowerarm_" + k] = [("m", body.straight[side]), ("y", d), ("x", elbow), ("y", -d)]
    for n in body.names:
        if n.split("_")[0] in ("index", "middle", "ring", "pinky"):
            ang[n] = [("y", style.get("fist", 28) * (1 if n.endswith("_l") else -1))]
    spread = style.get("spread", 0)
    ang["spine_01"] = [("x", hunch)]; ang["spine_03"] = [("x", hunch * 0.8)]; ang["head"] = [("x", -hunch * 1.3)]
    for k, s in (("l", 1), ("r", -1)):
        ang["thigh_" + k] = [("x", -hunch * 0.6 - 4), ("y", -spread * s)]; ang["calf_" + k] = [("x", hunch * 0.9 + 8)]
    lift[2] = -0.0006 * hunch
    if kind == "idle":
        b = math.sin(f * 2 * math.pi)
        arm(1, -reach + 2 * b, -18 - reach * 0.4, 6); arm(-1, -reach - 2 * b, -22 - reach * 0.4, 6)
        ang["spine_02"] = [("x", 2 * b)]
    elif kind == "walk":
        a, c = math.sin(f * 2 * math.pi), math.cos(f * 2 * math.pi)
        for k, s in (("l", 1), ("r", -1)):
            ang["thigh_" + k] = [("x", -31 * stride * s * a - 6 - hunch * 0.6), ("y", -spread * s)]
            ang["calf_" + k] = [("x", 14 + hunch * 0.7 + 58 * stride * max(0, s * c))]
        arm(1, -reach + 24 * a, -30 - reach * 0.4 - 14 * max(0, -a), 6); arm(-1, -reach - 24 * a, -34 - reach * 0.4 - 14 * max(0, a), 6)
        ang["spine_01"] = [("x", hunch + 4), ("z", 6 * a)]; ang["spine_03"] = [("x", hunch * 0.8), ("z", -10 * a)]
        lift[2] = 0.045 * abs(a) - 0.045
    elif kind == "attack":
        up = lerp([-40, -165, -175, -70, -30, -25], f); el = lerp([-70, -75, -55, -12, -10, -30], f)
        twist = lerp([8, 24, 20, -18, -24, -8], f); lean = lerp([0, -9, -6, 17, 20, 8], f)
        arm(-1, up, el, 10)
        both = style.get("both", False)
        arm(1, up + 8 if both else lerp([-10, -45, -50, 25, 35, 10], f), el if both else -45, 10 if both else 14)
        if both: twist *= 0.25
        ang["spine_01"] = [("x", hunch + lean * 0.6), ("z", twist * 0.5)]; ang["spine_03"] = [("x", hunch * 0.8 + lean * 0.7), ("z", twist)]
        ang["head"] = [("x", -hunch * 1.3 - lean * 0.7), ("z", -twist)]
        go = lerp([0.2, 0.0, 0.3, 1.0, 1.0, 0.5], f)
        ang["thigh_l"] = [("x", -34 * go - 6), ("y", -spread)]; ang["calf_l"] = [("x", 26 * go + 10)]
        ang["thigh_r"] = [("x", 22 * go - 4), ("y", spread)]; ang["calf_r"] = [("x", 14 * go + 10)]
        lift[1] = -0.12 * go; lift[2] = -0.05 * go
    else:
        fall = lerp([0.05, 0.38, 0.8, 1.0], f)
        arm(1, -60 * bump(fall) + 20, -30, 30 + 30 * fall); arm(-1, -80 * bump(fall) + 10, -20, 30 + 40 * fall)
        ang["spine_02"] = [("x", -12 * bump(fall))]; ang["head"] = [("x", -24 * fall), ("z", 26 * fall)]
        ang["thigh_l"] = [("x", -58 * bump(fall) - 10 * fall), ("y", -8)]; ang["calf_l"] = [("x", 70 * bump(fall) + 16)]
        ang["thigh_r"] = [("x", -38 * bump(fall)), ("y", 12)]; ang["calf_r"] = [("x", 60 * bump(fall) + 6)]
        whole = (C.rot("x", -86 * fall), np.array([0, -0.8 * fall, 0.13 * fall]))
    return skeleton(body, ang, lift, whole)

class Humanoid:
    def __init__(s, make, scale=1.0, **style):
        s.body = C.Body(); s.style = style; s.scale = scale
        C.TRIS = np.array([t for f in s.body.groups["body"] for t in ((f[0], f[1], f[2]), (f[0], f[2], f[3]))])
        s.items = make(s.body)
    def frame(s, kind, f, M):
        V, G = pose(s.body, kind, f, s.style)
        V = V * s.scale; G2 = {k: (R * s.scale, t * s.scale) for k, (R, t) in G.items()}
        N = C.normals(V, C.TRIS)
        for parts, rigid in s.items:
            for p in parts: p.update(V, N, M)
            for p in rigid: p.update(G2, M)

def dress(body, layer, c1, c2, fix):
    COLORS.update(c1=c1, c2=c2, fix=fix)
    return C.build(body, layer)

def gear(body):
    """Pomocnik: lista sztywnych części i skrót do przypinania ich do kości."""
    rigid = []
    return rigid, lambda o, bone: rigid.append(C.Rigid(o, bone))

def in_hand(body, put, objs, bone="hand_r", tilt=0.0):
    """Przedmiot zbudowany wzdłuż osi z trafia do dłoni i wystaje do przodu."""
    k = bone[-1]; c = (body.heads[bone] + body.heads["middle_01_" + k]) / 2
    # w dłoni opuszczonej wzdłuż ciała ostrze celuje do przodu i w dół
    d = Vector((body.heads["middle_01_" + k] - body.heads[bone]).tolist()).normalized()
    up = (Vector((0, -1, 0)) * math.cos(tilt) + d * math.sin(tilt)).normalized()
    side = up.cross(d).normalized(); fwd = side.cross(up)
    R = Matrix((side, fwd, up)).transposed()
    for o in objs:
        for v in o.data.vertices: v.co = R @ v.co + Vector(c.tolist())
        put(o, bone)

def eyes(body, put, color, r=0.013, power=6.0):
    for s in "lr":
        e = body.V[sorted({i for f in body.groups["helper-%s-eye" % s] for i in f})].mean(0)
        put(ball((e[0], e[1] - 0.016, e[2]), r, emission(color, power), 2, scale=(1.4, 0.7, 0.9)), "head")

def rusty_sword(length=0.72):
    m, trim, grip = paint("#8d8577", 0.75, 0.4, 0.7, 0.6, 30), paint("#6b4a2c", 0.6, 0.5, 0.5), paint("#2f221a", 0.5)
    w = 0.034
    vs = [(-w, 0, 0.07), (0, -0.01, 0.07), (w, 0, 0.07), (0, 0.01, 0.07), (-w * .8, 0, length * .85), (0, -0.007, length * .85), (w * .8, 0, length * .85), (0, 0.007, length * .85), (0, 0, length)]
    fs = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)] + [(4 + i, 4 + (i + 1) % 4, 8) for i in range(4)]
    return [mesh(vs, fs, m), tube((0, 0, -0.1), (0, 0, 0.06), 0.016, 0.017, grip, 8), ball((0, 0, -0.11), 0.026, trim, 2), tube((-0.1, 0, 0.065), (0.1, 0, 0.065), 0.016, 0.016, trim, 8)]

def rags(body, put_items, color, top, bottom, off=0.05, flare=0.3, seed=1):
    """Poszarpany dół szaty na udach."""
    m = paint(color, 0.55, grain=0.5); r = random.Random(seed)
    V = body.V; ids = [i for f in body.groups["body"] for i in f if body.dom[i] in ("pelvis", "thigh_l", "thigh_r", "spine_01") and abs(V[i, 2] - top) < 0.06]
    rx = max(abs(V[ids, 0])) + off; y0, y1 = V[ids, 1].min() - off, V[ids, 1].max() + off
    cy, ry = (y0 + y1) / 2, (y1 - y0) / 2
    for side, bone in ((1, "thigh_l"), (-1, "thigh_r")):
        vs, fs, w, levels = [], [], 15, 6
        ends = [r.uniform(0.62, 1.0) for _ in range(w)]
        for k in range(levels + 1):
            for j in range(w):
                u = k / levels * ends[j]; g = 1 + flare * u; t = -math.pi / 2 + math.pi * j / (w - 1)
                vs.append((side * math.cos(t) * rx * g, cy + math.sin(t) * ry * g * (1 + 0.08 * math.sin(j * 2.7) * u), top - (top - bottom) * u))
        for k in range(levels):
            for j in range(w - 1):
                a = k * w + j; fs.append((a, a + 1, a + w + 1, a + w))
        put_items.append(C.Skirt(mesh(vs, fs, m, True), bone, top, bottom))

def make_skeleton(body):
    rigid, put = gear(body); hd = body.heads
    bone = paint("#d6c8a4", 0.72, 0.6, grain=0.45, scale=30); dark = paint("#1c1512", 0.2); old = paint("#a89672", 0.55, 0.7, grain=0.5, scale=30)
    top = body.V[[i for f in body.groups["body"] for i in f], 2].max()
    c = np.array([0, hd["head"][1], (hd["head"][2] + top) / 2 + 0.015])
    put(ball(c + (0, 0.012, 0.02), 0.108, bone, 3, scale=(0.86, 1.08, 1.0)), "head")
    put(box(c + (0, -0.052, -0.075), (0.105, 0.085, 0.07), bone, bevel=0.018), "head")
    put(box(c + (0, -0.05, -0.128), (0.092, 0.085, 0.026), old, bevel=0.01), "head")
    for x in (-1, 1):
        put(ball(c + (x * 0.038, -0.088, -0.005), 0.029, dark, 2, scale=(1, 0.6, 1)), "head")
        put(ball(c + (x * 0.038, -0.104, -0.005), 0.0125, emission("#ff7a2a", 9), 2), "head")
        put(ball(c + (x * 0.062, -0.06, -0.045), 0.026, bone, 2, scale=(1, 0.9, 0.55)), "head")
    put(ball(c + (0, -0.1, -0.045), 0.013, dark, 1), "head")
    for k in range(5): put(box(c + ((k - 2) * 0.019, -0.097, -0.112), (0.012, 0.008, 0.02), bone), "head")
    spine = [hd["pelvis"], hd["spine_01"], hd["spine_02"], hd["spine_03"], hd["neck_01"], hd["head"]]
    names = ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01"]
    for a, b, n in zip(spine, spine[1:], names):
        for k in range(3):
            put(ball(a + (b - a) * (k + .5) / 3 + (0, 0.02, 0), 0.03, bone, 2, scale=(1, 1, 0.75)), n)
    z0, z1 = hd["spine_02"][2] + 0.0, hd["neck_01"][2] - 0.03
    for k in range(7):          # żebra
        u = k / 6; z = z0 + (z1 - z0) * u; r = 0.105 + 0.045 * math.sin(u * math.pi * 0.85 + 0.35); n = "spine_02" if u < 0.35 else "spine_03"
        for x in (-1, 1):
            pts = [(x * math.sin(t) * r, 0.035 - 0.02 + math.cos(t) * r * 0.82, z - 0.05 * (t / math.pi) + 0.02) for t in np.linspace(0.1, 2.75, 9)]
            for a, b in zip(pts, pts[1:]): put(tube(a, b, 0.0115, 0.0115, bone, 5), n)
    put(box((0, -0.105, (z0 + z1) / 2 + 0.02), (0.032, 0.016, 0.19), bone, bevel=0.006), "spine_03")
    for x in (-1, 1): put(ball(hd["pelvis"] + (x * 0.07, 0.0, 0.03), 0.075, bone, 3, scale=(0.95, 0.75, 0.9)), "pelvis")
    for s in "lr":
        put(tube(hd["clavicle_" + s], hd["upperarm_" + s], 0.014, 0.016, bone, 6), "clavicle_" + s)
        put(ball(hd["upperarm_" + s], 0.036, bone, 2), "upperarm_" + s)
        for a, b, r in (("upperarm_", "lowerarm_", 0.021), ("thigh_", "calf_", 0.028), ("calf_", "foot_", 0.023)):
            p, q = hd[a + s], hd[b + s]
            put(tube(p, q, r, r * 0.8, bone, 8), a + s); put(ball(q, r * 1.65, bone, 2), a + s)
        p, q = hd["lowerarm_" + s], hd["hand_" + s]
        for d in (-0.014, 0.014): put(tube(p + (0, d, 0), q + (0, d, 0), 0.012, 0.012, bone, 6), "lowerarm_" + s)
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            chain = [hd["hand_" + s]] + [hd["%s_0%d_%s" % (finger, k, s)] for k in (1, 2, 3)]
            for k, (a, b) in enumerate(zip(chain, chain[1:])): put(tube(a, b, 0.0095, 0.008, bone, 5), "hand_" + s if k == 0 else "%s_0%d_%s" % (finger, k, s))
        f = hd["foot_" + s]; put(box((f[0], f[1] - 0.075, 0.025), (0.07, 0.2, 0.04), bone, bevel=0.015), "foot_" + s)
    rags(body, rigid, "#4a2a26", hd["spine_01"][2] + 0.02, hd["calf_l"][2] + 0.1, 0.0, 0.3, 4)
    iron = paint("#6e665c", 0.6, 0.45, 0.7, 0.55, 26)
    put(ball(hd["upperarm_l"] + (0.02, 0, 0.03), 0.09, iron, 3, scale=(1.1, 1.1, 0.7)), "upperarm_l")
    put(ball(c + (0, 0.012, 0.055), 0.116, iron, 3, scale=(0.9, 1.08, 0.75)), "head")
    in_hand(body, put, rusty_sword())
    return [([], rigid)]

def make_ghoul(body):
    items = [dress(body, "body", "#7f8764", "#7f8764", "#3a2c24")]
    rigid, put = gear(body); hd = body.heads
    eyes(body, put, "#ffd23c", 0.014, 7)
    claw = paint("#2a201a", 0.5, 0.35); sore = paint("#6e2a26", 0.6, 0.5, grain=0.5)
    for s in "lr":
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            a, b = hd["%s_02_%s" % (finger, s)], hd["%s_03_%s" % (finger, s)]
            d = (b - a) / np.linalg.norm(b - a)
            put(tube(b, b + d * 0.1 + np.array([0, -0.02, 0]), 0.013, 0.001, claw, 6), "%s_03_%s" % (finger, s))
    r = random.Random(3)
    for k in range(7):       # kręgi i kolce na plecach
        z = hd["spine_01"][2] + 0.05 + k * 0.065; back = max(body.V[i, 1] for f in body.groups["body"] for i in f if abs(body.V[i, 2] - z) < 0.03 and abs(body.V[i, 0]) < 0.05)
        put(tube((0, back - 0.02, z), (0, back + 0.045, z + 0.03), 0.02, 0.002, claw, 6), "spine_02" if k < 4 else "spine_03")
    for _ in range(9):
        i = r.choice([i for f in body.groups["body"] for i in f if body.dom[i].startswith(("spine", "thigh", "upperarm"))])
        put(ball(body.V[i], r.uniform(0.025, 0.045), sore, 2, scale=(1, 1, 1.4)), body.dom[i])
    front = min(body.V[i, 1] for f in body.groups["body"] for i in f if body.dom[i] == "head"); z = hd["head"][2] + 0.035
    put(box((0, front + 0.028, z), (0.07, 0.03, 0.036), paint("#1a0a0a", 0.2), bevel=0.01), "head")
    for k in range(5): put(tube(((k - 2) * 0.013, front + 0.012, z + 0.016), ((k - 2) * 0.013, front + 0.008, z - 0.006), 0.006, 0.001, paint("#d8cda8", 0.8), 4), "head")
    rags(body, rigid, "#3b3026", hd["spine_01"][2], hd["calf_l"][2] + 0.02, 0.025, 0.35, 8)
    return items + [([], rigid)]

def make_wraith(body):
    items = [dress(body, "outfit_mage", "#27343f", "#5fae9f", "#1b1f26")]
    rigid, put = gear(body); hd = body.heads
    glow = emission("#7dffe0", 3.0); dark = paint("#07090c", 0.2, grain=0)
    top = body.V[[i for f in body.groups["body"] for i in f], 2].max()
    c = np.array([0, hd["head"][1], (hd["head"][2] + top) / 2 + 0.01])
    put(ball(c + (0, -0.02, 0), 0.115, dark, 3, scale=(0.9, 1.0, 1.1)), "head")
    for x in (-1, 1): put(ball(c + (x * 0.042, -0.128, 0.01), 0.02, emission("#a8fff0", 10), 2, scale=(1.4, 0.5, 0.7)), "head")
    r = random.Random(5); ghost = paint("#b8d8d0", 0.7, 0.5)
    for s in "lr":
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            chain = [hd["hand_" + s]] + [hd["%s_0%d_%s" % (finger, k, s)] for k in (1, 2, 3)]
            for k, (a, b) in enumerate(zip(chain, chain[1:])): put(tube(a, b + (b - a) * 0.3, 0.012, 0.007, ghost, 5), "hand_" + s if k == 0 else "%s_0%d_%s" % (finger, k, s))
    put(ball((hd["hand_r"] + hd["middle_02_r"]) / 2 + (0, -0.07, 0), 0.045, glow, 2), "hand_r")
    torn = paint("#1c2730", 0.5, grain=0.5)
    for k in range(26):
        a = 2 * math.pi * k / 26; x, y = math.cos(a) * 0.3, math.sin(a) * 0.26
        put(tube((x, y, 0.42), (x * r.uniform(1.0, 1.35), y * r.uniform(1.0, 1.35) + 0.05, -r.uniform(0.02, 0.2)), 0.05, 0.004, torn, 5), "thigh_l" if x > 0 else "thigh_r")
    return items + [([], rigid)]

def make_bandit(body):
    items = [dress(body, "body", "#c08d6a", "#c08d6a", "#40352c"), dress(body, "outfit_ranger", "#5a3026", "#8a7a52", "#5a4028")]
    rigid, put = gear(body); hd = body.heads
    front = min(body.V[i, 1] for f in body.groups["body"] for i in f if body.dom[i] == "head"); z = hd["head"][2] + 0.04
    put(ball((0, front + 0.075, z), 0.093, paint("#7a1f1f", 0.6), 3, scale=(0.86, 1.0, 0.72)), "head")
    m = paint("#a7a9b2", 0.8, 0.3, 0.8, 0.25)
    vs = [(-.028, 0, .06), (.02, 0, .06), (-.02, 0, .4), (.045, 0, .38), (.02, 0, .66)]
    blade = mesh([(x, y, q) for y in (-.007, .007) for x, _, q in vs], [(0, 1, 3, 2), (2, 3, 4), (5, 7, 8, 6), (7, 9, 8), (0, 2, 7, 5), (2, 4, 9, 7), (1, 6, 8, 3), (3, 8, 9, 4)], m)
    grip = paint("#33241a", 0.5)
    in_hand(body, put, [blade, tube((0, 0, -0.09), (0, 0, 0.06), 0.016, 0.017, grip, 8), ball((0, 0, 0.06), 0.032, paint("#8a6a34", 0.7, 0.4, 0.7), 2, scale=(1.6, 1, 0.5))])
    return items + [([], rigid)]

def bulk(body, k, legs=1.0):
    """Masywniejsza budowa: szersze barki, grubsze ręce, mniejsza głowa względem ciała."""
    def f(p):
        p = np.array(p, float); z = p[..., 2]
        s = np.interp(z, [0, 0.5, 0.95, 1.25, 1.45, 1.55, 1.7], [legs * 1.15, legs * 1.12, 1.0 + k * 0.35, 1 + k, 1 + k * 0.85, 1 + k * 0.15, 1.05])
        p[..., 0] *= s; p[..., 1] = p[..., 1] * (1 + (s - 1) * 0.85)
        return p
    body.V = f(body.V); body.heads = {n: f(v) for n, v in body.heads.items()}

def make_demon(body):
    bulk(body, 0.42)
    items = [dress(body, "body", "#8e2218", "#8e2218", "#24140f")]
    rigid, put = gear(body); hd = body.heads
    horn = paint("#2a1d18", 0.6, 0.45, grain=0.6, scale=40); hide = paint("#4a100e", 0.5, 0.6, grain=0.5); glow = emission("#ff8a24", 6)
    eyes(body, put, "#ffc83c", 0.017, 9)
    top = body.V[[i for f in body.groups["body"] for i in f], 2].max(); c = np.array([0, hd["head"][1], top - 0.07])
    for x in (-1, 1):
        pts = [np.array(p) for p in ((0.07, -0.02, 0.02), (0.16, 0.0, 0.07), (0.25, -0.03, 0.15), (0.29, -0.09, 0.27), (0.26, -0.17, 0.36))]
        for k, (a, b) in enumerate(zip(pts, pts[1:])): put(tube(c + a * (x, 1, 1), c + b * (x, 1, 1), 0.05 - k * 0.011, 0.05 - (k + 1) * 0.0115, horn, 9), "head")
    front = min(body.V[i, 1] for f in body.groups["body"] for i in f if body.dom[i] == "head"); z = hd["head"][2] + 0.03
    put(box((0, front + 0.022, z), (0.095, 0.05, 0.05), glow, bevel=0.012), "head")
    for x in (-1, 1): put(tube((x * 0.036, front, z - 0.022), (x * 0.044, front - 0.02, z + 0.05), 0.012, 0.001, paint("#e0d2ae", 0.8), 5), "head")
    put(ball((0, front + 0.05, z - 0.055), 0.05, horn, 2, scale=(1, 0.8, 1.5)), "head")
    for s, x in (("l", 1), ("r", -1)):
        u = hd["upperarm_" + s]
        for k, (dx, dz, l) in enumerate(((0.0, 0.08, 0.2), (0.08, 0.05, 0.16), (-0.07, 0.09, 0.15))):
            put(tube(u + (x * dx, 0.02, dz - 0.03), u + (x * (dx * 1.8 + 0.05), 0.04, dz + l), 0.042, 0.002, horn, 7), "upperarm_" + s)
        put(ball(u + (x * 0.02, 0, 0.03), 0.13, hide, 3, scale=(1.05, 1.05, 0.75)), "upperarm_" + s)
        for finger in ("index", "middle", "ring", "pinky", "thumb"):
            a, b = hd["%s_02_%s" % (finger, s)], hd["%s_03_%s" % (finger, s)]; d = (b - a) / np.linalg.norm(b - a)
            put(tube(b, b + d * 0.1, 0.018, 0.001, horn, 6), "%s_03_%s" % (finger, s))
        f = hd["foot_" + s]; put(ball((f[0], f[1] - 0.05, 0.06), 0.1, horn, 2, scale=(0.9, 1.3, 0.75)), "foot_" + s)
        # błoniaste skrzydła
        root = np.array([x * 0.1, hd["spine_03"][1] + 0.16, hd["spine_03"][2] + 0.1])
        elbow = root + (x * 0.42, 0.2, 0.42); tips = [root + np.array(p) * (x, 1, 1) for p in ((1.0, 0.3, 0.32), (0.92, 0.34, -0.1), (0.66, 0.32, -0.4), (0.3, 0.24, -0.52))]
        put(tube(root, elbow, 0.045, 0.034, horn, 8), "spine_03"); put(tube(elbow, elbow + (x * 0.02, 0, 0.12), 0.03, 0.002, horn, 6), "spine_03")
        for t in tips: put(tube(elbow, t, 0.026, 0.005, horn, 6), "spine_03")
        vs, fs = [tuple(elbow), tuple(root)], []
        rim = [tips[0]]
        for a, b in zip(tips, tips[1:]): rim += [(a + b) / 2 * 0.86 + elbow * 0.14, b]
        rim.append(root + (0, 0.03, -0.3))
        base = len(vs); vs += [tuple(p) for p in rim]; fs = [(0, base + i, base + i + 1) for i in range(len(rim) - 1)] + [(0, base + len(rim) - 1, 1)]
        put(mesh(vs, fs, paint("#5a1512", 0.55, 0.7, grain=0.6, scale=9)), "spine_03")
    chest = min(body.V[i, 1] for f in body.groups["body"] for i in f if body.dom[i].startswith("spine_03"))
    r = random.Random(2)
    for k in range(9):      # żarzące się pęknięcia
        x, z = r.uniform(-0.17, 0.17), hd["spine_02"][2] + r.uniform(-0.05, 0.3)
        put(tube((x, chest - 0.003 + abs(x) * 0.35, z), (x + r.uniform(-.06, .06), chest + abs(x) * 0.35 + 0.004, z + r.uniform(.05, .1)), 0.009, 0.002, glow, 5), "spine_03")
    tail = [np.array(p) for p in ((0, 0.13, 0.9), (0, 0.35, 0.7), (0.05, 0.58, 0.55), (0.12, 0.8, 0.6), (0.16, 0.95, 0.78))]
    for k, (a, b) in enumerate(zip(tail, tail[1:])): put(tube(a, b, 0.06 - 0.012 * k, 0.048 - 0.012 * k, hide, 8), "pelvis")
    put(tube(tail[-1], tail[-1] + (0.02, 0.06, 0.12), 0.05, 0.002, horn, 4), "pelvis")
    rags(body, rigid, "#2c1a16", hd["spine_01"][2] - 0.02, hd["calf_l"][2] + 0.05, 0.02, 0.25, 6)
    return items + [([], rigid)]

def make_golem(body):
    bulk(body, 0.5, 1.1)
    rigid, put = gear(body); hd = body.heads; r = random.Random(11)
    rock = [paint(c, 0.62, 0.95, grain=0.55, scale=9) for c in ("#6e6a66", "#7b756c", "#5c5a5e")]
    moss = paint("#56653a", 0.55, 0.95, grain=0.6, scale=20); glow = emission("#ff9a3c", 6)
    def stone(at, size, bone, scale=(1, 1, 1)): put(ball(at, size, r.choice(rock), 2, 0.09, scale, r), bone)
    top = body.V[[i for f in body.groups["body"] for i in f], 2].max()
    c = np.array([0, hd["head"][1] - 0.06, top - 0.13])
    stone(c, 0.13, "head", (1.0, 1.0, 0.9)); stone(c + (0, -0.05, 0.075), 0.1, "head", (1.25, 0.9, 0.45))
    for x in (-1, 1): put(ball(c + (x * 0.05, -0.122, 0.018), 0.023, glow, 2, scale=(1.4, 0.7, 0.8)), "head")
    s3, s2, p = hd["spine_03"], hd["spine_02"], hd["pelvis"]
    stone(s3 + (0, -0.02, 0.06), 0.33, "spine_03", (1.15, 0.8, 0.78)); stone(s2 + (0, -0.02, -0.0), 0.23, "spine_02", (1.1, 0.85, 0.8)); stone(p, 0.2, "pelvis", (1.15, 0.9, 0.75))
    for x in (-1, 1): stone(s3 + (x * 0.17, -0.13, 0.08), 0.15, "spine_03", (1.1, 0.8, 0.9))
    for x, y in ((-.12, .16), (.1, .2), (0, .1)): put(ball(s3 + (x, y, 0.26), 0.12, moss, 2, 0.12, (1.2, 1, 0.4), r), "spine_03")
    for k in range(6):
        a = s2 + (r.uniform(-.15, .15), -0.225, r.uniform(-.02, .28)); put(tube(a, a + (r.uniform(-.08, .08), 0.0, r.uniform(.04, .1)), 0.014, 0.004, glow, 5), "spine_03")
    for s, x in (("l", 1), ("r", -1)):
        u, e, h = hd["upperarm_" + s], hd["lowerarm_" + s], hd["hand_" + s]
        stone(u + (x * 0.05, 0, 0.05), 0.2, "upperarm_" + s, (1, 0.95, 0.9)); stone((u + e) / 2 + (x * 0.03, 0, 0), 0.125, "upperarm_" + s, (0.95, 0.95, 1.25))
        stone(e, 0.12, "lowerarm_" + s); stone((e + h) / 2, 0.15, "lowerarm_" + s, (1, 1, 1.15)); stone(h + (h - e) * 0.3, 0.17, "hand_" + s, (0.95, 1.05, 1))
        for k in range(3): stone(h + (h - e) * 0.72 + (0, (k - 1) * 0.1, 0), 0.066, "hand_" + s)
        put(ball(u + (x * 0.06, 0.02, 0.2), 0.12, moss, 2, 0.12, (1.1, 1, 0.4), r), "upperarm_" + s)
        t, k_, f = hd["thigh_" + s], hd["calf_" + s], hd["foot_" + s]
        stone((t + k_) / 2, 0.155, "thigh_" + s, (0.95, 0.95, 1.25)); stone(k_, 0.115, "calf_" + s); stone((k_ + f) / 2, 0.14, "calf_" + s, (1, 1, 1.25)); stone((f[0], f[1] - 0.06, 0.085), 0.15, "foot_" + s, (1, 1.3, 0.62))
    return [([], rigid)]

# ---------- bestie z kapsuł zlanych w jedną siatkę ----------
def blend(caps, m, voxel=0.018, smooth=6):
    verts, faces = [], []
    for a, b, r0, r1 in caps:
        a, b = Vector(a), Vector(b); d = b - a; q = d.to_track_quat("Z", "Y"); n, base = 14, len(verts)
        for c, r, lats in ((a, r0, (-80, -50, -20, 0)), (b, r1, (0, 20, 50, 80))):
            for lat in lats:
                t = math.radians(lat)
                for i in range(n):
                    w = 2 * math.pi * i / n; verts.append(c + q @ Vector((math.cos(w) * math.cos(t) * r, math.sin(w) * math.cos(t) * r, math.sin(t) * r)))
        for k in range(7):
            for i in range(n): j = (i + 1) % n; faces.append((base + k * n + i, base + k * n + j, base + (k + 1) * n + j, base + (k + 1) * n + i))
        faces.append(tuple(base + i for i in reversed(range(n)))); faces.append(tuple(base + 7 * n + i for i in range(n)))
    o = mesh(verts, faces, m)
    rm = o.modifiers.new("r", "REMESH"); rm.mode = "VOXEL"; rm.voxel_size = voxel; rm.use_smooth_shade = True
    sm = o.modifiers.new("s", "SMOOTH"); sm.factor = 0.5; sm.iterations = smooth
    return o

class Beast:
    def __init__(s): s.objs = []
    def frame(s, kind, f, M):
        for o in s.objs: bpy.data.meshes.remove(o.data)
        s.objs = []; s.build(kind, f)
        whole = np.eye(4)
        if kind == "death":
            fall = lerp([0.1, 0.5, 0.9, 1.0], f)
            whole[:3, :3] = C.rot("y", s.roll * fall); whole[2, 3] = s.drop * fall
        T = np.eye(4); T[:3, :3] = M
        for o in s.objs: o.matrix_world = Matrix((T @ whole).tolist())
    def add(s, o): s.objs.append(o); return o

def turn(d, deg):
    a = math.radians(deg); return Vector((d[0], d[1] * math.cos(a) - d[2] * math.sin(a), d[1] * math.sin(a) + d[2] * math.cos(a)))

class Wolf(Beast):
    roll, drop = 84, 0.16
    def __init__(s):
        super().__init__()
        s.fur = paint("#5e5a5c", 0.6, 0.9, grain=0.55, scale=26); s.light = paint("#8a8278", 0.6, 0.9, grain=0.4, scale=30)
        s.black = paint("#151214", 0.3, 0.4); s.eye = emission("#ffc23c", 8); s.tooth = paint("#e8dfc4", 0.9, 0.4); s.gum = paint("#5a1a1c", 0.5, 0.4)
    def build(s, kind, f):
        ph = f * 2 * math.pi; run = kind == "walk"
        up = 0.07 * math.sin(ph) if run else 0.0; bend = 0.1 * math.cos(ph) if run else 0.0
        jaw, lunge, crouch = 0.05, 0.0, 0.0
        if kind == "attack": lunge = lerp([-0.05, -0.16, 0.02, 0.24, 0.18, 0.0], f); jaw = lerp([0.1, 0.3, 0.42, 0.42, 0.08, 0.05], f); crouch = lerp([0.03, 0.12, 0.05, -0.03, 0.0, 0.0], f)
        if kind == "idle": up = 0.008 * math.sin(ph)
        at = lambda x, y, z: Vector((x, y - lunge * (1.0 if y < 0.2 else 0.5), z + up - crouch * (1.0 if y < 0 else 0.35)))
        hip, chest = at(0, 0.42, 0.74 - bend), at(0, -0.26, 0.76 + bend)
        caps = [(hip, chest, 0.165, 0.215), (chest, at(0, -0.44, 0.78 + bend), 0.215, 0.18), (at(0, -0.3, 0.92 + bend), at(0, 0.05, 0.86), 0.12, 0.1)]
        head = at(0, -0.74, 0.98 + bend * 1.2 - (0.06 if run else 0)); caps += [(at(0, -0.4, 0.86 + bend), head, 0.175, 0.125)]
        nose = head + Vector((0, -0.29, -0.09)); caps += [(head, head + Vector((0, -0.1, -0.02)), 0.125, 0.1), (head + Vector((0, -0.08, -0.03)), nose, 0.075, 0.046)]
        low = head + Vector((0, -0.06, -0.09)); chin = low + turn((0, -0.2, -0.04), jaw * 100)
        caps.append((low, chin, 0.05, 0.028))
        for x in (-1, 1): caps.append((head + Vector((x * 0.068, 0.02, 0.08)), head + Vector((x * 0.085, 0.045, 0.23)), 0.045, 0.006))
        for x, front, phase in ((-1, 1, 0.0), (1, 1, 0.7), (-1, 0, math.pi + 0.3), (1, 0, math.pi + 1.0)):
            sw = math.sin(ph + phase) if run else 0.0; fl = max(0.0, math.cos(ph + phase)) if run else 0.0
            if kind == "attack" and front: sw, fl = -lunge * 3.2, max(0.0, lunge) * 2.0
            if front:
                p = at(x * 0.12, -0.3, 0.66 + bend); q = p + turn((0, 0.05, -0.27), 34 * sw); k = q + turn((0, -0.02, -0.27), 30 * sw + 50 * fl); caps += [(p, q, 0.095, 0.056), (q, k, 0.052, 0.036)]
            else:
                p = at(x * 0.115, 0.42, 0.68 - bend); st = p + turn((0, -0.05, -0.2), 36 * sw); q = st + turn((0, 0.15, -0.16), 36 * sw - 10 * fl); k = q + turn((0, -0.04, -0.23), 34 * sw + 36 * fl)
                caps += [(p, st, 0.125, 0.08), (st, q, 0.07, 0.042), (q, k, 0.04, 0.034)]
            foot = k + turn((0, -0.07, -0.02), 40 * fl); foot.z = max(foot.z, 0.035); caps.append((k, foot, 0.04, 0.042))
        s.add(blend(caps, s.fur))
        r = random.Random(4)
        def tuft(p, d, l, m=None, w=0.026): s.add(tube(p, p + d * l, w, 0.002, m or s.fur, 5))
        for _ in range(110):     # grzywa i futro na karku
            u = r.random(); a = r.uniform(-1.9, 1.9); c = at(0, -0.62 + 0.5 * u, 0.9 + bend - 0.08 * u); rr = 0.15 + 0.05 * u
            n = Vector((math.sin(a), 0, math.cos(a))); tuft(c + n * rr * 0.9, (n * 0.55 + Vector((0, 0.9, 0.1))).normalized(), r.uniform(.1, .19), s.light if abs(a) > 1.4 else None)
        for k in range(34):
            y = -0.1 + 0.55 * k / 34; tuft(at(r.uniform(-.05, .05), y, 0.9 - 0.02 * k / 34 - bend * (y + .1)), Vector((r.uniform(-.3, .3), 0.8, 0.5)).normalized(), r.uniform(.07, .13))
        base, sway = at(0, 0.56, 0.78 - bend), 0.1 * math.sin(ph + 1)
        for k in range(46):
            u = r.random(); p = base + Vector((sway * u, 0.42 * u, -0.22 * u + 0.12 * u * u)); tuft(p, Vector((r.uniform(-.5, .5), 0.9, r.uniform(-.5, .2))).normalized(), r.uniform(.1, .17), s.light if u > .75 else None, 0.032)
        s.add(ball(nose + Vector((0, -0.035, 0.012)), 0.026, s.black, 2))
        for x in (-1, 1):
            s.add(ball(head + Vector((x * 0.07, -0.096, 0.035)), 0.0165, s.eye, 2))
            for t in (0.35, 0.7, 0.95): s.add(tube(head.lerp(nose, t) + Vector((x * 0.036, -0.03, -0.045)), head.lerp(nose, t) + Vector((x * 0.036, -0.035, -0.1)), 0.0095, 0.001, s.tooth, 5))
            s.add(tube(low.lerp(chin, 0.9) + Vector((x * 0.02, 0, 0.02)), low.lerp(chin, 0.9) + Vector((x * 0.02, 0, 0.07)), 0.0085, 0.001, s.tooth, 5))
        s.add(tube(low + Vector((0, 0, 0.03)), low.lerp(chin, 0.8) + Vector((0, 0, 0.028)), 0.032, 0.018, s.gum, 7))

class Spider(Beast):
    roll, drop = 172, 0.62
    def __init__(s):
        super().__init__()
        s.shell = paint("#3d2a2c", 0.6, 0.45, grain=0.5, scale=18); s.hair = paint("#5a4238", 0.6, 0.9, grain=0.5); s.leg = paint("#3a2a2c", 0.6, 0.5, grain=0.4, scale=26)
        s.mark = paint("#a3201c", 0.75, 0.5); s.eye = emission("#ff3a24", 8); s.fang = paint("#d0b890", 0.8, 0.35)
    def build(s, kind, f):
        ph = f * 2 * math.pi; r = random.Random(9); death = kind == "death"
        rise = lerp([0.02, 0.2, 0.24, 0.02, -0.03, 0.0], f) if kind == "attack" else 0.0
        fwd = lerp([0.0, 0.12, 0.05, -0.2, -0.16, 0.0], f) if kind == "attack" else 0.0
        bob = 0.015 * math.sin(2 * ph) if kind == "walk" else 0.01 * math.sin(ph)
        body = Vector((0, -0.14 + fwd, 0.4 + bob + rise * 0.5)); tail = Vector((0, 0.42 + fwd * 0.6, 0.5 + bob - rise * 0.3))
        s.add(ball(body, 0.21, s.shell, 3, scale=(0.95, 1.15, 0.72))); s.add(ball(tail, 0.33, s.shell, 4, scale=(0.95, 1.2, 0.88))); s.add(ball(body + Vector((0, -0.2, 0.02 + rise * 0.2)), 0.13, s.shell, 3, scale=(1, 0.9, 0.8)))
        for k in range(4): s.add(ball(tail + Vector((0, -0.12 + k * 0.13, 0.285 - 0.05 * abs(k - 1.2))), 0.085 - k * 0.01, s.mark, 2, scale=(1.5 if k % 2 == 0 else 0.7, 0.8, 0.4)))
        for _ in range(130):
            n = Vector((r.gauss(0, 1), r.gauss(0.2, 1), r.gauss(0.4, 1))).normalized(); p = tail + Vector((n.x * 0.31, n.y * 0.39, n.z * 0.285)); s.add(tube(p, p + (n + Vector((0, 0.7, 0))).normalized() * r.uniform(.05, .1), 0.009, 0.001, s.hair, 4))
        head = body + Vector((0, -0.29, 0.04 + rise * 0.2))
        for x, z, q in ((0.03, 0.04, .02), (0.075, 0.045, .015), (0.05, 0.075, .013), (0.1, 0.02, .011)):
            for k in (-1, 1): s.add(ball(head + Vector((k * x, 0.012 + abs(x) * 0.35, z)), q, s.eye, 2))
        for k in (-1, 1):
            a = head + Vector((k * 0.045, -0.0, -0.04)); b = a + Vector((k * 0.015, -0.05, -0.05)); s.add(tube(a, b, 0.034, 0.024, s.leg, 7)); s.add(tube(b, b + Vector((-k * 0.02, -0.02, -0.1)), 0.018, 0.001, s.fang, 6))
        for side in (-1, 1):
            for i in range(4):
                a = math.radians([-58, -20, 18, 56][i]); d = Vector((math.cos(a) * side, math.sin(a), 0)); phase = ph + (0 if (i + (side > 0)) % 2 else math.pi)
                step = math.sin(phase) if kind == "walk" else 0.0; hop = max(0.0, math.cos(phase)) if kind == "walk" else 0.0
                root = body + Vector((d.x * 0.17, d.y * 0.2, 0)); d2 = Matrix.Rotation(0.3 * step * -side, 3, "Z") @ d
                if kind == "attack" and i == 0:
                    knee = root + d2 * 0.22 + Vector((0, -0.12, 0.3 + rise)); tip = knee + Vector((side * 0.02, -0.38, 0.1 + rise * 1.6 - (0.7 if f > .55 else 0)))
                    mid = knee.lerp(tip, 0.45) + Vector((0, 0, 0.06))
                elif death:
                    c = 1 - 0.55 * lerp([0, .5, .9, 1], f); knee = root + d2 * 0.34 * c + Vector((0, 0, 0.27)); mid = knee + d2 * 0.12 * c + Vector((0, 0, -0.1)); tip = root + d2 * 0.5 * c - Vector((0, 0, 0.3 * c - 0.05))
                else:
                    knee = root + d2 * 0.4 + Vector((0, 0, 0.3 + 0.06 * hop)); mid = root + d2 * 0.66 + Vector((0, 0, 0.1 + 0.1 * hop)); tip = root + d2 * 0.88; tip.z = 0.015 + 0.13 * hop
                s.add(tube(root, knee, 0.044, 0.036, s.leg, 7)); s.add(ball(knee, 0.041, s.hair, 2)); s.add(tube(knee, mid, 0.036, 0.024, s.leg, 7)); s.add(tube(mid, tip, 0.024, 0.005, s.leg, 6))
                for k in range(5):
                    p = knee.lerp(mid, k / 5); s.add(tube(p, p + Vector((r.uniform(-.05, .05), r.uniform(-.05, .05), 0.06)), 0.007, 0.001, s.hair, 4))

# nazwa: (budowa, bok klatki w pikselach, gęstość: piksele arkusza na piksel świata)
SPECS = {
    "wilk": (Wolf, 168, 1.7), "pajak": (Spider, 184, 1.7),
    "szkielet": (lambda: Humanoid(make_skeleton, hunch=7), 168, 1.7),
    "ghul": (lambda: Humanoid(make_ghoul, 0.98, hunch=19, reach=34, fist=8, stride=1.15, both=True, spread=5), 168, 1.7),
    "upior": (lambda: Humanoid(make_wraith, 1.08, hunch=9, reach=38, fist=6, stride=0.25, both=False), 176, 1.7),
    "bandyta": (lambda: Humanoid(make_bandit, hunch=6), 168, 1.7),
    "golem": (lambda: Humanoid(make_golem, 1.3, hunch=8, reach=8, stride=0.7, both=True, spread=9), 200, 1.4),
    "demon": (lambda: Humanoid(make_demon, 1.38, hunch=10, reach=12, fist=12, stride=0.85, spread=8), 204, 1.25),
}

def render(name, out):
    make, size, density = SPECS[name]
    s = reset(12)
    lights(4.3, 0.85)
    for x, y, power, color in ((-3.0, 2.5, 5.0, (0.6, 0.7, 1.0)), (3.0, 2.0, 2.8, (1.0, 0.65, 0.35))):
        sun = bpy.data.lights.new("rim", "SUN"); sun.energy = power; sun.color = color
        o = bpy.data.objects.new("rim", sun); s.collection.objects.link(o)
        o.rotation_euler = Vector((-x, -y, -1.2)).to_track_quat("-Z", "Y").to_euler()
    model = make()
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co
    co.rotation_euler = (math.radians(90) - PITCH, 0, 0)
    s.render.resolution_x = s.render.resolution_y = size * 2
    high = size / density / PPU; cam.ortho_scale = high
    co.location = Vector((0, math.sin(PITCH), math.cos(PITCH))) * (high / 2 - FEET / density / PPU) + Vector((0, -math.cos(PITCH), math.sin(PITCH))) * 9
    tmp = os.path.join(tempfile.mkdtemp(), "f.png"); s.render.filepath = tmp
    cells = [("idle", i / IDLE) for i in range(IDLE)] + [("walk", i / WALK) for i in range(WALK)]
    cells += [("attack", (i + 0.5) / ATTACK) for i in range(ATTACK)] + [("death", i / (DEATH - 1)) for i in range(DEATH)]
    rows = range(ROWS)
    if os.environ.get("TEST"): cells, rows = [cells[i] for i in (0, 4, 7, 12, 14, 17, 19)], (0, 1, 2)
    sheet = Image.new("RGBA", (size * len(cells), size * len(rows)))
    for y, d in enumerate(rows):
        M = C.rot("z", -d * 45)
        for x, (kind, f) in enumerate(cells):
            model.frame(kind, f, M)
            bpy.ops.render.render(write_still=True)
            img = np.asarray(Image.open(tmp).convert("RGBA").resize((size, size), Image.BOX)).copy()
            a = img[..., 3]
            solid = Image.fromarray(((a > 100) * 255).astype(np.uint8))
            edge = (np.asarray(solid.filter(ImageFilter.MaxFilter(3))) > 0) & (a < 128)
            img[edge] = (16, 10, 14, 225)
            sheet.paste(Image.fromarray(img, "RGBA"), (x * size, y * size))
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, name + ".png"))

if __name__ == "__main__":
    for n in sys.argv[2:] or SPECS:
        render(n, sys.argv[1]); print("gotowe", n, flush=True)
