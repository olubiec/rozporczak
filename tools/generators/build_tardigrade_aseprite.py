"""Builds high-craft 32x32 pixel-art Tardigrade sprites per docs/ART_BIBLE.md,
packages them into assets/aseprite_src/tardigrade.aseprite with all 15 named tags,
and exports individual horizontal strip PNGs into assets/sprites/player/.
"""
import math
import os
import subprocess
import tempfile
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPR_PLAYER = os.path.join(ROOT, "assets", "sprites", "player")
ASE_DIR = os.path.join(ROOT, "assets", "aseprite_src")
ASE_PATH = os.path.join(ASE_DIR, "tardigrade.aseprite")
ASEPRITE_EXE = r"C:\Users\m.olubiec\Desktop\formatki\ai\aseprite\build\bin\aseprite.exe"

os.makedirs(SPR_PLAYER, exist_ok=True)
os.makedirs(ASE_DIR, exist_ok=True)


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def blend_rgba(base: tuple[int, int, int, int], top: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    return (
        int(round(base[0] * (1.0 - t) + top[0] * t)),
        int(round(base[1] * (1.0 - t) + top[1] * t)),
        int(round(base[2] * (1.0 - t) + top[2] * t)),
        base[3],
    )


# Art Bible Palette (STRICTLY NO #000000)
C_CLAW = hex_rgba("#FFF0C2")      # wet specular / claws / stylets / eye catchlights
C_HONEY = hex_rgba("#F5BE62")     # light honey upper body
C_AMBER = hex_rgba("#DE8B35")     # warm amber base
C_RUST = hex_rgba("#A64E22")      # warm shadow / internal folds / rear paws
C_OUT_TOP = hex_rgba("#7A3B18")   # upper lit contour
C_OUT_BOT = hex_rgba("#421E12")   # lower deep contour & dark eyes/mouth core
C_TUN_MID = hex_rgba("#B86628")   # noble matte copper-amber tun mid
C_TUN_DARK = hex_rgba("#7D3D19")  # deep copper shadow
C_GUT_OLIVE = hex_rgba("#7EA84E") # subtle internal gut olive tint

C_AMBER_GUT = blend_rgba(C_AMBER, C_GUT_OLIVE, 0.14)
C_RUST_GUT = blend_rgba(C_RUST, C_GUT_OLIVE, 0.10)


def put_px(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def draw_body_mask(
    w: int,
    h: int,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    taper_front: float = 0.0,
    pinch: float = 0.0,
) -> list[list[bool]]:
    """Build smooth plump water-bear torso mask (zero dorsal humps or sharp spikes)."""
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            dx = (x + 0.5 - cx) / rx
            dy = (y + 0.5 - cy) / ry
            # Gentle ergonomic taper toward head/rump without flattening into a brick
            local_dy = dy / (1.0 - taper_front * max(0.0, dx) * 0.14)
            d = (abs(dx) ** 2.15) + (abs(local_dy) ** 2.05)
            if pinch > 0.0:
                d += pinch * 0.08 * math.sin((x - cx) * 0.85)
                if dy < 0.0:
                    d += pinch * 0.08 * (dx * dx)
            if d <= 1.0:
                mask[y][x] = True
    return mask


def render_body(
    img: Image.Image,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    top_col: tuple[int, int, int, int],
    mid_col: tuple[int, int, int, int],
    bot_col: tuple[int, int, int, int],
    hi_col: tuple[int, int, int, int],
    out_top: tuple[int, int, int, int],
    out_bot: tuple[int, int, int, int],
    crease_fn=None,
    gut_tint: bool = False,
    hi_offset: tuple[float, float] = (-0.08, -0.50),
    taper_front: float = 0.0,
    pinch: float = 0.0,
) -> None:
    """Shade plump translucent amber tardigrade torso with hue-shifted outline & wet sheen."""
    w, h = img.size
    mask = draw_body_mask(w, h, cx, cy, rx, ry, taper_front=taper_front, pinch=pinch)

    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            is_edge = (
                x == 0 or y == 0 or x == w - 1 or y == h - 1
                or not mask[y - 1][x] or not mask[y + 1][x]
                or not mask[y][x - 1] or not mask[y][x + 1]
            )
            nx = (x + 0.5 - cx) / rx
            ny = (y + 0.5 - cy) / ry
            if is_edge:
                put_px(img, x, y, out_top if ny < 0.25 else out_bot)
                continue

            # Curved spherical lighting gradient (eliminates flat horizontal stripes)
            ny_curved = ny + (nx * nx) * 0.20
            if ny_curved < -0.18:
                col = top_col
            elif ny_curved > 0.48:
                col = bot_col
            else:
                col = mid_col

            # Subtle translucent jelly interior tint
            if gut_tint:
                gx = (nx + 0.04) / 0.46
                gy = (ny - 0.14) / 0.34
                if gx * gx + gy * gy < 1.0:
                    col = C_RUST_GUT if ny_curved > 0.34 else C_AMBER_GUT

            # Glossy wet dorsal highlight (translucent gummy look)
            hx = (nx - hi_offset[0]) / 0.48
            hy = (ny - hi_offset[1]) / 0.22
            hd = hx * hx + hy * hy
            if hd < 0.52:
                col = hi_col
            elif hd < 1.0:
                col = top_col

            if crease_fn is not None and crease_fn(nx, ny, x, y):
                col = bot_col

            put_px(img, x, y, col)


def draw_chubby_side_paw(
    img: Image.Image,
    px: int,
    py: int,
    is_back: bool = False,
    tuck: float = 0.0,
) -> None:
    """Draw a chubby, rounded 3-4px wide tardigrade paw stub (never thin sticks!)."""
    if tuck >= 0.85:
        return
    fill_c = C_RUST if is_back else C_AMBER
    hi_c = C_AMBER if is_back else C_HONEY
    edge_c = C_OUT_BOT if is_back else C_OUT_TOP

    # Row 0 (embedded into lower belly contour)
    put_px(img, px - 1, py, edge_c)
    put_px(img, px, py, hi_c)
    put_px(img, px + 1, py, hi_c if not is_back else fill_c)
    put_px(img, px + 2, py, edge_c)

    if tuck < 0.48:
        # Row 1: rounded plump paw cushion
        put_px(img, px - 1, py + 1, C_OUT_BOT)
        put_px(img, px, py + 1, fill_c)
        put_px(img, px + 1, py + 1, fill_c)
        put_px(img, px + 2, py + 1, C_OUT_BOT)
        # Row 2: dark rounded bottom + 2px cream claw tip peeking right-down
        put_px(img, px, py + 2, C_OUT_BOT)
        put_px(img, px + 1, py + 2, C_CLAW)
        put_px(img, px + 2, py + 2, C_CLAW)
    else:
        put_px(img, px, py + 1, C_CLAW)
        put_px(img, px + 1, py + 1, C_CLAW)


def draw_side_paw_cluster(
    img: Image.Image,
    cx: float,
    cy: float,
    pose: str,
    phase: float,
    back: bool,
    tuck: float = 0.0,
) -> None:
    """Place 4 plump stubby legs (paired along the 4 body segments) under the belly."""
    base_xs = (-7.5, -3.0, 1.5, 6.0) if not back else (-8.5, -4.0, 0.5, 5.0)
    base_y = int(round(cy + (4.2 if back else 5.0) - tuck * 2.0))
    for i, ox in enumerate(base_xs):
        step_x = 0
        step_y = 0
        if pose == "crawl":
            s = math.sin(phase + i * 1.55 + (math.pi if back else 0.0))
            step_x = int(round(s * 1.1))
            step_y = -1 if s > 0.55 else 0
        elif pose == "swim":
            s = math.sin(phase + i * 1.2 + (0.9 if back else 0.0))
            step_x = int(round(s * 1.5))
            step_y = 0 if s >= 0 else 1
        elif pose == "idle" and i == 3 and not back:
            step_x = 1 if math.sin(phase) > 0.4 else 0
        px = int(round(cx + ox)) + step_x
        py = base_y + step_y
        draw_chubby_side_paw(img, px, py, is_back=back, tuck=tuck)


def draw_vertical_paws(
    img: Image.Image,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    pose: str,
    phase: float,
    front_face: bool,
) -> None:
    """Draw 4 pairs of chubby rounded paws splayed cleanly out from the tapered flanks."""
    offsets_y = (-6.2, -2.0, 2.2, 6.2)
    for i, oy in enumerate(offsets_y):
        swing_y = 0
        swing_x = 0
        if pose == "crawl":
            s = math.sin(phase + i * 1.5)
            swing_y = int(round(s * 1.1))
        elif pose == "swim":
            s = math.sin(phase + i * 1.2)
            swing_y = int(round(s * 1.1))
            swing_x = 1 if s > 0.35 else 0
        elif pose == "idle" and i == 3:
            swing_y = 1 if math.sin(phase) > 0.5 else 0

        is_rear_pair = (i < 2) if front_face else (i >= 2)
        body_c = C_RUST if is_rear_pair else C_AMBER
        hi_c = C_AMBER if is_rear_pair else C_HONEY
        out_c = C_OUT_BOT if is_rear_pair else C_OUT_TOP

        for side in (-1, 1):
            sy_off = oy + (swing_y if side == -1 else -swing_y)
            sy = int(round(cy + sy_off))
            dy_norm = min(0.94, abs(sy_off / ry))
            width_factor = max(0.36, (1.0 - (dy_norm ** 2.05)) ** (1.0 / 2.15))
            # Anchor inside exact super-ellipse flank
            ax = int(round(cx + side * (rx * width_factor - 1.0)))
            ox1 = ax + side
            ox2 = ax + side * (2 + swing_x)
            # 3x3 rounded plump paw stub
            put_px(img, ox1, sy - 1, out_c)
            put_px(img, ox2, sy - 1, out_c)
            put_px(img, ax, sy, body_c)
            put_px(img, ox1, sy, hi_c)
            put_px(img, ox2, sy, body_c)
            put_px(img, ox1, sy + 1, C_OUT_BOT)
            put_px(img, ox2, sy + 1, C_OUT_BOT)
            # Cream 2px claw tips angled gently forward/outward
            put_px(img, ox2 + side, sy, C_CLAW)
            put_px(img, ox2 + side, sy + 1, C_CLAW)


def draw_side_snout_and_eye(img: Image.Image, cx: float, cy: float, rx: float) -> tuple[int, int]:
    """Draw unmistakable rounded protruding tardigrade mouth ('ryjek') + cute 2x2 eye."""
    hx = int(round(cx + rx - 1.0))
    my = int(round(cy + 1.0))

    # Protruding rounded mouth tube (3px long x 5px tall ring with dark oral center)
    put_px(img, hx, my - 2, C_OUT_TOP)
    put_px(img, hx + 1, my - 2, C_OUT_TOP)
    put_px(img, hx, my - 1, C_HONEY)
    put_px(img, hx + 1, my - 1, C_AMBER)
    put_px(img, hx + 2, my - 1, C_OUT_TOP)

    put_px(img, hx, my, C_AMBER)
    put_px(img, hx + 1, my, C_OUT_BOT)   # Dark oral mouth opening
    put_px(img, hx + 2, my, C_OUT_BOT)   # Mouth recess tip

    put_px(img, hx, my + 1, C_RUST)
    put_px(img, hx + 1, my + 1, C_AMBER)
    put_px(img, hx + 2, my + 1, C_OUT_BOT)
    put_px(img, hx, my + 2, C_OUT_BOT)
    put_px(img, hx + 1, my + 2, C_OUT_BOT)

    # Cute 2x2 dark eye with 1px cream catchlight clearly above the snout
    ex = int(round(cx + rx - 3.5))
    ey = int(round(cy - 2.0))
    put_px(img, ex, ey, C_CLAW)
    put_px(img, ex + 1, ey, C_OUT_BOT)
    put_px(img, ex, ey + 1, C_OUT_BOT)
    put_px(img, ex + 1, ey + 1, C_OUT_BOT)

    return hx + 3, my


def draw_down_face(img: Image.Image, cx: float, cy: float, ry: float) -> tuple[int, int]:
    """Draw down-facing cute eyes + clearly visible rounded protruding mouth ('ryjek')."""
    ey = int(round(cy + 2.5))
    for side in (-1, 1):
        ex = int(round(cx + side * 3.2))
        x0 = ex - (1 if side == 1 else 0)
        put_px(img, x0, ey, C_CLAW)
        put_px(img, x0 + 1, ey, C_OUT_BOT)
        put_px(img, x0, ey + 1, C_OUT_BOT)
        put_px(img, x0 + 1, ey + 1, C_OUT_BOT)

    # Protruding rounded mouth nozzle extending forward from lower head edge
    mx = int(round(cx))
    my = int(round(cy + ry - 1.0))
    for dx, dy, col in (
        (-2, 0, C_OUT_TOP), (-1, 0, C_AMBER), (0, 0, C_RUST), (1, 0, C_AMBER), (2, 0, C_OUT_TOP),
        (-2, 1, C_OUT_BOT), (-1, 1, C_AMBER), (0, 1, C_OUT_BOT), (1, 1, C_AMBER), (2, 1, C_OUT_BOT),
        (-1, 2, C_OUT_BOT), (0, 2, C_OUT_BOT), (1, 2, C_OUT_BOT),
    ):
        put_px(img, mx + dx, my + dy, col)
    return mx, my + 3


def draw_stylets(img: Image.Image, sx: int, sy: int, direction: str, frame_idx: int) -> None:
    """Draw bright twin oral stylets during pierce frames 1 & 2."""
    if frame_idx not in (1, 2):
        return
    length = 6 if frame_idx == 1 else 4
    if direction == "side":
        for k in range(length):
            c = C_CLAW if k >= length - 3 else C_HONEY
            put_px(img, sx + k, sy - 1, c)
            put_px(img, sx + k, sy + 1, c)
        put_px(img, sx + length, sy - 1, C_CLAW)
        put_px(img, sx + length, sy + 1, C_CLAW)
    elif direction == "down":
        for k in range(length):
            c = C_CLAW if k >= length - 3 else C_HONEY
            put_px(img, sx - 1, sy + k, c)
            put_px(img, sx + 1, sy + k, c)
        put_px(img, sx - 1, sy + length, C_CLAW)
        put_px(img, sx + 1, sy + length, C_CLAW)
    else:
        for k in range(length):
            c = C_CLAW if k >= length - 3 else C_HONEY
            put_px(img, sx - 1, sy - k, c)
            put_px(img, sx + 1, sy - k, c)
        put_px(img, sx - 1, sy - length, C_CLAW)
        put_px(img, sx + 1, sy - length, C_CLAW)


def make_tardigrade_frame(direction: str, pose: str, frame_idx: int, total_frames: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    phase = (frame_idx / max(1, total_frames)) * math.tau
    bob_y = 0.0
    stretch_x = 0.0
    recoil_x = 0.0

    if pose == "idle":
        bob_y = 0.7 if frame_idx in (1, 2) else 0.0
    elif pose == "crawl":
        # 1px waddle bob + gentle stretch synced with chubby paw steps
        bob_y = math.sin(phase * 2.0) * 0.75
        stretch_x = 0.8 if frame_idx in (1, 4) else 0.0
    elif pose == "swim":
        bob_y = math.sin(phase) * 0.8
        stretch_x = 1.0 + 0.45 * math.sin(phase)
    elif pose == "pierce":
        recoil_x = -1.8 if frame_idx == 0 else (1.3 if frame_idx in (1, 2) else 0.0)

    if direction == "side":
        cx = 14.5 + recoil_x
        cy = 16.5 + bob_y
        rx = 10.8 + stretch_x * 0.5
        ry = 7.4 - (0.35 if pose == "swim" else 0.0)

        draw_side_paw_cluster(img, cx, cy, pose, phase, back=True)

        def side_crease(nx: float, ny: float, _x: int, _y: int) -> bool:
            if ny < -0.18 or ny > 0.34:
                return False
            curve = ny * 0.09
            for fx in (-0.42, -0.04, 0.34):
                if abs((nx - curve) - fx) < 0.044:
                    return True
            return False

        render_body(
            img, cx, cy, rx, ry,
            C_HONEY, C_AMBER, C_RUST, C_CLAW, C_OUT_TOP, C_OUT_BOT,
            crease_fn=side_crease, gut_tint=True, hi_offset=(0.04, -0.52), taper_front=0.35,
        )

        draw_side_paw_cluster(img, cx, cy, pose, phase, back=False)
        sx, sy = draw_side_snout_and_eye(img, cx, cy, rx)

        if pose == "pierce":
            draw_stylets(img, sx, sy, "side", frame_idx)

    elif direction == "down":
        cx = 16.0
        cy = 15.5 + bob_y - (1.4 if pose == "pierce" and frame_idx == 0 else (0.8 if pose == "pierce" and frame_idx in (1, 2) else 0.0))
        rx = 8.8 - (0.3 if pose == "swim" else 0.0)
        ry = 10.4 + stretch_x * 0.5

        draw_vertical_paws(img, cx, cy, rx, ry, pose, phase, front_face=True)

        def down_crease(nx: float, ny: float, _x: int, _y: int) -> bool:
            if abs(nx) > 0.58:
                return False
            arch = (nx * nx) * 0.08
            return abs((ny - arch) - (-0.18)) < 0.042 or abs((ny - arch) - 0.10) < 0.042

        render_body(
            img, cx, cy, rx, ry,
            C_HONEY, C_AMBER, C_RUST, C_CLAW, C_OUT_TOP, C_OUT_BOT,
            crease_fn=down_crease, gut_tint=True, hi_offset=(-0.06, -0.50),
        )

        mx, my = draw_down_face(img, cx, cy, ry)
        if pose == "pierce":
            draw_stylets(img, mx, my, "down", frame_idx)

    else:  # up
        cx = 16.0
        cy = 16.5 + bob_y + (1.4 if pose == "pierce" and frame_idx == 0 else (-0.8 if pose == "pierce" and frame_idx in (1, 2) else 0.0))
        rx = 8.8 - (0.3 if pose == "swim" else 0.0)
        ry = 10.4 + stretch_x * 0.5

        draw_vertical_paws(img, cx, cy, rx, ry, pose, phase, front_face=False)

        def up_crease(nx: float, ny: float, _x: int, _y: int) -> bool:
            if abs(nx) > 0.60:
                return False
            arch = -(nx * nx) * 0.08
            return abs((ny - arch) - (-0.22)) < 0.042 or abs((ny - arch) - 0.14) < 0.042

        render_body(
            img, cx, cy, rx, ry,
            C_HONEY, C_AMBER, C_RUST, C_CLAW, C_OUT_TOP, C_OUT_BOT,
            crease_fn=up_crease, gut_tint=True, hi_offset=(-0.06, -0.44),
        )

        if pose == "pierce":
            draw_stylets(img, int(cx), int(round(cy - ry - 1)), "up", frame_idx)

    return img


def make_curl_frame(frame_idx: int, total_frames: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    t = frame_idx / max(1, total_frames - 1)
    cx = 16.0
    cy = 17.5 + 1.2 * t
    rx = 10.6 * (1.0 - t) + 7.4 * t
    ry = 7.4 * (1.0 - t) + 6.9 * t

    top_c = blend_rgba(C_HONEY, C_AMBER, min(1.0, t * 1.1))
    mid_c = blend_rgba(C_AMBER, C_TUN_MID, t)
    bot_c = blend_rgba(C_RUST, C_TUN_DARK, t)
    hi_c = blend_rgba(C_CLAW, C_HONEY, t)

    draw_side_paw_cluster(img, cx, cy, "idle", 0.0, back=False, tuck=t * 1.3)

    def curl_crease(nx: float, ny: float, _x: int, _y: int) -> bool:
        if ny < -0.26 or ny > 0.45:
            return False
        curve = ny * 0.10
        return (
            abs((nx - curve) + 0.36) < 0.06
            or abs((nx - curve)) < 0.06
            or abs((nx - curve) - 0.36) < 0.06
        )

    render_body(
        img, cx, cy, rx, ry,
        top_c, mid_c, bot_c, hi_c, C_OUT_TOP, C_OUT_BOT,
        crease_fn=curl_crease, gut_tint=False, hi_offset=(-0.08, -0.48),
    )

    if frame_idx <= 1:
        ex = int(round(cx + rx - 3.2))
        ey = int(round(cy - 1.2))
        put_px(img, ex, ey, C_OUT_BOT)
        put_px(img, ex, ey + 1, C_OUT_BOT)
    return img


def make_tun_frame(frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))

    def tun_crease(nx: float, ny: float, _x: int, _y: int) -> bool:
        if ny < -0.26 or ny > 0.46:
            return False
        curve = math.sin(ny * 1.4) * 0.09
        return (
            abs((nx - curve) + 0.38) < 0.052
            or abs((nx - curve)) < 0.052
            or abs((nx - curve) - 0.38) < 0.052
        )

    hi_c = C_HONEY if frame_idx == 1 else C_AMBER
    render_body(
        img, 16.0, 18.5, 7.6, 7.0,
        C_AMBER, C_TUN_MID, C_TUN_DARK, hi_c, C_OUT_TOP, C_OUT_BOT,
        crease_fn=tun_crease, gut_tint=False, hi_offset=(-0.10, -0.46),
    )
    return img


def make_dehydrated_frame(frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    squish = frame_idx * 0.5
    cx = 16.0
    cy = 20.5 + squish * 0.4
    rx = 10.0 + squish * 0.25
    ry = 4.9 - squish * 0.25

    def dry_crease(nx: float, ny: float, _x: int, _y: int) -> bool:
        if ny < -0.25 or ny > 0.45:
            return False
        return abs(nx + 0.40) < 0.06 or abs(nx) < 0.06 or abs(nx - 0.40) < 0.06

    render_body(
        img, cx, cy, rx, ry,
        C_TUN_MID, C_TUN_DARK, C_OUT_TOP, C_TUN_MID, C_OUT_TOP, C_OUT_BOT,
        crease_fn=dry_crease, gut_tint=False, hi_offset=(0.0, -0.45), pinch=1.0,
    )
    for ox in (-5, 0, 5):
        put_px(img, int(cx + ox), int(cy + ry), C_OUT_BOT)
        put_px(img, int(cx + ox + 1), int(cy + ry), C_CLAW)
    put_px(img, int(cx + rx - 4), int(cy - 1), C_OUT_BOT)
    put_px(img, int(cx + rx - 3), int(cy), C_OUT_BOT)
    return img


def generate_auxiliary_sprites() -> None:
    # Soft feathered oval shadow (~22x9 px, dark warm-umber #201610, max alpha ~115)
    shadow = Image.new("RGBA", (22, 9), (0, 0, 0, 0))
    for y in range(9):
        for x in range(22):
            dx = (x + 0.5 - 11.0) / 10.2
            dy = (y + 0.5 - 4.5) / 4.0
            d = dx * dx + dy * dy
            if d < 1.0:
                alpha = int(round(115 * (1.0 - d) ** 0.75))
                shadow.putpixel((x, y), hex_rgba("#201610", alpha))
    shadow.save(os.path.join(SPR_PLAYER, "shadow.png"))

    # Soft translucent inner gut jelly glow (keeps upper wet sheen legible)
    gut = Image.new("RGBA", (13, 8), (0, 0, 0, 0))
    draw = ImageDraw.Draw(gut)
    draw.ellipse((1, 1, 11, 6), fill=(255, 255, 255, 110))
    draw.ellipse((3, 2, 9, 5), fill=(255, 255, 255, 185))
    gut.save(os.path.join(SPR_PLAYER, "gut_tint.png"))


def build_and_export_via_aseprite() -> None:
    animations = [
        ("idle_down", [make_tardigrade_frame("down", "idle", i, 4) for i in range(4)], 0.200),
        ("idle_up", [make_tardigrade_frame("up", "idle", i, 4) for i in range(4)], 0.200),
        ("idle_side", [make_tardigrade_frame("side", "idle", i, 4) for i in range(4)], 0.200),
        ("crawl_down", [make_tardigrade_frame("down", "crawl", i, 6) for i in range(6)], 0.125),
        ("crawl_up", [make_tardigrade_frame("up", "crawl", i, 6) for i in range(6)], 0.125),
        ("crawl_side", [make_tardigrade_frame("side", "crawl", i, 6) for i in range(6)], 0.125),
        ("swim_down", [make_tardigrade_frame("down", "swim", i, 4) for i in range(4)], 0.166),
        ("swim_up", [make_tardigrade_frame("up", "swim", i, 4) for i in range(4)], 0.166),
        ("swim_side", [make_tardigrade_frame("side", "swim", i, 4) for i in range(4)], 0.166),
        ("pierce_down", [make_tardigrade_frame("down", "pierce", i, 4) for i in range(4)], 0.083),
        ("pierce_up", [make_tardigrade_frame("up", "pierce", i, 4) for i in range(4)], 0.083),
        ("pierce_side", [make_tardigrade_frame("side", "pierce", i, 4) for i in range(4)], 0.083),
        ("curl_in", [make_curl_frame(i, 6) for i in range(6)], 0.250),
        ("tun_idle", [make_tun_frame(i) for i in range(2)], 0.500),
        ("dehydrated", [make_dehydrated_frame(i) for i in range(3)], 0.333),
    ]

    all_frames: list[Image.Image] = []
    tag_specs: list[tuple[str, int, int, float]] = []
    idx = 1
    for name, frames, dur_s in animations:
        start_f = idx
        all_frames.extend(frames)
        idx += len(frames)
        end_f = idx - 1
        tag_specs.append((name, start_f, end_f, dur_s))

    with tempfile.TemporaryDirectory() as tmpdir:
        master_sheet = os.path.join(tmpdir, "master_sheet.png")
        sheet = Image.new("RGBA", (32 * len(all_frames), 32), (0, 0, 0, 0))
        for i, fr in enumerate(all_frames):
            sheet.paste(fr, (i * 32, 0))
        sheet.save(master_sheet)

        lua_path = os.path.join(tmpdir, "build_tardigrade.lua")
        tag_lines = []
        for name, start_f, end_f, dur_s in tag_specs:
            tag_lines.append(
                f'do\n'
                f'  local t = spr:newTag({start_f}, {end_f})\n'
                f'  t.name = "{name}"\n'
                f'  for fi = {start_f}, {end_f} do spr.frames[fi].duration = {dur_s:.3f} end\n'
                f'end'
            )

        ase_fwd = ASE_PATH.replace("\\", "/")
        sheet_fwd = master_sheet.replace("\\", "/")
        lua_code = f'''
local img = Image{{ fromFile="{sheet_fwd}" }}
local total = {len(all_frames)}
local spr = Sprite(32, 32, ColorMode.RGB)
spr.layers[1].name = "Tardigrade"

for i = 1, total do
  local fr = i == 1 and spr.frames[1] or spr:newEmptyFrame(i)
  local cel_img = Image(32, 32, ColorMode.RGB)
  cel_img:drawImage(img, Point(-(i - 1) * 32, 0))
  spr:newCel(spr.layers[1], fr, cel_img, Point(0, 0))
end

{os.linesep.join(tag_lines)}

spr:saveAs("{ase_fwd}")
'''
        with open(lua_path, "w", encoding="utf-8") as f:
            f.write(lua_code)

        subprocess.run([ASEPRITE_EXE, "-b", "--script", lua_path], check=True)

    for name, start_f, end_f, _dur in tag_specs:
        out_png = os.path.join(SPR_PLAYER, f"{name}.png")
        subprocess.run(
            [ASEPRITE_EXE, "-b", "--frame-tag", name, ASE_PATH, "--sheet-type", "horizontal", "--sheet", out_png],
            check=True,
            stdout=subprocess.DEVNULL,
        )
        exp = Image.open(out_png).convert("RGBA")
        expected_w = (end_f - start_f + 1) * 32
        assert exp.size == (expected_w, 32), f"{name}: unexpected size {exp.size}, expected {(expected_w, 32)}"
        for r, g, b, a in exp.getdata():
            if a > 0 and r == 0 and g == 0 and b == 0:
                raise AssertionError(f"Pure #000000 pixel detected in {out_png}")

    print(f"Built {ASE_PATH} and exported {len(tag_specs)} tagged PNG strips cleanly.")


if __name__ == "__main__":
    generate_auxiliary_sprites()
    build_and_export_via_aseprite()
