"""Składa kwadraty z tools/bake_map.gd w assets/map w trzech wielkościach. Użycie: python tools/map_tiles.py KATALOG"""
import os, re, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "map")
SIDE, OUTSIDE = 1024, (0x22, 0x30, 0x4F)


def save(job):
    image, level, x, y = job
    image.save(f"{OUT}/{level}_{x}_{y}.webp", quality=90, method=5)


def main():
    os.makedirs(OUT, exist_ok=True)
    level = {}
    for name in os.listdir(sys.argv[1]):
        if found := re.fullmatch(r"(\d+)_(\d+)\.png", name):
            level[int(found[1]), int(found[2])] = Image.open(os.path.join(sys.argv[1], name)).convert("RGB")
    jobs = []
    for number in range(3):
        jobs += [(image, number, x, y) for (x, y), image in level.items()]
        smaller = {}
        for (x, y), image in level.items():
            sheet = smaller.setdefault((x // 2, y // 2), Image.new("RGB", (SIDE * 2, SIDE * 2), OUTSIDE))
            sheet.paste(image, (x % 2 * SIDE, y % 2 * SIDE))
        level = {key: sheet.resize((SIDE, SIDE), Image.LANCZOS) for key, sheet in smaller.items()}
    with ThreadPoolExecutor(4) as pool:
        list(pool.map(save, jobs))
    print(len(jobs), "kwadratów")


main()
