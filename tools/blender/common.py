"""Wspólne narzędzia do renderowania grafiki w Blenderze (moduł bpy).

Świat ma styl „malowanej złotej godziny”: Blender liczy tylko warstwy (kolor, słońce, normalne, głębia), a `golden()`
składa z nich obraz: ciepłe światło w trzech tonach, chłodny cień, plamy farby i delikatny kontur.
Własne modele opisują barwy w mrocznej palecie, a `day()` zamienia je na dzienne. Lochy i stare postacie zostają przy
mrocznej: `common.DAY = False` przed budową modelu.
"""
import colorsys, math, os, random
import bpy
import numpy as np
from PIL import Image
from scipy.ndimage import maximum_filter, binary_dilation, gaussian_filter, map_coordinates
from mathutils import Vector, Matrix

def reset(samples, threads=1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _cache.clear()
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = max(6, samples // 2) if DRAWN else samples
    s.cycles.use_denoising = DRAWN
    s.cycles.max_bounces = 3
    s.render.film_transparent = True
    s.render.threads_mode = "FIXED"
    s.render.threads = threads
    s.render.use_persistent_data = True
    s.view_settings.view_transform = "Standard"
    s.view_layers[0].material_override = None
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    return s

DAY = True
DRAWN = False     # lochy zostają przy jasnym rysunku, bo ciemność nadaje im gra (ustawia to dungeon.py)

def day(color):
    """Barwa z mrocznej palety jako dzienna: jaśniejsza i nasycona. Czerń (wnęki) zostaje czarna."""
    r, g, b = (int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)); h, s, v = colorsys.rgb_to_hsv(r, g, b)
    if v < 0.1: return color
    if DRAWN:
        if s < 0.13: h, s, v = h, s * 0.75, min(0.93, 0.42 + v * 0.82)         # kamień: jasny, prawie biały
        elif 0.2 < h < 0.52: h, s, v = min(h, 0.37), min(0.62, s + 0.24), min(0.9, 0.34 + v * 1.2)      # liście: żywa zieleń
        else: s, v = min(0.72, s * 1.1 + 0.02), min(0.96, 0.3 + v * 1.12)
    elif s < 0.13: h, s, v = h, s * 0.75, min(0.8, 0.32 + v * 0.72)          # kamień
    elif 0.2 < h < 0.52: h, s, v = min(h, 0.37), min(0.55, s + 0.16), min(0.75, 0.2 + v * 1.1)      # liście
    else: s, v = min(0.66, s * 1.05), min(0.85, 0.2 + v * 1.0)
    return "#" + "".join("%02x" % round(c * 255) for c in colorsys.hsv_to_rgb(h, s, v))

def lights(sun=3.2, ambient=0.55):
    s = bpy.context.scene
    w = bpy.data.worlds.new("w"); s.world = w; w.use_nodes = True; bg = w.node_tree.nodes["Background"]
    if DRAWN:
        bg.inputs[0].default_value = (0.56, 0.63, 0.9, 1); bg.inputs[1].default_value = ambient * 1.35
        suns = ((sun * 0.86, (1.0, 0.93, 0.8), (38, 0, -26)), (sun * 0.24, (0.45, 0.55, 1.0), (60, 0, 120)))
    elif DAY:        # jedno słońce o sile 1, kolory światła nadaje golden()
        bg.inputs[1].default_value = 0; w.light_settings.distance = 0.6; suns = ((math.pi, (1, 1, 1), SUN),)
    else:
        bg.inputs[0].default_value = (0.35, 0.4, 0.62, 1); bg.inputs[1].default_value = ambient
        suns = ((sun, (1.0, 0.86, 0.68), (48, 0, -18)), (sun * 0.28, (0.45, 0.55, 1.0), (60, 0, 120)))
    for energy, color, rot in suns:
        l = bpy.data.lights.new("sun", "SUN"); l.energy = energy; l.color = color; l.angle = math.radians(1 if DAY and not DRAWN else 4)
        o = bpy.data.objects.new("sun", l); s.collection.objects.link(o)
        o.rotation_euler = [math.radians(a) for a in rot]

SUN = (37, 0, -24)       # słońce z lewej, trochę od przodu

def shade_reach(p):
    """Miejsce na ziemi, w które pada cień punktu p (słońce z lights())."""
    d = Matrix.Rotation(math.radians(SUN[2]), 3, "Z") @ Matrix.Rotation(math.radians(SUN[0]), 3, "X") @ Vector((0, 0, -1))
    return p + d * (max(0, p.z) / -d.z)

def lin(hexcolor):
    def f(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(int(hexcolor[i:i + 2], 16) / 255) for i in (1, 3, 5)) + (1.0,)

_cache = {}

def material(color, rough=0.85, var=0.25, scale=6.0, bump=0.25, metal=0.0, bricks=None, stretch=(1, 1, 1)):
    """Materiał z plamami koloru i nierównością; bricks=(szerokość, wysokość) daje mur."""
    if DAY: color, rough, var, scale, bump, metal = day(color), 0.95, var * 0.42, scale * 0.7, bump * 0.12, 0.0
    key = (color, rough, var, scale, bump, metal, bricks, stretch)
    if key in _cache and _cache[key].name in bpy.data.materials:
        return _cache[key]
    m = bpy.data.materials.new("m"); m.use_nodes = True
    nt = m.node_tree; n = nt.nodes; L = nt.links.new
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    if not DAY and rough > 0.5: b.inputs["Specular IOR Level"].default_value = 0.08     # w lochach czerń ma być czarna, nie szara od nieba
    geo = n.new("ShaderNodeNewGeometry")
    mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
    L(geo.outputs["Position"], mp.inputs["Vector"])
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = scale; noise.inputs["Detail"].default_value = 6; noise.inputs["Roughness"].default_value = 0.65
    L(mp.outputs[0], noise.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    base = lin(color)
    ramp.color_ramp.elements[0].position = 0.32; ramp.color_ramp.elements[1].position = 0.7
    if DAY:      # malowane plamy zamiast ziarna
        noise.inputs["Detail"].default_value = 2; noise.inputs["Roughness"].default_value = 0.4
        ramp.color_ramp.elements[0].position = 0.44; ramp.color_ramp.elements[1].position = 0.54
    ramp.color_ramp.elements[0].color = tuple(c * (1 - var * 1.6) for c in base[:3]) + (1,)
    ramp.color_ramp.elements[1].color = tuple(min(1, c * (1 + var)) for c in base[:3]) + (1,)
    L(noise.outputs["Fac"], ramp.inputs["Fac"])
    color_out = ramp.outputs["Color"]; height = noise.outputs["Fac"]
    if bricks:
        # cegły liczone po ścianie: (x+y, z)
        sep = n.new("ShaderNodeSeparateXYZ"); L(geo.outputs["Position"], sep.inputs[0])
        add = n.new("ShaderNodeMath"); L(sep.outputs[0], add.inputs[0]); L(sep.outputs[1], add.inputs[1])
        comb = n.new("ShaderNodeCombineXYZ"); L(add.outputs[0], comb.inputs[0]); L(sep.outputs[2], comb.inputs[1])
        br = n.new("ShaderNodeTexBrick")
        br.inputs["Scale"].default_value = 1.0
        br.inputs["Brick Width"].default_value = bricks[0]; br.inputs["Row Height"].default_value = bricks[1]
        br.inputs["Mortar Size"].default_value = bricks[1] * 0.09
        br.inputs["Color1"].default_value = (1.15, 1.12, 1.1, 1); br.inputs["Color2"].default_value = (0.62, 0.64, 0.68, 1)
        br.inputs["Mortar"].default_value = (0.3, 0.28, 0.27, 1)
        if DAY:
            br.inputs["Color1"].default_value = (1.08, 1.06, 1.02, 1); br.inputs["Color2"].default_value = (0.78, 0.79, 0.86, 1)
            br.inputs["Mortar"].default_value = (0.5, 0.46, 0.5, 1); br.inputs["Mortar Size"].default_value = bricks[1] * 0.07
        L(comb.outputs[0], br.inputs["Vector"])
        mix = n.new("ShaderNodeMix"); mix.data_type = "RGBA"; mix.blend_type = "MULTIPLY"; mix.inputs[0].default_value = 1
        L(color_out, mix.inputs[6]); L(br.outputs["Color"], mix.inputs[7]); color_out = mix.outputs[2]
        sub = n.new("ShaderNodeMath"); sub.operation = "SUBTRACT"; L(noise.outputs["Fac"], sub.inputs[0]); L(br.outputs["Fac"], sub.inputs[1]); height = sub.outputs[0]
    L(color_out, b.inputs["Base Color"])
    bm = n.new("ShaderNodeBump"); bm.inputs["Strength"].default_value = min(1, bump * 2); bm.inputs["Distance"].default_value = 0.05 * (1 if bump else 0)
    L(height, bm.inputs["Height"]); L(bm.outputs[0], b.inputs["Normal"])
    _cache[key] = m
    return m

def emission(color, strength=1.6):
    m = bpy.data.materials.new("e"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0, 0, 0, 1)
    if DAY: m.pass_index = 3
    b.inputs["Emission Color"].default_value = lin(color); b.inputs["Emission Strength"].default_value = strength
    return m

def mesh(verts, faces, mat, smooth=False, name="o"):
    me = bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts], [], faces); me.update()
    if smooth:
        for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o)
    o.data.materials.append(mat)
    return o

BOX_F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]

def box(center, size, mat, rot=(0, 0, 0), bevel=0.0):
    # ściany dwóch brył w jednej płaszczyźnie dają czarne plamy, więc każda bryła jest odrobinę większa od innej
    more = 0.0003 + 0.00012 * (len(bpy.data.objects) * 7 % 11); hx, hy, hz = (s / 2 + more for s in size)
    vs = [Vector((x * hx, y * hy, z * hz)) for z in (-1, 1) for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    R = Matrix.Rotation(rot[2], 3, "Z") @ Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X")
    o = mesh([R @ v + Vector(center) for v in vs], BOX_F, mat)
    if bevel:
        md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = 2
    return o

def beam(a, b, w, mat, h=None, bevel=0.008):
    a = Vector(a); b = Vector(b); d = b - a
    q = d.to_track_quat("X", "Z")
    e = q.to_euler()
    return box((a + b) / 2, (d.length, w, h or w), mat, (e.x, e.y, e.z), bevel)

def tube(a, b, r0, r1, mat, n=10, caps=True, smooth=True):
    a = Vector(a); b = Vector(b); d = (b - a).normalized(); q = d.to_track_quat("Z", "Y")
    vs = []
    for p, r in ((a, r0), (b, r1)):
        for i in range(n):
            t = 2 * math.pi * i / n
            vs.append(p + q @ Vector((math.cos(t) * r, math.sin(t) * r, 0)))
    fs = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    if caps:
        fs += [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    return mesh(vs, fs, mat, smooth)

def ball(center, r, mat, sub=3, jitter=0.0, scale=(1, 1, 1), rng=random):
    import bmesh
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=r)
    for v in bm.verts:
        k = 1 + rng.uniform(-jitter, jitter)
        v.co = Vector((v.co.x * scale[0] * k, v.co.y * scale[1] * k, v.co.z * scale[2] * k)) + Vector(center)
    me = bpy.data.meshes.new("b"); bm.to_mesh(me); bm.free()
    if not jitter:
        for p in me.polygons: p.use_smooth = True
    o = bpy.data.objects.new("b", me); bpy.context.scene.collection.objects.link(o); me.materials.append(mat)
    return o

# ---------- złota godzina ----------
# pass_index materiału: 1 szyba, 2 liście, 3 ogień
SUN_COLOR, SHADE_COLOR = (1.30, 0.96, 0.62), (0.27, 0.27, 0.44)
ROOM_SUN, ROOM_SHADE = (1.05, 0.76, 0.50), (0.44, 0.34, 0.34)

def layers(path, samples=16):
    """Warstwy renderu jako słownik tablic numpy."""
    import OpenEXR
    s = bpy.context.scene; vl = s.view_layers[0]; c = s.cycles
    s.render.engine = "CYCLES"; c.samples = samples; c.max_bounces = 0; c.diffuse_bounces = 0; c.transparent_max_bounces = 24; c.use_denoising = False
    for a in ("diffuse_color", "diffuse_direct", "normal", "z", "position", "material_index", "ambient_occlusion", "emit"): setattr(vl, "use_pass_" + a, True)
    f = s.render.image_settings
    if hasattr(f, "media_type"): f.media_type = "MULTI_LAYER_IMAGE"
    f.file_format = "OPEN_EXR_MULTILAYER"; f.color_depth = "32"
    s.render.filepath = path; bpy.ops.render.render(write_still=True)
    d = {k.split(".", 1)[1]: v.pixels for part in OpenEXR.File(path).parts for k, v in part.channels.items()}
    os.remove(path); return d

def _noise(pos, scale, seed):
    """Szum w przestrzeni świata, więc plamy farby leżą na powierzchniach."""
    r = np.random.default_rng(seed).random((256, 256)).astype(np.float32); p = pos * 2 / scale     # 2 metry modeli na kafelek
    return map_coordinates(r, [(p[..., 1] + p[..., 2]) % 256, (p[..., 0] + p[..., 2] * 0.7) % 256], order=1, mode="grid-wrap") - 0.5

def _step(x, t, soft): return np.clip((x - t) / soft + 0.5, 0, 1)

def _srgb(c): c = np.clip(c, 0, 1); return np.where(c < 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)

def golden(path, ground=None, room=False, snow=False, shadow=0.62):
    """Render sceny w stylu złotej godziny. ground: płaszczyzna, która zbiera cień (osobny render), shadow: jego siła."""
    s = bpy.context.scene; exr = path[:-4] + ".exr"
    if ground: ground.hide_render = True
    d = layers(exr); alpha = np.clip(d["Combined"][..., 3] if d["Combined"].shape[-1] > 3 else d["Combined.A"], 0, 1); k = 1 / np.maximum(alpha, 1e-4)
    colour = d["Diffuse Color"][..., :3] * k[..., None]; emit = d["Emission"][..., :3] * k[..., None]
    lit = gaussian_filter(d["Diffuse Direct"][..., 0], 0.7) / np.maximum(gaussian_filter((alpha > 0.02).astype(np.float32), 0.7), 0.3); ao = np.clip(d["Ambient Occlusion"][..., 0] * k, 0, 1)
    nrm = np.stack([d["Normal." + c] for c in "XYZ"], -1); nrm = nrm / np.maximum(np.linalg.norm(nrm, axis=-1, keepdims=True), 1e-4)
    pos = np.stack([d["Position." + c] for c in "XYZ"], -1) * k[..., None]; mid = np.rint(d["Material Index.X"]).astype(np.uint8)
    z = np.where(alpha > 0.3, np.minimum(d["Depth.Z"], 90), 90)
    paint = _noise(pos, 0.5, 1) * 0.7 + _noise(pos, 0.13, 2) * 0.3
    colour = np.where((mid == 2)[..., None], colour * 1.45, colour)      # liście z paczek są ciemne
    if snow:         # czapy śniegu na tym, co patrzy w górę
        cap = _step(nrm[..., 2] + _noise(pos, 0.5, 4) * 0.7, 0.30, 0.25)[..., None]; colour = colour * (1 - cap) + np.array([0.72, 0.80, 0.92]) * cap
    grey = (colour @ np.array([0.2126, 0.7152, 0.0722], np.float32))[..., None]
    a = np.clip(grey + (colour - grey) * 0.95, 0, None) * (1 + paint[..., None] * 0.38 + _noise(pos, 0.06, 9)[..., None] * 0.12)
    l = lit + _noise(pos, 0.22, 5) * 0.14
    t = (_step(l, 0.10, 0.14) * 0.45 + _step(l, 0.38, 0.14) * 0.35 + _step(l, 0.68, 0.14) * 0.2)[..., None]
    sun, shade = (ROOM_SUN, ROOM_SHADE) if room else (SUN_COLOR, SHADE_COLOR)
    c = a * (np.array(shade) * (0.45 + 0.55 * ao[..., None]) * (1 - t) + np.array(sun) * t) + emit
    edge = np.zeros(z.shape, bool)
    for ax in (0, 1):
        bend = (nrm * np.roll(nrm, 1, ax)).sum(-1) < 0.4
        edge |= (np.abs(np.roll(z, 1, ax) + np.roll(z, -1, ax) - 2 * z) > 0.175) | (bend & (mid != 2))
    edge &= ~((mid == 2) & ~binary_dilation(mid != 2, iterations=2))
    c = c * (1 - gaussian_filter(edge.astype(np.float32), 0.45)[..., None] * 0.35)
    out = np.dstack([_srgb(c) * 255, alpha * 255])
    if ground:       # cień na ziemi: osobna warstwa pod rysunkiem
        ground.hide_render = False
        for o in s.collection.objects:
            if o.type == "MESH" and o != ground: o.visible_camera = False
        s.render.resolution_percentage = 50; g = layers(exr, 12); s.render.resolution_percentage = 100      # cień jest miękki, wystarczy połowa
        free = g["Diffuse Direct"][..., 0]; dark = gaussian_filter(np.clip(1 - free / max(float(np.percentile(free, 99.5)), 1e-3), 0, 1), 0.5) * shadow
        near = gaussian_filter(np.clip(1 - g["Ambient Occlusion"][..., 0], 0, 1), 1.5) * 0.45 - 0.05
        dark = np.maximum(np.where(dark < 0.08, 0, dark), np.clip(near, 0, 0.4)).astype(np.float32)
        dark = np.asarray(Image.fromarray(dark, "F").resize((alpha.shape[1], alpha.shape[0]), Image.BILINEAR))
        total = alpha + dark * (1 - alpha); f = (alpha / np.maximum(total, 1e-4))[..., None]
        out[..., :3] = out[..., :3] * f + np.array([13, 9, 28]) * (1 - f); out[..., 3] = total * 255
    out[out[..., 3] < 6] = 0
    Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8), "RGBA").save(path)

# ---------- starszy, jasny styl rysunkowy (tylko lochy: DRAWN = True) ----------
def _normals():
    """Materiał zastępczy: normalna i odległość od kamery zamiast koloru."""
    m = bpy.data.materials.new("n"); m.use_nodes = True; nt = m.node_tree; n = nt.nodes; L = nt.links.new
    geo = n.new("ShaderNodeNewGeometry"); tr = n.new("ShaderNodeVectorTransform"); tr.vector_type = "NORMAL"; tr.convert_from = "WORLD"; tr.convert_to = "CAMERA"
    L(geo.outputs["Normal"], tr.inputs[0]); cam = n.new("ShaderNodeCameraData"); sep = n.new("ShaderNodeSeparateXYZ"); L(tr.outputs[0], sep.inputs[0])
    comb = n.new("ShaderNodeCombineXYZ")
    for i in (0, 1):
        k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY_ADD"; k.inputs[1].default_value = 0.5; k.inputs[2].default_value = 0.5; L(sep.outputs[i], k.inputs[0]); L(k.outputs[0], comb.inputs[i])
    k = n.new("ShaderNodeMath"); k.operation = "MULTIPLY_ADD"; k.inputs[1].default_value = 1 / 40; k.inputs[2].default_value = -10 / 40; L(cam.outputs["View Z Depth"], k.inputs[0]); L(k.outputs[0], comb.inputs[2])
    e = n.new("ShaderNodeEmission"); L(comb.outputs[0], e.inputs[0]); L(e.outputs[0], n["Material Output"].inputs["Surface"])
    return m

def render_drawn(path, step=0.07, ink=0.62, rim=True):
    """Render z cienkim, ciemnym konturem na krawędziach brył. step: od jakiego uskoku w głąb jest kreska."""
    s = bpy.context.scene; s.render.filepath = path; bpy.ops.render.render(write_still=True)
    if not DAY: return
    raw = path[:-4] + "_n.png"; samples = s.cycles.samples; s.cycles.samples = 1; s.cycles.use_denoising = False; s.view_layers[0].material_override = _normals()
    s.view_settings.view_transform = "Raw"; s.render.image_settings.color_depth = "16"; s.render.filter_size = 0.01
    for o in s.collection.objects:
        if o.is_shadow_catcher: o.hide_render = True
    s.render.filepath = raw; bpy.ops.render.render(write_still=True)
    s.cycles.samples = samples; s.cycles.use_denoising = True; s.view_layers[0].material_override = None; s.view_settings.view_transform = "Standard"; s.render.image_settings.color_depth = "8"
    img = bpy.data.images.load(raw); W, H = img.size; img.colorspace_settings.name = "Non-Color"; buf = np.empty(W * H * 4, np.float32); img.pixels.foreach_get(buf)
    n = buf.reshape(H, W, 4)[::-1]; bpy.data.images.remove(img); os.remove(raw)
    solid = n[..., 3] > 0.5; z = np.where(solid, n[..., 2] * 40, 60.0); nx, ny = n[..., 0] * 2 - 1, n[..., 1] * 2 - 1; edge = np.zeros((H, W), np.float32)
    for dy, dx in ((0, 1), (1, 0)):
        a = (slice(0, H - dy), slice(0, W - dx)); b = (slice(dy, H), slice(dx, W)); dz = z[b] - z[a]
        far = np.clip((np.abs(dz) - step) / step, 0, 1) * (rim | (solid[a] & solid[b])); bend = np.clip((np.hypot(nx[b] - nx[a], ny[b] - ny[a]) - 0.75) * 1.2, 0, 0.45) * (solid[a] & solid[b])
        e = np.maximum(far, bend); near_a = dz > 0       # kreska leży na bliższej bryle
        edge[a] = np.maximum(edge[a], np.where(near_a | (far == 0), e, 0)); edge[b] = np.maximum(edge[b], np.where(near_a, 0, e))
    edge = np.maximum(edge, 0.55 * maximum_filter(edge, 3)) * solid
    c = np.asarray(Image.open(path).convert("RGBA")).astype(np.float32); line = c[..., :3] * 0.34 + np.array([26, 14, 34]) * 0.5
    c[..., :3] += (line - c[..., :3]) * (edge * ink / 0.62 * 0.8)[..., None]
    Image.fromarray(np.clip(c, 0, 255).astype(np.uint8), "RGBA").save(path)
