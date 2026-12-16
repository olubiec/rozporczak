"""Generate clean 32x24 side-view tardigrade PNG strips (1:1 Aseprite-ready),
gut_tint.png, shadow.png, natural shelter_marker.png, and a 6x zoomed contact sheet."""

from pathlib import Path
import math
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
PLAYER_DIR = ROOT / "assets" / "sprites" / "player"
PROPS_DIR = ROOT / "assets" / "sprites" / "props"
SCRATCH_DIR = ROOT / "tools" / "generators"

# Strict Art Bible Amber Palette (zero pure black #000000)
C_SHEEN = (0xFF, 0xF0, 0xC2, 255)    # #FFF0C2 wet highlight & claws & stylets
C_HONEY = (0xF5, 0xBE, 0x62, 255)    # #F5BE62 bright upper dome
C_AMBER = (0xDE, 0x8B, 0x35, 255)    # #DE8B35 main translucent amber body
C_RUST  = (0xA6, 0x4E, 0x22, 255)    # #A64E22 belly shade & fold creases & far legs
C_OUT_T = (0x7A, 0x3B, 0x18, 255)    # #7A3B18 warm upper outline
C_OUT_B = (0x42, 0x1E, 0x12, 255)    # #421E12 dark lower outline & eyes & mouth hole
C_GUT_BG = (0x8D, 0x99, 0x46, 255)   # faint internal olive hint inside translucent belly
C_TUN_M = (0xB8, 0x66, 0x28, 255)    # #B86628 matte amber barrel
C_TUN_D = (0x7D, 0x3D, 0x19, 255)    # #7D3D19 deep tun folds
C_TUN_L = (0xDA, 0x8E, 0x44, 255)    # warm barrel rim

FW, FH = 32, 24


def render_tardigrade_frame(
    bob_y: float = 0.0,
    stretch_x: float = 0.0,
    leg_phase: float = 0.0,
    curl_t: float = 0.0,
    pierce_ext: float = 0.0,
    dry_t: float = 0.0,
    swim_mode: bool = False,
) -> Image.Image:
    """Render one 32x24 RGBA pixel frame facing RIGHT with paws grounded around y=21."""
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    px = img.load()

    if dry_t > 0.01:
        return _render_dehydrated_frame(dry_t)
    if curl_t >= 0.99:
        return _render_tun_frame(bob_y)

    # Interpolate shape from plump water-bear toward curling barrel
    rx = (10.2 + stretch_x * 0.8) * (1.0 - curl_t * 0.34)
    ry = (6.0 - stretch_x * 0.25) * (1.0 - curl_t * 0.05) + curl_t * 1.4
    cx = 15.0 + stretch_x * 0.3
    cy = 11.8 + bob_y + curl_t * 2.2

    # First pass: determine body occupancy mask for crisp colored outline + hue shifting
    body_mask = [[False] * FW for _ in range(FH)]
    snout_x = int(round(cx + rx + 1.4 - curl_t * 2.2))
    snout_y = int(round(cy + 0.6 + curl_t * 1.0))

    for y in range(FH):
        for x in range(FW):
            dx = (x - cx)
            dy = (y - cy)
            # Taper slightly at rear (tail end on left), fuller chest on right
            tap = 1.0 if dx >= 0 else 1.0 - 0.10 * min(1.0, (-dx) / rx)
            # Gentle dorsal arch (0.6px plump curve, zero spikes!)
            curve_y = dy + 0.5 * ((dx / rx) ** 2 - 0.4)
            d = math.sqrt((dx / (rx * tap)) ** 2 + (curve_y / ry) ** 2)
            in_torso = d <= 1.0

            # Protruding rounded mouth ("ryjek") at front-right when uncurled
            in_snout = False
            if curl_t < 0.72:
                sdx = (x - (cx + rx * 0.86)) / (3.0 * (1.0 - curl_t))
                sdy = (y - (cy + 0.6)) / (2.5 * (1.0 - curl_t * 0.6))
                if sdx * sdx + sdy * sdy <= 1.0:
                    in_snout = True

            if in_torso or in_snout:
                body_mask[y][x] = True

    # Draw FAR-ROW chubby paws (behind belly, 4 staggered stubby paws)
    leg_xs = [cx - 7.0, cx - 2.3, cx + 2.3, cx + 6.6]
    tuck_y = curl_t * 4.5
    if curl_t < 0.85:
        for idx, lx in enumerate(leg_xs):
            phase = leg_phase + idx * 1.55 + (math.pi if idx % 2 == 1 else 0.0)
            step_x = math.sin(phase) * (1.2 if not swim_mode else 1.8)
            step_y = max(0.0, -math.cos(phase)) * (-1.4 if not swim_mode else -1.0)
            fx = lx + step_x - 1.2
            base_y = cy + ry - 1.6
            foot_y = min(20.5, base_y + 3.4 + step_y - tuck_y)
            if foot_y > base_y:
                _draw_chubby_paw(px, fx, base_y, foot_y, is_far=True)

    # Shade interior + warm colored outline (hue shifted top/bottom, zero pure black)
    for y in range(FH):
        for x in range(FW):
            if body_mask[y][x]:
                # Check if pixel lies on outer perimeter
                is_edge = False
                for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = x + ox, y + oy
                    if nx < 0 or nx >= FW or ny < 0 or ny >= FH or not body_mask[ny][nx]:
                        is_edge = True
                        break
                ny_norm = (y - cy) / max(1.0, ry)
                nx_norm = (x - cx) / max(1.0, rx)

                if is_edge:
                    # Top/front contour warm dark amber; belly/underside deep brown
                    px[x, y] = C_OUT_B if ny_norm > 0.38 else C_OUT_T
                else:
                    # Spherical translucent amber lighting from top-front
                    light = -ny_norm * 0.72 + nx_norm * 0.24
                    if light > 0.44 and -0.45 < nx_norm < 0.55:
                        px[x, y] = C_SHEEN
                    elif light > 0.12:
                        px[x, y] = C_HONEY
                    elif light > -0.30:
                        # Subtle olive-amber internal gut warmth in central belly
                        if -0.35 < nx_norm < 0.30 and -0.10 < ny_norm < 0.50 and curl_t < 0.5:
                            px[x, y] = (0xC9, 0x8F, 0x3A, 255)
                        else:
                            px[x, y] = C_AMBER
                    else:
                        px[x, y] = C_RUST

                    # Soft internal 1px dorsal fold creases separating segments (no spikes!)
                    for seg_x in (cx - 4.5, cx - 0.2, cx + 4.2):
                        if abs(x - seg_x) < 0.65 and -0.55 < ny_norm < 0.12:
                            px[x, y] = C_RUST

    # Draw protruding mouth hole & two cute eyes when snout is visible
    if curl_t < 0.7:
        mx = clamp_int(int(round(cx + rx + 1.2 - curl_t * 2.0)), 0, FW - 1)
        my = clamp_int(int(round(cy + 0.6)), 0, FH - 1)
        px[mx, my] = C_OUT_B
        if mx - 1 >= 0:
            px[mx - 1, my] = C_OUT_B

        # Eyes above snout (2x2 near eye + catchlight, 1x2 far eye slightly forward)
        ex = clamp_int(int(round(cx + rx - 2.8)), 1, FW - 4)
        ey = clamp_int(int(round(cy - 1.8)), 1, FH - 3)
        px[ex, ey] = C_SHEEN
        px[ex + 1, ey] = C_OUT_B
        px[ex, ey + 1] = C_OUT_B
        px[ex + 1, ey + 1] = C_OUT_B
        # Second eye peeking forward above upper snout edge
        px[ex + 3, ey - 1] = C_OUT_B
        px[ex + 3, ey] = C_OUT_B

    # Stylets thrusting from mouth during pierce_side
    if pierce_ext > 0.05:
        sx = int(round(cx + rx + 2.0))
        sy = int(round(cy + 0.5))
        ext = int(round(pierce_ext * 4.5))
        for k in range(ext):
            tx = sx + k
            if 0 <= tx < FW:
                px[tx, sy] = C_SHEEN if k >= ext - 2 else C_HONEY
                if sy - 1 >= 0 and k < ext - 1:
                    px[tx, sy - 1] = C_SHEEN

    # Draw NEAR-ROW 4 chubby rounded paws with creamy claws
    if curl_t < 0.85:
        for idx, lx in enumerate(leg_xs):
            phase = leg_phase + idx * 1.55 + (0.0 if idx % 2 == 1 else math.pi)
            step_x = math.sin(phase) * (1.5 if not swim_mode else 2.1)
            step_y = max(0.0, -math.cos(phase)) * (-1.7 if not swim_mode else -1.2)
            fx = lx + step_x
            base_y = cy + ry - 1.4
            foot_y = min(21.0, base_y + 3.8 + step_y - tuck_y)
            if foot_y > base_y:
                _draw_chubby_paw(px, fx, base_y, foot_y, is_far=False)

    return img


def _draw_chubby_paw(px, fx: float, top_y: float, foot_y: float, is_far: bool) -> None:
    """Draw a rounded stubby tardigrade paw (width 3-4px, height 4-5px, creamy claws)."""
    ix = int(round(fx))
    y0 = int(round(top_y))
    y1 = int(round(foot_y))
    fill = C_RUST if is_far else C_AMBER
    shade = C_OUT_T if is_far else C_RUST
    out_c = C_OUT_B

    for y in range(max(0, y0), min(FH, y1 + 1)):
        t = (y - y0) / max(1, y1 - y0)
        half_w = 1.6 if t < 0.65 else 1.2
        for dx in range(-2, 3):
            x = ix + dx
            if not (0 <= x < FW):
                continue
            if abs(dx) > half_w + 0.35:
                continue
            if y == y1:
                # Creamy little claws at bottom front!
                if dx >= 0:
                    px[x, y] = C_HONEY if is_far else C_SHEEN
                else:
                    px[x, y] = out_c
            elif abs(dx) >= half_w - 0.15:
                px[x, y] = out_c
            else:
                px[x, y] = shade if (dx < 0 or y == y1 - 1) else fill


def _render_tun_frame(shimmer: float = 0.0) -> Image.Image:
    """Render cozy matte-amber vitrified barrel settled at ground y=21."""
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 15.5, 15.0
    rx, ry = 7.4, 6.2
    mask = [[False] * FW for _ in range(FH)]
    for y in range(FH):
        for x in range(FW):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            # Slightly flattened resting base at bottom
            if dy > 0.65:
                dy *= 1.15
            if dx * dx + dy * dy <= 1.0:
                mask[y][x] = True

    for y in range(FH):
        for x in range(FW):
            if not mask[y][x]:
                continue
            is_edge = any(
                nx < 0 or nx >= FW or ny < 0 or ny >= FH or not mask[ny][nx]
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
            )
            ny_norm = (y - cy) / ry
            nx_norm = (x - cx) / rx
            if is_edge:
                px[x, y] = C_OUT_B if ny_norm > 0.35 else C_TUN_D
            else:
                l = -ny_norm * 0.7 + nx_norm * 0.2
                if l > 0.45 and shimmer > 0.5 and abs(nx_norm) < 0.4:
                    px[x, y] = C_SHEEN
                elif l > 0.15:
                    px[x, y] = C_TUN_L
                elif l > -0.25:
                    px[x, y] = C_TUN_M
                else:
                    px[x, y] = C_TUN_D
                # Cozy curled segment creases
                for fx_off in (-3.2, 0.0, 3.2):
                    if abs(x - (cx + fx_off)) < 0.55 and abs(ny_norm) < 0.65:
                        px[x, y] = C_TUN_D
    return img


def _render_dehydrated_frame(dry_t: float) -> Image.Image:
    """Slumped dehydrated amber silhouette settled flat against the moss."""
    img = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    px = img.load()
    cx, cy = 15.5, 17.5 + dry_t * 0.6
    rx, ry = 8.8, 3.8 - dry_t * 0.5
    mask = [[False] * FW for _ in range(FH)]
    for y in range(FH):
        for x in range(FW):
            dx = (x - cx) / rx
            dy = (y - cy) / ry
            if dx * dx + dy * dy <= 1.0:
                mask[y][x] = True
    for y in range(FH):
        for x in range(FW):
            if not mask[y][x]:
                continue
            is_edge = any(
                nx < 0 or nx >= FW or ny < 0 or ny >= FH or not mask[ny][nx]
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1))
            )
            if is_edge:
                px[x, y] = C_OUT_B
            else:
                px[x, y] = C_TUN_D if (y > cy or (x + y) % 4 == 0) else C_TUN_M
    return img


def clamp_int(v: int, lo: int, hi: int) -> int:
    return max(lo, min(hi, v))


def make_strip(frames: list[Image.Image]) -> Image.Image:
    strip = Image.new("RGBA", (FW * len(frames), FH), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        strip.paste(f, (i * FW, 0))
    return strip


def build_all() -> None:
    PLAYER_DIR.mkdir(parents=True, exist_ok=True)
    PROPS_DIR.mkdir(parents=True, exist_ok=True)

    # 1. idle_side (4f)
    idle_frames = [
        render_tardigrade_frame(bob_y=math.sin(i * math.pi * 0.5) * 0.55)
        for i in range(4)
    ]
    make_strip(idle_frames).save(PLAYER_DIR / "idle_side.png")

    # 2. crawl_side (6f — alternating waddle & slight bob)
    crawl_frames = [
        render_tardigrade_frame(
            bob_y=math.sin(i * math.tau / 3.0) * 0.65,
            stretch_x=math.cos(i * math.tau / 6.0) * 0.55,
            leg_phase=i * math.tau / 6.0,
        )
        for i in range(6)
    ]
    make_strip(crawl_frames).save(PLAYER_DIR / "crawl_side.png")

    # 3. swim_side (4f — streamlined paddle)
    swim_frames = [
        render_tardigrade_frame(
            bob_y=math.sin(i * math.pi * 0.5) * 0.5,
            stretch_x=0.75,
            leg_phase=i * math.tau / 4.0,
            swim_mode=True,
        )
        for i in range(4)
    ]
    make_strip(swim_frames).save(PLAYER_DIR / "swim_side.png")

    # 4. pierce_side (4f — recoil then sharp bright stylet strike)
    pierce_frames = [
        render_tardigrade_frame(stretch_x=-0.5, pierce_ext=0.0),
        render_tardigrade_frame(stretch_x=0.9, pierce_ext=1.0),
        render_tardigrade_frame(stretch_x=0.7, pierce_ext=0.8),
        render_tardigrade_frame(stretch_x=0.1, pierce_ext=0.2),
    ]
    make_strip(pierce_frames).save(PLAYER_DIR / "pierce_side.png")

    # 5. curl_in (6f)
    curl_frames = [
        render_tardigrade_frame(curl_t=i / 5.0)
        for i in range(6)
    ]
    make_strip(curl_frames).save(PLAYER_DIR / "curl_in.png")

    # 6. tun_idle (2f)
    tun_frames = [_render_tun_frame(0.0), _render_tun_frame(1.0)]
    make_strip(tun_frames).save(PLAYER_DIR / "tun_idle.png")

    # 7. dehydrated (3f)
    dehy_frames = [_render_dehydrated_frame(i / 2.0) for i in range(3)]
    make_strip(dehy_frames).save(PLAYER_DIR / "dehydrated.png")

    # 8. gut_tint.png (32x24 white-tinted translucent inner belly patch)
    gut = Image.new("RGBA", (FW, FH), (0, 0, 0, 0))
    gpx = gut.load()
    for y in range(FH):
        for x in range(FW):
            dx = (x - 14.5) / 5.2
            dy = (y - 12.2) / 3.0
            d2 = dx * dx + dy * dy
            if d2 <= 1.0:
                alpha = int(190 * (1.0 - d2 * 0.65))
                gpx[x, y] = (245, 245, 245, alpha)
    gut.save(PLAYER_DIR / "gut_tint.png")

    # 9. shadow.png (24x7 dark forest contact oval, zero black #000000)
    sh = Image.new("RGBA", (24, 7), (0, 0, 0, 0))
    spx = sh.load()
    for y in range(7):
        for x in range(24):
            dx = (x - 11.5) / 10.5
            dy = (y - 3.0) / 2.8
            d = math.sqrt(dx * dx + dy * dy)
            if d < 1.0:
                alpha = int(112 * (1.0 - d * d))
                spx[x, y] = (14, 24, 18, alpha)
    sh.save(PLAYER_DIR / "shadow.png")

    # 10. Natural mossy cushion for ShelterSpot (zero wooden/human craft!)
    shel = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
    draw = ImageDraw.Draw(shel)
    draw.ellipse((2, 7, 21, 15), fill=(0x1D, 0x3D, 0x26, 255))
    draw.ellipse((4, 8, 19, 14), fill=(0x2D, 0x59, 0x35, 255))
    draw.ellipse((6, 9, 17, 13), fill=(0x4E, 0x8A, 0x48, 255))
    draw.line((8, 10, 15, 10), fill=(0x84, 0xBD, 0x58, 255))
    shel.save(PROPS_DIR / "shelter_marker.png")

    # Generate 6x zoomed contact sheet in scratch folder for quick visual review
    sheet = Image.new("RGBA", (FW * 6, FH * 5), (18, 28, 22, 255))
    samples = [
        idle_frames[0], idle_frames[2], crawl_frames[1], crawl_frames[4],
        swim_frames[1], pierce_frames[1], curl_frames[3], tun_frames[1],
        dehy_frames[2], gut,
    ]
    for idx, f in enumerate(samples):
        col = idx % 5
        row = idx // 5
        sheet.paste(f, (col * FW + 4, row * FH + 4), f)
    zoom = sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST)
    out_preview = ROOT / "tools" / "generators" / "inspect_side_tardigrade.png"
    zoom.save(out_preview)
    print(f"Generated 32x24 side-view tardigrade sprites & preview: {out_preview}")


if __name__ == "__main__":
    build_all()
