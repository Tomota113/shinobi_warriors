#!/usr/bin/env python3
"""Procedural pixel-art placeholder generator for Shinobi Warriors: Dual Era.

Generates:
- Fighter spritesheets (64x64 frames, anchor (32, 60)) + JSON metadata
- Combat FX spritesheets + JSON metadata
- 48x48 fighter portraits ("face set") with double outline
- Review preview sheet at docs/preview/hayato_sheets.png (3x nearest)
"""

from __future__ import annotations

import json
import math
import dataclasses
from dataclasses import dataclass, field
from pathlib import Path
from typing import Dict, List, Sequence, Tuple

from PIL import Image, ImageDraw

ROOT_DIR: Path = Path(__file__).resolve().parent.parent
FIGHTERS_DIR: Path = ROOT_DIR / "assets" / "sprites" / "fighters"
FX_DIR: Path = ROOT_DIR / "assets" / "sprites" / "fx"
PORTRAITS_DIR: Path = ROOT_DIR / "assets" / "sprites" / "portraits"
PREVIEW_DIR: Path = ROOT_DIR / "docs" / "preview"

FRAME_W: int = 64
FRAME_H: int = 64
ANCHOR_X: int = 32
ANCHOR_Y: int = 60

OUTLINE_DARK: Tuple[int, int, int, int] = (0x0D, 0x10, 0x1A, 255)
OUTLINE_LIGHT: Tuple[int, int, int, int] = (0xF8, 0xFA, 0xFC, 255)

Color = Tuple[int, int, int, int]


@dataclass(frozen=True)
class AnimSpec:
    name: str
    row: int
    frames: int
    fps: int
    loop: bool


ANIMATIONS: List[AnimSpec] = [
    AnimSpec("idle", 0, 4, 8, True),
    AnimSpec("run", 1, 6, 12, True),
    AnimSpec("jump", 2, 2, 10, False),
    AnimSpec("fall", 3, 2, 10, True),
    AnimSpec("dash", 4, 3, 14, False),
    AnimSpec("jab", 5, 3, 16, False),
    AnimSpec("jab2", 6, 3, 16, False),
    AnimSpec("kick", 7, 3, 15, False),
    AnimSpec("finisher", 8, 4, 14, False),
    AnimSpec("smash", 9, 4, 14, False),
    AnimSpec("air_attack", 10, 3, 15, False),
    AnimSpec("dash_attack", 11, 3, 15, False),
    AnimSpec("throw", 12, 3, 14, False),
    AnimSpec("sp", 13, 4, 14, False),
    AnimSpec("guard", 14, 1, 8, False),
    AnimSpec("hitstun", 15, 2, 12, False),
    AnimSpec("launched", 16, 2, 10, True),
    AnimSpec("ko", 17, 2, 6, False),
    AnimSpec("charge", 18, 4, 12, True),
    AnimSpec("transform", 19, 4, 10, False),
    AnimSpec("levitate", 20, 4, 8, True),
    AnimSpec("kawarimi", 21, 2, 14, False),
]


@dataclass(frozen=True)
class FormStyle:
    form_id: str
    skin: Color
    skin_shadow: Color
    hair: Color
    hair_shadow: Color
    hair_length: int
    tunic: Color
    tunic_shadow: Color
    pants: Color
    pants_shadow: Color
    accent: Color
    accent_shadow: Color
    scarf: Color
    scarf_shadow: Color
    has_scarf: bool
    has_tiger_stripes: bool
    has_claws: bool
    claw_color: Color
    has_sparks: bool
    spark_color: Color
    eye_color: Color


HAYATO_FORMS: List[FormStyle] = [
    FormStyle(
        form_id="hayato_s1",
        skin=(244, 206, 174, 255),
        skin_shadow=(204, 154, 120, 255),
        hair=(30, 38, 64, 255),
        hair_shadow=(16, 20, 36, 255),
        hair_length=5,
        tunic=(46, 122, 226, 255),
        tunic_shadow=(24, 72, 158, 255),
        pants=(36, 44, 68, 255),
        pants_shadow=(20, 25, 42, 255),
        accent=(240, 198, 72, 255),
        accent_shadow=(178, 134, 34, 255),
        scarf=(246, 248, 252, 255),
        scarf_shadow=(182, 196, 218, 255),
        has_scarf=True,
        has_tiger_stripes=False,
        has_claws=False,
        claw_color=(125, 211, 252, 255),
        has_sparks=False,
        spark_color=(255, 255, 255, 255),
        eye_color=(56, 189, 248, 255),
    ),
    FormStyle(
        form_id="hayato_s2",
        skin=(246, 212, 182, 255),
        skin_shadow=(202, 156, 126, 255),
        hair=(226, 236, 248, 255),
        hair_shadow=(152, 174, 204, 255),
        hair_length=7,
        tunic=(240, 244, 250, 255),
        tunic_shadow=(184, 198, 218, 255),
        pants=(32, 38, 52, 255),
        pants_shadow=(18, 22, 32, 255),
        accent=(250, 204, 54, 255),
        accent_shadow=(56, 189, 248, 255),
        scarf=(250, 204, 54, 255),
        scarf_shadow=(196, 140, 28, 255),
        has_scarf=False,
        has_tiger_stripes=True,
        has_claws=True,
        claw_color=(103, 232, 249, 255),
        has_sparks=False,
        spark_color=(103, 232, 249, 255),
        eye_color=(250, 204, 21, 255),
    ),
    FormStyle(
        form_id="hayato_s3",
        skin=(255, 244, 214, 255),
        skin_shadow=(244, 196, 118, 255),
        hair=(255, 250, 220, 255),
        hair_shadow=(250, 200, 74, 255),
        hair_length=10,
        tunic=(255, 252, 236, 255),
        tunic_shadow=(252, 192, 64, 255),
        pants=(246, 186, 60, 255),
        pants_shadow=(196, 108, 24, 255),
        accent=(255, 255, 255, 255),
        accent_shadow=(251, 146, 60, 255),
        scarf=(255, 248, 205, 255),
        scarf_shadow=(250, 180, 50, 255),
        has_scarf=True,
        has_tiger_stripes=False,
        has_claws=False,
        claw_color=(255, 255, 255, 255),
        has_sparks=True,
        spark_color=(254, 240, 138, 255),
        eye_color=(255, 255, 255, 255),
    ),
]


@dataclass
class Pose:
    """Skeletal pose relative to anchor (32, 60), facing right (+X).

    Angles in degrees: 0 = down (+Y), + = forward (+X), - = backward (-X).
    """

    hip_dx: float = 0.0
    hip_dy: float = -18.0
    torso_angle: float = 4.0
    head_tilt: float = 0.0

    front_thigh: float = 18.0
    front_shin: float = -12.0
    back_thigh: float = -20.0
    back_shin: float = -24.0

    front_upper_arm: float = 24.0
    front_forearm: float = 68.0
    back_upper_arm: float = -18.0
    back_forearm: float = 45.0

    scarf_angle: float = -88.0
    scarf_wave: float = 0.0
    ko_flat: bool = False
    punch_burst: float = 0.0
    sp_orb: float = 0.0
    speed_lines: bool = False
    vanish_fade: bool = False
    aura_sparks: int = 0
    transform_burst: float = 0.0


# Palettes alternatives (« _alt ») : utilisées par J2 dans un combat miroir.
# Seules les couleurs de tenue, de cheveux et d'accent changent ; la peau reste identique.
ALT_PALETTES: Dict[str, Dict[str, object]] = {
    "hayato_s1": dict(
        hair=(58, 24, 30, 255), hair_shadow=(30, 12, 16, 255),
        tunic=(204, 48, 60, 255), tunic_shadow=(128, 24, 36, 255),
        pants=(52, 30, 36, 255), pants_shadow=(30, 16, 20, 255),
        accent=(222, 228, 238, 255), accent_shadow=(150, 160, 178, 255),
        scarf=(44, 44, 54, 255), scarf_shadow=(22, 22, 28, 255),
        eye_color=(248, 113, 113, 255),
    ),
    "hayato_s2": dict(
        hair=(244, 200, 200, 255), hair_shadow=(180, 118, 118, 255),
        tunic=(70, 74, 88, 255), tunic_shadow=(40, 42, 52, 255),
        pants=(120, 24, 36, 255), pants_shadow=(70, 12, 20, 255),
        accent=(239, 68, 68, 255), accent_shadow=(153, 27, 27, 255),
        scarf=(239, 68, 68, 255), scarf_shadow=(153, 27, 27, 255),
        claw_color=(252, 165, 165, 255), spark_color=(252, 165, 165, 255),
        eye_color=(239, 68, 68, 255),
    ),
    "hayato_s3": dict(
        hair=(255, 222, 236, 255), hair_shadow=(236, 72, 153, 255),
        tunic=(255, 236, 244, 255), tunic_shadow=(219, 39, 119, 255),
        pants=(190, 24, 93, 255), pants_shadow=(131, 24, 67, 255),
        accent=(255, 255, 255, 255), accent_shadow=(244, 63, 94, 255),
        scarf=(255, 228, 240, 255), scarf_shadow=(225, 29, 72, 255),
        spark_color=(251, 113, 133, 255), eye_color=(255, 255, 255, 255),
    ),
}


def all_styles() -> List[FormStyle]:
    """Formes de base suivies de leurs variantes « _alt »."""
    styles: List[FormStyle] = list(HAYATO_FORMS)
    for style in HAYATO_FORMS:
        overrides = ALT_PALETTES.get(style.form_id)
        if overrides:
            styles.append(dataclasses.replace(style, form_id=f"{style.form_id}_alt", **overrides))
    return styles


def _deg_vec(deg: float, length: float) -> Tuple[float, float]:
    """Angle 0 = straight down (0, +1); +90 = right (+1, 0)."""
    rad: float = math.radians(deg)
    return math.sin(rad) * length, math.cos(rad) * length


class PixelCanvas:
    """Crisp pixel buffer with 2-tone shaded capsule/limb primitives."""

    def __init__(self, width: int, height: int) -> None:
        self.width: int = width
        self.height: int = height
        self.pixels: List[List[Color]] = [
            [(0, 0, 0, 0) for _ in range(width)] for _ in range(height)
        ]

    def set_px(self, x: int, y: int, color: Color) -> None:
        if 2 <= x < self.width - 2 and 2 <= y < self.height - 2 and color[3] > 0:
            self.pixels[y][x] = color

    def set_px_raw(self, x: int, y: int, color: Color) -> None:
        if 0 <= x < self.width and 0 <= y < self.height and color[3] > 0:
            self.pixels[y][x] = color

    def draw_disc(self, cx: float, cy: float, r: float, main: Color, shadow: Color) -> None:
        ri: int = int(math.ceil(r))
        r2: float = r * r
        icx: int = int(round(cx))
        icy: int = int(round(cy))
        for dy in range(-ri, ri + 1):
            for dx in range(-ri, ri + 1):
                if dx * dx + dy * dy <= r2 + 0.15:
                    col: Color = shadow if (dx < 0 or dy > 0 and dx + dy > 0) and (dx - dy < -0.5) else main
                    if dx <= -1 and dy >= 0:
                        col = shadow
                    self.set_px(icx + dx, icy + dy, col)

    def draw_limb(
        self,
        x0: float,
        y0: float,
        x1: float,
        y1: float,
        radius: float,
        main: Color,
        shadow: Color,
    ) -> None:
        dist: float = math.hypot(x1 - x0, y1 - y0)
        steps: int = max(2, int(math.ceil(dist * 2.0)))
        for s in range(steps + 1):
            t: float = float(s) / float(steps)
            px: float = x0 + (x1 - x0) * t
            py: float = y0 + (y1 - y0) * t
            ri: int = int(math.ceil(radius))
            for dy in range(-ri, ri + 1):
                for dx in range(-ri, ri + 1):
                    if dx * dx + dy * dy <= radius * radius + 0.2:
                        col: Color = shadow if (dy > 0 or dx < 0) and (dx - dy < 0) else main
                        self.set_px(int(round(px)) + dx, int(round(py)) + dy, col)

    def draw_triangle(
        self,
        p0: Tuple[float, float],
        p1: Tuple[float, float],
        p2: Tuple[float, float],
        color: Color,
    ) -> None:
        min_x: int = max(2, int(math.floor(min(p0[0], p1[0], p2[0]))))
        max_x: int = min(self.width - 3, int(math.ceil(max(p0[0], p1[0], p2[0]))))
        min_y: int = max(2, int(math.floor(min(p0[1], p1[1], p2[1]))))
        max_y: int = min(self.height - 3, int(math.ceil(max(p0[1], p1[1], p2[1]))))

        def edge(a: Tuple[float, float], b: Tuple[float, float], c: Tuple[float, float]) -> float:
            return (c[0] - a[0]) * (b[1] - a[1]) - (c[1] - a[1]) * (b[0] - a[0])

        area: float = edge(p0, p1, p2)
        if abs(area) < 0.01:
            return
        for y in range(min_y, max_y + 1):
            for x in range(min_x, max_x + 1):
                pt: Tuple[float, float] = (x + 0.2, y + 0.2)
                w0: float = edge(p1, p2, pt)
                w1: float = edge(p2, p0, pt)
                w2: float = edge(p0, p1, pt)
                if area > 0:
                    inside: bool = w0 >= -0.2 and w1 >= -0.2 and w2 >= -0.2
                else:
                    inside = w0 <= 0.2 and w1 <= 0.2 and w2 <= 0.2
                if inside:
                    self.set_px(x, y, color)

    def apply_double_outline(self) -> None:
        """Apply 1px dark outline (#0d101a) then 1px light outline (#f8fafc)."""
        h: int = self.height
        w: int = self.width
        dirs: Tuple[Tuple[int, int], ...] = ((1, 0), (-1, 0), (0, 1), (0, -1))

        dark_pts: List[Tuple[int, int]] = []
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                if self.pixels[y][x][3] == 0:
                    for dx, dy in dirs:
                        if self.pixels[y + dy][x + dx][3] > 0:
                            dark_pts.append((x, y))
                            break
        for x, y in dark_pts:
            self.pixels[y][x] = OUTLINE_DARK

        light_pts: List[Tuple[int, int]] = []
        for y in range(h):
            for x in range(w):
                if self.pixels[y][x][3] == 0:
                    for dx, dy in dirs:
                        nx, ny = x + dx, y + dy
                        if 0 <= nx < w and 0 <= ny < h and self.pixels[ny][nx][3] > 0:
                            light_pts.append((x, y))
                            break
        for x, y in light_pts:
            self.pixels[y][x] = OUTLINE_LIGHT

    def to_image(self) -> Image.Image:
        img: Image.Image = Image.new("RGBA", (self.width, self.height), (0, 0, 0, 0))
        flat: List[Color] = [px for row in self.pixels for px in row]
        img.putdata(flat)
        return img


def _pose_for(anim: str, frame_idx: int, total_frames: int) -> Pose:
    t: float = float(frame_idx) / float(max(1, total_frames - 1)) if total_frames > 1 else 0.0

    if anim == "idle":
        bob: float = [0.0, 1.0, 1.5, 0.5][frame_idx % 4]
        return Pose(
            hip_dy=-18.0 + bob,
            torso_angle=5.0,
            front_thigh=20.0,
            front_shin=-14.0,
            back_thigh=-22.0,
            back_shin=-24.0,
            front_upper_arm=26.0 + bob * 2.0,
            front_forearm=78.0,
            back_upper_arm=-16.0,
            back_forearm=55.0,
            scarf_angle=-82.0 + bob * 3.0,
            scarf_wave=float(frame_idx),
        )

    if anim == "run":
        phase: float = (float(frame_idx) / 6.0) * math.tau
        swing: float = math.sin(phase)
        lift: float = abs(math.cos(phase))
        return Pose(
            hip_dx=1.0,
            hip_dy=-17.5 - lift * 2.0,
            torso_angle=26.0,
            head_tilt=-8.0,
            front_thigh=38.0 * swing + 6.0,
            front_shin=-35.0 if swing < 0 else -12.0,
            back_thigh=-38.0 * swing + 4.0,
            back_shin=-35.0 if swing > 0 else -14.0,
            front_upper_arm=-42.0 * swing,
            front_forearm=45.0,
            back_upper_arm=42.0 * swing,
            back_forearm=40.0,
            scarf_angle=-96.0 + swing * 10.0,
            scarf_wave=float(frame_idx) * 1.4,
        )

    if anim == "jump":
        return Pose(
            hip_dy=-23.0 - frame_idx * 2.0,
            torso_angle=10.0,
            front_thigh=58.0,
            front_shin=-55.0,
            back_thigh=-20.0,
            back_shin=-45.0,
            front_upper_arm=115.0 + frame_idx * 15.0,
            front_forearm=135.0,
            back_upper_arm=-45.0,
            back_forearm=-10.0,
            scarf_angle=-78.0,
            scarf_wave=float(frame_idx),
        )

    if anim == "fall":
        return Pose(
            hip_dy=-21.0 + frame_idx * 1.5,
            torso_angle=-6.0,
            front_thigh=24.0,
            front_shin=-18.0,
            back_thigh=-26.0,
            back_shin=-30.0,
            front_upper_arm=128.0,
            front_forearm=145.0,
            back_upper_arm=-115.0,
            back_forearm=-135.0,
            scarf_angle=-135.0,
            scarf_wave=float(frame_idx) * 1.6,
        )

    if anim == "dash":
        return Pose(
            hip_dx=2.0,
            hip_dy=-21.0,
            torso_angle=74.0,
            head_tilt=-38.0,
            front_thigh=-52.0,
            front_shin=-72.0,
            back_thigh=-68.0,
            back_shin=-82.0,
            front_upper_arm=-75.0,
            front_forearm=-85.0,
            back_upper_arm=-62.0,
            back_forearm=-72.0,
            scarf_angle=-98.0,
            scarf_wave=float(frame_idx) * 2.0,
            speed_lines=True,
        )

    if anim == "jab":
        if frame_idx == 0:
            return Pose(
                hip_dy=-17.5,
                torso_angle=-4.0,
                front_thigh=22.0,
                front_shin=-14.0,
                back_thigh=-24.0,
                back_shin=-24.0,
                front_upper_arm=-22.0,
                front_forearm=35.0,
                back_upper_arm=25.0,
                back_forearm=85.0,
                scarf_angle=-84.0,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=3.0,
                hip_dy=-17.0,
                torso_angle=18.0,
                front_thigh=30.0,
                front_shin=-10.0,
                back_thigh=-32.0,
                back_shin=-28.0,
                front_upper_arm=88.0,
                front_forearm=90.0,
                back_upper_arm=-25.0,
                back_forearm=45.0,
                scarf_angle=-95.0,
                punch_burst=1.0,
            )
        return Pose(
            hip_dx=1.5,
            hip_dy=-17.5,
            torso_angle=10.0,
            front_thigh=24.0,
            front_shin=-12.0,
            back_thigh=-26.0,
            back_shin=-24.0,
            front_upper_arm=62.0,
            front_forearm=82.0,
            back_upper_arm=-18.0,
            back_forearm=55.0,
            scarf_angle=-88.0,
        )

    if anim == "jab2":
        if frame_idx == 0:
            return Pose(
                hip_dy=-17.0,
                torso_angle=4.0,
                front_thigh=28.0,
                front_shin=-14.0,
                back_thigh=-28.0,
                back_shin=-26.0,
                front_upper_arm=18.0,
                front_forearm=75.0,
                back_upper_arm=-42.0,
                back_forearm=10.0,
                scarf_angle=-86.0,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=4.0,
                hip_dy=-16.5,
                torso_angle=22.0,
                front_thigh=34.0,
                front_shin=-8.0,
                back_thigh=-36.0,
                back_shin=-32.0,
                front_upper_arm=-18.0,
                front_forearm=50.0,
                back_upper_arm=94.0,
                back_forearm=96.0,
                scarf_angle=-98.0,
                punch_burst=1.1,
            )
        return Pose(
            hip_dx=2.0,
            hip_dy=-17.5,
            torso_angle=12.0,
            front_thigh=24.0,
            front_shin=-12.0,
            back_thigh=-26.0,
            back_shin=-24.0,
            front_upper_arm=25.0,
            front_forearm=75.0,
            back_upper_arm=55.0,
            back_forearm=85.0,
            scarf_angle=-88.0,
        )

    if anim == "kick":
        if frame_idx == 0:
            return Pose(
                hip_dy=-18.0,
                torso_angle=-10.0,
                front_thigh=48.0,
                front_shin=-55.0,
                back_thigh=-10.0,
                back_shin=-12.0,
                front_upper_arm=-15.0,
                front_forearm=55.0,
                back_upper_arm=-30.0,
                back_forearm=30.0,
                scarf_angle=-85.0,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=2.0,
                hip_dy=-19.0,
                torso_angle=-24.0,
                head_tilt=8.0,
                front_thigh=102.0,
                front_shin=102.0,
                back_thigh=-8.0,
                back_shin=-8.0,
                front_upper_arm=-35.0,
                front_forearm=25.0,
                back_upper_arm=35.0,
                back_forearm=75.0,
                scarf_angle=-92.0,
                punch_burst=1.0,
            )
        return Pose(
            hip_dy=-18.0,
            torso_angle=-6.0,
            front_thigh=42.0,
            front_shin=-20.0,
            back_thigh=-16.0,
            back_shin=-16.0,
            front_upper_arm=15.0,
            front_forearm=68.0,
            back_upper_arm=-22.0,
            back_forearm=48.0,
            scarf_angle=-86.0,
        )

    if anim == "finisher":
        if frame_idx == 0:
            return Pose(
                hip_dx=-2.0,
                hip_dy=-16.0,
                torso_angle=-18.0,
                front_thigh=22.0,
                front_shin=-14.0,
                back_thigh=-28.0,
                back_shin=-34.0,
                front_upper_arm=-55.0,
                front_forearm=-15.0,
                back_upper_arm=-75.0,
                back_forearm=-30.0,
                scarf_angle=-82.0,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=4.0,
                hip_dy=-17.5,
                torso_angle=34.0,
                front_thigh=44.0,
                front_shin=12.0,
                back_thigh=-42.0,
                back_shin=-45.0,
                front_upper_arm=112.0,
                front_forearm=116.0,
                back_upper_arm=72.0,
                back_forearm=96.0,
                scarf_angle=-102.0,
                punch_burst=1.4,
            )
        if frame_idx == 2:
            return Pose(
                hip_dx=5.0,
                hip_dy=-18.5,
                torso_angle=38.0,
                front_thigh=46.0,
                front_shin=16.0,
                back_thigh=-46.0,
                back_shin=-48.0,
                front_upper_arm=96.0,
                front_forearm=98.0,
                back_upper_arm=102.0,
                back_forearm=105.0,
                scarf_angle=-104.0,
                punch_burst=1.5,
            )
        return Pose(
            hip_dx=2.0,
            hip_dy=-17.5,
            torso_angle=12.0,
            front_thigh=24.0,
            front_shin=-14.0,
            back_thigh=-26.0,
            back_shin=-24.0,
            front_upper_arm=40.0,
            front_forearm=75.0,
            back_upper_arm=-20.0,
            back_forearm=55.0,
            scarf_angle=-88.0,
        )

    if anim == "smash":
        if frame_idx == 0:
            return Pose(
                hip_dx=-3.0,
                hip_dy=-16.5,
                torso_angle=-22.0,
                front_thigh=20.0,
                front_shin=-16.0,
                back_thigh=-30.0,
                back_shin=-36.0,
                front_upper_arm=-85.0,
                front_forearm=-55.0,
                back_upper_arm=-105.0,
                back_forearm=-70.0,
                scarf_angle=-80.0,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=-4.0,
                hip_dy=-16.0,
                torso_angle=-26.0,
                front_thigh=24.0,
                front_shin=-16.0,
                back_thigh=-34.0,
                back_shin=-38.0,
                front_upper_arm=-105.0,
                front_forearm=-75.0,
                back_upper_arm=-120.0,
                back_forearm=-90.0,
                scarf_angle=-78.0,
            )
        if frame_idx == 2:
            return Pose(
                hip_dx=5.0,
                hip_dy=-17.5,
                torso_angle=32.0,
                front_thigh=42.0,
                front_shin=8.0,
                back_thigh=-40.0,
                back_shin=-42.0,
                front_upper_arm=95.0,
                front_forearm=95.0,
                back_upper_arm=88.0,
                back_forearm=92.0,
                scarf_angle=-105.0,
                punch_burst=1.6,
            )
        return Pose(
            hip_dx=3.0,
            hip_dy=-17.5,
            torso_angle=16.0,
            front_thigh=30.0,
            front_shin=-8.0,
            back_thigh=-30.0,
            back_shin=-26.0,
            front_upper_arm=68.0,
            front_forearm=82.0,
            back_upper_arm=40.0,
            back_forearm=72.0,
            scarf_angle=-92.0,
        )

    if anim == "air_attack":
        if frame_idx == 0:
            return Pose(
                hip_dy=-22.0,
                torso_angle=16.0,
                front_thigh=55.0,
                front_shin=-45.0,
                back_thigh=-35.0,
                back_shin=-55.0,
                front_upper_arm=-45.0,
                front_forearm=10.0,
                back_upper_arm=-65.0,
                back_forearm=-20.0,
                scarf_angle=-100.0,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=3.0,
                hip_dy=-22.0,
                torso_angle=35.0,
                front_thigh=88.0,
                front_shin=76.0,
                back_thigh=-42.0,
                back_shin=-68.0,
                front_upper_arm=105.0,
                front_forearm=112.0,
                back_upper_arm=-50.0,
                back_forearm=-60.0,
                scarf_angle=-108.0,
                punch_burst=1.2,
            )
        return Pose(
            hip_dy=-22.0,
            torso_angle=12.0,
            front_thigh=42.0,
            front_shin=-24.0,
            back_thigh=-28.0,
            back_shin=-40.0,
            front_upper_arm=55.0,
            front_forearm=78.0,
            back_upper_arm=-30.0,
            back_forearm=20.0,
            scarf_angle=-95.0,
        )

    if anim == "dash_attack":
        return Pose(
            hip_dx=3.0 + frame_idx,
            hip_dy=-20.0,
            torso_angle=62.0,
            head_tilt=-28.0,
            front_thigh=72.0 if frame_idx == 1 else 45.0,
            front_shin=-10.0 if frame_idx == 1 else -35.0,
            back_thigh=-58.0,
            back_shin=-75.0,
            front_upper_arm=92.0,
            front_forearm=96.0,
            back_upper_arm=-65.0,
            back_forearm=-78.0,
            scarf_angle=-100.0,
            speed_lines=True,
            punch_burst=1.2 if frame_idx == 1 else 0.0,
        )

    if anim == "throw":
        if frame_idx == 0:
            return Pose(
                hip_dy=-17.5,
                torso_angle=-10.0,
                front_thigh=20.0,
                front_shin=-14.0,
                back_thigh=-24.0,
                back_shin=-24.0,
                front_upper_arm=-58.0,
                front_forearm=-25.0,
                back_upper_arm=32.0,
                back_forearm=75.0,
                scarf_angle=-85.0,
                sp_orb=0.5,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=3.0,
                hip_dy=-17.5,
                torso_angle=22.0,
                front_thigh=34.0,
                front_shin=-10.0,
                back_thigh=-34.0,
                back_shin=-28.0,
                front_upper_arm=88.0,
                front_forearm=94.0,
                back_upper_arm=-35.0,
                back_forearm=15.0,
                scarf_angle=-98.0,
                sp_orb=0.9,
            )
        return Pose(
            hip_dx=2.0,
            hip_dy=-17.5,
            torso_angle=12.0,
            front_thigh=26.0,
            front_shin=-12.0,
            back_thigh=-26.0,
            back_shin=-24.0,
            front_upper_arm=60.0,
            front_forearm=82.0,
            back_upper_arm=-22.0,
            back_forearm=45.0,
            scarf_angle=-90.0,
        )

    if anim == "sp":
        if frame_idx == 0:
            return Pose(
                hip_dy=-16.0,
                torso_angle=-8.0,
                front_thigh=24.0,
                front_shin=-18.0,
                back_thigh=-26.0,
                back_shin=-28.0,
                front_upper_arm=18.0,
                front_forearm=105.0,
                back_upper_arm=-15.0,
                back_forearm=95.0,
                scarf_angle=-86.0,
                sp_orb=0.8,
            )
        if frame_idx == 1:
            return Pose(
                hip_dx=-1.0,
                hip_dy=-15.5,
                torso_angle=-12.0,
                front_thigh=26.0,
                front_shin=-20.0,
                back_thigh=-28.0,
                back_shin=-30.0,
                front_upper_arm=-32.0,
                front_forearm=55.0,
                back_upper_arm=-42.0,
                back_forearm=45.0,
                scarf_angle=-84.0,
                sp_orb=1.1,
            )
        if frame_idx == 2:
            return Pose(
                hip_dx=4.0,
                hip_dy=-17.0,
                torso_angle=24.0,
                front_thigh=38.0,
                front_shin=-6.0,
                back_thigh=-38.0,
                back_shin=-34.0,
                front_upper_arm=90.0,
                front_forearm=92.0,
                back_upper_arm=84.0,
                back_forearm=88.0,
                scarf_angle=-102.0,
                sp_orb=1.5,
            )
        return Pose(
            hip_dx=3.0,
            hip_dy=-17.5,
            torso_angle=16.0,
            front_thigh=30.0,
            front_shin=-10.0,
            back_thigh=-30.0,
            back_shin=-26.0,
            front_upper_arm=80.0,
            front_forearm=88.0,
            back_upper_arm=68.0,
            back_forearm=78.0,
            scarf_angle=-94.0,
            sp_orb=0.7,
        )

    if anim == "guard":
        return Pose(
            hip_dy=-16.0,
            torso_angle=-2.0,
            front_thigh=24.0,
            front_shin=-20.0,
            back_thigh=-24.0,
            back_shin=-26.0,
            front_upper_arm=52.0,
            front_forearm=152.0,
            back_upper_arm=36.0,
            back_forearm=132.0,
            scarf_angle=-82.0,
        )

    if anim == "hitstun":
        recoil: float = 1.0 if frame_idx == 0 else 0.5
        return Pose(
            hip_dx=-3.0 * recoil,
            hip_dy=-16.5,
            torso_angle=-30.0 - recoil * 8.0,
            head_tilt=-18.0,
            front_thigh=26.0,
            front_shin=-30.0,
            back_thigh=-18.0,
            back_shin=-34.0,
            front_upper_arm=42.0,
            front_forearm=15.0,
            back_upper_arm=-55.0,
            back_forearm=-85.0,
            scarf_angle=-95.0,
        )

    if anim == "launched":
        wobble: float = -6.0 if frame_idx == 0 else 6.0
        return Pose(
            hip_dy=-26.0,
            torso_angle=-68.0 + wobble,
            head_tilt=-15.0,
            front_thigh=12.0,
            front_shin=-30.0,
            back_thigh=-28.0,
            back_shin=-62.0,
            front_upper_arm=-125.0,
            front_forearm=-150.0,
            back_upper_arm=-145.0,
            back_forearm=-165.0,
            scarf_angle=-115.0,
        )

    if anim == "ko":
        if frame_idx == 0:
            return Pose(
                hip_dx=-4.0,
                hip_dy=-12.0,
                torso_angle=-58.0,
                head_tilt=-10.0,
                front_thigh=-20.0,
                front_shin=-50.0,
                back_thigh=-42.0,
                back_shin=-68.0,
                front_upper_arm=-95.0,
                front_forearm=-120.0,
                back_upper_arm=-120.0,
                back_forearm=-135.0,
                scarf_angle=-115.0,
            )
        return Pose(ko_flat=True)

    if anim == "charge":
        pulse: float = math.sin((float(frame_idx) / 4.0) * math.tau)
        return Pose(
            hip_dy=-15.5 + pulse * 0.8,
            torso_angle=-4.0,
            front_thigh=34.0,
            front_shin=-16.0,
            back_thigh=-36.0,
            back_shin=-24.0,
            front_upper_arm=112.0 + pulse * 10.0,
            front_forearm=142.0 + pulse * 8.0,
            back_upper_arm=-112.0 - pulse * 10.0,
            back_forearm=-142.0 - pulse * 8.0,
            scarf_angle=-105.0 + pulse * 6.0,
            scarf_wave=float(frame_idx) * 1.8,
            aura_sparks=4,
        )

    if anim == "transform":
        if frame_idx == 0:
            return Pose(
                hip_dy=-14.0,
                torso_angle=16.0,
                front_thigh=38.0,
                front_shin=-28.0,
                back_thigh=-38.0,
                back_shin=-38.0,
                front_upper_arm=25.0,
                front_forearm=130.0,
                back_upper_arm=-25.0,
                back_forearm=-130.0,
                scarf_angle=-92.0,
                aura_sparks=3,
            )
        if frame_idx == 1:
            return Pose(
                hip_dy=-13.5,
                torso_angle=22.0,
                front_thigh=42.0,
                front_shin=-34.0,
                back_thigh=-42.0,
                back_shin=-42.0,
                front_upper_arm=18.0,
                front_forearm=140.0,
                back_upper_arm=-18.0,
                back_forearm=-140.0,
                scarf_angle=-96.0,
                aura_sparks=5,
            )
        if frame_idx == 2:
            return Pose(
                hip_dy=-18.5,
                torso_angle=-8.0,
                front_thigh=34.0,
                front_shin=-14.0,
                back_thigh=-34.0,
                back_shin=-20.0,
                front_upper_arm=126.0,
                front_forearm=146.0,
                back_upper_arm=-126.0,
                back_forearm=-146.0,
                scarf_angle=-108.0,
                aura_sparks=6,
                transform_burst=1.0,
            )
        return Pose(
            hip_dy=-18.0,
            torso_angle=4.0,
            front_thigh=24.0,
            front_shin=-14.0,
            back_thigh=-24.0,
            back_shin=-24.0,
            front_upper_arm=84.0,
            front_forearm=115.0,
            back_upper_arm=-84.0,
            back_forearm=-115.0,
            scarf_angle=-92.0,
            aura_sparks=4,
            transform_burst=0.5,
        )

    if anim == "levitate":
        hover: float = math.sin((float(frame_idx) / 4.0) * math.tau) * 1.8
        # Feet lifted ~8 px off the ground (y=60) so levitation is unmistakable
        return Pose(
            hip_dy=-26.5 + hover,
            torso_angle=5.0,
            front_thigh=16.0,
            front_shin=-22.0,
            back_thigh=-12.0,
            back_shin=-28.0,
            front_upper_arm=40.0 + hover * 2.0,
            front_forearm=96.0,
            back_upper_arm=-38.0,
            back_forearm=-86.0,
            scarf_angle=-86.0 + hover * 3.0,
            scarf_wave=float(frame_idx) * 1.2,
            aura_sparks=2,
        )

    if anim == "kawarimi":
        return Pose(
            hip_dx=-frame_idx * 2.0,
            hip_dy=-17.0,
            torso_angle=12.0,
            front_thigh=24.0,
            front_shin=-16.0,
            back_thigh=-24.0,
            back_shin=-24.0,
            front_upper_arm=46.0,
            front_forearm=148.0,
            back_upper_arm=18.0,
            back_forearm=120.0,
            scarf_angle=-88.0,
            vanish_fade=(frame_idx == 1),
        )

    return Pose()


def _draw_claws(canvas: PixelCanvas, hand_x: float, hand_y: float, angle: float, color: Color) -> None:
    fx, fy = _deg_vec(angle, 1.0)
    px, py = -fy, fx
    for offset in (-2.0, 0.0, 2.0):
        base: Tuple[float, float] = (hand_x + px * offset, hand_y + py * offset)
        tip: Tuple[float, float] = (base[0] + fx * 6.5, base[1] + fy * 6.5)
        side_a: Tuple[float, float] = (base[0] + px * 1.1, base[1] + py * 1.1)
        side_b: Tuple[float, float] = (base[0] - px * 1.1, base[1] - py * 1.1)
        canvas.draw_triangle(tip, side_a, side_b, color)


def _draw_hair(
    canvas: PixelCanvas,
    head_x: float,
    head_y: float,
    head_angle: float,
    style: FormStyle,
) -> None:
    up_x, up_y = _deg_vec(180.0 - head_angle, 1.0)
    fwd_x, fwd_y = _deg_vec(90.0 - head_angle, 1.0)

    # Hair crown base
    canvas.draw_disc(head_x - fwd_x * 1.0, head_y + up_y * 3.0, 4.5, style.hair, style.hair_shadow)

    # Spiky silhouette tufts
    spikes: List[Tuple[float, float, float]] = [
        (-1.0, 0.4, float(style.hair_length + 1)),
        (-0.5, 0.9, float(style.hair_length + 2)),
        (0.2, 1.0, float(style.hair_length)),
        (0.75, 0.6, float(style.hair_length - 1)),
    ]
    for f_mul, u_mul, slen in spikes:
        base_x: float = head_x + fwd_x * f_mul * 4.0 + up_x * u_mul * 3.5
        base_y: float = head_y + fwd_y * f_mul * 4.0 + up_y * u_mul * 3.5
        tip_x: float = base_x + (fwd_x * f_mul * 0.65 + up_x * u_mul) * slen
        tip_y: float = base_y + (fwd_y * f_mul * 0.65 + up_y * u_mul) * slen
        p1: Tuple[float, float] = (base_x - fwd_x * 2.2, base_y - fwd_y * 2.2)
        p2: Tuple[float, float] = (base_x + fwd_x * 2.2, base_y + fwd_y * 2.2)
        canvas.draw_triangle((tip_x, tip_y), p1, p2, style.hair)

    # Longer trailing locks for S3
    if style.hair_length >= 9:
        tail_x: float = head_x - fwd_x * 5.0 + up_x * 1.0
        tail_y: float = head_y - fwd_y * 5.0 + up_y * 1.0
        canvas.draw_limb(
            tail_x,
            tail_y,
            tail_x - fwd_x * 5.5 - up_x * 4.0,
            tail_y - fwd_y * 5.5 - up_y * 4.0,
            2.0,
            style.hair,
            style.hair_shadow,
        )


def _draw_ko_flat(canvas: PixelCanvas, style: FormStyle) -> None:
    cy: float = 55.0
    # Legs extended left
    canvas.draw_limb(14.0, cy + 1.0, 29.0, cy, 2.5, style.pants_shadow, style.pants_shadow)
    canvas.draw_limb(15.0, cy - 1.5, 30.0, cy - 1.0, 2.5, style.pants, style.pants_shadow)
    # Torso lying horizontally
    canvas.draw_limb(29.0, cy - 1.0, 44.0, cy - 1.5, 4.2, style.tunic, style.tunic_shadow)
    if style.has_tiger_stripes:
        for sx in (32, 37, 41):
            canvas.set_px(sx, int(cy - 3), OUTLINE_DARK)
            canvas.set_px(sx, int(cy - 2), OUTLINE_DARK)
    # Head on right
    canvas.draw_disc(50.0, cy - 2.0, 4.8, style.skin, style.skin_shadow)
    _draw_hair(canvas, 50.0, cy - 2.0, 90.0, style)
    # Arm sprawled
    canvas.draw_limb(41.0, cy, 35.0, cy + 3.0, 1.8, style.skin, style.skin_shadow)


def render_fighter_frame(style: FormStyle, anim: str, frame_idx: int, total_frames: int) -> Image.Image:
    canvas: PixelCanvas = PixelCanvas(FRAME_W, FRAME_H)
    pose: Pose = _pose_for(anim, frame_idx, total_frames)

    if pose.ko_flat:
        _draw_ko_flat(canvas, style)
        canvas.apply_double_outline()
        return canvas.to_image()

    hip_x: float = ANCHOR_X + pose.hip_dx
    hip_y: float = ANCHOR_Y + pose.hip_dy

    sh_dx, sh_dy = _deg_vec(180.0 - pose.torso_angle, 13.0)
    sh_x: float = hip_x + sh_dx
    sh_y: float = hip_y + sh_dy

    hd_dx, hd_dy = _deg_vec(180.0 - (pose.torso_angle + pose.head_tilt), 6.5)
    head_x: float = sh_x + hd_dx
    head_y: float = sh_y + hd_dy

    # Compute limb endpoints
    bk_knee_dx, bk_knee_dy = _deg_vec(pose.back_thigh, 9.5)
    bk_knee_x: float = hip_x + bk_knee_dx
    bk_knee_y: float = hip_y + bk_knee_dy
    bk_foot_dx, bk_foot_dy = _deg_vec(pose.back_shin, 9.5)
    bk_foot_x: float = bk_knee_x + bk_foot_dx
    bk_foot_y: float = bk_knee_y + bk_foot_dy

    fr_knee_dx, fr_knee_dy = _deg_vec(pose.front_thigh, 9.5)
    fr_knee_x: float = hip_x + fr_knee_dx
    fr_knee_y: float = hip_y + fr_knee_dy
    fr_foot_dx, fr_foot_dy = _deg_vec(pose.front_shin, 9.5)
    fr_foot_x: float = fr_knee_x + fr_foot_dx
    fr_foot_y: float = fr_knee_y + fr_foot_dy

    bk_elb_dx, bk_elb_dy = _deg_vec(pose.back_upper_arm, 7.5)
    bk_elb_x: float = sh_x + bk_elb_dx
    bk_elb_y: float = sh_y + bk_elb_dy
    bk_hand_dx, bk_hand_dy = _deg_vec(pose.back_forearm, 7.5)
    bk_hand_x: float = bk_elb_x + bk_hand_dx
    bk_hand_y: float = bk_elb_y + bk_hand_dy

    fr_elb_dx, fr_elb_dy = _deg_vec(pose.front_upper_arm, 7.5)
    fr_elb_x: float = sh_x + fr_elb_dx
    fr_elb_y: float = sh_y + fr_elb_dy
    fr_hand_dx, fr_hand_dy = _deg_vec(pose.front_forearm, 7.5)
    fr_hand_x: float = fr_elb_x + fr_hand_dx
    fr_hand_y: float = fr_elb_y + fr_hand_dy

    # 0. Speed streaks for dash
    if pose.speed_lines:
        for sy_off in (-16, -8, 0):
            sx0: int = int(max(3, hip_x - 24))
            sx1: int = int(max(5, hip_x - 10))
            sy: int = int(min(58, max(5, sh_y + sy_off)))
            for sx in range(sx0, sx1):
                if (sx + frame_idx) % 2 == 0:
                    canvas.set_px(sx, sy, style.accent)

    # 1. Flowing scarf behind torso (S1 & S3)
    if style.has_scarf:
        sc1_dx, sc1_dy = _deg_vec(pose.scarf_angle, 8.0)
        sc1_x: float = sh_x + sc1_dx
        sc1_y: float = sh_y + sc1_dy + math.sin(pose.scarf_wave) * 1.5
        sc2_dx, sc2_dy = _deg_vec(pose.scarf_angle - 12.0, 8.5)
        sc2_x: float = sc1_x + sc2_dx
        sc2_y: float = sc1_y + sc2_dy - math.cos(pose.scarf_wave) * 1.8
        canvas.draw_limb(sh_x, sh_y + 1.0, sc1_x, sc1_y, 2.2, style.scarf, style.scarf_shadow)
        canvas.draw_limb(sc1_x, sc1_y, sc2_x, sc2_y, 1.6, style.scarf, style.scarf_shadow)

    # 2. Back arm
    canvas.draw_limb(sh_x, sh_y + 1.0, bk_elb_x, bk_elb_y, 1.8, style.tunic_shadow, style.tunic_shadow)
    canvas.draw_limb(bk_elb_x, bk_elb_y, bk_hand_x, bk_hand_y, 1.7, style.skin_shadow, style.skin_shadow)
    if style.has_claws:
        _draw_claws(canvas, bk_hand_x, bk_hand_y, pose.back_forearm, style.claw_color)

    # 3. Back leg
    canvas.draw_limb(hip_x, hip_y, bk_knee_x, bk_knee_y, 2.4, style.pants_shadow, style.pants_shadow)
    canvas.draw_limb(bk_knee_x, bk_knee_y, bk_foot_x, bk_foot_y, 2.1, style.pants_shadow, style.pants_shadow)
    canvas.draw_disc(bk_foot_x + 1.0, bk_foot_y, 1.8, style.accent_shadow, style.pants_shadow)

    # 4. Torso (2-tone tunic + sash)
    canvas.draw_limb(hip_x, hip_y, sh_x, sh_y, 4.3, style.tunic, style.tunic_shadow)
    # Belt / waist accent
    canvas.draw_limb(hip_x - 3.0, hip_y - 1.5, hip_x + 3.0, hip_y - 1.5, 1.6, style.accent, style.accent_shadow)

    # Tiger stripes on white coat (S2)
    if style.has_tiger_stripes:
        mid_x: int = int(round((hip_x + sh_x) * 0.5))
        mid_y: int = int(round((hip_y + sh_y) * 0.5))
        for sy_off in (-4, -1, 2):
            for sx_off in (-2, -1, 0):
                canvas.set_px(mid_x + sx_off, mid_y + sy_off, OUTLINE_DARK)
            canvas.set_px(mid_x + 2, mid_y + sy_off - 1, OUTLINE_DARK)

    # Scarf collar wrap
    if style.has_scarf:
        canvas.draw_limb(sh_x - 2.5, sh_y, sh_x + 2.5, sh_y, 2.1, style.scarf, style.scarf_shadow)

    # 5. Front leg
    canvas.draw_limb(hip_x, hip_y, fr_knee_x, fr_knee_y, 2.6, style.pants, style.pants_shadow)
    canvas.draw_limb(fr_knee_x, fr_knee_y, fr_foot_x, fr_foot_y, 2.2, style.pants, style.pants_shadow)
    canvas.draw_disc(fr_foot_x + 1.5, fr_foot_y, 2.0, style.accent, style.accent_shadow)

    # 6. Head + spiky hair + eye glint
    canvas.draw_disc(head_x, head_y, 5.2, style.skin, style.skin_shadow)
    _draw_hair(canvas, head_x, head_y, pose.torso_angle + pose.head_tilt, style)
    # Headband / brow
    fwd_x, fwd_y = _deg_vec(90.0 - (pose.torso_angle + pose.head_tilt), 1.0)
    up_x, up_y = _deg_vec(180.0 - (pose.torso_angle + pose.head_tilt), 1.0)
    canvas.draw_limb(
        head_x - fwd_x * 4.0 + up_x * 2.0,
        head_y - fwd_y * 4.0 + up_y * 2.0,
        head_x + fwd_x * 4.0 + up_x * 2.0,
        head_y + fwd_y * 4.0 + up_y * 2.0,
        1.1,
        style.accent,
        style.accent_shadow,
    )
    # Eye facing right
    eye_x: int = int(round(head_x + fwd_x * 3.0))
    eye_y: int = int(round(head_y + fwd_y * 3.0))
    canvas.set_px(eye_x, eye_y, style.eye_color)
    canvas.set_px(eye_x + 1, eye_y, OUTLINE_LIGHT)

    # 7. Front arm
    canvas.draw_limb(sh_x, sh_y + 1.0, fr_elb_x, fr_elb_y, 2.0, style.tunic, style.tunic_shadow)
    canvas.draw_limb(fr_elb_x, fr_elb_y, fr_hand_x, fr_hand_y, 1.9, style.skin, style.skin_shadow)
    canvas.draw_disc(fr_hand_x, fr_hand_y, 1.7, style.accent, style.skin_shadow)
    if style.has_claws:
        _draw_claws(canvas, fr_hand_x, fr_hand_y, pose.front_forearm, style.claw_color)

    # 8. Impact burst / SP energy orb / Kawarimi vanish / S3 sparks
    if pose.punch_burst > 0.0:
        bx: float = fr_hand_x + 3.0 if anim != "kick" else fr_foot_x + 3.0
        by: float = fr_hand_y if anim != "kick" else fr_foot_y
        canvas.draw_disc(bx, by, 2.5 * pose.punch_burst, OUTLINE_LIGHT, style.accent)

    if pose.sp_orb > 0.0:
        ox: float = fr_hand_x + 3.5
        oy: float = fr_hand_y
        canvas.draw_disc(ox, oy, 3.0 * pose.sp_orb, OUTLINE_LIGHT, style.claw_color)

    if pose.transform_burst > 0.0:
        canvas.draw_disc(sh_x, sh_y, 5.0 * pose.transform_burst, OUTLINE_LIGHT, style.accent)

    if style.has_sparks or pose.aura_sparks > 0:
        spark_total: int = max(3 if style.has_sparks else 0, pose.aura_sparks)
        for s in range(spark_total):
            ang: float = (float(s) / float(spark_total)) * math.tau + float(frame_idx) * 0.85
            sx: int = int(round(hip_x - 2.0 + math.cos(ang) * 14.0))
            sy: int = int(round((hip_y + sh_y) * 0.5 - 4.0 + math.sin(ang) * 18.0))
            canvas.set_px(sx, sy, style.spark_color)
            canvas.set_px(sx + 1, sy, OUTLINE_LIGHT)

    if pose.vanish_fade:
        # Checkerboard vanish effect on the frame before outline
        for y in range(2, FRAME_H - 2):
            for x in range(2, FRAME_W - 2):
                if (x + y) % 2 == 0:
                    canvas.pixels[y][x] = (0, 0, 0, 0)

    # Apply double outline AFTER full frame composition
    canvas.apply_double_outline()
    return canvas.to_image()


def generate_fighter_sheets() -> Dict[str, Image.Image]:
    FIGHTERS_DIR.mkdir(parents=True, exist_ok=True)
    max_frames: int = max(a.frames for a in ANIMATIONS)
    sheet_w: int = max_frames * FRAME_W
    sheet_h: int = len(ANIMATIONS) * FRAME_H

    sheets: Dict[str, Image.Image] = {}
    for style in all_styles():
        sheet: Image.Image = Image.new("RGBA", (sheet_w, sheet_h), (0, 0, 0, 0))
        anim_meta: Dict[str, Dict[str, object]] = {}

        for spec in ANIMATIONS:
            anim_meta[spec.name] = {
                "row": spec.row,
                "frames": spec.frames,
                "fps": spec.fps,
                "loop": spec.loop,
            }
            for col in range(spec.frames):
                frame_img: Image.Image = render_fighter_frame(style, spec.name, col, spec.frames)
                sheet.paste(frame_img, (col * FRAME_W, spec.row * FRAME_H))

        png_path: Path = FIGHTERS_DIR / f"{style.form_id}.png"
        json_path: Path = FIGHTERS_DIR / f"{style.form_id}.json"
        sheet.save(png_path)

        payload: Dict[str, object] = {
            "frame_size": [FRAME_W, FRAME_H],
            "anchor": [ANCHOR_X, ANCHOR_Y],
            "animations": anim_meta,
        }
        json_path.write_text(json.dumps(payload, indent=2) + "\n", encoding="utf-8")
        sheets[style.form_id] = sheet

    return sheets


def _save_fx(name: str, frames: List[Image.Image], frame_w: int, frame_h: int, anchor: List[int], fps: int, loop: bool) -> None:
    FX_DIR.mkdir(parents=True, exist_ok=True)
    sheet: Image.Image = Image.new("RGBA", (frame_w * len(frames), frame_h), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        sheet.paste(fr, (i * frame_w, 0))
    sheet.save(FX_DIR / f"{name}.png")
    meta: Dict[str, object] = {
        "frame_size": [frame_w, frame_h],
        "anchor": anchor,
        "animations": {
            "play": {
                "row": 0,
                "frames": len(frames),
                "fps": fps,
                "loop": loop,
            }
        },
    }
    (FX_DIR / f"{name}.json").write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")


def generate_fx() -> None:
    # 1. Rafale orb (32x32, 4 frames) - mostly white/cyan so ProjectileData.color tints cleanly
    orb_frames: List[Image.Image] = []
    for f in range(4):
        c: PixelCanvas = PixelCanvas(32, 32)
        pulse: float = [0.0, 1.0, 0.4, -0.5][f]
        c.draw_disc(16.0, 16.0, 9.5 + pulse, (210, 245, 255, 210), (140, 215, 250, 230))
        c.draw_disc(16.5, 16.0, 6.5 + pulse * 0.5, (255, 255, 255, 255), (215, 248, 255, 255))
        # Trailing wind wisps
        for k in range(3):
            ang: float = (float(k) / 3.0) * math.tau + float(f) * 1.4
            wx: int = int(round(14.0 + math.cos(ang) * 9.0))
            wy: int = int(round(16.0 + math.sin(ang) * 7.0))
            c.set_px_raw(wx, wy, (255, 255, 255, 230))
            c.set_px_raw(wx - 1, wy, (190, 240, 255, 200))
        orb_frames.append(c.to_image())
    _save_fx("rafale_orb", orb_frames, 32, 32, [16, 16], 16, True)

    # 2. Major wave (48x48, 4 frames) - crescent energy wave facing right
    wave_frames: List[Image.Image] = []
    for f in range(4):
        c = PixelCanvas(48, 48)
        flicker: float = (f % 2) * 1.2
        for y in range(6, 42):
            dy: float = (float(y) - 24.0) / 18.0
            if abs(dy) <= 1.0:
                front_x: float = 38.0 - (dy * dy) * 14.0 + flicker
                back_x: float = 24.0 - (dy * dy) * 10.0 - flicker
                for x in range(int(back_x), int(front_x) + 1):
                    ratio: float = (float(x) - back_x) / max(1.0, front_x - back_x)
                    if ratio > 0.6:
                        c.set_px_raw(x, y, (255, 255, 255, 255))
                    elif ratio > 0.25:
                        c.set_px_raw(x, y, (210, 245, 255, 240))
                    else:
                        c.set_px_raw(x, y, (140, 220, 255, 190))
        wave_frames.append(c.to_image())
    _save_fx("major_wave", wave_frames, 48, 48, [24, 24], 14, True)

    # 3. Radial hit spark (32x32, 4 frames, white & yellow)
    spark_frames: List[Image.Image] = []
    yellow: Color = (254, 240, 138, 255)
    gold: Color = (250, 204, 21, 255)
    white: Color = (255, 255, 255, 255)
    for f in range(4):
        c = PixelCanvas(32, 32)
        inner_r: float = [5.5, 4.0, 2.2, 0.8][f]
        ray_len: float = [10.0, 13.5, 14.5, 15.0][f]
        ray_start: float = [2.0, 4.0, 7.5, 10.5][f]
        if inner_r >= 1.0:
            c.draw_disc(16.0, 16.0, inner_r, white, yellow)
        rays: int = 8
        for i in range(rays):
            ang = (float(i) / float(rays)) * math.tau + (0.2 if f % 2 == 1 else 0.0)
            x0: float = 16.0 + math.cos(ang) * ray_start
            y0: float = 16.0 + math.sin(ang) * ray_start
            x1: float = 16.0 + math.cos(ang) * ray_len
            y1: float = 16.0 + math.sin(ang) * ray_len
            col: Color = white if i % 2 == 0 else gold
            c.draw_limb(x0, y0, x1, y1, 1.3 if f < 2 else 0.8, col, gold)
        spark_frames.append(c.to_image())
    _save_fx("hit_spark", spark_frames, 32, 32, [16, 16], 20, False)

    # 4. Kawarimi log + "POOF" cloud (48x48, anchor [24, 44], 4 frames)
    kawa_frames: List[Image.Image] = []
    bark: Color = (140, 88, 46, 255)
    bark_dark: Color = (86, 50, 24, 255)
    ring_col: Color = (212, 168, 108, 255)
    smoke: Color = (226, 232, 240, 240)
    smoke_shadow: Color = (148, 163, 184, 230)
    for f in range(4):
        c = PixelCanvas(48, 48)
        # Wooden log
        if f < 3:
            c.draw_limb(24.0, 43.0, 24.0, 26.0, 5.2, bark, bark_dark)
            c.draw_disc(24.0, 25.0, 4.5, ring_col, bark)
            c.set_px(24, 25, bark_dark)
        # Smoke puffs expanding
        expand: float = float(f) * 3.2
        c.draw_disc(14.0 - expand * 0.4, 24.0 - expand * 0.3, 4.5 + f * 0.6, smoke, smoke_shadow)
        c.draw_disc(34.0 + expand * 0.4, 23.0 - expand * 0.3, 4.5 + f * 0.6, smoke, smoke_shadow)
        c.draw_disc(24.0, 15.0 - expand * 0.4, 5.2 + f * 0.5, smoke, smoke_shadow)
        c.apply_double_outline()
        img: Image.Image = c.to_image()
        # Crisp pixel "POOF" label in frames 0..2
        if f < 3:
            draw: ImageDraw.ImageDraw = ImageDraw.Draw(img)
            draw.text((13, 2 - f), "POOF", fill=OUTLINE_DARK)
            draw.text((12, 1 - f), "POOF", fill=OUTLINE_LIGHT)
        kawa_frames.append(img)
    _save_fx("kawarimi_log", kawa_frames, 48, 48, [24, 44], 10, False)

    # 5. Transform shockwave (96x96, 4 frames)
    tw_frames: List[Image.Image] = []
    for f in range(4):
        c = PixelCanvas(96, 96)
        r_outer: float = 12.0 + float(f) * 10.5
        r_inner: float = max(0.0, r_outer - (5.5 - float(f) * 0.8))
        alpha_main: int = max(80, 255 - f * 48)
        alpha_edge: int = max(60, 210 - f * 45)
        for y in range(2, 94):
            for x in range(2, 94):
                d: float = math.hypot(float(x) - 48.0, float(y) - 48.0)
                if r_inner <= d <= r_outer:
                    mid: float = (r_inner + r_outer) * 0.5
                    if abs(d - mid) <= 1.6:
                        c.set_px_raw(x, y, (255, 255, 255, alpha_main))
                    else:
                        c.set_px_raw(x, y, (210, 240, 255, alpha_edge))
        tw_frames.append(c.to_image())
    _save_fx("transform_wave", tw_frames, 96, 96, [48, 48], 14, False)


def generate_portraits() -> None:
    PORTRAITS_DIR.mkdir(parents=True, exist_ok=True)
    for style in all_styles():
        c: PixelCanvas = PixelCanvas(48, 48)
        # Shoulders & bust
        c.draw_limb(24.0, 44.0, 24.0, 31.0, 11.5, style.tunic, style.tunic_shadow)
        if style.has_tiger_stripes:
            for sy in (33, 37, 41):
                for sx in range(15, 22):
                    c.set_px(sx, sy, OUTLINE_DARK)
                for sx in range(26, 33):
                    c.set_px(sx, sy + 1, OUTLINE_DARK)
        if style.has_scarf:
            c.draw_limb(13.0, 32.0, 34.0, 32.0, 4.0, style.scarf, style.scarf_shadow)
            c.draw_limb(16.0, 34.0, 10.0, 42.0, 2.8, style.scarf, style.scarf_shadow)

        # Neck & Head
        c.draw_limb(24.0, 31.0, 24.0, 24.0, 3.2, style.skin_shadow, style.skin_shadow)
        c.draw_disc(24.0, 20.0, 9.2, style.skin, style.skin_shadow)

        # Spiky hair
        c.draw_disc(22.0, 14.0, 8.0, style.hair, style.hair_shadow)
        for tip_x, tip_y, bx, by in (
            (10.0, 7.0, 17.0, 13.0),
            (18.0, 4.0, 21.0, 11.0),
            (28.0, 4.0, 25.0, 11.0),
            (37.0, 8.0, 30.0, 13.0),
        ):
            c.draw_triangle((tip_x, tip_y), (bx - 4.0, by), (bx + 4.0, by), style.hair)

        # Headband
        c.draw_limb(15.0, 15.0, 33.0, 15.0, 1.8, style.accent, style.accent_shadow)

        # Determined eyes
        for ex in (20, 28):
            c.set_px(ex, 20, OUTLINE_DARK)
            c.set_px(ex + 1, 20, style.eye_color)
            c.set_px(ex + 2, 20, OUTLINE_LIGHT)
        # Mouth smirk
        c.set_px(24, 25, style.skin_shadow)
        c.set_px(25, 25, OUTLINE_DARK)
        c.set_px(26, 25, OUTLINE_DARK)

        c.apply_double_outline()
        c.to_image().save(PORTRAITS_DIR / f"{style.form_id}.png")


def generate_preview_sheet(sheets: Dict[str, Image.Image]) -> None:
    PREVIEW_DIR.mkdir(parents=True, exist_ok=True)
    scale: int = 3
    sample_sheet: Image.Image = next(iter(sheets.values()))
    sw, sh = sample_sheet.size
    scaled_w: int = sw * scale
    scaled_h: int = sh * scale

    label_col_w: int = 160
    header_h: int = 44
    gap: int = 24
    margin: int = 20

    total_w: int = margin * 2 + label_col_w + len(HAYATO_FORMS) * scaled_w + (len(HAYATO_FORMS) - 1) * gap
    total_h: int = margin * 2 + header_h + scaled_h

    canvas: Image.Image = Image.new("RGBA", (total_w, total_h), (18, 22, 32, 255))
    draw: ImageDraw.ImageDraw = ImageDraw.Draw(canvas)

    # Row labels on the left
    for spec in ANIMATIONS:
        ry: int = margin + header_h + spec.row * FRAME_H * scale
        draw.line([(margin, ry), (total_w - margin, ry)], fill=(36, 44, 62, 255), width=1)
        draw.text((margin, ry + 8), f"{spec.row:02d} {spec.name} ({spec.frames}f)", fill=(220, 230, 245, 255))

    # Paste 3x scaled sheets side by side
    for idx, style in enumerate(HAYATO_FORMS):
        sheet: Image.Image = sheets[style.form_id]
        ox: int = margin + label_col_w + idx * (scaled_w + gap)
        oy: int = margin + header_h
        draw.rectangle([ox - 2, oy - 2, ox + scaled_w + 1, oy + scaled_h + 1], outline=(70, 86, 118, 255), width=1)
        draw.text((ox, margin + 8), f"{style.form_id} (x{scale})", fill=(248, 250, 252, 255))
        scaled: Image.Image = sheet.resize((scaled_w, scaled_h), Image.Resampling.NEAREST)
        canvas.alpha_composite(scaled, (ox, oy))

    canvas.save(PREVIEW_DIR / "hayato_sheets.png")


def main() -> None:
    import generate_font

    sheets: Dict[str, Image.Image] = generate_fighter_sheets()
    generate_fx()
    generate_portraits()
    generate_preview_sheet({k: v for k, v in sheets.items() if not k.endswith("_alt")})
    generate_font.main()
    print(
        f"Generated {len(sheets)} fighter sheets, 5 FX sheets, "
        f"{len(all_styles())} portraits, pixel font, and preview sheet."
    )


if __name__ == "__main__":
    main()
