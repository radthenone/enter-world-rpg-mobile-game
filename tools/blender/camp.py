"""Rzeczy do obozowiska: śpiwory, kociołek nad ogniem i kłoda do siedzenia.

Użycie: python camp.py KATALOG_ROBOCZY   renderuje i dopisuje do assets/world
"""
import json, math, os, random, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import scenery, world
from common import *
from scenery import P, cloth, iron, wood
from install import clean

def bedroll(color, hair=None):
    """Śpiwór wzdłuż osi x, głowa od strony -x. Z włosami ktoś w nim śpi."""
    c, inner = cloth(color), cloth("#8c7c62")
    ball(P(-0.5, 0, 0.07), 0.17, inner, 3, scale=(0.8, 1.25, 0.42))
    n, m, full = 14, 12, hair is not None
    vs = []
    for i in range(n + 1):
        t = i / n; x = -0.36 + 1.0 * t
        end = math.sqrt(max(0.0, 1 - max(0.0, (t - 0.8) / 0.2) ** 2))
        half = (0.27 - 0.06 * t) * (0.35 + 0.65 * end)
        top = ((0.2 + 0.05 * math.sin(t * 5.2)) if full else 0.075) * (0.3 + 0.7 * end)
        for j in range(m + 1):
            a = math.pi * j / m
            fold = 1 + 0.05 * math.sin(i * 2.1 + j)
            vs.append(P(x, math.cos(a) * half, 0.012 + math.sin(a) ** 0.7 * top * fold))
    w = m + 1
    mesh(vs, [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(n) for j in range(m)], c, True)
    for k in range(9):      # odwinięty brzeg
        a, b = math.pi * k / 9, math.pi * (k + 1) / 9
        z = 0.2 if full else 0.085
        tube(P(-0.35, math.cos(a) * 0.28, 0.02 + math.sin(a) * z), P(-0.35, math.cos(b) * 0.28, 0.02 + math.sin(b) * z), 0.032, 0.032, inner, 8)
    if full:
        skin, locks = material("#c08c6c", 0.6, 0.06, 20, 0.05), material(hair, 0.7, 0.4, 40, 0.3)
        ball(P(-0.5, 0.01, 0.2), 0.105, skin, 3, scale=(1.12, 0.95, 0.95))
        ball(P(-0.55, -0.015, 0.215), 0.115, locks, 3, 0.05, scale=(1.0, 1.0, 0.92), rng=random.Random(3))

def pot():
    """Kociołek z gulaszem na trójnogu; stawiamy go na ognisku."""
    apex = P(0, 0, 1.02)
    for k in range(3):
        a = math.tau * k / 3 + 0.4
        beam(P(math.cos(a) * 0.46, math.sin(a) * 0.46, 0), P(-math.cos(a) * 0.04, -math.sin(a) * 0.04, 1.08), 0.045, wood("#4a3626"))
    beam(apex, P(0, 0, 0.66), 0.014, iron())
    ball(P(0, 0, 0.5), 0.21, iron(), 3, scale=(1, 1, 0.82))
    tube(P(0, 0, 0.58), P(0, 0, 0.64), 0.19, 0.215, iron(), 20)
    tube(P(0, 0, 0.62), P(0, 0, 0.645), 0.19, 0.19, material("#7a3a1c", 0.35, 0.5, 26, 0.4), 20)

def log():
    tube(P(-0.62, 0, 0.17), P(0.62, 0, 0.17), 0.17, 0.155, wood("#3f2d20"), 14)
    for x in (-0.625, 0.625): tube(P(x, 0, 0.17), P(x + math.copysign(0.012, x), 0, 0.17), 0.15, 0.14, wood("#8a6a48"), 14)

BUILD = {"spiwor": lambda: bedroll("#4a2f2c"), "spiwor_zajety": lambda: bedroll("#4a2f2c", "#3a261a"),
         "kociol": pot, "kloda": log}

if __name__ == "__main__":
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    scenery.BUILD.update(BUILD)
    folder = os.path.join(world.ROOT, "assets/world")
    table = os.path.join(folder, "offsets.json")
    offsets = json.load(open(table))
    for name in sys.argv[2:] or BUILD:
        scenery.material.__globals__["_cache"].clear()
        scenery.render(name, out)
        ox, oy = json.load(open(os.path.join(out, name + ".json")))["origin"]
        world.soften(clean(os.path.join(out, name + ".png"))).save(os.path.join(folder, name + ".png"))
        offsets[name] = [round(-ox), round(-oy)]
        print("gotowe", name, flush=True)
    json.dump(offsets, open(table, "w"), indent=1)
