"""Ikony skilli do assets/ui/skills. Użycie: python tools/skill_icons.py (wymaga pillow i numpy)."""
import math, os, re, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
S, OUT = 384, 176


class Pen:
    """Rysuje biały kształt w układzie 0..100."""
    def __init__(s): s.im = Image.new("L", (S, S)); s.d = ImageDraw.Draw(s.im)
    def p(s, pts): return [(x * S / 100, y * S / 100) for x, y in pts]
    def poly(s, *pts, v=255): s.d.polygon(s.p(pts), fill=v)
    def line(s, *pts, w=5, v=255):
        s.d.line(s.p(pts), fill=v, width=int(w * S / 100), joint="curve")
        for x, y in pts: s.dot(x, y, w / 2, v)
    def dot(s, x, y, r, v=255): s.d.ellipse(s.p([(x - r, y - r), (x + r, y + r)]), fill=v)
    def ring(s, x, y, r, w=4, v=255): s.arc(x, y, r, 0, 360, w, v)
    def arc(s, x, y, r, a, b, w=4, v=255, flat=1.0):
        pts = [(x + math.cos(math.radians(t)) * r, y + math.sin(math.radians(t)) * r * flat) for t in np.linspace(a, b, 60)]
        s.d.line(s.p(pts), fill=v, width=int(w * S / 100), joint="curve")
    def crescent(s, x, y, r, a, b, w):
        out = [(x + math.cos(t) * r, y + math.sin(t) * r) for t in np.linspace(math.radians(a), math.radians(b), 40)]
        inn = [(x + math.cos(t) * (r - w * math.sin(math.pi * i / 39)), y + math.sin(t) * (r - w * math.sin(math.pi * i / 39))) for i, t in enumerate(np.linspace(math.radians(a), math.radians(b), 40))]
        s.poly(*out, *inn[::-1])
    def turned(s, x, y, deg, pts, v=255):
        c, q = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        s.poly(*[(x + px * c - py * q, y + px * q + py * c) for px, py in pts], v=v)
    def sword(s, x, y, deg, k=1.0):
        s.turned(x, y, deg, [(-3 * k, 14 * k), (-4.5 * k, -34 * k), (0, -46 * k), (4.5 * k, -34 * k), (3 * k, 14 * k)])
        s.turned(x, y, deg, [(-14 * k, 12 * k), (14 * k, 12 * k), (12 * k, 18 * k), (-12 * k, 18 * k)])
        s.turned(x, y, deg, [(-2.6 * k, 18 * k), (2.6 * k, 18 * k), (3.4 * k, 33 * k), (-3.4 * k, 33 * k)])
    def dagger(s, x, y, deg, k=1.0):
        s.turned(x, y, deg, [(-5 * k, 6 * k), (-4 * k, -18 * k), (0, -30 * k), (4 * k, -18 * k), (5 * k, 6 * k)])
        s.turned(x, y, deg, [(-10 * k, 6 * k), (10 * k, 6 * k), (8 * k, 10 * k), (-8 * k, 10 * k)]); s.turned(x, y, deg, [(-3 * k, 10 * k), (3 * k, 10 * k), (3 * k, 24 * k), (-3 * k, 24 * k)])
    def arrow(s, x, y, deg, k=1.0):
        s.turned(x, y, deg, [(-1.8 * k, 34 * k), (-1.8 * k, -28 * k), (1.8 * k, -28 * k), (1.8 * k, 34 * k)])
        s.turned(x, y, deg, [(0, -44 * k), (8 * k, -24 * k), (0, -29 * k), (-8 * k, -24 * k)])
        for y0 in (20, 28, 36): s.turned(x, y, deg, [(0, y0 * k), (8 * k, (y0 + 8) * k), (8 * k, (y0 + 13) * k), (0, (y0 + 5) * k), (-8 * k, (y0 + 13) * k), (-8 * k, (y0 + 8) * k)])
    def shield(s, x, y, k=1.0, v=255):
        s.poly(*[(x + a * k, y + b * k) for a, b in ((0, -30), (12, -24), (25, -24), (24, 2), (16, 20), (0, 33), (-16, 20), (-24, 2), (-25, -24), (-12, -24))], v=v)
    def bolt(s, x, y, k=1.0, deg=0): s.turned(x, y, deg, [(a * k, b * k) for a, b in ((6, -40), (-16, 6), (-2, 4), (-8, 40), (17, -9), (3, -7))])
    def flame(s, x, y, k=1.0, v=255):
        s.poly(*[(x + a * k, y + b * k) for a, b in ((2, -34), (12, -16), (15, -20), (23, 2), (19, 18), (8, 28), (-8, 28), (-19, 18), (-22, 0), (-13, -14), (-9, -6), (-5, -20))], v=v)
    def skull(s, x, y, k=1.0):
        s.dot(x, y - 6 * k, 21 * k); s.d.rounded_rectangle(s.p([(x - 12 * k, y + 4 * k), (x + 12 * k, y + 25 * k)]), 12, fill=255)
        for q in (-1, 1): s.dot(x + q * 8.5 * k, y - 4 * k, 6 * k, 0)
        s.poly((x, y + 4 * k), (x + 3 * k, y + 10 * k), (x - 3 * k, y + 10 * k), v=0)
        for q in (-5, 0, 5): s.line((x + q * k, y + 17 * k), (x + q * k, y + 25 * k), w=1.6 * k, v=0)


def k_slash(p): p.crescent(24, 76, 62, -88, -2, 13); p.sword(37, 63, 45, 0.72)
def k_bash(p):
    p.shield(44, 52, 1.15); p.shield(44, 52, 0.85, 90); p.shield(44, 52, 0.7)
    for a in (-35, 0, 35): p.turned(76, 50, a + 90, [(-2.5, -6), (0, -20), (2.5, -6)])
def k_whirl(p): [p.crescent(50, 50, 42, a, a + 105, 13) for a in (0, 120, 240)]; p.sword(50, 53, 30, 0.62)
def k_charge(p):
    p.sword(62, 40, 58, 0.85)
    for y, l in ((36, 26), (54, 36), (72, 24)): p.line((10, y + 8), (10 + l, y), w=4)
def k_guard(p): p.shield(50, 50, 1.35); p.shield(50, 50, 1.05, 60); p.line((50, 30), (50, 70), w=7); p.line((36, 44), (64, 44), w=7)
def k_quake(p):
    p.line((50, 14), (44, 34), (56, 48), (46, 62), w=8); p.poly((8, 90), (22, 60), (34, 82), (48, 58), (60, 84), (76, 56), (92, 90))
    for x, y in ((22, 40), (78, 36), (68, 22)): p.dot(x, y, 5)
def k_shout(p):
    p.poly((14, 42), (34, 42), (58, 22), (58, 78), (34, 58), (14, 58))
    for r in (14, 25, 36): p.arc(58, 50, r, -42, 42, 5)
def k_verdict(p): p.sword(50, 56, 180, 1.0); p.poly((36, 4), (64, 4), (56, 30), (44, 30), v=120); p.arc(50, 86, 34, 0, 360, 4, flat=0.25)
def m_spark(p):
    for a in range(8): p.turned(50, 50, a * 45, [(-4, -8), (0, -42 if a % 2 == 0 else -26), (4, -8)])
    p.dot(50, 50, 13)
def m_fireball(p): p.dot(60, 60, 22); p.poly((44, 74), (76, 44), (52, 38), (56, 22), (38, 34), (30, 12), (26, 34), (10, 26), (28, 50), (14, 54), (38, 60)); p.dot(62, 62, 11, 120)
def m_frost(p):
    for a in range(6):
        c, s = math.cos(math.radians(a * 60 - 90)), math.sin(math.radians(a * 60 - 90)); p.line((50, 50), (50 + c * 40, 50 + s * 40), w=5)
        for r in (20, 30):
            for q in (-35, 35): e = math.radians(a * 60 - 90 + q); p.line((50 + c * r, 50 + s * r), (50 + c * r + math.cos(e) * 11, 50 + s * r + math.sin(e) * 11), w=3.5)
def m_blink(p):
    for x, v in ((28, 70), (42, 130), (62, 255)): p.dot(x, 26, 9, v); p.poly((x - 11, 38), (x + 11, 38), (x + 7, 62), (x + 9, 88), (x - 9, 88), (x - 7, 62), v=v)
    p.line((82, 34), (92, 50), (82, 66), w=5)
def m_chain(p): p.bolt(34, 42, 0.85, 12); p.bolt(66, 60, 0.85, 12); p.dot(18, 82, 6); p.dot(86, 18, 6)
def m_barrier(p): p.ring(50, 50, 40, 5); p.ring(50, 50, 31, 2.5, 150); p.poly((50, 18), (70, 50), (50, 82), (30, 50)); p.poly((50, 32), (61, 50), (50, 68), (39, 50), v=70)
def m_meteor(p): p.dot(38, 66, 20); p.poly((22, 54), (52, 82), (88, 26), (66, 40), (74, 8), (50, 34), (50, 12)); p.dot(34, 70, 6, 110); p.dot(45, 62, 4, 110)
def m_storm(p): p.flame(28, 54, 0.8); p.flame(72, 54, 0.8); p.flame(50, 44, 1.15); p.flame(50, 54, 0.6, 90); p.arc(50, 86, 38, 0, 360, 4, flat=0.2)
def bow(p, x=40, y=50, k=1.0): p.arc(x - 14 * k, y, 38 * k, -68, 68, 6 * k); p.line((x, y - 35 * k), (x - 6 * k, y), (x, y + 35 * k), w=2)
def r_shot(p): bow(p, 46); p.arrow(48, 50, 90, 0.9)
def r_triple(p): [p.arrow(50 + x, 52 + abs(x) * 0.2, a, 0.95) for x, a in ((-24, -24), (0, 0), (24, 24))]
def r_poison(p): p.arrow(56, 40, 45, 0.9); p.poly((26, 44), (38, 66), (26, 80), (14, 66)); p.dot(26, 69, 12.5); p.dot(48, 84, 6)
def r_leap(p): p.arc(50, 66, 34, 185, 350, 7); p.poly((6, 58), (28, 54), (18, 78)); p.poly((70, 84), (92, 84), (94, 74), (82, 72), (80, 52), (70, 52))
def r_pierce(p): p.arrow(50, 50, 90, 1.08); [p.arc(x, 50, 26, -90, 90, 4, flat=1.0) or p.arc(x, 50, 26, 90, 270, 2, 110) for x in (30, 58)]
def r_trap(p):
    p.arc(50, 62, 36, 180, 360, 6); p.arc(50, 62, 36, 0, 180, 6, flat=0.55)
    for a in range(200, 341, 28): c, s = math.cos(math.radians(a)), math.sin(math.radians(a)); p.turned(50 + c * 33, 62 + s * 33, a - 90, [(-5, 2), (0, -15), (5, 2)])
    for x in (28, 43, 57, 72): p.poly((x - 5, 78), (x, 60), (x + 5, 78))
def r_eye(p): p.poly((6, 50), (28, 28), (50, 21), (72, 28), (94, 50), (72, 72), (50, 79), (28, 72)); p.dot(50, 50, 21, 0); p.dot(50, 50, 15); p.poly((50, 37), (54, 50), (50, 63), (46, 50), v=0)
def r_rain(p): [p.arrow(x, y, 200, 0.62) for x, y in ((22, 34), (48, 26), (76, 36), (34, 66), (64, 64))]; p.arc(50, 90, 36, 0, 360, 3, flat=0.18)
def t_stab(p): p.dagger(56, 46, 45, 1.35); p.line((12, 60), (32, 52), w=3.5); p.line((26, 84), (38, 66), w=3.5)
def t_knives(p): [p.dagger(50 + math.sin(math.radians(a)) * 30, 82 - math.cos(math.radians(a)) * 40, a, 0.82) for a in (-60, -30, 0, 30, 60)]
def t_shadow(p): p.crescent(42, 50, 42, -80, 80, 24); p.dagger(48, 50, 90, 0.95)
def t_venom(p): p.dagger(42, 44, 0, 1.25); p.poly((74, 40), (86, 64), (74, 80), (62, 64)); p.dot(74, 67, 12.5); p.dot(60, 88, 5)
def t_smoke(p): [p.dot(x, y, r, v) for x, y, r, v in ((30, 62, 20, 170), (70, 62, 20, 170), (50, 44, 24, 220), (50, 68, 22, 255), (28, 34, 10, 130), (76, 32, 11, 130))]
def t_flurry(p): [p.crescent(20 + i * 13, 74 - i * 8, 46, -80, -5, 9) for i in range(4)]; p.dagger(34, 72, 45, 0.7)
def t_execute(p): p.skull(50, 46, 1.25); p.line((14, 90), (86, 90), w=5)
def t_dance(p): [p.dagger(50 + math.cos(math.radians(a)) * 27, 50 + math.sin(math.radians(a)) * 27, a + 165, 0.95) for a in (0, 90, 180, 270)]; p.ring(50, 50, 8, 4)


def main():
    out = os.path.join(ROOT, "assets/ui/skills"); os.makedirs(out, exist_ok=True)
    text = open(os.path.join(ROOT, "scripts/rpg/skills.gd"), encoding="utf-8").read()
    colors = {}
    for m in re.finditer(r'"([kmrt]_\w+)": \{(.*?)\},\n', text, re.S): colors[m[1]] = re.search(r'"color": "(\w{6})"', m[2])[1]
    y, x = np.mgrid[0:S, 0:S] / S
    for name, color in colors.items():
        pen = Pen(); globals()[name](pen)
        mask = np.asarray(pen.im, np.float32)[..., None] / 255
        c = np.array([int(color[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255
        d = np.hypot(x - 0.5, y - 0.45)[..., None]
        rng = np.random.default_rng(len(name))
        cloud = np.asarray(Image.fromarray((rng.random((9, 9)) * 255).astype(np.uint8)).resize((S, S), Image.BICUBIC), np.float32)[..., None] / 255
        back = (c * 0.55 + 0.03) * np.clip(1.05 - d * 1.55, 0.06, 1) * (0.55 + 0.6 * cloud) * 0.75
        glow = np.asarray(pen.im.filter(ImageFilter.GaussianBlur(S * 0.045)), np.float32)[..., None] / 255
        img = back + c * glow * 0.55
        shadow = np.asarray(pen.im.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(3)), np.float32)[..., None] / 255
        img = img * (1 - shadow * 0.75)
        light = np.clip(1.12 - y * 0.75, 0, 1)[..., None]
        fill = (c * 0.45 + 0.55) * light + c * (1 - light) * 0.85
        # delikatny blik z lewej góry
        soft = np.asarray(pen.im.filter(ImageFilter.GaussianBlur(5)), np.float32) / 255
        rim = np.clip(soft - np.roll(np.roll(soft, 5, 0), 5, 1), 0, 1)[..., None]
        fill = fill * 0.88 + rim * 0.9
        img = img * (1 - mask) + fill * mask
        Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8)).resize((OUT, OUT), Image.LANCZOS).save(os.path.join(out, name + ".png"))
    return sorted(colors)


if __name__ == "__main__":
    print(len(main()), "ikon")
