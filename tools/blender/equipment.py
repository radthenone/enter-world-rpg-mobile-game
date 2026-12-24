"""Ekwipunek: warstwy zakładane na postać i ikony do plecaka.

Użycie: python equipment.py KATALOG_WYJŚCIOWY [modele...]     np. assets/equipment
Ciało, szkielet, ruch i format klatek pochodzą z characters.py, więc po każdej zmianie
postaci trzeba uruchomić ten skrypt od nowa. Arkusze są przycięte do wspólnego prostokąta,
a jego położenie w klatce trafia do pliku <model>.json.
"""
import json, math, os, sys, tempfile
import numpy as np
from PIL import Image, ImageFilter
import bpy
import bmesh
from mathutils import Matrix, Quaternion, Vector
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import characters as ch
from characters import Shell, Rigid, mat, normals, rot
from common import reset, lights, mesh, box, tube, ball

TORSO = ("spine", "pelvis", "clavicle", "breast")
HANDS = ("hand", "thumb", "index", "middle", "ring", "pinky")
FEET = ("foot", "ball")
WORLD, PORTRAIT, ICON = (192, 240), (480, 600), 192


class Cloak:
    """Płaszcz przypięty do ramion; dół odchyla się do tyłu przy każdym kroku."""
    def __init__(s, obj, top, bottom):
        s.obj = obj
        s.base = np.array([v.co[:] for v in obj.data.vertices])
        s.u = np.clip((top - s.base[:, 2]) / (top - bottom), 0, 1)

    def update(s, G, M):
        R, t = G["spine_03"]
        P = s.base @ R.T + t
        swing = G["thigh_l"][0] @ np.array([0, 0, -1.0])
        P[:, 1] += 0.16 * abs(swing[1]) * s.u ** 1.5
        P[:, 0] += 0.05 * swing[1] * s.u ** 1.5
        P = P @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()


class Held(Rigid):
    """Broń w dłoni: idzie za pięścią, ale nadgarstek hamuje jej wymach."""
    def __init__(s, obj, bone, posed, fist, idle):
        super().__init__(obj, bone)
        s.base, s.idle = posed - fist, idle[bone][0]
        s.grip = (fist - idle[bone][1]) @ s.idle      # chwyt w pozycji spoczynkowej

    def update(s, G, M):
        R, t = G[s.bone]
        turn = Matrix((R @ s.idle.T).tolist()).to_quaternion()
        soft = np.array(Quaternion().slerp(turn, 0.3).to_matrix())
        P = (s.base @ soft.T + R @ s.grip + t) @ M.T
        s.obj.data.vertices.foreach_set("co", P.astype(np.float32).ravel()); s.obj.data.update()


class Kit:
    """Punkty zaczepienia na ciele i skróty do składania modeli."""
    def __init__(s, body):
        s.body, s.V, s.hd = body, body.V, body.heads
        s.faces = body.groups["body"]
        s.parts, s.rigid = [], []
        used = sorted({i for f in s.faces for i in f})
        hd = s.hd
        s.waist, s.neck, s.knee, s.hip = hd["spine_01"][2], hd["neck_01"][2], hd["calf_l"][2], hd["thigh_l"][2]
        s.top = s.V[used, 2].max()
        skull = [i for i in used if body.dom[i] == "head"]
        s.eye = np.mean([s.V[sorted({i for f in body.groups["helper-%s-eye" % k] for i in f})].mean(0) for k in "lr"], 0)
        up = [i for i in skull if s.V[i, 2] > s.eye[2]]
        lo, hi = s.V[up].min(0), s.V[up].max(0)
        s.head = np.array([0, (lo[1] + hi[1]) / 2, s.eye[2] + 0.01])
        s.rx, s.ry, s.rz = (hi[0] - lo[0]) / 2, (hi[1] - lo[1]) / 2, s.top - s.head[2]
        s.idle = body.pose(None, 0)[1]

    def has(s, i, *keys): return s.body.dom[i].startswith(keys)
    def pick(s, pred): return [f for f in s.faces if all(pred(i, s.V[i]) for i in f)]
    def shell(s, pred, off, m, **k):
        f = s.pick(pred)
        if f: s.parts.append(Shell(s.body, f, off, m, **k))
    def put(s, o, bone): s.rigid.append(Rigid(o, bone))

    def ring(s, z, *bones, off=0.0, tol=0.04):
        """Środek i promienie przekroju ciała na wysokości z: (cy, rx, ry)."""
        ids = [i for f in s.faces for i in f if s.has(i, *bones) and abs(s.V[i, 2] - z) < tol]
        y0, y1 = s.V[ids, 1].min() - off, s.V[ids, 1].max() + off
        return (y0 + y1) / 2, abs(s.V[ids, 0]).max() + off, (y1 - y0) / 2

    def hoop(s, z, ring, r, m, bone, n=28, start=0.0, stop=2 * math.pi, tilt=0.0):
        cy, rx, ry = ring
        T, vs, fs, closed = np.linspace(start, stop, n + 1), [], [], stop - start > 6.28
        for t in T:
            for a in np.linspace(0, 2 * math.pi, 9)[:-1]:
                out = math.cos(a) * r
                vs.append((math.cos(t) * (rx + out), cy + math.sin(t) * (ry + out), z + tilt * math.sin(t) + math.sin(a) * r))
        for i in range(n):
            for j in range(8):
                p, q = i * 8 + j, i * 8 + (j + 1) % 8
                fs.append((p, p + 8, q + 8, q))
        if not closed: fs += [tuple(range(8)), tuple(reversed(range(n * 8, n * 8 + 8)))]
        s.put(mesh(vs, fs, m, True), bone)

    def dome(s, m, pad, lat0, open_deg=0.0, drop=0.0, point=0.0):
        """Czasza hełmu; open_deg to połowa wycięcia na twarz, drop obniża tył."""
        nu, nv, vs, fs = 32, 12, [], []
        for j in range(nv + 1):
            for i in range(nu + 1):
                lon = math.radians(-90 + open_deg + (360 - 2 * open_deg) * i / nu)
                low = lat0 - drop * max(0.0, math.sin(lon))
                lat = low + (math.pi / 2 - low) * j / nv
                k = max(math.cos(lat), 0.0) if lat > 0 else 1.0
                z = math.sin(lat) * (s.rz + pad) + point * max(0, math.sin(lat)) ** 6 if lat > 0 else lat * (s.rz + pad)
                vs.append((s.head[0] + k * math.cos(lon) * (s.rx + pad), s.head[1] + k * math.sin(lon) * (s.ry + pad), s.head[2] + z))
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i
                fs.append((a, a + 1, a + nu + 2, a + nu + 1))
        s.put(mesh(vs, fs, m, True), "head")

    def held(s, objs, bone, origin, axes):
        """Przedmiot zbudowany wokół zera trafia do dłoni tak, jak ma wyglądać w postoju."""
        A = np.array(axes, float).T
        R, t = s.idle[bone]
        for o in objs:
            posed = apply_modifiers(o) @ A.T + origin
            if bone.startswith("hand"):
                s.rigid.append(Held(o, bone, posed, origin, s.idle))
            else:
                r = Rigid(o, bone); r.base = (posed - t) @ R
                s.rigid.append(r)

    def fist(s, side):
        a, b = s.hd["hand_" + side], s.hd["middle_01_" + side]
        R, t = s.idle["hand_" + side]
        return R @ (a * 0.25 + b * 0.75) + t


def apply_modifiers(o):
    """Fazowanie krawędzi liczy się przed obrotem, żeby nie zależało od pozy."""
    if o.modifiers:
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
        o.modifiers.clear(); o.data = me
    return np.array([v.co[:] for v in o.data.vertices])


def blade(profile, thick, m):
    """Ostrze z listy (z, połowa szerokości): przekrój rombu, ostre krawędzie."""
    vs, fs = [], []
    for z, w in profile: vs += [(-w, 0, z), (0, -thick * min(1, w * 40), z), (w, 0, z), (0, thick * min(1, w * 40), z)]
    for k in range(len(profile) - 1):
        for j in range(4):
            a, b = k * 4 + j, k * 4 + (j + 1) % 4
            fs.append((a, b, b + 4, a + 4))
    return mesh(vs, fs, m)


def plate(outline, thick, m, bulge=0.0):
    """Płaska blacha z obrysu (x, z), wypukła ku -y."""
    n = len(outline); c = np.mean(outline, 0)
    vs = [(x, 0, z) for x, z in outline]
    vs += [(c[0] + (x - c[0]) * 0.55, -bulge * 0.8, c[1] + (z - c[1]) * 0.55) for x, z in outline]
    vs += [(c[0], -bulge, c[1])] + [(x, thick, z) for x, z in outline] + [(c[0], thick, c[1])]
    fs = []
    for i in range(n):
        j = (i + 1) % n
        fs += [(i, j, n + j, n + i), (n + i, n + j, 2 * n), (j, i, 2 * n + 1 + i, 2 * n + 1 + j), (2 * n + 1 + j, 2 * n + 1 + i, 3 * n + 1)]
    return mesh(vs, fs, m)


# ---------- modele ----------
def steel(channel="c1", gray=0.72): return mat(channel, gray, 0.3, 0.8, 0.35, 16)
def leather(channel="c1", gray=0.6): return mat(channel, gray, 0.6, grain=0.45)

def helm_iron(k):
    m, trim = steel(), steel("c2", 0.8)
    k.dome(m, 0.028, 0.1, point=0.03)
    k.dome(m, 0.024, -0.75, 62)
    ring = (k.head[1], k.rx + 0.031, k.ry + 0.031)
    k.hoop(k.head[2] + 0.018, ring, 0.013, trim, "head")
    front = k.head[1] - k.ry - 0.034
    k.put(box((0, front, k.eye[2] - 0.012), (0.022, 0.016, 0.085), trim, bevel=0.004), "head")
    k.put(tube((0, front + 0.01, k.head[2] + 0.02), (0, k.head[1] - 0.02, k.top + 0.045), 0.012, 0.008, trim, 6), "head")

def helm_horned(k):
    m, trim, bone = steel("c1", 0.6), steel("c2", 0.8), mat("fix", 0.75, 0.5, grain=0.3)
    k.dome(m, 0.032, -1.05, point=0.02)
    front = k.head[1] - k.ry - 0.036
    dark = mat("fix", 0.015, 0.9, grain=0)
    for s in (-1, 1):
        k.put(box((s * 0.036, front + 0.006, k.eye[2]), (0.05, 0.02, 0.013), dark, (0, s * 0.25, s * 0.3)), "head")
        for i in range(3):
            k.put(box((s * 0.03, front + 0.006, k.eye[2] - 0.05 - i * 0.018), (0.03, 0.02, 0.006), dark, (0, 0, s * 0.3)), "head")
        last = np.array([s * (k.rx + 0.015), k.head[1], k.head[2] + 0.055])
        for i in range(8):
            a = i / 7
            nxt = last + np.array([s * 0.034 * (1 - a * 0.95), -0.010, 0.006 + 0.036 * a])
            k.put(tube(last, nxt, 0.032 * (1 - i / 8), 0.032 * (1 - (i + 1) / 8) + 0.001, bone, 8), "head"); last = nxt
        k.put(tube((s * (k.rx + 0.018), k.head[1], k.head[2] + 0.055), (s * (k.rx + 0.045), k.head[1], k.head[2] + 0.057), 0.04, 0.037, trim, 10), "head")
    k.put(box((0, front - 0.004, k.head[2] - 0.02), (0.02, 0.02, 0.15), trim, bevel=0.004), "head")
    k.hoop(k.head[2] + 0.03, (k.head[1], k.rx + 0.034, k.ry + 0.034), 0.012, trim, "head")

def helm_crown(k):
    m, gem = steel("c1", 0.8), mat("c2", 0.95, 0.15, 0.3)
    cy, rx, ry = k.head[1], k.rx + 0.03, k.ry + 0.03
    z = k.head[2] + 0.045
    k.hoop(z, (cy, rx, ry), 0.014, m, "head", tilt=0.008); k.hoop(z + 0.025, (cy, rx, ry), 0.009, m, "head", tilt=0.008)
    for i in range(12):
        t = -math.pi / 2 + 2 * math.pi * i / 12; tall = 0.085 if i % 2 == 0 else 0.05
        if i == 0: tall = 0.12
        p = (math.cos(t) * rx, cy + math.sin(t) * ry, z + 0.02)
        k.put(tube(p, (p[0] * 1.12, cy + (p[1] - cy) * 1.12, z + 0.02 + tall), 0.015, 0.002, m, 5), "head")
        if i % 2 == 0: k.put(ball((p[0] * 1.06, cy + (p[1] - cy) * 1.06, z + 0.014), 0.015, gem, 2), "head")

def chest_leather(k):
    m, stud, dark = leather(), steel("c2", 0.8), leather("fix", 0.4)
    sleeve = abs(k.hd["upperarm_l"][0]) * 0.4 + abs(k.hd["lowerarm_l"][0]) * 0.6
    k.shell(lambda i, p: k.has(i, *TORSO, "upperarm") and k.waist - 0.04 < p[2] < k.neck - 0.045 and abs(p[0]) < sleeve, 0.036, dark)
    k.shell(lambda i, p: k.has(i, *TORSO) and k.waist - 0.04 < p[2] < k.neck - 0.045, 0.041, m)
    for row, z in enumerate(np.linspace(k.waist + 0.05, k.neck - 0.15, 4)):
        cy, rx, ry = k.ring(z, "spine", off=0.04)
        for x in (-0.1, -0.05, 0.05, 0.1):
            y = cy - ry * math.sqrt(max(0, 1 - (x / rx) ** 2)) + 0.004
            k.put(ball((x, y, z), 0.011, stud, 1), "spine_02")
        k.put(tube((-0.02, cy - ry, z), (0.02, cy - ry, z + 0.015), 0.007, 0.007, dark, 5), "spine_02")
    cy, rx, ry = k.ring(k.waist, "spine", "pelvis", off=0.05)
    for i in range(14):     # skórzane pasy u dołu
        t = 2 * math.pi * i / 14
        k.put(box((math.cos(t) * rx, cy + math.sin(t) * ry, k.waist - 0.085), (0.075, 0.014, 0.15), m, (0.12 * -math.sin(t), 0, t + math.pi / 2), 0.004), "pelvis")

    for s, bone in ((1, "upperarm_l"), (-1, "upperarm_r")):
        c = k.hd[bone]
        for n, (dx, dz, r) in enumerate(((0.015, 0.04, 0.112), (0.05, -0.02, 0.1), (0.082, -0.078, 0.088))):
            at = (c[0] + s * dx, c[1] + 0.005, c[2] + dz)
            k.put(ball(at, r, m if n % 2 else dark, 3, scale=(1.05, 1.1, 0.68)), bone)
            k.put(ball((at[0] + s * 0.02, at[1] - r * 1.05, at[2] - 0.012), 0.011, stud, 1), bone)

def chest_plate(k):
    m, trim, dark = steel(), steel("c2", 0.8), mat("fix", 0.4, 0.45, 0.6, 0.8, 80)
    k.shell(lambda i, p: k.has(i, *TORSO, "upperarm") and k.waist - 0.05 < p[2] < k.neck - 0.03, 0.034, dark)
    k.shell(lambda i, p: k.has(i, "spine", "clavicle", "breast") and k.waist + 0.06 < p[2] < k.neck - 0.05, 0.047, m)
    k.hoop(k.neck - 0.012, (k.hd["neck_01"][1] - 0.012, 0.09, 0.088), 0.024, trim, "spine_03", tilt=0.02)
    for z in (k.waist + 0.055, k.waist + 0.02, k.waist - 0.015):
        k.hoop(z, k.ring(z, "spine", "pelvis", off=0.04), 0.021, m, "spine_01")
    chest = k.neck - 0.2
    cy, rx, ry = k.ring(chest, "spine", off=0.052)
    k.put(tube((0, cy - ry, chest + 0.09), (0, k.ring(k.waist + 0.08, "spine", off=0.045)[0] - k.ring(k.waist + 0.08, "spine", off=0.045)[2], k.waist + 0.08), 0.013, 0.009, trim, 6), "spine_02")
    for s, bone in ((1, "upperarm_l"), (-1, "upperarm_r")):
        c = k.hd[bone]
        for n, (dx, dz, r) in enumerate(((0.012, 0.045, 0.112), (0.05, -0.02, 0.098), (0.085, -0.085, 0.082))):
            k.put(ball((c[0] + s * dx, c[1] + 0.005, c[2] + dz), r, m, 3, scale=(1.05, 1.05, 0.7)), bone)
        for y in (-0.05, 0.0, 0.05):
            k.put(tube((c[0] + s * 0.03, c[1] + y, c[2] + 0.1), (c[0] + s * 0.08, c[1] + y * 1.4, c[2] + 0.18), 0.018, 0.002, trim, 6), bone)
        for y0, bone2 in ((-1, "thigh_l" if s > 0 else "thigh_r"),):    # nabiodrniki
            cy, rx, ry = k.ring(k.waist - 0.05, "pelvis", "spine_01", "thigh", off=0.05)
            for n in range(3):
                k.put(box((s * (rx * 0.62 + n * 0.012), cy - ry * 0.72 - 0.03 - n * 0.012, k.waist - 0.09 - n * 0.055), (0.15, 0.022, 0.075), m, (0.08, 0, s * 0.6), 0.008), "pelvis")

def gloves_leather(k):
    m, trim = leather(), steel("c2", 0.75)
    wrist = abs(k.hd["hand_l"][0])
    k.shell(lambda i, p: k.has(i, *HANDS), 0.01, m)
    k.shell(lambda i, p: k.has(i, "lowerarm", "hand") and wrist - 0.16 < abs(p[0]) < wrist + 0.02, 0.034, m)
    k.shell(lambda i, p: k.has(i, "lowerarm") and wrist - 0.06 < abs(p[0]) < wrist - 0.01, 0.041, trim)

def gloves_plate(k):
    m, trim = steel(), steel("c2", 0.8)
    wrist = abs(k.hd["hand_l"][0]); elbow = abs(k.hd["lowerarm_l"][0])
    k.shell(lambda i, p: k.has(i, *HANDS), 0.014, m)
    k.shell(lambda i, p: k.has(i, "lowerarm", "hand") and elbow + 0.03 < abs(p[0]) < wrist + 0.02, 0.037, m)
    k.shell(lambda i, p: k.has(i, "lowerarm") and elbow + 0.02 < abs(p[0]) < elbow + 0.075, 0.05, trim)
    for s, e in ((1, "l"), (-1, "r")):
        c = k.hd["lowerarm_" + e]
        k.put(ball((c[0], c[1] + 0.03, c[2]), 0.058, m, 2, scale=(1, 0.9, 1)), "lowerarm_" + e)
        k.put(tube((c[0], c[1] + 0.07, c[2]), (c[0] + s * 0.01, c[1] + 0.14, c[2] + 0.01), 0.02, 0.002, trim, 6), "lowerarm_" + e)

def boots_leather(k):
    m, trim = leather(), steel("c2", 0.75)
    k.shell(lambda i, p: k.has(i, "calf", *FEET) and p[2] < k.knee - 0.06, 0.047, m, relax=4)
    k.shell(lambda i, p: k.has(i, "calf") and k.knee - 0.13 < p[2] < k.knee - 0.05, 0.058, m, noise=0.006)
    k.shell(lambda i, p: k.has(i, "calf", "foot") and 0.12 < p[2] < 0.155, 0.055, trim)

def boots_plate(k):
    m, trim = steel(), steel("c2", 0.8)
    k.shell(lambda i, p: k.has(i, "calf", *FEET) and p[2] < k.knee - 0.02, 0.047, m, relax=4)
    k.shell(lambda i, p: k.has(i, "calf", "foot") and 0.1 < p[2] < 0.15, 0.056, m)
    for s, e in ((1, "l"), (-1, "r")):
        c = k.hd["calf_" + e]
        k.put(ball((c[0], c[1] - 0.05, c[2] + 0.005), 0.076, m, 3, scale=(0.95, 0.85, 1.1)), "calf_" + e)
        k.put(tube((c[0], c[1] - 0.1, c[2] + 0.01), (c[0], c[1] - 0.165, c[2] + 0.045), 0.022, 0.002, trim, 6), "calf_" + e)
        f = k.hd["foot_" + e]
        k.put(tube((c[0], c[1] - 0.1, c[2] - 0.05), (f[0], f[1] - 0.087, f[2] + 0.06), 0.012, 0.01, trim, 6), "calf_" + e)

def belt_heavy(k):
    m, metal, pouch = leather(), steel("c2", 0.85), leather("fix", 0.45)
    z = k.waist + 0.012
    ring = k.ring(z, "spine", "pelvis", off=0.062)
    for dz in (-0.022, 0.0, 0.022): k.hoop(z + dz, ring, 0.021, m, "pelvis")
    cy, rx, ry = ring
    k.put(tube((0, cy - ry - 0.012, z), (0, cy - ry - 0.034, z), 0.052, 0.046, metal, 16), "pelvis")
    k.put(ball((0, cy - ry - 0.036, z), 0.022, pouch, 2), "pelvis")
    for t in np.linspace(0, 2 * math.pi, 15)[:-1]:
        if abs(t - 1.5 * math.pi) > 0.3: k.put(ball((math.cos(t) * (rx + 0.02), cy + math.sin(t) * (ry + 0.02), z), 0.013, metal, 1), "pelvis")
    for s in (-1, 1): k.put(box((s * (rx + 0.01), cy - 0.06, z - 0.075), (0.065, 0.1, 0.11), pouch, (0, 0, s * 0.3), 0.022), "pelvis")

def cloth_cape(k, m, length, width, ragged):
    top = k.neck - 0.01
    cy, rx, ry = k.ring(k.neck - 0.1, "spine_03", "clavicle", off=0.05, tol=0.06)
    back, nx, nz, vs, fs = cy + ry, 18, 16, [], []
    for j in range(nz + 1):
        u = j / nz
        for i in range(nx + 1):
            t = i / nx * 2 - 1
            low = length + (0.09 * abs(math.sin(i * 2.1)) if ragged else 0.0)
            wrap = (1 - u) ** 3
            x = t * width * (0.8 + 0.45 * u)
            y = back + 0.17 * u - (0.05 + 0.13 * wrap) * t * t + 0.024 * math.sin(i * 1.9) * min(1, u * 2)
            vs.append((x, y, top - (top - low) * u - 0.05 * wrap * abs(t)))
    for j in range(nz):
        for i in range(nx):
            a = j * (nx + 1) + i; fs.append((a, a + 1, a + nx + 2, a + nx + 1))
    k.rigid.append(Cloak(mesh(vs, fs, m, True), top, length))
    return cy, rx, ry

def cloak_long(k):
    m, trim = mat("c1", 0.55, grain=0.35), steel("c2", 0.8)
    cloth_cape(k, m, 0.1, 0.23, False)
    ring = (k.hd["neck_01"][1] + 0.005, 0.115, 0.115)
    k.hoop(k.neck - 0.028, ring, 0.034, m, "spine_03", tilt=0.035)
    k.put(ball((0, ring[0] - 0.14, k.neck - 0.065), 0.026, trim, 2), "spine_03")

def cloak_fur(k):
    m, fur, trim = mat("c1", 0.5, grain=0.5), mat("fix", 0.6, 0.95, grain=0.6, scale=60), steel("c2", 0.8)
    cloth_cape(k, m, 0.2, 0.26, True)
    rng = np.random.default_rng(3)
    cy = k.hd["neck_01"][1] + 0.01
    for _ in range(330):
        t = rng.uniform(-0.25 * math.pi, 1.25 * math.pi); r = rng.uniform(0.09, 0.2)
        x, y = math.cos(t) * r * 1.12, math.sin(t) * r * 0.8
        z = k.neck + 0.035 - (r - 0.09) * 0.62
        k.put(tube((x, cy + y, z), (x * 1.25, cy + y * 1.25, z - rng.uniform(0.03, 0.06)), 0.021, 0.003, fur, 5), "spine_03")
    for s in (-1, 1): k.put(ball((s * 0.075, cy - 0.125, k.neck - 0.05), 0.022, trim, 2), "spine_03")

# Broń i tarcza powstają wokół zera: chwyt w zerze, góra w +z.
def sword():
    m, trim, grip = steel("c1", 0.85), steel("c2", 0.8), leather("fix", 0.4)
    o = [blade([(0.07, 0.034), (0.12, 0.03), (0.5, 0.026), (0.62, 0.02), (0.71, 0.0005)], 0.011, m)]
    o += [tube((0, 0, -0.1), (0, 0, 0.06), 0.015, 0.017, grip, 8), ball((0, 0, -0.115), 0.027, trim, 2)]
    for s in (-1, 1):
        o += [tube((0, 0, 0.065), (s * 0.085, 0, 0.06), 0.017, 0.013, trim, 8), tube((s * 0.085, 0, 0.06), (s * 0.12, 0, 0.09), 0.013, 0.004, trim, 8)]
    return o + [ball((0, 0, 0.066), 0.025, trim, 2)]

def axe():
    m, trim, wood = steel("c1", 0.8), steel("c2", 0.75), mat("fix", 0.5, 0.8, grain=0.5, scale=40)
    head = [(0.0, 0.055), (0.07, 0.06), (0.15, 0.15), (0.185, 0.02), (0.165, -0.13), (0.08, -0.045), (0.0, -0.045)]
    o = [tube((0, 0, -0.2), (0, 0, 0.58), 0.016, 0.018, wood, 8), tube((0, 0, 0.43), (0, 0, 0.55), 0.027, 0.027, trim, 10)]
    for s in (-1, 1):
        pts = [(x + 0.015, z + 0.49) for x, z in head][::s]
        p = plate(pts, 0.0, m, 0.018 if s > 0 else -0.018); o.append(p)
    o += [tube((-0.02, 0, 0.49), (-0.12, 0, 0.47), 0.026, 0.002, m, 6), tube((0, 0, 0.57), (0, 0, 0.66), 0.018, 0.002, trim, 6)]
    for z in (-0.18, -0.06, 0.06): o.append(tube((0, 0, z), (0, 0, z + 0.02), 0.021, 0.021, trim, 8))
    return o

def staff():
    wood, trim, gem = mat("c1", 0.5, 0.8, grain=0.55, scale=40), steel("c2", 0.8), mat("fix", 0.97, 0.12, 0.0, 0.12)
    pts = [(0.012 * math.sin(z * 9), 0.01 * math.cos(z * 7), z) for z in np.linspace(-0.72, 0.68, 15)]
    o = [tube(a, b, 0.018, 0.018, wood, 8) for a, b in zip(pts, pts[1:])]
    o += [ball((0, 0, 0.8), 0.052, gem, 3), tube((0, 0, 0.64), (0, 0, 0.71), 0.024, 0.036, trim, 10), tube((0, 0, -0.76), (0, 0, -0.68), 0.008, 0.022, trim, 8)]
    for i in range(4):
        a = i * math.pi / 2 + 0.4; c, s = math.cos(a), math.sin(a)
        curve = [(0.025, 0.68), (0.075, 0.75), (0.08, 0.83), (0.045, 0.92)]
        for (r0, z0), (r1, z1) in zip(curve, curve[1:]):
            o.append(tube((c * r0, s * r0, z0), (c * r1, s * r1, z1), 0.013, 0.010 if z1 < 0.9 else 0.002, wood, 6))
    return o

def shield_round():
    wood, metal = mat("c1", 0.55, 0.8, grain=0.5, scale=30), steel("c2", 0.8)
    disc = [(math.cos(t) * 0.23, math.sin(t) * 0.23) for t in np.linspace(0, 2 * math.pi, 33)[:-1]]
    o = [plate(disc, 0.02, wood, 0.03)]
    for (x, z), (x1, z1) in zip(disc, disc[1:] + disc[:1]): o.append(tube((x, 0, z), (x1, 0, z1), 0.016, 0.016, metal, 6))
    o.append(ball((0, -0.03, 0), 0.066, metal, 3, scale=(1, 0.7, 1)))
    for a in range(4):
        c, s = math.cos(a * math.pi / 2), math.sin(a * math.pi / 2)
        o.append(tube((c * 0.05, -0.032, s * 0.05), (c * 0.22, -0.004, s * 0.22), 0.014, 0.012, metal, 6))
        for r in (0.11, 0.17): o.append(ball((c * r, -0.036 + r * 0.12, s * r), 0.013, metal, 1))
    return o

def shield_kite():
    face, metal, mark = steel("c1", 0.6), steel("c2", 0.8), steel("fix", 0.8)
    half = [(0, 0.27), (0.1, 0.25), (0.185, 0.2), (0.185, 0.05), (0.145, -0.14), (0.07, -0.28), (0, -0.37)]
    out = half + [(-x, z) for x, z in half[-2:0:-1]]
    o = [plate(out, 0.02, face, 0.045)]
    for (x, z), (x1, z1) in zip(out, out[1:] + out[:1]): o.append(tube((x, 0, z), (x1, 0, z1), 0.017, 0.017, metal, 6))
    o += [box((0, -0.05, -0.03), (0.03, 0.014, 0.4), mark, bevel=0.004), box((0, -0.05, 0.07), (0.2, 0.014, 0.03), mark, bevel=0.004), ball((0, -0.055, 0.07), 0.034, metal, 2)]
    return o

def amulet(k):
    chain, gem = steel("c1", 0.85), mat("c2", 0.95, 0.15, 0.2)
    z = k.neck - 0.17
    cy, rx, ry = k.ring(z, "spine", off=0.056)
    y = cy - ry
    for s in (-1, 1):
        a, b = np.array([s * 0.085, k.hd["neck_01"][1] - 0.075, k.neck - 0.005]), np.array([0, y, z + 0.03])
        for u in np.linspace(0, 1, 12): k.put(ball(tuple(a * (1 - u) + b * u - np.array([0, 0.02 * math.sin(u * math.pi), 0])), 0.0095, chain, 1), "spine_03")
    k.put(tube((0, y - 0.002, z), (0, y - 0.02, z), 0.04, 0.034, chain, 14), "spine_03")
    k.put(ball((0, y - 0.02, z), 0.024, gem, 2, scale=(1, 0.6, 1.1)), "spine_03")

def ring_band(k):
    m, gem = steel("c1", 0.85), mat("c2", 0.95, 0.12, 0.2)
    pts = [(math.cos(t) * 0.1, 0, math.sin(t) * 0.1) for t in np.linspace(0, 2 * math.pi, 37)]
    for a, b in zip(pts, pts[1:]): k.put(tube(a, b, 0.017, 0.017, m, 8), "pelvis")
    k.put(tube((0, 0, 0.1), (0, 0, 0.13), 0.03, 0.045, m, 10), "pelvis")
    k.put(ball((0, 0, 0.142), 0.042, gem, 2, scale=(1, 1, 0.8)), "pelvis")

def unit(v): v = np.array(v, float); return v / np.linalg.norm(v)

def hold_weapon(k, objs, up, edge, slide=0.0):
    z = unit(up); x = np.array(edge, float); x = unit(x - z * (x @ z))
    k.held(objs, "hand_r", k.fist("r") + z * slide, (x, np.cross(z, x), z))

def hold_shield(k, objs):
    out = unit((0.72, -0.69, 0.0)); up = np.array([0, 0, 1.0])
    R, t = k.idle["lowerarm_l"]
    c = R @ (k.hd["lowerarm_l"] * 0.35 + k.hd["hand_l"] * 0.65) + t
    k.held(objs, "lowerarm_l", c + out * 0.125, (np.cross(-out, up), -out, up))

FORWARD = (-0.16, -0.48, -0.88)
def bow():
    m, trim, string = leather("c1", 0.7), steel("c2", 0.8), mat("fix", 0.9, 0.7, grain=0)
    o = [tube((0, 0, -0.08), (0, 0, 0.08), 0.021, 0.021, leather("fix", 0.35), 8)]
    for s in (-1, 1):
        last = np.array([0.0, 0.0, s * 0.07])
        for i in range(1, 8):
            u = i / 7
            nxt = np.array([0.0, 0.17 * u ** 1.6 - 0.07 * max(0, u - 0.75) * 4 * u, s * (0.07 + 0.45 * u)])
            o.append(tube(last, nxt, 0.019 - 0.012 * u, 0.019 - 0.012 * (u + 1 / 7), m, 8)); last = nxt
        o.append(ball(tuple(last), 0.012, trim, 1))
        o.append(tube(tuple(last), (0, 0.13, 0), 0.0045, 0.0045, string, 4))
    return o


MODELS = {f.__name__: f for f in (helm_iron, helm_horned, helm_crown, chest_leather, chest_plate, gloves_leather, gloves_plate,
                                  boots_leather, boots_plate, belt_heavy, cloak_long, cloak_fur, amulet, ring_band)}
MODELS |= {
    "sword": lambda k: hold_weapon(k, sword(), FORWARD, (0, -0.6, 0.7)),
    "axe": lambda k: hold_weapon(k, axe(), FORWARD, (0, -0.6, -0.7)),
    "staff": lambda k: hold_weapon(k, staff(), (-0.06, -0.1, 1), (1, 0, 0), -0.02),
    "bow": lambda k: hold_weapon(k, bow(), (-0.05, -0.22, 0.97), (0, -1, -0.2)),
    "shield_round": lambda k: hold_shield(k, shield_round()),
    "shield_kite": lambda k: hold_shield(k, shield_kite()),
}
# Broń i tarcze na ikonach stoją prosto, a nie tak jak w dłoni: (budowa, obrót, przechył).
UPRIGHT = {"sword": (sword, 0, 45), "axe": (axe, 0, 40), "staff": (staff, 0, 45), "bow": (bow, 80, 30), "shield_round": (shield_round, 25, 0), "shield_kite": (shield_kite, 25, 0)}
ICON_ONLY = ("ring_band",)


def build(body, layer):
    """Zamiast characters.build: przedmiot, a jako zasłona ciało razem ze strojem."""
    if layer == "body":
        a = original(body, "body")
        if not current.startswith(UNDER_COAT): return a
        b = original(body, "outfit_traveler")
        return a[0] + b[0], a[1] + b[1]
    kit = Kit(body)
    MODELS[layer](kit)
    return kit.parts, kit.rigid

original = ch.build
current = ""
# Te przedmioty chowają się za połami stroju, resztę zasłania samo ciało.
UNDER_COAT = ("boots", "cloak", "sword", "axe", "staff", "bow", "shield")
# Wysokie przedmioty wystają ponad klatkę postaci: o taką część wysokości podnosi się kadr.
LIFT = {"helm": 0.12, "staff": 0.05, "bow": 0.04}


def lift(name): return next((v for k, v in LIFT.items() if name.startswith(k)), 0.0)


@bpy.app.handlers.persistent
def raise_camera(scene, *_):
    scene.camera.data.shift_y = lift(current)


def crop(sheet, size, path, up):
    """Obcina wszystkie klatki do wspólnego prostokąta i zwraca go."""
    w, h = size
    a = np.asarray(sheet)
    cols, rows = a.shape[1] // w, a.shape[0] // h
    cells = a.reshape(rows, h, cols, w, 4).transpose(0, 2, 1, 3, 4)
    used = cells[..., 3].max((0, 1)) > 8
    ys, xs = np.nonzero(used.any(1))[0], np.nonzero(used.any(0))[0]
    x0, x1, y0, y1 = max(0, xs[0] - 1), min(w, xs[-1] + 2), max(0, ys[0] - 1), min(h, ys[-1] + 2)
    part = cells[:, :, y0:y1, x0:x1].transpose(0, 2, 1, 3, 4).reshape(rows * (y1 - y0), cols * (x1 - x0), 4)
    Image.fromarray(part.copy(), "RGBA").save(path, optimize=True)
    return [int(x0), int(y0) - round(up * h), int(x1 - x0), int(y1 - y0)]


def icon(name, path):
    s = reset(24); ch.MATS.clear(); lights(2.4, 0.6)
    body = ch.Body()
    ch.TRIS = np.array([t for f in body.groups["body"] for t in ((f[0], f[1], f[2]), (f[0], f[2], f[3]))])
    turn, roll = 25, 0
    if name in UPRIGHT:
        make, turn, roll = UPRIGHT[name]
        kit = Kit(body)
        for o in make(): kit.put(o, "pelvis")
        G = {"pelvis": (np.eye(3), np.zeros(3))}; V = body.V
    else:
        kit = Kit(body); MODELS[name](kit)
        V, G = body.pose(None, 0)
    M = rot("y", roll) @ rot("z", -turn if name.startswith("shield") else turn)
    for p in kit.parts: p.update(V, normals(V, ch.TRIS), M)
    for p in kit.rigid: p.update(G, M)
    objs = [p.obj for p in kit.parts + kit.rigid]
    if name.startswith("gloves"):       # na ikonie jedna rękawica, za to duża
        for o in objs:
            bm = bmesh.new(); bm.from_mesh(o.data)
            bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.x < 0.12], context="VERTS"); bm.to_mesh(o.data); bm.free()
        objs = [o for o in objs if len(o.data.vertices)]
    pitch = math.radians(12)
    up, back = np.array([0, math.sin(pitch), math.cos(pitch)]), np.array([0, -math.cos(pitch), math.sin(pitch)])
    P = np.concatenate([np.array([v.co[:] for v in o.data.vertices]) for o in objs])
    u, x = P @ up, P[:, 0]
    cam = bpy.data.cameras.new("c"); cam.type = "ORTHO"; cam.ortho_scale = max(np.ptp(u), np.ptp(x)) * 1.1
    co = bpy.data.objects.new("c", cam); s.collection.objects.link(co); s.camera = co
    co.rotation_euler = (math.pi / 2 - pitch, 0, 0)
    co.location = Vector(up * (u.max() + u.min()) / 2 + back * 8 + np.array([(x.max() + x.min()) / 2, 0, 0]))
    s.render.resolution_x = s.render.resolution_y = ICON * 2
    shots = []
    tmp = os.path.join(tempfile.mkdtemp(), "i.png")
    for mask in (False, True):
        ch.mask_mode(mask); s.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        shots.append(np.asarray(Image.open(tmp).convert("RGBA").resize((ICON, ICON), Image.BOX), np.float32) / 255)
    beauty, masks = shots
    img = np.zeros((ICON, ICON, 4), np.uint8)
    img[..., 0] = np.clip(beauty[..., :3] @ np.array([0.3, 0.59, 0.11]) * 1.12 + 0.06, 0, 1) * 255
    img[..., 1:3] = masks[..., 1:3] * 255
    solid = Image.fromarray(((beauty[..., 3] > 0.4) * 255).astype(np.uint8))
    edge = (np.asarray(solid.filter(ImageFilter.MaxFilter(5))) > 0) & (beauty[..., 3] < 0.5)
    img[..., 3] = beauty[..., 3] * 255
    img[edge] = (14, 0, 0, 225)
    Image.fromarray(img, "RGBA").save(path, optimize=True)


if __name__ == "__main__":
    out = sys.argv[1]
    for d in ("world", "portrait", "icons"): os.makedirs(os.path.join(out, d), exist_ok=True)
    ch.build = build
    only = os.environ.get("ONLY")
    for name in sys.argv[2:] or MODELS:
        icon(name, os.path.join(out, "icons", name + ".png"))
        if name not in ICON_ONLY and only != "icon":
            tmp, current = tempfile.mkdtemp(), name
            bpy.app.handlers.render_pre[:] = [raise_camera]
            ch.render(name, tmp)
            bpy.app.handlers.render_pre.clear()
            meta = os.path.join(out, name + ".json")
            # przy ONLY=portrait położenie klatek świata zostaje z poprzedniego renderu
            boxes = json.load(open(meta)) if only and os.path.exists(meta) else {}
            for d, size in (("world", WORLD), ("portrait", PORTRAIT)):
                sheet = os.path.join(tmp, d, name + ".png")
                if os.path.exists(sheet): boxes[d] = crop(Image.open(sheet), size, os.path.join(out, d, name + ".png"), lift(name))
            json.dump(boxes, open(os.path.join(out, name + ".json"), "w"))
        print("gotowe", name, flush=True)
