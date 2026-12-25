"""Ciało bohatera (MakeHuman, CC0), szkielet, zbroja rycerza i wszystkie animacje. Uruchamia się przez wardrobe.py.

Postać patrzy w -y, prawa ręka to x ujemne. Każda część stroju to osobna siatka (PART), żeby gra mogła ją podmienić.
"""
import math, os, random, sys
import numpy as np
import bpy, bmesh
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "../blender")]
_argv, sys.argv = sys.argv, ["x"]
import characters as mh

sys.argv = _argv
from mathutils import Matrix, Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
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
## SEX=f albo m: ciało anime z VRoid (people.py). Bez tego bohaterska sylwetka z MakeHuman (stare stroje z wardrobe.py).
SEX = os.environ.get("SEX", "")
if SEX:
    import vroid
    V, GR, NAMES, HD, PAR, W, DOM = vroid.body(SEX)
else: V, GR, NAMES, HD, PAR, W, DOM = mh.load()
FACES = GR["body"]
def slimmer(k):
    """Cofa część bohaterskiej muskulatury z modelu 2D: postać rysunkowa jest smuklejsza."""
    import gzip
    raw = [l.split() for l in gzip.open(os.path.join(HERE, "../blender/makehuman/base.obj.gz"), "rt") if l.startswith("v ")]; y = np.array([float(l[2]) for l in raw]); s = 1.0
    ids = sorted({i for f in FACES for i in f}); a, b = ids[int(np.argmax(y[ids]))], ids[int(np.argmin(y[ids]))]; s = (V[a, 2] - V[b, 2]) / (y[a] - y[b])
    for l in gzip.open(os.path.join(HERE, "../blender/makehuman/muscle.target.gz"), "rt"):
        q = l.split()
        if len(q) == 4 and l[0] != "#": x, u, v = (float(c) * k * s for c in q[1:]); V[int(q[0])] -= (x, -v, u)
if not SEX: slimmer(.62)
NAMES = [n for n in NAMES if n != "Root"]; W = W[:, 1:] if W.shape[1] == len(NAMES) + 1 else W
PAR = {n: (None if PAR[n] in ("Root", None) else PAR[n]) for n in NAMES}
CLOTH = []
def grip(c="r"):
    """Uchwyt dłoni: środek, oś broni (w stronę kciuka), kierunek palców i strona wnętrza dłoni."""
    g = unit(HD["index_01_" + c] - HD["pinky_01_" + c]); f = unit(HD["middle_01_" + c] - HD["hand_" + c]); g = unit(g - f * (f @ g))
    p = unit(np.cross(g, f)); m = HD["middle_01_" + c]
    if p @ (-Z if SEX else HD["thumb_02_" + c] - m) < 0: p = -p
    return m + p * .032 + f * .012, g, f, p
def chain(name, parent, pts):
    for i, p in enumerate(pts[:-1]):
        n = "%s_%d" % (name, i); NAMES.append(n); HD[n] = np.array(p, float); PAR[n] = parent if i == 0 else "%s_%d" % (name, i - 1); CLOTH.append(n)
    HD[name + "_end"] = np.array(pts[-1], float)
CAPE_N, TAB_N = 6, 3
TOP = HD["neck_01"][2] - .04 if SEX else 1.40        # skąd wisi peleryna
HIPS = HD["thigh_l"][2] + .06 if SEX else .95
_k = .72 if SEX else 1.0
for k, x in enumerate((-.2, -.07, .07, .2)):
    chain("cape%d" % k, "spine_03", [(_k * x * (1 + .55 * t), (.125 if not SEX else .095) + .05 * t, TOP - (TOP - .13) * t) for t in np.linspace(0, 1, CAPE_N + 1)])
for s, y0, y1 in (("tabf", -.165, -.2), ("tabb", .15, .185)):
    chain(s, "pelvis", [(0, (y0 + (y1 - y0) * t) * (.8 if SEX else 1), HIPS - HIPS * .58 * t) for t in np.linspace(0, 1, TAB_N + 1)])
# kość cięciwy: w spoczynku za łukiem trzymanym w lewej dłoni
_o, _g, _f, _ = grip("l"); NAMES.append("string"); PAR["string"] = "hand_l"; HD["string"] = _o - _f * .17
IDX = {n: i for i, n in enumerate(NAMES)}
W = np.concatenate([W, np.zeros((len(W), len(NAMES) - W.shape[1]))], 1)
ORDER = []
def _add(n):
    if n and n not in ORDER: _add(PAR[n]); ORDER.append(n)
for n in NAMES: _add(n)

# ---------- zbieranie części ----------
P_V, P_F, P_M, P_W, COUNT = [], [], [], [], [0]
## Płaskie kolory materiałów i to, czy błyszczą jak metal.
PALETTE = dict(steel=("#c4cfde", 1), dark=("#59647c", 1), gold=("#ffffff", 1), leather=("#94603c", 0), cloth=("#ffffff", 0), lining=("#9a92a8", 0), mail=("#8d97a8", 1), ember=("#ffffff", 0), void=("#1d1826", 0),
               black=("#4b4252", 0), wool=("#f0e6d2", 0), pants=("#5f5a72", 0), skin=("#ffffff", 0), hair=("#ffffff", 0), hair2=("#d2ccd8", 0), white=("#fbfaf6", 0), iris=("#ffffff", 0), iris2=("#5d5870", 0), lash=("#2c2130", 0), mouth=("#a4544a", 0), blush=("#f2a08c", 0),
               linen=("#e6dfd0", 0), greycloth=("#a3a0a8", 0), darkcloth=("#6d6a76", 0), brown=("#8a6547", 0), dkbrown=("#5e4333", 0), wood=("#c4925c", 0), woodd=("#94683f", 0), rope=("#d8bd8c", 0), rust=("#9a9aa2", 1), feather=("#f2efe6", 0),
               fur=("#ffffff", 0), metal1=("#ffffff", 1), metal2=("#ffffff", 1), wood1=("#ffffff", 0), wood3=("#ffffff", 0), leather3=("#ffffff", 0), face2=("#ffffff", 0),
               item1=("#ffffff", 0), item1d=("#b9b0b4", 0), item2=("#ffffff", 0), item3=("#ffffff", 0), item3d=("#b9b0b4", 0))
MAT = list(PALETTE)
## Grupa barwienia w grze: main zostaje jak jest, reszta to biel mnożona przez kolor z kreatora albo przedmiotu.
GROUP = dict(cloth="cloth", lining="cloth", gold="trim", ember="ember", skin="skin", hair="hair", hair2="hair", iris="iris", iris2="iris", metal1="c1", wood1="c1", face2="c1", metal2="c2", wood3="c3", leather3="c3", fur="c3", item1="c1", item1d="c1", item2="c2", item3="c3", item3d="c3")
P_P, PARTS, PART = [], [], [0]
def part(name):
    if name not in PARTS: PARTS.append(name)
    PART[0] = PARTS.index(name)
def bone_w(bone, n):
    w = np.zeros((n, len(NAMES)))
    if isinstance(bone, dict):
        for b, k in bone.items(): w[:, IDX[b]] = k
    else: w[:, IDX[bone]] = 1
    return w
def put(v, f, mat, w):
    v = np.asarray(v, float)
    if not isinstance(w, np.ndarray): w = bone_w(w, len(v))
    P_V.append(v); P_F.extend([tuple(i + COUNT[0] for i in q) for q in f]); P_M.extend([MAT.index(mat)] * len(f)); P_P.extend([PART[0]] * len(f)); P_W.append(w); COUNT[0] += len(v)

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
    ea = np.array([e for e in cnt] + [(b, a) for a, b in bd]); isb = np.zeros(n, bool); isb[[a for a, _ in bd]] = True; nb = np.maximum(1, np.bincount(np.array(bd).ravel(), minlength=n))[:, None] if bd else None
    def lap(Q, k, border):
        for _ in range(k):
            S = np.zeros_like(Q); np.add.at(S, ea[:, 0], Q[ea[:, 1]]); d = np.bincount(ea[:, 0], minlength=n)[:, None]; A = S / d
            if border:
                e = np.array(bd); S = np.zeros_like(Q); np.add.at(S, e[:, 0], Q[e[:, 1]]); np.add.at(S, e[:, 1], Q[e[:, 0]]); B = S / nb
                A[isb] = B[isb]
            Q = Q * .4 + A * .6
        return Q
    if bd and SEX:              # brzeg biegnie po trójkątach, więc najpierw prostujemy samą krawędź
        e = np.array(bd)
        for _ in range(14): S = np.zeros_like(P); np.add.at(S, e[:, 0], P[e[:, 1]]); np.add.at(S, e[:, 1], P[e[:, 0]]); P[isb] = P[isb] * .5 + (S / nb)[isb] * .5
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

def knight():
    part("base")
    # podkład: kolczuga i skóra
    shell(lambda i: has(i, *TORSO, "upperarm", "lowerarm", "thigh", "calf") and V[i, 2] < neck + .02, .006, "mail", 1, matfn=lambda p: "leather" if p[2] < hip - .03 and abs(p[0]) < .3 else "mail")
    shell(lambda i: has(i, "lowerarm", *HANDS), .006, "leather", 0)
    part("chest")     # napierśnik z granią
    def ridge(P, N):
        f = np.clip(-N[:, 1], 0, 1); P = P.copy(); P[:, 1] -= .03 * f * np.exp(-(P[:, 0] / .05) ** 2) + .012 * f; P[:, 0] *= 1.04
        z = np.clip((P[:, 2] - waist) / .12, 0, 1); P[:, :2] *= (.95 + .05 * z)[:, None]; return P
    shell(lambda i: has(i, "spine", "breast", "clavicle") and waist + .035 < V[i, 2] < neck - .045 and abs(V[i, 0]) < .175, .032, "steel", 14, "gold", .0085, ridge)
    # druga warstwa: ciemna płyta na mostku
    shell(lambda i: has(i, "spine", "breast") and 1.13 < V[i, 2] < 1.345 - abs(V[i, 0]) * .25 and abs(V[i, 0]) < .03 + (V[i, 2] - 1.13) * .6 and NRM[i, 1] < -.2, .047, "dark", 14, "gold", .0065, ridge)
    ball((0, -.232, 1.275), .021, "ember", "spine_03", 10, (1, .6, 1.35)); tube([(.03 * math.sin(a), -.227, 1.275 + .04 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 14)[:-1]], .006, "gold", "spine_03", 6, True)
    # kołnierz
    for k, (r, z, m) in enumerate(((.118, .0, "steel"), (.106, .03, "dark"))):
        surf(lambda u, v, r=r, z=z: (math.cos(6.2832 * u) * (r + .035 * (1 - v)), -.012 + math.sin(6.2832 * u) * (r + .03 * (1 - v)), neck - .065 + z + .055 * v + .02 * math.sin(6.2832 * u)), 28, 3, m, {"spine_03": .5, "neck_01": .5}, True)
        tube([(math.cos(a) * r, -.012 + math.sin(a) * r, neck - .01 + z + .02 * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 29)[:-1]], .0065, "gold", {"spine_03": .5, "neck_01": .5}, 6, True)
    part("chest"); mantle()
    # fartuch z nachodzących pasów
    ids = [i for f in FACES for i in f if has(i, "pelvis", "spine_01") and abs(V[i, 2] - .98) < .05]
    ax = abs(V[ids, 0]).max(); y0, y1 = V[ids, 1].min(), V[ids, 1].max(); cy, ay = (y0 + y1) / 2, (y1 - y0) / 2
    for k in range(3):
        z = waist + .045 - k * .058; g = .036 + k * .017
        def lame(u, v, z=z, g=g):
            a = 6.2832 * u; q = g + .016 * v + .006 * math.sin(math.pi * v); return (math.cos(a) * (ax + q), cy + math.sin(a) * (ay + q), z - .07 * v - .012 * max(0, -math.sin(a)) ** 4 * v)
        surf(lame, 36, 3, "steel" if k != 1 else "dark", {"pelvis": .75, "spine_01": .25} if k == 0 else "pelvis", True)
        tube([lame(u, 1.0) for u in np.linspace(0, 1, 37)[:-1]], .0055, "gold", "pelvis", 5, True)
    z = waist - .005; part("belt")     # pas
    surf(lambda u, v: (math.cos(6.2832 * u) * (ax + .058), cy + math.sin(6.2832 * u) * (ay + .058), z - .03 + .06 * v), 36, 1, "leather", "pelvis", True)
    for q in (0, .012): surf(lambda u, v, q=q: (math.cos(6.2832 * u) * (ax + .05 + .008 * v), cy + math.sin(6.2832 * u) * (ay + .05 + .008 * v), z - .03 + q * 5), 36, 1, "leather", "pelvis", True)
    fy = cy - ay - .064; box((0, fy, z), (.085, .022, .078), "gold", "pelvis"); box((0, fy - .01, z), (.05, .015, .045), "dark", "pelvis"); ball((0, fy - .018, z), .012, "ember", "pelvis", 8)
    for a, s in ((-2.2, (.075, .055, .1)), (.3, (.09, .05, .085)), (2.5, (.1, .05, .09)), (3.35, (.07, .05, .11))):
        R = rz(math.degrees(a) + 90); box((math.cos(a) * (ax + .085), cy + math.sin(a) * (ay + .085), z - .06), s, "leather", "pelvis", R, .014); box((math.cos(a) * (ax + .112), cy + math.sin(a) * (ay + .112), z - .045), (.018, .012, .024), "gold", "pelvis", R, .003)
    belt_lantern(ax, ay, cy, z); part("chest")
    for t in (("tabf", -1), ("tabb", 1)): tabard(*t)
    for s, c in ((1, "l"), (-1, "r")): arm(s, c); leg(s, c)
    part("cape"); cape()

HC = np.array([0, HD["head"][1] - .012, HD["head"][2] + .062])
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
    part("chest"); U, L, H = "upperarm_" + c, "lowerarm_" + c, "hand_" + c; a, b, h = HD[U], HD[L], HD[H]; big = 1.18 if s > 0 else 1.0
    lames(a + (s * .02, 0, .012), (1.12, 1.12, .8), {U: .65, "clavicle_" + c: .35}, s, 4, .098 * big)
    if s > 0:       # wysoki kołnierz lewego naramiennika
        fn = lambda u, v: a + np.array([s * (.0 + .025 * v), 0, .075]) + rz(0) @ np.array([-s * .035 + s * .02 * math.cos(math.pi * (u - .5) * 1.1), math.sin(math.pi * (u - .5) * 1.1) * .115, .02 + .085 * v * math.cos(math.pi * (u - .5)) ** .6])
        surf(fn, 14, 4, "steel", {U: .4, "clavicle_" + c: .6}); surf(lambda u, v: np.array(fn(1 - u, v)) - (s * .006, 0, 0), 14, 4, "dark", {U: .4, "clavicle_" + c: .6}); tube([fn(u, 1) for u in np.linspace(0, 1, 15)], .0065, "gold", {U: .4, "clavicle_" + c: .6}, 6)
    ring(a, b, .74, .064, .06, .075, "dark", U)
    part("gloves"); ball(b + unit(b - (a + h) / 2) * .014, .056, "steel", {U: .5, L: .5}, 14); ring(b, h, .06, .058, .066, .03, "gold", L, trims=())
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

def shoe(s, c, mat):
    """But: przekroje od pięty do szpica. Zwraca funkcje kształtu i wag."""
    f = HD["foot_" + c]
    prof = [(.062, .03, .095), (.05, .044, .125), (.01, .049, .135), (-.045, .047, .112), (-.09, .054, .082), (-.135, .057, .062), (-.175, .046, .048), (-.215, .024, .034), (-.238, .004, .02)]
    ys, ws_, hs = (np.array(q) for q in zip(*prof)); ox = lambda y: f[0] + s * (.012 + .10 * max(0, -y) * .35)
    def boot(y, a, g=0.0): w0, h0 = np.interp(-y, -ys, ws_), np.interp(-y, -ys, hs); c_ = math.cos(a); return np.array([ox(y) - np.sign(c_) * abs(c_) ** .75 * (w0 + g), y, .004 + max(0, math.sin(a)) ** .8 * (h0 + g)])
    fw = lambda y: {"foot_" + c: float(np.clip((y + .15) / .05, 0, 1)), "ball_" + c: float(1 - np.clip((y + .15) / .05, 0, 1))}
    surf(lambda u, v: boot(.062 - .3 * v, math.pi * u), 14, 26, mat, lambda u, v: fw(.062 - .3 * v)); surf(lambda u, v: boot(.062 - .3 * v, math.pi * u) * (1, 1, 0) + (0, 0, .002), 6, 20, mat, lambda u, v: fw(.062 - .3 * v), out=-Z)
    return boot, fw

def leg(s, c):
    part("chest"); T, K, A = "thigh_" + c, "calf_" + c, "foot_" + c; t, k, f = HD[T], HD[K], HD[A]
    on = lambda i: V[i, 0] * s > 0
    shell(lambda i: has(i, "thigh") and on(i) and knee + .07 < V[i, 2] < hip - .09 and (NRM[i, 1] < .35), .022, "steel", 8, "gold", .0065)
    # płyta biodrowa
    fn = lambda u, v: np.array([s * (.125 + .085 * math.sin(math.pi * u * .9 + .15) + .012 * v), -.125 + .235 * u, .915 - .2 * v + .02 * math.sin(math.pi * u) * v + .03 * (u - .5) * v])
    w = {T: .7, "pelvis": .3}; surf((lambda u, v: fn(u, v)) if s > 0 else (lambda u, v: fn(1 - u, v)), 12, 6, "dark", w); surf((lambda u, v: fn(1 - u, v) - (s * .007, 0, 0)) if s > 0 else (lambda u, v: fn(u, v) - (s * .007, 0, 0)), 12, 6, "leather", w)
    tube([fn(u, v) for u, v in [(0, q) for q in np.linspace(0, 1, 6)] + [(q, 1) for q in np.linspace(.1, .9, 8)] + [(1, q) for q in np.linspace(1, 0, 6)]], .0065, "gold", w, 6)
    part("boots"); kp = k + (0, -.05, .005); ball(kp, .066, "steel", {T: .4, K: .6}, 16, (.95, .72, 1.15)); tube([kp + (.062 * math.sin(a), -.026, .072 * math.cos(a)) for a in np.linspace(0, 2 * math.pi, 18)[:-1]], .006, "gold", {T: .4, K: .6}, 6, True)
    tube([kp + (0, -.045, .02), kp + (0, -.085, .05)], [.014, .001], "gold", {T: .4, K: .6}, 6); ball(kp + (s * .055, .035, 0), .042, "dark", {T: .4, K: .6}, 12, (.45, 1.1, 1.2))
    shell(lambda i: has(i, "calf") and on(i) and .105 < V[i, 2] < knee - .035, .024, "steel", 8, "gold", .0065, lambda P, N: P - np.outer(.016 * np.exp(-((P[:, 0] - (k[0] + f[0]) / 2) / .018) ** 2) * np.clip(-N[:, 1], 0, 1), Y))
    for z in (.36, .2): r = [i for i in range(len(V)) if BODY[i] and has(i, "calf") and on(i) and abs(V[i, 2] - z) < .02]; cc = V[r].mean(0); e = np.ptp(V[r], 0) / 2; tube([cc + (math.cos(a) * (e[0] + .03), math.sin(a) * (e[1] + .03), 0) for a in np.linspace(0, 2 * math.pi, 20)[:-1]], .01, "leather", K, 5, True)
    boot, fw = shoe(s, c, "leather")     # but z płyt
    for q in range(6):
        y = .012 - q * .04; L_ = .05
        surf(lambda u, v, y=y: boot(y - L_ * v, .16 + (math.pi - .32) * u, .009 - .005 * v + .0015), 14, 3, "steel" if q % 2 == 0 else "dark", lambda u, v, y=y: fw(y - L_ * v), out=Z)
        if q < 5: tube([boot(y - L_, .16 + (math.pi - .32) * u, .0065) for u in np.linspace(0, 1, 15)], .0038, "gold", bone_w(fw(y - L_), 15), 5)

def cape(length=1.0, trim="gold", mat="cloth", lining="lining"):
    """Peleryna; length: jaka część pełnej długości."""
    ks = [np.array([HD["cape%d_%d" % (k, i)] for i in range(CAPE_N)] + [HD["cape%d_end" % k]]) for k in range(4)]
    def fn(u, v, off=0.0):
        t = v * length; w = .225 + .115 * t; q = u * 2 - 1; y = .115 + .06 * t - .07 * q * q * (1 - .5 * t)
        fold = (.03 * math.sin(q * 11 + .5) + .013 * math.sin(q * 23 + t * 2)) * (.35 + t); return np.array([q * w, y + fold + off, 1.405 - 1.28 * t + .025 * q * q * (1 - t) - (.03 * math.sin(q * 9) + .02 * math.sin(q * 31)) * max(0, v - .9) * 5])
    def wt(u, v):
        d = {}; a = np.clip(u * 3, 0, 3); i = int(min(2, a)); fa = a - i; b = np.clip(v * length * CAPE_N - .5, 0, CAPE_N - 1); j = int(min(CAPE_N - 2, b)); fb = b - j
        for x, wx in ((i, 1 - fa), (i + 1, fa)):
            for y, wy in ((j, 1 - fb), (j + 1, fb)): d["cape%d_%d" % (x, y)] = d.get("cape%d_%d" % (x, y), 0) + wx * wy
        return d
    surf(fn, 36, 34, mat, wt, out=Y); surf(lambda u, v: fn(u, v, -.009), 36, 34, lining, wt, out=-Y)
    pts = [(0, v) for v in np.linspace(0, 1, 30)] + [(u, 1) for u in np.linspace(.03, .97, 32)] + [(1, v) for v in np.linspace(1, 0, 30)]
    tube([fn(u, v, -.004) for u, v in pts], .0085, trim, np.array([bone_w(wt(u, v), 1)[0] for u, v in pts]), 6)
    for s in (-1, 1): ball((s * .165, -.075, 1.385), .026, "gold", "spine_03", 12, (1, .6, 1))

def sword():
    part("sword");     o, g, f, p = grip(); side = np.cross(g, f); w = "hand_r"
    at = lambda z, x=0, y=0: o + g * z + f * x + side * y
    tube([at(-.13), at(-.06), at(.02), at(.075)], [.014, .017, .0165, .015], "leather3", w, 10)
    for z in np.linspace(-.12, .06, 9): tube([at(z, math.cos(a) * .0165, math.sin(a) * .0165) for a in np.linspace(0, 2 * math.pi, 11)[:-1]], .003, "metal2", w, 4, True)
    ball(at(-.16), .03, "metal2", w, 12); ball(at(-.16, .024), .013, "ember", w, 8); ball(at(-.16, -.024), .013, "ember", w, 8)
    tube([at(.1 + .055 * abs(x) ** 2.2 * 60 * .06, x) for x in np.linspace(-.15, .15, 15)], [.007 + .011 * abs(t) for t in np.linspace(-1, 1, 15)], "metal2", w, 8); ball(at(.095), .03, "metal2", w, 10, (1, 1, 1)); ball(at(.095, 0, .024), .011, "ember", w, 8); ball(at(.095, 0, -.024), .011, "ember", w, 8)
    # głownia: przekrój romb ze zbroczem
    L = 1.12; vs, fs, ms = [], [], []; n = 26; prof = [(1, 0), (.3, .012), (.13, .007), (-.13, .007), (-.3, .012), (-1, 0), (-.3, -.012), (-.13, -.007), (.13, -.007), (.3, -.012)]
    for i in range(n + 1):
        t = i / n; wd = (.056 - .016 * t + .006 * math.sin(t * 9)) * min(1, ((1 - t) / .13) ** .8 if t > .87 else 1)
        for x, y in prof: vs.append(at(.115 + L * t, x * wd, y * (1 - .5 * t)))
    for i in range(n):
        for k in range(10): a, b = i * 10 + k, i * 10 + (k + 1) % 10; fs.append((a, b, b + 10, a + 10)); ms.append("ember" if k in (2, 7) and .05 < i / n < .66 and i % 5 != 4 else "metal1")
    put(vs, fs, "metal1", w); P_M[-len(fs):] = [MAT.index(m) for m in ms]

def belt_lantern(ax, ay, cy, z):
    c = np.array([ax + .11, cy + .02, z - .13]); w = {"pelvis": .8, "thigh_l": .2}
    tube([(ax + .06, cy + .02, z), c + (0, 0, .1), c + (0, 0, .06)], .005, "dark", w, 5)
    for h, r, m in ((.05, .03, "dark"), (-.045, .034, "dark")): surf(lambda u, v, h=h, r=r: c + (math.cos(6.2832 * u) * r * (1 - .5 * v * (h > 0)), math.sin(6.2832 * u) * r * (1 - .5 * v * (h > 0)), h + .015 * v), 10, 1, m, w, True)
    surf(lambda u, v: c + (math.cos(6.2832 * u) * .023, math.sin(6.2832 * u) * .023, -.035 + .085 * v), 10, 1, "ember", w, True)
    for k in range(5): a = k * 1.2566; tube([c + (.031 * math.cos(a), .031 * math.sin(a), -.04), c + (.029 * math.cos(a), .029 * math.sin(a), .055)], .003, "dark", w, 4)

# ---------- proporcje rysunkowe ----------
## Zmiana kształtu każdej kości: (szerokość, głębokość, długość) dla tułowia, (grubość, długość) dla kończyn. Pancerz zmienia się razem z ciałem.
STYLE = dict(pelvis=(.86, .84, 1), spine_01=(.8, .84, 1), spine_02=(.8, .86, 1), spine_03=(.8, .86, 1), breast=(.8, .86, 1), clavicle=(.84, .84, .9), cape=(.86, .9, 1), tab=(.9, .84, 1.06), neck=(.8, .8, 1), head=(1, 1, 1),
             upperarm=(.74, .98), lowerarm=(.76, .98), hand=(.84, .84), thigh=(.8, 1.07), calf=(.78, 1.12), foot=(.86, .86), ball=(.86, .86))
def stylise(A, WW, rigid=()):
    """Smuklejsza sylwetka, węższe barki i dłuższe nogi. rigid: [(numery wierzchołków, punkt zaczepienia)] rzeczy trzymanych w dłoni, które tylko się przesuwają."""
    old = {n: np.array(q, float) for n, q in HD.items()}; M, N = {}, {}; ends = dict(upperarm="lowerarm", lowerarm="hand", thigh="calf", calf="foot")
    for n in ORDER:
        p = PAR[n]; N[n] = M[p] @ (old[n] - old[p]) + N[p] if p else old[n].copy(); key = next((k for k in STYLE if n.startswith(k)), None)
        if key is None: M[n] = M[p] if n != "string" else np.eye(3); continue      # palce jak dłoń
        q = STYLE[key]
        if key in ends: d = unit(old[ends[key] + n[len(key):]] - old[n]); M[n] = np.eye(3) * q[0] + np.outer(d, d) * (q[1] - q[0])
        else: M[n] = np.diag(q) if len(q) == 3 else np.eye(3) * q[0]
    lift = np.array([0, 0, M["foot_l"][2, 2] * old["foot_l"][2] - N["foot_l"][2]]); B = np.zeros_like(A)
    for n, i in IDX.items():
        k = WW[:, i] > 0
        if k.any(): B[k] += WW[k, i:i + 1] * ((A[k] - old[n]) @ M[n].T + N[n])
    move = lambda n, x: M[n] @ (np.asarray(x) - old[n]) + N[n] + lift
    B += lift; old_grip = {c: grip(c)[0] for c in "lr"}
    for ids, (bone, at) in rigid: at = old_grip[bone[-1]] if at is None else at; B[ids] = A[ids] - at + move(bone, at)
    for ch, n in [("cape%d" % k, CAPE_N) for k in range(4)] + [("tabf", TAB_N), ("tabb", TAB_N)]: HD[ch + "_end"] = move("%s_%d" % (ch, n - 1), old[ch + "_end"])
    for n in ORDER: HD[n] = N[n] + lift
    HD["string"] = old["string"] - old_grip["l"] + move("hand_l", old_grip["l"]); return B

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
    fk("neck_01", p.get("neck", np.eye(3))); fk("head", p.get("head", np.eye(3)) @ rx(-9))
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
        blade = p.get("blade" if c == "r" else "blade_l")
        if blade is not None:
            _, g, fd, _ = grip(c); b = unit(np.array(blade) * m); fk(H, G[L][0].T @ (S @ frame(b, f) @ frame(g, fd).T))
        else: fk(H, p.get("hand_" + c, np.eye(3)))
        cur = p.get("curl_" + c, 62 if blade is not None else 30); g = unit(HD["index_01_" + c] - HD["pinky_01_" + c])
        fd = unit(HD["middle_01_" + c] - HD[H]); inside = -Z if SEX else unit(HD["thumb_02_" + c] - HD["middle_01_" + c]); sg = 1 if np.cross(g, fd) @ inside > 0 else -1
        for q in ("index", "middle", "ring", "pinky"):
            for k, m2 in ((1, 1), (2, 1.15), (3, .7)): fk("%s_0%d_%s" % (q, k, c), rot(g, sg * cur * m2))
        for k in (1, 2, 3): fk("thumb_0%d_%s" % (k, c), rot(unit(np.cross(fd, g)), 0) @ rot(g, sg * cur * .25))
    # cięciwa: przy naciąganiu idzie za prawą dłonią
    R, t = G["hand_l"]; rest = R @ HD["string"] + t; o, _, _, _ = grip("r"); hand = G["hand_r"][0] @ o + G["hand_r"][1]; at_ = rest + (hand - rest) * p.get("draw", 0.0); G["string"] = (R, at_ - R @ HD["string"])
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
        elif isinstance(x, tuple) and k[:5] == "blade": out[k] = tuple(unit(np.array(unit(x)) * (1 - u) + np.array(unit(y)) * u))
        elif isinstance(x, tuple): n = max(len(x), len(y)); z = lambda q: np.array(list(q) + [0] * (n - len(q)), float); v = z(x) * (1 - u) + z(y) * u; out[k] = tuple(v)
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

def sit(t, ride=False):
    """Siedzi na stołku (48 cm) albo w siodle: wtedy nogi obejmują boki konia, a ciało lekko podskakuje."""
    b = math.sin(2 * math.pi * t); i = idle(t); drop = -(HD["thigh_l"][2] - (.52 if not ride else .60))
    arms = dict(arm_l=((.32, -.35, -1), (-.1, -1, -.12 + .02 * b)), arm_r=((.32, -.35, -1), (-.1, -1, -.12 - .02 * b))); body = dict(i, pelvis=rx(-4), spine_01=rx(3 + .8 * b), spine_02=rx(2 + b), spine_03=rx(1), head=rx(4 - b), neck=rx(1), clav_l=np.eye(3), clav_r=np.eye(3), blade=(0, -1, -.2), curl_l=30, **arms)
    if ride: return dict(body, root=(0, 0, drop + .02 * b), foot_l=(-.10, .20, -8, .24, 14), foot_r=(-.10, .20, -8, -.24, -14))
    return dict(body, root=(0, .02, drop + .004 * b), foot_l=(-.40, 0, 0, .02, 8), foot_r=(-.36, 0, 0, -.03, -10))

DASH = lambda: dict(idle(0), root=(0, -.1, -.3), pelvis=rx(26) @ rz(-14), spine_01=rx(16), spine_02=rx(12), spine_03=rx(6), neck=rx(-18), head=rx(-26) @ rz(12), foot_l=(-.5, .06, -6, 0, 0), foot_r=(.62, .16, 52, 0, 0), arm_r=((.6, .85, -.5), (.4, 1, -.42)), blade=(.42, .92, -.1), arm_l=((.5, .55, -.75), (.3, .15, -1)))

def spin_keys():
    """Młynek: miecz wyciągnięty w bok; obrót o 360 stopni dodaje gra."""
    i = idle(0); low = dict(i, root=(0, 0, -.16), spine_01=rx(8), spine_02=rx(5), neck=rx(-4), arm_r=((1, -.25, -.12), (1, -.3, -.08)), blade=(1, -.35, -.05), arm_l=((.9, .3, -.35), (.7, -.2, -.3)), foot_l=(-.2, 0, 0, .1, 12), foot_r=(.2, 0, 8, -.1, -20))
    return [(0, i, "s"), (.1, low, "out"), (.5, low, "l"), (.75, i, "s")]

def cast_keys():
    """Miecz w górę, potem w dół: okrzyki, czary i ciosy w ziemię."""
    i = idle(0)
    up = dict(i, root=(0, .03, -.02), spine_01=rx(-4), spine_02=rx(-6), spine_03=rx(-5), head=rx(-12), arm_r=((.3, -.35, 1), (.12, -.3, 1)), blade=(.05, -.12, 1), arm_l=((.85, .1, -.3), (.8, -.6, .3)), foot_l=(-.2, 0, 0, .05, 10))
    down = dict(i, root=(0, -.12, -.3), pelvis=rx(10), spine_01=rx(16), spine_02=rx(14), spine_03=rx(6), head=rx(-22), arm_r=((.15, -1, -.45), (-.1, -.9, -.6)), blade=(-.05, -.6, -1), arm_l=((.7, .4, -.6), (.4, -.4, -.7)), foot_l=(-.48, 0, 0, .05, 0), foot_r=(.4, .06, 34, -.04, -24))
    return [(0, i, "s"), (.2, up, "out"), (.3, up, "l"), (.4, down, "in"), (.56, down, "l"), (.85, i, "s")]

def death_keys():
    i = idle(0)
    knee = dict(i, root=(0, -.05, -.42), pelvis=rx(4), spine_01=rx(14), spine_02=rx(14), spine_03=rx(8), neck=rx(10), head=rx(18), arm_r=((.3, -.2, -1), (.3, -.5, -.8)), blade=(.3, -.9, -.3), arm_l=((.3, -.1, -1), (.2, -.5, -.8)), foot_l=(-.12, .02, 10, .05, 8), foot_r=(.42, .1, 62, -.05, -10))
    end = dict(knee, root=(0, -.08, -.5), spine_01=rx(20), spine_02=rx(20), spine_03=rx(12), neck=rx(18), head=rx(24), blade=(.5, -.8, -.45), arm_l=((.25, -.25, -1), (.1, -.35, -.9)))
    return [(0, i, "s"), (.4, knee, "in"), (.6, knee, "l"), (1.1, end, "s"), (1.3, end, "l")]

def staff_hold(p, k=0.0, tilt=.06):
    """Kostur pionowo w prawej dłoni; k: wahnięcie przy kroku."""
    return dict(p, arm_r=((.5, -.12 - .1 * k, -1), (.3, -1, -.12 + .1 * k)), blade=(.04, -tilt - .05 * k, 1))

def staff_keys():
    i = staff_hold(idle(0))
    wind = dict(i, root=(0, .06, -.05), pelvis=rz(-22), spine_01=rz(-10), spine_02=rz(-10) @ rx(-4), spine_03=rz(-8), head=rz(40), foot_l=(-.26, 0, 0, .04, 5), foot_r=(.2, 0, 6, -.06, -40), arm_r=((.7, .35, -.3), (.35, -.35, .9)), blade=(.1, .35, 1), arm_l=((.5, -.9, -.2), (-.1, -1, .2)))
    hit = dict(i, root=(0, -.14, -.12), pelvis=rz(12) @ rx(5), spine_01=rz(10) @ rx(6), spine_02=rz(10) @ rx(5), spine_03=rz(8), head=rz(-24) @ rx(-8), foot_l=(-.42, 0, 0, .04, 0), foot_r=(.3, .04, 24, -.04, -30), arm_r=((-.05, -1, -.25), (0, -1, .1)), blade=(-.05, -1, .55), arm_l=((.9, .3, -.4), (.8, -.2, -.3)))
    return [(0, i, "s"), (.14, wind, "out"), (.22, hit, "in"), (.36, hit, "l"), (.65, i, "s")]

def staff_cast_keys():
    i = staff_hold(idle(0))
    up = dict(i, root=(0, .03, .0), spine_01=rx(-5), spine_02=rx(-7), spine_03=rx(-6), head=rx(-14), arm_r=((.35, -.5, .75), (.1, -.35, 1)), blade=(.05, -.1, 1), arm_l=((.8, -.35, .7), (.35, -.4, 1)), foot_l=(-.2, 0, 0, .05, 10), curl_l=8)
    down = dict(i, root=(0, -.08, -.2), pelvis=rx(6), spine_01=rx(10), spine_02=rx(10), head=rx(-14), arm_r=((.3, -.7, -.7), (.05, -1, -.2)), blade=(.0, -.12, 1), arm_l=((.6, -.8, -.3), (.1, -1, .1)), foot_l=(-.42, 0, 0, .05, 0), foot_r=(.3, .05, 28, -.04, -24), curl_l=8)
    return [(0, i, "s"), (.2, up, "out"), (.32, up, "l"), (.42, down, "in"), (.58, down, "l"), (.85, i, "s")]

def bow_hold(p, k=0.0):
    """Łuk w lewej dłoni, opuszczony i lekko pochylony; prawa ręka wolna."""
    q = dict(p, arm_l=((.42, -.05 - .16 * k, -1), (.2, -.62 - .1 * k, -.8)), blade_l=(.12, -.62, .8), arm_r=((.34, .05 - .3 * k, -1), (.14, -.42 - .28 * k, -1)), curl_r=34); q.pop("blade", None); return q

def bow_keys(up=0.0):
    """Naciągnięcie i strzał; up: o ile stopni wyżej celuje."""
    i = bow_hold(idle(0)); tw = 34; e = math.sin(math.radians(up)); yaw = math.radians(tw + 3 * 12)
    fwd = (math.sin(yaw), -math.cos(yaw), e * 1.3); base = dict(i, root=(0, 0, -.06), pelvis=rz(-tw), spine_01=rz(-12), spine_02=rz(-12), spine_03=rz(-12) @ rx(-up * .1), neck=rz(26), head=rz(38) @ rx(-up * .5), foot_l=(-.26, 0, 0, .02, -6), foot_r=(.2, 0, 0, -.04, -70), arm_l=(fwd, fwd), blade_l=(0, .1, 1), curl_r=58)
    nock = dict(base, arm_r=((.35, -.8, -.25), (-.55, -.85, .25 + e)), draw=1.0); full = dict(base, arm_r=((.95, .3, .12 + e * .1), (-.93, -.42, .16 + e * .25)), draw=1.0, root=(0, .03, -.07)); loose = dict(full, arm_r=((.9, .55, .05), (-.35, .5, .3)), draw=0.0, curl_r=20)
    return i, nock, full, loose

def bow_shot(t, up=0.0, slow=1.0):
    i, nock, full, loose = bow_keys(up); t /= slow
    p = keyed(t, [(0, i, "s"), (.12, nock, "s"), (.26, full, "out"), (.3, full, "l"), (.34, loose, "out"), (.44, loose, "l"), (.7, i, "s")])
    p["draw"] = 0.0 if t < .1 or t > .3 else min(1.0, (t - .1) / .02); return p

def clips():
    a, a2 = attack_keys(); i = idle(0); d = DASH(); r0 = gait(0, True)
    dk = [(0, i, "s"), (.1, d, "out"), (.24, lerp_pose(d, r0, .15), "l"), (.4, r0, "s")]
    return dict(idle=(3.2, True, 1.2, idle), sit=(3.2, True, 1.0, sit), ride=(.6, True, 5.0, lambda t: sit(t, True)), walk=(1.0, True, 5.0, lambda t: gait(t, False)), run=(.66, True, 17.0, lambda t: gait(t, True)),
                attack=(.7, False, 3, lambda t: keyed(t * .7, a)), attack2=(.7, False, 3, lambda t: keyed(t * .7, a2)), dash=(.4, False, 34, lambda t: keyed(t * .4, dk)),
                spin=(.75, False, 14, lambda t: keyed(t * .75, spin_keys())), cast=(.85, False, 3, lambda t: keyed(t * .85, cast_keys())), death=(1.3, False, 1, lambda t: keyed(t * 1.3, death_keys())),
                staff_idle=(3.2, True, 1.2, lambda t: staff_hold(idle(t))), staff_walk=(1.0, True, 5.0, lambda t: staff_hold(gait(t, False), math.cos(2 * math.pi * t))), staff_run=(.66, True, 17.0, lambda t: staff_hold(gait(t, True), math.cos(2 * math.pi * t), .75)),
                staff_attack=(.65, False, 3, lambda t: keyed(t * .65, staff_keys())), staff_cast=(.85, False, 3, lambda t: keyed(t * .85, staff_cast_keys())),
                bow_idle=(3.2, True, 1.2, lambda t: bow_hold(idle(t))), bow_walk=(1.0, True, 5.0, lambda t: bow_hold(gait(t, False), math.cos(2 * math.pi * t))), bow_run=(.66, True, 17.0, lambda t: bow_hold(gait(t, True), math.cos(2 * math.pi * t))),
                bow_attack=(.7, False, 3, lambda t: bow_shot(t * .7)), bow_cast=(.85, False, 3, lambda t: bow_shot(t * .85, 55, 1.21)))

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

