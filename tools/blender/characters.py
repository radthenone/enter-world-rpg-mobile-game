"""Warstwy postaci (ciało, stroje, włosy) z modelu MakeHuman (CC0).

Użycie: python characters.py KATALOG_WYJŚCIOWY [warstwy...]
Format klatek opisuje README.md obok.
"""
import gzip, json, math, os, random, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter
import bpy
from mathutils import Vector, Matrix
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from common import reset, lights, mesh, box, tube, ball

HEIGHT = 1.7
LAYERS = ["body", "outfit_traveler", "outfit_mage", "outfit_knight", "outfit_ranger",
          "hair_short", "hair_long", "hair_ponytail", "hair_bun", "hair_curly", "hair_mohawk"]
DIRECTIONS, IDLE, WALK = 8, 4, 12

# ---------- model ----------
def load():
    V, groups, g = [], {}, None
    for l in gzip.open(os.path.join(HERE, "makehuman/base.obj.gz"), "rt"):
        if l.startswith("v "): V.append([float(x) for x in l.split()[1:4]])
        elif l.startswith("g "): g = l[2:].strip()
        elif l.startswith("f "): groups.setdefault(g, []).append([int(t.split("/")[0]) - 1 for t in l.split()[1:]])
    V = np.array(V)
    # rasa i płeć, a potem mocniejsza, bohaterska budowa
    for target, k in (("caucasian-male-young", 1.0), ("muscle", 0.7)):
        for l in gzip.open(os.path.join(HERE, "makehuman/%s.target.gz" % target), "rt"):
            p = l.split()
            if len(p) == 4 and not l.startswith("#"): V[int(p[0])] += [float(x) * k for x in p[1:]]
    body = sorted({i for f in groups["body"] for i in f})
    lo, hi = V[body, 1].min(), V[body, 1].max()
    s = HEIGHT / (hi - lo)
    V = np.stack([V[:, 0] * s, -V[:, 2] * s, (V[:, 1] - lo) * s], 1)
    rig = json.load(open(os.path.join(HERE, "makehuman/rig.game_engine.json")))
    rig = rig.get("bones", rig)
    W = json.load(gzip.open(os.path.join(HERE, "makehuman/weights.game_engine.json.gz"), "rt"))["weights"]
    heads, parents = {}, {}
    for name, b in rig.items():
        h = b["head"]
        if h.get("cube_name") in groups:
            heads[name] = V[sorted({i for f in groups[h["cube_name"]] for i in f})].mean(0)
        elif h.get("vertex_indices"):
            heads[name] = V[h["vertex_indices"]].mean(0)
        else:
            p = h["default_position"]; heads[name] = np.array([p[0] * s, -p[2] * s, (p[1] - lo) * s])
        parents[name] = b["parent"]
    names = list(rig)
    weights = np.zeros((len(V), len(names)))
    for j, n in enumerate(names):
        for i, w in W.get(n, []): weights[i, j] = w
    total = weights.sum(1, keepdims=True); total[total == 0] = 1
    weights /= total
    dom = np.array([names[j] for j in weights.argmax(1)])
    return V, groups, names, heads, parents, weights, dom

def rot(axis, deg):
    a = math.radians(deg); c, s = math.cos(a), math.sin(a)
    return np.array({"x": [[1, 0, 0], [0, c, -s], [0, s, c]], "y": [[c, 0, s], [0, 1, 0], [-s, 0, c]],
                     "z": [[c, -s, 0], [s, c, 0], [0, 0, 1]]}[axis])

class Body:
    def __init__(s):
        s.V, s.groups, s.names, s.heads, s.parents, s.W, s.dom = load()
        s.order, seen = [], set()
        def add(n):
            if n in seen or not n: return
            add(s.parents[n]); seen.add(n); s.order.append(n)
        for n in s.names: add(n)
        # ręce opuszczone wzdłuż ciała (model stoi w pozie A)
        d = s.heads["hand_l"] - s.heads["upperarm_l"]
        s.drop = math.degrees(math.atan2(d[0], -d[2])) - 9

        # w pozie A łokieć jest już mocno zgięty do przodu: najpierw go prostujemy
        s.straight = {}
        for side, c in ((1, "l"), (-1, "r")):
            u = s.heads["lowerarm_" + c] - s.heads["upperarm_" + c]; f = s.heads["hand_" + c] - s.heads["lowerarm_" + c]
            u, f = u / np.linalg.norm(u), f / np.linalg.norm(f)
            v = np.cross(f, u); K = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
            s.straight[side] = np.eye(3) + K + K @ K / (1 + f @ u)

    def pose(s, walk, idle):
        """walk: faza kroku 0..1 albo None. Zwraca (wierzchołki, {kość: (R, t)})."""
        def elbow(side, deg):
            # zgięcie łokcia wokół osi poziomej; bez tego ręka opuszczona z pozy A zgina się na ukos
            d = s.drop * side
            return [("m", s.straight[side]), ("y", d), ("x", deg), ("y", -d)]
        ang = {"upperarm_l": [("y", s.drop)], "upperarm_r": [("y", -s.drop)],
               "lowerarm_l": elbow(1, -10), "lowerarm_r": elbow(-1, -10)}
        lift = np.zeros(3)
        # palce lekko zaciśnięte, pod broń i tarczę
        for n in s.names:
            if n.split("_")[0] in ("index", "middle", "ring", "pinky"):
                ang[n] = [("y", 28 if n.endswith("_l") else -28)]
        if walk is None:
            b = math.sin(idle * 2 * math.pi)
            ang["spine_02"] = [("x", 1.2 * b)]; ang["head"] = [("x", -0.8 * b)]
            ang["upperarm_l"] = [("y", s.drop - 1.5 * b)]; ang["upperarm_r"] = [("y", -s.drop + 1.5 * b)]
            lift[2] = 0.004 * b
        else:
            # bieg: pochylony tułów, wysokie kolana, ręce zgięte w łokciach, faza lotu
            a = math.sin(walk * 2 * math.pi); c = math.cos(walk * 2 * math.pi)
            ang["thigh_l"] = [("x", -38 * a - 9)]; ang["thigh_r"] = [("x", 38 * a - 9)]
            ang["calf_l"] = [("x", 18 + 88 * max(0, c) + 14 * max(0, -a))]; ang["calf_r"] = [("x", 18 + 88 * max(0, -c) + 14 * max(0, a))]
            ang["foot_l"] = [("x", 14 * a)]; ang["foot_r"] = [("x", -14 * a)]
            ang["upperarm_l"] = [("y", s.drop), ("x", 30 * a + 12)]; ang["upperarm_r"] = [("y", -s.drop), ("x", -30 * a + 12)]
            ang["lowerarm_l"] = elbow(1, -68 - 30 * max(0, -a)); ang["lowerarm_r"] = elbow(-1, -68 - 30 * max(0, a))
            ang["spine_01"] = [("x", 9), ("z", 7 * a)]; ang["spine_03"] = [("x", 4), ("z", -13 * a)]
            ang["head"] = [("x", -9)]
            lift[2] = 0.075 * abs(a) - 0.05
        for n, k in (("head", 1.09), ("hand_l", 1.08), ("hand_r", 1.08)):
            ang[n] = ang.get(n, []) + [("m", np.eye(3) * k)]
        G = {}
        for n in s.order:
            R = np.eye(3)
            for axis, deg in ang.get(n, []): R = (deg if axis == "m" else rot(axis, deg)) @ R
            h = s.heads[n]; t = h - R @ h
            p = s.parents[n]
            PR, Pt = G[p] if p else (np.eye(3), lift)
            G[n] = (PR @ R, PR @ t + Pt)
        out = np.zeros_like(s.V)
        for j, n in enumerate(s.names):
            idx = np.nonzero(s.W[:, j])[0]
            if len(idx):
                R, t = G[n]
                out[idx] += s.W[idx, j:j + 1] * (s.V[idx] @ R.T + t)
        return out, G

# ---------- materiały: jasność w obrazie, kanał koloru w masce ----------
CHANNEL = {"c1": (0, 1, 0), "c2": (0, 0, 1), "fix": (0, 0, 0)}
MATS = []

def mat(channel, gray=0.7, rough=0.85, metal=0.0, grain=0.25, scale=22.0):
    m = bpy.data.materials.new("c"); m.use_nodes = True
    n, L = m.node_tree.nodes, m.node_tree.links.new
    b = n["Principled BSDF"]; out = n["Material Output"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = metal
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = scale; noise.inputs["Detail"].default_value = 5
    tc = n.new("ShaderNodeTexCoord"); L(tc.outputs["Object"], noise.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB"); e = ramp.color_ramp.elements
    lo, hi = gray * (1 - grain), min(1, gray * (1 + grain * 0.6))
    e[0].position, e[1].position = 0.34, 0.68
    e[0].color = (lo, lo, lo, 1); e[1].color = (hi, hi, hi, 1)
    L(noise.outputs["Fac"], ramp.inputs["Fac"]); L(ramp.outputs["Color"], b.inputs["Base Color"])
    em = n.new("ShaderNodeEmission"); em.inputs["Color"].default_value = CHANNEL[channel] + (1,)
    MATS.append((m, b.outputs[0], em.outputs[0], out.inputs["Surface"]))
    return m

def mask_mode(on):
    for m, beauty, mask, target in MATS:
        m.node_tree.links.new(mask if on else beauty, target)

# ---------- części ubrania ----------
class Shell:
    """Fragment siatki modelu odsunięty od skóry; porusza się razem z nim."""
    def __init__(s, body, faces, offset, material, noise=0.0, smooth=True, seed=1, relax=0):
        ids = sorted({i for f in faces for i in f}); back = {v: k for k, v in enumerate(ids)}
        s.ids = np.array(ids); s.faces = [[back[i] for i in f] for f in faces]
        r = np.random.default_rng(seed)
        s.off = offset + (r.uniform(0, noise, len(ids)) if noise else np.zeros(len(ids)))
        s.obj = mesh(body.V[s.ids], s.faces, material, smooth)
        s.relax = relax
        if relax:
            e = np.array([(f[i], f[(i + 1) % len(f)]) for f in s.faces for i in range(len(f))])
            s.a, s.b = np.concatenate([e[:, 0], e[:, 1]]), np.concatenate([e[:, 1], e[:, 0]])
            s.n = np.maximum(1, np.bincount(s.a, minlength=len(ids)))[:, None]

    def update(s, V, N, M):
        P = V[s.ids]
        for _ in range(s.relax):     # wygładza palce u stóp i mięśnie pod pancerzem
            P = np.stack([np.bincount(s.a, P[s.b, k], len(P)) for k in range(3)], 1) / s.n
        P = P + N[s.ids] * s.off[:, None]
        P = P @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()

class Rigid:
    """Przedmiot przypięty do kości (tworzony w pozycji spoczynkowej)."""
    def __init__(s, obj, bone):
        s.obj, s.bone = obj, bone
        s.base = np.array([v.co[:] for v in obj.data.vertices])

    def update(s, G, M):
        R, t = G[s.bone]
        P = (s.base @ R.T + t) @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()

def normals(V, tris):
    n = np.zeros_like(V)
    a, b, c = V[tris[:, 0]], V[tris[:, 1]], V[tris[:, 2]]
    fn = np.cross(b - a, c - a)
    for k in range(3): np.add.at(n, tris[:, k], fn)
    ln = np.linalg.norm(n, axis=1, keepdims=True); ln[ln == 0] = 1
    return n / ln

def build(body, layer):
    V, dom = body.V, body.dom
    faces = body.groups["body"]
    def has(i, *keys): return any(dom[i].startswith(k) for k in keys)
    def pick(pred, group="body"):
        return [f for f in body.groups[group] if all(pred(i, V[i]) for i in f)]
    TORSO = ("spine", "pelvis", "clavicle", "breast")
    ARMS = ("upperarm", "lowerarm")
    HANDS = ("hand", "thumb", "index", "middle", "ring", "pinky")
    LEGS = ("thigh", "calf", "pelvis")
    FEET = ("foot", "ball")
    parts, rigid = [], []
    def shell(f, off, m, **k):
        if f: parts.append(Shell(body, f, off, m, **k))
    def put(o, bone): rigid.append(Rigid(o, bone))
    hd = body.heads
    top = V[[i for f in faces for i in f], 2].max()
    waist = hd["spine_01"][2]; neck = hd["neck_01"][2]; knee = hd["calf_l"][2]; hip = hd["thigh_l"][2]
    head_c = np.array([0, hd["head"][1], (hd["head"][2] + top) / 2 + 0.01])
    eyes = [V[sorted({i for f in body.groups["helper-%s-eye" % s] for i in f})].mean(0) for s in "lr"]
    face_y = min(e[1] for e in eyes)

    def belt(z, m, buckle):
        ids = [i for f in faces for i in f if has(i, *TORSO) and abs(V[i, 2] - z) < 0.04]
        rx = max(abs(V[ids, 0])) + 0.035; y0, y1 = V[ids, 1].min() - 0.035, V[ids, 1].max() + 0.035
        cy, ry = (y0 + y1) / 2, (y1 - y0) / 2
        pts = [(math.cos(t) * rx, cy + math.sin(t) * ry, z) for t in np.linspace(0, 2 * math.pi, 25)]
        for a, b in zip(pts, pts[1:]): put(tube(a, b, 0.028, 0.028, m, 6), "pelvis")
        put(box((0, y0 - 0.02, z), (0.07, 0.03, 0.07), buckle, bevel=0.008), "pelvis")

    def skirt(m, length, flare, off=0.062, slit=0.0, top=None):
        """Rozkloszowany dół płaszcza lub szaty; nogawki kołyszą się z udami."""
        ids = [i for f in faces for i in f if has(i, "pelvis", "thigh", "spine_01") and abs(V[i, 2] - waist) < 0.05]
        rx = max(abs(V[ids, 0])) + off; y0, y1 = V[ids, 1].min() - off, V[ids, 1].max() + off
        cy, ry = (y0 + y1) / 2, (y1 - y0) / 2
        n = 28
        for side, bone in ((1, "thigh_l"), (-1, "thigh_r")):
            vs, fs = [], []
            levels = 6
            for k in range(levels + 1):
                u = k / levels
                if top is not None: u = 1 - (top - length) / (waist - length) * (1 - u)
                z = waist - (waist - length) * u; g = 1 + flare * u
                for j in range(n // 2 + 1):
                    t = -math.pi / 2 + math.pi * j / (n // 2)
                    fold = 1 + 0.07 * u * math.sin(j * 2.6)
                    x = side * max(slit * u, math.cos(t) * rx * g * fold)
                    vs.append((x, cy + math.sin(t) * ry * (g + 0.1 * u) * fold, z))
            w = n // 2 + 1
            for k in range(levels):
                for j in range(w - 1):
                    a = k * w + j
                    fs.append((a, a + 1, a + w + 1, a + w))
            o = mesh(vs, fs, m, True)
            sk = Skirt(o, bone, waist, length); rigid.append(sk)

    def hood(m, deep):
        """Kaptur: powłoka wokół głowy z otworem na twarz."""
        vs, fs = [], []
        nu, nv = 20, 12
        for j in range(nv + 1):
            lat = -0.62 + (math.pi / 2 + 0.62) * j / nv
            for i in range(nu + 1):
                lon = math.radians(-90 + 48 + (360 - 96) * i / nu)   # 0 = +x, -90 = przód
                r = 0.138 + deep
                x = math.cos(lat) * math.cos(lon) * r * 0.98
                y = math.cos(lat) * math.sin(lon) * r * 1.12
                z = math.sin(lat) * r * 1.12
                if j > nv - 3: y += (j - nv + 3) * 0.018   # czubek opada do tyłu
                vs.append((head_c[0] + x, head_c[1] + y + 0.008, head_c[2] + z))
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i
                fs.append((a, a + 1, a + nu + 2, a + nu + 1))
        put(mesh(vs, fs, m, True), "head")

    def cape(m, length, width):
        ids = [i for f in faces for i in f if has(i, "spine_03", "clavicle") and V[i, 2] > neck - 0.12]
        back = V[ids, 1].max() + 0.045
        vs, fs = [], []
        nx, nz = 10, 10
        for k in range(nz + 1):
            u = k / nz; z = neck - 0.03 - (neck - 0.03 - length) * u
            for j in range(nx + 1):
                t = j / nx * 2 - 1
                vs.append((t * width * (0.72 + 0.4 * u), back + 0.14 * u - 0.07 * t * t + 0.022 * math.sin(j * 2.3) * u, z))
        for k in range(nz):
            for j in range(nx):
                a = k * (nx + 1) + j; fs.append((a, a + 1, a + nx + 2, a + nx + 1))
        put(mesh(vs, fs, m, True), "spine_03")

    def ring(z_bone, bone, t, r, m, n=14):
        """Opaska wokół kończyny w punkcie t kości."""
        a, b = hd[z_bone], hd[bone]
        c = a + (b - a) * t; d = (b - a) / np.linalg.norm(b - a)
        u = np.cross(d, (0, 1, 0)); u /= np.linalg.norm(u); v = np.cross(d, u)
        pts = [c + (u * math.cos(q) + v * math.sin(q)) * r for q in np.linspace(0, 2 * math.pi, n)]
        for p, q in zip(pts, pts[1:]): put(tube(tuple(p), tuple(q), 0.012, 0.012, m, 5), z_bone)

    def girth(bone, nxt, t, extra):
        a, b = hd[bone], hd[nxt]
        c = a + (b - a) * t; d = (b - a) / np.linalg.norm(b - a)
        ids = np.array(sorted({i for f in faces for i in f if dom[i] == bone}))
        rel = V[ids] - c; along = rel @ d
        near = rel[np.abs(along) < 0.03] - np.outer(along[np.abs(along) < 0.03], d)
        return (np.percentile(np.linalg.norm(near, axis=1), 60) if len(near) else 0.05) + extra

    def straps(m, buckle):
        """Karwasze i buty z paskami."""
        for s_ in "lr":
            for t in (0.45, 0.85):
                ring("lowerarm_" + s_, "hand_" + s_, t, girth("lowerarm_" + s_, "hand_" + s_, t, 0.022), m)
            for t in (0.3, 0.72):
                ring("calf_" + s_, "foot_" + s_, t, girth("calf_" + s_, "foot_" + s_, t, 0.02), m)
            c = hd["calf_" + s_]
            put(box((c[0], c[1] - 0.085, c[2] - 0.13), (0.035, 0.015, 0.04), buckle, bevel=0.006), "calf_" + s_)

    def pauldron(side, m, edge, size=1.0, layers=3):
        bone = "upperarm_l" if side > 0 else "upperarm_r"
        c = hd[bone]
        for k in range(layers):
            r = (0.095 - 0.012 * k) * size
            at = (c[0] + side * (0.015 + k * 0.032), c[1] + 0.005, c[2] + 0.035 - k * 0.055)
            put(ball(at, r, m, 3, scale=(1.05, 1.1, 0.62)), bone)
            put(ball((at[0] + side * 0.012, at[1] - r * 0.95, at[2] - 0.01), 0.011, edge, 1), bone)

    def hem(m, length, flare, off):
        """Lamówka na dole płaszcza."""
        skirt(m, length, flare, off + 0.008, top=length + 0.045)

    if layer == "body":
        skin = mat("c1", 0.78, 0.6, grain=0.08, scale=60)
        cloth = mat("fix", 0.5)
        dark = mat("fix", 0.02, 0.3, grain=0)
        parts.append(Shell(body, faces, 0.0, skin))
        shell(pick(lambda i, p: has(i, "pelvis", "thigh") and hip - 0.1 < p[2] < waist + 0.02), 0.006, cloth)
        for e in eyes:
            side = 1 if e[0] > 0 else -1
            put(ball((e[0], e[1] - 0.012, e[2]), 0.0092, mat("fix", 0.9, 0.4, grain=0), 2, scale=(1.45, 0.55, 0.72)), "head")
            put(ball((e[0] - side * 0.001, e[1] - 0.0175, e[2]), 0.0052, dark, 2, scale=(1, 0.5, 1)), "head")
            put(tube((e[0] - side * 0.014, e[1] - 0.022, e[2] + 0.022), (e[0] + side * 0.018, e[1] - 0.016, e[2] + 0.026), 0.0048, 0.0024, mat("fix", 0.03, grain=0), 6), "head")
            put(tube((e[0] - 0.013, e[1] - 0.017, e[2] + 0.0065), (e[0] + 0.013, e[1] - 0.015, e[2] + 0.0065), 0.0022, 0.0022, dark, 5), "head")

    elif layer == "outfit_traveler":
        coat = mat("c1", 0.62, grain=0.4); trim = mat("c2", 0.6); leather = mat("fix", 0.45, 0.6, grain=0.45); pants = mat("fix", 0.3, grain=0.35)
        metal = mat("c2", 0.8, 0.35, 0.8)
        shell(pick(lambda i, p: has(i, *TORSO, *ARMS) and p[2] < neck - 0.02), 0.019, coat, noise=0.004)
        shell(pick(lambda i, p: has(i, *LEGS, *FEET) and p[2] < waist), 0.012, pants)
        shell(pick(lambda i, p: has(i, "calf", *FEET) and p[2] < knee - 0.05), 0.028, leather, relax=4)
        shell(pick(lambda i, p: has(i, "spine", "clavicle") and waist < p[2] < neck - 0.11), 0.028, mat("fix", 0.36, 0.6, grain=0.5), relax=2)
        straps(mat("fix", 0.2, 0.5), metal)
        pauldron(1, leather, metal)
        hem(trim, knee + 0.06, 0.3, 0.062)
        for k in range(4):
            put(ball((0, -0.175, waist + 0.08 + k * 0.065), 0.012, metal, 1), "spine_02")
        shell(pick(lambda i, p: has(i, "lowerarm") and abs(p[0]) > abs(hd["hand_l"][0]) - 0.09), 0.027, leather)
        skirt(coat, knee + 0.06, 0.3, slit=0.03)
        belt(waist + 0.02, leather, metal)
        put(tube((-0.16, -0.075, neck - 0.03), (0.13, -0.16, waist + 0.06), 0.02, 0.02, leather, 6), "spine_02")
        for a, b in zip(np.linspace(0, 2 * math.pi, 17)[:-1], np.linspace(0, 2 * math.pi, 17)[1:]):
            put(tube((math.cos(a) * 0.1, math.sin(a) * 0.09 - 0.005, neck - 0.015 + 0.025 * math.sin(a)),
                     (math.cos(b) * 0.1, math.sin(b) * 0.09 - 0.005, neck - 0.015 + 0.025 * math.sin(b)), 0.038, 0.038, trim, 8), "spine_03")
        put(box((0.2, -0.02, waist - 0.07), (0.07, 0.11, 0.12), leather, bevel=0.025), "pelvis")

    elif layer == "outfit_mage":
        robe = mat("c1", 0.55, grain=0.35); trim = mat("c2", 0.75, 0.5); leather = mat("fix", 0.4); gem = mat("c2", 0.95, 0.15, 0.5)
        shell(pick(lambda i, p: has(i, *TORSO, "thigh", "upperarm") and p[2] < neck - 0.01 and p[2] > hip - 0.12), 0.025, robe)
        shell(pick(lambda i, p: has(i, "lowerarm")), 0.05, robe, noise=0.01)
        shell(pick(lambda i, p: has(i, "lowerarm") and abs(p[0]) > abs(hd["hand_l"][0]) - 0.05), 0.062, trim)
        shell(pick(lambda i, p: has(i, *FEET)), 0.018, leather, relax=4)
        skirt(robe, 0.07, 0.75, 0.065)
        hem(trim, 0.07, 0.75, 0.065)
        for side in (-1, 1): pauldron(side, leather, gem, 0.9, 2)
        belt(waist + 0.03, trim, gem)
        for s in (-1, 1):
            put(box((s * 0.052, -0.165, (waist + neck) / 2 - 0.02), (0.035, 0.02, neck - waist - 0.08), trim, bevel=0.006), "spine_02")
            put(box((s * 0.075, -0.2, (waist + knee) / 2), (0.04, 0.015, waist - knee - 0.1), trim, bevel=0.005), "pelvis")
        put(ball((0, -0.19, neck - 0.09), 0.026, gem, 2), "spine_03")
        hood(robe, 0.02)

    elif layer == "outfit_knight":
        plate = mat("c2", 0.72, 0.28, 0.85, 0.3, 14); tabard = mat("c1", 0.6, grain=0.35); leather = mat("fix", 0.32, grain=0.4); mail = mat("fix", 0.42, 0.45, 0.7, 0.9, 90)
        shell(pick(lambda i, p: has(i, *TORSO, *ARMS, *LEGS) and p[2] < neck), 0.012, mail)
        shell(pick(lambda i, p: has(i, "spine", "clavicle") and waist + 0.04 < p[2] < neck - 0.035), 0.036, plate, relax=3)
        shell(pick(lambda i, p: has(i, "lowerarm", *HANDS)), 0.018, plate)
        shell(pick(lambda i, p: has(i, "calf", *FEET) and p[2] < knee + 0.04), 0.028, plate, relax=4)
        shell(pick(lambda i, p: has(i, "thigh") and knee + 0.05 < p[2] < hip - 0.07), 0.024, plate)
        for s, bone in ((1, "upperarm_l"), (-1, "upperarm_r")):
            c = hd[bone]
            for k, (dz, r) in enumerate(((0.035, 0.105), (-0.035, 0.088), (-0.095, 0.072))):
                put(ball((c[0] + s * (0.02 + k * 0.03), c[1] + 0.005, c[2] + dz), r, plate, 3, scale=(1.05, 1.0, 0.72)), bone)
            put(tube((c[0] + s * 0.06, c[1], c[2] + 0.08), (c[0] + s * 0.12, c[1], c[2] + 0.17), 0.028, 0.002, plate, 6), bone)
            kn = hd["calf_l" if s > 0 else "calf_r"]
            put(ball((kn[0], kn[1] - 0.075, kn[2]), 0.055, plate, 2, scale=(1, 0.7, 1.1)), "calf_l" if s > 0 else "calf_r")
        front = min(V[i, 1] for f in faces for i in f if has(i, "spine") and waist < V[i, 2] < neck)
        put(box((0, front - 0.052, waist + 0.14), (0.17, 0.012, 0.34), tabard, bevel=0.005), "spine_02")
        put(box((0, front - 0.035, waist - 0.2), (0.17, 0.015, 0.36), tabard, bevel=0.005), "pelvis")
        put(box((0, front - 0.062, waist + 0.2), (0.07, 0.01, 0.07), plate, (0, math.pi / 4, 0), 0.004), "spine_02")
        skirt(mail, hip - 0.16, 0.2, 0.05)
        belt(waist, leather, plate)
        cape(tabard, 0.22, 0.24)
        straps(leather, plate)

    elif layer == "outfit_ranger":
        jacket = mat("c1", 0.55, grain=0.45); trim = mat("c2", 0.55); leather = mat("fix", 0.42, 0.55, grain=0.5); pants = mat("fix", 0.27, grain=0.3)
        shell(pick(lambda i, p: has(i, *TORSO, *ARMS) and p[2] < neck - 0.02), 0.018, jacket)
        shell(pick(lambda i, p: has(i, "spine") and waist < p[2] < neck - 0.09), 0.03, leather)
        shell(pick(lambda i, p: has(i, *LEGS, *FEET) and p[2] < waist), 0.012, pants)
        shell(pick(lambda i, p: has(i, "calf", *FEET) and p[2] < knee + 0.02), 0.028, leather, relax=4)
        straps(mat("fix", 0.2, 0.5), trim)
        pauldron(-1, leather, trim, 1.0, 3)
        hem(trim, hip - 0.18, 0.25, 0.058)
        shell(pick(lambda i, p: has(i, "lowerarm", *HANDS)), 0.014, leather)
        skirt(jacket, hip - 0.18, 0.25, 0.058, slit=0.035)
        belt(waist + 0.01, leather, trim)
        put(tube((0.17, -0.06, neck - 0.03), (-0.14, -0.155, waist + 0.04), 0.022, 0.022, trim, 6), "spine_02")
        put(tube((-0.08, 0.17, waist), (0.14, 0.17, neck + 0.04), 0.058, 0.065, leather, 10), "spine_03")
        for k in range(5):
            x = 0.12 + k * 0.022
            put(tube((x, 0.16 + (k % 2) * 0.02, neck), (x + 0.04, 0.17, neck + 0.17), 0.007, 0.007, pants, 5), "spine_03")
            put(box((x + 0.043, 0.171, neck + 0.175), (0.022, 0.008, 0.05), trim, (0, 0.25, 0)), "spine_03")
        hood(jacket, 0.014)
        cape(jacket, knee - 0.02, 0.22)

    else:   # włosy
        style = layer[5:]
        hair = mat("c1", 0.66, 0.55, grain=0.55, scale=55)
        brow = eyes[0][2] + 0.052
        def scalp(i, p):
            if not has(i, "head", "neck"): return False
            back = p[1] > face_y + 0.085
            return p[2] > brow or (back and p[2] > eyes[0][2] - 0.05)
        cap = pick(scalp)
        rng = random.Random(7)
        ids = sorted({i for f in cap for i in f})
        nrm = normals(V, TRIS)
        def strands(n, length, droop, r0, keep=lambda p: True):
            for _ in range(n):
                i = rng.choice(ids); p = V[i] + nrm[i] * 0.015
                if not keep(p): continue
                d = Vector((p[0] * 2.0, max(0.2, p[1] - head_c[1] + 0.08) * 3.0, -droop)).normalized()
                e = Vector(p) + d * length * rng.uniform(0.6, 1.3) + Vector(nrm[i]) * 0.008
                put(tube(tuple(p), tuple(e), r0, 0.002, hair, 5), "head")
        if style == "mohawk":
            shell(cap, 0.004, hair)
            for k in range(34):
                a = -0.55 + 2.7 * k / 33
                y = head_c[1] - math.cos(a) * 0.11; z = head_c[2] + math.sin(a) * 0.125
                put(tube((0, y, z - 0.02), (0, y - math.cos(a) * 0.07 + 0.015, z + math.sin(a) * 0.085), 0.02, 0.003, hair, 6), "head")
        elif style == "curly":
            shell(cap, 0.022, hair, noise=0.018)
            for _ in range(240):
                i = rng.choice(ids); p = V[i] + nrm[i] * rng.uniform(0.02, 0.05)
                put(ball(tuple(p), rng.uniform(0.016, 0.028), hair, 1, 0.35, rng=rng), "head")
        else:
            shell(cap, 0.016, hair, noise=0.01)
            if style == "short":
                strands(170, 0.045, 0.6, 0.013)
            if style == "long":
                strands(220, 0.07, 1.6, 0.016, lambda p: p[2] > brow or p[1] > head_c[1])
                for k in range(150):
                    a = rng.uniform(-0.35, math.pi + 0.35); z = head_c[2] + rng.uniform(-0.03, 0.05)
                    x, y = math.cos(a) * 0.092, head_c[1] + abs(math.sin(a)) * 0.092
                    end = (x * rng.uniform(1.2, 1.7), y + rng.uniform(0.01, 0.07), neck - rng.uniform(0.04, 0.14))
                    mid = (x * 1.25, y + 0.03, neck + 0.05)
                    put(tube((x, y, z), mid, 0.018, 0.015, hair, 5), "head"); put(tube(mid, end, 0.015, 0.002, hair, 5), "neck_01")
            if style == "ponytail":
                strands(120, 0.04, 0.5, 0.012)
                base = (0, head_c[1] + 0.12, head_c[2] + 0.01)
                put(ball(base, 0.04, hair, 2), "head")
                for k in range(55):
                    mid = (rng.uniform(-.04, .04), base[1] + rng.uniform(.05, .1), base[2] - rng.uniform(.05, .11))
                    end = (mid[0] * 1.5, mid[1] - rng.uniform(.0, .05), mid[2] - rng.uniform(.1, .2))
                    put(tube(base, mid, 0.016, 0.014, hair, 5), "head"); put(tube(mid, end, 0.014, 0.002, hair, 5), "head")
            if style == "bun":
                strands(110, 0.035, 0.4, 0.011)
                c = (0, head_c[1] + 0.085, head_c[2] + 0.1)
                put(ball(c, 0.062, hair, 3, 0.1, rng=rng), "head")
                for a in np.linspace(0, 2 * math.pi, 20):
                    put(tube((c[0] + math.cos(a) * 0.052, c[1] + math.sin(a) * 0.052, c[2] - 0.035),
                             (c[0] + math.cos(a + 1.4) * 0.03, c[1] + math.sin(a + 1.4) * 0.03, c[2] + 0.05), 0.011, 0.004, hair, 5), "head")
    return parts, rigid

class Skirt:
    """Połowa dołu płaszcza: góra trzyma się bioder, dół idzie za udem."""
    def __init__(s, obj, thigh, waist, length):
        s.obj, s.thigh = obj, thigh
        s.base = np.array([v.co[:] for v in obj.data.vertices])
        s.w = np.clip((waist - s.base[:, 2]) / max(0.2, waist - length), 0, 1)[:, None] * 0.92

    def update(s, G, M):
        Rp, tp = G["pelvis"]; Rt, tt = G[s.thigh]
        P = (s.base @ Rp.T + tp) * (1 - s.w) + (s.base @ Rt.T + tt) * s.w
        P = P @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()

TRIS = None

def render(layer, out):
    global TRIS
    reset(8)
    MATS.clear()
    s = bpy.context.scene
    lights(3.0, 0.55)
    # zimne światło z tyłu rysuje krawędzie sylwetki
    for x, y, power, color in ((-3.0, 2.5, 4.5, (0.6, 0.7, 1.0)), (3.0, 2.0, 2.5, (1.0, 0.65, 0.35))):
        sun = bpy.data.lights.new("rim", "SUN"); sun.energy = power; sun.color = color
        o = bpy.data.objects.new("rim", sun); s.collection.objects.link(o)
        o.rotation_euler = Vector((-x, -y, -1.2)).to_track_quat("-Z", "Y").to_euler()
    body = Body()
    tris = []
    for g in ("body",):
        for f in body.groups[g]:
            tris += [(f[0], f[1], f[2]), (f[0], f[2], f[3])]
    TRIS = np.array(tris)
    groups = []   # (części, sztywne, zasłania)
    occl = [] if layer == "body" else (["body"] + (["outfit_traveler"] if layer.startswith("hair") else []))
    for name in occl + [layer]:
        parts, rigid = build(body, name)
        hold = name != layer
        for p in parts + rigid: p.obj.is_holdout = hold
        groups.append((parts, rigid))
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"
    co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co
    pitch = math.radians(30)
    co.rotation_euler = (math.radians(90) - pitch, 0, 0)
    ppu = 100.0 / (HEIGHT * math.cos(pitch))     # piksele świata na jednostkę
    tmp = tempfile.mkdtemp()

    def setup(w, h, density, deg):
        pitch = math.radians(deg)
        co.rotation_euler = (math.radians(90) - pitch, 0, 0)
        s.render.resolution_x, s.render.resolution_y = w * 2, h * 2
        hu = h / density / ppu
        cam.sensor_fit = "VERTICAL"; cam.ortho_scale = hu
        up = Vector((0, math.sin(pitch), math.cos(pitch))); back = Vector((0, -math.cos(pitch), math.sin(pitch)))
        co.location = up * (hu / 2 - 14.0 / ppu) + back * 8

    def shot(mask, w, h):
        mask_mode(mask)
        s.cycles.samples = 3 if mask else (16 if w < 400 else 32)
        s.render.filepath = os.path.join(tmp, "f.png")
        bpy.ops.render.render(write_still=True)
        return Image.open(s.render.filepath).convert("RGBA").resize((w, h), Image.BOX)

    def frame(direction, walk, idle, w, h, outline):
        V, G = body.pose(walk, idle)
        N = normals(V, TRIS)
        M = rot("z", -direction * 360 / DIRECTIONS)
        for parts, rigid in groups:
            for p in parts: p.update(V, N, M)
            for p in rigid: p.update(G, M)
        beauty = np.asarray(shot(False, w, h), np.float32) / 255
        masks = np.asarray(shot(True, w, h), np.float32) / 255
        a = beauty[..., 3]
        lum = beauty[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
        r = np.clip(lum * 1.12 + 0.06, 0, 1)
        img = np.zeros((h, w, 4), np.uint8)
        img[..., 0] = r * 255; img[..., 1] = masks[..., 1] * 255; img[..., 2] = masks[..., 2] * 255
        # ciemny obrys, żeby postać odcinała się od tła
        solid = Image.fromarray(((a > 0.4) * 255).astype(np.uint8))
        ring = np.asarray(solid.filter(ImageFilter.MaxFilter(outline))) > 0
        edge = ring & (a < 0.5)
        img[..., 3] = a * 255
        img[edge] = (14, 0, 0, 225)
        return Image.fromarray(img, "RGBA")

    for d in ("world", "portrait"): os.makedirs(os.path.join(out, d), exist_ok=True)
    only = os.environ.get("ONLY")
    if only != "portrait":
        setup(192, 240, 2.0, 30)
        sheet = Image.new("RGBA", (192 * (IDLE + WALK), 240 * DIRECTIONS))
        for d in range(1 if only == "test" else DIRECTIONS):
            for f in range(IDLE + WALK):
                walk = None if f < IDLE else (f - IDLE) / WALK
                sheet.paste(frame(d, walk, f / IDLE, 192, 240, 3), (f * 192, d * 240))
        sheet.save(os.path.join(out, "world", layer + ".png"))
    if only == "world": return
    setup(480, 600, 4.3, 12)
    sheet = Image.new("RGBA", (480 * 4, 600 * 2))
    for d in range(1 if only == "test" else DIRECTIONS):
        sheet.paste(frame(d, None, 0, 480, 600, 3 if layer.startswith("hair") else 5), ((d % 4) * 480, (d // 4) * 600))
    sheet.save(os.path.join(out, "portrait", layer + ".png"))

if __name__ == "__main__":
    out = sys.argv[1]
    for name in sys.argv[2:] or LAYERS:
        render(name, out); print("gotowe", name, flush=True)
