"""Bohater: zbroja na ciele MakeHuman (CC0), szkielet, animacje i wypalone tekstury.

Użycie: python hero.py KATALOG_MODELI [bok_tekstury]
Zapisuje hero.glb (animacje idle, walk, run, attack, attack2, dash), hero_a.png (kolor, alfa to metal),
hero_n.png (R, G normalna, B szorstkość, A zacienienie) i statue.npz (posąg na rynek, dla town.py).
Postać patrzy w -y, prawa ręka to x ujemne.
"""
import math, os, random, sys
import numpy as np
import bpy, bmesh
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../../tools/blender"))
_argv, sys.argv = sys.argv, ["x"]
import characters as mh
sys.argv = _argv
from mathutils import Matrix, Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
SIZE = int(sys.argv[2]) if len(sys.argv) > 2 else 2048
FPS = 30
rng = random.Random(4)
X, Y, Z = np.eye(3)

def unit(v): v = np.asarray(v, float); return v / (np.linalg.norm(v) + 1e-12)
def rot(axis, deg):
    a = math.radians(deg); K = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]])
    return np.eye(3) + math.sin(a) * K + (1 - math.cos(a)) * K @ K
def rx(d): return rot(X, d)
def ry(d): return rot(Y, d)
def rz(d): return rot(Z, d)
def frame(d, side):
    d = unit(d); s = unit(np.asarray(side, float) - d * (d @ side)); return np.stack([d, s, np.cross(d, s)], 1)
def aim(a, b):
    a, b = unit(a), unit(b); v = np.cross(a, b); n = np.linalg.norm(v)
    return np.eye(3) if n < 1e-9 else rot(v / n, math.degrees(math.atan2(n, a @ b)))

# ---------- szkielet ----------
V, GR, NAMES, HD, PAR, W, DOM = mh.load()
FACES = GR["body"]
NAMES = [n for n in NAMES if n != "Root"]; W = W[:, 1:] if W.shape[1] == len(NAMES) + 1 else W
PAR = {n: (None if PAR[n] in ("Root", None) else PAR[n]) for n in NAMES}
CLOTH = []
def chain(name, parent, pts):
    for i, p in enumerate(pts[:-1]):
        n = "%s_%d" % (name, i); NAMES.append(n); HD[n] = np.array(p, float); PAR[n] = parent if i == 0 else "%s_%d" % (name, i - 1); CLOTH.append(n)
    HD[name + "_end"] = np.array(pts[-1], float)
CAPE_N, TAB_N = 6, 3
for k, x in enumerate((-.2, -.07, .07, .2)):
    chain("cape%d" % k, "spine_03", [(x * (1 + .55 * t), .125 + .05 * t, 1.40 - 1.27 * t) for t in np.linspace(0, 1, CAPE_N + 1)])
for s, y0, y1 in (("tabf", -.165, -.2), ("tabb", .15, .185)):
    chain(s, "pelvis", [(0, y0 + (y1 - y0) * t, .95 - .55 * t) for t in np.linspace(0, 1, TAB_N + 1)])
IDX = {n: i for i, n in enumerate(NAMES)}
W = np.concatenate([W, np.zeros((len(W), len(NAMES) - W.shape[1]))], 1)
ORDER = []
def _add(n):
    if n and n not in ORDER: _add(PAR[n]); ORDER.append(n)
for n in NAMES: _add(n)

# ---------- zbieranie części ----------
P_V, P_F, P_M, P_W, COUNT = [], [], [], [], [0]
MAT = ["steel", "dark", "gold", "leather", "cloth", "lining", "mail", "ember", "blade", "void"]
def bone_w(bone, n):
    w = np.zeros((n, len(NAMES)))
    if isinstance(bone, dict):
        for b, k in bone.items(): w[:, IDX[b]] = k
    else: w[:, IDX[bone]] = 1
    return w
def put(v, f, mat, w):
    v = np.asarray(v, float)
    if not isinstance(w, np.ndarray): w = bone_w(w, len(v))
    P_V.append(v); P_F.extend([tuple(i + COUNT[0] for i in q) for q in f]); P_M.extend([MAT.index(mat)] * len(f)); P_W.append(w); COUNT[0] += len(v)

def tube(pts, r, mat, w, n=6, closed=False):
    pts = np.asarray(pts, float); m = len(pts); r = np.broadcast_to(r, (m,))
    T = (np.roll(pts, -1, 0) - np.roll(pts, 1, 0)) if closed else np.gradient(pts, axis=0)
    a = unit(np.cross(T[0], Z if abs(unit(T[0])[2]) < .9 else X)); vs, ws = [], []
    for i in range(m):
        t = unit(T[i]); a = unit(a - t * (a @ t)); b = np.cross(t, a)
        for k in range(n): q = 2 * math.pi * k / n; vs.append(pts[i] + (a * math.cos(q) + b * math.sin(q)) * r[i])
        if isinstance(w, np.ndarray): ws += [w[i]] * n
    fs = [(i * n + k, i * n + (k + 1) % n, ((i + 1) % m) * n + (k + 1) % n, ((i + 1) % m) * n + k) for i in range(m if closed else m - 1) for k in range(n)]
    if not closed: fs += [tuple(range(n))[::-1], tuple(range((m - 1) * n, m * n))]
    q = np.array(vs); f = fs[0]
    if np.cross(q[f[1]] - q[f[0]], q[f[2]] - q[f[1]]) @ (q[list(f)].mean(0) - (pts[0] + pts[1]) / 2) < 0: fs = [f[::-1] for f in fs]
    put(vs, fs, mat, np.array(ws) if ws else w)

def surf(fn, nu, nv, mat, w, close=False, matfn=None, out=None):
    """Siatka fn(u, v); w: nazwa kości, słownik albo funkcja (u, v) -> słownik.
    out: kierunek zewnętrzny (wektor); bez niego na zewnątrz od środka bryły."""
    vs, ws, fs = [], [], []; cu = nu if close else nu + 1
    for i in range(cu):
        for j in range(nv + 1):
            vs.append(fn(i / nu, j / nv))
            if callable(w): ws.append(bone_w(w(i / nu, j / nv), 1)[0])
    for i in range(nu):
        for j in range(nv): a, b = i * (nv + 1), ((i + 1) % cu) * (nv + 1); fs.append((a + j, b + j, b + j + 1, a + j + 1))
    ww = np.array(ws) if ws else w; q = np.array(vs, float); f4 = np.array(fs); n = np.cross(q[f4[:, 2]] - q[f4[:, 0]], q[f4[:, 3]] - q[f4[:, 1]])
    if (n * (out if out is not None else q[f4].mean(1) - q.mean(0))).sum() < 0: fs = [f[::-1] for f in fs]
    if matfn is None: put(vs, fs, mat, ww); return
    ms = [matfn((i + .5) / nu, (j + .5) / nv) for i in range(nu) for j in range(nv)]
    put(vs, fs, mat, ww); P_M[-len(fs):] = [MAT.index(m) for m in ms]

def ball(c, r, mat, w, n=12, scale=(1, 1, 1), R=np.eye(3)):
    def fn(u, v):
        a, b = 2 * math.pi * u, math.pi * (v - .5); return np.asarray(c) + R @ (np.array([math.cos(a) * math.cos(b), math.sin(a) * math.cos(b), math.sin(b)]) * r * scale)
    surf(fn, n, n * 2 // 3, mat, w, True)

def box(c, size, mat, w, R=np.eye(3), bevel=.006):
    bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts: v.co = Vector([a * b for a, b in zip(v.co, size)])
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=2, affect="EDGES", profile=.6); bm.verts.index_update()
    put([R @ np.array(v.co) + c for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces], mat, w); bm.free()

NRM = mh.normals(V, np.array([(f[0], f[k], f[k + 1]) for f in FACES for k in range(1, len(f) - 1)]))

def shell(pred, off, mat, relax=0, trim=None, tr=.008, shape=None, edge=14, matfn=None):
    """Płyta z fragmentu ciała: wygładzona, odsunięta od skóry, z listwą na brzegu."""
    ok = np.array([pred(i) for i in range(len(V))]); fs = [f for f in FACES if all(ok[i] for i in f)]
    ids = sorted({i for f in fs for i in f}); back = {v: k for k, v in enumerate(ids)}; ids = np.array(ids); F = [[back[i] for i in f] for f in fs]
    cnt = {}
    for f in F:
        for a, b in zip(f, f[1:] + f[:1]): cnt[(a, b)] = 1
    bd = [(a, b) for a, b in cnt if (b, a) not in cnt]; nxt = dict(bd)
    P, w = V[ids].copy(), W[ids].copy(); n = len(ids)
    ea = np.array([e for e in cnt] + [(b, a) for a, b in bd]); isb = np.zeros(n, bool); isb[[a for a, _ in bd]] = True
    def lap(Q, k, border):
        for _ in range(k):
            S = np.zeros_like(Q); np.add.at(S, ea[:, 0], Q[ea[:, 1]]); d = np.bincount(ea[:, 0], minlength=n)[:, None]; A = S / d
            if border:
                e = np.array(bd); S = np.zeros_like(Q); np.add.at(S, e[:, 0], Q[e[:, 1]]); np.add.at(S, e[:, 1], Q[e[:, 0]]); B = S / np.maximum(1, 2 * isb)[:, None]
                A[isb] = B[isb]
            Q = Q * .4 + A * .6
        return Q
    P = lap(P, 6, True) if not relax else lap(P, relax, True); N = NRM[ids]; N = lap(N, 4, False); N /= np.linalg.norm(N, axis=1, keepdims=True)
    # wygładzanie ściąga płytę do środka, więc dobieramy odsunięcie do skóry
    lost = np.clip(((V[ids] - P) * N).sum(1), 0, None); lost = lap(np.repeat(lost[:, None], 3, 1), 6, False)[:, :1]
    P = P + N * (off + lost)
    if shape: P = shape(P, N)
    put(P, F, mat, w)
    if matfn: P_M[-len(F):] = [MAT.index(matfn(P[f].mean(0))) for f in F]
    if trim:
        seen = set()
        for s in list(nxt):
            if s in seen: continue
            loop = [s]; seen.add(s); c = nxt[s]
            while c not in seen and c in nxt: loop.append(c); seen.add(c); c = nxt[c]
            if len(loop) < 8: continue
            L = P[loop]
            for _ in range(edge): L = L * .5 + (np.roll(L, 1, 0) + np.roll(L, -1, 0)) * .25
            tube(L + N[loop] * tr * .3, tr, trim, w[loop], 6, True)
    return P

def has(i, *k): return any(DOM[i].startswith(q) for q in k)
TORSO = ("spine", "pelvis", "clavicle", "breast"); HANDS = ("hand", "thumb", "index", "middle", "ring", "pinky")
BODY = np.zeros(len(V), bool); BODY[[i for f in FACES for i in f]] = True
waist, neck, knee, hip = HD["spine_01"][2] + .02, HD["neck_01"][2], HD["calf_l"][2], HD["thigh_l"][2]

def build():
    # podkład: kolczuga i skóra
    shell(lambda i: has(i, *TORSO, "upperarm", "lowerarm", "thigh", "calf") and V[i, 2] < neck + .02, .006, "mail", 1, matfn=lambda p: "leather" if p[2] < hip - .03 and abs(p[0]) < .3 else "mail")
    shell(lambda i: has(i, "lowerarm", *HANDS), .006, "leather", 0)
    # napierśnik z granią
    def ridge(P, N):
        f = np.clip(-N[:, 1], 0, 1); P = P.copy(); P[:, 1] -= .03 * f * np.exp(-(P[:, 0] / .05) ** 2) + .012 * f; P[:, 0] *= 1.04
        z = np.clip((P[:, 2] - waist) / .12, 0, 1); P[:, :2] *= (.95 + .05 * z)[:, None]; return P
    shell(lambda i: has(i, "spine", "breast", "clavicle") and waist + .035 < V[i, 2] < neck - .045 and abs(V[i, 0]) < .175, .032, "steel", 14, "gold", .0085, ridge)
    # druga warstwa: ciemna płyta na mostku
    shell(lambda i: has(i, "spine", "breast") and 1.13 < V[i, 2] < 1.345 - abs(V[i, 0]) * .25 and abs(V[i, 0]) < .03 + (V[i, 2] - 1.13) * .6 and NRM[i, 1] < -.2, .047, "dark", 14, "gold", .0065, ridge)
    ball((0, -.232, 1.275), .021, "ember", "spine_03", 10, (1, .6, 1.35)); tube([(.03 * math.sin(a), -.227, 1.275 + .04 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 14)[:-1]], .006, "gold", "spine_03", 6, True)
    # kołnierz i kaptur
    for k, (r, z, m) in enumerate(((.118, .0, "steel"), (.106, .03, "dark"))):
        surf(lambda u, v, r=r, z=z: (math.cos(6.2832 * u) * (r + .035 * (1 - v)), -.012 + math.sin(6.2832 * u) * (r + .03 * (1 - v)), neck - .065 + z + .055 * v + .02 * math.sin(6.2832 * u)), 28, 3, m, {"spine_03": .5, "neck_01": .5}, True)
        tube([(math.cos(a) * r, -.012 + math.sin(a) * r, neck - .01 + z + .02 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 29)[:-1]], .0065, "gold", {"spine_03": .5, "neck_01": .5}, 6, True)
    n0 = len(P_V); helm(); hood()
    for q in range(n0, len(P_V)): P_V[q] = (P_V[q] - HD["neck_01"]) * (.91, .93, .94) + HD["neck_01"] + (0, 0, .012)
    mantle()
    # fartuch z nachodzących pasów
    ids = [i for f in FACES for i in f if has(i, "pelvis", "spine_01") and abs(V[i, 2] - .98) < .05]
    ax = abs(V[ids, 0]).max(); y0, y1 = V[ids, 1].min(), V[ids, 1].max(); cy, ay = (y0 + y1) / 2, (y1 - y0) / 2
    for k in range(3):
        z = waist + .045 - k * .058; g = .036 + k * .017
        def lame(u, v, z=z, g=g):
            a = 6.2832 * u; q = g + .016 * v + .006 * math.sin(math.pi * v); return (math.cos(a) * (ax + q), cy + math.sin(a) * (ay + q), z - .07 * v - .012 * max(0, -math.sin(a)) ** 4 * v)
        surf(lame, 36, 3, "steel" if k != 1 else "dark", {"pelvis": .75, "spine_01": .25} if k == 0 else "pelvis", True)
        tube([lame(u, 1.0) for u in np.linspace(0, 1, 37)[:-1]], .0055, "gold", "pelvis", 5, True)
    z = waist - .005     # pas
    surf(lambda u, v: (math.cos(6.2832 * u) * (ax + .058), cy + math.sin(6.2832 * u) * (ay + .058), z - .03 + .06 * v), 36, 1, "leather", "pelvis", True)
    for q in (0, .012): surf(lambda u, v, q=q: (math.cos(6.2832 * u) * (ax + .05 + .008 * v), cy + math.sin(6.2832 * u) * (ay + .05 + .008 * v), z - .03 + q * 5), 36, 1, "leather", "pelvis", True)
    fy = cy - ay - .064; box((0, fy, z), (.085, .022, .078), "gold", "pelvis"); box((0, fy - .01, z), (.05, .015, .045), "dark", "pelvis"); ball((0, fy - .018, z), .012, "ember", "pelvis", 8)
    for a, s in ((-2.2, (.075, .055, .1)), (.3, (.09, .05, .085)), (2.5, (.1, .05, .09)), (3.35, (.07, .05, .11))):
        R = rz(math.degrees(a) + 90); box((math.cos(a) * (ax + .085), cy + math.sin(a) * (ay + .085), z - .06), s, "leather", "pelvis", R, .014); box((math.cos(a) * (ax + .112), cy + math.sin(a) * (ay + .112), z - .045), (.018, .012, .024), "gold", "pelvis", R, .003)
    for t in (("tabf", -1), ("tabb", 1)): tabard(*t)
    for s, c in ((1, "l"), (-1, "r")): arm(s, c); leg(s, c)
    cape(); sword(); belt_lantern(ax, ay, cy, z)

HC = np.array([0, HD["head"][1] - .012, HD["head"][2] + .062])
def helm():
    def fn(u, v, off=0.0):
        a = 2 * math.pi * u - math.pi / 2; f = max(0, -math.sin(a)); z = -.135 + .285 * v        # u=0: przód
        k = math.sqrt(max(0, 1 - max(0, (z - .02) / .131) ** 2.3)) if z > .02 else 1 - .1 * ((.02 - z) / .155) ** 1.5 - (.16 * (1 - f) if z < -.09 else 0) * (-.09 - z) / .045
        r = np.array([math.cos(a) * (.091 + off), math.sin(a) * (.113 + off)]) * k
        r[1] -= .026 * f ** 10 * k * (1 if z < .06 else .7) + (.012 * f ** 3 if z < -.02 else 0)
        if z < -.1: z -= .03 * f ** 6
        return HC + (r[0], r[1], z + off)
    slit = lambda u, v: abs(v - .515) < .024 and min(u, 1 - u) < .135
    nu, nv = 72, 44
    def shaped(u, v): return fn(u, v, -.014 if slit(u, v) else 0)
    def paint(u, v):
        d = min(u, 1 - u)
        if abs(v - .515) < .034 and d < .142: return "void"
        if .16 < v < .4 and .035 < d < .1 and int(v * nv) % 3 == 0 and int(u * nu) % 2 == 0: return "void"
        return "steel" if v > .56 or d > .2 else "dark"
    surf(shaped, nu, nv, "steel", "head", True, paint)
    band = lambda pts, r=.0068, cl=False: tube([fn(u % 1, v, .003) for u, v in pts], r, "gold", "head", 6, cl)
    band([(u, .575) for u in np.linspace(0, 1, 49)[:-1]], .0078, True); band([(u, .455 - .02 * math.cos(u * 6.2832 * 3)) for u in np.linspace(-.15, .15, 17)], .0055)
    band([(0, v) for v in np.linspace(.02, .47, 12)], .0065); band([(0, v) for v in np.linspace(.575, .985, 14)], .0085); band([(.5, v) for v in np.linspace(.575, .985, 14)], .0085)
    band([(u, .01) for u in np.linspace(0, 1, 49)[:-1]], .006, True)
    for s in (-1, 1): ball(HC + (s * .031, -.118, .0115), .0085, "ember", "head", 8, (1.5, .5, .62))

def hood():
    """Kaptur: gruba tkanina wokół hełmu, otwarta z przodu, spływa na ramiona."""
    def fn(u, v, off=0.0):
        a = math.radians(-90 + 54 + (360 - 108) * u); lat = -1.12 + (math.pi / 2 + 1.12) * v; e = min(u, 1 - u); back = max(0, math.sin(a))
        fold = .0045 * math.sin(u * 34 + v * 5) * (1 - v) + .003 * math.sin(u * 61 + v * 9) * (1 - v * v); r = .128 + off + fold
        cl = math.cos(lat); x = cl * math.cos(a) * r * .99; y = cl * math.sin(a) * r * 1.2; z = math.sin(lat) * r * 1.2
        low = max(0, .34 - v) / .34; k = 1 + .75 * low ** 1.6; x *= k; y *= k; z -= .035 * low                 # rozchodzi się na karku
        top = max(0, v - .55) / .45; y += .055 * top ** 1.5 + .02 * back * math.sin(math.pi * v); z += .004 * top - .012 * top * back
        y -= (.036 * math.exp(-(e / .07) ** 2) + .018 * math.exp(-(e / .2) ** 2)) * (1 - low)
        return HC + (x, y + .008, z)
    surf(fn, 48, 26, "cloth", lambda u, v: {"head": min(1, .25 + v * 2.6), "neck_01": 1 - min(1, .25 + v * 2.6)}); surf(lambda u, v: fn(u, v, -.007), 48, 26, "lining", lambda u, v: {"head": min(1, .25 + v * 2.6), "neck_01": 1 - min(1, .25 + v * 2.6)}); P_F[-48 * 26:] = [f[::-1] for f in P_F[-48 * 26:]]
    for u in (0, 1): tube([fn(u, v, -.003) for v in np.linspace(0, 1, 26)], .007, "gold", "head", 6)

def mantle():
    """Opończa na ramionach, pod naramiennikami."""
    def fn(u, v, off=0.0):
        a = 2 * math.pi * u; c, s = math.cos(a), math.sin(a); k = v ** .8
        x = c * (.105 + .125 * k); y = -.005 + s * (.105 + .075 * k) + (.02 * k if s > 0 else -.022 * k); z = neck + .035 - .115 * k - .055 * k * abs(c) ** 1.5 - .045 * k * abs(s) ** 3
        w = 1 + .05 * k * math.sin(a * 11 + 1); return ((x * w, y * w, z + off + .006 * math.sin(a * 7) * k))
    wt = lambda u, v: {"spine_03": 1 - .3 * (1 - v), "neck_01": .3 * (1 - v)}
    surf(fn, 56, 9, "cloth", wt, True, out=Z); surf(lambda u, v: fn(u, v, -.008), 56, 9, "lining", wt, True, out=-Z)
    tube([fn(u, 1.0) for u in np.linspace(0, 1, 57)[:-1]], .0065, "gold", "spine_03", 5, True)

def tabard(name, s):
    ch = ["%s_%d" % (name, i) for i in range(TAB_N)]; top, end = HD[ch[0]], HD[name + "_end"]
    def fn(u, v, off=0.0):
        t = v; w = .082 + .026 * t; x = (u * 2 - 1) * w; tip = .055 * (1 - abs(u * 2 - 1)) * max(0, (v - .85) / .15)
        return (x, top[1] + (end[1] - top[1]) * t - s * (.035 * (u * 2 - 1) ** 2 - off) + .006 * math.sin(u * 14) * t, top[2] + .02 + (end[2] - top[2] - .02) * t - tip)
    def wt(u, v): q = v * TAB_N - .5; i = int(np.clip(math.floor(q), 0, TAB_N - 1)); f = float(np.clip(q - i, 0, 1)); d = {ch[i]: 1 - f}; d[ch[min(i + 1, TAB_N - 1)]] = d.get(ch[min(i + 1, TAB_N - 1)], 0) + f; return d
    surf(lambda u, v: fn(u, v), 10, 18, "cloth", wt, out=Y * s); surf(lambda u, v: fn(u, v, -.007), 10, 18, "lining", wt, out=-Y * s)
    pts = [(0, v) for v in np.linspace(0, 1, 16)] + [(u, 1) for u in np.linspace(.1, .9, 9)] + [(1, v) for v in np.linspace(1, 0, 16)]
    tube([fn(u, v) for u, v in pts], .0065, "gold", np.array([bone_w(wt(u, v), 1)[0] for u, v in pts]), 6)
    d = [(.5, .5), (.68, .6), (.5, .72), (.32, .6)]; tube([np.array(fn(u, v)) + (0, s * .003, 0) for u, v in d], .006, "gold", np.array([bone_w(wt(u, v), 1)[0] for u, v in d]), 5, True)

def lames(c, axes, bone, s, n, r, trim=.0065):
    """Naramiennik z nachodzących na siebie płyt."""
    for k in range(n):
        q = r * (1.12 - .1 * k); base = np.array(c) + (s * (.008 + .034 * k), .004, .052 - .052 * k)
        def fn(u, v, q=q, base=base, k=k):
            a = math.pi * 2 * u; b = math.pi / 2 * (1 - v * (.86 if k == 0 else .95)); fl = 1 + .1 * max(0, v - .75) / .25
            p = np.array([math.cos(a) * math.cos(b) * axes[0] * fl, math.sin(a) * math.cos(b) * axes[1] * fl, math.sin(b) * axes[2]]) * q
            return base + ry(s * (26 + 13 * k)) @ p
        surf(fn, 28, 9, "steel" if k % 2 == 0 else "dark", bone, True); tube([fn(u, 1) for u in np.linspace(0, 1, 29)[:-1]], trim, "gold", bone, 6, True)
    return np.array(c)

def ring(a, b, t, r0, r1, h, mat, w, squash=1.0, trims=(1,)):
    a, b = np.array(a), np.array(b); d = unit(b - a); u = unit(np.cross(d, Y)); v = np.cross(d, u); c = a + (b - a) * t
    fn = lambda p, q: c + d * h * (q - .5) + (u * math.cos(6.2832 * p) + v * math.sin(6.2832 * p) * squash) * (r0 + (r1 - r0) * q)
    surf(fn, 24, 3, mat, w, True)
    for q in trims: tube([fn(p, q) for p in np.linspace(0, 1, 25)[:-1]], .006, "gold", w, 6, True)

def arm(s, c):
    U, L, H = "upperarm_" + c, "lowerarm_" + c, "hand_" + c; a, b, h = HD[U], HD[L], HD[H]; big = 1.18 if s > 0 else 1.0
    lames(a + (s * .02, 0, .012), (1.12, 1.12, .8), {U: .65, "clavicle_" + c: .35}, s, 4, .098 * big)
    if s > 0:       # wysoki kołnierz lewego naramiennika
        fn = lambda u, v: a + np.array([s * (.0 + .025 * v), 0, .075]) + rz(0) @ np.array([-s * .035 + s * .02 * math.cos(math.pi * (u - .5) * 1.1), math.sin(math.pi * (u - .5) * 1.1) * .115, .02 + .085 * v * math.cos(math.pi * (u - .5)) ** .6])
        surf(fn, 14, 4, "steel", {U: .4, "clavicle_" + c: .6}); surf(lambda u, v: np.array(fn(1 - u, v)) - (s * .006, 0, 0), 14, 4, "dark", {U: .4, "clavicle_" + c: .6}); tube([fn(u, 1) for u in np.linspace(0, 1, 15)], .0065, "gold", {U: .4, "clavicle_" + c: .6}, 6)
    for k in range(3): p = a + (s * (.05 + .03 * k), 0, .115 * big - .035 * k); tube([p, p + (s * .035, 0, .055 - .01 * k)], [.013, .001], "gold", {U: .65, "clavicle_" + c: .35}, 6)
    ring(a, b, .74, .064, .06, .075, "dark", U)
    ball(b + unit(b - (a + h) / 2) * .014, .056, "steel", {U: .5, L: .5}, 14); ring(b, h, .06, .058, .066, .03, "gold", L, trims=())
    ln = np.linalg.norm(h - b)
    d = unit(h - b); al = lambda i: (V[i] - b) @ d / ln
    shell(lambda i: has(i, "lowerarm", "hand") and .2 < al(i) < .98 and V[i, 0] * s > 0, .02, "steel", 5, "gold", .0065)
    ring(b, h, .3, .068, .05, .1, "steel", L, trims=(0,)); ring(b, h, .6, .056, .054, .02, "leather", L, trims=()); ring(b, h, .97, .05, .058, .04, "dark", L)
    m1 = HD["middle_01_" + c]; pn = unit(np.cross(HD["index_01_" + c] - HD["pinky_01_" + c], m1 - h)) * s
    back = pn if pn @ X * s > 0 else -pn; mid = (h * .45 + m1 * .55) + back * .024; g = unit(HD["index_01_" + c] - HD["pinky_01_" + c]); f = unit(m1 - h)
    box(mid, (.075, .1, .018), "steel", H, np.stack([g, np.cross(back, g), back], 1), .008)
    for q in ("index", "middle", "ring", "pinky"):
        for k in (1, 2):
            p0, p1 = HD["%s_0%d_%s" % (q, k, c)], HD["%s_0%d_%s" % (q, k + 1, c)]; box((p0 + p1) / 2 + back * .01, (.021, np.linalg.norm(p1 - p0) * .95, .012), "dark", "%s_0%d_%s" % (q, k, c), np.stack([g, unit(p1 - p0), np.cross(g, unit(p1 - p0))], 1), .004)

def leg(s, c):
    T, K, A = "thigh_" + c, "calf_" + c, "foot_" + c; t, k, f = HD[T], HD[K], HD[A]
    on = lambda i: V[i, 0] * s > 0
    shell(lambda i: has(i, "thigh") and on(i) and knee + .07 < V[i, 2] < hip - .09 and (NRM[i, 1] < .35), .022, "steel", 8, "gold", .0065)
    # płyta biodrowa
    fn = lambda u, v: np.array([s * (.125 + .085 * math.sin(math.pi * u * .9 + .15) + .012 * v), -.125 + .235 * u, .915 - .2 * v + .02 * math.sin(math.pi * u) * v + .03 * (u - .5) * v])
    w = {T: .7, "pelvis": .3}; surf((lambda u, v: fn(u, v)) if s > 0 else (lambda u, v: fn(1 - u, v)), 12, 6, "dark", w); surf((lambda u, v: fn(1 - u, v) - (s * .007, 0, 0)) if s > 0 else (lambda u, v: fn(u, v) - (s * .007, 0, 0)), 12, 6, "leather", w)
    tube([fn(u, v) for u, v in [(0, q) for q in np.linspace(0, 1, 6)] + [(q, 1) for q in np.linspace(.1, .9, 8)] + [(1, q) for q in np.linspace(1, 0, 6)]], .0065, "gold", w, 6)
    kp = k + (0, -.05, .005); ball(kp, .066, "steel", {T: .4, K: .6}, 16, (.95, .72, 1.15)); tube([kp + (.062 * math.sin(a), -.026, .072 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 18)[:-1]], .006, "gold", {T: .4, K: .6}, 6, True)
    tube([kp + (0, -.045, .02), kp + (0, -.085, .05)], [.014, .001], "gold", {T: .4, K: .6}, 6); ball(kp + (s * .055, .035, 0), .042, "dark", {T: .4, K: .6}, 12, (.45, 1.1, 1.2))
    shell(lambda i: has(i, "calf") and on(i) and .105 < V[i, 2] < knee - .035, .024, "steel", 8, "gold", .0065, lambda P, N: P - np.outer(.016 * np.exp(-((P[:, 0] - (k[0] + f[0]) / 2) / .018) ** 2) * np.clip(-N[:, 1], 0, 1), Y))
    for z in (.36, .2): r = [i for i in range(len(V)) if BODY[i] and has(i, "calf") and on(i) and abs(V[i, 2] - z) < .02]; cc = V[r].mean(0); e = np.ptp(V[r], 0) / 2; tube([cc + (math.cos(a) * (e[0] + .03), math.sin(a) * (e[1] + .03), 0) for a in np.linspace(0, 2 * math.pi, 20)[:-1]], .01, "leather", K, 5, True)
    # but z płyt: przekroje od pięty do szpica
    prof = [(.062, .03, .095), (.05, .044, .125), (.01, .049, .135), (-.045, .047, .112), (-.09, .054, .082), (-.135, .057, .062), (-.175, .046, .048), (-.215, .024, .034), (-.238, .004, .02)]
    ys, ws_, hs = (np.array(q) for q in zip(*prof)); ox = lambda y: f[0] + s * (.012 + .10 * max(0, -y) * .35)
    def boot(y, a, g=0.0): w0, h0 = np.interp(-y, -ys, ws_), np.interp(-y, -ys, hs); c_ = math.cos(a); return np.array([ox(y) - np.sign(c_) * abs(c_) ** .75 * (w0 + g), y, .004 + max(0, math.sin(a)) ** .8 * (h0 + g)])
    fw = lambda y: {A: float(np.clip((y + .15) / .05, 0, 1)), "ball_" + c: float(1 - np.clip((y + .15) / .05, 0, 1))}
    surf(lambda u, v: boot(.062 - .3 * v, math.pi * u), 14, 26, "leather", lambda u, v: fw(.062 - .3 * v)); surf(lambda u, v: boot(.062 - .3 * v, math.pi * u) * (1, 1, 0) + (0, 0, .002), 6, 20, "leather", lambda u, v: fw(.062 - .3 * v), out=-Z)
    for q in range(6):
        y = .012 - q * .04; L_ = .05
        surf(lambda u, v, y=y: boot(y - L_ * v, .16 + (math.pi - .32) * u, .009 - .005 * v + .0015), 14, 3, "steel" if q % 2 == 0 else "dark", lambda u, v, y=y: fw(y - L_ * v), out=Z)
        if q < 5: tube([boot(y - L_, .16 + (math.pi - .32) * u, .0065) for u in np.linspace(0, 1, 15)], .0038, "gold", bone_w(fw(y - L_), 15), 5)

def cape():
    ks = [np.array([HD["cape%d_%d" % (k, i)] for i in range(CAPE_N)] + [HD["cape%d_end" % k]]) for k in range(4)]
    def fn(u, v, off=0.0):
        t = v; w = .225 + .115 * t; q = u * 2 - 1; y = .115 + .06 * t - .07 * q * q * (1 - .5 * t)
        fold = (.03 * math.sin(q * 11 + .5) + .013 * math.sin(q * 23 + t * 2)) * (.35 + t); return np.array([q * w, y + fold + off, 1.405 - 1.28 * t + .025 * q * q * (1 - t) - (.03 * math.sin(q * 9) + .02 * math.sin(q * 31)) * max(0, t - .9) * 5])
    def wt(u, v):
        d = {}; a = np.clip(u * 3, 0, 3); i = int(min(2, a)); fa = a - i; b = np.clip(v * CAPE_N - .5, 0, CAPE_N - 1); j = int(min(CAPE_N - 2, b)); fb = b - j
        for x, wx in ((i, 1 - fa), (i + 1, fa)):
            for y, wy in ((j, 1 - fb), (j + 1, fb)): d["cape%d_%d" % (x, y)] = d.get("cape%d_%d" % (x, y), 0) + wx * wy
        return d
    surf(fn, 36, 34, "cloth", wt, out=Y); surf(lambda u, v: fn(u, v, -.009), 36, 34, "lining", wt, out=-Y)
    pts = [(0, v) for v in np.linspace(0, 1, 30)] + [(u, 1) for u in np.linspace(.03, .97, 32)] + [(1, v) for v in np.linspace(1, 0, 30)]
    tube([fn(u, v, -.004) for u, v in pts], .0085, "gold", np.array([bone_w(wt(u, v), 1)[0] for u, v in pts]), 6)
    for s in (-1, 1): ball((s * .165, -.075, 1.385), .026, "gold", "spine_03", 12, (1, .6, 1)); tube([(s * .165, -.075, 1.385), (s * .2, .02, 1.43), (s * .19, .1, 1.41)], .012, "gold", "spine_03", 6)

def grip():
    """Uchwyt prawej dłoni: środek, oś broni (w stronę kciuka) i kierunek palców."""
    c = "r"; g = unit(HD["index_01_r"] - HD["pinky_01_r"]); f = unit(HD["middle_01_r"] - HD["hand_r"]); g = unit(g - f * (f @ g))
    p = unit(np.cross(g, f)); m = HD["middle_01_r"]
    if p @ (HD["thumb_02_r"] - m) < 0: p = -p
    return m + p * .032 + f * .012, g, f, p

def sword():
    o, g, f, p = grip(); side = np.cross(g, f); w = "hand_r"
    at = lambda z, x=0, y=0: o + g * z + f * x + side * y
    tube([at(-.13), at(-.06), at(.02), at(.075)], [.014, .017, .0165, .015], "leather", w, 10)
    for z in np.linspace(-.12, .06, 9): tube([at(z, math.cos(a) * .0165, math.sin(a) * .0165) for a in np.linspace(0, 2 * math.pi, 11)[:-1]], .003, "gold", w, 4, True)
    ball(at(-.16), .03, "gold", w, 12); ball(at(-.16, .024), .013, "ember", w, 8); ball(at(-.16, -.024), .013, "ember", w, 8)
    tube([at(.1 + .055 * abs(x) ** 2.2 * 60 * .06, x) for x in np.linspace(-.15, .15, 15)], [.007 + .011 * abs(t) for t in np.linspace(-1, 1, 15)], "gold", w, 8); ball(at(.095), .03, "dark", w, 10, (1, 1, 1)); ball(at(.095, 0, .024), .011, "ember", w, 8); ball(at(.095, 0, -.024), .011, "ember", w, 8)
    # głownia: przekrój romb ze zbroczem
    L = 1.12; vs, fs, ms = [], [], []; n = 26; prof = [(1, 0), (.3, .012), (.13, .007), (-.13, .007), (-.3, .012), (-1, 0), (-.3, -.012), (-.13, -.007), (.13, -.007), (.3, -.012)]
    for i in range(n + 1):
        t = i / n; wd = (.056 - .016 * t + .006 * math.sin(t * 9)) * min(1, ((1 - t) / .13) ** .8 if t > .87 else 1)
        for x, y in prof: vs.append(at(.115 + L * t, x * wd, y * (1 - .5 * t)))
    for i in range(n):
        for k in range(10): a, b = i * 10 + k, i * 10 + (k + 1) % 10; fs.append((a, b, b + 10, a + 10)); ms.append("ember" if k in (2, 7) and .05 < i / n < .66 and i % 5 != 4 else "blade")
    put(vs, fs, "blade", w); P_M[-len(fs):] = [MAT.index(m) for m in ms]

def belt_lantern(ax, ay, cy, z):
    c = np.array([ax + .11, cy + .02, z - .13]); w = {"pelvis": .8, "thigh_l": .2}
    tube([(ax + .06, cy + .02, z), c + (0, 0, .1), c + (0, 0, .06)], .005, "dark", w, 5)
    for h, r, m in ((.05, .03, "dark"), (-.045, .034, "dark")): surf(lambda u, v, h=h, r=r: c + (math.cos(6.2832 * u) * r * (1 - .5 * v * (h > 0)), math.sin(6.2832 * u) * r * (1 - .5 * v * (h > 0)), h + .015 * v), 10, 1, m, w, True)
    surf(lambda u, v: c + (math.cos(6.2832 * u) * .023, math.sin(6.2832 * u) * .023, -.035 + .085 * v), 10, 1, "ember", w, True)
    for k in range(5): a = k * 1.2566; tube([c + (.031 * math.cos(a), .031 * math.sin(a), -.04), c + (.029 * math.cos(a), .029 * math.sin(a), .055)], .003, "dark", w, 4)

# ---------- ruch ----------
HIP0 = HD["pelvis"]
def solve(p):
    """p: słownik pozy -> {kość: (R, t)} w układzie modelu."""
    G = {}
    def fk(n, R):
        h = HD[n]; PR, Pt = G[PAR[n]] if PAR[n] else (np.eye(3), np.asarray(p.get("root", (0, 0, 0)), float)); G[n] = (PR @ R, PR @ (h - R @ h) + Pt)
    at = lambda n, x: G[n][0] @ x + G[n][1]
    fk("pelvis", p.get("pelvis", np.eye(3)))
    for n in ("spine_01", "spine_02", "spine_03"): fk(n, p.get(n, np.eye(3)))
    fk("neck_01", p.get("neck", np.eye(3))); fk("head", p.get("head", np.eye(3)))
    for n in NAMES:
        if n.startswith("breast"): fk(n, np.eye(3))
    for s, c in ((1, "l"), (-1, "r")):
        T, K, A, B = "thigh_" + c, "calf_" + c, "foot_" + c, "ball_" + c
        fy, fz, pitch, *more = p["foot_" + c]; fx = more[0] if more else 0; yaw = more[1] if len(more) > 1 else s * 8
        hp = at("pelvis", HD[T]); tgt = HD[A] * (.92, 1, 1) + (fx, fy, fz); d = tgt - hp; l1 = np.linalg.norm(HD[K] - HD[T]); l2 = np.linalg.norm(HD[A] - HD[K]); D = min(np.linalg.norm(d), (l1 + l2) * .998); d = unit(d)
        ca = (l1 * l1 + D * D - l2 * l2) / (2 * l1 * D); pole = unit(np.array([s * .16, -1, 0])); pole = unit(pole - d * (d @ pole)); kn = hp + d * l1 * ca + pole * l1 * math.sqrt(max(0, 1 - ca * ca)); tgt = hp + d * D
        hinge = unit(np.cross(d, pole)); rest = unit(np.cross(unit(HD[A] - HD[T]), -Y))
        Rt = frame(kn - hp, hinge) @ frame(HD[K] - HD[T], rest).T; Rk = frame(tgt - kn, hinge) @ frame(HD[A] - HD[K], rest).T; Rf = rz(yaw) @ rx(pitch)
        fk(T, G["pelvis"][0].T @ Rt); fk(K, G[T][0].T @ Rk); fk(A, G[K][0].T @ Rf); fk(B, rx(p.get("toe_" + c, 0)))
        C, U, L, H = "clavicle_" + c, "upperarm_" + c, "lowerarm_" + c, "hand_" + c
        fk(C, p.get("clav_" + c, np.eye(3))); u, f = p["arm_" + c]; m = np.array([s, 1, 1]); u, f = unit(np.array(u) * m), unit(np.array(f) * m)
        # kierunki ramion w układzie klatki piersiowej, x na zewnątrz
        S = G["spine_03"][0]; hr = unit(np.cross(HD[L] - HD[U], HD[H] - HD[L])); hh = np.cross(u, f)
        hh = unit(hh) if np.linalg.norm(hh) > .05 else unit(np.cross(u, -Y))
        Ru = S @ frame(u, hh) @ frame(HD[L] - HD[U], hr).T; Rl = S @ frame(f, hh) @ frame(HD[H] - HD[L], hr).T
        fk(U, G[C][0].T @ Ru); fk(L, G[U][0].T @ Rl)
        blade = p.get("blade") if c == "r" else None
        if blade is not None:
            o, g, fd, _ = grip(); b = unit(np.array(blade) * m); fk(H, G[L][0].T @ (S @ frame(b, f) @ frame(g, fd).T))
        else: fk(H, p.get("hand_" + c, np.eye(3)))
        cur = p.get("curl_" + c, 62 if c == "r" else 30); g = unit(HD["index_01_" + c] - HD["pinky_01_" + c])
        fd = unit(HD["middle_01_" + c] - HD[H]); inside = unit(HD["thumb_02_" + c] - HD["middle_01_" + c]); sg = 1 if np.cross(g, fd) @ inside > 0 else -1
        for q in ("index", "middle", "ring", "pinky"):
            for k, m2 in ((1, 1), (2, 1.15), (3, .7)): fk("%s_0%d_%s" % (q, k, c), rot(g, sg * cur * m2))
        for k in (1, 2, 3): fk("thumb_0%d_%s" % (k, c), rot(unit(np.cross(fd, g)), 0) @ rot(g, sg * cur * .25))
    return G

def cloth_step(G, st, wind, dt, t):
    """Łańcuchy peleryny i fartucha: całkowanie Verleta z kolizją z tułowiem i nogami."""
    legs = [(G["thigh_" + c][0] @ HD["thigh_" + c] + G["thigh_" + c][1], G["calf_" + c][0] @ HD["calf_" + c] + G["calf_" + c][1], G["foot_" + c][0] @ HD["foot_" + c] + G["foot_" + c][1]) for c in "lr"]
    out = {}
    for ch, n in [("cape%d" % k, CAPE_N) for k in range(4)] + [("tabf", TAB_N), ("tabb", TAB_N)]:
        par = "spine_03" if ch[0] == "c" else "pelvis"; R, T = G[par]; rest = np.array([HD["%s_%d" % (ch, i)] for i in range(n)] + [HD[ch + "_end"]]); root = R @ rest[0] + T
        if ch not in st: st[ch] = [rest @ R.T + T, rest @ R.T + T]
        cur, old = st[ch]; seg = np.linalg.norm(np.diff(rest, axis=0), axis=1); sgn = -1 if ch == "tabf" else 1; sub = 4
        for q in range(sub):
            h = dt / sub; vel = (cur - old) * .965; gust = 1 + .35 * math.sin(t * 5.1 + len(ch) + (ord(ch[-1]) % 5) * 1.3)
            acc = np.zeros_like(cur); acc[:, 2] = -9.8; acc[:, 1] = wind * gust * np.linspace(.4, 1, n + 1) * (1.0 if ch[0] == "c" else .55); acc[:, 0] = .9 * math.sin(t * 2.3 + cur[:, 2].mean() * 3) * (abs(wind) * .12 + .3)
            old, cur = cur, cur + vel + acc * h * h
            for _ in range(5):
                cur[0] = root
                for i in range(n):
                    d = cur[i + 1] - cur[i]; l = np.linalg.norm(d); e = d * (l - seg[i]) / l
                    if i == 0: cur[1] -= e
                    else: cur[i] += e * .5; cur[i + 1] -= e * .5
                for i in range(1, n + 1):
                    z = cur[i][2]
                    # powierzchnia ciała na tej wysokości
                    body = (G["spine_02"][0] @ HD["spine_02"] + G["spine_02"][1])[1] if z > 1.0 else None; lim = body + sgn * .165 if body is not None else -9 * sgn
                    for a, b, c_ in legs:
                        for p0, p1, r in ((a, b, .125), (b, c_, .115)):
                            u = np.clip((z - p0[2]) / (p1[2] - p0[2] + 1e-6), 0, 1); y = p0[1] + (p1[1] - p0[1]) * u + sgn * r; lim = max(lim, y) if sgn > 0 else min(lim, y)
                    lim = np.clip(lim, -.75, .75)
                    if (cur[i][1] - lim) * sgn < 0: cur[i][1] += (lim - cur[i][1]) * .5
                    cur[i][2] = max(cur[i][2], .05)
        st[ch] = [cur, old]; prev = (R, T)
        for i in range(n):
            Rn = aim(R @ (rest[i + 1] - rest[i]), cur[i + 1] - cur[i]) @ R; out["%s_%d" % (ch, i)] = (Rn, cur[i] - Rn @ rest[i])
    G.update(out); return G

def cyc(t, keys):
    """Okresowa interpolacja cosinusowa kluczy [(faza, wartość)]."""
    k = sorted(keys); k = k + [(k[0][0] + 1, k[0][1])]; t = (t - k[0][0]) % 1 + k[0][0]
    for (a, x), (b, y) in zip(k, k[1:]):
        if a <= t <= b: u = (t - a) / (b - a); u = u * u * (3 - 2 * u); return np.asarray(x) * (1 - u) + np.asarray(y) * u

def gait(ph, run):
    duty, S, lift, kick = (.34, 1.06, .16, .34) if run else (.6, .92, .07, .1); p = {}
    for c, o in (("l", 0.0), ("r", .5)):
        q = (ph + o) % 1
        if q < duty: u = q / duty; y = -S * (.42 if run else .5) + S * u; z = 0; pitch = cyc(u * .5, [(0, -14), (.06, 0), (.3, 0), (.499, 42 if run else 30)]) if u < .98 else (42 if run else 30); z = .1 * max(0, pitch / 42) ** 1.2 * 1.05
        else:
            u = (q - duty) / (1 - duty); e = u * u * (3 - 2 * u); y = S * (.58 if run else .5) - S * e - (.12 * math.sin(math.pi * u) if run else .05 * math.sin(math.pi * u)); z = .105 * (1 - u) ** 3 + lift * math.sin(math.pi * u) + kick * math.sin(math.pi * min(1, u / .75)) ** 2 * (1 - u); pitch = (42 if run else 30) * (1 - u) ** 2 + (40 if run else 12) * math.sin(math.pi * u) * (1 - u) - 14 * u ** 2
        p["foot_" + c] = (y, z, pitch, -(1 if c == "l" else -1) * (.05 if run else .025)); p["toe_" + c] = -max(0, pitch) * .55 if q < duty else 0
    a = math.sin(2 * math.pi * (ph + (.09 if run else .02))); b = math.cos(4 * math.pi * (ph - (duty / 2)))     # a>0: lewa noga z tyłu
    p["root"] = (.018 * math.cos(2 * math.pi * (ph - duty / 2)) * (1 if not run else .8), -.02, (-.075 - .035 * b) if run else (-.035 - .018 * b))
    tw = 9 if run else 5; ln = 13 if run else 3
    p["pelvis"] = rz(tw * math.cos(2 * math.pi * ph)) @ rx(ln * .5) @ ry(3 * math.cos(2 * math.pi * (ph - duty / 2)))
    p["spine_01"] = rx(ln * .5) @ rz(-tw * .8 * math.cos(2 * math.pi * ph)); p["spine_02"] = rx(ln * .3) @ rz(-tw * .8 * math.cos(2 * math.pi * ph)); p["spine_03"] = rz(-tw * .6 * math.cos(2 * math.pi * ph)); p["neck"] = rx(-ln * .5); p["head"] = rx(-ln * .5) @ rz(tw * .6 * math.cos(2 * math.pi * ph))
    k = math.cos(2 * math.pi * (ph + .04))    # +1: lewa noga z przodu, więc lewa ręka z tyłu
    if run:
        p["arm_l"] = ((.42, .1 + .62 * k, -1), (.05 - .12 * k * -1, -.75 + .5 * k, -.42 - .35 * k)); p["arm_r"] = ((.5, .3 - .32 * k, -1), (.3, -.42 - .28 * k, -.72)); p["blade"] = (.42, -.74 + .1 * k, -.36 - .12 * k)
    else:
        p["arm_l"] = ((.36, .02 + .34 * k, -1), (.16, -.38 + .3 * k, -1)); p["arm_r"] = ((.42, .1 - .2 * k, -1), (.22, -.32 - .16 * k, -1)); p["blade"] = (.22, -.84 + .06 * k, -.5 - .08 * k)
    return p

def idle(t):
    b = math.sin(2 * math.pi * t); s = math.sin(2 * math.pi * t + .8); sway = math.sin(2 * math.pi * t - .5)
    return dict(root=(.012 * sway, .0, -.045 + .006 * b), pelvis=rz(-10) @ ry(1.2 * sway), spine_01=rx(2 + .8 * b) @ rz(2), spine_02=rx(1 + 1.2 * b), spine_03=rx(.6 * b) @ rz(3), neck=rx(1), head=rx(3 - 1.2 * b) @ rz(6 + 3 * sway),
                foot_l=(-.15, 0, 0, .05, 14), foot_r=(.13, 0, 0, -.06, -30), clav_l=ry(-1.5 * b), clav_r=ry(1.5 * b), arm_l=((.42, .05, -1), (.18, -.4 - .03 * s, -1)), arm_r=((.5, .16, -1), (.32, -.34 + .02 * s, -1)), blade=(.3, -.72 + .02 * s, -.68), curl_l=34)

def lerp_pose(a, b, u):
    out = {}
    for k in set(a) | set(b):
        x, y = a.get(k), b.get(k)
        if x is None or y is None: out[k] = x if y is None else y; continue
        if isinstance(x, np.ndarray) and x.shape == (3, 3): q = Matrix(x.tolist()).to_quaternion().slerp(Matrix(y.tolist()).to_quaternion(), u); out[k] = np.array(q.to_matrix())
        elif isinstance(x, tuple) and isinstance(x[0], tuple): out[k] = tuple(tuple(unit(np.array(unit(m)) * (1 - u) + np.array(unit(n)) * u)) for m, n in zip(x, y))
        elif isinstance(x, tuple): n = max(len(x), len(y)); z = lambda q: np.array(list(q) + [0] * (n - len(q)), float); v = z(x) * (1 - u) + z(y) * u; out[k] = tuple(unit(v)) if k == "blade" else tuple(v)
        else: out[k] = x * (1 - u) + y * u
    return out

def keyed(t, keys):
    for (a, x, _), (b, y, e) in zip(keys, keys[1:]):
        if t <= b: u = np.clip((t - a) / (b - a), 0, 1); u = {"s": u * u * (3 - 2 * u), "in": u ** 2.2, "out": 1 - (1 - u) ** 2.2, "l": u}[e]; return lerp_pose(x, y, u)
    return keys[-1][1]

def attack_keys():
    i = idle(0)
    wind = dict(i, root=(-.03, .06, -.07), pelvis=rz(-28), spine_01=rz(-14) @ rx(-4), spine_02=rz(-14) @ rx(-5), spine_03=rz(-14) @ ry(5), head=rz(48), foot_l=(-.3, 0, 0, .04, 5), foot_r=(.22, 0, 6, -.06, -45), arm_r=((.72, .42, .62), (.1, .55, .95)), blade=(.25, .92, .35), arm_l=((.6, -.75, -.35), (-.4, -1, .25)))
    hit = dict(i, root=(.03, -.2, -.17), pelvis=rz(16) @ rx(8), spine_01=rz(13) @ rx(10), spine_02=rz(13) @ rx(9), spine_03=rz(13) @ rx(6), head=rz(-30) @ rx(-14), foot_l=(-.52, 0, 0, .04, 0), foot_r=(.36, .05, 30, -.04, -35), arm_r=((-.1, -1, -.3), (-.15, -1, -.42)), blade=(-.35, -1, -.38), arm_l=((.8, .5, -.5), (.5, .2, -.9)))
    end = dict(hit, root=(.05, -.2, -.2), pelvis=rz(28) @ rx(9), spine_01=rz(20) @ rx(10), spine_02=rz(18) @ rx(8), head=rz(-46) @ rx(-14), arm_r=((-.62, -.62, -.72), (-.8, -.25, -.7)), blade=(-.85, .25, -.55))
    a = [(0, i, "s"), (.17, wind, "out"), (.25, hit, "in"), (.33, end, "out"), (.44, end, "l"), (.7, i, "s")]
    w2 = dict(end, root=(.02, -.1, -.1), pelvis=rz(34), spine_01=rz(20), spine_02=rz(16), head=rz(-56), arm_r=((-.75, -.55, -.1), (-.9, .1, .2)), blade=(-.7, .72, .3))
    h2 = dict(hit, pelvis=rz(-6) @ rx(8), spine_01=rz(-6) @ rx(8), spine_02=rz(-6) @ rx(7), spine_03=rz(-6), head=rz(12) @ rx(-14), arm_r=((.35, -1, -.12), (.35, -1, -.1)), blade=(.55, -1, -.05))
    e2 = dict(h2, pelvis=rz(-26) @ rx(5), spine_01=rz(-16) @ rx(5), spine_02=rz(-16) @ rx(4), spine_03=rz(-10), head=rz(48) @ rx(-10), arm_r=((1, .15, -.05), (1, .35, .05)), blade=(.75, .85, .15))
    return a, [(0, end, "s"), (.13, w2, "out"), (.21, h2, "in"), (.3, e2, "out"), (.42, e2, "l"), (.7, i, "s")]

DASH = lambda: dict(idle(0), root=(0, -.1, -.3), pelvis=rx(26) @ rz(-14), spine_01=rx(16), spine_02=rx(12), spine_03=rx(6), neck=rx(-18), head=rx(-26) @ rz(12), foot_l=(-.5, .06, -6, 0, 0), foot_r=(.62, .16, 52, 0, 0), arm_r=((.6, .85, -.5), (.4, 1, -.42)), blade=(.42, .92, -.1), arm_l=((.5, .55, -.75), (.3, .15, -1)))
STATUE = lambda: dict(idle(0), root=(0, 0, -.012), pelvis=np.eye(3), spine_01=rx(1), spine_02=rx(2), spine_03=rx(2), head=rx(17), neck=rx(7), foot_l=(-.02, 0, 0, .04, 16), foot_r=(.02, 0, 0, -.04, -16), arm_r=((.34, -.3, -1), (-.62, -.8, .02)), arm_l=((.34, -.3, -1), (-.66, -.8, .1)), blade=(-.04, -.12, -1), curl_l=50)

def clips():
    a, a2 = attack_keys(); i = idle(0); d = DASH(); r0 = gait(0, True)
    dk = [(0, i, "s"), (.1, d, "out"), (.24, lerp_pose(d, r0, .15), "l"), (.4, r0, "s")]
    return dict(idle=(3.2, True, 1.2, idle), walk=(1.0, True, 5.0, lambda t: gait(t, False)), run=(.66, True, 17.0, lambda t: gait(t, True)),
                attack=(.7, False, 3, lambda t: keyed(t * .7, a)), attack2=(.7, False, 3, lambda t: keyed(t * .7, a2)), dash=(.4, False, 34, lambda t: keyed(t * .4, dk)))

def sample(name):
    dur, loop, wind, fn = clips()[name]; n = max(2, round(dur * FPS)); st, out = {}, []
    if loop:
        for rep in range(4 if name != "idle" else 2):
            out = [cloth_step(solve(fn(i / n)), st, wind, dur / n, 2 * math.pi / 5.1 * round(dur * 5.1 / 6.283 + .5) * i / n / (dur and 1)) for i in range(n)]
        out.append(out[0])
    else:
        for i in range(40): cloth_step(solve(fn(0)), st, 1.2, 1 / 30, i / 30)
        out = [cloth_step(solve(fn(i / n)), st, wind * math.sin(math.pi * min(1, i / n * 1.3)), dur / n, i / FPS) for i in range(n + 1)]
    return out

# ---------- Blender: siatka, szkielet, animacje ----------
def tips():
    import json
    o, g, _, _ = grip(); f = lambda q: [round(float(v), 4) for v in (q[0], q[2], -q[1])]
    json.dump(dict(blade=[f(o + g * .3), f(o + g * 1.23)]), open(os.path.join(OUT, "hero.json"), "w"))

def make():
    build(); A = np.concatenate(P_V); WW = np.concatenate(P_W)
    me = bpy.data.meshes.new("Hero"); me.from_pydata(A.tolist(), [], P_F); me.update(); ob = bpy.data.objects.new("Hero", me); bpy.context.scene.collection.objects.link(ob)
    for m in MAT: me.materials.append(bpy.data.materials.new(m))
    me.polygons.foreach_set("material_index", P_M); me.polygons.foreach_set("use_smooth", [True] * len(P_F))
    top = np.argsort(-WW, 1)[:, :4]; bm = bmesh.new(); bm.from_mesh(me); lay = bm.verts.layers.deform.verify()
    for n in NAMES: ob.vertex_groups.new(name=n)
    for v in bm.verts:
        ws = WW[v.index, top[v.index]]; ws = ws / ws.sum()
        for b, w in zip(top[v.index], ws):
            if w > .004: v[lay][int(b)] = float(w)
    bm.to_mesh(me); bm.free()
    return ob, A, WW

def armature(ob):
    ar = bpy.data.armatures.new("Rig"); ro = bpy.data.objects.new("Rig", ar); bpy.context.scene.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode="EDIT")
    kids = {}
    for n in ORDER: kids.setdefault(PAR[n], []).append(n)
    for n in ORDER:
        e = ar.edit_bones.new(n); h = HD[n]; e.head = h; k = [c for c in kids.get(n, []) if np.linalg.norm(HD[c] - h) > .01]
        nm = n.rsplit("_", 1)[0]; t = HD[nm + "_end"] if n in CLOTH and nm + "_end" in HD and not k else (HD[k[0]] if k else h + unit(h - HD[PAR[n]]) * .04 if PAR[n] else h + Z * .1); e.tail = t
        if PAR[n]: e.parent = ar.edit_bones[PAR[n]]
    bpy.ops.object.mode_set(mode="OBJECT"); ob.parent = ro; m = ob.modifiers.new("a", "ARMATURE"); m.object = ro; return ro

def animate(ro):
    ro.animation_data_create(); rest = {n: ro.data.bones[n].matrix_local.copy() for n in ORDER}
    for n in ORDER: ro.pose.bones[n].rotation_mode = "QUATERNION"
    for name in clips():
        act = bpy.data.actions.new(name); ro.animation_data.action = act; prevq = {}
        for f, G in enumerate(sample(name)):
            pm = {}
            for n in ORDER:
                R, t = G[n]; M = Matrix.Translation(t) @ Matrix(R.tolist()).to_4x4() @ rest[n]; pm[n] = M; p = PAR[n]
                B = (rest[p].inverted() @ rest[n]).inverted() @ (pm[p].inverted() @ M) if p else rest[n].inverted() @ M
                loc, q, _ = B.decompose(); b = ro.pose.bones[n]
                if n in prevq and q.dot(prevq[n]) < 0: q = -q
                prevq[n] = q; b.rotation_quaternion = q; b.keyframe_insert("rotation_quaternion", frame=f, group=n)
                if n == "pelvis": b.location = loc; b.keyframe_insert("location", frame=f, group=n)
        tr = ro.animation_data.nla_tracks.new(); tr.name = name; s = tr.strips.new(name, 0, act); s.name = name; tr.mute = True; ro.animation_data.action = None

# ---------- materiały i wypalanie ----------
# kolor, plamy, metal, szorstkość, przetarcia na krawędziach, skala szumu, wypukłość
LOOKS = dict(steel=("#7d8087", "#3c3d44", 1, .34, ("#d9dade", .8), 9, .25), dark=("#34343b", "#1b1a1f", 1, .42, ("#9a9aa2", .75), 11, .3), gold=("#b98a42", "#5a3c18", 1, .36, ("#f2d08a", .6), 16, .2),
             leather=("#4a2f1f", "#20130c", 0, .62, ("#8a6748", .5), 14, .5), cloth=("#6a1216", "#2f080a", 0, .9, ("#8e2a24", .25), 5, .35), lining=("#241317", "#120a0c", 0, .95, ("#3a2024", .1), 6, .3),
             mail=("#55565c", "#1c1c20", 1, .5, ("#8a8a90", .2), 8, 0), ember=("#ff7a22", "#ff4a10", 0, .5, ("#ffd080", 0), 6, 0), blade=("#a9adb5", "#5c5f69", 1, .22, ("#ffffff", .9), 7, .12), void=("#050505", "#020202", 0, .9, ("#080808", 0), 6, 0))
def lin(h): return tuple(((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5)) + (1,)

def shaders():
    out = []
    for m in bpy.data.materials:
        if m.name not in LOOKS: continue
        c0, c1, metal, rough, (cw, wear), sc, bump = LOOKS[m.name]; m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes.new, nt.links.new; bs = nt.nodes["Principled BSDF"]; mo = nt.nodes["Material Output"]
        def math_(op, a, b=0.0, clamp=True):
            q = N("ShaderNodeMath"); q.operation = op; q.use_clamp = clamp
            for i, v in enumerate((a, b)):
                if isinstance(v, (int, float)): q.inputs[i].default_value = v
                else: L(v, q.inputs[i])
            return q.outputs[0]
        def mixc(f, a, b):
            q = N("ShaderNodeMix"); q.data_type = "RGBA"
            for i, v in ((0, f), (6, a), (7, b)):
                if isinstance(v, (int, float, tuple)): q.inputs[i].default_value = v
                else: L(v, q.inputs[i])
            return q.outputs[2]
        co = N("ShaderNodeTexCoord").outputs["Object"]
        def noise(s, d=6, r=.62, st=None):
            q = N("ShaderNodeTexNoise"); q.inputs["Scale"].default_value = s; q.inputs["Detail"].default_value = d; q.inputs["Roughness"].default_value = r
            if st: mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = st; L(co, mp.inputs[0]); L(mp.outputs[0], q.inputs["Vector"])
            else: L(co, q.inputs["Vector"])
            return q.outputs[0]
        big, fine = noise(sc), noise(sc * 9, 4); scratch = noise(sc * 5, 5, .7, (1, 1, .08))
        ao = N("ShaderNodeAmbientOcclusion"); ao.samples = 8; ao.inputs["Distance"].default_value = .05; aov = ao.outputs["AO"]
        bv = N("ShaderNodeBevel"); bv.samples = 6; bv.inputs["Radius"].default_value = .006; ge = N("ShaderNodeNewGeometry"); dt = N("ShaderNodeVectorMath"); dt.operation = "DOT_PRODUCT"; L(bv.outputs[0], dt.inputs[0]); L(ge.outputs["Normal"], dt.inputs[1])
        edge = math_("MULTIPLY", math_("SUBTRACT", 1.0, dt.outputs["Value"]), 7.0); edge = math_("MULTIPLY", math_("ADD", edge, math_("MULTIPLY", math_("SUBTRACT", scratch, .62), 4.0)), wear)
        sm_ = math_("MULTIPLY", math_("SUBTRACT", big, .36), 3.2); col = mixc(sm_, lin(c1), lin(c0)); col = mixc(math_("MULTIPLY", edge, math_("ADD", fine, .3)), col, lin(cw))
        dirt = math_("SUBTRACT", 1.0, math_("POWER", aov, 1.6)); col = mixc(math_("MULTIPLY", dirt, .85 if m.name != "ember" else 0.0), col, lin("#120d0a"))
        height = math_("ADD", math_("MULTIPLY", big, .6), math_("MULTIPLY", fine, .4)); ro = math_("ADD", math_("SUBTRACT", rough + .18, math_("MULTIPLY", sm_, .2)), math_("MULTIPLY", dirt, .35)); ro = math_("SUBTRACT", ro, math_("MULTIPLY", edge, .1))
        if m.name == "mail":
            w = []
            for ax in ((620, 0, 300), (0, 620, -300)):
                dp = N("ShaderNodeVectorMath"); dp.operation = "DOT_PRODUCT"; dp.inputs[1].default_value = ax; L(co, dp.inputs[0]); w.append(math_("SINE", dp.outputs["Value"], 0, False))
            z = N("ShaderNodeVectorMath"); z.operation = "DOT_PRODUCT"; z.inputs[1].default_value = (0, 0, 700); L(co, z.inputs[0]); q = math_("ADD", math_("MULTIPLY", math_("ADD", w[0], w[1], False), .25, False), math_("MULTIPLY", math_("SINE", z.outputs["Value"], 0, False), .3, False), False); height = math_("ADD", q, .5); col = mixc(height, lin("#0c0c0e"), col); bump = .8
        if m.name == "cloth":     # splot i delikatny wzór
            height = math_("ADD", height, math_("MULTIPLY", noise(260, 2), .5))
        bp = N("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = .004; L(height, bp.inputs["Height"]); L(bv.outputs[0], bp.inputs["Normal"]); L(bp.outputs[0], bs.inputs["Normal"])
        cmb = N("ShaderNodeCombineColor"); L(ro, cmb.inputs[0]); L(math_("POWER", aov, .9), cmb.inputs[1]); cmb.inputs[2].default_value = metal
        e1, e2 = N("ShaderNodeEmission"), N("ShaderNodeEmission"); L(col, e1.inputs[0]); L(cmb.outputs[0], e2.inputs[0]); t = N("ShaderNodeTexImage"); nt.nodes.active = t; out.append((nt, t, e1.outputs[0], e2.outputs[0], bs.outputs[0], mo.inputs[0]))
    return out

def bake(ob):
    from PIL import Image
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 16; sc.cycles.use_denoising = False; sc.render.threads_mode = "AUTO"; sc.render.bake.margin = 6
    for o in sc.objects: o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob; ob.data.uv_layers.new(name="UVMap"); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=.0015, area_weight=.3); bpy.ops.object.mode_set(mode="OBJECT")
    S, res = shaders(), {}
    for key, k, kind in (("col", 2, "EMIT"), ("orm", 3, "EMIT"), ("nrm", 4, "NORMAL")):
        img = bpy.data.images.new(key, SIZE, SIZE, float_buffer=True)
        for s in S: s[1].image = img; s[0].links.new(s[k], s[5])
        bpy.ops.object.bake(type=kind, margin=6); a = np.empty(SIZE * SIZE * 4, np.float32); img.pixels.foreach_get(a); res[key] = a.reshape(SIZE, SIZE, 4)[::-1, :, :3]; print("wypalone", key, flush=True)
    c = np.clip(res["col"], 0, 1); c = np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055); o = np.clip(res["orm"], 0, 1); n = np.clip(res["nrm"], 0, 1)
    save = lambda f, *ch: Image.fromarray((np.stack(ch, -1) * 255 + .5).astype(np.uint8)).save(os.path.join(OUT, f))
    save("hero_a.png", c[..., 0], c[..., 1], c[..., 2], o[..., 2]); save("hero_n.png", n[..., 0], n[..., 1], o[..., 0], o[..., 1])

def statue(A, WW):
    st = {}; pose = STATUE(); G = solve(pose)
    for i in range(60): cloth_step(G, st, 1.0, 1 / 30, 0.0)
    B = np.zeros_like(A)
    for n, i in IDX.items():
        k = WW[:, i] > 0
        if k.any(): R, t = G[n]; B[k] += WW[k, i:i + 1] * (A[k] @ R.T + t)
    B /= 1; tri = np.array([(f[0], f[k], f[k + 1]) for f in P_F for k in range(1, len(f) - 1)]); np.savez_compressed(os.path.join(OUT, "statue.npz"), V=B.astype(np.float32), N=mh.normals(B, tri).astype(np.float32), F=tri)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS
    ob, A, WW = make(); print("wierzchołki", len(A), "trójkąty", sum(len(f) - 2 for f in P_F), flush=True); WW = np.where(WW > .004, WW, 0); WW /= WW.sum(1, keepdims=True); statue(A, WW)
    if SIZE: bake(ob)
    ob.data.materials.clear(); me = ob.data
    for n in ("hero", "ember"): me.materials.append(bpy.data.materials.new(n))
    me.polygons.foreach_set("material_index", [1 if MAT[m] == "ember" else 0 for m in P_M])
    tips(); ro = armature(ob); animate(ro)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "hero.glb"), export_format="GLB", export_yup=True, export_image_format="NONE", export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_range=False, export_skins=True, export_all_influences=False)
    print("gotowe", os.path.getsize(os.path.join(OUT, "hero.glb")))
