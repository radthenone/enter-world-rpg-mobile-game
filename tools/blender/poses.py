"""Siedząca poza postaci: te same warstwy co w characters.py i equipment.py, po jednej klatce na kierunek.

Użycie: python poses.py [warstwy...]   zapisuje assets/characters/sit/<warstwa>.png i assets/equipment/sit/<model>.png
Arkusz: 4 kolumny i 2 wiersze klatek 192x240, stopy w tym samym miejscu co u stojącej postaci.
Uruchamiaj po każdej zmianie wyglądu postaci. Broni i tarczy nie ma, bo siedząca postać je odkłada.
"""
import os, shutil, sys, tempfile
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import characters as ch, equipment as eq, npc

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
GEAR = [m for m in eq.MODELS if m not in eq.ICON_ONLY and m not in eq.UPRIGHT]
W, H = 192, 240
plain_build = eq.original
BACK = 0.3    # biodra są tyle za punktem (0,0), żeby stopy zmieściły się w klatce

def sit(body, walk, idle):
    """Pośladki na wysokości stołka albo kłody, stopy na ziemi."""
    HEADS.update(body.heads)
    V, G = npc.pose(body, None, "", 9)
    low = V[sorted({i for f in body.groups["body"] for i in f}), 2].min()
    d = np.array([0, BACK, -low])
    return V + d, {k: (R, t + d) for k, (R, t) in G.items()}

def drape(update):
    """Płaszcz i poły dłuższe niż siedząca postać kładą się na ziemi za plecami."""
    def laid(self, G, M):
        update(self, G, np.eye(3))
        P = np.array([v.co[:] for v in self.obj.data.vertices])
        under = np.clip(0.015 - P[:, 2], 0, None)
        P[:, 2] += under; P[:, 1] += under * 0.25
        self.obj.data.vertices.foreach_set("co", (P @ M.T).astype(np.float32).ravel()); self.obj.data.update()
    return laid

def lap(self, G, M):
    """Poły leżą na udach do kolan, a dalej zwisają pionowo."""
    B = self.base
    hip, knee = HEADS["thigh_l"][2], HEADS["calf_l"][2] - 0.02
    (Rp, tp), (Rt, tt) = G["pelvis"], G[self.thigh]
    top = B.copy(); top[:, 2] = np.maximum(B[:, 2], knee)
    w = np.clip((hip + 0.12 - top[:, 2]) / 0.2, 0, 1)[:, None]
    P = (top @ Rp.T + tp) * (1 - w) + (top @ Rt.T + tt) * w
    P[:, 2] = np.maximum(P[:, 2] - (top[:, 2] - B[:, 2]), 0.015)
    self.obj.data.vertices.foreach_set("co", (P @ M.T).astype(np.float32).ravel()); self.obj.data.update()

HEADS = {}
ch.Rigid.update, ch.Skirt.update = drape(ch.Rigid.update), lap

def make(name):
    gear = name in GEAR
    ch.build = eq.build if gear else plain_build
    ch.Body.pose = sit
    ch.IDLE, ch.WALK = 1, 0
    eq.current = name
    os.environ["ONLY"] = "world"
    tmp = tempfile.mkdtemp()
    handlers = ch.bpy.app.handlers.render_pre
    handlers[:] = [eq.raise_camera] if gear else []
    ch.render(name, tmp)
    handlers.clear()
    column = Image.open(os.path.join(tmp, "world", name + ".png"))
    sheet = Image.new("RGBA", (W * 4, H * 2))
    up = round(eq.lift(name) * H) if gear else 0
    for d in range(8):
        cell = Image.new("RGBA", (W, H))
        cell.paste(column.crop((0, d * H, W, (d + 1) * H)), (0, -up))
        sheet.paste(cell, (d % 4 * W, d // 4 * H))
    out = os.path.join(ROOT, "assets", "equipment" if gear else "characters", "sit")
    os.makedirs(out, exist_ok=True)
    sheet.save(os.path.join(out, name + ".png"), optimize=True)
    shutil.rmtree(tmp)

if __name__ == "__main__":
    for name in sys.argv[1:] or ch.LAYERS + GEAR:
        make(name); print("gotowe", name, flush=True)
