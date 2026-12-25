"""Nocny blask budynków: zapalone szyby i ciepły odblask na ścianach wokół nich.

Użycie: python glow.py KATALOG [nazwy]          # maski szyb (ok. 2 min w 4 procesach, wymaga KIT)
        python glow.py --install KATALOG        # składa je z gotowymi rysunkami w assets/glow

W assets/glow kolor to światło, które gra dodaje w nocy, a alfa mówi, jak późno gaśnie dane okno (scripts/world/night_glow.gd).
"""
import glob, json, os, sys
import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter, label

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
NAMES = ["karczma", "kuznia", "ratusz", "dom_czerwony", "dom_fioletowy", "dom_niebieski", "dom_zielony", "latarnia",
         "zamek", "gildia", "katedra", "warownia", "stajnia", "wiatrak", "latarnia_morska", "kopalnia", "krypta", "pomnik",
         "chata_1", "chata_2", "dom_kamienny_1", "dom_kamienny_2", "kamienica_1", "kamienica_2", "kamienica_3", "kamienica_4",
         "stara_1", "stara_2", "stara_3", "stara_4", "stary_dom", "menhir_1", "menhir_2"]
PANE = np.array([255, 158, 58], np.float32)
DENSITY = 0.65      # tyle pikseli na piksel renderu; blask jest miękki, więc wystarczy mniej
LAST = 250          # alfa ognia i latarni, które nie gasną do rana

def darken(name):
    """Zamiast rysunku zostają same świecące powierzchnie: szyby białe, ogień w swoim kolorze."""
    import bpy
    for m in bpy.data.materials:
        b = m.node_tree and next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if not b: continue
        for key in ("Base Color", "Emission Color", "Emission Strength"):
            for l in list(b.inputs[key].links): m.node_tree.links.remove(l)
        b.inputs["Base Color"].default_value = (0, 0, 0, 1); b.inputs["Specular IOR Level"].default_value = 0
        if m.pass_index == 1: b.inputs["Emission Color"].default_value = (0, 0, 1, 1); b.inputs["Emission Strength"].default_value = 1      # czysty niebieski: szyba
        elif m.pass_index == 3: b.inputs["Emission Strength"].default_value = min(b.inputs["Emission Strength"].default_value, 1)
        else: b.inputs["Emission Strength"].default_value = 0

def render(name, out):
    import bpy, scenery
    def mask(path, *_):
        darken(name); s = bpy.context.scene; c = s.cycles
        for o in [o for o in s.collection.objects if o.type == "LIGHT"]: bpy.data.objects.remove(o)
        c.samples = 12; c.max_bounces = 0; c.diffuse_bounces = 0; c.transparent_max_bounces = 24; c.use_denoising = False
        s.render.filepath = path; bpy.ops.render.render(write_still=True)
    scenery.golden = mask; scenery.material.__globals__["_cache"].clear(); scenery.render(name, out)

def install(src):
    out = os.path.join(ROOT, "assets/glow"); os.makedirs(out, exist_ok=True)
    path = os.path.join(out, "offsets.json"); offsets = json.load(open(path)) if os.path.exists(path) else {}
    for file in sorted(glob.glob(os.path.join(src, "*.png"))):
        name = os.path.basename(file)[:-4]
        raw = np.asarray(Image.open(file).convert("RGB")).astype(np.float32); H, W = raw.shape[:2]
        if raw.max() < 40: print("bez świateł:", name); continue
        art = next(p for p in (os.path.join(ROOT, "assets", f, name + ".png") for f in ("tiles/buildings", "tiles/props", "world")) if os.path.exists(p))
        wall = np.asarray(Image.open(art).convert("RGBA").resize((W, H), Image.BILINEAR)).astype(np.float32)
        glass = np.where((raw[..., 2:] > 1.5 * raw[..., :1] + 8) & (raw[..., 1:2] < 0.5 * raw[..., 2:]), raw[..., 2:], 0) / 255
        fire = raw * (glass == 0); lamp = np.maximum(glass[..., 0], fire.max(2) / 255)
        # szyba jaśniejsza u dołu, gdzie w izbie stoi świeca
        parts, count = label(binary_dilation(lamp > 0.25, iterations=6)); tone = np.zeros((H, W), np.float32); order = np.zeros(count + 1, np.float32)
        rng = np.random.default_rng(sum(map(ord, name)))
        for i in range(1, count + 1):
            ys, xs = np.nonzero(parts == i); top, bottom = ys.min(), ys.max() + 1
            tone[ys, xs] = 0.62 + 0.38 * (ys - top) / (bottom - top)
            order[i] = LAST if fire[ys, xs].max() > glass[ys, xs].max() * 255 or name == "latarnia" else rng.uniform(180 if name == "karczma" else 70, 235)      # w karczmie siedzi się do późna
        light = PANE * glass * tone[..., None] + fire
        # odblask: światło szyb rozlane po ścianie i zabarwione jej kolorem
        small = light[::4, ::4]; pad = np.pad(small, ((0, 1), (0, 1), (0, 0)))
        spill = 2.2 * gaussian_filter(pad, (7, 7, 0)) + 4.2 * gaussian_filter(pad, (20, 20, 0))
        spill = np.stack([np.asarray(Image.fromarray(spill[..., k], "F").resize(((small.shape[1] + 1) * 4, (small.shape[0] + 1) * 4), Image.BILINEAR))[:H, :W] for k in range(3)], -1)
        solid = np.clip((wall[..., 3:] - 200) / 55, 0, 1)
        rgb = np.clip(light + spill * (wall[..., :3] / 255) * 1.25 * solid * (1 - np.clip(lamp, 0, 1)[..., None]), 0, 255)
        near = distance_transform_edt(parts == 0, return_distances=False, return_indices=True)
        late = gaussian_filter(order[parts[near[0], near[1]]], 5); late = np.where(parts > 0, order[parts], late)
        late[rgb.max(2) < 3] = 0
        ys, xs = np.nonzero(late); x0, y0, x1, y1 = xs.min(), ys.min(), xs.max() + 1, ys.max() + 1
        img = Image.fromarray(np.dstack([rgb, late]).astype(np.uint8)[y0:y1, x0:x1], "RGBA")
        size = (max(1, round(img.width * DENSITY)), max(1, round(img.height * DENSITY)))
        img = Image.merge("RGBA", [c.resize(size, Image.LANCZOS if i < 3 else Image.BILINEAR) for i, c in enumerate(img.split())]); img.save(os.path.join(out, name + ".png"))
        ox, oy = json.load(open(file[:-4] + ".json"))["origin"]
        offsets[name] = [round((x0 - ox) / 2, 1), round((y0 - oy) / 2, 1), round((x1 - x0) / 2, 1), round((y1 - y0) / 2, 1)]      # prostokąt w pikselach świata
    json.dump(dict(sorted(offsets.items())), open(path, "w"), indent=1)

if __name__ == "__main__":
    if sys.argv[1] == "--install": install(sys.argv[2])
    else:
        import kit, scenery, world
        scenery.BUILD.update(kit.BUILD_TOWN); world.BUILD.update(kit.BUILD_WORLD); scenery.BUILD.update(world.BUILD)
        os.makedirs(sys.argv[1], exist_ok=True)
        for n in sys.argv[2:] or NAMES: render(n, sys.argv[1]); print("gotowe", n, flush=True)
