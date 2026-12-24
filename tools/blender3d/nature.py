"""Rysunkowa przyroda do rozsiewania w grze (MultiMesh): drzewa, krzaki, trawa, kwiaty, głazy i grzyby.

Użycie: python nature.py KATALOG_MODELI
Bez tekstur: kolor wierzchołka to barwa, a jego alfa to siła kołysania na wietrze. Materiał „leaf” lub „solid”.
"""
import math, os, random, sys
import numpy as np
import bpy, bmesh

OUT = sys.argv[1]
unit = lambda v: np.asarray(v, float) / (np.linalg.norm(v) + 1e-12)
def rgb(h): return np.array([((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5)])
def ico(sub):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1); r = np.array([v.co for v in bm.verts]), [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return r

class Mesh:
    def __init__(s): s.V, s.N, s.C, s.F, s.M = [], [], [], [], []
    def add(s, V, N, C, sway, F, mat="solid"):
        o = sum(len(v) for v in s.V); n = len(V); s.V.append(np.asarray(V, float)); s.N.append(np.asarray(N, float)); s.C.append(np.concatenate([np.broadcast_to(C, (n, 3)), np.broadcast_to(np.asarray(sway, float).reshape(-1, 1), (n, 1))], 1))
        s.F += [tuple(i + o for i in f) for f in F]; s.M += [0 if mat == "solid" else 1] * len(F)
    def tube(s, pts, rad, color, n=7, sway=0.0):
        P = np.array(pts, float); m = len(P); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); a = np.cross(T[0], (0, 0, 1) if abs(T[0][2]) < .9 else (1, 0, 0)); V, N = [], []
        for i in range(m):
            a = unit(a - T[i] * (a @ T[i])); b = np.cross(T[i], a)
            for k in range(n): q = 2 * math.pi * k / n; d = a * math.cos(q) + b * math.sin(q); V.append(P[i] + d * rad[i]); N.append(d)
        F = [(i * n + k, i * n + (k + 1) % n, (i + 1) * n + (k + 1) % n, (i + 1) * n + k) for i in range(m - 1) for k in range(n)]; v = np.array(V); f = F[0]
        if np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]]) @ N[0] < 0: F = [f[::-1] for f in F]
        s.add(V, N, color, np.repeat(np.broadcast_to(sway, (m,)), n), F)
    def puff(s, c, r, light, dark, rng, sub=2, leaves=46, flat=.86, sway=.5, z0=None, z1=None):
        """Kępa liści: pofalowana kula z wystającymi listkami, ciemniejsza od spodu."""
        P, F = ico(sub); q = rng.uniform(0, 9); c = np.array(c, float); bump = 1 + .07 * np.sin(P[:, 0] * 6 + q) * np.sin(P[:, 1] * 5 + q * 2) + .06 * np.sin(P[:, 2] * 7 + q); V = P * bump[:, None] * r * (1, 1, flat) + c
        z0 = c[2] - r if z0 is None else z0; z1 = c[2] + r if z1 is None else z1; tone = lambda z: np.clip((z - z0) / (z1 - z0), 0, 1)[:, None]; col = lambda V_: dark + (light - dark) * np.floor(tone(V_[:, 2]) * 3.99) / 3
        s.add(V, P, col(V), sway, F, "leaf"); lv, ln, lc, lf = [], [], [], []
        for k in range(leaves):
            d = unit([rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(.25, .8)]); p = c + d * r * (1, 1, flat) * 1.0; t = unit(np.cross(d, unit([rng.gauss(0, 1) for _ in range(3)]))); b = np.cross(d, t); L = r * rng.uniform(.2, .34); o = len(lv)
            for e in (p - t * L * .5 - d * .03, p + b * L * .3 + d * L * .3, p + t * L * .9 + d * L * .35, p - b * L * .3 + d * L * .3): lv.append(e); ln.append(d)
            lf += [(o, o + 1, o + 2, o + 3)]
        if lv: s.add(lv, ln, col(np.array(lv)) * 1.12, sway * 1.2, lf, "leaf")
    def build(s, name):
        me = bpy.data.meshes.new(name); V, N, C = (np.concatenate(q) for q in (s.V, s.N, s.C)); me.from_pydata(V.tolist(), [], s.F); me.update(); used = sorted(set(s.M))
        for k in used: m = ("solid", "leaf")[k]; me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", [used.index(k) for k in s.M]); me.polygons.foreach_set("use_smooth", [True] * len(s.F)); me.normals_split_custom_set_from_vertices((N / np.linalg.norm(N, axis=1, keepdims=True)).tolist())
        a = me.color_attributes.new("c", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", C.astype(np.float32).ravel()); me.color_attributes.active_color = a; bpy.context.scene.collection.objects.link(bpy.data.objects.new(name, me)); print(name, sum(len(f) - 2 for f in s.F), "trójkątów")

BARK, BARK2, WHITE = rgb("#8a5c3c"), rgb("#5b4a63"), rgb("#efe8dc")
def leafy(name, h, blobs, light, dark, bark, seed, r=.17):
    g = random.Random(seed); m = Mesh(); light, dark = rgb(light), rgb(dark); lean = g.uniform(-.2, .2); top = np.array([lean, g.uniform(-.15, .15), h]); m.tube([(0, 0, -.1), (0, 0, .25), top * .45 + (.05, 0, 0), top], [r * 1.7, r * 1.05, r * .85, r * .5], bark, 8)
    for k in range(5): a = k * 1.257 + g.uniform(-.3, .3); m.tube([(0, 0, .3), (math.cos(a) * r * 1.5, math.sin(a) * r * 1.5, .1), (math.cos(a) * r * 3, math.sin(a) * r * 3, -.05)], [r * .6, r * .5, .02], bark, 5)
    zs = [b[2] - b[3] for b in blobs] + [b[2] + b[3] for b in blobs]
    for x, y, z, q in blobs: m.tube([top * .7, (x * .6, y * .6, z - q * .3)], [r * .5, r * .3], bark, 5); m.puff((x, y, z), q, light, dark, g, z0=min(zs), z1=max(zs) * .95)
    m.build(name)
def spruce(name, light, dark, bark, seed):
    g = random.Random(seed); m = Mesh(); light, dark = rgb(light), rgb(dark); m.tube([(0, 0, -.1), (0, 0, .4), (0, 0, 4.6)], [.26, .17, .04], bark, 7); tiers = 5
    for k in range(tiers):
        t = k / (tiers - 1); z = .75 + 3.7 * t; R = 1.5 * (1 - t) ** .85 + .38; H = 1.55 - .45 * t; n = 14; V, N, C = [], [], []; F = []
        for i in range(n * 2):
            a = math.pi * i / n + k * .4; pt = 1.0 if i % 2 == 0 else .74; rad = R * pt * g.uniform(.94, 1.06); V.append((math.cos(a) * rad, math.sin(a) * rad, z - (.16 if i % 2 == 0 else 0))); N.append((math.cos(a), math.sin(a), .25)); C.append(dark + (light - dark) * (.55 + .45 * t))
        for i in range(n * 2): a = math.pi * i / n + k * .4; V.append((math.cos(a) * R * .48, math.sin(a) * R * .48, z + H * .5)); N.append((math.cos(a), math.sin(a), .5)); C.append(dark + (light - dark) * (.25 + .4 * t))
        V.append((0, 0, z + H)); N.append((0, 0, 1)); C.append(light); w = n * 2; F = [(i, (i + 1) % w, w + (i + 1) % w, w + i) for i in range(w)] + [(w + i, w + (i + 1) % w, 2 * w) for i in range(w)] + [(i, (i + 1) % w, 2 * w)[::-1] for i in ()]
        m.add(V, N, np.array(C), [.25 + .5 * t] * len(V), F, "leaf")
    m.build(name)
def dead(name, h, seed):
    g = random.Random(seed); m = Mesh()
    def grow(p, d, l, rad, lvl):
        pts, rs = [p], [rad]
        for i in range(3): d = unit(d + np.array([g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(-.3, .6)]) * .34); p = p + d * l / 3; pts.append(p); rs.append(rad * (1 - .2 * (i + 1)))
        if lvl == 2: rs[-1] = .01
        m.tube(pts, rs, BARK2 * (1 - .12 * lvl), 7 - 2 * lvl, .08 * lvl)
        if lvl < 2:
            for k in range(3): a = g.uniform(0, 6.3); q = g.choice((1, 2, 3)) if k else 3; grow(pts[q], unit(d * .7 + np.array([math.cos(a), math.sin(a), g.uniform(-.1, .5)]) * .9), l * g.uniform(.6, .8), rs[q] * .7, lvl + 1)
    grow(np.array([0, 0, -.1]), np.array([.08, .05, 1.]), h * .46, h * .055, 0)
    for k in range(5): a = k * 1.26; R = h * .05; m.tube([(0, 0, .5), (math.cos(a) * R * 1.6, math.sin(a) * R * 1.6, .2), (math.cos(a) * R * 4.5, math.sin(a) * R * 4.5, -.05)], [R * .8, R * .5, .02], BARK2, 5)
    m.build(name)
def blades(m, n, h, w, spread, low, high, g, lean=.35):
    for k in range(n):
        a = g.uniform(0, 6.283); d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-d[1], d[0], 0]); p = d * spread * g.random() ** .6; q = h * g.uniform(.6, 1.1); b = d * q * lean * g.uniform(.4, 1.3); V = [p - s * w, p + s * w, p + b * .35 + s * w * .75 + (0, 0, q * .55), p + b * .35 - s * w * .75 + (0, 0, q * .55), p + b + (0, 0, q)]
        m.add(V, [(0, 0, 1)] * 5, np.array([low, low, (low + high) / 2, (low + high) / 2, high]), [0, 0, .5, .5, 1], [(0, 1, 2, 3), (3, 2, 4)], "leaf")
def grass(name, low, high, seed): m = Mesh(); blades(m, 13, .36, .032, .22, rgb(low), rgb(high), random.Random(seed)); m.build(name)
def flower(name, petal, heart, seed):
    g = random.Random(seed); m = Mesh(); blades(m, 6, .26, .026, .16, rgb("#5fa63d"), rgb("#9bd35c"), g)
    for k in range(4):
        a = g.uniform(0, 6.283); p = np.array([math.cos(a), math.sin(a), 0]) * g.uniform(.03, .24); h = g.uniform(.24, .4); t = p * 1.25 + (0, 0, h); m.tube([p, t], [.008, .007], rgb("#5fa63d"), 3, [0, .9]); r = g.uniform(.055, .075)
        for j in range(5): q = j * 1.2566 + a; d = np.array([math.cos(q), math.sin(q), .25]); s = np.array([-math.sin(q), math.cos(q), 0]); m.add([t, t + d * r * .7 + s * r * .5, t + d * r * 1.35, t + d * r * .7 - s * r * .5], [(0, 0, 1)] * 4, rgb(petal), .9, [(0, 1, 2, 3)], "leaf")
        P, F = ico(1); m.add(P * .024 + t + (0, 0, .012), P, rgb(heart), .9, F)
    m.build(name)
def fern(name):
    g = random.Random(4); m = Mesh(); lo, hi = rgb("#3f8a45"), rgb("#7cc65a")
    for k in range(8):
        a = k * .785 + g.uniform(-.2, .2); d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-d[1], d[0], 0]); L = g.uniform(.5, .7); P = [d * L * t + np.array([0, 0, L * (.9 * t - .75 * t * t)]) for t in np.linspace(0, 1, 6)]; W = [.02, .1, .12, .1, .06, .004]; V = [p + s * w * e + (0, 0, -.25 * w) * np.array(abs(e)) for p, w in zip(P, W) for e in (-1, 0, 1)]
        m.add(V, [(0, 0, 1)] * 18, np.array([lo + (hi - lo) * i / 5 for i in range(6) for _ in range(3)]), [i / 5 for i in range(6) for _ in range(3)], [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(5) for j in range(2)], "leaf")
    m.build(name)
def rock(name, r0, seed, flat, color="#b9b4c4"):
    g = random.Random(seed); P, F = ico(3)
    for _ in range(12): n = unit([g.gauss(0, 1) for _ in range(3)]); P = P - np.outer(np.clip(P @ n - g.uniform(.6, .85), 0, None), n)
    P = P * (g.uniform(.9, 1.3), g.uniform(.8, 1.1), flat) * r0 + (0, 0, r0 * .22); m = Mesh(); me = bpy.data.meshes.new("t"); me.from_pydata(P.tolist(), [], F); o = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(o); d = o.modifiers.new("d", "DECIMATE"); d.ratio = .09; bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    for f in e.polygons: V = np.array([e.vertices[i].co for i in f.vertices]); n = np.array(f.normal); c = rgb(color) if n[2] < .72 else rgb("#8cc25a") * .6 + rgb(color) * .4; m.add(V, [n] * len(V), c * g.uniform(.92, 1.05), 0, [tuple(range(len(V)))])
    bpy.data.objects.remove(o); m.build(name)
def bush(name): g = random.Random(9); m = Mesh(); [m.puff(p, q, rgb("#8fd158"), rgb("#3c8a4a"), g, 2, 30, .8, .4, 0, 1.0) for p, q in (((0, 0, .38), .5), ((.42, .1, .28), .36), ((-.36, .2, .3), .38), ((.05, -.38, .26), .34))]; m.build(name)
def stump(name):
    m = Mesh(); m.tube([(0, 0, -.1), (0, 0, .12), (.01, 0, .3), (.02, .01, .5)], [.42, .31, .27, .28], BARK, 10); a = np.linspace(0, 2 * math.pi, 11)[:-1]
    for r, z, c in ((.28, .5, "#e8c691"), (.19, .503, "#d0a468"), (.15, .506, "#e8c691"), (.07, .509, "#d0a468")): m.add([(.02 + r * math.cos(q), .01 + r * math.sin(q), z) for q in a], [(0, 0, 1)] * 10, rgb(c), 0, [tuple(range(10))])
    for k in range(5): q = k * 1.3; m.tube([(.2 * math.cos(q), .2 * math.sin(q), .16), (.5 * math.cos(q), .5 * math.sin(q), .06), (.85 * math.cos(q + .2), .85 * math.sin(q + .2), -.05)], [.12, .08, .03], BARK, 5)
    m.build(name)
def mushroom(name):
    g = random.Random(6); m = Mesh()
    for k in range(4):
        a = k * 1.7; p = np.array([math.cos(a), math.sin(a), 0]) * (.05 + .06 * k); h = g.uniform(.14, .32); r = h * g.uniform(.42, .55); m.tube([p, p + (.01, 0, h)], [r * .24, r * .18], rgb("#d8d2f0"), 6); n = 10; V, N, C, F = [], [], [], []
        for j, (q, z) in enumerate(((1, -.12), (.86, .3), (.5, .58), (0, .7))):
            for i in range(n): b = 6.2832 * i / n; V.append(p + (.01 + math.cos(b) * r * q, math.sin(b) * r * q, h + z * r)); N.append((math.cos(b) * q, math.sin(b) * q, .3 + z)); C.append(rgb("#7ff0e4" if j else "#4fb7d8") * (1.5 if j else 1.2))
        F = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(3) for i in range(n)]; m.add(V, N, np.array(C), 0, F)
    m.build(name)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True)
    leafy("oak_a", 2.7, [(0, 0, 3.7, 1.25), (1.05, .2, 3.05, .95), (-.95, .35, 3.1, .95), (.1, -1.0, 3.0, .95), (-.1, .95, 3.2, .9)], "#a6dd5c", "#3b8f4c", BARK, 1)
    leafy("oak_b", 2.4, [(0, 0, 3.1, 1.2), (.85, -.4, 2.6, .85), (-.8, -.35, 2.65, .85), (0, .85, 2.7, .85)], "#c4e262", "#5a9f46", BARK, 2)
    leafy("birch", 3.2, [(0, 0, 4.5, .85), (.2, .1, 3.6, 1.05), (-.35, -.2, 2.9, .9), (.45, -.25, 2.8, .75)], "#d3ec74", "#6fb04e", WHITE, 3, .12)
    leafy("sakura", 2.3, [(0, 0, 3.3, 1.15), (1.1, .1, 2.8, .9), (-1.05, .25, 2.85, .9), (.05, -.95, 2.7, .85), (-.1, .95, 2.9, .85)], "#ffd3e2", "#e886b0", rgb("#7a4a4c"), 4)
    spruce("spruce", "#6cc070", "#1f6e58", BARK, 5); spruce("spruce_dark", "#5b7f9a", "#2b3c62", BARK2, 6); dead("dead_a", 5.6, 8); dead("dead_b", 4.8, 5)
    grass("grass", "#5aa83e", "#b4e066", 1); grass("grass_dark", "#4e6c74", "#7d9aa0", 2); flower("flower_a", "#ffffff", "#ffc93c", 3); flower("flower_b", "#ff7f9c", "#ffe27a", 4); fern("fern"); bush("bush")
    rock("rock_a", .7, 1, .7); rock("rock_b", .42, 2, .8); rock("rock_c", 1.25, 5, .95); stump("stump"); mushroom("mushroom")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "nature.glb"), export_format="GLB", export_yup=True, export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    print("gotowe", os.path.getsize(os.path.join(OUT, "nature.glb")))
