"""Znaczki na mapę i szyldy do assets/ui/map. Użycie: python tools/map_icons.py (wymaga pillow)."""
import math, os
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "map")
S, SIZE = 512, 128
CREAM, INK, GOLD = (255, 246, 222), (38, 22, 20), (232, 192, 112)


class Pen:
    """Rysuje kształt w układzie 0..100."""
    def __init__(s): s.im = Image.new("L", (S, S)); s.d = ImageDraw.Draw(s.im)
    def p(s, pts): return [(x * S / 100, y * S / 100) for x, y in pts]
    def poly(s, *pts, v=255): s.d.polygon(s.p(pts), fill=v)
    def box(s, x0, y0, x1, y1, r=0, v=255): s.d.rounded_rectangle(s.p([(x0, y0), (x1, y1)]), r * S / 100, fill=v)
    def dot(s, x, y, r, v=255): s.d.ellipse(s.p([(x - r, y - r), (x + r, y + r)]), fill=v)
    def line(s, *pts, w=5, v=255):
        s.d.line(s.p(pts), fill=v, width=int(w * S / 100), joint="curve")
        for x, y in pts: s.dot(x, y, w / 2, v)
    def arc(s, x, y, r, a, b, w=5, v=255):
        s.line(*[(x + math.cos(math.radians(a + (b - a) * i / 40)) * r, y + math.sin(math.radians(a + (b - a) * i / 40)) * r) for i in range(41)], w=w, v=v)


def karczma(p):
    p.arc(64, 54, 11, -90, 90, 6); p.box(30, 40, 62, 76, 4)
    for x, y, r in ((33, 37, 8), (44, 32, 9), (56, 36, 9)): p.dot(x, y, r)
    p.line((30, 45, ), (62, 45), w=2.5, v=0)
    for x in (39, 46, 53): p.line((x, 53), (x, 69), w=3, v=0)


def gildia(p):
    p.poly((28, 28), (50, 22), (72, 28), (71, 54), (62, 69), (50, 79), (38, 69), (29, 54))
    p.poly((50, 34), (54.5, 45), (66, 46), (57, 53.5), (60, 65), (50, 58.5), (40, 65), (43, 53.5), (34, 46), (45.5, 45), v=0)


def kuznia(p):
    p.poly((38, 48), (78, 48), (78, 54), (64, 60), (59, 67), (68, 76), (34, 76), (43, 67), (40, 60), (24, 55), (20, 48))
    p.line((40, 40), (62, 24), w=5); p.poly((55, 15), (72, 27), (66, 36), (49, 24))


def ratusz(p):
    p.poly((50, 20), (78, 38), (22, 38)); p.box(24, 41, 76, 46)
    for x in (29, 41, 53, 65): p.box(x, 49, x + 6.5, 69)
    p.box(22, 71, 78, 78)


def katedra(p):
    p.box(45, 20, 55, 80, 2); p.box(30, 35, 70, 45, 2)


def zamek(p):
    for x in (22, 62):
        p.box(x, 38, x + 16, 78)
        for k in (0, 6, 12): p.box(x + k, 32, x + k + 4, 42)
    p.box(36, 48, 64, 78); p.poly((40, 48), (40, 30), (60, 30), (60, 48))
    for x in (39, 48, 57): p.box(x, 24, x + 4.5, 34)
    p.box(44, 60, 56, 79, 6, v=0); p.box(44, 68, 56, 79, v=0)


def stajnia(p):
    p.arc(50, 45, 20, -215, 35, 11); p.line((33, 56), (37, 74), w=9); p.line((67, 56), (63, 74), w=9)
    for x, y in ((32, 45), (38, 32), (50, 26), (62, 32), (68, 45)): p.dot(x, y, 2.2, 0)


def dorozka(p):
    p.box(26, 28, 66, 56, 6); p.box(32, 34, 44, 45, 2, v=0); p.box(49, 34, 60, 45, 2, v=0); p.line((66, 54), (80, 48), w=4)
    for x, r in ((36, 12), (62, 12)): p.dot(x, 65, r + 3, 0); p.dot(x, 65, r); p.dot(x, 65, r - 4.5, 0); p.dot(x, 65, 3)


def loch(p):
    p.dot(50, 44, 22); p.box(37, 54, 63, 76, 3)
    for q in (-1, 1): p.dot(50 + q * 9, 46, 6.2, 0)
    p.poly((50, 54), (54, 61), (46, 61), v=0)
    for q in (-5, 0, 5): p.line((50 + q, 67), (50 + q, 76), w=1.8, v=0)


def potwory(p):
    for x in (0, 17, 34): p.poly((36 + x, 20), (43 + x, 26), (37 + x, 52), (24 + x, 78), (29 + x, 50))


def miejsce(p):
    p.poly(*[(50 + math.sin(i * math.pi / 5) * (30 if i % 2 == 0 else 13), 51 - math.cos(i * math.pi / 5) * (30 if i % 2 == 0 else 13)) for i in range(10)])


def cel(p):
    p.line((34, 20), (34, 80), w=6); p.poly((36, 22), (74, 32), (36, 52))


def targ(p):
    p.poly((24, 28), (76, 28), (82, 46), (18, 46))
    for x in (18, 34, 50, 66): p.dot(x + 8, 47, 8)
    for x in (37, 63): p.line((x, 29), (x, 45), w=2.5, v=0)
    p.box(24, 54, 29, 80); p.box(71, 54, 76, 80); p.box(24, 62, 76, 70)


def zadanie(p):
    p.poly((41, 18), (59, 18), (55, 58), (45, 58)); p.dot(50, 72, 8)


def gotowe(p):
    p.arc(50, 36, 15, -190, 60, 10); p.line((57, 49), (50, 60), w=10); p.dot(50, 77, 7)


COLORS = {targ: (170, 70, 96), zadanie: (226, 160, 22), gotowe: (58, 150, 62), karczma: (196, 104, 36), gildia: (44, 98, 176), kuznia: (92, 88, 102), ratusz: (46, 132, 108), katedra: (124, 82, 172),
          zamek: (186, 44, 58), stajnia: (134, 92, 56), dorozka: (30, 126, 146), loch: (84, 18, 28), potwory: (156, 40, 32),
          miejsce: (112, 116, 72), cel: (232, 84, 28)}


def main():
    os.makedirs(OUT, exist_ok=True)
    for draw, color in COLORS.items():
        pen = Pen(); draw(pen)
        badge = Image.new("RGBA", (S, S)); d = ImageDraw.Draw(badge)
        for r, fill in ((49, INK), (46, GOLD), (41, INK), (39, color)):
            d.ellipse([S * (50 - r) / 100, S * (50 - r) / 100, S * (50 + r) / 100, S * (50 + r) / 100], fill=fill + (255,))
        # jaśniejsza góra tarczy, jak na rysunku
        light = Image.new("L", (S, S)); ImageDraw.Draw(light).ellipse([S * .14, S * .13, S * .86, S * .62], fill=46)
        badge.paste(Image.new("RGBA", (S, S), (255, 255, 255, 255)), (0, 0), light)
        shape = pen.im.resize((S * 82 // 100,) * 2, Image.LANCZOS)
        mask = Image.new("L", (S, S)); mask.paste(shape, (S * 9 // 100,) * 2)
        badge.paste(Image.new("RGBA", (S, S), INK + (255,)), (0, 0), mask.filter(ImageFilter.MaxFilter(15)))
        badge.paste(Image.new("RGBA", (S, S), CREAM + (255,)), (0, 0), mask)
        badge.resize((SIZE, SIZE), Image.LANCZOS).save(f"{OUT}/{draw.__name__}.png")


main()
