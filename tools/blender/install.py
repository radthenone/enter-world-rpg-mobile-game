"""Przenosi rendery scenery.py do assets/ i ustawia w scenach tekstury oraz przesunięcia.

Użycie: python install.py KATALOG_Z_RENDERAMI
"""
import glob, json, os, re, shutil, sys
import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
BUILDINGS = ["dom_czerwony", "dom_niebieski", "dom_zielony", "dom_fioletowy", "karczma", "ratusz", "kuznia"]
TOWN_PROPS = ["beczka", "beczki", "skrzynie", "brama", "drogowskaz", "drzewo_1", "drzewo_2", "drzewo_3", "drzewo_4", "drzewo_5", "drzewo_6", "sosna", "kamien",
              "krzak", "kwiaty_1", "kwiaty_2", "latarnia", "lawka", "plot_x", "plot_y", "siano", "stragan_czerwony",
              "stragan_niebieski", "studnia"]

def clean(src):
    """Łapacz cieni zostawia ledwo widoczny kwadrat: usuwamy go i osłabiamy cień."""
    a = np.asarray(Image.open(src).convert("RGBA")).astype(np.float32)
    alpha = a[..., 3] / 255
    shadow = (alpha < .97) & (a[..., :3].max(2) < 30)
    alpha = np.where(shadow, np.clip(alpha - .12, 0, 1) * .8, alpha)
    a[..., 3] = alpha * 255
    a[alpha == 0] = 0
    return Image.fromarray(a.astype(np.uint8), "RGBA")

def main(src):
    origins = {}
    for meta in glob.glob(os.path.join(src, "*.json")):
        name = os.path.basename(meta)[:-5]
        if name.startswith("runo_"): continue     # składa je runo.py
        info = json.load(open(meta))
        folder = ("tiles/buildings" if name in BUILDINGS else "tiles/props" if name in TOWN_PROPS
                  else "interiors/rooms" if name.startswith("pokoj_") else "interiors/props")
        os.makedirs(os.path.join(ROOT, "assets", folder), exist_ok=True)
        shutil.copy(os.path.join(src, name + ".png"), os.path.join(ROOT, "assets", folder, name + ".png"))
        ox, oy = info["origin"]
        if name == "brama":
            oy += 88    # węzeł bramy stoi 44 px niżej, żeby dobrze sortować się z postacią
        origins[name] = (round(-ox), round(-oy))
    for scene in glob.glob(os.path.join(ROOT, "scenes/town/**/*.tscn"), recursive=True):
        text = open(scene).read()
        ids = {}
        def resource(m):
            line = m.group(0)
            name = m.group(2)
            ids[re.search(r' id="([^"]+)"', line).group(1)] = name
            line = re.sub(r' uid="[^"]*"', "", line)
            return line.replace(name + ".svg", name + ".png")
        text = re.sub(r'\[ext_resource type="Texture2D"[^\n]*path="res://assets/tiles/(buildings|props)/(\w+)\.(?:svg|png)"[^\n]*\]', resource, text)
        blocks = text.split("\n\n")
        for i, b in enumerate(blocks):
            m = re.search(r'texture = ExtResource\("([^"]+)"\)', b)
            if m and ids.get(m.group(1)) in origins:
                blocks[i] = re.sub(r"offset = Vector2\([^)]*\)", "offset = Vector2(%d, %d)" % origins[ids[m.group(1)]], b)
        open(scene, "w").write("\n\n".join(blocks))
    path = os.path.join(ROOT, "assets/interiors/offsets.json")    # rendery można przenosić częściami
    offsets = json.load(open(path)) | {k: v for k, v in origins.items() if k not in BUILDINGS + TOWN_PROPS}
    json.dump(dict(sorted(offsets.items())), open(path, "w"), indent=1)

if __name__ == "__main__":
    main(sys.argv[1])
