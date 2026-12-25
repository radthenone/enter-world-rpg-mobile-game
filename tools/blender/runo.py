"""Składa runo (rendery runo_*.png ze scenery.py) w jeden atlas z listą wycinków.

Użycie: python runo.py KATALOG_Z_RENDERAMI
"""
import glob, json, os, sys
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))); WIDTH = 512

def main(src):
    parts = []
    for path in glob.glob(os.path.join(src, "runo_*.png")): parts.append((os.path.basename(path)[5:-4], Image.open(path).convert("RGBA"), json.load(open(path[:-4] + ".json"))["origin"]))
    parts.sort(key=lambda p: -p[1].height); x = y = row = 0; table = {}; atlas = Image.new("RGBA", (WIDTH, 2048))
    for name, img, (ox, oy) in parts:
        if x + img.width > WIDTH: x, y, row = 0, y + row + 2, 0
        atlas.paste(img, (x, y)); table[name] = [x, y, img.width, img.height, round(-ox, 1), round(-oy, 1)]; x += img.width + 2; row = max(row, img.height)
    atlas.crop((0, 0, WIDTH, y + row)).save(os.path.join(ROOT, "assets/world/runo.png")); json.dump(dict(sorted(table.items())), open(os.path.join(ROOT, "assets/world/runo.json"), "w"), indent=1)

if __name__ == "__main__": main(sys.argv[1])
