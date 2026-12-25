"""Potwory z gotowych modeli CC0 (OpenGameArt): jedna siatka, jeden obraz, animacje idle, walk, attack i death.

Użycie: python import_monsters.py KATALOG_ŹRÓDEŁ KATALOG_WYNIKU [nazwy...]
KATALOG_ŹRÓDEŁ to podfoldery nazwane jak na opengameart.org/content/NAZWA, z rozpakowanymi paczkami w środku (pole „file”).
Zapisuje NAZWA.glb i NAZWA.png (rysunkowa tekstura 512 px, jak z flatten_monsters.py). Autorzy: assets/3d/models/monsters/LICENSE.md.
"""
import math, os, sys
import numpy as np
import bpy
from mathutils import Matrix, Vector
from PIL import Image, ImageFilter

FPS = 30
# file: plik modelu; mesh: siatka -> tekstura (plik obok modelu albo nazwa obrazu w pliku .blend);
# size: wysokość w metrach (albo szerokość, gdy wide); turn: obrót, żeby patrzył w -Y; tris: do ilu trójkątów uprościć;
# lift: wysokość lotu; clips: ruch -> (animacja, długość w sekundach albo None, gdy oryginalna). Bez „death” model się przewraca,
# bez „idle” stoi w pierwszej klatce chodu i oddycha. light: rozjaśnienie, sat: nasycenie, color: barwa całości,
# glow: obraz świecących miejsc, fall: oś upadku, remesh: nowa siatka (kolor w wierzchołkach), gdy oryginału nie da się uprościć.
MODELS = {
    "goblin": {"file": "goblin-1/goblin-FINAL.blend", "size": 1.35, "tris": 4500, "light": 1.0, "sat": 1.5, "color": (.72, .95, .5),
        "mesh": {n: "gobli-tex" for n in ("Body", "Eyes", "Ear", "Tooth", "Belt", "Cloth")},
        "clips": {"idle": ("Idle.000", None), "walk": ("Run", 1), "attack": ("Attack.001", 1), "death": ("Die", 1)}},
    "drzewiec": {"file": "forest-monster/x/forest-monster-final.blend", "size": 2.5, "light": 1.05,
        "mesh": {"Monster": "texture/forest-monster-skin1.png", "Tree": "texture/tree.png"},
        "clips": {"idle": ("Idle", None), "walk": ("Walk", 1), "attack": ("Attack", 1), "death": ("Dying", 1)}},
    "smok": {"file": "cethiels-dragon-3d/x/dragon-2_80.blend", "size": 1.9, "light": 1.3, "mesh": {"dragon": "dragon.png"},
        "clips": {"idle": ("Idle", None), "walk": ("Walk", 1), "attack": ("Attack", 1), "death": ("Die", 1)}},
    "plugawiec": {"file": "undead-squirrel-animated/x/squirrel-anim.blend", "size": 1.15, "tris": 4500, "light": .6, "sat": .3, "color": (1, .86, .84),
        "mesh": {"Squirrel": "squirrel-body.png", "Fingers": "squirrel-body.png", "Ears": "squirrel-head.png",
                 "Head": "squirrel-head.png", "Teeth": "squirrel-head.png"},
        "clips": {"idle": ("Idle.001", None), "walk": ("Run", 1), "attack": ("Attack.000", 1), "death": ("Die.000", 1)}},
    "chitynowiec": {"file": "shell-bug/x/bug.blend", "size": 1.1, "light": 1.0, "sat": .3, "color": (.42, .66, .72), "mesh": {"Shellbug": "bug_diffuse.png"},
        "clips": {"idle": ("IDLE", 1.4), "walk": ("WALK", 1), "attack": ("ATTACK", 1), "death": ("DEATH", 1)}},
    "nietoperz": {"file": "vampire-bat-animated/x/bat_v5.blend", "size": 2.3, "wide": True, "lift": 0.95, "tris": 3500, "light": 1.6,
        "mesh": {"Frost_Bat_LP_Anim": "bat_tex.jpg"},
        "clips": {"idle": ("Bat_Flying", 1), "walk": ("Bat_Flying", 1), "attack": ("Bat_Attack", 1), "death": ("Bat_Die", 1)}},
    "troll": {"file": "giant-mutant/x/Giant Mutant.glb", "size": 2.0, "tris": 5000, "remesh": .045, "light": 1.5, "sat": .7, "color": (.8, 1, .85), "mesh": {"Giant_Mesh": "Image_0"},
        "clips": {"idle": ("idle", None), "walk": ("Giant Run", 1), "attack": ("Right Punch", 1), "death": ("Death", 1)}},
    "dzik": {"file": "boar/boar_0.blend", "turn": 180, "size": 1.15, "light": 1.5, "sat": .75, "mesh": {"boar_mesh.000": "boar"},
        "clips": {"walk": ("walk", 1), "attack": ("attack", 1)}},
    "skorpion": {"file": "alien-bug-animated/x/alien-bug.glb", "size": 1.15, "light": 1.2, "mesh": {"AlienBug": "bug-d"},
        "clips": {"idle": ("Idle", None), "walk": ("Run", 1), "attack": ("Attack.000", 1)}},
    "lawowiec": {"file": "lava-golem/x/golem_clean.blend", "size": 2.3, "light": .55, "fall": "X", "mesh": {"golem": "diff"}, "glow": "golem_emit.png",
        "clips": {"idle": ("idle", None), "walk": ("walk", 1), "attack": ("smash", 1)}},
}


def picture(name, folder):
    path = os.path.join(folder, name)
    if os.path.exists(path):
        return Image.open(path).convert("RGBA")
    img = bpy.data.images[name]; w, h = img.size
    a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a)
    return Image.fromarray((np.clip(a.reshape(h, w, 4)[::-1], 0, 1) * 255 + .5).astype(np.uint8), "RGBA")


def flat(im, look, side):
    """Płaskie plamy koloru zamiast realistycznego brudu (jak w flatten_monsters.py)."""
    im = im.resize((side, side), Image.LANCZOS); alpha = im.getchannel("A").point(lambda v: 255 if v > 110 else 0)
    a = np.asarray(im.convert("RGB").filter(ImageFilter.MedianFilter(5)), np.float32) / 255
    top = a.max(2, keepdims=True); hue = 1 - (1 - a / np.maximum(top, 1e-3)) * 1.3 * look.get("sat", 1)
    v = np.clip(top * look.get("light", 1) + .1, 0, 1); v = np.round(v * 9) / 9
    out = Image.fromarray((np.clip(hue * look.get("color", (1, 1, 1)), 0, 1) * v * 255 + .5).astype(np.uint8)); out.putalpha(alpha); return out


def action_on(arm, act):
    arm.animation_data_clear(); arm.animation_data_create().action = act       # od nowa, bo stare ścieżki NLA przykrywają ruch
    if act.slots: arm.animation_data.action_slot = act.slots[0]


def load(look, folder):
    path = os.path.join(folder, look["file"])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if path.endswith(".blend"): bpy.ops.wm.open_mainfile(filepath=path, use_scripts=False)
    else: bpy.ops.import_scene.gltf(filepath=path)
    return os.path.dirname(path)


def remesh(V, F, UV, W, sheet, look, tall):
    """Nowa, zamknięta siatka o zadanej liczbie trójkątów. Kolor i wagi bierze z najbliższego starego wierzchołka."""
    from scipy.spatial import cKDTree
    me = bpy.data.meshes.new("r"); me.from_pydata([v[:] for v in V], [], F); o = bpy.data.objects.new("r", me); bpy.context.scene.collection.objects.link(o)
    r = o.modifiers.new("r", "REMESH"); r.mode = "VOXEL"; r.voxel_size = tall * look["remesh"] / look["size"] * .5
    n = len(o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data.polygons) * 2; d = o.modifiers.new("d", "DECIMATE"); d.ratio = min(1, look["tris"] / n)
    new = o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data; P = [v.co.copy() for v in new.vertices]; faces = [list(p.vertices) for p in new.polygons]
    a = (np.asarray(sheet.convert("RGB"), np.float32) / 255) ** 2.2; h, w = a.shape[:2]; paint = np.ones((len(V), 4), np.float32)
    for i, q in zip([i for f in F for i in f], UV): paint[i, :3] = a[int((1 - q[1] % 1) * (h - 1)), int(q[0] % 1 * (w - 1))]
    near = cKDTree(np.array(V)).query(np.array(P), 6)[1]
    return P, faces, [W[i[0]] for i in near], paint[near].mean(1)


def build(name, folder, out):
    look = MODELS[name]; here = load(look, folder); sc = bpy.context.scene
    meshes = [bpy.data.objects[n] for n in look["mesh"]]
    arm = next(m.object for o in meshes for m in o.modifiers if m.type == "ARMATURE" and m.object)
    for o in meshes + [arm]:
        o.hide_viewport = False; o.hide_set(False) if o.name in bpy.context.view_layer.objects else None
    # siatka w pozie spoczynkowej, w metrach i przodem do -Y
    arm.data.pose_position = "REST"
    pictures = sorted(set(look["mesh"].values())); V, F, UV, W, M = [], [], [], [], []; n = 0
    for o in meshes:
        for m in o.modifiers:
            if m.type in ("SUBSURF", "MULTIRES"): m.show_viewport = False
        count = sum(len(p.vertices) - 2 for p in o.data.polygons); most = look.get("tris", 10 ** 9)
        if count * len(meshes) > most and count > 400 and "remesh" not in look:
            d = o.modifiers.new("less", "DECIMATE"); d.ratio = min(1, most / sum(sum(len(p.vertices) - 2 for p in q.data.polygons) for q in meshes))
        dg = bpy.context.evaluated_depsgraph_get(); e = o.evaluated_get(dg); me = e.to_mesh(preserve_all_data_layers=True, depsgraph=dg); groups = [g.name for g in o.vertex_groups]
        V += [e.matrix_world @ v.co for v in me.vertices]
        W += [{groups[g.group]: g.weight for g in v.groups if g.group < len(groups) and groups[g.group] in arm.data.bones and g.weight > .01} for v in me.vertices]
        if o.parent_type == "BONE": W[-len(me.vertices):] = [{o.parent_bone: 1.0}] * len(me.vertices)
        uv = me.uv_layers.active.data; k = pictures.index(look["mesh"][o.name])
        for p in me.polygons:
            F.append([n + i for i in p.vertices]); UV += [((uv[i].uv[0] % 1.00001 + k) / len(pictures) if len(pictures) > 1 else uv[i].uv[0], uv[i].uv[1]) for i in p.loop_indices]
        n += len(me.vertices); e.to_mesh_clear()
    P = np.array(V); lo, hi = P.min(0), P.max(0); high = hi[2] - lo[2]; turn = Matrix.Rotation(math.radians(look.get("turn", 0)), 4, "Z")
    k = look["size"] / ((hi[0] - lo[0]) if look.get("wide") else (hi[2] - lo[2])); middle = Vector(((lo[0] + hi[0]) / 2, (lo[1] + hi[1]) / 2, lo[2]))
    fix = Matrix.Translation((0, 0, look.get("lift", 0))) @ turn @ Matrix.Scale(k, 4) @ Matrix.Translation(-middle)
    # tylko kości, które coś ruszają
    used = {b for w in W for b in w}; bones = [b.name for b in arm.data.bones if b.name in used]; parent = {}
    for b in bones:
        p = arm.data.bones[b].parent
        while p and p.name not in used: p = p.parent
        parent[b] = p.name if p else None
    def tidy(m): q = fix @ arm.matrix_world @ m; return Matrix.LocRotScale(q.translation, q.to_quaternion(), None)
    rest = {b: tidy(arm.data.bones[b].matrix_local) for b in bones}
    arm.data.pose_position = "POSE"
    def pose(): bpy.context.view_layer.update(); return {b: tidy(arm.pose.bones[b].matrix) for b in bones}
    clips = {}
    for clip, (source, long) in look["clips"].items():
        act = bpy.data.actions[source]; action_on(arm, act)
        for q in arm.pose.bones: q.matrix_basis = Matrix()      # kości bez kluczy nie zostają w pozie z poprzedniej animacji
        a, b = act.frame_range; long = long or (b - a) / 30; steps = max(8, round(long * 20)); keys = []
        for i in range(steps + 1):
            f = a + (b - a) * i / steps; sc.frame_set(int(f), subframe=f % 1); keys.append((i * long * FPS / steps, pose()))
        if clip == "walk":      # chód w miejscu
            root = lambda q: sum((q[b].translation for b in bones), Vector()) / len(bones)
            drift = root(keys[-1][1]) - root(keys[0][1]); drift.z = 0
            for i, (t, q) in enumerate(keys):
                for m in q.values(): m.translation -= drift * i / steps
        clips[clip] = keys
    still = clips["walk"][0][1]; tall = (hi[2] - lo[2]) * k
    if "idle" not in clips:
        clips["idle"] = [(i * 3, {b: Matrix.Translation((0, 0, math.sin(i / 20 * math.tau) * .012)) @ m for b, m in still.items()}) for i in range(21)]
    if "death" not in clips:
        first = clips["idle"][0][1]; wide = (hi[0] - lo[0]) * k * .3; clips["death"] = []
        for i in range(21):
            u = min(1, i / 13) ** 2; bump = .06 * math.sin(max(0, i - 13) / 7 * math.pi)
            t = Matrix.Translation((0, 0, wide * u)) @ Matrix.Rotation(math.radians(86) * u - bump, 4, look.get("fall", "Y"))
            clips["death"].append((i * 1.5, {b: t @ m for b, m in first.items()}))
    # rozmiar i środek liczą się z pozy, w której potwór stoi, bo spoczynkowa bywa inna
    first = clips["idle"][0][1]; move = {b: np.array(first[b] @ rest[b].inverted()) for b in bones}; Q = np.array([(fix @ v)[:] + (1,) for v in V]); S = np.zeros((len(Q), 3))
    for i, w in enumerate(W):
        s = sum(w.values()) or 1; S[i] = sum((move[b] @ Q[i])[:3] * q for b, q in w.items()) / s if w else Q[i, :3]
    lo, hi = S.min(0), S.max(0); more = look["size"] / ((hi[0] - lo[0]) if look.get("wide") else (hi[2] - lo[2]))
    better = Matrix.Translation((0, 0, look.get("lift", 0))) @ Matrix.Scale(more, 4) @ Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))
    def put(m): return Matrix.LocRotScale(better @ m.translation, m.to_quaternion(), None)
    fix = better @ fix; rest = {b: put(m) for b, m in rest.items()}; clips = {c: [(t, {b: put(m) for b, m in q.items()}) for t, q in keys] for c, keys in clips.items()}
    # od nowa: czysta siatka i szkielet
    sheet = Image.new("RGBA", (512 * len(pictures), 512))
    for i, p in enumerate(pictures):
        im = picture(p, here)
        if "glow" in look:
            g = np.asarray(picture(look["glow"], here).convert("RGB").resize(im.size), np.int32); g = g.max(2, keepdims=True) / 255.0
        im = flat(im, look, 512)
        if "glow" in look:
            g = np.asarray(Image.fromarray((g[..., 0] * 255).astype(np.uint8)).resize(im.size), np.float32)[..., None] / 255; g = np.clip(g * 1.6 - .25, 0, 1)
            im = Image.fromarray((np.asarray(im.convert("RGB")) * (1 - g) + np.array([255, 120, 30]) * g).astype(np.uint8)).convert("RGBA")
        sheet.paste(im, (512 * i, 0))
    paints = None
    if "remesh" in look:
        V, F, W, paints = remesh(V, F, UV, W, sheet, look, high); UV = [(.5, .5)] * sum(map(len, F)); sheet = Image.new("RGBA", (8, 8), "white")
    sheet.save(os.path.join(out, name + ".png"))
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene; sc.render.fps = FPS
    me = bpy.data.meshes.new(name); me.from_pydata([(fix @ v)[:] for v in V], [], F); layer = me.uv_layers.new(name="UVMap"); layer.data.foreach_set("uv", [c for q in UV for c in q])
    me.materials.append(bpy.data.materials.new("skin")); me.polygons.foreach_set("use_smooth", [True] * len(F)); me.validate(); me.update()
    if paints is not None:
        c = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT"); c.data.foreach_set("color", paints.ravel()); me.color_attributes.active_color = c
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob)
    vg = {b: ob.vertex_groups.new(name=b) for b in bones}
    for i, w in enumerate(W):
        best = sorted(w.items(), key=lambda q: -q[1])[:4] or [(bones[0], 1)]; s = sum(q for _, q in best)
        for b, q in best: vg[b].add([i], q / s, "REPLACE")
    ar = bpy.data.armatures.new("Rig"); ro = bpy.data.objects.new("Rig", ar); sc.collection.objects.link(ro); bpy.context.view_layer.objects.active = ro; bpy.ops.object.mode_set(mode="EDIT")
    for b in bones:
        e = ar.edit_bones.new(b); e.head = (0, 0, 0); e.tail = (0, .1, 0); e.matrix = rest[b]
        if parent[b]: e.parent = ar.edit_bones[parent[b]]
    bpy.ops.object.mode_set(mode="OBJECT"); ob.parent = ro; m = ob.modifiers.new("a", "ARMATURE"); m.object = ro
    base = {b: ar.bones[b].matrix_local.copy() for b in bones}; ro.animation_data_create()
    for b in ro.pose.bones: b.rotation_mode = "QUATERNION"
    for clip, keys in clips.items():
        act = bpy.data.actions.new(clip); ro.animation_data.action = act; prev = {}
        for at, q in keys:
            for b in bones:
                p = parent[b]; B = (base[p].inverted() @ base[b]).inverted() @ (q[p].inverted() @ q[b]) if p else base[b].inverted() @ q[b]
                loc, r, _ = B.decompose()
                if b in prev and r.dot(prev[b]) < 0: r = -r
                prev[b] = r; pb = ro.pose.bones[b]; pb.rotation_quaternion = r; pb.location = loc
                pb.keyframe_insert("rotation_quaternion", frame=at, group=b); pb.keyframe_insert("location", frame=at, group=b)
        tr = ro.animation_data.nla_tracks.new(); tr.name = clip; s = tr.strips.new(clip, 0, act); s.name = clip; tr.mute = True; ro.animation_data.action = None
    path = os.path.join(out, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_image_format="NONE", export_animations=True, export_animation_mode="NLA_TRACKS",
        export_force_sampling=True, export_frame_range=False, export_skins=True, export_all_influences=False, export_optimize_animation_size=True,
        export_vertex_color="ACTIVE" if paints is not None else "NONE", export_all_vertex_colors=False)
    print("gotowe", name, "trójkąty", sum(len(f) - 2 for f in F), "kości", len(bones), "KB", os.path.getsize(path) // 1024, "rozmiar", np.round((hi - lo) * more, 2), flush=True)


if __name__ == "__main__":
    os.makedirs(sys.argv[2], exist_ok=True)
    for n in sys.argv[3:] or MODELS: build(n, sys.argv[1], sys.argv[2])
