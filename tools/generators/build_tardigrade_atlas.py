#!/usr/bin/env python3
"""Builds the 32x32 tardigrade animation atlas (v2) from tardigrade_base32.png.

Rows (one animation per row, frames left to right):
  0 idle       8 f   settle, sniff (head dips), front-foot tap
  1 crawl      9 f   metachronal wave gait (L3->L2->L1, phase 1/3, duty ~0.75),
                     far-side leg in antiphase, 3 body pulses per cycle
  2 swim       6 f   rear-to-front paddle wave, body rocks
  3 pierce     6 f   brace, coil, lunge, stylets out, pump, withdraw
  4 curl_in    6 f   SDF morph body -> barrel, legs retract, palette darkens
  5 tun_idle   2 f   barrel breathing
  6 dehydrated 3 f   progressive shrivel
  7 rear_up    6 f   front half lifts, front legs paw the air, head sways
  8 turn       3 f   body re-extends after turning around (bend)
  9 reach      3 f   front dips over an edge, front legs feel downward
 10 rehydrate  6 f   swells back from dehydrated, overshoot, legs push out
 11 fall       4 f   legs spread and flail, head up
 12 crawl_arch 9 f   convex arch crawl over bumps (4-segment)
 13 idle_arch  4 f   convex arch idle over bumps (4-segment)
 14 crawl_dip  9 f   concave dip crawl in hollows (4-segment)
 15 idle_dip   4 f   concave dip idle in hollows (4-segment)
See docs/reference/NIESPORCZAK_REFERENCJE.md for the reference data.

Outputs tardigrade_32.png, tardigrade_gut_32.png (white oval, alpha ~50%,
tinted in-engine through modulate), and tardigrade_ocellus_32.png (1px pure
white eyespot tinted in-engine), plus tardigrade_32.aseprite with the same
frames: layers body + gut + ocellus, one tag per animation, per-frame durations.
Run from anywhere:
  python3 tools/generators/build_tardigrade_atlas.py [--preview out.png]
"""
import math
import os
import sys

import numpy as np
from PIL import Image

import aseprite_writer

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "sprites", "player")
F = 32
LEG_Y = 19
FEET_ROW = 24  # last opaque row; sprite offset puts row 25 at y = 0

P = {
    "dk": (0x42, 0x1E, 0x12),
    "a": (0xA6, 0x4E, 0x22),
    "b": (0xDE, 0x8B, 0x35),
    "c": (0xF5, 0xBE, 0x62),
    "d": (0xFF, 0xF0, 0xC2),
    "cl": (0x9C, 0x54, 0x22),  # curl light
    "cd": (0x6E, 0x38, 0x16),  # curl dark
}
GUT_ALPHA = 128

base = np.array(Image.open(os.path.join(HERE, "tardigrade_base32.png")).convert("RGBA"))


def _px(x, y, t):
    base[y, x, :3] = P[t]
    base[y, x, 3] = 255


# Anatomy details from the reference (sec. 5): mouth opening at the snout tip,
# claws on every foot (front claws point forward, the 4th pair points backward
# and grips with rear-facing claws). The internal eyespot is drawn solely on
# the separate ocellus layer so the head stays clean amber here.
_px(28, 15, "dk")                      # mouth opening in the snout cone
for (x, y) in [(0, 23), (13, 24), (21, 24), (26, 23)]:
    _px(x, y, "dk")                    # 1px claws


# ---------------------------------------------------------------- helpers
def empty():
    return np.zeros((F, F, 4), np.uint8)


def shift(arr, dx, dy):
    o = empty()
    ys, xs = np.nonzero(arr[..., 3])
    for y, x in zip(ys, xs):
        nx, ny = x + dx, y + dy
        if 0 <= nx < F and 0 <= ny < F:
            o[ny, nx] = arr[y, x]
    return o


def compose(*layers):
    o = empty()
    for layer in layers:
        m = layer[..., 3] > 0
        o[m] = layer[m]
    return o


def cols(arr, xs):
    o = arr.copy()
    keep = np.zeros(F, bool)
    keep[list(xs)] = True
    o[:, ~keep] = 0
    return o


def bbox(arr):
    ys, xs = np.nonzero(arr[..., 3])
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def tone(px):
    for k, v in P.items():
        if tuple(px[:3]) == v:
            return k
    return None


def recolor(arr, mapping):
    o = arr.copy()
    for y in range(F):
        for x in range(F):
            if o[y, x, 3]:
                k = tone(o[y, x])
                if k in mapping:
                    o[y, x, :3] = P[mapping[k]]
    return o


def outline(arr):
    """1px #421E12 rim on every opaque pixel touching transparency (4-neigh)."""
    o = arr.copy()
    a = arr[..., 3] > 0
    for y in range(F):
        for x in range(F):
            if not a[y, x]:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < F and 0 <= ny < F) or not a[ny, nx]:
                    o[y, x, :3] = P["dk"]
                    break
    return o


def stretch_front(arr, x0, dx, y_max=LEG_Y):
    """Telescope everything right of x0 (rows < y_max) by dx, filling the neck."""
    o = arr.copy()
    if dx == 0:
        return o
    for y in range(y_max):
        row = arr[y].copy()
        new = row.copy()
        for x in range(F - 1, x0 - 1, -1):
            nx = x + dx
            if nx < F:
                new[nx] = row[x]
        for x in range(x0, min(F, x0 + dx)):
            new[x] = row[x0]
        o[y] = new
    return o


# Pharyngeal bulb + buccal tube (anatomy: snout -> buccal tube -> muscular
# bulb). Painted into the body, pale and translucent-looking; low and oval so
# it never reads as an eye.
for (x, y, t) in [(22, 14, "c"), (23, 14, "c"), (24, 14, "c"), (22, 15, "b"),
                  (23, 15, "c"), (24, 15, "b"), (25, 14, "c"), (26, 14, "c")]:
    base[y, x, :3] = P[t]
    base[y, x, 3] = 255
body = base.copy()
body[LEG_Y:] = 0
legs = base.copy()
legs[:LEG_Y] = 0
# Leg columns (facing right): 4th pair (backward) 0-6, far-side leg 7-10,
# L3 11-16, L2 17-22, L1 23-28.
LEG_4 = cols(legs, range(0, 7))
LEG_FAR = cols(legs, range(7, 11))
LEG_3 = cols(legs, range(11, 17))
LEG_2 = cols(legs, range(17, 23))
LEG_1 = cols(legs, range(23, 29))
LEG_A = compose(LEG_4, LEG_3, LEG_1)  # swim: alternating groups
LEG_B = compose(LEG_FAR, LEG_2)


# ---------------------------------------------------------------- verbatim base32 + adaptive legs
# Keep the hand-drawn torso (`body`) 100% verbatim from tardigrade_base32.png
# (NO outline stripping or re-outlining) so neither internal nor external torso
# pixels ever pop or jump. Only the deep-rooted legs adapt cleanly to gait,
# bumps (`arch`), and hollows (`dip`), staying seamlessly attached under `body`.
legs_deep = base.copy()
legs_deep[:16] = 0

SEG_LEG_4 = cols(legs_deep, range(0, 7))
SEG_LEG_FAR = cols(legs_deep, range(7, 11))
SEG_LEG_3 = cols(legs_deep, range(11, 17))
SEG_LEG_2 = cols(legs_deep, range(17, 23))
SEG_LEG_1 = cols(legs_deep, range(23, 29))


def _render_adaptive(body_dy, leg_offsets, leg_base_dy=None, head_dy=0):
    """Compose verbatim base32 body with adaptive deep-rooted legs."""
    leg_base_dy = leg_base_dy or {}
    bdy = int(round(body_dy))
    hdy = int(round(head_dy))

    dxf, upf = leg_offsets.get("far", (0.0, 0.0))
    dx4, up4 = leg_offsets.get("l4", (0.0, 0.0))
    dx3, up3 = leg_offsets.get("l3", (0.0, 0.0))
    dx2, up2 = leg_offsets.get("l2", (0.0, 0.0))
    dx1, up1 = leg_offsets.get("l1", (0.0, 0.0))

    lf_dx, lf_dy = int(round(dxf * 0.5)), -int(round(upf)) + int(round(leg_base_dy.get("far", 0.0)))
    l4_dx, l4_dy = int(round(dx4)), -int(round(up4)) + int(round(leg_base_dy.get("l4", 0.0)))
    l3_dx, l3_dy = int(round(dx3)), -int(round(up3)) + int(round(leg_base_dy.get("l3", 0.0)))
    l2_dx, l2_dy = int(round(dx2)), -int(round(up2)) + int(round(leg_base_dy.get("l2", 0.0)))
    l1_dx, l1_dy = int(round(dx1)), -int(round(up1)) + int(round(leg_base_dy.get("l1", 0.0)))

    if hdy != 0:
        head_part = shift(cols(body, range(23, F)), 0, bdy + hdy)
        trunk_part = shift(cols(body, range(0, 23)), 0, bdy)
        torso = compose(trunk_part, head_part)
    else:
        torso = shift(body, 0, bdy)

    arr = compose(
        shift(SEG_LEG_FAR, lf_dx, lf_dy),
        shift(SEG_LEG_4, l4_dx, l4_dy),
        shift(SEG_LEG_3, l3_dx, l3_dy),
        shift(SEG_LEG_2, l2_dx, l2_dy),
        shift(SEG_LEG_1, l1_dx, l1_dy),
        torso,
    )

    leg_junctions = {
        "l4": (max(0, min(F - 1, 4 + l4_dx)), max(0, min(F - 1, 20 + l4_dy))),
        "l3": (max(0, min(F - 1, 13 + l3_dx)), max(0, min(F - 1, 20 + l3_dy))),
        "l2": (max(0, min(F - 1, 19 + l2_dx)), max(0, min(F - 1, 20 + l2_dy))),
        "l1": (max(0, min(F - 1, 25 + l1_dx)), max(0, min(F - 1, 20 + l1_dy))),
    }
    return arr, leg_junctions


# ---------------------------------------------------------------- idle / crawl / swim / arch / dip
IDLE_N = 8
ARCH_IDLE_N = 4
DIP_IDLE_N = 4

# Store leg junction metadata for strict attachment validation
SEGMENTED_JUNCTIONS = {}

# Subtle adaptive leg-only height profiles for bumps (`arch`) and hollows (`dip`)
ARCH_LEG_DY = {
    "far": 1.0,
    "l4": 1.0,
    "l3": 0.0,
    "l2": 0.0,
    "l1": 1.0,
}
DIP_LEG_DY = {
    "far": 0.0,
    "l4": 0.0,
    "l3": 1.0,
    "l2": 1.0,
    "l1": 0.0,
}


# ---------------------------------------------------------------- RotSprite pre-renderer
# Pre-renders crisp, unbroken-outline 32x32 rotated pixel-art frames for discrete
# slope angles and rolling Tun frames so the in-game sprites stay strictly axis-aligned
# (0 deg) on the 320x180 pixel grid with ZERO pixel boiling or jumping.
SLOPE_PIVOT = (15.5, 19.5)
BARREL_PIVOT = (15.5, 18.5)


def _scale2x(arr):
    """Vectorized EPX / Scale2x upscaler for crisp pixel-art diagonals."""
    h, w, c = arr.shape
    pad = np.pad(arr, ((1, 1), (1, 1), (0, 0)), mode="constant", constant_values=0)
    P = pad[1:-1, 1:-1]
    A = pad[0:-2, 1:-1]  # up
    D = pad[2:, 1:-1]    # down
    C = pad[1:-1, 0:-2]  # left
    B = pad[1:-1, 2:]    # right

    def eq(x, y):
        return np.all(x == y, axis=-1)

    ca = eq(C, A) & (~eq(C, D)) & (~eq(A, B))
    ab = eq(A, B) & (~eq(A, C)) & (~eq(B, D))
    dc = eq(D, C) & (~eq(D, B)) & (~eq(C, A))
    bd = eq(B, D) & (~eq(B, A)) & (~eq(D, C))

    out = np.empty((h * 2, w * 2, c), dtype=arr.dtype)
    out[0::2, 0::2] = np.where(ca[..., None], A, P)
    out[0::2, 1::2] = np.where(ab[..., None], B, P)
    out[1::2, 0::2] = np.where(dc[..., None], C, P)
    out[1::2, 1::2] = np.where(bd[..., None], D, P)
    return out


def _rotsprite_raw(arr, angle_deg, pivot=SLOPE_PIVOT, scale_steps=3):
    """Upscale 2^scale_steps via Scale2x, rotate CCW by angle_deg, downsample nearest."""
    if abs(angle_deg) < 1e-4:
        return arr.copy()
    hi = arr
    for _ in range(scale_steps):
        hi = _scale2x(hi)
    s = 1 << scale_steps
    im = Image.fromarray(hi, mode="RGBA")
    rot = im.rotate(
        angle_deg,
        resample=Image.NEAREST,
        center=(pivot[0] * s, pivot[1] * s),
        fillcolor=(0, 0, 0, 0),
    )
    rot_arr = np.array(rot)
    return rot_arr[s // 2 :: s, s // 2 :: s].copy()


def _clean_rotated_body(arr):
    """Keep largest 8-connected component, fill 1px interior holes, restore clean 1px outline."""
    comps = _connected_components_8(arr)
    if len(comps) > 1:
        largest = max(comps, key=len)
        keep = np.zeros((F, F), dtype=bool)
        for x, y in largest:
            keep[y, x] = True
        o = empty()
        o[keep] = arr[keep]
    else:
        o = arr.copy()

    # Fill 1px transparent pinholes completely surrounded by 4-opaque neighbors
    a = o[..., 3] > 0
    for y in range(1, F - 1):
        for x in range(1, F - 1):
            if not a[y, x] and a[y - 1, x] and a[y + 1, x] and a[y, x - 1] and a[y, x + 1]:
                # Pick interior non-outline color if available
                fill_px = None
                for ny, nx in ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1)):
                    if tone(o[ny, nx]) != "dk":
                        fill_px = o[ny, nx]
                        break
                o[y, x] = fill_px if fill_px is not None else (*P["b"], 255)
                a[y, x] = True

    # Ensure crisp, unbroken 1px #421E12 outer outline
    return outline(o)


def _strip_outer_dk(arr):
    """Recolor outer 1px #421E12 outline pixels to their nearest interior fill color
    before rotating so RotSprite + final outline() yields a clean 1px rim without
    double-thick dark clumps distorting the head or snout."""
    o = arr.copy()
    a = arr[..., 3] > 0
    outer_dk = []
    for y in range(F):
        for x in range(F):
            if not a[y, x] or tone(arr[y, x]) != "dk":
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = x + dx, y + dy
                if not (0 <= nx < F and 0 <= ny < F) or not a[ny, nx]:
                    outer_dk.append((x, y))
                    break
    for x, y in outer_dk:
        fill = None
        for r in (1, 2):
            for dy in range(-r, r + 1):
                for dx in range(-r, r + 1):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < F and 0 <= ny < F and a[ny, nx] and tone(arr[ny, nx]) != "dk":
                        fill = arr[ny, nx]
                        break
                if fill is not None:
                    break
            if fill is not None:
                break
        if fill is not None:
            o[y, x] = fill
    return o


def rotsprite_body(frame, angle_deg, pivot=SLOPE_PIVOT):
    if abs(angle_deg) < 1e-4:
        return frame.copy()
    pre = _strip_outer_dk(frame)
    return _clean_rotated_body(_rotsprite_raw(pre, angle_deg, pivot=pivot))


def rotsprite_gut(gut_frame, body_rot_frame, angle_deg, pivot=SLOPE_PIVOT):
    """Rotate gut mask by exact same angle and clip to interior fill of rotated body."""
    rot = _rotsprite_raw(gut_frame, angle_deg, pivot=pivot, scale_steps=2)
    o = empty()
    for y in range(F):
        for x in range(F):
            if rot[y, x, 3] > 0 and body_rot_frame[y, x, 3] > 0:
                if tone(body_rot_frame[y, x]) not in ("dk", "a", "cd"):
                    o[y, x] = rot[y, x]
    return o


def rotsprite_ocellus(oc_frame, body_rot_frame, angle_deg, pivot=SLOPE_PIVOT):
    """Rotate 1px ocellus around pivot and ensure >= 2px Manhattan margin from outline."""
    o = empty()
    ys, xs = np.nonzero(oc_frame[..., 3] > 0)
    if len(xs) == 0:
        return o
    ox, oy = float(xs[0]), float(ys[0])
    rad = math.radians(-angle_deg)  # PIL CCW angle -> screen-space (+Y down) rotation
    dx, dy = ox - pivot[0], oy - pivot[1]
    rx = pivot[0] + dx * math.cos(rad) - dy * math.sin(rad)
    ry = pivot[1] + dx * math.sin(rad) + dy * math.cos(rad)
    tx, ty = int(round(rx)), int(round(ry))

    a = body_rot_frame[..., 3] > 0
    best = None
    best_score = -999
    for ddy in (0, 1, -1, 2, -2):
        for ddx in (0, -1, 1, -2, 2):
            cx, cy = tx + ddx, ty + ddy
            if not (0 <= cx < F and 0 <= cy < F) or not a[cy, cx]:
                continue
            t = tone(body_rot_frame[cy, cx])
            if t not in ("b", "c", "d"):
                continue
            score = -abs(ddx) - abs(ddy)
            if _has_manhattan_margin(a, cx, cy, 2):
                score += 20
            if t == "c":
                score += 3
            elif t == "d":
                score += 2
            if score > best_score:
                best_score = score
                best = (cx, cy)
    if best is None:
        # Fallback: any opaque pixel with >= 2px margin closest to (tx, ty)
        best_dist = 1e9
        for cy in range(F):
            for cx in range(F):
                if a[cy, cx] and _has_manhattan_margin(a, cx, cy, 2):
                    d = (cx - tx) ** 2 + (cy - ty) ** 2
                    if d < best_dist:
                        best_dist = d
                        best = (cx, cy)
    if best is not None:
        o[best[1], best[0]] = (255, 255, 255, 255)
    return o


def _build_idle_frame(i, leg_base_dy=None, name="idle"):
    sink = [0, 0, 0, 1, 1, 1, 0, 0][i % 8]
    nod = [0, 0, 1, 1, 0, 0, 0, 0][i % 8]
    tap = 1.0 if (i % 8) == 5 else 0.0
    leg_off = {
        "far": (0.0, 0.0),
        "l4": (0.0, 0.0),
        "l3": (0.0, 0.0),
        "l2": (0.0, 0.0),
        "l1": (0.0, tap),
    }
    fr, junc = _render_adaptive(sink, leg_off, leg_base_dy=leg_base_dy, head_dy=nod)
    SEGMENTED_JUNCTIONS.setdefault(name, []).append((fr, junc))
    return fr


def idle(i):
    return _build_idle_frame(i, name="idle")


def idle_arch(i):
    idx = [0, 2, 4, 6][i]
    return _build_idle_frame(idx, leg_base_dy=ARCH_LEG_DY, name="idle_arch")


def idle_dip(i):
    idx = [0, 2, 4, 6][i]
    return _build_idle_frame(idx, leg_base_dy=DIP_LEG_DY, name="idle_dip")


# Rock-steady verbatim torso + smooth metachronal leg gait (9 frames)
CRAWL_N = 9
CRAWL_LEG_PHASE = [
    (-1.0, 1.0), (1.0, 1.0), (2.0, 0.0),
    (1.4, 0.0), (0.8, 0.0), (0.2, 0.0),
    (-0.6, 0.0), (-1.4, 0.0), (-2.0, 0.0),
]
CRAWL_BOB = [0, 1, 0, 0, 1, 0, 0, 1, 0]


def _build_crawl_frame(i, leg_base_dy=None, name="crawl"):
    leg_off = {
        "l3": CRAWL_LEG_PHASE[(i - 0) % CRAWL_N],
        "l2": CRAWL_LEG_PHASE[(i - 3) % CRAWL_N],
        "l1": CRAWL_LEG_PHASE[(i - 6) % CRAWL_N],
        "l4": CRAWL_LEG_PHASE[(i - 4) % CRAWL_N],
        "far": CRAWL_LEG_PHASE[(i - 8) % CRAWL_N],
    }
    fr, junc = _render_adaptive(CRAWL_BOB[i], leg_off, leg_base_dy=leg_base_dy)
    SEGMENTED_JUNCTIONS.setdefault(name, []).append((fr, junc))
    return fr


def crawl(i):
    return _build_crawl_frame(i, name="crawl")


def crawl_arch(i):
    return _build_crawl_frame(i, leg_base_dy=ARCH_LEG_DY, name="crawl_arch")


def crawl_dip(i):
    return _build_crawl_frame(i, leg_base_dy=DIP_LEG_DY, name="crawl_dip")


# Swimming (6 frames): rock-steady verbatim torso + rear-to-front leg paddle wave
SWIM_N = 6
SWIM_LEG_PHASE = [(-1.0, 0.0), (0.0, 1.0), (1.0, 2.0), (1.0, 1.0), (0.0, 0.0), (-1.0, 0.0)]
SWIM_BOB = [0, 0, 1, 1, 0, 0]


def swim(i):
    leg_off = {
        "l4": SWIM_LEG_PHASE[(i - 0) % SWIM_N],
        "l3": SWIM_LEG_PHASE[(i - 1) % SWIM_N],
        "l2": SWIM_LEG_PHASE[(i - 2) % SWIM_N],
        "l1": SWIM_LEG_PHASE[(i - 3) % SWIM_N],
        "far": SWIM_LEG_PHASE[(i - 4) % SWIM_N],
    }
    fr, junc = _render_adaptive(SWIM_BOB[i], leg_off, head_dy=[0, 0, 0, -1, 0, 0][i])
    SEGMENTED_JUNCTIONS.setdefault("swim", []).append((fr, junc))
    return fr


# Falling: all legs spread and flail, head up.
def fall(i):
    la = shift(LEG_A, [0, 1, 0, -1][i], -[1, 0, 1, 2][i])
    lb = shift(LEG_B, [0, -1, 0, 1][i], -[1, 2, 1, 0][i])
    return outline(bend_front(compose(la, lb, body), 16, [1, 2, 1, 1][i]))


# ---------------------------------------------------------------- rear_up / reach
def bend_front(arr, x0, amount):
    """Rotate-ish: columns right of x0 rise by amount * (x - x0) / (F - x0)."""
    o = empty()
    for x in range(F):
        dy = -int(round(amount * max(0, x - x0) / float(F - 1 - x0))) if x > x0 else 0
        col = arr[:, x]
        for y in range(F):
            if col[y, 3] and 0 <= y + dy < F:
                o[y + dy, x] = col[y]
    return o


REAR_UP = [  # lift px at the snout, front-leg paw (dx, up), head sway px
    (2, (0, 0), 0),
    (4, (1, 1), 0),
    (6, (1, 2), 0),
    (6, (2, 1), 1),
    (5, (1, 2), 0),
    (3, (0, 1), 0),
]


def rear_up(i):
    lift, (pdx, pup), sway = REAR_UP[i]
    front = compose(shift(LEG_1, pdx, -pup), shift(LEG_2, pdx // 2, -(pup + 1) // 2))
    upper = compose(front, body)
    bent = bend_front(upper, 12, lift)
    if sway:  # head sways while the animal sniffs the air
        head = cols(bent, range(24, F))
        bent = compose(cols(bent, range(0, 24)), shift(head, 0, sway))
    return outline(compose(LEG_4, LEG_FAR, LEG_3, bent))


def reach(i):
    dip = [1, 3, 4][i]
    front = compose(shift(LEG_1, 1 if i else 0, 0), LEG_2)
    bent = bend_front(compose(front, body), 14, -dip)
    return outline(compose(LEG_4, LEG_FAR, LEG_3, bent))


def turn(i):
    w = [18, 22, 26][i]
    x0, y0, x1, y1 = bbox(base)
    c = resize_nearest(base, w, y1 - y0)
    o = empty()
    lx = int(round(15.5 - w / 2.0))
    o[y0:y1, lx:lx + w] = c
    return outline(o)


# ---------------------------------------------------------------- pierce
# 6 frames: brace back, coil, lunge, stylets out, stylets pump, withdraw.
PIERCE_N = 6


def pierce(i):
    back = [-1, -1, 0, 0, 0, 0][i]
    sink = [0, 1, 0, 0, 0, 0][i]
    reach_dx = [0, 0, 2, 3, 3, 1][i]
    brace = [0, 0, 1, 1, 1, 0][i]  # L1 plants forward for the lunge
    b = shift(stretch_front(body, 23, reach_dx), back, sink)
    lg = compose(LEG_4, LEG_FAR, LEG_3, LEG_2, shift(LEG_1, brace, 0))
    o = compose(lg, b)
    if i in (3, 4):  # stylets out of the mouth cone; pumping on frame 4
        bx0, by0, bx1, by1 = bbox(b)
        n = 2 if i == 3 else 1
        for x in range(bx1, bx1 + n):
            if x < F:
                o[15, x, :3] = P["d"]
                o[15, x, 3] = 255
    return o


# ---------------------------------------------------------------- curl (squeeze + round)
# Per frame: body bbox squeezed toward a barrel, silhouette clipped by a
# superellipse whose exponent drops toward 2 (ellipse), legs retract into the
# belly, palette steps toward the curl tones #9C5422 / #6E3816.
CURL_KEYS = [
    # t,   w,  h_body, exp, leg_retract, palette step
    (0.0, 28, 12, 99.0, 0, 0),
    (0.2, 25, 12, 5.0, 2, 1),
    (0.4, 22, 12, 3.4, 4, 2),
    (0.6, 19, 13, 2.6, 5, 3),
    (0.8, 17, 13, 2.2, 6, 4),
    (1.0, 16, 13, 2.0, 6, 5),
]
CURL_STEPS = [
    {},
    {"d": "c"},
    {"d": "c", "c": "b"},
    {"d": "b", "c": "b", "b": "cl", "a": "cd"},
    {"d": "b", "c": "b", "b": "cl", "a": "cd"},
    {"d": "b", "c": "b", "b": "cl", "a": "cd"},
]


def resize_nearest(arr, w, h):
    x0, y0, x1, y1 = bbox(arr)
    c = Image.fromarray(arr).crop((x0, y0, x1, y1)).resize((w, h), Image.NEAREST)
    return np.array(c)


def curl_frame(t, bw=None, bh=None, step=None):
    key = min(CURL_KEYS, key=lambda k: abs(k[0] - t))
    _, w, hb, n, retract, k = key
    if bw is not None:
        w, hb = bw, bh
    if t <= 0.0:
        return base.copy()
    cx = 15.0
    leg_rows = max(0, 6 - retract)
    bottom = FEET_ROW + 1 - leg_rows  # belly line
    o = empty()
    # legs: squeezed horizontally with the body, shortened from the top down
    if leg_rows > 0:
        lw = max(4, int(round(w * (0.9 - 0.06 * retract))))
        lg = resize_nearest(legs, lw, 6)[6 - leg_rows:]
        lx = int(round(cx - lw / 2.0))
        for y in range(lg.shape[0]):
            for x in range(lg.shape[1]):
                if lg[y, x, 3] and 0 <= lx + x < F:
                    o[bottom + y, lx + x] = lg[y, x]
    bd = resize_nearest(body, w, hb)
    bx = int(round(cx - w / 2.0))
    by = bottom - hb
    rx, ry = w / 2.0, hb / 2.0
    for y in range(hb):
        for x in range(w):
            u = abs((x + 0.5 - rx) / rx)
            v = abs((y + 0.5 - ry) / ry)
            inside = (u ** n + v ** n) <= 1.0 if n < 50 else True
            px = bd[y, x]
            if t >= 0.6 and inside:
                if px[3] == 0 or tone(px) == "dk":
                    px = np.array([*P["b"], 255], np.uint8)
            if inside and px[3]:
                o[by + y, bx + x] = px
    o = recolor(o, CURL_STEPS[step if step is not None else k])
    if t >= 0.8:  # barrel segments: 1px vertical folds + dorsal glint
        x0, y0, x1, y1 = bbox(o)
        for fx in np.linspace(x0, x1, 5)[1:-1]:
            fx = int(round(fx))
            for y in range(y0 + 2, y1 - 1):
                if o[y, fx, 3]:
                    o[y, fx, :3] = P["cd"]
        for x in range(x0 + 3, x0 + (x1 - x0) // 2):
            if o[y0 + 1, x, 3]:
                o[y0 + 1, x, :3] = P["b"]
    return outline(o)


# ---------------------------------------------------------------- dehydrated
DRY_MAPS = [
    {"d": "c", "c": "b"},
    {"d": "b", "c": "b", "b": "a"},
    {"d": "b", "c": "a", "b": "cl", "a": "cd"},
]


def scaled(sx, sy, dry=None, wrinkles=0):
    im = Image.fromarray(base)
    bb = im.getbbox()
    c = im.crop(bb)
    w, h = c.size
    nw, nh = min(F, round(w * sx)), min(FEET_ROW + 1, round(h * sy))
    c = c.resize((nw, nh), Image.NEAREST)
    o = Image.new("RGBA", (F, F), (0, 0, 0, 0))
    o.paste(c, (max(0, bb[0] + (w - nw) // 2), FEET_ROW + 1 - nh))
    o = np.array(o)
    if dry is not None:
        o = recolor(o, DRY_MAPS[dry])
    if wrinkles:
        x0, y0, x1, y1 = bbox(o)
        for fx in range(x0 + 3, x1 - 3, wrinkles):
            for y in range(y0 + 2, min(y1, LEG_Y + 1)):
                if o[y, fx, 3] and tone(o[y, fx]) != "dk":
                    o[y, fx, :3] = P["cd"]
    return outline(o)


def dehydrated(i):
    sx, sy = [(0.96, 0.92), (0.92, 0.84), (0.88, 0.76)][i]
    return scaled(sx, sy, i, [0, 4, 3][i])


# Rehydration: the shrivelled body swells with water, overshoots a little
# (soft cuticle), the folds smooth out, the legs push out and test the ground.
def rehydrate(i):
    if i == 0:
        return scaled(0.88, 0.76, 2, 3)
    if i == 1:
        return scaled(0.92, 0.86, 1, 4)
    if i == 2:
        return scaled(0.98, 0.96, 0, 0)
    if i == 3:
        return scaled(1.03, 1.06)
    if i == 4:
        return outline(compose(LEG_4, LEG_FAR, LEG_3, shift(LEG_2, 0, -1), shift(LEG_1, 1, -1), body))
    return base.copy()


# ---------------------------------------------------------------- gut mask
# Anatomical digestive tract in body-normalised coords (u: 0 rear -> 1 snout,
# v: 0 dorsal -> 1 ventral), tinted in-engine by GutTintSprite.modulate:
#   esophagus  - 1px duct from the pharynx back to the midgut
#   midgut     - large lobed sac (one pouch per segment), folded lumen with
#                darker food granules, softer rim
#   hindgut    - tapers down/back to the cloaca between the 4th leg pair
# Fold / shade pixels (a, cd, dk) are skipped so the cuticle folds lie on top.
GUT_RIM, GUT_CORE, GUT_FOOD, GUT_DUCT = 118, 168, 222, 132
FOOD_RGB = (150, 150, 150)  # grey * tint = darker food granules in the lumen


def _hash(x, y, salt=0):
    return ((x * 73856093) ^ (y * 19349663) ^ (salt * 83492791)) & 0xFF


def gut_mask(frame, curl_t=0.0, flip_u=False):
    o = empty()
    b = frame.copy()
    if curl_t < 0.5:
        b[LEG_Y + 1:] = 0
    if not b[..., 3].any():
        return o
    x0, y0, x1, y1 = bbox(b)
    w, h = max(1, x1 - x0), max(1, y1 - y0)
    closed = curl_t >= 0.6

    def paint(x, y, a, rgb=(255, 255, 255)):
        if 0 <= x < F and 0 <= y < F and frame[y, x, 3] and tone(frame[y, x]) not in ("dk", "a", "cd"):
            if o[y, x, 3] < a:
                o[y, x] = (*rgb, a)

    for y in range(F):
        for x in range(F):
            u = (x + 0.5 - x0) / w
            v = (y + 0.5 - y0) / h
            if closed:  # compacted gut inside the barrel: a lobed oval
                du, dv = (u - 0.5) / 0.30, (v - 0.60) / 0.22
                lobe = 1.0 + 0.12 * math.cos(math.atan2(dv, du) * 4.0)
                r = math.hypot(du, dv) / lobe
            else:
                if not (0.20 <= u <= 0.74):
                    continue
                # four pouches along the body (between leg pairs)
                lobes = 0.5 + 0.5 * math.cos((u - 0.20) / 0.54 * 4.0 * math.tau)
                half = 0.13 + 0.07 * lobes
                taper = min(1.0, (u - 0.20) / 0.06, (0.74 - u) / 0.06)
                half *= max(0.35, taper)
                cv = 0.60 + 0.03 * math.sin(u * 9.0)
                r = abs(v - cv) / half
            if r <= 1.0:
                if r < 0.55:
                    food = _hash(x - x0, y - y0) % 4 == 0
                    paint(x, y, GUT_FOOD, FOOD_RGB) if food else paint(x, y, GUT_CORE)
                else:
                    paint(x, y, GUT_RIM)
    if not closed:
        # esophagus: pharynx (u~0.80) -> front of midgut (u~0.74)
        for x in range(F):
            u = (x + 0.5 - x0) / w
            if 0.72 <= u <= 0.80:
                paint(x, int(y0 + 0.56 * h), GUT_DUCT)
        # hindgut: rear of midgut (u~0.21) down to the cloaca (u~0.12, ventral)
        for x in range(F):
            u = (x + 0.5 - x0) / w
            if 0.11 <= u <= 0.21:
                k = (0.21 - u) / 0.10
                paint(x, int(round(y0 + (0.62 + 0.30 * k) * h)), GUT_DUCT)
    return o


# ---------------------------------------------------------------- ocellus mask
# 1px pure white (#FFFFFF, alpha 255) eyespot overlay tinted in-engine via
# modulate = Color("#1A0704", alpha). Placed 2-3 px back from the snout tip
# and 2 px below the upper head contour on frames where the head is visible;
# omitted on late curl_in (3-5), tun_idle, and dehydrated.
OCELLUS_HIDDEN_ROWS = {"tun_idle", "tun_roll", "dehydrated"}


def _has_manhattan_margin(a, x, y, min_dist=2):
    """True when all pixels within Manhattan distance <= min_dist are opaque.
    This guarantees Manhattan distance >= min_dist from every outline pixel
    (any opaque pixel 4-adjacent to transparency)."""
    for oy in range(-min_dist, min_dist + 1):
        rem = min_dist - abs(oy)
        for ox in range(-rem, rem + 1):
            nx, ny = x + ox, y + oy
            if not (0 <= nx < F and 0 <= ny < F) or not a[ny, nx]:
                return False
    return True


def _is_ocellus_hidden(anim_name, frame_idx):
    return anim_name in OCELLUS_HIDDEN_ROWS or (anim_name == "curl_in" and frame_idx >= 3)


def ocellus_mask(frame, anim_name, frame_idx):
    o = empty()
    if _is_ocellus_hidden(anim_name, frame_idx):
        return o
    a = frame[..., 3] > 0
    y_lim = 25 if anim_name in ("reach", "crawl_arch", "idle_arch", "crawl_dip", "idle_dip") else LEG_Y + 1
    head_a = a[:y_lim, :]
    # Rightmost column with >= 2 opaque pixels avoids counting 1px stylets
    col_counts = head_a.sum(axis=0)
    snout_xs = np.nonzero(col_counts >= 2)[0]
    if len(snout_xs) == 0:
        return o
    snout_x = int(snout_xs.max())
    back = 2 if (anim_name == "turn" and frame_idx == 0) else 3
    tx = snout_x - back
    ys = np.nonzero(head_a[:, tx])[0]
    if len(ys) == 0:
        return o
    ty = int(ys.min()) + 2
    # Prefer a bright interior pixel with >= 2px Manhattan margin from outline and no adjacent dark fold
    best = None
    best_score = -999
    for dy in (0, 1, -1, 2):
        for dx in (0, -1, -2, 1):
            cx, cy = tx + dx, ty + dy
            if not (0 <= cx < F and 0 <= cy < F) or not a[cy, cx]:
                continue
            t = tone(frame[cy, cx])
            if t not in ("b", "c", "d"):
                continue
            score = 0
            if t == "c":
                score += 4
            elif t == "d":
                score += 3
            elif t == "b":
                score += 2
            if _has_manhattan_margin(a, cx, cy, 2):
                score += 12
            # Penalize being right next to dark/shadow pixels
            adj_dark = False
            for nx_off, ny_off in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nx, ny = cx + nx_off, cy + ny_off
                if 0 <= nx < F and 0 <= ny < F and a[ny, nx]:
                    if tone(frame[ny, nx]) in ("dk", "a"):
                        adj_dark = True
                        break
            if not adj_dark:
                score += 3
            # Slight preference for exact target spot
            if dx == 0 and dy == 0:
                score += 1
            if score > best_score:
                best_score = score
                best = (cx, cy)
    if best is None:
        if 0 <= tx < F and 0 <= ty < F and a[ty, tx]:
            best = (tx, ty)
    if best is not None:
        o[best[1], best[0]] = (255, 255, 255, 255)
    return o


# ---------------------------------------------------------------- validation
def _connected_components_8(fr):
    """Return list of 8-connected components (pixel lists) of opaque pixels."""
    a = fr[..., 3] > 0
    vis = np.zeros_like(a)
    comps = []
    for y in range(F):
        for x in range(F):
            if a[y, x] and not vis[y, x]:
                q = [(x, y)]
                vis[y, x] = True
                pts = []
                while q:
                    cx, cy = q.pop()
                    pts.append((cx, cy))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dx == 0 and dy == 0:
                                continue
                            nx, ny = cx + dx, cy + dy
                            if 0 <= nx < F and 0 <= ny < F and a[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                q.append((nx, ny))
                comps.append(pts)
    return comps


def validate_single_component(rows):
    """Ensure every frame of every animation is exactly 1 8-connected body."""
    for name, frames, _ in rows:
        for c, fr in enumerate(frames):
            comps = _connected_components_8(fr)
            if len(comps) != 1:
                sizes = [len(p) for p in comps]
                raise RuntimeError(
                    f"Detached pixels in {name}[{c}]: {len(comps)} components (sizes={sizes})"
                )


def _is_fill_px(px):
    return int(px[3]) > 0 and tone(px) != "dk"


def validate_leg_connections(junctions_map):
    """Ensure every near-side leg (l4, l3, l2, l1) connects to its belly with >= 2 px of fill."""
    for name, entries in junctions_map.items():
        for idx, (fr, junc) in enumerate(entries):
            for lname in ("l4", "l3", "l2", "l1"):
                jx, jy = junc[lname]
                # Measure max continuous horizontal run of non-outline fill near junction (jx, jy)
                best_run = 0
                for dy in (0, -1, 1):
                    row_y = jy + dy
                    if not (0 <= row_y < F):
                        continue
                    # Expand left/right from closest fill pixel around jx
                    start_x = None
                    for ox in (0, -1, 1, -2, 2):
                        tx = jx + ox
                        if 0 <= tx < F and _is_fill_px(fr[row_y, tx]):
                            start_x = tx
                            break
                    if start_x is None:
                        continue
                    lx = start_x
                    while lx > 0 and _is_fill_px(fr[row_y, lx - 1]):
                        lx -= 1
                    rx = start_x
                    while rx < F - 1 and _is_fill_px(fr[row_y, rx + 1]):
                        rx += 1
                    best_run = max(best_run, rx - lx + 1)
                if best_run < 2:
                    raise RuntimeError(
                        f"Thin/detached leg {lname} in {name}[{idx}] at ({jx}, {jy}): fill run={best_run} px (< 2)"
                    )


def _validate_ocellus(rows, ocellus_sheet):
    """Verify every ocellus frame has 0 (hidden) or 1 opaque pixel >= 2px from outline."""
    for r, (name, frames, _) in enumerate(rows):
        for c, fr in enumerate(frames):
            sl = (slice(r * F, (r + 1) * F), slice(c * F, (c + 1) * F))
            oc = ocellus_sheet[sl]
            ys, xs = np.nonzero(oc[..., 3] > 0)
            if _is_ocellus_hidden(name, c):
                if len(xs) != 0:
                    raise RuntimeError(f"Expected hidden ocellus on {name}[{c}], got {len(xs)} px")
            else:
                if len(xs) != 1:
                    raise RuntimeError(f"Expected 1 px ocellus on {name}[{c}], got {len(xs)} px")
                ox, oy = int(xs[0]), int(ys[0])
                a = fr[..., 3] > 0
                if not _has_manhattan_margin(a, ox, oy, 2):
                    raise RuntimeError(
                        f"Ocellus on {name}[{c}] at ({ox}, {oy}) is closer than 2 px (Manhattan) to outline"
                    )


# ---------------------------------------------------------------- sheet
SLOPE_ROWS = [
    ("crawl_up_gentle", "crawl", 11.0),
    ("idle_up_gentle", "idle4", 11.0),
    ("crawl_up", "crawl", 24.0),
    ("idle_up", "idle4", 24.0),
    ("crawl_up_steep", "crawl", 40.0),
    ("idle_up_steep", "idle4", 40.0),
    ("crawl_down_gentle", "crawl", -11.0),
    ("idle_down_gentle", "idle4", -11.0),
    ("crawl_down", "crawl", -24.0),
    ("idle_down", "idle4", -24.0),
    ("crawl_down_steep", "crawl", -40.0),
    ("idle_down_steep", "idle4", -40.0),
]
TUN_ROLL_N = 8


def build():
    SEGMENTED_JUNCTIONS.clear()
    curl_ts = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
    idle_frames = [idle(i) for i in range(IDLE_N)]
    idle4_frames = [idle_frames[i] for i in (0, 2, 4, 6)]
    crawl_frames = [crawl(i) for i in range(CRAWL_N)]
    tun_base = curl_frame(1.0)
    tun_roll_angles = [-i * (360.0 / TUN_ROLL_N) for i in range(TUN_ROLL_N)]
    tun_roll_frames = [rotsprite_body(tun_base, ang, pivot=BARREL_PIVOT) for ang in tun_roll_angles]

    rows = [
        ("idle", idle_frames, [0.0] * IDLE_N),
        ("crawl", crawl_frames, [0.0] * CRAWL_N),
        ("swim", [swim(i) for i in range(SWIM_N)], [0.0] * SWIM_N),
        ("pierce", [pierce(i) for i in range(PIERCE_N)], [0.0] * PIERCE_N),
        ("curl_in", [curl_frame(t) for t in curl_ts], curl_ts),
        ("tun_idle", [tun_base, curl_frame(1.0, bw=17, bh=12)], [1.0, 1.0]),
        ("dehydrated", [dehydrated(i) for i in range(3)], [0.0] * 3),
        ("rear_up", [rear_up(i) for i in range(6)], [0.0] * 6),
        ("turn", [turn(i) for i in range(3)], [0.0] * 3),
        ("reach", [reach(i) for i in range(3)], [0.0] * 3),
        ("rehydrate", [rehydrate(i) for i in range(6)], [0.0] * 6),
        ("fall", [fall(i) for i in range(4)], [0.0] * 4),
        ("crawl_arch", [crawl_arch(i) for i in range(CRAWL_N)], [0.0] * CRAWL_N),
        ("idle_arch", [idle_arch(i) for i in range(ARCH_IDLE_N)], [0.0] * ARCH_IDLE_N),
        ("crawl_dip", [crawl_dip(i) for i in range(CRAWL_N)], [0.0] * CRAWL_N),
        ("idle_dip", [idle_dip(i) for i in range(DIP_IDLE_N)], [0.0] * DIP_IDLE_N),
    ]

    slope_meta = {}
    for sname, src_key, ang in SLOPE_ROWS:
        src_frames = crawl_frames if src_key == "crawl" else idle4_frames
        rot_frames = [rotsprite_body(fr, ang, pivot=SLOPE_PIVOT) for fr in src_frames]
        rows.append((sname, rot_frames, [0.0] * len(rot_frames)))
        slope_meta[sname] = (src_frames, ang, SLOPE_PIVOT)
    rows.append(("tun_roll", tun_roll_frames, [1.0] * TUN_ROLL_N))

    validate_single_component(rows)
    validate_leg_connections(SEGMENTED_JUNCTIONS)
    cols_n = max(len(f) for _, f, _ in rows)
    sheet = np.zeros((F * len(rows), F * cols_n, 4), np.uint8)
    gut = np.zeros_like(sheet)
    ocellus = np.zeros_like(sheet)
    tun_base_gut = gut_mask(tun_base, 1.0)
    for r, (name, frames, ts) in enumerate(rows):
        for c, (fr, t) in enumerate(zip(frames, ts)):
            sl = (slice(r * F, (r + 1) * F), slice(c * F, (c + 1) * F))
            sheet[sl] = fr
            if name in slope_meta:
                src_frames, ang, piv = slope_meta[name]
                src_fr = src_frames[c]
                src_gut = gut_mask(src_fr, 0.0)
                src_oc = ocellus_mask(src_fr, "crawl" if name.startswith("crawl") else "idle", c)
                gut[sl] = rotsprite_gut(src_gut, fr, ang, pivot=piv)
                ocellus[sl] = rotsprite_ocellus(src_oc, fr, ang, pivot=piv)
            elif name == "tun_roll":
                gut[sl] = rotsprite_gut(tun_base_gut, fr, tun_roll_angles[c], pivot=BARREL_PIVOT)
                ocellus[sl] = empty()
            else:
                gut[sl] = gut_mask(fr, t)
                ocellus[sl] = ocellus_mask(fr, name, c)
    _validate_ocellus(rows, ocellus)
    os.makedirs(OUT_DIR, exist_ok=True)
    Image.fromarray(sheet).save(os.path.join(OUT_DIR, "tardigrade_32.png"))
    Image.fromarray(gut).save(os.path.join(OUT_DIR, "tardigrade_gut_32.png"))
    Image.fromarray(ocellus).save(os.path.join(OUT_DIR, "tardigrade_ocellus_32.png"))
    print([(n, len(f)) for n, f, _ in rows])
    write_aseprite(rows, sheet, gut, ocellus)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        prev = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (24, 40, 36, 255))
        prev.alpha_composite(Image.fromarray(sheet))
        g = np.array(Image.fromarray(gut))
        g[..., :3] = (0x7E, 0xA8, 0x4E)
        prev.alpha_composite(Image.fromarray(g))
        oc = np.array(Image.fromarray(ocellus))
        oc[..., :3] = (0x1A, 0x07, 0x04)
        prev.alpha_composite(Image.fromarray(oc))
        prev.resize((prev.width * 5, prev.height * 5), Image.NEAREST).save(out)


# Playback rates mirrored from TardigradeSprite.ANIMS (curl_in is driven by
# code; 14 fps here just to preview it in Aseprite).
ANIM_FPS = {"idle": 4, "crawl": 12, "swim": 8, "pierce": 18, "curl_in": 14,
            "tun_idle": 2, "dehydrated": 3, "rear_up": 5, "turn": 14,
            "reach": 8, "rehydrate": 9, "fall": 10,
            "crawl_arch": 12, "idle_arch": 4, "crawl_dip": 12, "idle_dip": 4,
            "crawl_up_gentle": 12, "idle_up_gentle": 4,
            "crawl_up": 12, "idle_up": 4, "crawl_up_steep": 12, "idle_up_steep": 4,
            "crawl_down_gentle": 12, "idle_down_gentle": 4,
            "crawl_down": 12, "idle_down": 4, "crawl_down_steep": 12, "idle_down_steep": 4,
            "tun_roll": 12}
TAG_RGB = [(0x4E, 0xA8, 0x7E), (0xDE, 0x8B, 0x35), (0x3E, 0x7E, 0xC8),
           (0xC8, 0x3E, 0x3E), (0x9C, 0x54, 0x22), (0x6E, 0x38, 0x16)]


def write_aseprite(rows, sheet, gut, ocellus):
    """Same frames as the PNG atlas, as a layered, tagged .aseprite file:
    one tag per animation (row), layers body + gut + ocellus (tinted in-engine)."""
    frames, durs, tags = [], [], []
    for r, (name, fr, _) in enumerate(rows):
        start = len(frames)
        for c in range(len(fr)):
            sl = (slice(r * F, (r + 1) * F), slice(c * F, (c + 1) * F))
            frames.append([sheet[sl].copy(), gut[sl].copy(), ocellus[sl].copy()])
            durs.append(round(1000.0 / ANIM_FPS[name]))
        tags.append((name, start, len(frames) - 1, TAG_RGB[r % len(TAG_RGB)]))
    pal = [(0, 0, 0, 0)] + [(*v, 255) for v in P.values()]
    out = os.path.join(ROOT, "assets", "aseprite_src", "tardigrade_32.aseprite")
    aseprite_writer.write(out, F, F, ["body", "gut", "ocellus"], frames, durs, tags, pal)
    info = aseprite_writer.read_summary(out)
    assert info["frames"] == len(frames) and info["layers"] == ["body", "gut", "ocellus"]
    assert [t[0] for t in info["tags"]] == [n for n, _, _ in rows]
    print("aseprite:", info["frames"], "frames,", info["cels"], "cels,", len(info["tags"]), "tags")


if __name__ == "__main__":
    build()
