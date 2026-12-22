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
SPR_PROMPTS = os.path.join(SPR_UI, "prompts")
SPR_VFX = os.path.join(ROOT, "assets", "sprites", "vfx")
AUD_SFX = os.path.join(ROOT, "assets", "audio", "sfx")
AUD_AMB = os.path.join(ROOT, "assets", "audio", "ambience")

for d in (SPR_PLAYER, SPR_TILES, SPR_PROPS, SPR_UI, SPR_PROMPTS, SPR_VFX, AUD_SFX, AUD_AMB):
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




def generate_player_sprites() -> None:
    """Only the blob shadow; the tardigrade is drawn by assets/shaders/tardigrade_body.gdshader."""
    shadow = Image.new("RGBA", (16, 8), (0, 0, 0, 0))
    draw = ImageDraw.Draw(shadow)
    draw.ellipse((1, 1, 14, 6), fill=hex_rgba("#24160E", 125))
    shadow.save(os.path.join(SPR_PLAYER, "shadow.png"))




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

    # 4) Swiecaca grzybnia (zamiast grzybkow) -> tools/generators/build_glow_mycelium.py

    # SoftBarrier (2 frames of 24x32 -> 48x32): organic tangled rhizoid & peat plug
    # Frame 0 = dense jagged root tangle, Frame 1 = cracked/loosened with clear center gaps.
    bar = Image.new("RGBA", (48, 32), (0, 0, 0, 0))
    rng_bar = random.Random(42)
    for frame in range(2):
        ox = frame * 24
        d = ImageDraw.Draw(bar)
        # Irregular peat clumps (no rectangular frame or horizontal planks)
        clumps_f0 = [
            (7, 10, 4, 3, C_EARTH_1),
            (13, 14, 5, 4, C_EARTH_2),
            (9, 21, 5, 3, C_PEAT_1),
            (14, 24, 4, 3, C_EARTH_0),
            (11, 7, 3, 2, C_EARTH_1),
            (6, 17, 3, 3, C_PEAT_1),
            (17, 19, 3, 3, C_EARTH_2),
            (10, 15, 4, 3, C_OUT_BOT),
        ]
        clumps_f1 = [
            (5, 9, 3, 3, C_EARTH_1),
            (6, 21, 3, 3, C_PEAT_1),
            (17, 12, 3, 3, C_EARTH_2),
            (16, 23, 3, 3, C_EARTH_0),
            (5, 15, 2, 2, C_EARTH_2),
            (18, 17, 2, 2, C_PEAT_1),
        ]
        for cx, cy, rx, ry, col in (clumps_f0 if frame == 0 else clumps_f1):
            d.ellipse((ox + cx - rx, cy - ry, ox + cx + rx, cy + ry), fill=col)

        # Jagged vertical/diagonal reddish-brown rhizoid strands
        strands = [
            # (start_x, start_y, end_x, end_y, amp, freq, phase, color, thick)
            (5, 1, 7, 31, 1.8, 0.28, 0.4, C_BARK_0, True),
            (8, 0, 11, 30, 2.2, 0.24, 1.7, C_RUST, True),
            (12, 2, 9, 31, 2.0, 0.31, 2.8, C_OUT_TOP, True),
            (15, 0, 14, 31, 1.9, 0.26, 0.9, C_BARK_2, True),
            (18, 2, 16, 30, 1.6, 0.29, 3.5, C_OUT_BOT, False),
            (4, 5, 18, 25, 1.2, 0.22, 1.1, C_BARK_3, False),
            (19, 4, 6, 27, 1.4, 0.25, 2.2, C_RUST, False),
            (9, 2, 17, 19, 1.1, 0.35, 0.2, C_BARK_1, False),
            (16, 11, 5, 28, 1.2, 0.33, 4.1, C_OUT_TOP, False),
        ]
        for sx, sy, ex, ey, amp, freq, phase, col, thick in strands:
            steps = max(abs(ey - sy), abs(ex - sx)) + 1
            for s in range(steps):
                t = s / max(1, steps - 1)
                px = int(round(sx + (ex - sx) * t + math.sin(s * freq + phase) * amp))
                py = int(round(sy + (ey - sy) * t))
                if frame == 1:
                    # Leave cracked open gap down the middle
                    if 9 <= px <= 14 and 5 <= py <= 26:
                        continue
                    # Fray a few outer pixels for broken look
                    if abs(px - 11.5) < 3.5 and rng_bar.random() < 0.35:
                        continue
                if 1 <= px <= 22 and 0 <= py <= 31:
                    put_px(bar, ox + px, py, col)
                    if thick and px + 1 <= 22:
                        hl = C_BARK_3 if col in (C_BARK_2, C_RUST, C_OUT_TOP) else C_BARK_1
                        put_px(bar, ox + px + 1, py, hl)

        # Small ragged moss flecks near top and bottom roots
        flecks = [(6, 3), (11, 2), (16, 4), (7, 28), (13, 29), (17, 27)]
        for fx, fy in flecks:
            if frame == 1 and 9 <= fx <= 14:
                continue
            put_px(bar, ox + fx, fy, C_MOSS_2)
            put_px(bar, ox + fx + 1, fy + (1 if fy < 16 else -1), C_MOSS_3)

        # Extra jagged broken tendrils protruding into center gap on Frame 1
        if frame == 1:
            for y_t in (7, 13, 19, 24):
                put_px(bar, ox + 8, y_t, C_RUST)
                put_px(bar, ox + 9, y_t + (1 if y_t % 2 == 0 else -1), C_BARK_3)
                put_px(bar, ox + 15, y_t + 1, C_OUT_TOP)
                put_px(bar, ox + 14, y_t, C_BARK_2)
    bar.save(os.path.join(SPR_PROPS, "soft_barrier.png"))

    # PollenGrain (16x16)
    pollen = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(pollen)
    d.ellipse((4, 4, 11, 11), fill=C_GUT_GOLD[:3] + (255,), outline=C_AMBER)
    d.ellipse((6, 6, 9, 9), fill=C_CLAW)
    for sx, sy in ((7, 2), (7, 13), (2, 7), (13, 7)):
        put_px(pollen, sx, sy, C_CLAW)
    pollen.save(os.path.join(SPR_PROPS, "pollen_grain.png"))

    # AlgaeCluster (16x16) -> side-view tuft of wet emerald algae fronds rooted at y=14..15
    c_alg_mid = hex_rgba("#68B84E")
    c_alg_hi = hex_rgba("#A8E070")
    algae = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(algae)
    d.line((4, 15, 11, 15), fill=C_MOSS_DEEP)
    d.line((5, 14, 4, 9), fill=C_MOSS_DEEP)
    d.line((6, 14, 5, 8), fill=c_alg_mid)
    d.point((4, 8), fill=c_alg_hi)
    d.line((8, 14, 8, 5), fill=C_MOSS_DEEP)
    d.line((9, 14, 9, 6), fill=c_alg_mid)
    d.rectangle((7, 5, 9, 7), fill=c_alg_mid, outline=C_MOSS_DEEP)
    d.line((11, 14, 12, 9), fill=C_MOSS_DEEP)
    d.line((10, 14, 11, 8), fill=c_alg_mid)
    d.point((12, 8), fill=c_alg_hi)
    d.rectangle((5, 12, 10, 14), fill=C_MOSS_1, outline=C_MOSS_DEEP)
    d.line((6, 12, 9, 12), fill=c_alg_mid)
    # Wet emerald glossy tips to stand out against dark cave peat
    put_px(algae, 8, 4, c_alg_hi)
    put_px(algae, 8, 5, c_alg_hi)
    put_px(algae, 9, 5, c_alg_mid)
    put_px(algae, 5, 8, c_alg_hi)
    put_px(algae, 5, 9, c_alg_mid)
    put_px(algae, 11, 8, c_alg_hi)
    put_px(algae, 11, 9, c_alg_mid)
    put_px(algae, 7, 10, c_alg_mid)
    put_px(algae, 9, 10, c_alg_hi)
    put_px(algae, 6, 11, c_alg_mid)
    algae.save(os.path.join(SPR_PROPS, "algae_cluster.png"))

    # GrowSpot (3 frames x 24x16 = 72x16) -> side-view damp peat mound grounded at y=15
    gs = Image.new("RGBA", (72, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(gs)
    for f in range(3):
        ox = f * 24
        # Grounded side-view peat mound (y=12..15)
        d.polygon([(ox + 3, 15), (ox + 6, 12), (ox + 17, 12), (ox + 20, 15)], fill=C_EARTH_1, outline=C_PEAT_0)
        d.line((ox + 7, 12, ox + 16, 12), fill=C_MOSS_1)
        d.line((ox + 4, 15, ox + 19, 15), fill=C_PEAT_0)
        put_px(gs, ox + 8, 13, C_MOSS_DEEP)
        put_px(gs, ox + 15, 13, C_MOSS_DEEP)
        if f == 0:
            # Tiny side-view moss blades
            d.line((ox + 8, 12, ox + 7, 10), fill=C_MOSS_2)
            d.line((ox + 15, 12, ox + 16, 10), fill=C_MOSS_2)
            put_px(gs, ox + 11, 11, C_MOSS_3)
        elif f == 1:
            # 3 slender vertical green algae shoots (y=6..13)
            d.line((ox + 8, 12, ox + 7, 8), fill=C_MOSS_3)
            d.point((ox + 6, 7), fill=C_CANOPY_1)
            d.line((ox + 12, 12, ox + 12, 6), fill=C_CANOPY_0)
            d.point((ox + 12, 5), fill=C_CANOPY_1)
            d.line((ox + 15, 12, ox + 16, 8), fill=C_MOSS_3)
            d.point((ox + 17, 7), fill=C_CANOPY_0)
        elif f == 2:
            # Lush side-view algae tuft (y=4..14) with bright turquoise dewdrop at crown
            d.polygon([(ox + 5, 13), (ox + 6, 7), (ox + 11, 5), (ox + 17, 7), (ox + 18, 13)], fill=C_MOSS_3, outline=C_MOSS_DEEP)
            d.polygon([(ox + 7, 12), (ox + 8, 7), (ox + 12, 6), (ox + 15, 8), (ox + 16, 12)], fill=C_CANOPY_0)
            d.line((ox + 6, 12, ox + 4, 8), fill=C_MOSS_2)
            d.line((ox + 17, 12, ox + 19, 8), fill=C_MOSS_2)
            # Crown dewdrop
            d.ellipse((ox + 9, 2, ox + 14, 7), fill=C_WATER_2, outline=C_WATER_0)
            put_px(gs, ox + 10, 3, C_WATER_HI)
            put_px(gs, ox + 11, 3, C_WATER_HI)
    gs.save(os.path.join(SPR_PROPS, "grow_spot.png"))

    # ShelterMarker (24x16) -> side-view mossy root/leaf cushion & amber-flecked lichen nest hugging y=9..15
    nest = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
    d = ImageDraw.Draw(nest)
    d.polygon([(2, 15), (4, 11), (8, 9), (15, 9), (19, 11), (21, 15)], fill=C_BARK_2, outline=C_BARK_0)
    d.line((3, 15, 20, 15), fill=C_BARK_0)
    # Soft moss cushion layer along top
    d.polygon([(4, 13), (6, 10), (10, 8), (14, 8), (17, 10), (19, 13)], fill=C_MOSS_1, outline=C_MOSS_DEEP)
    d.line((7, 10, 16, 10), fill=C_MOSS_2)
    d.line((9, 9, 14, 9), fill=C_CANOPY_0)
    # Warm amber-flecked lichen tufts on side profile
    for lx, ly in ((6, 12), (10, 11), (13, 12), (16, 11)):
        put_px(nest, lx, ly, C_AMBER)
    for lx, ly in ((5, 11), (12, 9), (18, 12)):
        put_px(nest, lx, ly, C_MOSS_3)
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

    generate_prompt_icons()


def generate_prompt_icons() -> None:
    """Generate 12 crisp 9x9 pixel-art button prompt icons (PS, Xbox, Keyboard)."""
    c_bg_dark = hex_rgba("#241E22")
    c_rim_dark = hex_rgba("#4E454A")
    c_border = hex_rgba("#291A12")
    c_white = hex_rgba("#F5EFE0")

    def make_ps_badge() -> Image.Image:
        img = Image.new("RGBA", (9, 9), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((0, 0, 8, 8), fill=c_bg_dark, outline=c_border)
        d.arc((1, 1, 7, 7), 180, 320, fill=c_rim_dark)
        return img

    # PlayStation icons
    ps_cross = make_ps_badge()
    c_ps_blue = hex_rgba("#5DA8FF")
    for p in ((2, 2), (3, 3), (4, 4), (5, 5), (6, 6), (6, 2), (5, 3), (3, 5), (2, 6)):
        put_px(ps_cross, p[0], p[1], c_ps_blue)
    ps_cross.save(os.path.join(SPR_PROMPTS, "ps_cross.png"))

    ps_circle = make_ps_badge()
    c_ps_red = hex_rgba("#F25C66")
    for p in ((3, 2), (4, 2), (5, 2), (6, 3), (6, 4), (6, 5), (5, 6), (4, 6), (3, 6), (2, 5), (2, 4), (2, 3)):
        put_px(ps_circle, p[0], p[1], c_ps_red)
    ps_circle.save(os.path.join(SPR_PROMPTS, "ps_circle.png"))

    ps_square = make_ps_badge()
    c_ps_pink = hex_rgba("#F086C0")
    for x in range(2, 7):
        put_px(ps_square, x, 2, c_ps_pink)
        put_px(ps_square, x, 6, c_ps_pink)
    for y in range(2, 7):
        put_px(ps_square, 2, y, c_ps_pink)
        put_px(ps_square, 6, y, c_ps_pink)
    ps_square.save(os.path.join(SPR_PROMPTS, "ps_square.png"))

    ps_tri = make_ps_badge()
    c_ps_green = hex_rgba("#5AD198")
    for p in ((4, 2), (3, 3), (5, 3), (3, 4), (5, 4), (2, 5), (6, 5), (2, 6), (3, 6), (4, 6), (5, 6), (6, 6)):
        put_px(ps_tri, p[0], p[1], c_ps_green)
    ps_tri.save(os.path.join(SPR_PROMPTS, "ps_triangle.png"))

    def make_xb_button(fill_col: tuple[int, int, int, int], letter_pts: list[tuple[int, int]]) -> Image.Image:
        img = Image.new("RGBA", (9, 9), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.ellipse((0, 0, 8, 8), fill=fill_col, outline=c_border)
        for p in letter_pts:
            put_px(img, p[0], p[1], c_white)
        return img

    # Xbox icons
    make_xb_button(
        hex_rgba("#469E4B"),
        [(4, 2), (3, 3), (5, 3), (3, 4), (4, 4), (5, 4), (3, 5), (5, 5), (3, 6), (5, 6)],
    ).save(os.path.join(SPR_PROMPTS, "xb_a.png"))

    make_xb_button(
        hex_rgba("#CC4444"),
        [(3, 2), (4, 2), (3, 3), (5, 3), (3, 4), (4, 4), (3, 5), (5, 5), (3, 6), (4, 6)],
    ).save(os.path.join(SPR_PROMPTS, "xb_b.png"))

    make_xb_button(
        hex_rgba("#3D7FD6"),
        [(2, 2), (6, 2), (3, 3), (5, 3), (4, 4), (3, 5), (5, 5), (2, 6), (6, 6)],
    ).save(os.path.join(SPR_PROMPTS, "xb_x.png"))

    make_xb_button(
        hex_rgba("#D9AA30"),
        [(2, 2), (6, 2), (3, 3), (5, 3), (4, 4), (4, 5), (4, 6)],
    ).save(os.path.join(SPR_PROMPTS, "xb_y.png"))

    def make_kb_cap(glyph_pts: list[tuple[int, int]]) -> Image.Image:
        img = Image.new("RGBA", (9, 9), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        d.rectangle((0, 0, 8, 8), fill=C_PARCH_1, outline=c_border)
        d.line((1, 7, 7, 7), fill=C_PARCH_0)
        d.line((1, 1, 7, 1), fill=C_PARCH_2)
        for p in glyph_pts:
            put_px(img, p[0], p[1], C_INK)
        return img

    # Keyboard icons
    make_kb_cap(
        [(3, 2), (4, 2), (5, 2), (3, 3), (3, 4), (4, 4), (3, 5), (3, 6), (4, 6), (5, 6)],
    ).save(os.path.join(SPR_PROMPTS, "kb_e.png"))

    make_kb_cap(
        [(3, 2), (4, 2), (5, 2), (3, 3), (3, 4), (4, 4), (3, 5), (3, 6)],
    ).save(os.path.join(SPR_PROMPTS, "kb_f.png"))

    make_kb_cap(
        [(3, 2), (4, 2), (2, 3), (5, 3), (2, 4), (5, 4), (2, 5), (4, 5), (5, 5), (3, 6), (4, 6), (6, 6)],
    ).save(os.path.join(SPR_PROMPTS, "kb_q.png"))

    # Spacebar bracket icon
    make_kb_cap(
        [(1, 4), (1, 5), (2, 5), (3, 5), (4, 5), (5, 5), (6, 5), (7, 5), (7, 4)],
    ).save(os.path.join(SPR_PROMPTS, "kb_space.png"))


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
    generate_props_and_ui()
    generate_audio()
    print("Generated tileset, props, UI assets, and WAV audio (player sheet: BakeTardigradeSheet.tscn).")
