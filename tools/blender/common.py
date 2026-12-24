"""Wspólne narzędzia do renderowania grafiki w Blenderze (moduł bpy)."""
import math, random
import bpy
from mathutils import Vector, Matrix

def reset(samples, threads=1):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = samples
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 3
    s.render.film_transparent = True
    s.render.threads_mode = "FIXED"
    s.render.threads = threads
    s.render.use_persistent_data = True
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    return s

def lights(sun=3.2, ambient=0.55):
    s = bpy.context.scene
    w = bpy.data.worlds.new("w"); s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes["Background"]
    bg.inputs[0].default_value = (0.35, 0.4, 0.62, 1); bg.inputs[1].default_value = ambient
    for energy, color, rot in ((sun, (1.0, 0.86, 0.68), (48, 0, -18)), (sun * 0.28, (0.45, 0.55, 1.0), (60, 0, 120))):
        l = bpy.data.lights.new("sun", "SUN"); l.energy = energy; l.color = color; l.angle = math.radians(4)
        o = bpy.data.objects.new("sun", l); s.collection.objects.link(o)
        o.rotation_euler = [math.radians(a) for a in rot]

def lin(hexcolor):
    def f(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return tuple(f(int(hexcolor[i:i + 2], 16) / 255) for i in (1, 3, 5)) + (1.0,)

_cache = {}

def material(color, rough=0.85, var=0.25, scale=6.0, bump=0.25, metal=0.0, bricks=None, stretch=(1, 1, 1)):
    """Materiał z plamami koloru i nierównością; bricks=(szerokość, wysokość) daje mur."""
    key = (color, rough, var, scale, bump, metal, bricks, stretch)
    if key in _cache and _cache[key].name in bpy.data.materials:
        return _cache[key]
    m = bpy.data.materials.new("m"); m.use_nodes = True
    nt = m.node_tree; n = nt.nodes; L = nt.links.new
    b = n["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    geo = n.new("ShaderNodeNewGeometry")
    mp = n.new("ShaderNodeMapping"); mp.inputs["Scale"].default_value = stretch
    L(geo.outputs["Position"], mp.inputs["Vector"])
    noise = n.new("ShaderNodeTexNoise"); noise.inputs["Scale"].default_value = scale; noise.inputs["Detail"].default_value = 6; noise.inputs["Roughness"].default_value = 0.65
    L(mp.outputs[0], noise.inputs["Vector"])
    ramp = n.new("ShaderNodeValToRGB")
    base = lin(color)
    ramp.color_ramp.elements[0].position = 0.32; ramp.color_ramp.elements[1].position = 0.7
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
    hx, hy, hz = (s / 2 for s in size)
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
