"""Konie i pojazdy jako modele GLB dla tools/bake_people.gd. Kształty są w tools/blender/npc.py, tu dostają jasne barwy.

Użycie: python vehicles.py KATALOG [nazwa...]
Koń ma dziewięć siatek (postój i osiem klatek kłusa), pojazd stałe pudło i osobne koła.
"""
import colorsys, json, os, sys
import bpy
from mathutils import Matrix
sys.path.insert(0, os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "blender"))
import npc
from common import lin

HORSES = {"kon_gniady": ("#9a5f38", "#3a2620", None), "kon_siwy": ("#e6e0dc", "#a9a3b4", None),
          "jezdziec": ("#7d4a2e", "#2c1f22", "#8c3a5a"), "rycerz_konny": ("#d9d3cf", "#6c6878", "#3a5490")}
SEATS = []

def paint(color, *_, **__):
    """Zamiast faktur zwykły kolor. Ciemne barwy z dawnej wersji rozjaśniamy, nowe podane wyżej zostają."""
    h, s, v = colorsys.rgb_to_hsv(*[int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]); fixed = any(color in row for row in HORSES.values())
    if not fixed: s, v = min(.78, s * 1.08), min(1, .2 + v * .92)
    m = bpy.data.materials.new("p"); m["rgb"] = lin("#%02x%02x%02x" % tuple(round(c * 255) for c in colorsys.hsv_to_rgb(h, s, v)))[:3]; return m

def join(objs, name):
    """Skleja obiekty w jedną siatkę z kolorem w wierzchołkach."""
    deps = bpy.context.evaluated_depsgraph_get(); verts, faces, tints, smooth = [], [], [], []
    for o in objs:
        me = o.evaluated_get(deps).to_mesh(); base = len(verts); rgb = [tuple(m["rgb"]) for m in o.data.materials]
        verts += [o.matrix_world @ v.co for v in me.vertices]
        for p in me.polygons: faces.append([base + v for v in p.vertices]); tints.append(rgb[min(p.material_index, len(rgb) - 1)]); smooth.append(p.use_smooth)
    out = bpy.data.meshes.new(name); out.from_pydata(verts, [], faces); out.polygons.foreach_set("use_smooth", smooth)
    layer = out.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); out.color_attributes.active_color = layer
    for p in out.polygons:
        for i in p.loop_indices: layer.data[i].color = (*tints[p.index], 1)
    result = bpy.data.objects.new(name, out); return result

def main(name, out):
    npc.reset(8); npc.C.MATS.clear(); SEATS.clear(); parts = []; flat = Matrix.Identity(3)
    if name in HORSES:
        coat, mane, cloth = HORSES[name]; horse = npc.Horse(coat, mane, cloth)
        for i in range(9): horse.frame(None if i == 0 else (i - 1) / 8, flat); bpy.context.view_layer.update(); parts.append(join(horse.objs, "f%d" % i))
        old = list(horse.objs)
    else:
        wagon = npc.Wagon(name); bpy.context.view_layer.update(); parts.append(join(wagon.fixed, "pudlo")); old = list(wagon.fixed)
        for i, (objs, at) in enumerate(wagon.wheels): w = join(objs, "kolo%d" % i); w.location = at; parts.append(w); old += objs
        json.dump({"reach": wagon.reach, "seats": SEATS}, open(os.path.join(out, name + ".json"), "w"))
    for o in list(bpy.context.scene.objects): bpy.data.objects.remove(o)
    for o in parts: bpy.context.scene.collection.objects.link(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, name + ".glb"), export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_apply=False)

npc.paint = paint
npc.look = lambda *a, **k: None
npc.Wagon.seat = lambda s, spec, at: SEATS.append(at)
if __name__ == "__main__":
    os.makedirs(sys.argv[1], exist_ok=True)
    for n in sys.argv[2:] or [*HORSES, "kareta", "dorozka", "woz"]: main(n, sys.argv[1]); print("gotowe", n, flush=True)
