"""Procedural pixel-art sprite, tileset, UI, and WAV audio generator for Project Tardigrade MVP.
Strictly follows docs/ART_BIBLE.md palette (no pure #000000).
"""
import math
import os
import random
import struct
import wave
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPR_PLAYER = os.path.join(ROOT, "assets", "sprites", "player")
SPR_TILES = os.path.join(ROOT, "assets", "sprites", "tiles")
SPR_PROPS = os.path.join(ROOT, "assets", "sprites", "props")
SPR_UI = os.path.join(ROOT, "assets", "sprites", "ui")
SPR_VFX = os.path.join(ROOT, "assets", "sprites", "vfx")
AUD_SFX = os.path.join(ROOT, "assets", "audio", "sfx")
AUD_AMB = os.path.join(ROOT, "assets", "audio", "ambience")

for d in (SPR_PLAYER, SPR_TILES, SPR_PROPS, SPR_UI, SPR_VFX, AUD_SFX, AUD_AMB):
    os.makedirs(d, exist_ok=True)


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# Art Bible & M2 Overhaul Palette (ZERO #000000)
C_CLAW = hex_rgba("#FFF0C2")
C_HONEY = hex_rgba("#F5BE62")
C_AMBER = hex_rgba("#DE8B35")
C_RUST = hex_rgba("#A64E22")
C_OUT_TOP = hex_rgba("#7A3B18")
C_OUT_BOT = hex_rgba("#421E12")
C_TUN_MID = hex_rgba("#B86628")
C_TUN_DARK = hex_rgba("#7D3D19")
C_GUT_OLIVE = hex_rgba("#7EA84E", 160)
C_GUT_GOLD = hex_rgba("#FFE36E", 180)

C_VOID_0 = hex_rgba("#0D1410")
C_VOID_1 = hex_rgba("#141F19")
C_PEAT_0 = hex_rgba("#241B15")
C_PEAT_1 = hex_rgba("#281F18")
C_PEAT_2 = hex_rgba("#2B211A")
C_PEAT_3 = hex_rgba("#2F241C")
C_EARTH_0 = hex_rgba("#241A13")
C_EARTH_1 = hex_rgba("#38281E")
C_EARTH_2 = hex_rgba("#4C382A")
C_MOSS_DEEP = hex_rgba("#172B1F")
C_MOSS_0 = hex_rgba("#1E3828")
C_MOSS_1 = hex_rgba("#254530")
C_MOSS_2 = hex_rgba("#3E6E42")
C_MOSS_3 = hex_rgba("#5C914F")
C_CANOPY_0 = hex_rgba("#6E9E47")
C_CANOPY_1 = hex_rgba("#9BC458")
C_CANOPY_2 = hex_rgba("#E0E296")
C_WATER_0 = hex_rgba("#1F5B6B")
C_WATER_1 = hex_rgba("#3F97A6")
C_WATER_2 = hex_rgba("#8EE0E8")
C_WATER_HI = hex_rgba("#C7F7FA")
C_LAMP_0 = hex_rgba("#FFB85C")
C_LAMP_1 = hex_rgba("#FFE4A8")

C_BARK_0 = hex_rgba("#2A1910")
C_BARK_1 = hex_rgba("#3A2417")
C_BARK_2 = hex_rgba("#4E3120")
C_BARK_3 = hex_rgba("#63412B")

C_WOOD_0 = hex_rgba("#24160E")
C_WOOD_1 = hex_rgba("#3D2518")
C_WOOD_2 = hex_rgba("#5E3B26")
C_WOOD_3 = hex_rgba("#82563A")
C_BRASS_0 = hex_rgba("#6E4E20")
C_BRASS_1 = hex_rgba("#A87C32")
C_BRASS_2 = hex_rgba("#DFB75B")
C_PARCH_0 = hex_rgba("#B89E72")
C_PARCH_1 = hex_rgba("#D6C198")
C_PARCH_2 = hex_rgba("#EBDCB9")
C_INK = hex_rgba("#291A12")


def put_px(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def fill_ellipse_shaded(
    img: Image.Image,
    cx: float,
    cy: float,
    rx: float,
    ry: float,
    top_col,
    mid_col,
    bot_col,
    hi_col,
    outline_top,
    outline_bot,
    folds_x=(),
    dehydrated: bool = False,
) -> None:
    """Draw a soft plump rounded tardigrade body without sharp dorsal humps."""
    w, h = img.size
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        for x in range(w):
            dx = (x + 0.5 - cx) / rx
            dy = (y + 0.5 - cy) / ry
            d = dx * dx + dy * dy
            if dehydrated:
                # Slightly pinched waist/wrinkles
                pinch = 0.08 * math.sin((x - cx) * 0.9)
                d += pinch
            if d <= 1.0:
                mask[y][x] = True

    for y in range(h):
        for x in range(w):
            if not mask[y][x]:
                continue
            is_edge = (
                x == 0 or y == 0 or x == w - 1 or y == h - 1
                or not mask[y - 1][x] or not mask[y + 1][x]
                or not mask[y][x - 1] or not mask[y][x + 1]
            )
            ny = (y + 0.5 - cy) / ry
            if is_edge:
                put_px(img, x, y, outline_top if ny < 0.25 else outline_bot)
            else:
                if ny < -0.35:
                    col = top_col
                elif ny > 0.42:
                    col = bot_col
                else:
                    col = mid_col
                # Wet specular highlight on upper-front back
                hx = (x + 0.5 - (cx - rx * 0.15)) / (rx * 0.45)
                hy = (y + 0.5 - (cy - ry * 0.48)) / (ry * 0.22)
                if hx * hx + hy * hy < 1.0 and not dehydrated:
                    col = hi_col
                # Subtle internal segment fold lines (no outer humps)
                for fx in folds_x:
                    if abs(x - fx) < 0.6 and -0.45 < ny < 0.35:
                        col = bot_col
                put_px(img, x, y, col)


def draw_paw(img: Image.Image, px: int, py: int, dx: int = 0, dy: int = 1, back: bool = False) -> None:
    """Draw a stubby rounded paw with 1-2 px cream claw tips."""
    body_c = C_RUST if back else C_AMBER
    out_c = C_OUT_BOT if back else C_OUT_TOP
    put_px(img, px - 1, py, out_c)
    put_px(img, px + 1, py, out_c)
    put_px(img, px, py, body_c)
    put_px(img, px, py + dy, body_c)
    put_px(img, px + dx, py + dy * 2, C_CLAW)
    if dy > 0:
        put_px(img, px - 1, py + dy, C_OUT_BOT)
        put_px(img, px + 1, py + dy, C_OUT_BOT)


def make_tardigrade_frame(direction: str, pose: str, frame_idx: int, total_frames: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    phase = (frame_idx / max(1, total_frames)) * math.tau
    waddle_y = int(round(math.sin(phase))) if pose in ("crawl", "swim") else (1 if pose == "idle" and frame_idx in (1, 2) else 0)
    stretch_x = 1 if (pose == "crawl" and frame_idx % 3 == 1) else (2 if pose == "swim" else 0)
    recoil_x = -2 if (pose == "pierce" and frame_idx == 0) else (1 if pose == "pierce" and frame_idx in (1, 2) else 0)

    if direction == "side":
        cx = 16.0 + recoil_x
        cy = 18.0 + waddle_y * 0.5
        rx = 10.5 + stretch_x * 0.5
        ry = 7.2 - (0.5 if pose == "swim" else 0.0)
        # Back paws
        for i, ox in enumerate((-7, -2, 3, 7)):
            swing = int(round(math.sin(phase + i * 1.4))) if pose in ("crawl", "swim") else 0
            draw_paw(img, int(cx + ox + swing), int(cy + 4), dx=1, dy=1, back=True)
        # Body
        fill_ellipse_shaded(
            img, cx, cy, rx, ry,
            C_HONEY, C_AMBER, C_RUST, C_CLAW, C_OUT_TOP, C_OUT_BOT,
            folds_x=(cx - 4, cx + 1, cx + 5),
        )
        # Front paws
        for i, ox in enumerate((-6, -1, 4, 8)):
            swing = int(round(math.cos(phase + i * 1.4))) if pose in ("crawl", "swim") else 0
            draw_paw(img, int(cx + ox + swing), int(cy + 5), dx=1, dy=1, back=False)
        # Rounded snout & beady eye
        put_px(img, int(cx + rx - 1), int(cy - 1), C_HONEY)
        put_px(img, int(cx + rx), int(cy), C_AMBER)
        put_px(img, int(cx + rx - 3), int(cy - 2), C_OUT_BOT)
        put_px(img, int(cx + rx - 3), int(cy - 1), C_OUT_BOT)
        put_px(img, int(cx + rx - 3), int(cy - 3), C_CLAW)
        # Pierce twin stylets
        if pose == "pierce" and frame_idx in (1, 2):
            sx = int(cx + rx + 1)
            sy = int(cy)
            length = 5 if frame_idx == 1 else 4
            for k in range(length):
                put_px(img, sx + k, sy - 1, C_CLAW)
                put_px(img, sx + k, sy + 1, C_CLAW)
            put_px(img, sx + length, sy - 1, C_HONEY)
            put_px(img, sx + length, sy + 1, C_HONEY)

    elif direction == "down":
        cx = 16.0
        cy = 17.5 + waddle_y * 0.5 - (1 if pose == "pierce" and frame_idx == 0 else 0)
        rx = 8.2
        ry = 9.5 + (0.6 if pose == "swim" else 0.0)
        # Side stubby paws (4 pairs visible symmetrically)
        for i, oy in enumerate((-5, -1, 3, 6)):
            swing = int(round(math.sin(phase + i * 1.3))) if pose in ("crawl", "swim") else 0
            draw_paw(img, int(cx - 7), int(cy + oy + swing), dx=-1, dy=1, back=(i > 1))
            draw_paw(img, int(cx + 7), int(cy + oy - swing), dx=1, dy=1, back=(i > 1))
        fill_ellipse_shaded(
            img, cx, cy, rx, ry,
            C_HONEY, C_AMBER, C_RUST, C_CLAW, C_OUT_TOP, C_OUT_BOT,
            folds_x=(),
        )
        # Soft horizontal belly fold hints
        for fx in range(int(cx - 4), int(cx + 5)):
            put_px(img, fx, int(cy - 1), C_RUST)
            put_px(img, fx, int(cy + 3), C_RUST)
        # Cute front face: two beady eyes + rounded snout
        put_px(img, int(cx - 3), int(cy + 3), C_OUT_BOT)
        put_px(img, int(cx - 3), int(cy + 4), C_OUT_BOT)
        put_px(img, int(cx - 3), int(cy + 2), C_CLAW)
        put_px(img, int(cx + 3), int(cy + 3), C_OUT_BOT)
        put_px(img, int(cx + 3), int(cy + 4), C_OUT_BOT)
        put_px(img, int(cx + 3), int(cy + 2), C_CLAW)
        put_px(img, int(cx), int(cy + 6), C_RUST)
        if pose == "pierce" and frame_idx in (1, 2):
            sy = int(cy + 8)
            length = 5 if frame_idx == 1 else 4
            for k in range(length):
                put_px(img, int(cx - 1), sy + k, C_CLAW)
                put_px(img, int(cx + 1), sy + k, C_CLAW)

    else:  # up
        cx = 16.0
        cy = 17.5 + waddle_y * 0.5 + (1 if pose == "pierce" and frame_idx == 0 else 0)
        rx = 8.2
        ry = 9.5 + (0.6 if pose == "swim" else 0.0)
        for i, oy in enumerate((-5, -1, 3, 6)):
            swing = int(round(math.sin(phase + i * 1.3))) if pose in ("crawl", "swim") else 0
            draw_paw(img, int(cx - 7), int(cy + oy + swing), dx=-1, dy=1, back=(i < 2))
            draw_paw(img, int(cx + 7), int(cy + oy - swing), dx=1, dy=1, back=(i < 2))
        fill_ellipse_shaded(
            img, cx, cy, rx, ry,
            C_HONEY, C_AMBER, C_RUST, C_CLAW, C_OUT_TOP, C_OUT_BOT,
            folds_x=(),
        )
        for fx in range(int(cx - 4), int(cx + 5)):
            put_px(img, fx, int(cy - 2), C_RUST)
            put_px(img, fx, int(cy + 2), C_RUST)
        if pose == "pierce" and frame_idx in (1, 2):
            sy = int(cy - 10)
            length = 4
            for k in range(length):
                put_px(img, int(cx - 1), sy - k, C_CLAW)
                put_px(img, int(cx + 1), sy - k, C_CLAW)
    return img


def make_curl_frame(frame_idx: int, total_frames: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    t = frame_idx / max(1, total_frames - 1)
    rx = 10.0 * (1.0 - t) + 7.2 * t
    ry = 7.2 * (1.0 - t) + 7.2 * t
    cy = 18.0 + 1.0 * t
    top_c = C_HONEY if t < 0.6 else C_TUN_MID
    mid_c = C_AMBER if t < 0.5 else C_TUN_MID
    bot_c = C_RUST if t < 0.5 else C_TUN_DARK
    if t < 0.7:
        for ox in (-5, 0, 5):
            draw_paw(img, int(16 + ox), int(cy + 4 - t * 2), dx=0, dy=1, back=False)
    fill_ellipse_shaded(
        img, 16.0, cy, rx, ry,
        top_c, mid_c, bot_c, C_HONEY, C_OUT_TOP, C_OUT_BOT,
        folds_x=(13, 16, 19),
    )
    return img


def make_tun_frame(frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    fill_ellipse_shaded(
        img, 16.0, 19.0, 7.2, 6.8,
        C_AMBER if frame_idx == 0 else C_HONEY,
        C_TUN_MID, C_TUN_DARK, C_HONEY, C_OUT_TOP, C_OUT_BOT,
        folds_x=(13, 16, 19),
    )
    return img


def make_dehydrated_frame(frame_idx: int) -> Image.Image:
    img = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    squish = frame_idx * 0.6
    fill_ellipse_shaded(
        img, 16.0, 21.0 + squish * 0.5, 9.5 + squish * 0.3, 4.8 - squish * 0.3,
        C_TUN_MID, C_TUN_DARK, C_OUT_TOP, C_TUN_MID, C_OUT_TOP, C_OUT_BOT,
        folds_x=(12, 16, 20), dehydrated=True,
    )
    put_px(img, 22, 20, C_OUT_BOT)
    put_px(img, 23, 21, C_OUT_BOT)
    return img


def save_strip(frames: list[Image.Image], path: str) -> None:
    if not frames:
        return
    w, h = frames[0].size
    sheet = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        sheet.paste(f, (i * w, 0))
    sheet.save(path)


def generate_player_sprites() -> None:
    for d in ("down", "up", "side"):
        save_strip([make_tardigrade_frame(d, "idle", i, 4) for i in range(4)], os.path.join(SPR_PLAYER, f"idle_{d}.png"))
        save_strip([make_tardigrade_frame(d, "crawl", i, 6) for i in range(6)], os.path.join(SPR_PLAYER, f"crawl_{d}.png"))
        save_strip([make_tardigrade_frame(d, "swim", i, 4) for i in range(4)], os.path.join(SPR_PLAYER, f"swim_{d}.png"))
        save_strip([make_tardigrade_frame(d, "pierce", i, 4) for i in range(4)], os.path.join(SPR_PLAYER, f"pierce_{d}.png"))

    save_strip([make_curl_frame(i, 6) for i in range(6)], os.path.join(SPR_PLAYER, "curl_in.png"))
    save_strip([make_tun_frame(i) for i in range(2)], os.path.join(SPR_PLAYER, "tun_idle.png"))
    save_strip([make_dehydrated_frame(i) for i in range(3)], os.path.join(SPR_PLAYER, "dehydrated.png"))

    # Shadow & Gut Tint
    shadow = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    draw = ImageDraw.Draw(shadow)
    draw.ellipse((1, 1, 14, 6), fill=hex_rgba("#24160E", 125))
    shadow.save(os.path.join(SPR_PLAYER, "shadow.png"))

    gut = Image.new("RGBA", (12, 8), (0, 0, 0, 0))
    draw = ImageDraw.Draw(gut)
    draw.ellipse((1, 1, 10, 6), fill=(255, 255, 255, 190))
    draw.ellipse((3, 2, 8, 5), fill=(255, 255, 255, 240))
    gut.save(os.path.join(SPR_PLAYER, "gut_tint.png"))


def generate_tileset() -> None:
    """128x48 tileset (8x3 tiles of 16x16 px).
    Row 0 (Seamless Floors - zero visible grid borders):
      (0,0) uniform dark peat A, (1,0) uniform dark peat B,
      (2,0) dark peat + rootlet, (3,0) dark peat + moss tuft, (4,0) dark peat + pebbles,
      (5,0) damp mossy earth, (6,0) canopy moss A, (7,0) canopy moss B
    Row 1 (3/4 Walls & Tops):
      (0,1) moss wall front A, (1,1) moss wall front B, (2,1) root wall front,
      (3,1) burrow root/bark wall front (NO orange bricks), (4,1) canopy leafy hedge front,
      (5,1) moss wall top cap A, (6,1) moss wall top cap B (roots), (7,1) canopy wall top cap
    Row 2 (Void, Overhangs & Dark Irregular Bark Burrow Floor):
      (0,2) deep void A, (1,2) overhang moss A, (2,2) overhang moss B, (3,2) overhang roots,
      (4,2) deep void B, (5,2) dark bark floor A, (6,2) dark bark floor B, (7,2) mossy-edge bark floor
    """
    rng = random.Random(77)
    img = Image.new("RGBA", (128, 48), (0, 0, 0, 0))

    def tile_box(tx: int, ty: int):
        return tx * 16, ty * 16

    def peat_noise(x: int, y: int, seed: int) -> tuple[int, int, int, int]:
        # Seamless 1-2 tone organic dark peat (#261D17 - #2F241C) with smooth border continuity
        v = ((x * 59 + y * 131 + seed * 41) ^ (x * y * 17 + seed * 13)) & 31
        if x in (0, 15) or y in (0, 15):
            # Keep perimeter within a quiet 2-tone band so adjacent tiles never reveal grid lines
            return C_PEAT_2 if (v & 3) == 0 else C_PEAT_1
        if v < 3:
            return C_PEAT_0
        if v < 19:
            return C_PEAT_1
        if v < 29:
            return C_PEAT_2
        return C_PEAT_3

    # (0,0) & (1,0): Quiet dark peat variants (75% floor)
    for tx, seed in ((0, 11), (1, 29)):
        ox, oy = tile_box(tx, ty=0)
        for y in range(16):
            for x in range(16):
                put_px(img, ox + x, oy + y, peat_noise(x, y, seed))

    # (2,0): Dark peat + subtle curving rootlet kept inside 2..13
    ox, oy = tile_box(2, 0)
    for y in range(16):
        for x in range(16):
            put_px(img, ox + x, oy + y, peat_noise(x, y, 43))
    for step, (rx, ry) in enumerate(((4, 6), (5, 6), (6, 7), (7, 7), (8, 8), (9, 8), (10, 7))):
        put_px(img, ox + rx, oy + ry, C_BARK_2 if step % 2 == 0 else C_BARK_1)
        put_px(img, ox + rx, oy + ry + 1, C_PEAT_0)

    # (3,0): Dark peat + small low moss tuft
    ox, oy = tile_box(3, 0)
    for y in range(16):
        for x in range(16):
            put_px(img, ox + x, oy + y, peat_noise(x, y, 61))
    for mx, my, mc in (
        (6, 9, C_MOSS_0), (7, 9, C_MOSS_1), (8, 9, C_MOSS_1), (9, 9, C_MOSS_0),
        (7, 8, C_MOSS_2), (8, 8, C_MOSS_2), (6, 10, C_PEAT_0), (9, 10, C_PEAT_0),
    ):
        put_px(img, ox + mx, oy + my, mc)

    # (4,0): Dark peat + tiny pebbles
    ox, oy = tile_box(4, 0)
    for y in range(16):
        for x in range(16):
            put_px(img, ox + x, oy + y, peat_noise(x, y, 83))
    for px, py in ((4, 5), (10, 10), (7, 11)):
        put_px(img, ox + px, oy + py, C_EARTH_2)
        put_px(img, ox + px + 1, oy + py, C_EARTH_1)
        put_px(img, ox + px, oy + py + 1, C_PEAT_0)

    # (5,0): Damp mossy earth transition
    ox, oy = tile_box(5, 0)
    for y in range(16):
        for x in range(16):
            v = ((x * 73 + y * 139) ^ (x * y * 19)) & 31
            if v < 8 and 1 < x < 14 and 1 < y < 14:
                c = C_MOSS_1 if v < 3 else C_MOSS_0
            else:
                c = peat_noise(x, y, 97)
            put_px(img, ox + x, oy + y, c)

    # (6,0) & (7,0): Sunlit Canopy lush moss (seamless, zero checkerboard)
    for tx, seed in ((6, 5), (7, 19)):
        ox, oy = tile_box(tx, 0)
        for y in range(16):
            for x in range(16):
                v = ((x * 67 + y * 113 + seed * 31) ^ (x * y * 23)) & 31
                if x in (0, 15) or y in (0, 15):
                    c = C_CANOPY_0 if (v & 3) else C_MOSS_3
                elif v < 5:
                    c = C_MOSS_3
                elif v < 24:
                    c = C_CANOPY_0
                else:
                    c = C_CANOPY_1
                put_px(img, ox + x, oy + y, c)

    # Row 1: 3/4 Mossy & Earth Front Walls (0,1), (1,1), (2,1)
    for tx in (0, 1, 2):
        ox, oy = tile_box(tx, 1)
        for x in range(16):
            overhang_h = 4 + int(round(1.6 * math.sin((x + tx * 4) * 0.62) + 0.6 * math.cos(x * 1.4)))
            for y in range(16):
                if y < overhang_h - 1:
                    c = C_MOSS_2 if (x + y + tx) % 3 == 0 else C_MOSS_1
                elif y == overhang_h - 1:
                    c = C_MOSS_0
                elif y == overhang_h:
                    c = C_PEAT_0
                elif y >= 14:
                    c = C_VOID_1 if y == 15 else C_EARTH_0
                else:
                    n = (x * 7 + y * 13 + tx * 5) % 11
                    c = C_EARTH_2 if n < 2 else (C_EARTH_0 if n > 8 else C_EARTH_1)
                put_px(img, ox + x, oy + y, c)

        # Curving dangling roots & trailing moss fringes
        roots = [
            [(2 + tx, 4), (3 + tx, 5), (3 + tx, 6), (2 + tx, 7), (2 + tx, 8), (3 + tx, 9)],
            [(10 - tx, 5), (11 - tx, 6), (11 - tx, 7), (12 - tx, 8), (12 - tx, 9), (11 - tx, 10)],
            [(7, 4), (7, 5), (8, 6), (8, 7), (9, 8)] if tx != 2 else [(6, 4), (5, 5), (5, 6), (4, 7), (4, 8), (5, 9)],
        ]
        for idx_r, path in enumerate(roots):
            col_main = C_BARK_2 if (tx == 2 or idx_r == 1) else C_MOSS_1
            col_hi = C_BARK_3 if (tx == 2 or idx_r == 1) else C_MOSS_2
            for step_i, (rx, ry) in enumerate(path):
                rx = rx % 16
                put_px(img, ox + rx, oy + ry, col_hi if step_i < 2 else col_main)
                if step_i % 2 == 1:
                    put_px(img, ox + min(15, rx + 1), oy + ry, C_EARTH_0)

    # (3,1): Organic Burrow Root-and-Dark-Bark Wall Front (ZERO orange bricks!)
    ox, oy = tile_box(3, 1)
    for x in range(16):
        eave_h = 3 + int(round(1.2 * math.sin(x * 0.7)))
        for y in range(16):
            if y < eave_h:
                c = C_MOSS_2 if (x + y) % 3 == 0 else C_MOSS_1
            elif y == eave_h:
                c = C_MOSS_DEEP
            elif y >= 14:
                c = C_VOID_1 if y == 15 else C_BARK_0
            else:
                # Organic curved vertical bark ridges + root knots (irregular widths)
                ridge = ((x + int(round(math.sin(y * 0.45)))) % 6)
                if ridge == 0:
                    c = C_BARK_0
                elif ridge == 1:
                    c = C_BARK_3 if (y % 4 != 0) else C_BARK_2
                elif ridge == 5:
                    c = C_BARK_1
                else:
                    c = C_BARK_2 if ((x * 3 + y) % 5 != 0) else C_BARK_1
            put_px(img, ox + x, oy + y, c)
    # Thick curving root bracing along middle-lower wall
    for x in range(16):
        ry = 11 + int(round(0.7 * math.sin(x * 0.5)))
        put_px(img, ox + x, oy + ry, C_BARK_3)
        put_px(img, ox + x, oy + ry + 1, C_BARK_0)

    # (4,1): Canopy scalloped sunlit leafy hedge front wall
    ox, oy = tile_box(4, 1)
    for y in range(16):
        for x in range(16):
            lobe = math.sin(x * 0.78) * 1.4 + math.cos(y * 0.9) * 1.1
            if y < 4 + lobe * 0.5:
                c = C_CANOPY_2 if (x + y) % 4 == 0 else C_CANOPY_1
            elif y < 11 + lobe * 0.6:
                c = C_CANOPY_0 if (x * 3 + y) % 4 != 0 else C_MOSS_3
            elif y < 14:
                c = C_MOSS_2 if (x + y) % 2 == 0 else C_MOSS_1
            else:
                c = C_MOSS_0
            put_px(img, ox + x, oy + y, c)

    # (5,1) & (6,1): Dense Tangled Dark Moss Wall Top Caps (#172B1F, #254530, #3E6E42)
    for tx, has_root in ((5, False), (6, True)):
        ox, oy = tile_box(tx, 1)
        for y in range(16):
            for x in range(16):
                n = ((x * 53 + y * 97 + tx * 29) ^ (x * y * 13)) & 31
                if n < 8:
                    c = C_MOSS_DEEP
                elif n < 24:
                    c = C_MOSS_1
                else:
                    c = C_MOSS_2
                put_px(img, ox + x, oy + y, c)
        if has_root:
            for step in range(16):
                ry = 7 + int(round(2.0 * math.sin(step * 0.45)))
                put_px(img, ox + step, oy + ry, C_BARK_1)
                put_px(img, ox + step, oy + ry + 1, C_BARK_2)

    # (7,1): Canopy wall top cap
    ox, oy = tile_box(7, 1)
    for y in range(16):
        for x in range(16):
            v = ((x * 43 + y * 89) ^ (x * y)) & 15
            put_px(img, ox + x, oy + y, C_CANOPY_1 if v > 12 else (C_MOSS_3 if v < 4 else C_CANOPY_0))

    # Row 2: Void (0,2), (4,2) in #0D1410 + subtle #141F19 deep earth/roots (NEVER flat black!)
    for tx, seed in ((0, 17), (4, 53)):
        ox, oy = tile_box(tx, 2)
        for y in range(16):
            for x in range(16):
                v = ((x * 61 + y * 107 + seed * 19) ^ (x * y * 7)) & 31
                c = C_VOID_1 if (v < 6 or (seed == 53 and abs((x - y)) < 2 and v < 14)) else C_VOID_0
                put_px(img, ox + x, oy + y, c)

    # Overhangs (1..3, 2) -> transparent bottom drapes rendered over top edges (Z-index +10)
    for tx in (1, 2, 3):
        ox, oy = tile_box(tx, 2)
        for x in range(16):
            if tx in (1, 2):
                scallop = 6 + int(round(2.5 * math.sin(x * 0.72 + tx * 1.4) + math.cos(x * 1.5)))
                for y in range(min(11, max(3, scallop))):
                    if y == scallop - 1:
                        c = C_MOSS_DEEP
                    elif y >= scallop - 3:
                        c = C_MOSS_2 if (x + tx) % 2 == 0 else C_MOSS_1
                    else:
                        c = C_MOSS_1 if (x + y) % 3 != 0 else C_MOSS_DEEP
                    put_px(img, ox + x, oy + y, c)
            else:
                shelf = 4 + int(round(1.5 * math.sin(x * 0.6)))
                for y in range(shelf):
                    put_px(img, ox + x, oy + y, C_BARK_1 if y < 2 else C_EARTH_0)
                if x in (3, 7, 12):
                    rlen = 7 + (x % 4)
                    for ry in range(shelf, rlen):
                        rx = (x + int(round(math.sin((ry - shelf) * 0.9)))) % 16
                        put_px(img, ox + rx, oy + ry, C_BARK_2 if ry < rlen - 1 else C_BARK_3)

    # (5,2), (6,2), (7,2): Dark Irregular Aged Bark Planks for Burrow Floor (#2A1910, #3A2417, #4E3120)
    for tx in (5, 6, 7):
        ox, oy = tile_box(tx, 2)
        for y in range(16):
            for x in range(16):
                wavy_seam = 7 + int(round(0.7 * math.sin((x + tx * 5) * 0.4)))
                vert_join = (x == 11 and y < wavy_seam and tx == 6) or (x == 4 and y >= wavy_seam and tx == 5)
                if y == wavy_seam or vert_join:
                    c = C_BARK_0
                elif y == wavy_seam + 1:
                    c = C_BARK_2
                else:
                    # Smooth flowing longitudinal bark grain (organic streaks, zero cobble blocks)
                    streak = ((x // 3 + y * 5 + tx * 3) % 11)
                    if streak == 0 and (y % 3 != 0):
                        c = C_BARK_0
                    elif streak in (3, 7) and (y % 2 == 0):
                        c = C_BARK_2
                    elif streak == 9 and ((x + tx) % 4 == 0):
                        c = C_BARK_3
                    else:
                        c = C_BARK_1
                if tx == 7:
                    # Mossy outer rim where burrow bark organically meets damp soil
                    dist_edge = min(x, 15 - x, y, 15 - y)
                    if dist_edge == 0 or (dist_edge == 1 and ((x + y) % 2 == 0)):
                        c = C_MOSS_1 if (x * 3 + y) % 3 else C_MOSS_2
                put_px(img, ox + x, oy + y, c)

    img.save(os.path.join(SPR_TILES, "tileset_3_4.png"))


def generate_props_and_ui() -> None:
    # CozyLamp (16x24) lit & unlit: dark bark stem, brass rings, glowing honey-mushroom shade
    for lit, name in ((True, "cozy_lamp.png"), (False, "cozy_lamp_off.png")):
        img = Image.new("RGBA", (16, 24), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle((4, 21, 11, 22), fill=C_BARK_0)
        d.rectangle((5, 20, 10, 21), fill=C_BARK_2)
        d.rectangle((6, 18, 9, 19), fill=C_BRASS_1)
        d.point((7, 18), fill=C_BRASS_2)
        d.rectangle((7, 12, 8, 18), fill=C_BARK_1)
        d.line((7, 12, 7, 17), fill=C_BARK_3)
        d.rectangle((6, 11, 9, 12), fill=C_BRASS_1)
        if lit:
            d.ellipse((5, 7, 10, 11), fill=C_LAMP_0)
            d.rectangle((6, 8, 9, 10), fill=C_LAMP_1)
            d.point((7, 9), fill=C_CLAW)
            d.point((8, 9), fill=C_CLAW)
        else:
            d.ellipse((5, 7, 10, 11), fill=C_BARK_2)
        d.pieslice((1, 1, 14, 11), 180, 360, fill=C_AMBER if lit else C_BARK_2, outline=C_OUT_TOP)
        for rx in (4, 8, 11):
            d.line((rx, 3, rx, 6), fill=C_HONEY if lit else C_BARK_3)
        d.line((2, 6, 13, 6), fill=C_LAMP_1 if lit else C_BARK_1)
        d.line((3, 5, 12, 5), fill=C_LAMP_0 if lit else C_BARK_2)
        img.save(os.path.join(SPR_PROPS, name))

    # Gnarled Timber/Root Beam (48x14) with brass straps & hanging moss wisps
    beam = Image.new("RGBA", (48, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(beam)
    d.rectangle((0, 2, 47, 10), fill=C_BARK_2, outline=C_BARK_0)
    d.line((1, 3, 46, 3), fill=C_BARK_3)
    d.line((1, 9, 46, 9), fill=C_BARK_1)
    for gx in range(3, 45, 7):
        d.line((gx, 5, gx + 3, 6), fill=C_BARK_1)
    for bx in (5, 22, 40):
        d.rectangle((bx, 2, bx + 2, 10), fill=C_BRASS_0)
        d.line((bx + 1, 3, bx + 1, 9), fill=C_BRASS_2)
        d.point((bx + 1, 4), fill=C_CLAW)
    for mx, mlen in ((12, 2), (13, 3), (33, 2), (34, 3)):
        d.line((mx, 10, mx, 10 + mlen), fill=C_MOSS_2)
    beam.save(os.path.join(SPR_PROPS, "timber_beam.png"))

    # Bark & Root Burrow Entrance Arch (32x24)
    arch = Image.new("RGBA", (32, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(arch)
    # Left & right gnarled root pillars curving into top branch lintel
    d.rounded_rectangle((1, 2, 30, 8), radius=3, fill=C_BARK_2, outline=C_BARK_0)
    d.line((3, 3, 28, 3), fill=C_BARK_3)
    d.rectangle((1, 6, 7, 22), fill=C_BARK_1, outline=C_BARK_0)
    d.line((3, 7, 3, 21), fill=C_BARK_3)
    d.rectangle((24, 6, 30, 22), fill=C_BARK_1, outline=C_BARK_0)
    d.line((28, 7, 28, 21), fill=C_BARK_3)
    # Trailing moss wisps hanging from lintel
    for mx, mh in ((8, 3), (12, 4), (17, 3), (22, 4)):
        d.line((mx, 8, mx, 8 + mh), fill=C_MOSS_2)
        d.point((mx, 8 + mh), fill=C_MOSS_1)
    arch.save(os.path.join(SPR_PROPS, "bark_arch.png"))

    # Carved Bark Shelf with glowing diatom jar, turquoise dew vial & seed pod (24x16)
    shelf = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(shelf)
    d.rectangle((4, 13, 6, 15), fill=C_BARK_0)
    d.rectangle((17, 13, 19, 15), fill=C_BARK_0)
    d.rectangle((1, 10, 22, 13), fill=C_BARK_2, outline=C_BARK_0)
    d.line((2, 11, 21, 11), fill=C_BARK_3)
    d.rectangle((3, 5, 7, 9), fill=C_WATER_1, outline=C_BRASS_0)
    d.line((4, 6, 4, 8), fill=C_WATER_2)
    d.rectangle((4, 3, 6, 4), fill=C_BARK_3)
    d.rectangle((10, 3, 14, 9), fill=C_LAMP_0, outline=C_BARK_0)
    d.rectangle((11, 5, 13, 8), fill=C_LAMP_1)
    d.point((12, 6), fill=C_CLAW)
    d.rectangle((11, 2, 13, 3), fill=C_BRASS_2)
    d.ellipse((16, 5, 20, 9), fill=C_MOSS_3, outline=C_MOSS_0)
    d.point((18, 6), fill=C_CANOPY_1)
    shelf.save(os.path.join(SPR_PROPS, "bark_shelf.png"))

    # Velvety tufted moss rug (32x20)
    rug = Image.new("RGBA", (32, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(rug)
    d.rounded_rectangle((1, 2, 30, 18), radius=6, fill=C_MOSS_1, outline=C_MOSS_DEEP)
    d.rounded_rectangle((3, 4, 28, 16), radius=5, fill=C_MOSS_2)
    d.rounded_rectangle((5, 6, 26, 14), radius=4, fill=C_MOSS_3)
    d.ellipse((11, 8, 20, 12), fill=C_CANOPY_0)
    for tx, ty in ((7, 7), (23, 8), (9, 13), (21, 12)):
        d.point((tx, ty), fill=C_CANOPY_1)
    rug.save(os.path.join(SPR_PROPS, "moss_rug.png"))

    # Hollowed seed-shell storage chest with brass clasp (20x16)
    chest = Image.new("RGBA", (20, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(chest)
    d.rounded_rectangle((2, 4, 17, 14), radius=3, fill=C_BARK_2, outline=C_BARK_0)
    d.rounded_rectangle((3, 4, 16, 8), radius=2, fill=C_BARK_3)
    d.line((3, 9, 16, 9), fill=C_BARK_0)
    d.rectangle((5, 5, 6, 13), fill=C_BRASS_0)
    d.rectangle((13, 5, 14, 13), fill=C_BRASS_0)
    d.rectangle((9, 8, 10, 10), fill=C_BRASS_2)
    chest.save(os.path.join(SPR_PROPS, "seed_chest.png"))

    # Seed-shell cups & corked diatom vials (18x14)
    jars = Image.new("RGBA", (18, 14), (0, 0, 0, 0))
    d = ImageDraw.Draw(jars)
    d.ellipse((2, 7, 8, 12), fill=C_BARK_2, outline=C_BARK_0)
    d.ellipse((3, 8, 7, 10), fill=C_AMBER)
    d.rectangle((9, 4, 14, 11), fill=C_WATER_1, outline=C_BRASS_0)
    d.line((10, 5, 10, 9), fill=C_WATER_2)
    d.rectangle((10, 2, 13, 3), fill=C_BARK_3)
    d.ellipse((13, 8, 16, 12), fill=C_MOSS_2, outline=C_MOSS_DEEP)
    jars.save(os.path.join(SPR_PROPS, "shell_jars.png"))

    # Grid-breaking organic floor/wall props
    # 1) Moss tuft / small fern clump (16x12)
    mtuft = Image.new("RGBA", (16, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(mtuft)
    d.ellipse((2, 5, 9, 10), fill=C_MOSS_1, outline=C_MOSS_DEEP)
    d.ellipse((6, 4, 13, 10), fill=C_MOSS_2, outline=C_MOSS_DEEP)
    d.ellipse((4, 3, 10, 8), fill=C_MOSS_3)
    d.point((6, 4), fill=C_CANOPY_0)
    d.point((9, 5), fill=C_CANOPY_0)
    mtuft.save(os.path.join(SPR_PROPS, "moss_tuft.png"))

    # 2) Hanging root cluster (16x20)
    hroot = Image.new("RGBA", (16, 20), (0, 0, 0, 0))
    for rx, rlen, thick in ((3, 12, True), (7, 16, True), (12, 10, False)):
        for ry in range(rlen):
            wx = rx + int(round(math.sin(ry * 0.45)))
            put_px(hroot, wx, ry, C_BARK_2 if ry < rlen - 2 else C_BARK_3)
            if thick and ry < rlen - 3:
                put_px(hroot, wx + 1, ry, C_BARK_0)
    hroot.save(os.path.join(SPR_PROPS, "hanging_roots.png"))

    # 3) Pebble & bark chip cluster (14x10)
    peb = Image.new("RGBA", (14, 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(peb)
    d.ellipse((2, 4, 6, 7), fill=C_EARTH_2, outline=C_EARTH_0)
    d.point((3, 5), fill=C_BARK_3)
    d.ellipse((7, 5, 11, 8), fill=C_EARTH_1, outline=C_EARTH_0)
    d.ellipse((5, 2, 8, 5), fill=C_BARK_2, outline=C_BARK_0)
    peb.save(os.path.join(SPR_PROPS, "pebble_cluster.png"))

    # 4) Decorative Glowing Mushrooms / Spores (16x16 teal #78E0A8 & amber #FFCE6E)
    for gname, cap_hi, cap_mid, cap_lo in (
        ("glow_mushroom_teal.png", hex_rgba("#D8FFF0"), hex_rgba("#78E0A8"), C_MOSS_2),
        ("glow_mushroom_amber.png", hex_rgba("#FFF2C2"), hex_rgba("#FFCE6E"), C_AMBER),
    ):
        gm = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        d = ImageDraw.Draw(gm)
        # Mossy base
        d.ellipse((3, 12, 12, 15), fill=C_MOSS_1, outline=C_MOSS_DEEP)
        # Main stem + small stem
        d.line((7, 9, 7, 13), fill=C_BARK_3)
        d.line((11, 10, 11, 13), fill=C_BARK_2)
        # Glowing mushroom caps
        d.pieslice((3, 4, 11, 10), 180, 360, fill=cap_mid, outline=cap_lo)
        d.line((5, 5, 9, 5), fill=cap_hi)
        d.point((6, 6), fill=cap_hi)
        d.pieslice((8, 7, 14, 11), 180, 360, fill=cap_mid, outline=cap_lo)
        d.point((11, 8), fill=cap_hi)
        gm.save(os.path.join(SPR_PROPS, gname))

    # SoftBarrier (2 frames of 32x24 -> 64x24)
    bar = Image.new("RGBA", (64, 24), (0, 0, 0, 0))
    for frame in range(2):
        ox = frame * 32
        d = ImageDraw.Draw(bar)
        d.rounded_rectangle((ox + 2, 4, ox + 29, 21), radius=4, fill=C_EARTH_2, outline=C_BARK_0)
        for y in range(6, 20, 3):
            d.line((ox + 4, y, ox + 27, y + (1 if frame == 0 else -2)), fill=C_BARK_3, width=1)
        if frame == 1:
            d.line((ox + 15, 4, ox + 17, 21), fill=C_VOID_0, width=2)
    bar.save(os.path.join(SPR_PROPS, "soft_barrier.png"))

    # PollenGrain (16x16)
    pollen = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(pollen)
    d.ellipse((4, 4, 11, 11), fill=C_GUT_GOLD[:3] + (255,), outline=C_AMBER)
    d.ellipse((6, 6, 9, 9), fill=C_CLAW)
    for sx, sy in ((7, 2), (7, 13), (2, 7), (13, 7)):
        put_px(pollen, sx, sy, C_CLAW)
    pollen.save(os.path.join(SPR_PROPS, "pollen_grain.png"))

    # AlgaeCluster (16x16)
    algae = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(algae)
    d.ellipse((3, 6, 9, 12), fill=C_MOSS_3, outline=C_MOSS_DEEP)
    d.ellipse((6, 4, 12, 11), fill=C_CANOPY_0, outline=C_MOSS_DEEP)
    d.ellipse((7, 6, 10, 9), fill=C_CANOPY_1)
    algae.save(os.path.join(SPR_PROPS, "algae_cluster.png"))

    # GrowSpot (3 frames x 24x16 = 72x16) -> organic damp earth basin rimmed with green moss
    gs = Image.new("RGBA", (72, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(gs)
    for f in range(3):
        ox = f * 24
        d.ellipse((ox + 1, 5, ox + 22, 14), fill=C_MOSS_1, outline=C_MOSS_DEEP)
        d.ellipse((ox + 3, 7, ox + 20, 13), fill=C_EARTH_1)
        d.ellipse((ox + 6, 8, ox + 17, 12), fill=C_PEAT_0)
        for mx, my in ((4, 7), (19, 8), (6, 12), (16, 12)):
            put_px(gs, ox + mx, my, C_MOSS_2)
        if f == 1:
            d.line((ox + 11, 10, ox + 11, 5), fill=C_MOSS_3)
            d.line((ox + 13, 10, ox + 13, 6), fill=C_MOSS_3)
            d.point((ox + 10, 5), fill=C_CANOPY_1)
            d.point((ox + 14, 6), fill=C_CANOPY_1)
        elif f == 2:
            d.ellipse((ox + 5, 3, ox + 18, 11), fill=C_MOSS_3, outline=C_MOSS_DEEP)
            d.ellipse((ox + 7, 4, ox + 15, 9), fill=C_CANOPY_1)
            d.ellipse((ox + 9, 5, ox + 13, 7), fill=C_WATER_HI)
    gs.save(os.path.join(SPR_PROPS, "grow_spot.png"))

    # ShelterMarker (24x24) -> mossy bark nest bed
    nest = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(nest)
    d.ellipse((2, 8, 21, 20), fill=C_BARK_2, outline=C_BARK_0)
    d.ellipse((4, 9, 19, 19), fill=C_MOSS_1)
    d.ellipse((6, 11, 17, 17), fill=C_MOSS_2)
    d.ellipse((9, 12, 14, 16), fill=C_CANOPY_0)
    nest.save(os.path.join(SPR_PROPS, "shelter_marker.png"))

    # StrataPassage (24x24) -> sunlit opening up through moss & roots
    pas = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(pas)
    d.ellipse((2, 4, 21, 21), fill=C_MOSS_DEEP, outline=C_BARK_3)
    d.ellipse((5, 7, 18, 18), fill=C_CANOPY_2)
    d.ellipse((8, 9, 15, 15), fill=C_CLAW)
    pas.save(os.path.join(SPR_PROPS, "strata_passage.png"))

    # Spore dust particle (3x3 soft warm white core for HDR Tint glow)
    sp = Image.new("RGBA", (3, 3), (0, 0, 0, 0))
    put_px(sp, 1, 1, (255, 255, 255, 255))
    put_px(sp, 0, 1, (255, 255, 255, 110))
    put_px(sp, 2, 1, (255, 255, 255, 110))
    put_px(sp, 1, 0, (255, 255, 255, 110))
    put_px(sp, 1, 2, (255, 255, 255, 110))
    sp.save(os.path.join(SPR_VFX, "spore_particle.png"))

    # UI: wood_panel_9patch (26x26 with 2px baked drop shadow on right & bottom)
    # Use patch_margin L6 / T6 / R8 / B8
    panel = Image.new("RGBA", (26, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(panel)
    # Soft dark drop shadow beneath panel (offset +2, +2)
    d.rectangle((2, 2, 25, 25), fill=hex_rgba("#120B07", 130))
    # Dark woodgrain frame + crisp beveled inner edge
    d.rectangle((0, 0, 23, 23), fill=C_WOOD_1, outline=C_WOOD_0)
    d.line((1, 1, 22, 1), fill=C_WOOD_3)
    d.line((1, 1, 1, 22), fill=C_WOOD_3)
    d.line((2, 22, 22, 22), fill=C_WOOD_0)
    d.line((22, 2, 22, 22), fill=C_WOOD_0)
    d.rectangle((2, 2, 21, 21), fill=C_WOOD_1, outline=C_WOOD_2)
    # Subtle woodgrain streaks inside center
    for gy in (7, 12, 17):
        d.line((5, gy, 18, gy), fill=C_WOOD_0 if gy == 12 else C_WOOD_2)
    # 2x2 brass rivets inside corners (keeps border crisp)
    for rx, ry in ((2, 2), (20, 2), (2, 20), (20, 20)):
        put_px(panel, rx, ry, C_BRASS_2)
        put_px(panel, rx + 1, ry, C_BRASS_1)
        put_px(panel, rx, ry + 1, C_BRASS_1)
        put_px(panel, rx + 1, ry + 1, C_BRASS_0)
    panel.save(os.path.join(SPR_UI, "wood_panel_9patch.png"))

    # Detailed Glass & Brass Hydration Vial (20x44) drawn OVER VialFill so glass shine overlays liquid!
    vf = Image.new("RGBA", (20, 44), (0, 0, 0, 0))
    d = ImageDraw.Draw(vf)
    # Brass stopper & neck collar
    d.rectangle((6, 1, 13, 4), fill=C_BARK_3, outline=C_WOOD_0)
    d.rectangle((4, 4, 15, 7), fill=C_BRASS_1, outline=C_BRASS_0)
    d.line((5, 5, 14, 5), fill=C_BRASS_2)
    # Glass tube side & bottom frame
    d.line((3, 8, 3, 38), fill=C_BRASS_2)
    d.line((16, 8, 16, 38), fill=C_BRASS_0)
    d.rectangle((4, 8, 15, 38), fill=hex_rgba("#122022", 75), outline=C_BRASS_0)
    # Bright crisp specular glass streak down the left edge + measurement ticks on right
    d.line((5, 9, 5, 37), fill=hex_rgba("#E0FAFC", 155))
    d.line((6, 10, 6, 20), fill=hex_rgba("#FFF0C2", 95))
    for ty in (15, 22, 29):
        d.line((13, ty, 14, ty), fill=C_BRASS_2)
    # Brass base cup
    d.rectangle((4, 39, 15, 42), fill=C_BRASS_1, outline=C_BRASS_0)
    d.line((5, 40, 14, 40), fill=C_BRASS_2)
    vf.save(os.path.join(SPR_UI, "vial_frame.png"))

    # Vial turquoise fluid (12x32)
    vfill = Image.new("RGBA", (12, 32), (0, 0, 0, 0))
    d = ImageDraw.Draw(vfill)
    d.rectangle((0, 0, 11, 31), fill=C_WATER_1)
    d.rectangle((8, 0, 11, 31), fill=C_WATER_0)
    d.line((1, 0, 1, 31), fill=C_WATER_2)
    d.rectangle((0, 0, 11, 1), fill=C_WATER_HI)
    vfill.save(os.path.join(SPR_UI, "vial_fill.png"))

    # Animated liquid meniscus crest (12x3)
    vmen = Image.new("RGBA", (12, 3), (0, 0, 0, 0))
    d = ImageDraw.Draw(vmen)
    d.line((0, 1, 11, 1), fill=C_WATER_2)
    d.line((1, 0, 9, 0), fill=C_WATER_HI)
    d.line((0, 2, 11, 2), fill=C_WATER_1)
    vmen.save(os.path.join(SPR_UI, "vial_meniscus.png"))

    # Compact brass Medallion frame (22x22)
    med = Image.new("RGBA", (22, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(med)
    d.ellipse((1, 1, 20, 20), fill=C_WOOD_1, outline=C_BRASS_1)
    d.ellipse((3, 3, 18, 18), fill=C_WOOD_0, outline=C_BRASS_2)
    med.save(os.path.join(SPR_UI, "medallion_frame.png"))

    # Hand-crafted 16x16 pixel weather icons
    wh = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(wh)
    d.polygon([(8, 2), (4, 8), (12, 8)], fill=C_WATER_1)
    d.ellipse((4, 6, 12, 13), fill=C_WATER_1, outline=C_WATER_2)
    d.line((6, 8, 6, 11), fill=C_WATER_HI)
    d.point((7, 7), fill=C_WATER_HI)
    wh.save(os.path.join(SPR_UI, "weather_humid.png"))

    wd = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(wd)
    d.ellipse((4, 4, 11, 11), fill=C_LAMP_0, outline=C_LAMP_1)
    d.rectangle((6, 6, 8, 8), fill=C_CLAW)
    for rx, ry in ((8, 1), (8, 14), (1, 8), (14, 8), (3, 3), (12, 3), (3, 12), (12, 12)):
        put_px(wd, rx, ry, C_LAMP_1)
    wd.save(os.path.join(SPR_UI, "weather_drying.png"))

    wdr = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(wdr)
    d.ellipse((4, 2, 11, 9), fill=C_RUST, outline=C_LAMP_0)
    d.point((6, 4), fill=C_HONEY)
    d.line((2, 11, 13, 11), fill=C_HONEY)
    d.line((4, 13, 14, 13), fill=C_AMBER)
    d.line((3, 14, 9, 14), fill=C_RUST)
    wdr.save(os.path.join(SPR_UI, "weather_drought.png"))

    # Crisp 10x10 inventory icons & sense arrow
    algae_ic = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(algae_ic)
    d.ellipse((1, 3, 6, 8), fill=C_MOSS_3, outline=C_MOSS_DEEP)
    d.ellipse((4, 1, 8, 6), fill=C_CANOPY_0, outline=C_MOSS_DEEP)
    d.point((5, 3), fill=C_CANOPY_1)
    algae_ic.save(os.path.join(SPR_UI, "icon_algae.png"))

    pollen_ic = Image.new("RGBA", (10, 10), (0, 0, 0, 0))
    d = ImageDraw.Draw(pollen_ic)
    d.ellipse((2, 2, 7, 7), fill=C_LAMP_1, outline=C_AMBER)
    d.point((4, 4), fill=C_CLAW)
    for sx, sy in ((4, 1), (4, 8), (1, 4), (8, 4)):
        put_px(pollen_ic, sx, sy, C_HONEY)
    pollen_ic.save(os.path.join(SPR_UI, "icon_pollen.png"))

    arrow = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(arrow)
    d.polygon([(14, 8), (6, 3), (8, 8), (6, 13)], fill=C_LAMP_1, outline=C_OUT_TOP)
    arrow.save(os.path.join(SPR_UI, "sense_arrow.png"))


def write_wav(path: str, samples: list[float], sample_rate: int = 22050) -> None:
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sample_rate)
        frames = bytearray()
        for s in samples:
            clamped = max(-1.0, min(1.0, s))
            frames.extend(struct.pack("<h", int(clamped * 32767)))
        wf.writeframes(bytes(frames))


def generate_audio() -> None:
    sr = 22050
    rng = random.Random(101)

    # Moss ambience (4s seamless gentle organic hum)
    dur = 4.0
    n = int(sr * dur)
    prev = 0.0
    amb = []
    for i in range(n):
        t = i / sr
        noise = (rng.random() * 2.0 - 1.0) * 0.25
        prev = prev * 0.96 + noise * 0.04
        drone = 0.04 * math.sin(math.tau * 92.0 * t) + 0.025 * math.sin(math.tau * 138.0 * t)
        amb.append(prev + drone)
    write_wav(os.path.join(AUD_AMB, "moss_ambience.wav"), amb, sr)

    # Drought wind (4s airy modulated band-limited noise)
    prev = 0.0
    wind = []
    for i in range(n):
        t = i / sr
        sway = 0.5 + 0.5 * math.sin(math.tau * 0.5 * t)
        noise = (rng.random() * 2.0 - 1.0) * (0.25 + 0.35 * sway)
        prev = prev * 0.88 + noise * 0.12
        wind.append(prev)
    write_wav(os.path.join(AUD_AMB, "drought_wind.wav"), wind, sr)

    # Soft footstep
    step = [math.sin(math.tau * (160 - 60 * (i / 1400)) * (i / sr)) * math.exp(-i / 320.0) * 0.35 for i in range(1400)]
    write_wav(os.path.join(AUD_SFX, "step_soft.wav"), step, sr)

    # Water splash
    splash = []
    prev = 0.0
    for i in range(4400):
        t = i / sr
        env = math.exp(-i / 1100.0)
        tone = math.sin(math.tau * (420 + 280 * (i / 4400)) * t) * 0.3
        prev = prev * 0.7 + (rng.random() * 2.0 - 1.0) * 0.3
        splash.append((tone + prev * 0.5) * env)
    write_wav(os.path.join(AUD_SFX, "water_splash.wav"), splash, sr)

    # Surface tension pop
    pop = [math.sin(math.tau * (260 + 500 * (i / 2200)) * (i / sr)) * math.exp(-i / 450.0) * 0.45 for i in range(2200)]
    write_wav(os.path.join(AUD_SFX, "surface_tension.wav"), pop, sr)

    # Pierce stylet snap
    pierce = [math.sin(math.tau * (780 - 420 * (i / 2000)) * (i / sr)) * math.exp(-i / 380.0) * 0.45 for i in range(2000)]
    write_wav(os.path.join(AUD_SFX, "pierce.wav"), pierce, sr)

    # Curl sound
    curl = [math.sin(math.tau * (200 + 90 * math.sin(i / 400.0)) * (i / sr)) * math.exp(-i / 1800.0) * 0.35 for i in range(3600)]
    write_wav(os.path.join(AUD_SFX, "curl.wav"), curl, sr)

    # Pickup chime
    pickup = [
        (math.sin(math.tau * 523.25 * (i / sr)) + 0.6 * math.sin(math.tau * 784.0 * (i / sr))) * math.exp(-i / 1400.0) * 0.3
        for i in range(3500)
    ]
    write_wav(os.path.join(AUD_SFX, "pickup.wav"), pickup, sr)

    # Barrier break
    bbreak = []
    for i in range(5500):
        env = math.exp(-i / 1400.0)
        crumble = (rng.random() * 2.0 - 1.0) * 0.5 + math.sin(math.tau * 110 * (i / sr)) * 0.35
        bbreak.append(crumble * env)
    write_wav(os.path.join(AUD_SFX, "barrier_break.wav"), bbreak, sr)

    # Sense pulse
    sense = [
        math.sin(math.tau * 440.0 * (i / sr)) * math.sin(math.pi * (i / 6600.0)) * 0.35
        for i in range(6600)
    ]
    write_wav(os.path.join(AUD_SFX, "sense_pulse.wav"), sense, sr)


if __name__ == "__main__":
    generate_tileset()
    generate_props_and_ui()
    generate_audio()
    print("Generated tileset, props, UI assets, and WAV audio (player sprites managed by build_tardigrade_aseprite.py).")
