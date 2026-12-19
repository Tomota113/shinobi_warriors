#!/usr/bin/env python3
"""Transforme des planches générées par IA (fond magenta) en atlas pixel art pour le jeu.

Entrée : un dossier contenant <anim>.jpg|png (une rangée de poses sur fond #FF00FF)
         et un manifest JSON : {"anim": {"frames": 6, "fps": 10, "loop": true}, ...}
Sortie : <out>.png (une rangée par animation) + <out>.json au format de SpriteAtlasLoader.

Usage : python3 tools/process_sprites.py <dossier_source> <manifest.json> <sortie_sans_ext> [hauteur_px]
"""
import json
import os
import sys

from PIL import Image, ImageFilter

TARGET_HEIGHT = 96      # hauteur debout (idle) en texels ; le jeu affiche à l'échelle 0.5
PALETTE_COLORS = 40
CELL = (200, 160)       # taille d'une case de l'atlas
ANCHOR = (100, 150)     # pieds du personnage dans la case
FEET_SINK = 9           # ancre déclarée plus haut : les semelles posent sur le bord du sol du décor


def key_magenta(img):
    """Fond magenta -> transparent, avec atténuation du liseré rose (JPG)."""
    img = img.convert("RGBA")
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a0 = px[x, y]
            if a0 < 64:  # PNG à fond transparent : on supprime le voile presque invisible
                px[x, y] = (0, 0, 0, 0)
                continue
            # « magenta-ité » : rouge et bleu hauts, vert bas
            m = min(r, b) - g
            if m > 110:
                px[x, y] = (0, 0, 0, 0)
            elif m > 40:
                # bord : on retire la teinte magenta et on garde semi-opaque
                a = int(255 * (110 - m) / 70)
                px[x, y] = (min(r, g + 40), g, min(b, g + 40), a)
    return img


def split_frames(img, expected, even=False):
    """Découpe la rangée en poses par projection des colonnes opaques."""
    alpha = img.getchannel("A")
    w, h = img.size
    cols = [sum(1 for y in range(0, h, 2) if alpha.getpixel((x, y)) > 128) for x in range(w)]
    runs, start = [], None
    for x, c in enumerate(cols + [0]):
        if c > 1 and start is None:
            start = x
        elif c <= 1 and start is not None:
            runs.append([start, x])
            start = None
    if (even or len(runs) != expected) and runs:
        # poses qui se touchent : on coupe aux colonnes les plus vides près des frontières régulières
        x0, x1 = runs[0][0], runs[-1][1]
        width = (x1 - x0) / expected
        cuts = [x0]
        for i in range(1, expected):
            guess = int(x0 + i * width)
            lo, hi = int(guess - width / 3), int(guess + width / 3)
            cuts.append(min(range(lo, hi), key=lambda x: (cols[x], abs(x - guess))))
        cuts.append(x1)
        runs = [[cuts[i], cuts[i + 1]] for i in range(expected)]
    while len(runs) > expected:
        gaps = [(runs[i + 1][0] - runs[i][1], i) for i in range(len(runs) - 1)]
        _, i = min(gaps)
        runs[i][1] = runs[i + 1][1]
        del runs[i + 1]
    frames = []
    for x0, x1 in runs:
        crop = img.crop((x0, 0, x1, h))
        bbox = crop.getbbox()
        frames.append(crop.crop(bbox) if bbox else crop)
    return frames


def to_pixel(frame, scale, palette_img):
    w, h = frame.size
    small = frame.resize((max(1, round(w * scale)), max(1, round(h * scale))), Image.LANCZOS)
    alpha = small.getchannel("A").point(lambda a: 255 if a > 110 else 0)
    rgb = small.convert("RGB").quantize(palette=palette_img, dither=Image.Dither.NONE).convert("RGB")
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return outline(out)


def feet_center(img):
    """Centre horizontal des pixels opaques dans les 12 % du bas de la pose."""
    a = img.getchannel("A")
    w, h = img.size
    xs = [x for y in range(int(h * 0.88), h) for x in range(w) if a.getpixel((x, y)) > 0]
    return sum(xs) // len(xs) if xs else w // 2


def outline(img):
    """Contour sombre d'1 texel autour de la silhouette (lisibilité façon sprite de jeu de combat)."""
    a = img.getchannel("A")
    grown = a.filter(ImageFilter.MaxFilter(3))
    w, h = img.size
    px, ap, gp = img.load(), a.load(), grown.load()
    for y in range(h):
        for x in range(w):
            if ap[x, y] == 0 and gp[x, y] > 0:
                px[x, y] = (20, 16, 30, 255)
    return img


def main():
    src, manifest_path, out = sys.argv[1], sys.argv[2], sys.argv[3]
    target = int(sys.argv[4]) if len(sys.argv) > 4 else TARGET_HEIGHT
    manifest = json.load(open(manifest_path))
    keyed = {}
    for anim, spec in manifest.items():
        path = next((os.path.join(src, anim + e) for e in (".png", ".jpg") if os.path.exists(os.path.join(src, anim + e))), None)
        if path is None:
            print("absent:", anim)
            continue
        keyed[anim] = split_frames(key_magenta(Image.open(path)), spec["frames"], spec.get("even", False))

    # Échelle de référence : hauteur médiane de l'idle -> target texels.
    ref = sorted(f.size[1] for f in keyed["idle"])[len(keyed["idle"]) // 2]
    # Palette commune construite sur l'idle pour des couleurs identiques dans toutes les animations.
    strip = Image.new("RGB", (sum(f.size[0] for f in keyed["idle"]), ref * 2), (0, 0, 0))
    x = 0
    for f in keyed["idle"]:
        strip.paste(f.convert("RGB"), (x, 0), f)
        x += f.size[0]
    palette_img = strip.quantize(colors=PALETTE_COLORS, method=Image.Quantize.MEDIANCUT)

    rows = list(keyed.keys())
    atlas = Image.new("RGBA", (CELL[0] * max(len(v) for v in keyed.values()), CELL[1] * len(rows)), (0, 0, 0, 0))
    meta = {"frame_size": list(CELL), "anchor": [ANCHOR[0], ANCHOR[1] - FEET_SINK], "texel_scale": 0.5, "animations": {}}
    for r, anim in enumerate(rows):
        spec = manifest[anim]
        # chaque planche est à sa propre échelle : on ramène sa hauteur médiane à target * h
        heights = sorted(f.size[1] for f in keyed[anim])
        strip_scale = target * spec.get("h", 1.0) / heights[len(heights) // 2]
        for c, f in enumerate(keyed[anim]):
            p = to_pixel(f, strip_scale, palette_img)
            # pieds sur l'ancre : on centre sur les pieds (bas de la silhouette), pas sur la boîte,
            # sinon un bras tendu ferait reculer le corps
            ox = ANCHOR[0] - feet_center(p) + spec.get("dx", 0)
            oy = ANCHOR[1] - p.size[1] + spec.get("dy", 0)
            atlas.alpha_composite(p, (c * CELL[0] + max(0, ox), r * CELL[1] + max(0, oy)))
        meta["animations"][anim] = {"row": r, "frames": len(keyed[anim]), "fps": spec["fps"], "loop": spec["loop"]}
        print(anim, len(keyed[anim]), "poses")
    atlas.save(out + ".png")
    json.dump(meta, open(out + ".json", "w"), indent=2)


if __name__ == "__main__":
    main()
