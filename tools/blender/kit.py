"""Budynki, rośliny, rekwizyty i pokoje złożone z modeli Quaternius (CC0), w tym samym rzucie co reszta świata.

Modele nie leżą w repozytorium. Zmienna KIT wskazuje folder z podfolderami `village`, `nature` i `props`
(pliki glTF z paczek Medieval Village, Stylized Nature i Fantasy Props MegaKit, wersja Standard), domyślnie /tmp/kit.
Funkcje podmieniają wpisy w `scenery.BUILD` i `world.BUILD`; układ jak w scenery.py (P, 1 jednostka = 1 kafelek).
"""
import math, os, random
import bpy
from mathutils import Matrix, Vector
from common import ball, beam, box, material, tube
from scenery import (Face, P, chimney, cloth, gold, iron, plank, rock, stone, wood, emission, walls_of)

KIT = os.environ.get("KIT", "/tmp/kit")
M = 0.5          # kafelek to 2 metry modeli
_lib = {}

def _load(path):
    if path in _lib and _lib[path][0] in bpy.data.meshes: return [(bpy.data.meshes[n], m) for n, m in _lib[path][1]]
    before = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, path + ".gltf")); bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o not in before]; parts = [(o.data, o.matrix_world.copy()) for o in new if o.type == "MESH" and not o.name.startswith("Icosphere")]
    for o in new: bpy.data.objects.remove(o)
    for data, _ in parts:
        for m in data.materials: _plain(m)
    _lib[path] = (parts[0][0].name, [(d.name, m) for d, m in parts]); return parts

def _plain(m):
    """Bez połysku i map normalnych: światło i farbę dokłada golden()."""
    n = m.name.split(".")[0]; b = next((x for x in m.node_tree.nodes if x.type == "BSDF_PRINCIPLED"), None)
    if not b: return
    m.pass_index = 1 if "WindowGlass" in n else 2 if any(k in n for k in ("Leaves", "Flower", "Vine")) else 0
    if m.pass_index != 2:
        for l in list(b.inputs["Alpha"].links): m.node_tree.links.remove(l)
        b.inputs["Alpha"].default_value = 1
    for k, v in (("Metallic", 0), ("Roughness", 1), ("Specular IOR Level", 0), ("Emission Strength", 0)):
        for l in list(b.inputs[k].links): m.node_tree.links.remove(l)
        b.inputs[k].default_value = v
    for l in list(b.inputs["Normal"].links): m.node_tree.links.remove(l)

def _dyed(m, dye):
    """Kopia materiału w innym odcieniu: (przesunięcie barwy 0..1, nasycenie, jasność)."""
    name = m.name + "~" + ",".join(map(str, dye))
    if name in bpy.data.materials: return bpy.data.materials[name]
    m = m.copy(); m.name = name; nt = m.node_tree; b = next(x for x in nt.nodes if x.type == "BSDF_PRINCIPLED"); link = b.inputs["Base Color"].links
    if not link: return m
    h = nt.nodes.new("ShaderNodeHueSaturation"); h.inputs["Hue"].default_value = (0.5 + dye[0]) % 1; h.inputs["Saturation"].default_value = dye[1]; h.inputs["Value"].default_value = dye[2]
    src = link[0].from_socket; nt.links.new(src, h.inputs["Color"]); nt.links.new(h.outputs[0], b.inputs["Base Color"]); return m

def put(path, x=0.0, y=0.0, z=0.0, s=M, rot=0.0, dye=None, only=""):
    """Model w kafelku (x, y). s: skala albo trójka skal, rot: obrót w stopniach, dye: odcień materiałów z `only` w nazwie."""
    s = s if isinstance(s, tuple) else (s, s, s)
    base = Matrix.Translation(P(x, y, z)) @ Matrix.Rotation(math.radians(rot), 4, "Z") @ Matrix.Diagonal((*s, 1)); out = []
    for data, m in _load(path):
        o = bpy.data.objects.new("k", data); bpy.context.scene.collection.objects.link(o); o.matrix_world = base @ m; out.append(o)
        if dye:
            for slot in o.material_slots:
                if only in slot.material.name: mat = _dyed(slot.material, dye); slot.link = "OBJECT"; slot.material = mat
    return out

def V(n, *a, **k): return put("village/" + n, *a, **k)
def N(n, *a, **k): return put("nature/" + n, *a, **k)
def K(n, *a, **k): return put("props/" + n, *a, **k)

# ---------- domy ----------
SIDES = {"l": 0, "b": 180, "w": -90, "r": 90}       # obrót ściany; „l” i „r” widać na ekranie

def house(size, floors, door="l", gable="l", k=M, roof=None, shutters=("l", "r"), balcony=None, vines=(), chim=True, at=None, blank=(), door_kind=1, top=None):
    """Dom size x size metrów. floors: rodzaj ścian na piętrach (UnevenBrick, Plaster, WoodGrid), door i gable: strona drzwi i szczytu.

    at: numer modułu z drzwiami, blank: moduły (strona, numer) bez okna, roof: odcień dachówek."""
    n = size // 2; at = n // 2 if at is None else at; h = size * k / 2
    def part(name, side, i, z, dx=0.0, out=0.0, **o):
        """Element w module i ściany; dx i out w metrach."""
        u = (-n + 1 + 2 * i + dx) * k; q = h + out * k
        x, y = {"l": (u, q), "b": (-u, -q), "r": (q, -u), "w": (-q, u)}[side]
        return V(name, x, y, z, k, SIDES[side], **o)
    for f, kind in enumerate(floors):
        z = f * 3 * k
        for side in SIDES:
            for i in range(n):
                opened = side == door and f == 0 and i == at
                window = not opened and (side, i) not in blank and side in "lr" and not (kind == "WoodGrid" and (i + f) % 2 and n > 3)
                family = "Plaster" if kind == "WoodGrid" else kind
                part("Wall_Plaster_WoodGrid" if kind == "WoodGrid" and not opened and not window else
                     f"Wall_{family}_{'Door_Round' if opened else 'Window_Wide_Round' if window else 'Straight'}", side, i, z)
                if window:
                    part("Window_Wide_Round1", side, i, z)
                    if side in shutters: part("WindowShutters_Wide_Round_Open", side, i, z)
                if opened:
                    part("DoorFrame_Round_Brick", side, i, z); part(f"Door_{door_kind}_Round", side, i, z, dx=-0.51)
                if balcony and side in balcony and f == 1: part("Balcony_Cross_Straight", side, i, z)
        for x in (-h, h):
            for y in (-h, h): V("Corner_Exterior_Brick" if kind == "UnevenBrick" else "Corner_Exterior_Wood", x, y, z, k, 0 if (x, y) == (h, h) else 90)
    z = len(floors) * 3 * k; dye = dict(dye=roof, only="RoundTiles") if roof else {}
    V(top or f"Roof_RoundTiles_{size}x{size}", 0, 0, z, k, SIDES[gable], **dye)
    for side in (("l", "b") if gable == "l" else ("r", "w")):
        x, y = {"l": (0, h), "b": (0, -h), "r": (h, 0), "w": (-h, 0)}[side]; V(f"Roof_Front_Brick{size}", x, y, z, k, SIDES[side])
    if chim: V("Prop_Chimney", *((-h * 0.5, -h * 0.35) if gable == "l" else (-h * 0.35, -h * 0.5)), z + 1.2 * k, k)
    for name, side, i, up in vines: part(name, side, i, up * k, out=0.12)

SLATE, MOSS, WINE, BROWN = (0.58, 0.45, 0.75), (0.22, 0.4, 0.7), (-0.06, 0.6, 0.72), (0.03, 0.5, 0.75)

def barrels(*spots):
    for i, (x, y, s) in enumerate(spots): K("Barrel_Apples" if i == 1 else "Barrel", x, y, 0, s, i * 50)

def karczma():
    house(8, ("UnevenBrick", "WoodGrid"), "r", "r", balcony=("r",), vines=[("Prop_Vine1", "l", 0, 2.8)], at=1)
    barrels((-1.6, 2.3, 0.5), (-1.15, 2.4, 0.5)); K("Bench", 0.4, 2.35, 0, M); K("Lantern_Wall", 2.08, 1.05, 0.85, 0.5, 90)

def gildia():
    house(8, ("UnevenBrick", "Plaster"), "l", "l", k=0.51, roof=MOSS, balcony=("l",), at=1)
    f = Face("l", -2.05, -2.05, 2.05, 2.05)
    for u in (0.5, 3.6): f.box(u, 2.1, 0.5, 1.1, 0.03, cloth("#1e3a3a"), 0.2); f.box(u, 2.2, 0.2, 0.2, 0.02, gold(), 0.23)
    K("WeaponStand", 1.5, 2.5, 0, M); K("Dummy", 2.55, 1.2, 0, M, 60)

def ratusz():
    house(8, ("UnevenBrick", "UnevenBrick"), "l", "l", roof=SLATE, chim=False, at=1)
    f = Face("l", -2, -2, 2, 2); tube(f.p(2, 3.95, 0.05), f.p(2, 3.95, 0.12), 0.36, 0.36, rock(), 24, smooth=False)
    tube(f.p(2, 3.95, 0.12), f.p(2, 3.95, 0.14), 0.29, 0.29, material("#c9b88a", 0.9, 0.1), 24); f.beam((2, 3.95), (2, 4.17), 0.03, iron(), 0.16); f.beam((2, 3.95), (2.15, 3.89), 0.03, iron(), 0.16)
    for u in (0.5, 3.5): f.box(u, 2.15, 0.42, 1.0, 0.03, cloth("#6e1a20"), 0.2); f.box(u, 2.25, 0.16, 0.16, 0.02, gold(), 0.23)
    t = stone("#6b6872"); box(P(0, -0.3, 5.4), (1.0, 1.0, 2.2), t); box(P(0, -0.3, 6.5), (1.16, 1.16, 0.12), rock(), bevel=0.02)
    for side in "lr": Face(side, -0.5, -0.8, 0.5, 0.2).window(0.5, 5.75, 0.3, 0.5, False)
    V("Roof_Tower_RoundTiles", 0, -0.3, 6.52, 0.27, 45, dye=SLATE, only="RoundTiles")

def kuznia():
    house(6, ("UnevenBrick",), "r", "l", roof=(0, 0.25, 0.6), chim=False, blank=(("l", 0), ("l", 1)))
    f = Face("l", -1.5, -1.5, 1.5, 1.5); r = random.Random(2)
    f.arch(1.0, 0, 1.3, 1.25, rock(), 0.07); f.arch(1.0, 0, 1.08, 1.1, material("#0d0809", 0.9, 0.2), 0.09)
    f.box(1.0, 0.2, 0.75, 0.4, 0.2, stone("#5a4640"), 0.1); f.box(1.0, 0.43, 0.52, 0.06, 0.14, emission("#ff5a12", 1.6), 0.13)
    for i in range(9):
        u = 1.0 + r.uniform(-0.17, 0.17); q = r.uniform(0.1, 0.34); from_ = 0.22
        from common import mesh
        mesh([f.p(u - 0.07, 0.45, from_), f.p(u + 0.07, 0.45, from_), f.p(u, 0.45 + q, from_)], [(0, 1, 2)], emission(r.choice(["#ff7a18", "#ffb030", "#ff4a0a"]), 1.4))
    chimney(-0.7, -0.4, 2.0, 4.3, 0.5); K("Anvil_Log", 0.15, 1.95, 0, M, 20); K("Whetstone", 1.1, 2.0, 0, 0.45)

def stajnia():
    house(8, ("WoodGrid",), "b", "l", k=0.475, roof=BROWN, chim=False, blank=[("l", i) for i in range(4)] + [("r", 1)], shutters=("r",))
    f = Face("l", -1.9, -1.9, 1.9, 1.9); r = random.Random(12)
    for u in (0.98, 2.82):
        f.box(u, 0.6, 1.2, 1.2, 0.02, material("#0d0a09", 0.95, 0.1), 0.06); f.box(u, 0.34, 1.2, 0.1, 0.06, wood("#5a4330"), 0.1); f.box(u, 0.68, 1.2, 0.1, 0.06, wood("#5a4330"), 0.1)
        f.box(u, 1.25, 1.36, 0.1, 0.1, wood("#33291f"), 0.09)
        for e in (-0.64, 0.64): f.box(u + e, 0.62, 0.1, 1.24, 0.1, wood("#33291f"), 0.09)
        ball(f.p(u, 0.0, 0.35), 0.3, material("#8a7038", 0.95, 0.4, 24, 0.7), 2, 0.12, (1.2, 0.7, 0.6), r)
    K("Bucket_Wooden_1", 0.0, 2.2, 0, M)

def chata(gable, side, roof): house(6, ("Plaster",), side, gable, k=0.453, roof=roof)

# ---------- rośliny i drobiazgi ----------
def tree(name, height, rot=0, dye=None, only="Leaves"):
    """Drzewo o podanej wysokości w kafelkach."""
    tall = max((m @ v.co).z for d, m in _load("nature/" + name) for v in d.vertices)
    N(name, 0, 0, 0, height / tall, rot, dye=dye, only=only)

def crates(*spots):
    for x, y, z, s, rot in spots: K("Crate_Wooden", x, y, z, s, rot)

def stall(dye, goods):
    K("Stall_Empty", 0, 0, 0, (0.95, 0.85, 0.72), 0, dye=dye, only="Banner")
    for i, n in enumerate(goods): K(n, -0.5 + i * 0.5, 0.12, 0.62, 0.5, 90)
    K("Bag", 1.05, 0.35, 0, 0.45); K("FarmCrate_Apple", -1.0, 0.45, 0, 0.55, 20)

def fence(rot): V("Prop_WoodenFence_Single", 0, 0, 0, (M, M * 1.2, M * 1.25), rot)

def rocks(seed, big):
    r = random.Random(seed); s = 0.52 if big else 0.34
    N("Rock_Medium_%d" % (seed % 3 + 1), 0, 0, 0, s, r.uniform(0, 360))
    for i in range(3 if big else 1):
        a = r.uniform(-0.6, 2.2); N("Rock_Medium_%d" % r.randint(1, 3), math.cos(a) * s * 1.5, math.sin(a) * s * 1.3, 0, s * r.uniform(0.25, 0.5), r.uniform(0, 360))

def rubble():
    N("Rock_Medium_2", 0, 0, 0, 0.15, 40); N("Rock_Medium_1", 0.26, 0.12, 0, 0.09, 100); N("Pebble_Round_2", -0.2, 0.2, 0, 0.6); N("Grass_Common_Short", -0.22, 0.05, 0, 0.3)

def flowers(n):
    r = random.Random(n)
    for i in range(3): N(f"Flower_{n}_Group", r.uniform(-.24, .24), r.uniform(-.24, .24), 0, 0.42, r.uniform(0, 360))
    for i in range(4): N("Grass_Common_Short", r.uniform(-.3, .3), r.uniform(-.3, .3), 0, 0.3, r.uniform(0, 360))

# ---------- meble ----------
def _meal(places, z):
    for x, y in places: K("Table_Plate", x, y, z, 0.55); K("Mug", x + 0.14, y - 0.08, z, 0.6, 40)
    K("CandleStick_Triple", 0, 0, z, 0.5, 30)

def table(w, d): K("Table_Large", 0, 0, 0, (w / 2.84, d / 1.09, 0.5)); _meal([(-w * 0.33, 0.06), (w * 0.33, -0.04)], 0.405)
def bookcase():
    K("Bookcase_2", 0, 0, 0, (0.6, 0.6, 0.5)); r = random.Random(4)
    for z in (0.24, 0.4, 0.59, 0.76, 0.94):
        x = -0.36
        while x < 0.26:
            n = r.choice(("BookGroup_Small_1", "BookGroup_Small_2", "BookGroup_Small_3", "BookGroup_Small_1", "Book_Stack_1", "Vase_4", "Potion_2"))
            K(n, x + 0.07, 0.0, z, 0.5 if "Book" in n else 0.35); x += r.uniform(0.13, 0.2)

def cabinet():
    K("Cabinet", 0, 0, 0, (0.62, 0.62, 0.52)); r = random.Random(7)
    for x, n in ((-0.3, "SmallBottles_1"), (0.0, "CandleStick_Triple"), (0.28, "Mug")): K(n, x, 0, 0.52, 0.55, r.uniform(0, 60))

def bar():
    """Lada: szafki w rzędzie, na nich blat, kufle i butelki."""
    for i in range(3): K("Cabinet", -0.74 + i * 0.74, 0, 0, (0.54, 0.7, 0.5), 0)
    K("Table_Large", 0, 0, 0.47, (2.3 / 2.84, 0.56 / 1.09, 0.09)); r = random.Random(3)
    for x, n in ((-0.95, "Mug"), (-0.75, "Mug"), (-0.4, "Bottle_1"), (0.0, "SmallBottles_1"), (0.35, "Candle_2"), (0.6, "Table_Plate"), (0.9, "Mug")): K(n, x, r.uniform(-.1, .12), 0.545, 0.6, r.uniform(0, 90))

def weapon_rack():
    K("WeaponStand", 0, 0, 0, (0.72, 0.4, 0.62))
    for x, n in ((-0.3, "Sword_Bronze"), (0.0, "Axe_Bronze"), (0.3, "Sword_Bronze")): K(n, x, 0.1, 0.42, 0.55, 0)

def chandelier():
    K("Chandelier", 0, 0, 2.05, 0.75)
    for i in range(8): a = math.tau * i / 8; ball(P(math.cos(a) * 0.46, math.sin(a) * 0.46, 1.42), 0.032, emission("#ffc860", 1.5), 1, scale=(1, 1, 1.7))

def hall_carpet():
    from scenery import rug
    rug(1.3, 5.0, "#5a1620")

# ---------- pokoje ----------
def room(w, d, H, low, up=None, floor="deski", windows=(), extra=None, clutter=()):
    """Podłoga i dwie tylne ściany z modułów wioski. Punkt (0,0) to tylny róg. low, up: rodzaj ścian na dole i u góry."""
    rows = [low] + ([up] if up else []); tall = H / len(rows)
    box(P(w / 2, d / 2, -0.09), (w, d, 0.1), wood("#32221a"))
    if floor == "deski":
        r = random.Random(w * 10 + d); n = round(w / 0.17)
        for i in range(n):
            y = -r.uniform(0, 0.9)
            while y < d:
                a, b = max(y, 0), min(d, y + 1.25); y += 1.25
                if b - a > 0.05: box(P((i + 0.5) * w / n, (a + b) / 2, -0.02), (w / n - 0.014, b - a - 0.014, 0.04), wood(r.choice(("#38220f", "#2e1c0e", "#432912", "#33200f"))), bevel=0.005)
    else:
        for i in range(w):
            for j in range(d): V(floor, i + 0.5, j + 0.5, 0, M, 90 * ((i * 7 + j * 3) % 4))
    open_ = {(side, min(int(u), (w if side == "n" else d) - 1)) for side, u in windows}
    for side, n in (("n", w), ("w", d)):
        for i in range(n):
            x, y, rot = (i + 0.5, -0.02, 0) if side == "n" else (-0.02, i + 0.5, 90)
            for f, kind in enumerate(rows):
                s = (M, M, tall / 3); z = f * tall; win = (side, i) in open_ and f == len(rows) - 1; family = "Plaster" if kind == "WoodGrid" else kind
                V(f"Wall_{family}_Window_Wide_Round" if win else "Wall_Plaster_WoodGrid" if kind == "WoodGrid" else f"Wall_{family}_Straight", x, y, z, s, rot)
                if win: V("Window_Wide_Round1", x, y, z, s, rot)
    t = wood("#4a3022")
    beam(P(0, 0.05, H), P(w, 0.05, H), 0.13, t); beam(P(0.05, 0, H), P(0.05, d, H), 0.13, t); beam(P(0.05, 0.05, 0), P(0.05, 0.05, H), 0.14, t)
    if extra: extra(w, d)
    for c in clutter: K(*c[:1], *c[1:])
    box(P(w / 2, d - 0.16, 0.022), (0.9, 0.3, 0.02), cloth("#4a1c1c")); box(P(w / 2, d + 0.03, 0.0), (1.1, 0.1, 0.06), rock(), bevel=0.01)

def lantern(f, u, z=1.35):
    """Świecznik ścienny z płomykiem."""
    a = f.p(u, z, 0.09); x, y = a.x, -a.y; K("Torch_Metal", x, y, z - 0.1, 0.62, 0 if f.side == "l" else 90)
    b = f.p(u, z + 0.16, 0.2); ball(b, 0.055, emission("#ff9a30", 1.5), 1, scale=(1, 1, 1.8))

def hang(f, u, z, name="Banner_2_Cloth", s=0.6, dye=None):
    a = f.p(u, z, 0.12); K(name, a.x, -a.y, z, s, 0 if f.side == "l" else 90, dye=dye, only="Banner")

def shelf(f, u, z, goods, seed=1):
    a = f.p(u, z, 0.1); r = random.Random(seed); K("Shelf_Simple", a.x, -a.y, z, 0.62, 0 if f.side == "l" else 90)
    for i, n in enumerate(goods): b = f.p(u - 0.26 + i * 0.17, z + 0.07, 0.2); K(n, b.x, -b.y, z + 0.07, 0.6, r.uniform(-20, 20) + (0 if f.side == "l" else 90))

BOTTLES = ("Bottle_1", "SmallBottle", "Potion_1", "Bottle_1")

def home(w, d):
    n, we = walls_of(w, d); shelf(n, 1.0, 1.35, ("Pot_1", "Mug", "Vase_4", "Mug")); hang(we, 3.3, 1.75, dye=(0.55, 0.8, 0.9)); lantern(n, 2.95)

def tavern(w, d):
    n, we = walls_of(w, d)
    for u, z in ((3.1, 1.25), (3.1, 1.75), (1.9, 2.0)): shelf(n, u, z, BOTTLES, int(z * 9))
    for u in (4.2, 6.3, 8.4): lantern(n, u, 1.3)
    for u in (3.4, 5.4, 7.4): lantern(we, u, 1.3)
    hang(we, 4.5, 2.4, dye=(0.55, 0.8, 0.9)); hang(we, 6.5, 2.4); hang(n, 5.2, 2.55)

def forge_room(w, d):
    n, we = walls_of(w, d); shelf(n, 4.0, 1.5, ("Pickaxe_Bronze", "Key_Metal")); shelf(we, 5.2, 1.4, ("Pot_1", "Bucket_Metal"))
    for u, k in ((5.0, "Shield_Wooden"), (5.6, "Shield_Wooden")): a = n.p(u, 1.75, 0.12); K(k, a.x, -a.y, 1.75, 0.8)
    lantern(n, 6.5); lantern(we, 4.4)

def castle_hall(dye):
    def extra(w, d):
        n, we = walls_of(w, d)
        for u in (2.0, w - 2.0): hang(n, u, 2.6, "Banner_1_Cloth", 0.95, dye)
        for u in (3.0, 6.0): hang(we, u, 2.6, "Banner_1_Cloth", 0.95, dye)
        for u in (0.6, 3.2, w - 3.2, w - 0.6): lantern(n, u, 1.4)
        for u in (1.6, 4.5, d - 1.4): lantern(we, u, 1.4)
        for u in (w / 2 - 0.55, w / 2 + 0.55): a = n.p(u, 2.3, 0.12); K("Shield_Wooden", a.x, -a.y, 2.3, 1.0)
    return extra

def guild_hall(w, d):
    n, we = walls_of(w, d); green = (0.4, 0.7, 0.8)
    for u in (4.5, 5.6): hang(n, u, 2.4, "Banner_2_Cloth", 0.85, green)
    for u in (3.4, 6.6): hang(we, u, 2.4, "Banner_2_Cloth", 0.85, green)
    for u in (2.6, 6.3, 8.6): lantern(n, u)
    for u in (2.4, 5.0, 7.6): lantern(we, u)
    a = n.p(5.05, 2.35, 0.12); K("Shield_Wooden", a.x, -a.y, 2.35, 1.1); shelf(n, 1.5, 1.65, ("Scroll_1", "Book_Stack_1", "Scroll_2", "Potion_4"))

ROOMS = {
    "pokoj_dom": lambda: room(4, 4, 2.1, "Plaster", windows=[("n", 3.2), ("w", 1.4)], extra=home),
    "pokoj_pokoik": lambda: room(4, 4, 2.1, "WoodGrid", windows=[("n", 1.1), ("w", 3.0)], extra=lambda w, d: (lantern(walls_of(w, d)[0], 2.9), hang(walls_of(w, d)[1], 1.9, 1.75))),
    "pokoj_karczma": lambda: room(9, 8, 2.7, "UnevenBrick", "WoodGrid", windows=[("n", 7.2), ("w", 1.2), ("w", 3.9), ("w", 5.9)], extra=tavern),
    "pokoj_gildia": lambda: room(9, 8, 2.9, "WoodGrid", "Plaster", windows=[("w", 1.2), ("w", 4.9), ("n", 3.1), ("n", 7.4)], extra=guild_hall),
    "pokoj_kuznia": lambda: room(7, 6, 2.5, "UnevenBrick", floor="Floor_UnevenBrick", windows=[("w", 3.2)], extra=forge_room),
    "pokoj_ratusz": lambda: room(10, 9, 3.2, "UnevenBrick", "Plaster", floor="Floor_Brick", windows=[("n", 1.0), ("n", 8.5), ("w", 1.6), ("w", 4.5), ("w", 7.4)], extra=castle_hall(None)),
    "pokoj_warownia": lambda: room(9, 9, 3.1, "UnevenBrick", "UnevenBrick", floor="Floor_UnevenBrick", windows=[("n", 3.5), ("n", 5.5), ("w", 1.5), ("w", 4.4), ("w", 7.5)], extra=castle_hall((0.55, 0.8, 0.9))),
}

# ---------- runo: drobne rośliny i kamyki w jednym atlasie, rysowane płasko pod postaciami ----------
RUNO = {
    "trawa_1": ("Grass_Common_Short", 0.32), "trawa_2": ("Grass_Wispy_Short", 0.32), "trawa_3": ("Grass_Common_Tall", 0.3), "trawa_4": ("Grass_Wispy_Tall", 0.3),
    "koniczyna_1": ("Clover_1", 0.4), "koniczyna_2": ("Clover_2", 0.4), "lisc_1": ("Plant_1", 0.32), "lisc_2": ("Plant_7", 0.45), "paproc": ("Fern_1", 0.3),
    "kwiat_1": ("Flower_3_Group", 0.36), "kwiat_2": ("Flower_4_Group", 0.36), "kwiat_3": ("Flower_3_Single", 0.4), "kwiat_4": ("Flower_4_Single", 0.4), "grzyb": ("Mushroom_Common", 0.45),
    "kamyk_1": ("Pebble_Round_1", 0.6), "kamyk_2": ("Pebble_Round_3", 0.6), "kamyk_3": ("Pebble_Square_2", 0.6), "kamyk_4": ("Pebble_Square_5", 0.6),
}

BUILD_TOWN = {
    "karczma": karczma, "ratusz": ratusz, "kuznia": kuznia,
    "dom_czerwony": lambda: house(6, ("UnevenBrick",), "l", "r", vines=[("Prop_Vine1", "l", 0, 2.6)]),
    "dom_niebieski": lambda: house(6, ("Plaster",), "r", "l", roof=SLATE),
    "dom_zielony": lambda: house(6, ("UnevenBrick",), "l", "l", roof=MOSS, vines=[("Prop_Vine2", "r", 2, 2.6)]),
    "dom_fioletowy": lambda: house(6, ("Plaster",), "l", "l", roof=WINE, vines=[("Prop_Vine1", "l", 2, 2.7)]),
    "beczka": lambda: K("Barrel", 0, 0, 0, 0.52), "beczki": lambda: barrels((-0.18, -0.1, 0.5), (0.2, 0.08, 0.5)),
    "skrzynie": lambda: crates((-0.14, -0.16, 0, 0.5, 10), (0.27, 0.2, 0, 0.36, -14), (-0.14, -0.16, 0.44, 0.34, 32)),
    "drzewo_1": lambda: tree("DeadTree_1", 2.6), "drzewo_2": lambda: tree("DeadTree_2", 2.5, 60), "drzewo_3": lambda: tree("DeadTree_3", 2.8, 140),
    "drzewo_4": lambda: tree("CommonTree_1", 2.7, 20), "drzewo_5": lambda: tree("CommonTree_3", 3.1, 80), "drzewo_6": lambda: tree("CommonTree_5", 2.6, 0, (-0.17, 0.95, 1.05)),
    "sosna": lambda: tree("Pine_1", 3.0), "kamien": rubble, "krzak": lambda: N("Bush_Common_Flowers", 0, 0, 0, 0.33, 30), "kwiaty_1": lambda: flowers(3), "kwiaty_2": lambda: flowers(4),
    "lawka": lambda: K("Bench", 0, 0, 0, (0.36, 0.5, 0.55)), "plot_x": lambda: fence(0), "plot_y": lambda: fence(90),
    "stragan_czerwony": lambda: stall(None, ("FarmCrate_Apple", "FarmCrate_Carrot", "FarmCrate_Apple")), "stragan_niebieski": lambda: stall((0.55, 0.8, 0.9), ("Vase_2", "Pot_1", "Vase_4")),
    "lozko": lambda: K("Bed_Twin1", 0, 0, 0, (0.45, 0.55, 0.5)), "stol": lambda: table(0.98, 0.62), "stol_dlugi": lambda: table(2.2, 0.7), "stolek": lambda: K("Stool", 0, 0, 0, 0.5),
    "regal": bookcase, "kufer": lambda: K("Chest_Wood", 0, 0, 0, 0.34), "stojak_beczek": lambda: K("Barrel_Holder", 0, 0, 0, 0.6), "kowadlo": lambda: K("Anvil_Log", 0, 0, 0, 0.5),
    "swiecznik": lambda: K("CandleStick_Stand", 0, 0, 0, 0.62), "lada": bar, "bron": weapon_rack, "szafka": cabinet, "zyrandol": chandelier,
    "worki": lambda: (K("Bag", -0.12, 0, 0, 0.5), K("Bag", 0.2, 0.1, 0, 0.42, 70), K("FarmCrate_Carrot", 0.05, 0.36, 0, 0.5, 10)), "krzeslo": lambda: K("Chair_1", 0, 0, 0, 0.52),
    "warsztat": lambda: (K("Workbench", 0, 0, 0, (0.55, 0.5, 0.5)), K("Whetstone", 0.95, 0.1, 0, 0.45, 20), K("Pickaxe_Bronze", -0.1, 0, 0.46, 0.5, 60)),
    **ROOMS, **{"runo_" + n: (lambda m=m, k=k: N(m, 0, 0, 0, k, 25)) for n, (m, k) in RUNO.items()},
}
BUILD_WORLD = {
    "gildia": gildia, "stajnia": stajnia,
    "kamienica_1": lambda: house(6, ("UnevenBrick", "WoodGrid"), "l", "r", k=0.455), "kamienica_2": lambda: house(6, ("UnevenBrick", "Plaster"), "r", "l", k=0.455, roof=SLATE, balcony=("r",)),
    "kamienica_3": lambda: house(6, ("Plaster", "WoodGrid"), "l", "l", k=0.455, roof=WINE), "kamienica_4": lambda: house(6, ("UnevenBrick", "Plaster"), "r", "r", k=0.455, roof=MOSS),
    "chata_1": lambda: chata("r", "l", BROWN), "chata_2": lambda: chata("l", "r", (0, 0.3, 0.65)),
    "dom_kamienny_1": lambda: house(6, ("UnevenBrick",), "l", "r", k=0.49, roof=SLATE, door_kind=4), "dom_kamienny_2": lambda: house(6, ("UnevenBrick",), "r", "l", k=0.49, roof=SLATE, door_kind=8),
    "skala_1": lambda: rocks(3, True), "skala_2": lambda: rocks(8, True), "skala_3": lambda: rocks(4, False),
    "sosna_snieg": lambda: tree("Pine_1", 3.0, 0, (0.03, 0.6, 0.9)), "woz": lambda: V("Prop_Wagon", -0.35, 0, 0, 0.42, 90),
    "sosna_2": lambda: tree("Pine_3", 2.7, 90), "sosna_3": lambda: tree("Pine_5", 3.5, 40), 
    "krzak_2": lambda: N("Bush_Common", 0, 0, 0, 0.33, 80), "krzak_3": lambda: N("Plant_1_Big", 0, 0, 0, 0.36), "paproc": lambda: (N("Fern_1", 0, 0, 0, 0.42), N("Fern_1", 0.42, 0.2, 0, 0.26, 100)),
    "manekin": lambda: K("Dummy", 0, 0, 0, 0.5), "stojak_broni": weapon_rack, "warsztat_dwor": BUILD_TOWN["warsztat"], "worki_dwor": BUILD_TOWN["worki"],
    "stol_dwor": lambda: (table(1.5, 0.65), K("Bench", 0, 0.55, 0, (0.45, 0.45, 0.5)), K("Bench", 0, -0.55, 0, (0.45, 0.45, 0.5))),
    "sztandar": lambda: (box(P(0, 0, 0.05), (0.3, 0.3, 0.1), rock(), bevel=0.02), beam(P(0, 0, 0), P(0, 0, 2.4), 0.06, wood()), K("Banner_1", 0, 0, 1.9, 0.62, 0)),
    "wozek_dwor": lambda: K("Stall_Cart_Empty", 0.25, 0, 0, 0.5, 10), "dywan_dwor": hall_carpet,
    "drzewo_7": lambda: tree("CommonTree_2", 2.9, 200), "drzewo_8": lambda: tree("CommonTree_4", 3.4, 300),
}
