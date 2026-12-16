"""High-craft 32x24 pixel-art spritesheet generator for Project: Tardigrade.

Generates all 9 biologically accurate tardigrade animations into
assets/sprites/player/*.png and produces an upscaled labeled contact sheet
for visual inspection.

Palette aligns with docs/ART_BIBLE.md and docs/TARDIGRADE_BIOLOGY_AND_ANIMATION.md.
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Callable

from PIL import Image, ImageDraw

FRAME_W = 32
FRAME_H = 24

# Core & supporting palette (RGBA)
TRANSPARENT = (0, 0, 0, 0)
OUTLINE = (0x4A, 0x23, 0x12, 0xFF)       # #4A2312 soft dark brown organic outline
DEEP_SHADE = (0x7A, 0x44, 0x20, 0xFF)    # #7A4420 far legs, deep folds
DARK_AMBER = (0xA8, 0x58, 0x20, 0xFF)    # #A85820 belly, segment creases, near legs
BASE_AMBER = (0xE8, 0x9A, 0x3C, 0xFF)    # #E89A3C primary translucent amber cuticle
WARM_MID = (0xF2, 0xB8, 0x5C, 0xFF)      # #F2B85C upper-mid highlight transition
HIGHLIGHT = (0xFF, 0xD9, 0x8A, 0xFF)     # #FFD98A wet dorsal sheen & snout rim
CLAW = (0xF7, 0xF1, 0xB2, 0xFF)          # #F7F1B2 claws & stylet shafts
CLAW_FAR = (0xD6, 0xC2, 0x84, 0xFF)      # #D6C284 muted far-side claws
STYLET_TIP = (0xFF, 0xF9, 0xD6, 0xFF)    # #FFF9D6 bright stylet spear tips

GUT_HALO = (0xB4, 0xB2, 0x4A, 0xFF)      # #B4B24A soft amber-olive hemocoel blend
GUT_CORE = (0x7C, 0xC4, 0x58, 0xFF)      # #7CC458 algal gut hint

TUN_LIGHT = (0xB8, 0x76, 0x3E, 0xFF)     # #B8763E sunlit tun ridge
TUN_BASE = (0x9E, 0x63, 0x32, 0xFF)      # #9E6332 dry glassy amber tun
TUN_DARK = (0x6E, 0x3E, 0x1C, 0xFF)      # #6E3E1C tun crease & underbelly

DRY_HIGH = (0xD1, 0xA8, 0x78, 0xFF)      # #D1A878 dry dorsal ridge
DRY_PALE = (0xB8, 0x8C, 0x5E, 0xFF)      # #B88C5E dehydrated body
DRY_SHADE = (0x78, 0x53, 0x34, 0xFF)     # #785334 dehydrated creases & limp legs


def new_frame() -> Image.Image:
    return Image.new("RGBA", (FRAME_W, FRAME_H), TRANSPARENT)


def put(img: Image.Image, x: float, y: float, col: tuple[int, int, int, int]) -> None:
    ix, iy = int(round(x)), int(round(y))
    if 0 <= ix < img.width and 0 <= iy < img.height:
        img.putpixel((ix, iy), col)


def put_if_opaque(img: Image.Image, x: float, y: float, col: tuple[int, int, int, int]) -> None:
    """Paint pixel only if the target cell already belongs to the silhouette."""
    ix, iy = int(round(x)), int(round(y))
    if 0 <= ix < img.width and 0 <= iy < img.height:
        if img.getpixel((ix, iy))[3] > 0:
            img.putpixel((ix, iy), col)


def get_px(img: Image.Image, x: int, y: int) -> tuple[int, int, int, int]:
    if 0 <= x < img.width and 0 <= y < img.height:
        return img.getpixel((x, y))
    return TRANSPARENT


def fill_ellipse(
    img: Image.Image,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    col: tuple[int, int, int, int],
) -> None:
    if rx <= 0 or ry <= 0:
        return
    for y in range(math.floor(cy - ry), math.ceil(cy + ry) + 1):
        for x in range(math.floor(cx - rx), math.ceil(cx + rx) + 1):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                put(img, x, y, col)


def outline_cardinal(
    img: Image.Image,
    outline_col: tuple[int, int, int, int] = OUTLINE,
) -> None:
    """Apply clean 1px 4-connected outline around opaque pixels."""
    src = img.copy()
    dirs = ((1, 0), (-1, 0), (0, 1), (0, -1))
    for y in range(src.height):
        for x in range(src.width):
            if src.getpixel((x, y))[3] == 0:
                for dx, dy in dirs:
                    if get_px(src, x + dx, y + dy)[3] > 0:
                        put(img, x, y, outline_col)
                        break


def draw_far_leg(
    img: Image.Image,
    hip_x: float,
    hip_y: float,
    ox: float,
    oy: float,
    rear: bool = False,
) -> None:
    """Draw a darker far-side lobopodous leg with muted curved claw."""
    fx = int(round(hip_x + ox))
    fy = int(round(hip_y + oy))
    put(img, fx, fy, DEEP_SHADE)
    put(img, fx, fy + 1, DEEP_SHADE)
    if rear:
        put(img, fx - 1, fy + 1, DEEP_SHADE)
        put(img, fx - 1, fy + 2, CLAW_FAR)
    else:
        put(img, fx + 1, fy + 1, DEEP_SHADE)
        put(img, fx + 1, fy + 2, CLAW_FAR)


def draw_near_leg(
    img: Image.Image,
    hip_x: float,
    hip_y: float,
    ox: float,
    oy: float,
    rear: bool = False,
    lift: bool = False,
) -> None:
    """Draw a near-side stubby leg with amber thigh, shaded shin, and bright claw."""
    fx = int(round(hip_x + ox))
    fy = int(round(hip_y + oy))
    put(img, fx, fy - 1, BASE_AMBER)
    put(img, fx + 1, fy - 1, BASE_AMBER)
    put(img, fx, fy, DARK_AMBER)
    put(img, fx + 1, fy, BASE_AMBER if not rear else DARK_AMBER)
    if rear:
        put(img, fx - 1, fy + 1, DARK_AMBER)
        put(img, fx, fy + 1, DARK_AMBER)
        claw_y = fy + 1 if lift else fy + 2
        put(img, fx - 2 if not lift else fx - 1, claw_y, CLAW)
        put(img, fx - 1, claw_y, CLAW)
    else:
        put(img, fx, fy + 1, DARK_AMBER)
        put(img, fx + 1, fy + 1, DARK_AMBER)
        claw_y = fy + 1 if lift else fy + 2
        put(img, fx + 1, claw_y, CLAW)
        put(img, fx + 2, claw_y, CLAW if not lift else DARK_AMBER)


def draw_side_tardigrade(
    img: Image.Image,
    cx: float = 15.0,
    cy: float = 12.5,
    stretch_x: float = 0.0,
    squash_y: float = 0.0,
    head_dx: float = 0.0,
    head_dy: float = 0.0,
    snout_ext: float = 0.0,
    near_legs: list[tuple[float, float, bool]] | None = None,
    far_legs: list[tuple[float, float]] | None = None,
    body_bob_per_seg: tuple[float, float, float, float] = (0.0, 0.0, 0.0, 0.0),
    stylet_reach: float = 0.0,
    pharynx_swell: bool = False,
) -> None:
    """Draw a biologically accurate side-view tardigrade facing RIGHT."""
    s_offsets = [
        -8.2 - stretch_x * 0.6,
        -3.3 - stretch_x * 0.2,
        1.8 + stretch_x * 0.2,
        6.5 + stretch_x * 0.6,
    ]
    seg_specs = [
        (cx + s_offsets[0], cy + 0.6 + body_bob_per_seg[0], 3.3, 3.9 - squash_y * 0.4),
        (cx + s_offsets[1], cy - 0.1 + body_bob_per_seg[1], 3.5, 4.4 - squash_y * 0.5),
        (cx + s_offsets[2], cy - 0.2 + body_bob_per_seg[2], 3.5, 4.5 - squash_y * 0.5),
        (cx + s_offsets[3], cy + 0.3 + body_bob_per_seg[3], 3.2, 4.1 - squash_y * 0.4),
    ]
    hx = cx + 10.1 + stretch_x * 0.75 + head_dx
    hy = cy + 1.1 + head_dy + (0.0 if not pharynx_swell else -0.3)

    # 1. Far-side 4 legs (shifted +2px horizontally so all 8 legs read separately)
    leg_bases_x = [seg_specs[0][0] - 0.3, seg_specs[1][0], seg_specs[2][0], seg_specs[3][0] + 0.1]
    if far_legs:
        for i, (lx, (ox, oy)) in enumerate(zip(leg_bases_x, far_legs)):
            draw_far_leg(img, lx + 2.0, cy + 4.1, ox, oy, rear=(i == 0))

    # 2. Plump 4-segmented trunk silhouette + head lobe
    for sx, sy, rx, ry in seg_specs:
        fill_ellipse(img, sx, sy, rx, ry, BASE_AMBER)
    fill_ellipse(img, cx - 0.5, cy + 1.8, 9.2 + stretch_x * 0.5, 2.4, BASE_AMBER)
    fill_ellipse(
        img,
        hx,
        hy,
        2.9 + (0.35 if pharynx_swell else 0.0),
        3.2 + (0.25 if pharynx_swell else 0.0),
        BASE_AMBER,
    )

    # 3. Ventral shadow along underbelly
    for y in range(int(cy + 2), int(cy + 7)):
        for x in range(int(cx - 12), int(hx + 4)):
            px = get_px(img, x, y)
            if px[3] > 0 and y >= cy + 3.0:
                put(img, x, y, DARK_AMBER)

    # 4. Soft translucent hemocoel / algal gut core in segments 2 & 3
    gut_cx = (seg_specs[1][0] + seg_specs[2][0]) * 0.5 - 0.3
    gut_cy = cy + 0.5
    fill_ellipse(img, gut_cx, gut_cy, 3.2, 1.8, GUT_HALO)
    fill_ellipse(img, gut_cx, gut_cy, 2.0, 1.1, GUT_CORE)
    if pharynx_swell:
        put_if_opaque(img, gut_cx + 3, gut_cy, GUT_HALO)

    # 5. Cuticle transverse folds INSIDE body only (no upward spikes!)
    fold_xs = [
        (seg_specs[0][0] + seg_specs[1][0]) * 0.5,
        (seg_specs[1][0] + seg_specs[2][0]) * 0.5,
        (seg_specs[2][0] + seg_specs[3][0]) * 0.5,
        (seg_specs[3][0] + hx) * 0.5 - 0.2,
    ]
    for idx, fx in enumerate(fold_xs):
        ix = int(round(fx))
        # Find highest opaque pixel in column ix, then step 1px inside
        top_opaque = None
        for y in range(int(cy - 6), int(cy + 3)):
            if get_px(img, ix, y)[3] > 0:
                top_opaque = y
                break
        if top_opaque is not None:
            put_if_opaque(img, ix, top_opaque, DARK_AMBER)
            put_if_opaque(img, ix, top_opaque + 1, DARK_AMBER)
            if idx == 3:
                put_if_opaque(img, ix - 1, top_opaque + 2, DARK_AMBER)

    # 6. Wet dorsal honey highlights inside each segment crest
    for i, (sx, sy, rx, ry) in enumerate(seg_specs):
        hi_y = int(round(sy - ry + 1.3))
        put_if_opaque(img, sx - 1, hi_y, WARM_MID)
        put_if_opaque(img, sx, hi_y, HIGHLIGHT)
        if i in (1, 2):
            put_if_opaque(img, sx + 1, hi_y, HIGHLIGHT)
    put_if_opaque(img, hx, int(round(hy - 2.0)), HIGHLIGHT)

    # 7. Telescopic circular buccal snout (signature tardigrade mouth cone)
    sx_tip = int(round(hx + 2.6 + snout_ext))
    sy_tip = int(round(hy + 0.8))
    put(img, sx_tip - 1, sy_tip - 1, WARM_MID)
    put(img, sx_tip - 1, sy_tip, BASE_AMBER)
    put(img, sx_tip - 1, sy_tip + 1, DARK_AMBER)
    put(img, sx_tip, sy_tip - 1, HIGHLIGHT)
    put(img, sx_tip, sy_tip, OUTLINE)
    put(img, sx_tip, sy_tip + 1, HIGHLIGHT)

    # 8. Near-side 4 legs
    if near_legs:
        for i, (lx, (ox, oy, lift)) in enumerate(zip(leg_bases_x, near_legs)):
            draw_near_leg(img, lx, cy + 4.3, ox, oy, rear=(i == 0), lift=lift)

    # 9. Organic 1px outline around entire silhouette
    outline_cardinal(img, OUTLINE)

    # 10. Post-outline details: tiny dark eyespot + crisp oral cavity
    put_if_opaque(img, int(round(hx - 0.2)), int(round(hy - 1.0)), OUTLINE)
    put(img, sx_tip, sy_tip, OUTLINE)

    # 11. Optional protrusible buccal stylets (drawn outside outline for pierce)
    if stylet_reach > 0.0:
        reach = int(round(stylet_reach))
        for dx in range(1, reach + 1):
            col = STYLET_TIP if dx >= reach - 1 else CLAW
            if reach >= 2:
                put(img, sx_tip + dx, sy_tip - 1, col)
                put(img, sx_tip + dx, sy_tip + 1, col)
            else:
                put(img, sx_tip + dx, sy_tip, col)
        if reach >= 3:
            put(img, sx_tip + reach + 1, sy_tip, STYLET_TIP)


def build_idle() -> list[Image.Image]:
    """6 frames: calm hydrostatic breathing wave, subtle snout probing, front claw shift."""
    frames: list[Image.Image] = []
    configs = [
        ((0.0, 0.0, 0.0, 0.0), 0.0, False, 0.0),
        ((-0.3, -0.4, 0.0, 0.0), 0.3, False, -0.2),
        ((0.0, -0.4, -0.5, -0.3), 0.9, True, -0.3),
        ((0.0, 0.0, -0.4, -0.5), 0.9, True, -0.1),
        ((0.0, 0.0, 0.0, -0.3), 0.3, False, 0.1),
        ((0.0, 0.0, 0.0, 0.0), 0.0, False, 0.0),
    ]
    for bobs, snout, lift_front, hdy in configs:
        img = new_frame()
        near = [
            (0.0, 0.0, False),
            (0.0, 0.0, False),
            (0.0, 0.0, False),
            (0.5 if lift_front else 0.0, -0.6 if lift_front else 0.0, lift_front),
        ]
        far = [(0.0, 0.0), (0.0, 0.0), (0.0, 0.0), (0.0, 0.0)]
        draw_side_tardigrade(
            img,
            cx=14.8,
            cy=12.6,
            head_dy=hdy,
            snout_ext=snout,
            near_legs=near,
            far_legs=far,
            body_bob_per_seg=bobs,
        )
        frames.append(img)
    return frames


def build_crawl() -> list[Image.Image]:
    """8 frames: Nirody et al. tetrapod/metachronal 8-leg walking gait + segmental peristalsis."""
    frames: list[Image.Image] = []

    def leg_phase(frame_idx: int, phase_offset: int, is_rear: bool = False) -> tuple[float, float, bool]:
        p = (frame_idx + phase_offset) % 8
        if p == 0:
            return (0.0, -1.0, True)
        if p == 1:
            return (1.2 if not is_rear else 0.8, -1.0, True)
        if p == 2:
            return (1.4 if not is_rear else 1.0, 0.0, False)
        if p == 3:
            return (0.8, 0.0, False)
        if p == 4:
            return (0.2, 0.0, False)
        if p == 5:
            return (-0.5, 0.0, False)
        if p == 6:
            return (-1.1, 0.0, False)
        return (-0.8, -0.5, True)

    for f in range(8):
        near = [
            leg_phase(f, 6, is_rear=True),
            leg_phase(f, 4, is_rear=False),
            leg_phase(f, 2, is_rear=False),
            leg_phase(f, 0, is_rear=False),
        ]
        far_raw = [
            leg_phase(f, 2, is_rear=True),
            leg_phase(f, 0, is_rear=False),
            leg_phase(f, 6, is_rear=False),
            leg_phase(f, 4, is_rear=False),
        ]
        far = [(ox, oy) for (ox, oy, _) in far_raw]

        wave = math.sin(f * math.pi / 4.0)
        stretch = 0.65 * wave
        squash = 0.25 * wave
        bobs = (
            -0.30 * math.sin((f + 1) * math.pi / 4.0),
            -0.40 * math.sin((f + 2) * math.pi / 4.0),
            -0.40 * math.sin((f + 3) * math.pi / 4.0),
            -0.25 * math.sin((f + 4) * math.pi / 4.0),
        )
        img = new_frame()
        draw_side_tardigrade(
            img,
            cx=14.6,
            cy=12.6,
            stretch_x=stretch,
            squash_y=squash,
            head_dx=0.3 * wave,
            snout_ext=0.5 if f in (1, 2, 5, 6) else 0.0,
            near_legs=near,
            far_legs=far,
            body_bob_per_seg=bobs,
        )
        frames.append(img)
    return frames


def build_climb() -> list[Image.Image]:
    """6 frames: vertical dorsal/3-4 stem climb with 4 pairs of lateral clawed legs."""
    frames: list[Image.Image] = []
    for f in range(6):
        img = new_frame()
        sway = math.sin(f * math.pi / 3.0) * 0.7
        stretch = math.cos(f * math.pi / 3.0) * 0.35
        cx = 16.0 + sway * 0.5
        cy = 12.2

        segs = [
            (cx + sway * 0.4, cy - 5.2, 2.9, 2.4),  # head
            (cx + sway * 0.2, cy - 2.2, 3.8, 2.7),  # seg 1
            (cx,              cy + 1.0, 4.1, 2.9),  # seg 2
            (cx - sway * 0.2, cy + 4.3, 3.9, 2.8),  # seg 3
            (cx - sway * 0.3, cy + 7.2, 3.2, 2.3),  # seg 4
        ]

        leg_ys = [cy - 2.2, cy + 1.0, cy + 4.3, cy + 7.0]
        for i, ly in enumerate(leg_ys):
            l_phase = math.sin((f + i * 1.5) * math.pi / 3.0)
            r_phase = math.sin((f + i * 1.5 + 3.0) * math.pi / 3.0)
            ly_l = int(round(ly + l_phase * 1.1 + (0.7 if i == 3 else 0.0)))
            ly_r = int(round(ly + r_phase * 1.1 + (0.7 if i == 3 else 0.0)))
            lx_base = int(round(segs[i + 1][0]))

            # Left leg (2px thick stub + claw)
            put(img, lx_base - 4, ly_l, BASE_AMBER)
            put(img, lx_base - 4, ly_l + 1, DARK_AMBER)
            put(img, lx_base - 5, ly_l, DARK_AMBER)
            put(img, lx_base - 6, ly_l - (1 if l_phase < 0 else 0), CLAW)

            # Right leg (2px thick stub + claw)
            put(img, lx_base + 4, ly_r, BASE_AMBER)
            put(img, lx_base + 4, ly_r + 1, DARK_AMBER)
            put(img, lx_base + 5, ly_r, DARK_AMBER)
            put(img, lx_base + 6, ly_r - (1 if r_phase < 0 else 0), CLAW)

        for sx, sy, rx, ry in segs:
            fill_ellipse(img, sx, sy + stretch * 0.15, rx, ry, BASE_AMBER)

        # Soft dorsal gut tint
        fill_ellipse(img, cx, cy + 2.0, 2.1, 2.6, GUT_HALO)
        fill_ellipse(img, cx, cy + 2.0, 1.3, 1.6, GUT_CORE)

        # Subtle curved segmental folds & wet dorsal glints
        for idx in range(1, 5):
            sx, sy, _, _ = segs[idx]
            put_if_opaque(img, sx - 2, sy - 2, DARK_AMBER)
            put_if_opaque(img, sx + 2, sy - 2, DARK_AMBER)
            put_if_opaque(img, sx - 1, sy - 1, WARM_MID)
            put_if_opaque(img, sx, sy - 1, HIGHLIGHT)

        # Top buccal snout ring
        hx, hy, _, _ = segs[0]
        put(img, hx - 1, hy - 3, HIGHLIGHT)
        put(img, hx,     hy - 3, OUTLINE)
        put(img, hx + 1, hy - 3, HIGHLIGHT)
        put(img, hx - 1, hy - 2, WARM_MID)
        put(img, hx + 1, hy - 2, WARM_MID)

        outline_cardinal(img, OUTLINE)

        # Two tiny eyespots & oral pore
        put_if_opaque(img, hx - 1, hy - 1, OUTLINE)
        put_if_opaque(img, hx + 1, hy - 1, OUTLINE)
        put(img, hx, hy - 3, OUTLINE)
        frames.append(img)
    return frames


def build_swim() -> list[Image.Image]:
    """6 frames: buoyant low-Re suspension paddling with broad asynchronous leg strokes."""
    frames: list[Image.Image] = []
    for f in range(6):
        img = new_frame()
        t = f * math.pi / 3.0
        float_y = math.sin(t) * 0.9
        bobs = (
            math.sin(t) * 0.55,
            math.sin(t + 1.0) * 0.55,
            math.sin(t + 2.0) * 0.55,
            math.sin(t + 3.0) * 0.55,
        )
        near = []
        far = []
        for i in range(4):
            p_n = t + i * 1.4
            p_f = t + i * 1.4 + math.pi
            near.append((math.sin(p_n) * 1.5, math.cos(p_n) * 0.85 - 0.3, True))
            far.append((math.sin(p_f) * 1.3, math.cos(p_f) * 0.75 - 0.2))

        draw_side_tardigrade(
            img,
            cx=14.6,
            cy=11.6 + float_y,
            stretch_x=0.3 * math.cos(t),
            head_dy=-0.4 * math.sin(t),
            snout_ext=0.3,
            near_legs=near,
            far_legs=far,
            body_bob_per_seg=bobs,
        )
        frames.append(img)
    return frames


def build_pierce() -> list[Image.Image]:
    """5 frames: brace -> extend buccal tube -> thrust twin bright stylets -> suction -> recover."""
    frames: list[Image.Image] = []
    steps = [
        (-0.8, -0.8, 0.0, 0.0, False),
        (-0.5,  0.2, 1.2, 1.0, False),
        (-0.2,  0.8, 1.8, 3.3, False),
        (-0.4,  0.3, 1.0, 1.2, True),
        (-0.7,  0.0, 0.3, 0.0, False),
    ]
    for cx_s, hdx, snout, reach, swell in steps:
        img = new_frame()
        near = [(-0.4, 0.0, False), (0.0, 0.0, False), (0.0, 0.0, False), (0.6, -0.3, reach > 1.5)]
        far = [(0.0, 0.0), (0.0, 0.0), (0.0, 0.0), (0.3, 0.0)]
        draw_side_tardigrade(
            img,
            cx=14.0 + cx_s,
            cy=12.7,
            head_dx=hdx,
            snout_ext=snout,
            near_legs=near,
            far_legs=far,
            stylet_reach=reach,
            pharynx_swell=swell,
        )
        frames.append(img)
    return frames


def draw_tun_barrel(
    img: Image.Image,
    cx: int,
    cy: int,
    rx: float,
    ry: float,
    glint_idx: int,
    dry: bool = True,
) -> None:
    """Draw compact ribbed tardigrade tun barrel (~13x13)."""
    base = TUN_BASE if dry else BASE_AMBER
    light = TUN_LIGHT if dry else WARM_MID
    dark = TUN_DARK if dry else DARK_AMBER

    fill_ellipse(img, cx, cy, rx, ry, base)
    fill_ellipse(img, cx, cy + ry * 0.38, rx * 0.86, ry * 0.52, dark)
    fill_ellipse(img, cx - 0.6, cy - ry * 0.35, rx * 0.65, ry * 0.38, light)

    # Curved pleated cuticle seams in middle/lower barrel (never cutting through top rim)
    for rib_x in (cx - 2, cx + 1):
        for ry_off in range(-int(ry) + 3, int(ry) - 1):
            put_if_opaque(img, rib_x, cy + ry_off, dark)
    # Recessed anterior dimple
    put_if_opaque(img, int(round(cx + rx - 1.5)), cy, OUTLINE)

    # Travelling glassy trehalose glint on upper dome
    gx = cx - 3 + (glint_idx % 4)
    put_if_opaque(img, gx, cy - int(ry) + 2, HIGHLIGHT)
    put_if_opaque(img, gx + 1, cy - int(ry) + 2, HIGHLIGHT)
    outline_cardinal(img, OUTLINE)


def build_curl_in() -> list[Image.Image]:
    """8 frames: smooth anhydrobiosis curling into ~13x13 ribbed vitrified tun."""
    frames: list[Image.Image] = []
    for f in range(8):
        img = new_frame()
        if f <= 1:
            retract = f * 1.4
            leg_pull = -f * 1.0
            near = [(0.5, leg_pull, True), (0.3, leg_pull, True), (-0.2, leg_pull, True), (-0.6, leg_pull, True)]
            far = [(0.2, leg_pull), (0.0, leg_pull), (-0.2, leg_pull), (-0.4, leg_pull)]
            draw_side_tardigrade(
                img,
                cx=15.0 + f * 0.4,
                cy=13.0 + f * 0.4,
                stretch_x=-retract,
                squash_y=-0.3 * f,
                head_dx=-retract * 0.9,
                head_dy=f * 0.4,
                snout_ext=-0.6 * f,
                near_legs=near,
                far_legs=far,
            )
        elif f == 2:
            # Head and legs tucking smoothly inward without overlapping claws onto snout
            near = [(0.4, -1.8, True), (0.2, -1.8, True), (-0.2, -1.8, True), (-0.8, -1.8, True)]
            far = [(0.2, -1.6), (0.0, -1.6), (-0.2, -1.6), (-0.6, -1.6)]
            draw_side_tardigrade(
                img,
                cx=15.8,
                cy=13.8,
                stretch_x=-2.8,
                squash_y=-0.6,
                head_dx=-2.4,
                head_dy=0.7,
                snout_ext=-1.2,
                near_legs=near,
                far_legs=far,
            )
        elif f == 3:
            # Bean-shaped curling body with retracted head & tucked leg buds
            cx, cy = 16, 14
            fill_ellipse(img, cx, cy, 7.6, 4.9, BASE_AMBER)
            fill_ellipse(img, cx, cy + 2, 6.8, 2.5, DARK_AMBER)
            fill_ellipse(img, cx - 1, cy, 2.2, 1.2, GUT_HALO)
            fill_ellipse(img, cx - 1, cy - 2.6, 3.8, 1.0, WARM_MID)
            put_if_opaque(img, cx - 1, cy - 3, HIGHLIGHT)
            put_if_opaque(img, cx, cy - 3, HIGHLIGHT)
            for lx in (cx - 4, cx - 1, cx + 2, cx + 4):
                put(img, lx, cy + 5, DARK_AMBER)
            # Subtle fold ticks inside body
            put(img, cx - 3, cy - 1, DARK_AMBER)
            put(img, cx + 1, cy - 1, DARK_AMBER)
            outline_cardinal(img, OUTLINE)
        elif f == 4:
            # Legs completely invaginated; compacting amber pill
            draw_tun_barrel(img, 16, 14, 6.6, 5.2, glint_idx=0, dry=False)
        else:
            # Final vitrification to matte glassy ~13x13 tun
            k = (f - 5) / 2.0
            rx = 6.1 - k * 0.6
            ry = 5.4 - k * 0.1
            draw_tun_barrel(img, 16, 15, rx, ry, glint_idx=f - 5, dry=True)
        frames.append(img)
    return frames


def build_tun_idle() -> list[Image.Image]:
    """4 frames: compact ~13x13 ribbed glassy amber barrel with travelling trehalose glint."""
    frames: list[Image.Image] = []
    for f in range(4):
        img = new_frame()
        draw_tun_barrel(img, 16, 15, 5.5, 5.3, glint_idx=f, dry=True)
        frames.append(img)
    return frames


def build_uncurl() -> list[Image.Image]:
    """6 frames: rehydration revival from ribbed tun barrel back to 8-legged stance."""
    curl_frames = build_curl_in()
    selected = [curl_frames[7], curl_frames[5], curl_frames[4], curl_frames[3], curl_frames[2], curl_frames[0]]
    return [im.copy() for im in selected]


def build_dehydrated() -> list[Image.Image]:
    """4 frames: osmotic shock collapse - flattened wrinkled pale cuticle with limp legs."""
    frames: list[Image.Image] = []
    for f in range(4):
        img = new_frame()
        cx, cy = 15, 17
        twitch = 1 if f == 1 else (-1 if f == 2 else 0)
        for sx, rx, ry in ((cx - 8, 2.8, 1.8), (cx - 3, 3.2, 2.1), (cx + 2, 3.2, 2.1), (cx + 7, 2.8, 1.8)):
            fill_ellipse(img, sx, cy, rx, ry, DRY_PALE)
        fill_ellipse(img, cx, cy + 1, 9.5, 1.3, DRY_SHADE)
        fill_ellipse(img, cx + 10, cy + 1, 2.2, 1.5, DRY_PALE)
        for rx_line in (cx - 5, cx - 1, cx + 3):
            put_if_opaque(img, rx_line, cy - 1, DRY_SHADE)
            put_if_opaque(img, rx_line + 1, cy - 1, DRY_HIGH)
        limp_xs = (cx - 8, cx - 3, cx + 2, cx + 7)
        for idx, lx in enumerate(limp_xs):
            ty = cy + 2 + (twitch if idx == 2 else 0)
            put(img, lx, ty, DRY_SHADE)
            put(img, lx + (1 if idx > 0 else -1), ty + 1, CLAW_FAR)
        outline_cardinal(img, OUTLINE)
        put_if_opaque(img, cx + 12, cy + 1, OUTLINE)
        put_if_opaque(img, cx + 10, cy, OUTLINE)
        frames.append(img)
    return frames


ANIMATIONS: list[tuple[str, Callable[[], list[Image.Image]]]] = [
    ("idle", build_idle),
    ("crawl", build_crawl),
    ("climb", build_climb),
    ("swim", build_swim),
    ("pierce", build_pierce),
    ("curl_in", build_curl_in),
    ("tun_idle", build_tun_idle),
    ("uncurl", build_uncurl),
    ("dehydrated", build_dehydrated),
]


def export_all() -> None:
    root = Path(__file__).resolve().parents[2]
    out_dir = root / "assets" / "sprites" / "player"
    out_dir.mkdir(parents=True, exist_ok=True)

    rendered_strips: list[tuple[str, list[Image.Image]]] = []
    max_frames = 0

    for name, builder in ANIMATIONS:
        frames = builder()
        max_frames = max(max_frames, len(frames))
        sheet = Image.new("RGBA", (FRAME_W * len(frames), FRAME_H), TRANSPARENT)
        for i, fr in enumerate(frames):
            sheet.paste(fr, (i * FRAME_W, 0))
        out_path = out_dir / f"{name}.png"
        sheet.save(out_path)
        rendered_strips.append((name, frames))
        print(f"Exported {name}: {len(frames)} frames -> {out_path} ({sheet.width}x{sheet.height})")

    scale = 6
    pad_x = 8
    pad_y = 18
    label_w = 100
    cell_w = FRAME_W * scale + pad_x
    cell_h = FRAME_H * scale + pad_y
    canvas_w = label_w + max_frames * cell_w + 16
    canvas_h = len(rendered_strips) * cell_h + 16

    contact = Image.new("RGBA", (canvas_w, canvas_h), (0x1E, 0x29, 0x22, 0xFF))
    draw = ImageDraw.Draw(contact)

    for row_idx, (name, frames) in enumerate(rendered_strips):
        y0 = 8 + row_idx * cell_h
        draw.text((10, y0 + (FRAME_H * scale) // 2 - 6), f"{name} ({len(frames)}f)", fill=(0xFF, 0xD9, 0x8A, 0xFF))
        for col_idx, fr in enumerate(frames):
            x0 = label_w + col_idx * cell_w
            draw.rectangle(
                [x0 - 1, y0 - 1, x0 + FRAME_W * scale, y0 + FRAME_H * scale],
                outline=(0x35, 0x63, 0x43, 0xFF),
            )
            up = fr.resize((FRAME_W * scale, FRAME_H * scale), Image.Resampling.NEAREST)
            contact.paste(up, (x0, y0), up)

    scratch_dir = Path(
        r"C:\Users\m.olubiec\.gemini\antigravity\brain\aba85cfb-e717-4aed-89a0-2437e8527221\scratch"
    )
    scratch_dir.mkdir(parents=True, exist_ok=True)
    contact_path = scratch_dir / "tardigrade_contact_sheet.png"
    contact.save(contact_path)
    print(f"Saved contact sheet -> {contact_path} ({contact.width}x{contact.height})")


if __name__ == "__main__":
    export_all()
