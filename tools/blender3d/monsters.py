"""Potwory 3D: modele z tools/blender/monsters.py ze szkieletem, animacjami i wypalonymi teksturami.

Użycie: python monsters.py KATALOG_MODELI [nazwy...]    (SIZE=0 pomija tekstury)
Dla każdego: NAZWA.glb (animacje idle, walk, attack, death po 1 s), NAZWA_a.png, NAZWA_n.png; kolory oczu w glow.json.
"""
import json, math, os, random, sys
import numpy as np
import bpy, bmesh
from mathutils import Matrix, Vector
from scipy.spatial import cKDTree
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.join(HERE, "../blender")]
_argv, sys.argv = sys.argv, ["x"]
import importlib.util
_spec = importlib.util.spec_from_file_location("sprites", os.path.join(HERE, "../blender/monsters.py"))
S = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(S)
sys.argv = _argv
import bake
C = S.C

SIZE = int(os.environ.get("SIZE", 1024))
FPS = 30
CLIPS = dict(idle=30, walk=24, attack=24, death=24)     # liczba klatek na klip, każdy trwa 1 s

# ---------- materiały ----------
LOOKS, GLOW = {}, []
def paint(color, gray=0.7, rough=0.85, metal=0.0, grain=0.25, scale=22.0):
    m = bpy.data.materials.new("paint"); k = gray / .6; c = np.array(bake.lin(color)[:3]) * k
    LOOKS[m.name] = (c * (1 + grain * .7), c * (1 - min(.9, grain * 1.3)), metal, min(rough, .82), (np.clip(c * 2.4 + .02, 0, .9), .8 if metal > .3 else .4), scale * .6, .25 if metal > .3 else .6)
    return m
def emission(color, strength=1.6):
    GLOW.append((strength, color)); return bpy.data.materials.get("glow") or bpy.data.materials.new("glow")
def spline(points, t):
    """Jak S.lerp, ale gładko (Catmull-Rom)."""
    n = len(points) - 1; x = min(max(t, 0), 1) * n; i = min(int(x), n - 1); u = x - i
    a, b, c, d = (points[min(max(i + k, 0), n)] for k in (-1, 0, 1, 2))
    return b + .5 * u * (c - a + u * (2 * a - 5 * b + 4 * c - d + u * (3 * (b - c) + d - a)))
def stone(center, r, mat, sub=3, jitter=0.0, scale=(1, 1, 1), rng=random):
    """Kula, a z jitter: ociosany głaz (kula ścięta płaszczyznami)."""
    if not jitter: return _ball(center, r, mat, sub, 0, scale)
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=4, radius=1); P = np.array([v.co for v in bm.verts])
    for _ in range(16):
        n = np.array([rng.gauss(0, 1) for _ in range(3)]); n /= np.linalg.norm(n); d = rng.uniform(.72, .9); h = P @ n - d; P -= np.outer(np.clip(h, 0, None), n)
    P *= 1.12 + .03 * np.sin(P[:, :1] * 9 + 1) * np.sin(P[:, 1:2] * 8) * np.sin(P[:, 2:] * 7)
    for v, p in zip(bm.verts, P): v.co = Vector(p * r * scale) + Vector(center)
    me = bpy.data.meshes.new("s"); bm.to_mesh(me); bm.free(); o = bpy.data.objects.new("s", me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat)
    d = o.modifiers.new("d", "DECIMATE"); d.ratio = .055; return o
_ball, _tube = S.ball, S.tube
S.paint, S.emission, S.lerp, S.ball = paint, emission, spline, stone

def grade(path):
    """Przygasza kolory do nocnego światła: mniej nasycenia i żadnej prawie białej powierzchni."""
    from PIL import Image
    a = np.asarray(Image.open(path)).copy(); c = (a[..., :3] / 255.0) ** 2.2; l = c @ (.3, .6, .1); c = (c + (l[..., None] - c) * .28) * .8; top = c.max(-1, keepdims=True); c *= np.where(top > .3, (.3 + (top - .3) * .45) / np.maximum(top, 1e-6), 1)
    a[..., :3] = (np.clip(c, 0, 1) ** (1 / 2.2) * 255 + .5).astype(np.uint8); Image.fromarray(a).save(path)

# ---------- zbieranie siatki ----------
def baked(o, ratio=None):
    """Wierzchołki, ściany i materiał obiektu po modyfikatorach."""
    if ratio: d = o.modifiers.new("d", "DECIMATE"); d.ratio = ratio
    bpy.context.view_layer.update(); e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = e.to_mesh()
    V = np.array([v.co[:] for v in me.vertices]); F = [tuple(p.vertices) for p in me.polygons]; e.to_mesh_clear(); return V, F, o.data.materials[0].name

class Human:
    """Istota na szkielecie człowieka."""
    def __init__(s, model):
        s.m = model; b = model.body; k = model.scale; s.bones = b.order; s.parent = b.parents; s.head = {n: b.heads[n] * k for n in b.order}
        ix = {n: i for i, n in enumerate(s.bones)}; W = np.zeros((len(b.V), len(s.bones)))
        for j, n in enumerate(b.names): W[:, ix[n]] = b.W[:, j]
        s.parts = []; N = C.normals(b.V, C.TRIS)
        for shells, rigid in model.items:
            for p in shells:
                p.update(b.V, N, np.eye(3)); base = np.array([v.co[:] for v in p.obj.data.vertices]); big = len(base) > 2500
                V, F, m = baked(p.obj, .24 if big else .5); s.parts.append((V * k, F, m, W[p.ids][cKDTree(base).query(V)[1]]))
            for p in rigid:
                if isinstance(p, C.Skirt):
                    V, F, m = baked(p.obj); w = np.zeros((len(V), len(s.bones))); w[:, ix["pelvis"]] = 1 - p.w[:, 0]; w[:, ix[p.thigh]] = p.w[:, 0]
                    V, F, w = double(V, F, w)
                else: V, F, m = baked(p.obj); w = np.zeros((len(V), len(s.bones))); w[:, ix[p.bone]] = 1
                s.parts.append((V * k, F, m, w))
    def at(s, kind, f):
        _, G = S.pose(s.m.body, kind, f, s.m.style); return {n: (R, t * s.m.scale) for n, (R, t) in G.items()}

def double(V, F, w, d=.012):
    """Tkanina z dwóch stron, bo gra rysuje tylko przednie ściany materiału."""
    c = V.mean(0); r = V - c; r[:, 2] = 0; q = V - r / (np.linalg.norm(r, axis=1, keepdims=True) + 1e-9) * d; n = len(V)
    return np.concatenate([V, q]), F + [tuple(i + n for i in f[::-1]) for f in F], np.concatenate([w, w])

class Animal:
    """Wilk i pająk: każda bryła z budowniczego ma własną kość, a drobiazgi trzymają się najbliższej."""
    def __init__(s, model):
        s.m = model; s.rec = None; s.parts = []; s.real = True; keep = S.tube, S.ball, S.blend
        S.tube, S.ball, S.blend = s.tube, s.ball, s.blend; s.hooks = S.tube, S.ball, S.blend, keep
        s.rest = s.record("idle", 0.0, True); s.bones = ["b%d" % i for i in range(len(s.rest))]; s.parent = {n: None for n in s.bones}
        s.head = {n: r[0] for n, r in zip(s.bones, s.rest)}
        A = np.array([r[0] for r in s.rest]); B = np.array([r[1] for r in s.rest]); Rd = np.array([r[2] for r in s.rest])
        def dist(P):
            d = B - A; u = np.clip(((P[:, None] - A) * d).sum(-1) / np.maximum((d * d).sum(-1), 1e-9), 0, 1); return np.linalg.norm(P[:, None] - A - d * u[..., None], axis=-1) - (Rd[:, 0] + (Rd[:, 1] - Rd[:, 0]) * u)
        out = []
        for V, F, m, own in s.parts:
            if own == "skin": d = dist(V); w = np.exp(-(d - d.min(1, keepdims=True)) / .016); w[w < .02] = 0; w /= w.sum(1, keepdims=True)
            else: i = own if own is not None else int(dist(V.mean(0)[None])[0].argmin()); w = np.zeros((len(V), len(s.bones))); w[:, i] = 1
            out.append((V, F, m, w))
        s.parts = out
    def record(s, kind, f, real=False):
        s.rec, s.real = [], real; S.tube, S.ball, S.blend = s.hooks[:3]
        for o in s.m.objs: pass
        s.m.objs = []; s.m.build(kind, f); S.tube, S.ball, S.blend = s.hooks[3]; return s.rec
    def bone(s, a, b, r0, r1): s.rec.append((np.array(a), np.array(b), (r0, r1)))
    def keep(s, o, own): V, F, m = baked(o); s.parts.append((V, F, m, own))
    def tube(s, a, b, r0, r1, mat, n=10, *k):
        main = isinstance(s.m, S.Spider) and mat == s.m.leg
        if main: s.bone(a, b, r0, r1)
        if s.real: s.keep(_tube(a, b, r0, r1, mat, max(4, min(n + 1, 8))), len(s.rec) - 1 if main else None)
    def ball(s, c, r, mat, sub=3, jitter=0.0, scale=(1, 1, 1), rng=random):
        main = isinstance(s.m, S.Spider) and mat == s.m.shell
        if main: s.bone(c, Vector(c) + Vector((0, 1e-3, 0)), r, r)
        if s.real: s.keep(_ball(c, r, mat, min(sub, 3), jitter, scale), len(s.rec) - 1 if main else None)
    def blend(s, caps, m):
        for a, b, r0, r1 in caps: s.bone(a, b, r0, r1)
        if s.real: V, F, n = baked(s.hooks[3][2](caps, m, .016, 5), .3); s.parts.append((V, F, n, "skin"))
    def at(s, kind, f):
        G = {}; W, w = np.eye(3), np.zeros(3)
        if kind == "death": fall = spline([0, .5, .9, 1.0], f); W, w = C.rot("y", s.m.roll * fall), np.array([0, 0, s.m.drop * fall])
        for n, (a, b, _), (a1, b1, _) in zip(s.bones, s.rest, s.record(kind, f)):
            q = Vector(b - a).rotation_difference(Vector(b1 - a1)); R = W @ np.array(q.to_matrix()); G[n] = (R, W @ a1 + w - R @ a)
        return G

# ---------- eksport ----------
def assemble(rig, name):
    V, F, mi, w, mats, n = [], [], [], [], [], 0
    for v, f, m, k in rig.parts:
        if m not in mats: mats.append(m)
        V.append(v); F += [tuple(i + n for i in q) for q in f]; mi += [mats.index(m)] * len(f); w.append(k); n += len(v)
    V, w = np.concatenate(V), np.concatenate(w); me = bpy.data.meshes.new(name); me.from_pydata(V.tolist(), [], F); me.update()
    ob = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(ob)
    for m in mats: me.materials.append(bpy.data.materials[m])
    me.polygons.foreach_set("material_index", mi); bm = bmesh.new(); bm.from_mesh(me); lay = bm.verts.layers.deform.verify()
    for b in rig.bones: ob.vertex_groups.new(name=b)
    top = np.argsort(-w, 1)[:, :4]
    for v in bm.verts:
        q = w[v.index, top[v.index]]; q = q / q.sum()
        for b, x in zip(top[v.index], q):
            if x > .01: v[lay][int(b)] = float(x)
    for f in bm.faces: f.smooth = True
    for e in bm.edges: e.smooth = len(e.link_faces) != 2 or e.calc_face_angle(0) < math.radians(48)
    bm.to_mesh(me); bm.free(); return ob

def armature(rig, ob):
    ar = bpy.data.armatures.new("Rig"); ro = bpy.data.objects.new("Rig", ar); bpy.context.scene.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode="EDIT")
    for n in rig.bones:
        e = ar.edit_bones.new(n); e.head = rig.head[n]; e.tail = Vector(rig.head[n]) + Vector((0, 0, .05))
        if rig.parent[n]: e.parent = ar.edit_bones[rig.parent[n]]
    bpy.ops.object.mode_set(mode="OBJECT"); ob.parent = ro; m = ob.modifiers.new("a", "ARMATURE"); m.object = ro
    ro.animation_data_create(); rest = {n: ro.data.bones[n].matrix_local.copy() for n in rig.bones}
    for b in ro.pose.bones: b.rotation_mode = "QUATERNION"
    for clip, count in CLIPS.items():
        act = bpy.data.actions.new(clip); ro.animation_data.action = act; prev = {}
        for f in range(count + 1):
            u = f / count; G = rig.at(clip, u % 1.0 if clip in ("idle", "walk") else u); pm = {}
            for n in rig.bones:
                R, t = G[n]; pm[n] = Matrix.Translation(t) @ Matrix(np.asarray(R).tolist()).to_4x4() @ rest[n]; p = rig.parent[n]
                B = (rest[p].inverted() @ rest[n]).inverted() @ (pm[p].inverted() @ pm[n]) if p else rest[n].inverted() @ pm[n]
                loc, q, _ = B.decompose(); b = ro.pose.bones[n]
                if n in prev and q.dot(prev[n]) < 0: q = -q
                prev[n] = q; at = f * FPS / count; b.rotation_quaternion = q; b.keyframe_insert("rotation_quaternion", frame=at, group=n)
                if not p: b.location = loc; b.keyframe_insert("location", frame=at, group=n)
        tr = ro.animation_data.nla_tracks.new(); tr.name = clip; s = tr.strips.new(clip, 0, act); s.name = clip; tr.mute = True; ro.animation_data.action = None
    return ro

def export(name, out):
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.render.fps = FPS; LOOKS.clear(); GLOW.clear()
    model = S.SPECS[name][0](); rig = Human(model) if isinstance(model, S.Humanoid) else Animal(model); ob = assemble(rig, name)
    for o in list(bpy.data.objects):
        if o != ob: bpy.data.objects.remove(o)
    print(name, "wierzchołki", len(ob.data.vertices), "trójkąty", sum(len(p.vertices) - 2 for p in ob.data.polygons), "kości", len(rig.bones), flush=True)
    if SIZE:
        fur = {model.fur.name, model.light.name} if name == "wilk" else set(); mats = []
        for m in ob.data.materials:
            look = LOOKS.get(m.name, ("#000000", "#000000", 0, .9, ("#000000", 0), 5, 0)); mats.append(bake.surface(m, *look, pattern="fur" if m.name in fur else None))
        bake.maps(ob, mats, SIZE, os.path.join(out, name), .35, 66); grade(os.path.join(out, name + "_a.png"))
    lit = [m.name == "glow" for m in ob.data.materials]; index = np.empty(len(ob.data.polygons), int); ob.data.polygons.foreach_get("material_index", index)
    ob.data.materials.clear()
    for n in ("skin", "glow"): ob.data.materials.append(bpy.data.materials.new("x")); ob.data.materials[-1].name = n
    ob.data.polygons.foreach_set("material_index", [int(lit[i]) for i in index]); armature(rig, ob)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_format="GLB", export_yup=True, export_image_format="NONE", export_animations=True, export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_frame_range=False, export_skins=True, export_all_influences=False)
    path = os.path.join(out, "glow.json"); glow = json.load(open(path)) if os.path.exists(path) else {}
    glow[name] = max(GLOW)[1] if GLOW else "#000000"; json.dump(glow, open(path, "w"), indent=1, sort_keys=True); print("gotowe", name, os.path.getsize(os.path.join(out, name + ".glb")), flush=True)

if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for n in sys.argv[2:] or S.SPECS: export(n, sys.argv[1])
