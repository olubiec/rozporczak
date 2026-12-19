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
See docs/reference/NIESPORCZAK_REFERENCJE.md for the reference data.

Outputs tardigrade_32.png and tardigrade_gut_32.png (white oval, alpha ~50%,
tinted in-engine through modulate), plus tardigrade_32.aseprite with the same
frames: layers body + gut, one tag per animation, per-frame durations. Run from anywhere:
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


# Anatomy details from the reference (sec. 5): eyespot on the head, mouth
# opening at the snout tip, claws on every foot (front claws point forward,
# the 4th pair points backward and grips with rear-facing claws).
_px(25, 11, "dk")                      # eyespot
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


# ---------------------------------------------------------------- idle / crawl / swim
IDLE_N = 8  # 2 s loop: slow settle, a sniff (head dips), one front-foot tap


def idle(i):
    sink = [0, 0, 0, 1, 1, 1, 0, 0][i]
    nod = [0, 0, 1, 1, 0, 0, 0, 0][i]
    tap = 1 if i == 5 else 0  # L1 lifts and re-plants in place
    head = cols(body, range(23, F))
    trunk = cols(body, range(0, 23))
    lg = compose(LEG_4, LEG_FAR, LEG_3, LEG_2, shift(LEG_1, 0, -tap))
    return compose(lg, shift(trunk, 0, sink), shift(head, 0, sink + nod))


# Metachronal wave (Anderson et al. 2024): each leg swings for 2 of 9 frames
# (duty ~0.78), then sweeps back while planted. Lateral legs swing rear to
# front L3 -> L2 -> L1 a third of a cycle apart; the far-side leg runs in
# antiphase; the 4th pair steps between them. Footfalls land on frames 0/3/6,
# which is where the engine fires the three body pulses of a cycle.
CRAWL_N = 9
CRAWL_OFFSETS = [(LEG_3, 0), (LEG_2, 3), (LEG_1, 6), (LEG_4, 4), (LEG_FAR, 8)]
# phase -> (dx, lift): swing 0..1, stance 2..8 sweeps +3 -> -3 under the body.
# Stride 6 px at crawl_speed 16 px/s -> cycle 0.48 s (18.75 fps): a planted foot
# moves back exactly as fast as the ground (v * stance = 16 * 0.37 = 6 px).
CRAWL_PHASE = [(-1, 1), (2, 1), (3, 0), (2, 0), (1, 0), (0, 0), (-1, 0), (-2, 0), (-3, 0)]
CRAWL_BOB = [0, 1, 0, 0, 1, 0, 0, 1, 0]  # body sinks a pixel after each footfall


def crawl(i):
    layers = []
    for leg, off in CRAWL_OFFSETS:
        dx, up = CRAWL_PHASE[(i - off) % CRAWL_N]
        layers.append(shift(leg, dx, -up))
    return compose(*layers, shift(body, 0, CRAWL_BOB[i]))


# Swimming: legs paddle in a rear-to-front wave with a bigger stroke than on
# the ground (no stance phase - a leg pulled "up" retracts into the body),
# the body rocks along with the strokes.
SWIM_N = 6
SWIM_OFFSETS = [(LEG_4, 0), (LEG_3, 1), (LEG_2, 2), (LEG_1, 3), (LEG_FAR, 4)]
SWIM_PHASE = [(-1, 0), (0, 1), (1, 2), (1, 1), (0, 0), (-1, 0)]
SWIM_BOB = [0, 0, 1, 1, 0, 0]


def swim(i):
    layers = []
    for leg, off in SWIM_OFFSETS:
        dx, up = SWIM_PHASE[(i - off) % SWIM_N]
        layers.append(shift(leg, dx, -up))
    head = cols(body, range(23, F))
    trunk = cols(body, range(0, 23))
    b = SWIM_BOB[i]
    return compose(*layers, shift(trunk, 0, b), shift(head, 0, b + [0, 0, 0, -1, 0, 0][i]))


# Falling: all legs spread and flail, head up.
def fall(i):
    la = shift(LEG_A, [0, 1, 0, -1][i], -[1, 0, 1, 2][i])
    lb = shift(LEG_B, [0, -1, 0, 1][i], -[1, 2, 1, 0][i])
    b = bend_front(body, 16, [1, 2, 1, 1][i])
    return outline(compose(la, lb, b))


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
    reach = [0, 0, 2, 3, 3, 1][i]
    brace = [0, 0, 1, 1, 1, 0][i]  # L1 plants forward for the lunge
    b = shift(stretch_front(body, 23, reach), back, sink)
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
        lw = max(4, int(round(w * 0.9)))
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
                    food = _hash(x, y) % 4 == 0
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


# ---------------------------------------------------------------- sheet
def build():
    curl_ts = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]
    rows = [
        ("idle", [idle(i) for i in range(IDLE_N)], [0.0] * IDLE_N),
        ("crawl", [crawl(i) for i in range(CRAWL_N)], [0.0] * CRAWL_N),
        ("swim", [swim(i) for i in range(SWIM_N)], [0.0] * SWIM_N),
        ("pierce", [pierce(i) for i in range(PIERCE_N)], [0.0] * PIERCE_N),
        ("curl_in", [curl_frame(t) for t in curl_ts], curl_ts),
        ("tun_idle", [curl_frame(1.0), curl_frame(1.0, bw=17, bh=12)], [1.0, 1.0]),
        ("dehydrated", [dehydrated(i) for i in range(3)], [0.0] * 3),
        ("rear_up", [rear_up(i) for i in range(6)], [0.0] * 6),
        ("turn", [turn(i) for i in range(3)], [0.0] * 3),
        ("reach", [reach(i) for i in range(3)], [0.0] * 3),
        ("rehydrate", [rehydrate(i) for i in range(6)], [0.0] * 6),
        ("fall", [fall(i) for i in range(4)], [0.0] * 4),
    ]
    cols_n = max(len(f) for _, f, _ in rows)
    sheet = np.zeros((F * len(rows), F * cols_n, 4), np.uint8)
    gut = np.zeros_like(sheet)
    for r, (_, frames, ts) in enumerate(rows):
        for c, (fr, t) in enumerate(zip(frames, ts)):
            sheet[r * F:(r + 1) * F, c * F:(c + 1) * F] = fr
            gut[r * F:(r + 1) * F, c * F:(c + 1) * F] = gut_mask(fr, t)
    os.makedirs(OUT_DIR, exist_ok=True)
    Image.fromarray(sheet).save(os.path.join(OUT_DIR, "tardigrade_32.png"))
    Image.fromarray(gut).save(os.path.join(OUT_DIR, "tardigrade_gut_32.png"))
    print([(n, len(f)) for n, f, _ in rows])
    write_aseprite(rows, sheet, gut)
    if "--preview" in sys.argv:
        out = sys.argv[sys.argv.index("--preview") + 1]
        prev = Image.new("RGBA", (sheet.shape[1], sheet.shape[0]), (24, 40, 36, 255))
        prev.alpha_composite(Image.fromarray(sheet))
        g = np.array(Image.fromarray(gut))
        g[..., :3] = (0x7E, 0xA8, 0x4E)
        prev.alpha_composite(Image.fromarray(g))
        prev.resize((prev.width * 5, prev.height * 5), Image.NEAREST).save(out)


# Playback rates mirrored from TardigradeSprite.ANIMS (curl_in is driven by
# code; 14 fps here just to preview it in Aseprite).
ANIM_FPS = {"idle": 4, "crawl": 12, "swim": 8, "pierce": 18, "curl_in": 14,
            "tun_idle": 2, "dehydrated": 3, "rear_up": 5, "turn": 14,
            "reach": 8, "rehydrate": 9, "fall": 10}
TAG_RGB = [(0x4E, 0xA8, 0x7E), (0xDE, 0x8B, 0x35), (0x3E, 0x7E, 0xC8),
           (0xC8, 0x3E, 0x3E), (0x9C, 0x54, 0x22), (0x6E, 0x38, 0x16)]


def write_aseprite(rows, sheet, gut):
    """Same frames as the PNG atlas, as a layered, tagged .aseprite file:
    one tag per animation (row), layers body + gut (tinted in-engine)."""
    frames, durs, tags = [], [], []
    for r, (name, fr, _) in enumerate(rows):
        start = len(frames)
        for c in range(len(fr)):
            sl = (slice(r * F, (r + 1) * F), slice(c * F, (c + 1) * F))
            frames.append([sheet[sl].copy(), gut[sl].copy()])
            durs.append(round(1000.0 / ANIM_FPS[name]))
        tags.append((name, start, len(frames) - 1, TAG_RGB[r % len(TAG_RGB)]))
    pal = [(0, 0, 0, 0)] + [(*v, 255) for v in P.values()]
    out = os.path.join(ROOT, "assets", "aseprite_src", "tardigrade_32.aseprite")
    aseprite_writer.write(out, F, F, ["body", "gut"], frames, durs, tags, pal)
    info = aseprite_writer.read_summary(out)
    assert info["frames"] == len(frames) and info["layers"] == ["body", "gut"]
    assert [t[0] for t in info["tags"]] == [n for n, _, _ in rows]
    print("aseprite:", info["frames"], "frames,", info["cels"], "cels,", len(info["tags"]), "tags")


if __name__ == "__main__":
    build()
