"""Soft barrier, sense arrow, button prompts and fallback WAV sounds. Everything else has its own generator.
Strictly follows docs/ART_BIBLE.md palette (no pure #000000).
"""
import math
import os
import random
import struct
import wave
from PIL import Image, ImageDraw

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SPR_PROPS = os.path.join(ROOT, "assets", "sprites", "props")
SPR_UI = os.path.join(ROOT, "assets", "sprites", "ui")
SPR_PROMPTS = os.path.join(SPR_UI, "prompts")
AUD_SFX = os.path.join(ROOT, "assets", "audio", "sfx")
AUD_AMB = os.path.join(ROOT, "assets", "audio", "ambience")

for d in (SPR_PROPS, SPR_UI, SPR_PROMPTS, AUD_SFX, AUD_AMB):
    os.makedirs(d, exist_ok=True)


def hex_rgba(h: str, a: int = 255) -> tuple[int, int, int, int]:
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


# Art Bible & M2 Overhaul Palette (ZERO #000000)
C_RUST = hex_rgba("#A64E22")
C_OUT_TOP = hex_rgba("#7A3B18")
C_OUT_BOT = hex_rgba("#421E12")

C_PEAT_1 = hex_rgba("#281F18")
C_EARTH_0 = hex_rgba("#241A13")
C_EARTH_1 = hex_rgba("#38281E")
C_EARTH_2 = hex_rgba("#4C382A")
C_MOSS_2 = hex_rgba("#3E6E42")
C_MOSS_3 = hex_rgba("#5C914F")
C_LAMP_1 = hex_rgba("#FFE4A8")

C_BARK_0 = hex_rgba("#2A1910")
C_BARK_1 = hex_rgba("#3A2417")
C_BARK_2 = hex_rgba("#4E3120")
C_BARK_3 = hex_rgba("#63412B")

C_PARCH_0 = hex_rgba("#B89E72")
C_PARCH_1 = hex_rgba("#D6C198")
C_PARCH_2 = hex_rgba("#EBDCB9")
C_INK = hex_rgba("#291A12")


def put_px(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), col)


def generate_props_and_ui() -> None:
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
    print("Generated soft barrier, sense arrow, button prompts and WAV audio.")
