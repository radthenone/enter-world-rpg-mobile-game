"""Budowanie siatek: fazowane bryły z UV w metrach, zbierane w kilka obiektów według materiału."""
import math, random
import numpy as np
import bpy
from mathutils import Matrix, Vector

# rozmiar kafelka tekstury w metrach
TILE = dict(stone=2.2, ashlar=2.6, plaster=3.6, plank=1.5, floor=1.5, beam=1.0, rock=1.6, slate=0.9, iron=0.7,
            bark=0.9, cloth=0.8, dirt=4.0, glass=0.9, cobble=3.0)

def R3(rot):
    return np.array(Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X"))

class Geo:
    def __init__(s, seed=1):
        s.parts = {}; s.obj = "town"; s.rng = random.Random(seed); s.tint = None
        s.M = np.eye(3); s.T = np.zeros(3)   # wspólne przesunięcie dla brył złożonych

    def place(s, at=(0, 0, 0), rz=0.0):
        s.T = np.array(at, float); s.M = R3((0, 0, rz)); return s

    def add(s, mat, V, N, UV, F, tint=None):
        """F: listy indeksów (trójkąty lub czworokąty) przeciwnie do ruchu zegara."""
        V = np.asarray(V, float) @ s.M.T + s.T; N = np.asarray(N, float) @ s.M.T
        if tint is None: tint = s.tint if s.tint is not None else s.rng.uniform(0.3, 0.7)
        obj = s.obj
        if obj == "town":       # kawałki po 14 m: mniej rysowania i osobne lampy dla każdego
            c = V.mean(0); obj = "town_%d_%d" % (math.floor(c[0] / 14 + 2), math.floor(c[1] / 14 + 2))
        p = s.parts.setdefault((obj, mat), dict(V=[], N=[], UV=[], F=[], C=[], n=0))
        base = mat.split(".")[0]; k = 1 / TILE.get(base, 1.0)
        p["V"].append(V); p["N"].append(N); p["UV"].append(np.asarray(UV, float) * k)
        p["C"].append(np.broadcast_to(np.asarray(tint, float), (len(V),)))
        o = p["n"]; p["F"] += [tuple(i + o for i in f) for f in F]; p["n"] += len(V)

    def box(s, c, size, mat, rot=(0, 0, 0), bevel=0.02, sub=0.55, tint=None, upright=False):
        h = np.array(size, float) / 2; b = min(bevel, h.min() * 0.45)
        n = [max(1, math.ceil(2 * x / sub)) for x in h]
        R = R3(rot); c = np.array(c, float)
        L = int(np.argmax(h)) if not upright else 2
        off = np.array([s.rng.uniform(0, 7), s.rng.uniform(0, 7)])
        V, N, UV, F, idx = [], [], [], [], {}
        for k in range(3):
            i, j = [a for a in range(3) if a != k]
            for sg in (-1, 1):
                for a in range(n[i] + 1):
                    for d in range(n[j] + 1):
                        p = np.zeros(3); p[k] = sg * h[k]
                        p[i] = -h[i] + b + (2 * (h[i] - b)) * a / n[i]; p[j] = -h[j] + b + (2 * (h[j] - b)) * d / n[j]
                        q = np.zeros(3); q[k] = sg
                        idx[k, sg, a, d] = len(V); V.append(p); N.append(q)
                        if s.wall_uv: w = R @ p + c; UV.append((w[0] + w[1], w[2]) if k != 2 else (w[0], w[1]))
                        elif k == L: UV.append(off + (p[i], p[j]))
                        else:
                            o = i if j == L else j
                            UV.append(off + (p[L], p[o] + (k * 0.37)))
                for a in range(n[i]):
                    for d in range(n[j]):
                        F.append((idx[k, sg, a, d], idx[k, sg, a + 1, d], idx[k, sg, a + 1, d + 1], idx[k, sg, a, d + 1]))
        if b > 0:
            for j in range(3):          # fazy wzdłuż osi j
                k, i = [a for a in range(3) if a != j]
                for sk in (-1, 1):
                    for si in (-1, 1):
                        for d in range(n[j]):
                            def g(face, side_axis, sgf, sgo, dd):
                                axes = [a for a in range(3) if a != face]
                                e = {side_axis: (0 if sgo < 0 else n[side_axis]), j: dd}
                                return idx[face, sgf, e[axes[0]], e[axes[1]]]
                            F.append((g(k, i, sk, si, d), g(k, i, sk, si, d + 1), g(i, k, si, sk, d + 1), g(i, k, si, sk, d)))
            for sx in (-1, 1):
                for sy in (-1, 1):
                    for sz in (-1, 1):
                        e = [0 if q < 0 else m for q, m in zip((sx, sy, sz), n)]
                        F.append((idx[0, sx, e[1], e[2]], idx[1, sy, e[0], e[2]], idx[2, sz, e[0], e[1]]))
        V = np.array(V); N = np.array(N); F2 = []
        for f in F:
            nn = np.cross(V[f[1]] - V[f[0]], V[f[2]] - V[f[0]])
            F2.append(f if nn @ V[list(f)].mean(0) > 0 or (b == 0 and nn @ N[f[0]] > 0) else f[::-1])
        s.add(mat, V @ R.T + c, N @ R.T, UV, F2, tint)
    wall_uv = False

    def wall(s, c, size, mat, **k):
        """Bryła z teksturą w układzie świata, żeby mur biegł równo przez kilka brył."""
        s.wall_uv = True; k.setdefault("tint", 0.5); s.box(c, size, mat, **k); s.wall_uv = False

    def beam(s, a, b, w, mat, h=None, **k):
        a, b = Vector(a), Vector(b); d = b - a; e = d.to_track_quat("X", "Z").to_euler()
        s.box((a + b) / 2, (d.length, w, h or w), mat, (e.x, e.y, e.z), **k)

    def poly(s, pts, mat, uv=None, tint=None, sub=None):
        """Płaski wielokąt."""
        P = np.array(pts, float); n = np.cross(P[1] - P[0], P[2] - P[0]); n /= np.linalg.norm(n)
        if uv is None:
            u = np.array([1.0, 0, 0]) if abs(n[0]) < 0.8 else np.array([0, 1.0, 0]); u -= n * (n @ u); u /= np.linalg.norm(u)
            uv = np.stack([P @ u, P @ np.cross(n, u)], 1)
        s.add(mat, P, np.repeat(n[None], len(P), 0), uv, [tuple(range(len(P)))], tint)

    def grid(s, fn, nu, nv, mat, uv, tint=None, close=False, flip=False, normals=None):
        """Powierzchnia fn(u, v) na siatce 0..1, normalne liczone z siatki."""
        P = np.array([[fn(i / nu, j / nv) for j in range(nv + 1)] for i in range(nu + 1)], float)
        if normals is None:
            du = np.empty_like(P); dv = np.empty_like(P)
            du[1:-1] = P[2:] - P[:-2]; du[0] = P[1] - P[0]; du[-1] = P[-1] - P[-2]
            if close: du[0] = du[-1] = P[1] - P[-2]
            dv[:, 1:-1] = P[:, 2:] - P[:, :-2]; dv[:, 0] = P[:, 1] - P[:, 0]; dv[:, -1] = P[:, -1] - P[:, -2]
            N = np.cross(du, dv)
            l = np.linalg.norm(N, axis=-1, keepdims=True); l[l < 1e-9] = 1; N /= l
        if flip: N = -N
        UV = np.array([[uv(i / nu, j / nv) for j in range(nv + 1)] for i in range(nu + 1)], float)
        w = nv + 1; F = []
        for i in range(nu):
            for j in range(nv):
                q = (i * w + j, (i + 1) * w + j, (i + 1) * w + j + 1, i * w + j + 1)
                F.append(q[::-1] if flip else q)
        s.add(mat, P.reshape(-1, 3), N.reshape(-1, 3), UV.reshape(-1, 2), F, tint)

    def lathe(s, c, prof, mat, n=16, tint=None, rot=(0, 0, 0), sharp=True):
        """prof: [(promień, wysokość)...] od dołu; sharp rozdziela normalne na załamaniach."""
        R = R3(rot); c = np.array(c, float); segs = [prof] if not sharp else [prof[i:i + 2] for i in range(len(prof) - 1)]
        z0 = s.rng.uniform(0, 5)
        for pr in segs:
            m = len(pr) - 1
            r = max(max(p[0] for p in pr), 0.05)
            def fn(u, v):
                k = min(int(round(v * m)), m); a = 2 * math.pi * u
                return R @ np.array([math.cos(a) * pr[k][0], math.sin(a) * pr[k][0], pr[k][1]]) + c
            def uv(u, v):
                k = min(int(round(v * m)), m)
                return (z0 + pr[k][1] + (r - pr[k][0]), u * 2 * math.pi * r) if mat.split(".")[0] in ("bark", "beam", "plank") else (u * 2 * math.pi * r, z0 + pr[k][1] + (r - pr[k][0]))
            s.grid(fn, n, m, mat, uv, tint if tint is not None else 0.5, close=True)

    def tube(s, pts, rad, mat, n=8, tint=None, cap=True):
        """Rura wzdłuż łamanej; rad: liczba albo lista promieni."""
        P = [np.array(p, float) for p in pts]; m = len(P)
        rad = [rad] * m if np.isscalar(rad) else rad
        T = [(P[min(i + 1, m - 1)] - P[max(i - 1, 0)]) for i in range(m)]; T = [t / (np.linalg.norm(t) + 1e-9) for t in T]
        a = np.array([0, 0, 1.0]) if abs(T[0][2]) < 0.9 else np.array([1.0, 0, 0]); rings = []
        for t in T:
            a = a - t * (a @ t); a /= np.linalg.norm(a); rings.append((a, np.cross(t, a)))
        ln = np.concatenate([[0], np.cumsum([np.linalg.norm(P[i + 1] - P[i]) for i in range(m - 1)])])
        off = s.rng.uniform(0, 5)
        V, N, UV, F = [], [], [], []
        for i in range(m):
            for k in range(n + 1):
                q = 2 * math.pi * k / n; d = rings[i][0] * math.cos(q) + rings[i][1] * math.sin(q)
                V.append(P[i] + d * rad[i]); N.append(d); UV.append((off + ln[i], k / n * 2 * math.pi * max(max(rad), 0.03)))
        w = n + 1
        F = [(i * w + k, i * w + k + 1, (i + 1) * w + k + 1, (i + 1) * w + k) for i in range(m - 1) for k in range(n)]
        nn = np.cross(V[F[0][1]] - V[F[0][0]], V[F[0][2]] - V[F[0][0]])
        if nn @ N[0] < 0: F = [f[::-1] for f in F]
        s.add(mat, V, N, UV, F, tint)
        if cap:
            for i, sg in ((0, -1), (m - 1, 1)):
                if rad[i] > 0.012:
                    ring = [P[i] + (rings[i][0] * math.cos(q) + rings[i][1] * math.sin(q)) * rad[i] for q in np.linspace(0, 2 * math.pi, n, endpoint=False)]
                    if np.cross(ring[1] - ring[0], ring[2] - ring[0]) @ (T[i] * sg) < 0: ring = ring[::-1]
                    s.poly(ring, mat, tint=tint)

    def ball(s, c, r, mat, n=10, scale=(1, 1, 1), jitter=0.0, tint=None):
        c = np.array(c, float); q = s.rng.uniform(0, 9)
        def k(a, b): return 1 + jitter * (math.sin(a * 2 + q) * math.cos(b * 3 + q) + 0.6 * math.sin(a * 5 + q * 2) * math.sin(b * 4 + q))
        def fn(u, v):
            a, b = 2 * math.pi * (u % 1.0), math.pi * (v - 0.5)
            return c + np.array([math.cos(a) * math.cos(b) * scale[0], math.sin(a) * math.cos(b) * scale[1], math.sin(b) * scale[2]]) * r * (k(a, b) if abs(v - .5) < .499 else 1)
        s.grid(fn, n, max(4, n * 2 // 3), mat, lambda u, v: (u * 6.28 * r + q, v * 3.14 * r), tint, close=True)

    def build(s):
        """Tworzy obiekty bpy; zwraca słownik nazwa -> obiekt."""
        out = {}
        for name in sorted({o for o, _ in s.parts}):
            V, N, UV, C, F, mi, mats, n = [], [], [], [], [], [], [], 0
            for (o, mat), p in s.parts.items():
                if o != name: continue
                V += p["V"]; N += p["N"]; UV += p["UV"]; C += p["C"]
                F += [tuple(i + n for i in f) for f in p["F"]]; mi += [len(mats)] * len(p["F"]); mats.append(mat); n += p["n"]
            V, N, UV, C = (np.concatenate(a) for a in (V, N, UV, C))
            me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F); me.update()
            for m in mats: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
            me.polygons.foreach_set("material_index", mi); me.polygons.foreach_set("use_smooth", [True] * len(F))
            vi = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", vi)
            me.uv_layers.new(name="UVMap").data.foreach_set("uv", UV[vi].astype(np.float32).ravel())
            me.normals_split_custom_set_from_vertices(N.tolist())
            a = me.color_attributes.new("light", "FLOAT_COLOR", "POINT")
            me.color_attributes.active_color = a
            ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
            ob["tint"] = 0; out[name] = (ob, C)
        return out
