"""Materiały postaci i potworów (zabrudzenia, przetarcia, wypukłość) oraz ich wypalanie do dwóch tekstur.

NAZWA_a.png: kolor, w alfie metal. NAZWA_n.png: R, G normalna, B szorstkość, A zacienienie.
"""
import math
import numpy as np
import bpy

def lin(h): return tuple(((int(h[i:i + 2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (1, 3, 5)) + (1,)

def surface(m, c0, c1, metal, rough, wear, sc, bump, pattern=None, dirt=.85):
    """Buduje węzły materiału m. c0, c1: kolory plam; wear: (kolor, siła) przetarć na krawędziach;
    sc: skala szumu; pattern: „mail” (kolczuga), „cloth” (splot) albo „fur” (sierść)."""
    col3 = lambda c: lin(c) if isinstance(c, str) else tuple(c[:3]) + (1,)
    (cw, amount) = wear; m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes.new, nt.links.new; bs = nt.nodes["Principled BSDF"]; mo = nt.nodes["Material Output"]
    def math_(op, a, b=0.0, clamp=True):
        q = N("ShaderNodeMath"); q.operation = op; q.use_clamp = clamp
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)): q.inputs[i].default_value = v
            else: L(v, q.inputs[i])
        return q.outputs[0]
    def mixc(f, a, b):
        q = N("ShaderNodeMix"); q.data_type = "RGBA"
        for i, v in ((0, f), (6, a), (7, b)):
            if isinstance(v, (int, float, tuple)): q.inputs[i].default_value = v
            else: L(v, q.inputs[i])
        return q.outputs[2]
    co = N("ShaderNodeTexCoord").outputs["Object"]
    def noise(s, d=6, r=.62, st=None):
        q = N("ShaderNodeTexNoise"); q.inputs["Scale"].default_value = s; q.inputs["Detail"].default_value = d; q.inputs["Roughness"].default_value = r
        if st: mp = N("ShaderNodeMapping"); mp.inputs["Scale"].default_value = st; L(co, mp.inputs[0]); L(mp.outputs[0], q.inputs["Vector"])
        else: L(co, q.inputs["Vector"])
        return q.outputs[0]
    big, fine = noise(sc), noise(sc * 9, 4); scratch = noise(sc * 5, 5, .7, (1, 1, .08))
    ao = N("ShaderNodeAmbientOcclusion"); ao.samples = 8; ao.inputs["Distance"].default_value = .05; aov = ao.outputs["AO"]
    bv = N("ShaderNodeBevel"); bv.samples = 6; bv.inputs["Radius"].default_value = .006; ge = N("ShaderNodeNewGeometry"); dt = N("ShaderNodeVectorMath"); dt.operation = "DOT_PRODUCT"; L(bv.outputs[0], dt.inputs[0]); L(ge.outputs["Normal"], dt.inputs[1])
    edge = math_("MULTIPLY", math_("SUBTRACT", 1.0, dt.outputs["Value"]), 7.0); edge = math_("MULTIPLY", math_("ADD", edge, math_("MULTIPLY", math_("SUBTRACT", scratch, .62), 4.0)), amount)
    sm_ = math_("MULTIPLY", math_("SUBTRACT", big, .36), 3.2); col = mixc(sm_, col3(c1), col3(c0)); col = mixc(math_("MULTIPLY", edge, math_("ADD", fine, .3)), col, col3(cw))
    grime = math_("SUBTRACT", 1.0, math_("POWER", aov, 1.6)); col = mixc(math_("MULTIPLY", grime, dirt), col, lin("#120d0a"))
    height = math_("ADD", math_("MULTIPLY", big, .6), math_("MULTIPLY", fine, .4)); ro = math_("ADD", math_("SUBTRACT", rough + .18, math_("MULTIPLY", sm_, .2)), math_("MULTIPLY", grime, .35)); ro = math_("SUBTRACT", ro, math_("MULTIPLY", edge, .1))
    if pattern == "mail":
        w = []
        for ax in ((620, 0, 300), (0, 620, -300)):
            dp = N("ShaderNodeVectorMath"); dp.operation = "DOT_PRODUCT"; dp.inputs[1].default_value = ax; L(co, dp.inputs[0]); w.append(math_("SINE", dp.outputs["Value"], 0, False))
        z = N("ShaderNodeVectorMath"); z.operation = "DOT_PRODUCT"; z.inputs[1].default_value = (0, 0, 700); L(co, z.inputs[0]); q = math_("ADD", math_("MULTIPLY", math_("ADD", w[0], w[1], False), .25, False), math_("MULTIPLY", math_("SINE", z.outputs["Value"], 0, False), .3, False), False); height = math_("ADD", q, .5); col = mixc(height, lin("#0c0c0e"), col); bump = .8
    if pattern == "cloth": height = math_("ADD", height, math_("MULTIPLY", noise(260, 2), .5))
    if pattern == "fur":     # włosy biegną od łba do ogona
        hair = noise(70, 4, .7, (1, .1, 1)); height = math_("ADD", math_("MULTIPLY", hair, 1.0), math_("MULTIPLY", big, .3)); col = mixc(math_("MULTIPLY", math_("SUBTRACT", hair, .42), 3.0), mixc(.55, col, (0, 0, 0, 1)), col); bump = 1.0
    bp = N("ShaderNodeBump"); bp.inputs["Strength"].default_value = bump; bp.inputs["Distance"].default_value = .004 if pattern != "fur" else .012; L(height, bp.inputs["Height"]); L(bv.outputs[0], bp.inputs["Normal"]); L(bp.outputs[0], bs.inputs["Normal"])
    cmb = N("ShaderNodeCombineColor"); L(ro, cmb.inputs[0]); L(math_("POWER", aov, .9), cmb.inputs[1]); cmb.inputs[2].default_value = metal
    e1, e2 = N("ShaderNodeEmission"), N("ShaderNodeEmission"); L(col, e1.inputs[0]); L(cmb.outputs[0], e2.inputs[0]); t = N("ShaderNodeTexImage"); nt.nodes.active = t
    return nt, t, e1.outputs[0], e2.outputs[0], bs.outputs[0], mo.inputs[0]

def maps(ob, mats, size, path, area_weight=.3, angle=62):
    """Rozkłada UV i zapisuje PATH_a.png oraz PATH_n.png. mats: wyniki surface() dla materiałów obiektu."""
    from PIL import Image
    sc = bpy.context.scene; sc.render.engine = "CYCLES"; sc.cycles.samples = 16; sc.cycles.use_denoising = False; sc.render.threads_mode = "AUTO"
    for o in sc.objects: o.select_set(o == ob)
    bpy.context.view_layer.objects.active = ob; ob.data.uv_layers.new(name="UVMap"); bpy.ops.object.mode_set(mode="EDIT"); bpy.ops.mesh.select_all(action="SELECT"); bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=.0015, area_weight=area_weight); bpy.ops.object.mode_set(mode="OBJECT")
    res = {}
    for key, k, kind in (("col", 2, "EMIT"), ("orm", 3, "EMIT"), ("nrm", 4, "NORMAL")):
        img = bpy.data.images.new(key, size, size, float_buffer=True)
        for s in mats: s[1].image = img; s[0].links.new(s[k], s[5])
        bpy.ops.object.bake(type=kind, margin=6); a = np.empty(size * size * 4, np.float32); img.pixels.foreach_get(a); res[key] = a.reshape(size, size, 4)[::-1, :, :3]; print("wypalone", key, flush=True)
    c = np.clip(res["col"], 0, 1); c = np.where(c < .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055); o = np.clip(res["orm"], 0, 1); n = np.clip(res["nrm"], 0, 1)
    save = lambda f, *ch: Image.fromarray((np.stack(ch, -1) * 255 + .5).astype(np.uint8)).save(path + f)
    save("_a.png", c[..., 0], c[..., 1], c[..., 2], o[..., 2]); save("_n.png", n[..., 0], n[..., 1], o[..., 0], o[..., 1])
