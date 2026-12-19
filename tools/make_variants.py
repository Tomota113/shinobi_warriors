#!/usr/bin/env python3
"""Décline l'atlas d'un combattant en stades et palettes en recolorant la tunique (bleu clair).

Usage : python3 tools/make_variants.py <atlas.png> <atlas.json> <id> (ex. hayato)
Écrit assets/sprites/fighters/<id>_s{1,2,3}[_alt].png/.json et assets/sprites/portraits/<id>_s*.png
"""
import colorsys
import json
import os
import shutil
import sys

from PIL import Image

ROOT = os.path.join(os.path.dirname(__file__), "..")
# (teinte cible ou None, facteur saturation, facteur luminosité)
VARIANTS = {
    "s1": None,
    "s1_alt": (0.0, 1.0, 1.0),       # tunique cramoisie
    "s2": (None, 0.12, 1.25),        # manteau blanc du Tigre
    "s2_alt": (0.78, 0.8, 0.9),      # violet
    "s3": (0.12, 0.9, 1.25),         # or supernova
    "s3_alt": (0.36, 0.8, 1.1),      # jade
}


def recolor(img, target):
    if target is None:
        return img.copy()
    hue, sat_k, val_k = target
    out = img.copy()
    px = out.load()
    for y in range(out.size[1]):
        for x in range(out.size[0]):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
            # bleu de la tunique : assez clair (les cheveux et le pantalon marine restent intacts)
            if 0.52 <= h <= 0.70 and s > 0.25 and v > 0.42:
                nh = h if hue is None else hue
                nr, ng, nb = colorsys.hsv_to_rgb(nh, min(1, s * sat_k), min(1, v * val_k))
                px[x, y] = (int(nr * 255), int(ng * 255), int(nb * 255), a)
    return out


def portrait(atlas, meta):
    """Tête et épaules de la première pose d'idle, 48x48."""
    fw, fh = meta["frame_size"]
    row = meta["animations"]["idle"]["row"]
    cell = atlas.crop((0, row * fh, fw, row * fh + fh))
    x0, y0, x1, _ = cell.getbbox()
    cx = (x0 + x1) // 2
    return cell.crop((cx - 24, y0 - 2, cx + 24, y0 + 46))


def main():
    src_png, src_json, fid = sys.argv[1], sys.argv[2], sys.argv[3]
    atlas = Image.open(src_png).convert("RGBA")
    meta = json.load(open(src_json))
    for name, target in VARIANTS.items():
        img = recolor(atlas, target)
        base = os.path.join(ROOT, "assets", "sprites", "fighters", f"{fid}_{name}")
        img.save(base + ".png")
        shutil.copy(src_json, base + ".json")
        portrait(img, meta).save(os.path.join(ROOT, "assets", "sprites", "portraits", f"{fid}_{name}.png"))
        print("ok", name)


if __name__ == "__main__":
    main()
