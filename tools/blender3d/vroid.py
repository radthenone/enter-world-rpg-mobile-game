"""Ciała, twarze i fryzury anime z oficjalnych modeli przykładowych VRoid Studio (pixiv Inc.).

Licencja z plików VRM (hub.vroid.com): wolno zmieniać, rozpowszechniać i używać komercyjnie, podpis nie jest wymagany.
Te modele nie są objęte licencją MIT tego repozytorium (zob. assets/3d/models/hero/LICENSE.md).
Skrypt pobiera paczki z rejestru npm do katalogu VROID_CACHE (domyślnie /tmp/vroid), a people.py przerabia je na siatki gry.
"""
import io, json, os, struct, subprocess, tarfile, urllib.request
import numpy as np
import bpy
from PIL import Image
from scipy.ndimage import distance_transform_edt, label

CACHE = os.environ.get("VROID_CACHE", "/tmp/vroid"); NPM = "https://registry.npmjs.org/"
## Skrót: [paczka, plik w paczce, czy trzeba odwrócić przodem do -y]
SOURCES = dict(
    a=[NPM + "@v-idol/vidol-agent-sample-a/-/vidol-agent-sample-a-1.0.0.tgz", "package/model.vrm", True],      # AvatarSample_A
    b=[NPM + "@v-idol/vidol-agent-sample-b/-/vidol-agent-sample-b-1.0.0.tgz", "package/model.vrm", True],      # AvatarSample_B
    c=[NPM + "@v-idol/vidol-agent-sample-c/-/vidol-agent-sample-c-1.0.0.tgz", "package/model.vrm", True],      # AvatarSample_C
    p=[NPM + "dsh-vrm-companion/-/dsh-vrm-companion-0.1.0.tgz", "package/assets/placeholder.vrm", False],      # VRM1_Constraint_Twist_Sample
    v=[NPM + "dsh-plugin-vrmpet3d/-/dsh-plugin-vrmpet3d-0.1.6.tgz", "package/assets/models/SampleModel.vrm.br", True],      # Vita
)
BASE = dict(f=("a", 1.075), m=("c", 1.0))         # ciało i skala, żeby kobieta miała ok. 1,68 m, a mężczyzna 1,76 m
BONES = dict(Hips="pelvis", Spine="spine_01", Chest="spine_02", UpperChest="spine_03", Neck="neck_01", Head="head")
for _s, _c in (("L", "l"), ("R", "r")):
    for _a, _b in dict(Shoulder="clavicle", UpperArm="upperarm", LowerArm="lowerarm", Hand="hand", UpperLeg="thigh", LowerLeg="calf", Foot="foot", ToeBase="ball").items(): BONES[_s + "_" + _a] = _b + "_" + _c
    for _a, _b in dict(Index="index", Middle="middle", Ring="ring", Little="pinky", Thumb="thumb").items():
        for _k in (1, 2, 3): BONES["%s_%s%d" % (_s, _a, _k)] = "%s_0%d_%s" % (_b, _k, _c)
PARENT = dict(pelvis=None, spine_01="pelvis", spine_02="spine_01", spine_03="spine_02", neck_01="spine_03", head="neck_01")
for _c in "lr":
    PARENT.update({"clavicle_" + _c: "spine_03", "upperarm_" + _c: "clavicle_" + _c, "lowerarm_" + _c: "upperarm_" + _c, "hand_" + _c: "lowerarm_" + _c, "thigh_" + _c: "pelvis", "calf_" + _c: "thigh_" + _c, "foot_" + _c: "calf_" + _c, "ball_" + _c: "foot_" + _c})
    for _b in ("index", "middle", "ring", "pinky", "thumb"): PARENT.update({"%s_01_%s" % (_b, _c): "hand_" + _c, "%s_02_%s" % (_b, _c): "%s_01_%s" % (_b, _c), "%s_03_%s" % (_b, _c): "%s_02_%s" % (_b, _c)})

def fetch(k):
    url, inside, _ = SOURCES[k]; path = os.path.join(CACHE, k + ".glb")
    if not os.path.exists(path):
        os.makedirs(CACHE, exist_ok=True); raw = urllib.request.urlopen(url).read()
        with tarfile.open(fileobj=io.BytesIO(raw)) as t: data = t.extractfile(inside).read()
        if inside.endswith(".br"): data = subprocess.run(["node", "-e", "process.stdout.write(require('zlib').brotliDecompressSync(require('fs').readFileSync(0)))"], input=data, capture_output=True, check=True).stdout
        open(path, "wb").write(data)
    return path

_open = {}
def model(k):
    """Surowe siatki modelu: {nazwa materiału: słownik}, obrócone przodem do -y, w metrach z pliku."""
    if k in _open: return _open[k]
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=fetch(k)); s = np.array([-1, -1, 1]) if SOURCES[k][2] else np.ones(3); mats = {}
    ar = next(o for o in bpy.data.objects if o.type == "ARMATURE"); joint = {b: np.array(ar.matrix_world @ ar.data.bones["J_Bip_" + ("C_" if "_" not in a else "") + a].head_local) * s for a, b in BONES.items()}
    if SOURCES[k][2]: pass
    parent = {b.name: b.parent.name if b.parent else None for b in ar.data.bones}
    def bone(n):
        while n and n.replace("J_Bip_C_", "").replace("J_Bip_", "") not in BONES: n = parent.get(n)
        return BONES[n.replace("J_Bip_C_", "").replace("J_Bip_", "")] if n else "pelvis"
    for o in bpy.data.objects:
        if o.type != "MESH" or not o.data.uv_layers: continue
        me = o.data; me.calc_loop_triangles(); R = np.array(o.matrix_world.to_3x3()); P = np.array([o.matrix_world @ v.co for v in me.vertices]) * s; N = np.array([n.vector for n in me.corner_normals]) @ R.T * s
        keys = {}
        if me.shape_keys:
            base = np.empty(len(P) * 3); me.shape_keys.key_blocks[0].data.foreach_get("co", base)
            called = mimics(k)
            for t, kb in enumerate(me.shape_keys.key_blocks[1:]):
                q = np.empty(len(P) * 3); kb.data.foreach_get("co", q); d = (q - base).reshape(-1, 3) @ R.T * s
                if np.abs(d).max() > 1e-5: keys[called[t]] = d
        gn = [bone(g.name) for g in o.vertex_groups]; weights = [[(gn[g.group], g.weight) for g in v.groups] for v in me.vertices]
        uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers[0].data.foreach_get("uv", uv); uv = uv.reshape(-1, 2) * (1, -1) + (0, 1)
        tri = np.array([t.vertices for t in me.loop_triangles]); lo = np.array([t.loops for t in me.loop_triangles]); mi = np.array([t.material_index for t in me.loop_triangles])
        for i, m in enumerate(me.materials):
            q = mi == i; img = next((l.from_node.image for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED" for l in n.inputs["Base Color"].links if l.from_node.type == "TEX_IMAGE"), None) or next((n.image for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
            if q.any() and img is not None: mats[m.name] = dict(P=P, tri=tri[q], uv=uv[lo[q]], N=N[lo[q]], keys=keys, weights=weights, img=pixels(img))
    _open[k] = dict(mats=mats, joint=joint); return _open[k]

def mimics(k):
    """Nazwy min zapisane przy siatce twarzy; Blender pokazuje je tylko jako target_1, target_2…"""
    b = open(fetch(k), "rb").read(); j = json.loads(b[20:20 + struct.unpack("<I", b[12:16])[0]])
    for m in j["meshes"]:
        for names in ((m.get("extras") or {}).get("targetNames"), *[(p.get("extras") or {}).get("targetNames") for p in m["primitives"]]):
            if names: return ["Fcl_" + n.split("Fcl_")[-1].upper() for n in names]
    return []

def pixels(img):
    w, h = img.size; a = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(a); return a.reshape(h, w, 4)[::-1]          # sRGB, wiersz 0 na górze

def body(sex):
    """Ciało w układzie hero.py: (punkty, {"body": ściany}, kości, stawy, rodzice, wagi, kość główna)."""
    k, size = BASE[sex]; m = model(k); q = next(v for n, v in m["mats"].items() if "Body_00_SKIN" in n)
    ids = np.unique(q["tri"]); key = np.round(q["P"][ids] * 1e5).astype(np.int64); _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True); at = dict(zip(ids.tolist(), back.ravel().tolist()))
    P = q["P"][ids][first] * size; F = [tuple(at[v] for v in t) for t in q["tri"].tolist()]; F = [f for f in F if len(set(f)) == 3]; names = list(PARENT); W = np.zeros((len(P), len(names)))
    for i, src in enumerate(ids[first]):
        for b, w in q["weights"][src]: W[i, names.index(b)] += w
    W /= np.maximum(W.sum(1, keepdims=True), 1e-9); HD = {n: m["joint"][n] * size for n in names}; low = P[:, 2].min(); P[:, 2] -= low - .012
    for n in HD: HD[n] = HD[n] - (0, 0, low - .012)
    for c in "lr": HD["lowerarm_" + c][1] += .006          # w pozie T łokieć jest prosty, a ruch potrzebuje kierunku zgięcia
    return P, {"body": F}, names, HD, dict(PARENT), W, np.array([names[j] for j in W.argmax(1)])

# ---------- głowy ----------
EYES = ["FaceMouth", "EyeWhite", "EyeIris", "EyeHighlight", "FaceEyeline", "FaceEyelash", "FaceBrow"]
## Twarz: [model, domieszki min z modelu, (szerokość szczęki, wysokość oczu, rozstaw)]
FACES = dict(
    f=[["a", {}, (1, 1, 1)], ["b", dict(BRW_ANGRY=.35, MTH_FUN=.45), (.97, 1, 1)], ["v", dict(MTH_FUN=.35), (.97, .94, 1)], ["a", dict(BRW_ANGRY=.55, EYE_ANGRY=.35), (.93, .92, 1)], ["b", dict(BRW_SORROW=.4, EYE_SORROW=.4), (1.02, 1.05, 1)]],
    m=[["c", {}, (1, 1, 1)], ["c", dict(BRW_FUN=.6, MTH_FUN=.6), (.97, 1.22, 1)], ["c", dict(BRW_ANGRY=.7, MTH_DOWN=.4), (1.09, .95, 1)], ["c", dict(BRW_SORROW=.45, MTH_UP=.3), (.93, 1.30, 1)], ["c", dict(EYE_FUN=.25, MTH_FUN=.9, BRW_ANGRY=.25), (1.03, 1.05, 1)]])
## Usta z kreatora, jako klucze kształtu mouth_1…: [mina z modelu, ile jej, strona (0 obie), szerokość, wygięcie kącików w metrach]. Numer 0 to usta twarzy.
MOUTHS = [["FUN", .95, 0, 1.05, 0], ["JOY", .5, 0, 1, 0], ["FUN", 1.3, 1, 1, 0], ["FUN", .15, 0, .62, 0], ["FUN", .2, 0, 1.38, 0], ["FUN", 0, 0, 1.12, -.0012], ["FUN", 0, 0, .95, -.0036]]
## Fryzura z modelu: [model, fragmenty nazw materiałów, ile siatki zostaje]
HAIRS = dict(hair_short=["c", ["_HAIR"], .7], hair_fluffy=["v", ["HAIR_01", "HAIR_02", "HairBack"], .6], hair_bob=["a", ["_HAIR"], .7], hair_long=["p", ["HAIR"], .4], hair_tails=["b", ["HAIR_01", "HAIR_02", "HAIR_05"], .55])
IRISES = "abcv"          # wzory tęczówki mają ten sam układ uv, więc gra tylko przesuwa uv o kafelek
ZOOM = 1.24              # większa głowa jest czytelna z daleka
SIDE = 2048

def grey(c, a, low, gain=1.0):
    """Jasność tekstury przeskalowana tak, żeby najczęstszy ton był bielą: kolor nakłada dopiero gra."""
    l = c @ (.3, .55, .15); top = np.percentile(l[a > .5], 80); v = low + (1 - low) * np.clip(l / top * gain, 0, 1.0); return np.repeat(v[..., None], 3, 2)

def bleed(a):
    """Kolor wlany pod przezroczyste piksele, żeby brzegi nie miały ciemnej obwódki."""
    i = distance_transform_edt(a[..., 3] < .35, return_distances=False, return_indices=True); a = a.copy(); a[..., :3] = a[i[0], i[1], :3]; return a

def atlas(out):
    """Jedna tekstura dla obu płci. Zwraca {(model, materiał): funkcja uv -> uv w atlasie} i przesunięcie między tęczówkami."""
    img = np.zeros((SIDE, SIDE, 4), np.float32); img[:8, :8] = 1; x = y = row = 0; x = 12; where = {}; tiles = []
    want = set()
    for sex in FACES:
        for k, _, _ in FACES[sex]: want |= {(k, n) for n in model(k)["mats"] if any(e in n for e in EYES) and "Iris" not in n or "Face_00_SKIN" in n and k in "ac"}
    for k, names, _ in HAIRS.values(): want |= {(k, n) for n in model(k)["mats"] if any(e in n for e in names) and "HAIR" in n}
    want |= {(k, n) for k in IRISES for n in model(k)["mats"] if "Iris" in n}
    for key in want:
        q = model(key[0])["mats"][key[1]]; name = key[1]; c = q["img"]; h, w = c.shape[:2]; u = q["uv"]; iris = "Iris" in name; lo, hi = np.clip(u.reshape(-1, 2).min(0), 0, 1), np.clip(u.reshape(-1, 2).max(0), 0, 1)
        if iris or (u < -.01).any() or (u > 1.01).any(): lo, hi = np.zeros(2), np.ones(2)
        x0, y0 = np.maximum(0, np.floor(lo * (w, h)).astype(int) - 3); x1, y1 = np.minimum((w, h), np.ceil(hi * (w, h)).astype(int) + 3); c = c[y0:y1, x0:x1].copy()
        if "HAIR" in name: c[..., :3] = grey(c[..., :3], c[..., 3], .62)
        elif "Brow" in name: c[..., :3] = grey(c[..., :3], c[..., 3], .3, .5)
        elif iris: c[..., :3] = grey(c[..., :3], c[..., 3], .10, 1.3)
        elif "SKIN" in name:
            t = np.median(c[..., :3].reshape(-1, 3)[c[..., 3].ravel() > .9], 0); c[..., :3] = np.clip(c[..., :3] / t, 0, 1); yy = np.arange(y0, y1)[:, None, None] / h; dark = (c[..., :3].mean(2, keepdims=True) < .62) & (yy < .42); c[..., :3] = np.where(dark, 1.0, c[..., :3]); c[..., 3] = 1
        elif "Eyeline" in name or "Eyelash" in name:      # jedna ciemna kreska rzęs, bez kropek i kolorowych pasków
            l = c[..., :3].mean(2, keepdims=True); c[..., :3] = np.array([.24, .15, .19]) * (.75 + .6 * (0 if key[0] == "v" else l)); blobs, n = label(c[..., 3] > .4)
            if n: area = np.bincount(blobs.ravel())[1:]; c[..., 3] *= np.isin(blobs, 1 + np.nonzero(area > area.max() * .12)[0])
        elif "EyeWhite" in name: c[..., :3] = 1 - (1 - np.clip(c[..., :3].mean(2, keepdims=True) * (.98, .98, 1.0), 0, 1)) * .55
        elif "Highlight" in name: c[..., :3] = 1
        if "SKIN" in name: c[..., :3] = 1 - (1 - c[..., :3]) * np.where(yy < .42, 1, .6); line = (yy > .70) & (yy < .80) & (np.arange(x0, x1)[None, :, None] / w > .38) & (np.arange(x0, x1)[None, :, None] / w < .62) & (c[..., :3].mean(2, keepdims=True) < .93); c[..., :3] = np.where(line, np.array([.62, .36, .36]), c[..., :3])
        c = bleed(c); big = (400 if "HAIR" in name else 480 if "SKIN" in name else 360 if iris else 380) / w
        if "HAIR" in name: big = 176 / w if w <= 512 else 340 / w
        pw, ph = max(8, round((x1 - x0) * big)), max(8, round((y1 - y0) * big)); im = np.asarray(Image.fromarray((np.clip(c, 0, 1) * 255 + .5).astype(np.uint8)).resize((pw, ph), Image.LANCZOS), np.float32) / 255; tiles.append((ph, pw, key, im, np.array([x0, y0]), np.array([w, h]), (np.array([pw / (x1 - x0), ph / (y1 - y0)]))))
    irises = {}
    for ph, pw, key, im, o, wh, sc in sorted(tiles, key=lambda t: ("Iris" not in t[2][1], -t[0], t[2])):
        if x + pw > SIDE: x, y, row = 0, y + row + 4, 0
        if y + ph > SIDE: raise SystemExit("atlas jest za mały")
        img[y:y + ph, x:x + pw] = im; at = np.array([x, y]); x += pw + 4; row = max(row, ph); where[key] = lambda uv, at=at, o=o, wh=wh, sc=sc: (at + (uv * wh - o) * sc) / SIDE
        if "Iris" in key[1]: irises[key[0]] = at / SIDE
    print("atlas zajęty do wiersza", y + row, "z", SIDE, flush=True)
    if out: Image.fromarray((img * 255 + .5).astype(np.uint8)).save(os.path.join(out, "heads.png"))
    return where, [[float(q) for q in irises[k] - irises["a"]] for k in IRISES], {k: irises[k] - irises["a"] for k in IRISES}

def box_of(k):
    P = np.concatenate([q["P"][np.unique(q["tri"])] for n, q in model(k)["mats"].items() if "Face_00_SKIN" in n]); return P.min(0), P.max(0)

def soft(d, r): return np.exp(-(d / r) ** 2)

def heads(sex, head, out):
    """{część: [(punkty trójkątów, normalne, uv, grupa, wagi trójkątów, ile zostaje)]} dla twarzy i fryzur na ciele danej płci."""
    base, size = BASE[sex]; lo0, hi0 = box_of(base); where, shifts, shift = atlas(out); made = {}; pivot = model(base)["joint"]["head"]
    def place(k):
        lo, hi = box_of(k); f = (hi0[2] - lo0[2]) / (hi[2] - lo[2]); return lambda P: (P - ((lo[0] + hi[0]) / 2, lo[1], lo[2])) * f + ((lo0[0] + hi0[0]) / 2, lo0[1], lo0[2])
    finish = lambda P: ((P - pivot) * size) * ZOOM + head
    def rim(P, tri):
        e = {}
        for t in tri.tolist():
            for a, b in ((t[0], t[1]), (t[1], t[2]), (t[2], t[0])): e[(min(a, b), max(a, b))] = e.get((min(a, b), max(a, b)), 0) + 1
        return np.array(sorted({v for k, n in e.items() if n == 1 for v in k}))
    skin0 = next(q for n, q in model(base)["mats"].items() if "Face_00_SKIN" in n); edge0 = skin0["P"][rim(skin0["P"], skin0["tri"])]; edge0 = edge0[edge0[:, 1] > lo0[1] + .03]
    for i, (k, mix, (jaw, tall, _)) in enumerate(FACES[sex]):
        m = model(k); put = place(k); part = "face_%d" % i; hgt = hi0[2] - lo0[2]; mid = lo0[2] + hgt * .40; ex = .038 * hgt / .224
        skin = next(q for n, q in m["mats"].items() if "Face_00_SKIN" in n); Q = put(skin["P"]); r = rim(skin["P"], skin["tri"]); r = r[Q[r][:, 1] > lo0[1] + .03]; near = np.array([edge0[np.argmin(((edge0 - q) ** 2).sum(1))] - q for q in Q[r]]) if k != base else None
        for name, q in m["mats"].items():
            if not ("Face_00_SKIN" in name or any(e in name for e in EYES)): continue
            def pose(mouth=None):
                P = q["P"].copy()
                for key, w in mix.items():
                    d = q["keys"].get("Fcl_" + key)
                    if d is None: print("brak miny", k, key)
                    else: P += d * w * (0 if mouth and key in ("MTH_FUN", "MTH_JOY") else 1)
                if mouth:
                    key, w, side, wide, bend = mouth; joy = q["keys"].get("Fcl_MTH_JOY"); d = q["keys"].get("Fcl_MTH_" + key)
                    if d is not None: P += d * w * (np.clip(.5 + side * P[:, :1] / .012, 0, 1) if side else 1)
                    if joy is not None: on = np.clip(np.linalg.norm(joy, axis=1) / .006, 0, 1); P[:, 2] += on * bend * np.clip(np.abs(P[:, 0]) / .013, 0, 1.4) ** 2; P[:, 0] *= 1 + (wide - 1) * on
                P = put(P)
                z = (P[:, 2] - lo0[2]) / hgt; P[:, 0] *= 1 + (jaw - 1) * np.clip((.42 - z) / .25, 0, 1) * np.clip((lo0[1] + .10 - P[:, 1]) / .05, 0, 1)
                for s in (-1, 1):
                    w = soft(P[:, 0] - s * ex, .040) * soft(P[:, 2] - mid, .030) * (P[:, 1] < lo0[1] + .08); P[:, 2] += (P[:, 2] - mid) * (tall - 1) * w
                if near is not None:                   # brzeg twarzy musi trafić w szyję ciała
                    d2 = ((P[:, None] - Q[r][None]) ** 2).sum(2); w = np.exp(-d2 / .012 ** 2); P += (w[..., None] * near[None]).sum(1) / np.maximum(1, w.sum(1))[:, None]
                return P
            P = pose(); moved = np.stack([finish(pose(m)) - finish(P) for m in MOUTHS], 1)
            tri = q["tri"]; src = (k, name) if "Face_00_SKIN" not in name else ("a" if k != "c" else "c", next(n for n in model("a" if k != "c" else "c")["mats"] if "Face_00_SKIN" in n)); uv = where[src](q["uv"]) if "Iris" not in name else where[(k, name)](q["uv"]) - shift[k]
            group = "skin" if "SKIN" in name else "iris" if "Iris" in name else "hair" if "Brow" in name else "main"
            made.setdefault(part, []).append((finish(P)[tri], q["N"], uv, group, moved[tri], 1))
    for part, (k, names, keep) in HAIRS.items():
        put = place(k)
        for name, q in model(k)["mats"].items():
            if any(e in name for e in names) and "HAIR" in name:
                u = q["uv"].copy()
                if (u < -.01).any() or (u > 1.01).any(): u = np.clip(u - np.floor(u.mean(1, keepdims=True)), 0, 1)
                made.setdefault(part, []).append((finish(put(q["P"]))[q["tri"]], q["N"], where[(k, name)](u), "hair", None, keep))
    return made, shifts

def objects(made, rig, names, thin=1.0, tail=""):
    """Siatki w Blenderze: materiał =grupa, biały kolor wierzchołków (alfa .25 znaczy twarz) i wagi głowy, szyi i klatki."""
    head, neck = np.array(rig.data.bones["head"].head_local), np.array(rig.data.bones["neck_01"].head_local); done = []
    for part, jobs in made.items():
        P = np.concatenate([j[0] for j in jobs]).reshape(-1, 3); N = np.concatenate([j[1] for j in jobs]).reshape(-1, 3); uv = np.concatenate([j[2] for j in jobs]).reshape(-1, 2); g = [j[3] for j in jobs for _ in range(len(j[0]))]; keep = jobs[0][5] * thin
        key = np.round(np.concatenate([P * 2e4, uv * 8192], 1)).astype(np.int64); _, first, back = np.unique(key, axis=0, return_index=True, return_inverse=True); tri = back.ravel().reshape(-1, 3); seen = {}
        for q, k in zip(tri.tolist(), g):
            if len(set(q)) == 3: seen.setdefault(tuple(sorted(q)), (q, k))         # dwustronne ściany raz
        tri = [q for q, _ in seen.values()]; g = [k for _, k in seen.values()]; V, UV, NV = P[first], uv[first], N[first]; me = bpy.data.meshes.new(part); me.from_pydata(V.tolist(), [], tri); use = sorted(set(g))
        for q in use: me.materials.append(bpy.data.materials.get("=" + q) or bpy.data.materials.new("=" + q))
        me.polygons.foreach_set("material_index", [use.index(q) for q in g]); me.polygons.foreach_set("use_smooth", [True] * len(tri)); lay = me.uv_layers.new(name="UV"); loops = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", loops); lay.data.foreach_set("uv", np.stack([UV[loops][:, 0], 1 - UV[loops][:, 1]], 1).astype(np.float32).ravel())
        o = bpy.data.objects.new(part + tail, me); bpy.context.scene.collection.objects.link(o); hair = part.startswith("hair")
        if not hair: me.normals_split_custom_set_from_vertices((NV / (np.linalg.norm(NV, axis=1, keepdims=True) + 1e-9)).tolist())
        vg = {n: o.vertex_groups.new(name=n) for n in names}; drop = np.clip((neck[2] + .05 - V[:, 2]) / .17, 0, 1) if hair else np.zeros(len(V))
        for i in range(len(V)):
            d = float(drop[i])
            for n, x in (("head", 1 - d), ("neck_01", d * .4), ("spine_03", d * .6)):
                if x > .004: vg[n].add([i], x, "REPLACE")
        if not hair:
            o.shape_key_add(name="Basis"); D = np.concatenate([j[4] for j in jobs]).reshape(-1, len(MOUTHS), 3)[first]
            for m in range(len(MOUTHS)): kb = o.shape_key_add(name="mouth_%d" % (m + 1)); kb.data.foreach_set("co", (V + D[:, m]).ravel()); kb.value = 0
        if keep < 1: d = o.modifiers.new("d", "DECIMATE"); d.ratio = keep; bpy.context.view_layer.objects.active = o; bpy.ops.object.modifier_apply(modifier="d"); me = o.data
        lp = np.empty(len(me.loops), int); me.loops.foreach_get("vertex_index", lp); co = np.array([v.co for v in me.vertices])[lp]; tone = np.ones((len(lp), 4), np.float32); tone[:, 3] = 0 if hair else .25
        if not hair: lo, hi = co.min(0), co.max(0); tone[(co[:, 1] < lo[1] + .055) & (co[:, 2] > lo[2] + .1 * (hi[2] - lo[2])) & (np.abs(co[:, 0]) < .075), 3] = .35       # środek twarzy bez konturu
        c = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); c.data.foreach_set("color", tone.ravel()); me.color_attributes.active_color = c
        o.parent = rig; o.modifiers.new("a", "ARMATURE").object = rig; done.append(o); print(part, len(tri), "->", len(me.polygons), use, flush=True)
    return done
