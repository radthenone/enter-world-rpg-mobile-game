"""Las: drzewa, krzaki, trawa i głazy do rozsiewania w grze (MultiMesh), z atlasem listowia.

Użycie: python nature.py KATALOG_MODELI KATALOG_TEKSTUR
Kolor wierzchołka: r to zacienienie (ciemniej przy pniu), g to siła kołysania na wietrze.
Materiały: leaf (atlas foliage.png, z przezroczystością), bark i rock (zwykłe tekstury miasteczka).
"""
import math, os, random, sys
import numpy as np
import bpy
from PIL import Image, ImageDraw, ImageFilter

OUT, TEX = sys.argv[1], sys.argv[2]
SIDE = 1024
# atlas 2 x 2: gałąź świerku, trawa, paproć, krzak
CELL = dict(spruce=(0, 0), grass=(1, 0), fern=(0, 1), bush=(1, 1))

def atlas():
    """Rysowane w poczwórnej wielkości, żeby igły miały gładkie brzegi."""
    k = 2; n = SIDE // 2 * k; r = random.Random(3); sheet = Image.new("RGBA", (SIDE, SIDE))
    shade = lambda c, a: tuple(int(max(0, min(255, q * a))) for q in c) + (255,)
    def cell(name, back, draw):
        im = Image.new("RGBA", (n, n), back + (0,)); draw(ImageDraw.Draw(im), im); im = im.resize((n // k, n // k), Image.LANCZOS); a = np.asarray(im).copy()
        # kolor wychodzi poza krawędź, żeby przy zmniejszaniu nie robiły się ciemne obwódki
        solid = a[..., 3] > 40; blur = Image.fromarray(np.dstack([a[..., :3] * solid[..., None], solid * 255]).astype(np.uint8)); acc = np.asarray(blur.filter(ImageFilter.GaussianBlur(6))).astype(float)
        fill = acc[..., :3] / np.maximum(acc[..., 3:] / 255, .02); a[~solid, :3] = np.clip(fill[~solid], 0, 255); a[acc[..., 3] < 6, :3] = back
        x, y = CELL[name]; sheet.paste(Image.fromarray(a), (x * n // k, y * n // k))
    def spruce(d, im):      # gałąź rośnie od lewej (pień) do prawej, z odnogami
        def twig(x, y, ang, ln, lvl):
            steps = int(ln / 5)
            for i in range(steps):
                t = i / steps; px, py = x + math.cos(ang) * ln * t, y + math.sin(ang) * ln * t
                for sg in (-1, 1):
                    q = ang + sg * r.uniform(.6, 1.05); l = (34 if lvl else 40) * (1 - .55 * t) * r.uniform(.7, 1.15); c = shade((52, 74, 50) if r.random() > .25 else (78, 98, 62), r.uniform(.55, 1.25))
                    d.line((px, py, px + math.cos(q) * l, py + math.sin(q) * l), c, 5)
            d.line((x, y, x + math.cos(ang) * ln, y + math.sin(ang) * ln), shade((74, 54, 38), .9), 9 if not lvl else 5)
        for i in range(13):
            t = .06 + .8 * i / 13; ln = n * .43 * (1 - t) ** .7 * (.55 + 1.2 * min(1, t * 3)) * .8
            for sg in (-1, 1): twig(n * t, n / 2, sg * r.uniform(.75, .95), ln, 1)
        twig(4, n / 2, 0, n * .93, 0)
    def grass(d, im):
        for i in range(120):
            x = n * r.gauss(.5, .13); h = n * r.uniform(.35, .95); b = r.gauss(0, .24) + (x / n - .5) * .9; w = r.uniform(5, 10); c = shade(r.choice(((86, 92, 48), (62, 74, 38), (112, 100, 62), (52, 62, 36))), r.uniform(.6, 1.15)); pts, q = [], []
            for j in range(9): t = j / 8; px = x + b * n * .6 * t * t; py = n - h * t * (1 - .15 * abs(b) * t); ww = w * (1 - t) ** .7; pts.append((px - ww, py)); q.append((px + ww, py))
            d.polygon(pts + q[::-1], c)
    def fern(d, im):
        for a in (-1.05, -.62, -.2, .2, .62, 1.05):
            ln = n * r.uniform(.72, .9); x, y = n / 2, n * .99
            for j in range(60):
                t = j / 60; ang = -math.pi / 2 + a * (.6 + .9 * t); x += math.cos(ang) * ln / 60; y += math.sin(ang) * ln / 60; l = n * .13 * math.sin(math.pi * min(1, t * 1.05 + .06)) ** .8
                for sg in (-1, 1): q = ang + sg * 1.15; c = shade((66, 88, 44), r.uniform(.55, 1.2)); d.line((x, y, x + math.cos(q) * l, y + math.sin(q) * l), c, 8)
    def bush(d, im):
        for i in range(70):
            a = r.uniform(-2.7, -.45); l = n * r.uniform(.3, .85); x, y = n / 2 + r.gauss(0, n * .05), n
            for j in range(12):
                a += r.gauss(0, .16); nx, ny = x + math.cos(a) * l / 12, y + math.sin(a) * l / 12; d.line((x, y, nx, ny), shade((66, 50, 40), r.uniform(.5, 1)), max(2, 9 - j)); x, y = nx, ny
                if j > 3 and r.random() < .75: s = r.uniform(9, 20); q = r.uniform(0, 6.3); c = shade(r.choice(((84, 58, 34), (70, 74, 40), (98, 50, 32))), r.uniform(.6, 1.2)); d.polygon([(x + math.cos(q + e) * s * f, y + math.sin(q + e) * s * f) for e, f in ((0, 1.2), (1.4, .5), (3.14, 1), (4.9, .5))], c)
    cell("spruce", (44, 60, 42), spruce); cell("grass", (70, 76, 42), grass); cell("fern", (56, 74, 40), fern); cell("bush", (66, 58, 38), bush)
    sheet.save(os.path.join(TEX, "foliage.png"))

class Mesh:
    def __init__(s): s.p = {}
    def add(s, mat, V, N, UV, C, F):
        q = s.p.setdefault(mat, [[], [], [], [], [], 0]); o = q[5]
        for a, b in zip(q, (V, N, UV, C)): a.append(np.asarray(b, float))
        q[4] += [tuple(i + o for i in f) for f in F]; q[5] += len(V)
    def tube(s, pts, rad, n=7, mat="bark", sway=(0, 0), uv=.9):
        P = np.array(pts, float); m = len(P); T = np.gradient(P, axis=0); T /= np.linalg.norm(T, axis=1, keepdims=True); a = np.cross(T[0], (0, 0, 1) if abs(T[0][2]) < .9 else (1, 0, 0)); V, N, U, C = [], [], [], []; ln = 0
        for i in range(m):
            a = a - T[i] * (a @ T[i]); a /= np.linalg.norm(a); b = np.cross(T[i], a); ln += np.linalg.norm(P[i] - P[i - 1]) if i else 0
            for k in range(n + 1): q = 2 * math.pi * k / n; d = a * math.cos(q) + b * math.sin(q); V.append(P[i] + d * rad[i]); N.append(d); U.append((ln / uv, k / n * max(1, round(6.28 * max(rad) / uv)))); C.append((.75, sway[0] + (sway[1] - sway[0]) * i / (m - 1), 0, 1))
        w = n + 1; F = [(i * w + k, i * w + k + 1, (i + 1) * w + k + 1, (i + 1) * w + k) for i in range(m - 1) for k in range(n)]
        v = np.array(V); f = F[0]
        if np.cross(v[f[1]] - v[f[0]], v[f[2]] - v[f[0]]) @ N[0] < 0: F = [f[::-1] for f in F]
        s.add(mat, V, N, U, C, F)
    def card(s, cell, rows, normal, shade, sway, flip=False):
        """rows: [(lewy, prawy) ...] od nasady do końca; tekstura biegnie w tę samą stronę."""
        x, y = CELL[cell]; V, N, U, C = [], [], [], []; m = len(rows) - 1; e = .012
        for i, (l, r) in enumerate(rows):
            t = i / m
            for p, side in ((l, 0), (r, 1)):
                uv = (t, side) if cell == "spruce" else (side, 1 - t); uv = [e + (1 - 2 * e) * q for q in uv]
                V.append(p); N.append(normal(np.asarray(p))); U.append(((x + uv[0]) / 2, 1 - (y + uv[1]) / 2)); C.append((shade[0] + (shade[1] - shade[0]) * t, sway[0] + (sway[1] - sway[0]) * t, 0, 1))
        s.add("leaf", V, N, U, C, [(2 * i, 2 * i + 1, 2 * i + 3, 2 * i + 2) for i in range(m)])
    def build(s, name):
        V, N, U, C, F, mi, n = [], [], [], [], [], [], 0; me = bpy.data.meshes.new(name)
        for k, (mat, q) in enumerate(s.p.items()):
            V += q[0]; N += q[1]; U += q[2]; C += q[3]; F += [tuple(i + n for i in f) for f in q[4]]; mi += [k] * len(q[4]); n += q[5]; me.materials.append(bpy.data.materials.get(mat) or bpy.data.materials.new(mat))
        V, N, U, C = (np.concatenate(q) for q in (V, N, U, C)); me.from_pydata(V.tolist(), [], F); me.update(); me.polygons.foreach_set("material_index", mi); me.polygons.foreach_set("use_smooth", [True] * len(F)); vi = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", vi)
        me.uv_layers.new(name="UVMap").data.foreach_set("uv", U[vi].astype(np.float32).ravel()); me.normals_split_custom_set_from_vertices((N / np.linalg.norm(N, axis=1, keepdims=True)).tolist()); a = me.color_attributes.new("c", "FLOAT_COLOR", "POINT"); a.data.foreach_set("color", C.astype(np.float32).ravel()); me.color_attributes.active_color = a
        ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob); print(name, sum(len(f) - 2 for f in F), "trójkątów")

unit = lambda v: np.asarray(v, float) / np.linalg.norm(v)
def spruce(name, h, spread, seed, bare=.1):
    r = random.Random(seed); m = Mesh(); lean = np.array([r.uniform(-.03, .03), r.uniform(-.03, .03)]); axis = lambda z: np.array([lean[0] * z * z / h, lean[1] * z * z / h, z])
    m.tube([axis(h * t) - (0, 0, .15 * (t == 0)) for t in np.linspace(0, .98, 8)], [h * .026 * (1 - t) ** .8 + .008 + (.05 if t == 0 else 0) for t in np.linspace(0, .98, 8)], 7, sway=(0, .6))
    rows = int(h * 2.5); normal = lambda p: unit((p[0], p[1], .45 * spread + .3 * p[2] / h))
    for i in range(rows):
        t = i / (rows - 1); z = h * (bare + (.97 - bare) * t); R = spread * (1 - t) ** .85 * (.75 + .5 * r.random()) + .12; count = 7 if t < .6 else 5; a0 = r.uniform(0, 6.3)
        for k in range(count):
            a = a0 + 6.283 * k / count + r.uniform(-.25, .25); d = np.array([math.cos(a), math.sin(a), 0]); sd = np.array([-d[1], d[0], 0]); l = R * r.uniform(.75, 1.15); droop = .28 + .35 * (1 - t); base = axis(z); pts = []
            for u in (0, .4, .75, 1): c = base + d * l * u + np.array([0, 0, l * (.16 * math.sin(u * 2.2) - droop * u ** 1.6)]); w = l * .44 * np.array([sd[0], sd[1], r.uniform(-.16, .16)]); pts.append((c - w, c + w))
            m.card("spruce", pts, normal, (.28, 1.0), (.25 * t, .35 + .5 * t))
    m.build(name)
def dead(name, h, seed):
    r = random.Random(seed); m = Mesh()
    def grow(p, d, l, rad, lvl):
        pts, rs = [p], [rad]
        for i in range(3): d = unit(d + np.array([r.uniform(-1, 1), r.uniform(-1, 1), r.uniform(-.3, .6)]) * .28); p = p + d * l / 3; pts.append(p); rs.append(rad * (1 - .2 * (i + 1)))
        if lvl == 3: rs[-1] = .004
        m.tube(pts, rs, max(3, 7 - 2 * lvl), sway=(.12 * lvl, .12 * (lvl + 1)))
        if lvl < 3:
            for k in range(3): a = r.uniform(0, 6.3); q = r.choice((1, 2, 3)) if k else 3; grow(pts[q], unit(d * .75 + np.array([math.cos(a), math.sin(a), r.uniform(-.1, .5)]) * .8), l * r.uniform(.6, .8), rs[q] * .72, lvl + 1)
    grow(np.array([0, 0, -.1]), np.array([.08, .05, 1.]), h * .42, h * .042, 0)
    for k in range(5): a = k * 1.26 + r.uniform(-.3, .3); R = h * .042; m.tube([(0, 0, .5), (math.cos(a) * R * 1.6, math.sin(a) * R * 1.6, .2), (math.cos(a) * R * 5, math.sin(a) * R * 5, -.02)], [R * .8, R * .5, .02], 5)
    m.build(name)
def tuft(name, cell, w, h, count, seed, out=.1):
    r = random.Random(seed); m = Mesh()
    for k in range(count):
        a = math.pi * k / count + r.uniform(-.3, .3); d = np.array([math.cos(a), math.sin(a), 0]); s = np.array([-d[1], d[0], 0]) * out * r.uniform(.2, 1.5); q = r.uniform(.8, 1.15); rows = [(s - d * w * q / 2 + (0, 0, -.03), s + d * w * q / 2 + (0, 0, -.03)), (s * 1.6 - d * w * q / 2 + (0, 0, h * q * .5), s * 1.6 + d * w * q / 2 + (0, 0, h * q * .5)), (s * 3 - d * w * q / 2 + (0, 0, h * q), s * 3 + d * w * q / 2 + (0, 0, h * q))]
        m.card(cell, rows, lambda p: np.array([p[0] * .5, p[1] * .5, 1.0]), (.35, 1.0), (0, 1))
    m.build(name)
def rock(name, r0, seed, flat=.7):
    import bmesh
    r = random.Random(seed); bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1); P = np.array([v.co for v in bm.verts])
    for _ in range(14): n = unit([r.gauss(0, 1) for _ in range(3)]); d = r.uniform(.62, .9); P -= np.outer(np.clip(P @ n - d, 0, None), n)
    P = P * (r.uniform(.9, 1.3), r.uniform(.8, 1.1), flat) * r0 + (0, 0, r0 * .22)
    for v, p in zip(bm.verts, P): v.co = p
    me = bpy.data.meshes.new("t"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("t", me); bpy.context.scene.collection.objects.link(o); d = o.modifiers.new("d", "DECIMATE"); d.ratio = .06; bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    m = Mesh()
    for f in e.polygons:
        V = np.array([e.vertices[i].co for i in f.vertices]); N = np.array([np.array(f.normal) * .75 + np.array(e.vertices[i].normal) * .25 for i in f.vertices]); a = np.abs(f.normal).argmax(); U = np.delete(V, a, 1) / 1.6; m.add("rock", V, N, U, np.tile((np.clip(.55 + .5 * V[:, 2:3] / r0, .4, 1)), 1).repeat(4, 1) * (1, 0, 0, 0) + (0, 0, 0, 1), [tuple(range(len(V)))])
    bpy.data.objects.remove(o); m.build(name)
def stump(name):
    m = Mesh(); m.tube([(0, 0, -.1), (0, 0, .12), (.01, 0, .3), (.02, .01, .5)], [.42, .31, .27, .28], 10); a = np.linspace(0, 6.283, 11)[:-1]; m.add("bark", [(.02 + .28 * math.cos(q), .01 + .28 * math.sin(q), .5) for q in a], [(0, 0, 1)] * 10, [(math.cos(q) * .2, math.sin(q) * .2) for q in a], [(1, 0, 0, 1)] * 10, [tuple(range(10))])
    for k in range(5): q = k * 1.3; m.tube([(.2 * math.cos(q), .2 * math.sin(q), .16), (.5 * math.cos(q), .5 * math.sin(q), .06), (.85 * math.cos(q + .2), .85 * math.sin(q + .2), -.05)], [.12, .08, .03], 5)
    m.build(name)

if __name__ == "__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); atlas()
    spruce("spruce_a", 7.6, 1.9, 1); spruce("spruce_b", 5.6, 1.6, 2, .06); spruce("spruce_c", 9.4, 2.1, 3, .18); dead("dead_a", 6.0, 8); dead("dead_b", 5.0, 5)
    tuft("grass", "grass", .75, .42, 3, 1); tuft("fern", "fern", 1.0, .6, 4, 2, .12); tuft("bush", "bush", 1.5, 1.15, 4, 3, .1)
    rock("rock_a", .7, 1); rock("rock_b", .42, 2, .8); rock("rock_c", 1.25, 5, .95); stump("stump")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "nature.glb"), export_format="GLB", export_yup=True, export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=False)
    print("gotowe", os.path.getsize(os.path.join(OUT, "nature.glb")))
