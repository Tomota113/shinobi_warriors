#!/usr/bin/env python3
"""Procedural pixel-art arena generator for Shinobi Warriors: Dual Era.

Generates parallax layers for:
- Sanctuaire Suspendu de Kaza-Dake -> assets/arenas/kaza_dake/
- 1x composite preview for review -> docs/preview/kaza_dake.png
"""

from __future__ import annotations

import math
import random
from pathlib import Path
from typing import Dict, List, Tuple

from PIL import Image, ImageDraw

ROOT_DIR: Path = Path(__file__).resolve().parent.parent
KAZA_DIR: Path = ROOT_DIR / "assets" / "arenas" / "kaza_dake"
PREVIEW_DIR: Path = ROOT_DIR / "docs" / "preview"

Color = Tuple[int, int, int, int]

# Palette azur, ivoire et or patiné (plus sombre et moins saturée que les combattants)
PALETTE: Dict[str, Color] = {
    "sky_0": (13, 22, 38, 255),
    "sky_1": (18, 30, 50, 255),
    "sky_2": (25, 42, 68, 255),
    "sky_3": (34, 57, 89, 255),
    "sky_4": (48, 76, 112, 255),
    "sky_5": (66, 98, 134, 255),
    "storm_cloud_dark": (24, 36, 56, 200),
    "storm_cloud_mid": (38, 56, 82, 210),
    "storm_cloud_light": (62, 86, 116, 210),
    "cloud_deep": (36, 52, 74, 255),
    "cloud_mid": (54, 75, 102, 255),
    "cloud_light": (86, 108, 134, 255),
    "cloud_rim": (136, 152, 168, 255),
    "cloud_ivory": (176, 184, 188, 255),
    "rock_dark": (22, 30, 44, 255),
    "rock_mid": (34, 45, 64, 255),
    "rock_light": (50, 64, 88, 255),
    "rock_edge": (76, 94, 120, 255),
    "wood_dark": (36, 27, 25, 255),
    "wood_mid": (56, 41, 35, 255),
    "wood_light": (78, 57, 47, 255),
    "wood_hi": (102, 76, 61, 255),
    "ivory_dark": (146, 140, 125, 255),
    "ivory_mid": (188, 181, 163, 255),
    "ivory_light": (222, 215, 196, 255),
    "gold_dark": (112, 82, 28, 255),
    "gold_mid": (168, 128, 48, 255),
    "gold_light": (214, 174, 78, 255),
    "roof_dark": (26, 40, 64, 255),
    "roof_mid": (38, 58, 90, 255),
    "roof_hi": (58, 84, 122, 255),
    "lantern_glow": (244, 200, 96, 255),
    "lantern_core": (255, 234, 164, 255),
    "azur_flag": (42, 84, 132, 255),
    "azur_flag_hi": (66, 118, 174, 255),
    "lightning_glow": (110, 162, 216, 150),
    "lightning_mid": (178, 214, 246, 235),
    "lightning_core": (242, 246, 255, 255),
    "floor_outline": (14, 18, 28, 255),
}

# Coordonnées exactes des moyeux de moulins dans windmill_towers.png (1180x420)
WINDMILL_HUBS: List[Tuple[int, int, float]] = [
    (210, 145, 0.95),
    (735, 115, 0.80),
    (990, 150, 0.90),
]


def _lerp_color(c0: Color, c1: Color, t: float) -> Color:
    t_clamped: float = max(0.0, min(1.0, t))
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t_clamped)),
        int(round(c0[1] + (c1[1] - c0[1]) * t_clamped)),
        int(round(c0[2] + (c1[2] - c0[2]) * t_clamped)),
        int(round(c0[3] + (c1[3] - c0[3]) * t_clamped)),
    )


def _draw_pixel_cloud_band(
    img: Image.Image,
    y_base: int,
    height_amp: int,
    seed: int,
    col_dark: Color,
    col_mid: Color,
    col_light: Color,
    col_rim: Color,
    bottom_fill_y: int,
) -> None:
    w, h = img.size
    px = img.load()
    # Harmoniques périodiques sur w pour bouclage horizontal parfait
    tau: float = math.tau
    rng: random.Random = random.Random(seed)
    p1: float = rng.uniform(0.0, tau)
    p2: float = rng.uniform(0.0, tau)
    p3: float = rng.uniform(0.0, tau)

    for x in range(w):
        ang: float = (x / float(w)) * tau
        wave: float = (
            math.sin(ang * 3.0 + p1) * 0.45
            + math.sin(ang * 7.0 + p2) * 0.35
            + math.sin(ang * 13.0 + p3) * 0.20
        )
        # Quantification en marches pixel-art
        top_y: int = y_base - int(round(wave * height_amp))
        top_y = (top_y // 2) * 2
        for y in range(max(0, top_y), min(h, bottom_fill_y)):
            depth: int = y - top_y
            # Tramage Bayer 2x2 simple aux transitions
            dither: int = (x & 1) ^ (y & 1)
            if depth < 2:
                col = col_rim
            elif depth < 6 + dither * 2:
                col = col_light
            elif depth < 16 + dither * 3:
                col = col_mid
            else:
                col = col_dark
            px[x, y] = col


def generate_sky_layers() -> Tuple[Image.Image, Image.Image]:
    w, h = 960, 720
    sky = Image.new("RGBA", (w, h), PALETTE["sky_0"])
    px = sky.load()

    stops: List[Tuple[float, Color]] = [
        (0.00, PALETTE["sky_0"]),
        (0.28, PALETTE["sky_1"]),
        (0.55, PALETTE["sky_2"]),
        (0.76, PALETTE["sky_3"]),
        (0.91, PALETTE["sky_4"]),
        (1.00, PALETTE["sky_5"]),
    ]

    for y in range(h):
        t_raw: float = y / float(h - 1)
        # Bandes tramées légères style pixel art
        c = stops[-1][1]
        for idx in range(len(stops) - 1):
            t0, c0 = stops[idx]
            t1, c1 = stops[idx + 1]
            if t0 <= t_raw <= t1:
                local_t: float = (t_raw - t0) / max(1e-6, (t1 - t0))
                # Quantifie en 8 paliers par segment avec tramage
                stepped: float = int(local_t * 8.0) / 8.0
                c = _lerp_color(c0, c1, stepped)
                break
        for x in range(w):
            if ((x + y) & 1) == 0 and y % 5 == 0 and y > 120:
                px[x, y] = _lerp_color(c, PALETTE["sky_3"], 0.18)
            else:
                px[x, y] = c

    # Nappes de nuages d'orage en altitude (bouclables)
    cloud_overlay = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    _draw_pixel_cloud_band(
        cloud_overlay,
        y_base=390,
        height_amp=26,
        seed=101,
        col_dark=(20, 32, 50, 120),
        col_mid=(28, 44, 68, 145),
        col_light=(40, 62, 92, 160),
        col_rim=(58, 86, 122, 150),
        bottom_fill_y=520,
    )
    _draw_pixel_cloud_band(
        cloud_overlay,
        y_base=490,
        height_amp=22,
        seed=202,
        col_dark=(24, 38, 60, 155),
        col_mid=(34, 52, 78, 170),
        col_light=(48, 72, 104, 175),
        col_rim=(70, 98, 134, 175),
        bottom_fill_y=640,
    )
    sky.alpha_composite(cloud_overlay)

    # Version alternative avec éclairs lointains
    lightning = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    ldraw = ImageDraw.Draw(lightning)

    # Halo lumineux dans les nuages autour des impacts
    for lx, ly, rad in [(180, 290, 95), (520, 240, 110), (810, 310, 85)]:
        for r in range(rad, 8, -12):
            alpha: int = int(95 * (1.0 - r / float(rad)))
            ldraw.ellipse(
                [lx - r, ly - r // 2, lx + r, ly + r // 2],
                fill=(100, 150, 210, alpha),
            )

    def draw_bolt(x0: int, y0: int, segments: List[Tuple[int, int]], branch_idx: int) -> None:
        cx, cy = x0, y0
        pts: List[Tuple[int, int]] = [(cx, cy)]
        for dx, dy in segments:
            cx += dx
            cy += dy
            pts.append((cx, cy))
        # Lueur externe
        for i in range(len(pts) - 1):
            ldraw.line([pts[i], pts[i + 1]], fill=PALETTE["lightning_glow"], width=5)
            ldraw.line([pts[i], pts[i + 1]], fill=PALETTE["lightning_mid"], width=3)
            ldraw.line([pts[i], pts[i + 1]], fill=PALETTE["lightning_core"], width=1)
        if 0 <= branch_idx < len(pts):
            bx, by = pts[branch_idx]
            b_pts = [(bx, by), (bx + 18, by + 26), (bx + 10, by + 54), (bx + 26, by + 84)]
            for i in range(len(b_pts) - 1):
                ldraw.line([b_pts[i], b_pts[i + 1]], fill=PALETTE["lightning_glow"], width=3)
                ldraw.line([b_pts[i], b_pts[i + 1]], fill=PALETTE["lightning_mid"], width=1)

    draw_bolt(190, 180, [(-16, 36), (22, 34), (-26, 42), (18, 40), (-14, 48), (10, 44)], 2)
    draw_bolt(525, 130, [(14, 42), (-24, 38), (20, 44), (-18, 46), (12, 42), (-10, 40)], 3)
    draw_bolt(815, 200, [(-12, 34), (16, 36), (-20, 40), (14, 38), (-8, 42)], 1)

    sky_lightning = sky.copy()
    sky_lightning.alpha_composite(lightning)
    return sky, sky_lightning


def generate_clouds_sea() -> Image.Image:
    w, h = 960, 360
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    # Plan lointain
    _draw_pixel_cloud_band(
        img,
        y_base=110,
        height_amp=22,
        seed=303,
        col_dark=PALETTE["cloud_deep"],
        col_mid=PALETTE["cloud_mid"],
        col_light=PALETTE["cloud_light"],
        col_rim=PALETTE["cloud_rim"],
        bottom_fill_y=h,
    )
    # Plan médian
    _draw_pixel_cloud_band(
        img,
        y_base=178,
        height_amp=28,
        seed=404,
        col_dark=(28, 40, 58, 255),
        col_mid=PALETTE["cloud_deep"],
        col_light=PALETTE["cloud_mid"],
        col_rim=PALETTE["cloud_ivory"],
        bottom_fill_y=h,
    )
    # Plan avant doux
    _draw_pixel_cloud_band(
        img,
        y_base=248,
        height_amp=24,
        seed=505,
        col_dark=(20, 30, 46, 255),
        col_mid=(32, 46, 68, 255),
        col_light=PALETTE["cloud_mid"],
        col_rim=PALETTE["cloud_rim"],
        bottom_fill_y=h,
    )
    return img


def _draw_rock_spire(
    draw: ImageDraw.ImageDraw,
    cx: int,
    top_y: int,
    bottom_y: int,
    half_w_top: int,
    half_w_bot: int,
    seed: int,
) -> None:
    rng = random.Random(seed)
    steps = max(4, (bottom_y - top_y) // 18)
    left_pts: List[Tuple[int, int]] = []
    right_pts: List[Tuple[int, int]] = []
    for i in range(steps + 1):
        t = i / float(steps)
        y = int(round(top_y + (bottom_y - top_y) * t))
        hw = int(round(half_w_top + (half_w_bot - half_w_top) * t))
        jitter_l = rng.randint(-6, 6) if 0 < i < steps else 0
        jitter_r = rng.randint(-6, 6) if 0 < i < steps else 0
        left_pts.append((cx - hw + jitter_l, y))
        right_pts.append((cx + hw + jitter_r, y))

    poly = left_pts + list(reversed(right_pts))
    draw.polygon(poly, fill=PALETTE["rock_dark"])

    # Face éclairée à gauche / crête rocheuse
    lit_poly = left_pts + [(cx + rng.randint(-4, 6), y) for _, y in reversed(left_pts)]
    draw.polygon(lit_poly, fill=PALETTE["rock_mid"])

    for i in range(len(left_pts) - 1):
        draw.line([left_pts[i], left_pts[i + 1]], fill=PALETTE["rock_edge"], width=2)
    # Quelques strates
    for s in range(1, steps, 2):
        lx, ly = left_pts[s]
        rx, _ = right_pts[s]
        mid_x = (lx + rx) // 2
        draw.line([(lx + 4, ly), (mid_x, ly + 4)], fill=PALETTE["rock_light"], width=1)


def _draw_asian_roof(draw: ImageDraw.ImageDraw, cx: int, y_eave: int, half_w: int, h: int) -> None:
    # Toit incurvé asiatique avec tuiles azur sombre et faîte or/ivoire
    pts = [
        (cx - half_w - 8, y_eave - 4),
        (cx - half_w + 6, y_eave + 3),
        (cx + half_w - 6, y_eave + 3),
        (cx + half_w + 8, y_eave - 4),
        (cx + int(half_w * 0.45), y_eave - h + 4),
        (cx, y_eave - h),
        (cx - int(half_w * 0.45), y_eave - h + 4),
    ]
    draw.polygon(pts, fill=PALETTE["roof_dark"])
    # Versant gauche éclairé
    lit = [
        (cx - half_w - 8, y_eave - 4),
        (cx - half_w + 6, y_eave + 3),
        (cx, y_eave + 3),
        (cx, y_eave - h),
        (cx - int(half_w * 0.45), y_eave - h + 4),
    ]
    draw.polygon(lit, fill=PALETTE["roof_mid"])
    # Bordures ivoire/or
    draw.line(
        [(cx - half_w - 8, y_eave - 4), (cx - int(half_w * 0.45), y_eave - h + 4), (cx, y_eave - h)],
        fill=PALETTE["roof_hi"],
        width=2,
    )
    draw.line(
        [(cx, y_eave - h), (cx + int(half_w * 0.45), y_eave - h + 4), (cx + half_w + 8, y_eave - 4)],
        fill=PALETTE["roof_mid"],
        width=1,
    )
    # Ornements dorés aux pointes + flèche faîtière
    draw.rectangle([cx - 2, y_eave - h - 7, cx + 2, y_eave - h], fill=PALETTE["gold_mid"])
    draw.rectangle([cx - 1, y_eave - h - 9, cx + 1, y_eave - h - 6], fill=PALETTE["gold_light"])
    for ex in (cx - half_w - 8, cx + half_w + 7):
        draw.rectangle([ex - 1, y_eave - 6, ex + 1, y_eave - 3], fill=PALETTE["gold_light"])


def _draw_lantern(draw: ImageDraw.ImageDraw, x: int, y: int) -> None:
    draw.rectangle([x - 3, y - 4, x + 3, y + 4], fill=PALETTE["gold_dark"])
    draw.rectangle([x - 2, y - 3, x + 2, y + 3], fill=PALETTE["lantern_glow"])
    draw.rectangle([x - 1, y - 1, x + 1, y + 1], fill=PALETTE["lantern_core"])
    draw.line([(x - 4, y - 5), (x + 4, y - 5)], fill=PALETTE["roof_dark"], width=1)
    draw.line([(x - 3, y + 5), (x + 3, y + 5)], fill=PALETTE["gold_mid"], width=1)


def generate_monastery_peaks() -> Image.Image:
    w, h = 1120, 420
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Pitons rocheux lointains
    _draw_rock_spire(draw, 110, 145, 420, 18, 65, 11)
    _draw_rock_spire(draw, 290, 185, 420, 26, 78, 22)
    _draw_rock_spire(draw, 560, 120, 420, 75, 130, 33)
    _draw_rock_spire(draw, 840, 175, 420, 32, 85, 44)
    _draw_rock_spire(draw, 1020, 135, 420, 20, 70, 55)

    # Monastère principal sur le piton central (x ~ 560)
    # Terrasses en pierre
    draw.rectangle([470, 155, 650, 175], fill=PALETTE["rock_light"])
    draw.rectangle([470, 155, 650, 159], fill=PALETTE["ivory_dark"])
    draw.rectangle([490, 125, 630, 155], fill=PALETTE["ivory_mid"])
    draw.rectangle([575, 125, 630, 155], fill=PALETTE["ivory_dark"])
    # Piliers bois & or
    for px_col in (495, 520, 545, 575, 600, 623):
        draw.rectangle([px_col, 125, px_col + 3, 155], fill=PALETTE["wood_mid"])
    draw.rectangle([488, 123, 632, 126], fill=PALETTE["gold_mid"])
    _draw_asian_roof(draw, 560, 124, 80, 28)

    # Étage supérieur / pagode du sanctuaire
    draw.rectangle([525, 68, 595, 96], fill=PALETTE["ivory_mid"])
    draw.rectangle([562, 68, 595, 96], fill=PALETTE["ivory_dark"])
    for px_col in (528, 544, 576, 590):
        draw.rectangle([px_col, 68, px_col + 2, 96], fill=PALETTE["wood_mid"])
    _draw_asian_roof(draw, 560, 69, 48, 22)

    # Pavillon latéral gauche (x ~ 290)
    draw.rectangle([262, 158, 318, 185], fill=PALETTE["ivory_dark"])
    draw.rectangle([262, 158, 290, 185], fill=PALETTE["ivory_mid"])
    _draw_asian_roof(draw, 290, 159, 36, 16)

    # Pavillon latéral droit (x ~ 840)
    draw.rectangle([814, 150, 866, 176], fill=PALETTE["ivory_dark"])
    draw.rectangle([814, 150, 840, 176], fill=PALETTE["ivory_mid"])
    _draw_asian_roof(draw, 840, 151, 34, 15)

    # Lanternes du monastère
    for lx, ly in [(482, 146), (638, 146), (520, 92), (600, 92), (268, 174), (860, 166)]:
        _draw_lantern(draw, lx, ly)

    return img


def generate_windmills() -> Tuple[Image.Image, Image.Image]:
    # 1. Tours des moulins (1180x420)
    w, h = 1180, 420
    towers = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(towers)

    for idx, (hx, hy, sc) in enumerate(WINDMILL_HUBS):
        base_y = h
        spire_top = hy + int(22 * sc)
        _draw_rock_spire(
            draw,
            hx,
            spire_top,
            base_y,
            int(28 * sc),
            int(62 * sc),
            seed=700 + idx,
        )
        # Beffroi en charpente de bois
        top_w = int(18 * sc)
        bot_w = int(32 * sc)
        top_y = hy - int(16 * sc)
        charpente_bot = hy + int(48 * sc)
        draw.polygon(
            [
                (hx - top_w, top_y),
                (hx + top_w, top_y),
                (hx + bot_w, charpente_bot),
                (hx - bot_w, charpente_bot),
            ],
            fill=PALETTE["wood_dark"],
        )
        # Montants + croisillons
        draw.line([(hx - top_w, top_y), (hx - bot_w, charpente_bot)], fill=PALETTE["wood_light"], width=4)
        draw.line([(hx + top_w, top_y), (hx + bot_w, charpente_bot)], fill=PALETTE["wood_mid"], width=4)
        draw.line([(hx - top_w, top_y + 10), (hx + bot_w, charpente_bot - 6)], fill=PALETTE["wood_mid"], width=2)
        draw.line([(hx + top_w, top_y + 10), (hx - bot_w, charpente_bot - 6)], fill=PALETTE["wood_mid"], width=2)
        _draw_asian_roof(draw, hx, top_y + 2, int(28 * sc), int(14 * sc))

        # Logement du moyeu (or patiné)
        r = max(6, int(8 * sc))
        draw.ellipse([hx - r, hy - r, hx + r, hy + r], fill=PALETTE["gold_dark"], outline=PALETTE["wood_dark"])
        draw.ellipse([hx - r + 2, hy - r + 2, hx + r - 2, hy + r - 2], fill=PALETTE["gold_mid"])

    # 2. Pales séparées (160x160, moyeu centré exactement à (80, 80))
    bw, bh = 160, 160
    blades = Image.new("RGBA", (bw, bh), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(blades)
    cx, cy = 80, 80

    # 4 bras principaux + voiles en toile ivoire à croisillons
    arm_len = 74
    # Bras haut, bas, gauche, droite
    arms = [
        (0, -1, 1, 0),
        (1, 0, 0, 1),
        (0, 1, -1, 0),
        (-1, 0, 0, -1),
    ]
    for dx, dy, px_dir, py_dir in arms:
        # Voile (côté décalé du mât)
        p0 = (cx + dx * 16 + px_dir * 2, cy + dy * 16 + py_dir * 2)
        p1 = (cx + dx * (arm_len - 4) + px_dir * 2, cy + dy * (arm_len - 4) + py_dir * 2)
        p2 = (cx + dx * (arm_len - 4) + px_dir * 20, cy + dy * (arm_len - 4) + py_dir * 20)
        p3 = (cx + dx * 18 + px_dir * 16, cy + dy * 18 + py_dir * 16)
        bdraw.polygon([p0, p1, p2, p3], fill=PALETTE["ivory_mid"], outline=PALETTE["wood_dark"])
        # Bord lumineux ivoire
        bdraw.line([p0, p1], fill=PALETTE["ivory_light"], width=1)
        # Lattes de bois sur la voile
        for frac in (0.35, 0.55, 0.75, 0.92):
            sx = int(round(cx + dx * (16 + (arm_len - 20) * frac) + px_dir * 2))
            sy = int(round(cy + dy * (16 + (arm_len - 20) * frac) + py_dir * 2))
            ex = int(round(cx + dx * (16 + (arm_len - 20) * frac) + px_dir * 18))
            ey = int(round(cy + dy * (16 + (arm_len - 20) * frac) + py_dir * 18))
            bdraw.line([(sx, sy), (ex, ey)], fill=PALETTE["wood_mid"], width=1)
        # Poutre principale
        bdraw.line([(cx, cy), (cx + dx * arm_len, cy + dy * arm_len)], fill=PALETTE["wood_dark"], width=4)
        bdraw.line([(cx, cy), (cx + dx * arm_len, cy + dy * arm_len)], fill=PALETTE["wood_light"], width=2)

    # Moyeu central cerclé d'or
    bdraw.ellipse([cx - 9, cy - 9, cx + 9, cy + 9], fill=PALETTE["wood_dark"])
    bdraw.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=PALETTE["gold_mid"])
    bdraw.ellipse([cx - 4, cy - 4, cx + 4, cy + 4], fill=PALETTE["gold_light"])
    bdraw.rectangle([cx - 1, cy - 1, cx + 1, cy + 1], fill=PALETTE["ivory_light"])

    return towers, blades


def generate_bridges_peaks() -> Image.Image:
    w, h = 1240, 420
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # Pitons latéraux proches (sur les côtés pour ne pas gêner le centre du combat)
    _draw_rock_spire(draw, 70, 175, 420, 28, 72, 801)
    _draw_rock_spire(draw, 370, 235, 420, 22, 56, 802)
    _draw_rock_spire(draw, 870, 240, 420, 22, 58, 803)
    _draw_rock_spire(draw, 1165, 170, 420, 30, 74, 804)

    def draw_rope_bridge(x0: int, y0: int, x1: int, y1: int, sag: int, seed: int) -> None:
        span = max(1, x1 - x0)
        steps = span // 10
        rail_pts_top: List[Tuple[int, int]] = []
        deck_pts: List[Tuple[int, int]] = []
        for i in range(steps + 1):
            t = i / float(steps)
            x = int(round(x0 + span * t))
            curve = int(round(4.0 * sag * t * (1.0 - t)))
            y = int(round(y0 + (y1 - y0) * t + curve))
            deck_pts.append((x, y))
            rail_pts_top.append((x, y - 16))

        # Câbles porteurs
        for i in range(len(deck_pts) - 1):
            draw.line([rail_pts_top[i], rail_pts_top[i + 1]], fill=PALETTE["ivory_dark"], width=1)
            draw.line([deck_pts[i], deck_pts[i + 1]], fill=PALETTE["wood_dark"], width=3)

        # Cordes verticales + planches + fanions azur/or
        rng = random.Random(seed)
        for i, (px, py) in enumerate(deck_pts):
            if i % 2 == 0:
                draw.line([(px, py - 16), (px, py)], fill=PALETTE["ivory_dark"], width=1)
            if i < len(deck_pts) - 1:
                draw.rectangle([px - 3, py - 1, px + 3, py + 2], fill=PALETTE["wood_light"])
            if i % 5 == 2 and 0 < i < len(deck_pts) - 1:
                flag_col = PALETTE["azur_flag"] if (i + rng.randint(0, 1)) % 2 == 0 else PALETTE["gold_mid"]
                draw.polygon(
                    [(px - 2, py + 2), (px + 3, py + 2), (px + 1, py + 11)],
                    fill=flag_col,
                )

    # Deux ponts suspendus en chaînette vers la plateforme centrale
    draw_rope_bridge(75, 195, 370, 245, 22, 901)
    draw_rope_bridge(375, 245, 865, 248, 28, 902)
    draw_rope_bridge(870, 248, 1160, 190, 22, 903)

    # Poteaux en bois + lanternes aux ancrages
    for px, py in [(72, 192), (370, 242), (870, 245), (1162, 188)]:
        draw.rectangle([px - 2, py - 24, px + 2, py + 4], fill=PALETTE["wood_mid"])
        draw.rectangle([px - 3, py - 25, px + 3, py - 23], fill=PALETTE["gold_mid"])
        _draw_lantern(draw, px + 5, py - 18)

    return img


def generate_combat_floor() -> Image.Image:
    # Alignement exact : y_local = 40 correspond au niveau de sol monde (y = 300.0)
    w, h = 1280, 140
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)

    # 1. Petits piliers / rambarde basse à l'arrière du sol (y_local = 14..39)
    draw.rectangle([0, 32, w - 1, 39], fill=PALETTE["rock_dark"])
    draw.line([(0, 32), (w - 1, 32)], fill=PALETTE["rock_mid"], width=1)
    for px in range(32, w, 128):
        # Pilier pierre + lanterne basse sur les bords
        draw.rectangle([px - 8, 18, px + 8, 39], fill=PALETTE["rock_mid"])
        draw.rectangle([px - 10, 15, px + 10, 18], fill=PALETTE["ivory_dark"])
        draw.rectangle([px - 6, 13, px + 6, 15], fill=PALETTE["gold_dark"])
        if px in (32, 160, 1120, 1248):
            _draw_lantern(draw, px, 9)

    # 2. Ligne de surface nette (y_local = 40..44) : rebord ivoire & or très lisible
    draw.line([(0, 40), (w - 1, 40)], fill=PALETTE["floor_outline"], width=1)
    draw.line([(0, 41), (w - 1, 41)], fill=PALETTE["ivory_light"], width=1)
    draw.line([(0, 42), (w - 1, 42)], fill=PALETTE["ivory_mid"], width=1)
    draw.line([(0, 43), (w - 1, 43)], fill=PALETTE["gold_mid"], width=1)
    draw.line([(0, 44), (w - 1, 44)], fill=PALETTE["gold_dark"], width=1)

    # 3. Corps de la plateforme pierre et bois (y_local = 45..139)
    draw.rectangle([0, 45, w - 1, 76], fill=PALETTE["rock_mid"])
    draw.rectangle([0, 77, w - 1, 108], fill=PALETTE["rock_dark"])
    draw.rectangle([0, 109, w - 1, 139], fill=(16, 22, 34, 255))

    # Dalles de pierre régulières + joints sombres
    tile_w = 32
    for x in range(0, w, tile_w):
        draw.line([(x, 45), (x, 76)], fill=PALETTE["rock_dark"], width=1)
        draw.line([(x + 1, 45), (x + 1, 60)], fill=PALETTE["rock_light"], width=1)
        # Ornement doré tous les 4 carreaux
        if (x // tile_w) % 4 == 0:
            draw.rectangle([x + 11, 49, x + 21, 55], fill=PALETTE["gold_dark"])
            draw.rectangle([x + 13, 50, x + 19, 54], fill=PALETTE["gold_mid"])

    # Poutre longitudinale en bois sous les dalles (y_local = 74..92)
    draw.rectangle([0, 74, w - 1, 90], fill=PALETTE["wood_mid"])
    draw.line([(0, 74), (w - 1, 74)], fill=PALETTE["wood_hi"], width=1)
    draw.line([(0, 90), (w - 1, 90)], fill=PALETTE["wood_dark"], width=2)

    # Consoles / piliers de soutien en bois & équerres dorées sous la plateforme
    for cx in range(64, w, 160):
        draw.rectangle([cx - 10, 74, cx + 10, 139], fill=PALETTE["wood_dark"])
        draw.rectangle([cx - 7, 74, cx + 7, 139], fill=PALETTE["wood_mid"])
        draw.line([(cx - 22, 91), (cx - 8, 114)], fill=PALETTE["wood_light"], width=4)
        draw.line([(cx + 22, 91), (cx + 8, 114)], fill=PALETTE["wood_light"], width=4)
        draw.rectangle([cx - 6, 78, cx + 6, 86], fill=PALETTE["gold_mid"])
        draw.rectangle([cx - 3, 80, cx + 3, 84], fill=PALETTE["gold_light"])

    return img


def generate_preview(
    sky: Image.Image,
    clouds: Image.Image,
    monastery: Image.Image,
    towers: Image.Image,
    blades: Image.Image,
    bridges: Image.Image,
    floor: Image.Image,
) -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    # Composition à l'échelle 1x sur toute la largeur de l'arène (1280x560, y monde [-200..360])
    pw, ph = 1280, 560
    canvas = Image.new("RGBA", (pw, ph), PALETTE["sky_0"])

    # 1. Ciel (tuilé sur 1280 px, aligné avec KazaDake.tscn : y = -240 -> local -40)
    canvas.alpha_composite(sky, (0, 0), (0, 40, min(960, pw), min(720, 40 + ph)))
    if pw > 960:
        canvas.alpha_composite(sky, (960, 0), (0, 40, pw - 960, min(720, 40 + ph)))

    # 2. Mer de nuages (y monde 40 -> preview y = 240)
    clouds_y = 240
    canvas.alpha_composite(clouds, (0, clouds_y))
    if pw > 960:
        canvas.alpha_composite(clouds, (960, clouds_y), (0, 0, pw - 960, clouds.height))

    # 3. Pitons & monastère (centré dans 1280, y = 160)
    canvas.alpha_composite(monastery, (80, 160))

    # 4. Tours de moulins + 3 pales tournées à angles différents
    towers_ox, towers_oy = 50, 180
    canvas.alpha_composite(towers, (towers_ox, towers_oy))
    angles = [18.0, -24.0, 38.0]
    for (hx, hy, sc), ang in zip(WINDMILL_HUBS, angles):
        bw = max(16, int(round(blades.width * sc)))
        bh = max(16, int(round(blades.height * sc)))
        scaled = blades.resize((bw, bh), Image.Resampling.NEAREST)
        rotated = scaled.rotate(ang, resample=Image.Resampling.NEAREST, expand=True)
        rx = towers_ox + hx - rotated.width // 2
        ry = towers_oy + hy - rotated.height // 2
        canvas.alpha_composite(rotated, (rx, ry))

    # 5. Ponts de corde & pitons proches
    canvas.alpha_composite(bridges, (20, 180))

    # 6. Sol de combat (y_monde 260 -> preview y = 460 ; ligne de sol à y_monde = 300 -> preview y = 500)
    canvas.alpha_composite(floor, (0, 460))

    canvas.save(PREVIEW_DIR / "kaza_dake.png")


def main() -> None:
    KAZA_DIR.mkdir(parents=True, exist_ok=True)
    sky, sky_lightning = generate_sky_layers()
    clouds = generate_clouds_sea()
    monastery = generate_monastery_peaks()
    towers, blades = generate_windmills()
    bridges = generate_bridges_peaks()
    floor = generate_combat_floor()

    sky.save(KAZA_DIR / "sky_base.png")
    sky_lightning.save(KAZA_DIR / "sky_lightning.png")
    clouds.save(KAZA_DIR / "clouds_sea.png")
    monastery.save(KAZA_DIR / "monastery_peaks.png")
    towers.save(KAZA_DIR / "windmill_towers.png")
    blades.save(KAZA_DIR / "windmill_blades.png")
    bridges.save(KAZA_DIR / "bridges_peaks.png")
    floor.save(KAZA_DIR / "combat_floor.png")

    generate_preview(sky, clouds, monastery, towers, blades, bridges, floor)
    print("Generated Kaza-Dake layers (8 PNGs) and docs/preview/kaza_dake.png.")


if __name__ == "__main__":
    main()
