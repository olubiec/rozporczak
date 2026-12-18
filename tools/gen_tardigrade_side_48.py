"""Static side-view tardigrade, 48x32 frame, "dark-field specimen" style.

See docs/TARDIGRADE_CONCEPT.md. Facing right.
Outputs:
  assets/sprites/player/concept/tardigrade_side_48.png          (48x32, transparent)
  assets/sprites/player/concept/tardigrade_side_48_preview.png  (8x, on game background)
"""
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import os

W, H = 48, 32
ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT_DIR = os.path.join(ROOT, "assets/sprites/player/concept")

def hx(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i + 2], 16) for i in (0, 2, 4))

C = {
    "out_top": hx("7A3B18"), "out_bot": hx("421E12"),
    "fold": hx("A64E22"), "deep": hx("C2662A"), "base": hx("DE8B35"),
    "mid": hx("EBA64C"), "light": hx("F5BE62"), "rim": hx("FFD98A"),
    "cream": hx("FFF0C2"),
    "gut_d": hx("6E6428"), "gut": hx("8C7E36"),
    "leg_far": hx("A64E22"), "leg_far_l": hx("C2662A"),
}

yy, xx = np.mgrid[0:H, 0:W].astype(float)

def ell(cx, cy, rx, ry):
    return ((xx - cx) / rx) ** 2 + ((yy - cy) / ry) ** 2 <= 1.0

def capsule(x0, y0, x1, y1, r):
    p = np.stack([xx, yy], -1)
    a, b = np.array([x0, y0]), np.array([x1, y1])
    t = np.clip(((p - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)
    d = np.linalg.norm(p - (a + t[..., None] * (b - a)), axis=-1)
    return d <= r

GROUND = 29          # claw tips rest on row 29
BELLY = 22           # flat-ish belly line

# ---- body silhouette: heavy barrel, highest mid-body, no neck ----
body = (ell(11.5, 16, 6, 6) | ell(18.5, 14, 8, 8) | ell(26.5, 14, 8, 8)
        | ell(34, 16.5, 6.2, 5.8) | ell(40, 18.5, 3.4, 2.8))
body &= yy <= BELLY
# soften belly corners
body &= ~((yy >= BELLY - 1) & ((xx < 9) | (xx > 40)))

# ---- legs (near side), stubby lobes ----
near_legs = [(34, 2.4), (26.5, 2.4), (19, 2.4)]
far_legs = [(37, 2.2), (29.5, 2.2), (22, 2.2)]
leg_near = np.zeros_like(body)
leg_far = np.zeros_like(body)
for x, r in near_legs:
    leg_near |= capsule(x, BELLY - 2, x + 0.6, GROUND - 2.2, r)
for x, r in far_legs:
    leg_far |= capsule(x, BELLY - 3, x + 0.6, GROUND - 2.8, r - 0.3)
# 4th pair: rear, angled back and down (grasping anchor)
leg_near |= capsule(9.5, 19, 5.5, GROUND - 2.2, 2.4)
leg_far |= capsule(12, 19, 9, GROUND - 2.8, 2.0)
leg_far &= ~(body | leg_near)

silh = body | leg_near

# ---- shading: dark-field = bright edges, denser center, top light ----
dist = ndi.distance_transform_edt(silh)
img = np.zeros((H, W, 4), np.uint8)

def put(mask, col):
    img[mask, :3] = col
    img[mask, 3] = 255

# far legs first (behind), dimmer
put(leg_far, C["leg_far"])
fe = leg_far & ~ndi.binary_erosion(leg_far)
put(fe & (yy < GROUND - 3), C["out_bot"])

# body + near legs ramp
ramp = [C["deep"], C["base"], C["mid"], C["light"]]
top_bias = np.clip((19 - yy) / 11, 0, 1)            # brighter on back
edge_glow = np.clip(1.6 - dist * 0.45, 0, 1)        # translucent edge
val = 0.25 + 0.55 * top_bias + 0.45 * edge_glow - 0.25 * (yy > BELLY - 3)
bayer = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0
dith = bayer[(yy.astype(int) % 4), (xx.astype(int) % 4)]
idx = np.clip((val * len(ramp) + (dith - 0.5) * 0.15).astype(int), 0, len(ramp) - 1)
for i, col in enumerate(ramp):
    put(silh & (idx == i), col)
# legs a touch deeper than body
legs_only = leg_near & ~body
put(legs_only & (idx >= 2), C["base"])
put(legs_only & (yy >= GROUND - 4), C["deep"])

# ---- internal anatomy seen through ----
# gut: soft olive blob, low in mid-body (not a stripe)
gut = ell(23, 17.5, 5.0, 2.0) | ell(28.5, 17.5, 2.6, 1.6)
gut &= dist >= 2.5
put(gut, C["gut"])
put(gut & (yy >= 19), C["gut_d"])
# storage cells drifting
for (x, y) in [(15, 13), (20, 11), (12, 17), (30, 12), (17, 18), (26, 20)]:
    if silh[y, x] and not gut[y, x]:
        put(np.zeros_like(silh) | ((xx == x) & (yy == y)), C["cream"])
# buccal apparatus: stylets (bright line) + pharyngeal bulb (ring)
for x in range(37, 42):
    img[18, x, :3] = C["cream"]; img[18, x, 3] = 255
for (x, y) in [(34, 17), (35, 17), (33, 18), (36, 18), (34, 19), (35, 19)]:
    img[y, x, :3] = C["rim"]
img[18, 34, :3] = C["fold"]; img[18, 35, :3] = C["fold"]
# eyespot: muted, inside head
img[15, 37, :3] = C["fold"]

# ---- cuticle folds on back (short arcs, loaf rhythm) ----
for fx in (16, 23, 31):
    col_top = int(np.argmax(silh[:, fx]))
    for k in range(1, 3):
        img[col_top + k, fx, :3] = C["fold"]
# belly creases where legs join
for x, _ in near_legs:
    img[BELLY - 1, int(x) - 2, :3] = C["fold"]

# ---- outline (outside silhouette), two-tone ----
outline = ndi.binary_dilation(silh, structure=np.ones((3, 3))) & ~silh & ~leg_far
outline &= ~ndi.binary_dilation(silh, structure=np.array([[0,0,0],[0,1,0],[0,0,0]]))
o = ndi.binary_dilation(silh) & ~silh   # 4-connected, crisper
o &= ~leg_far | (yy < BELLY)
put(o & (yy < 17), C["out_top"])
put(o & (yy >= 17), C["out_bot"])

# ---- dark-field rim light: 1px inside the top edge ----
inner_edge = silh & ~ndi.binary_erosion(silh)
rim = inner_edge & (yy < 15) & (xx > 7)
put(rim, C["rim"])
# snout edge glow
put(inner_edge & ell(41, 18, 2.4, 2.4) & (yy < 18), C["rim"])

# mouth ring at snout tip
img[18, 43, :3] = C["out_bot"]; img[18, 43, 3] = 255
img[19, 43, :3] = C["out_bot"]; img[19, 43, 3] = 255
img[17, 43, :3] = C["fold"]; img[20, 42, :3] = C["fold"]

# ---- claws: double hook, glowing (calcified / autofluorescent) ----
def claws(x, y, forward=1):
    pts = [(x + forward, y), (x + 2 * forward, y + 1), (x - forward * 0, y + 1)]
    for (px, py) in pts:
        if 0 <= px < W and 0 <= py < H:
            img[py, px, :3] = C["cream"]; img[py, px, 3] = 255
for x, _ in near_legs:
    claws(int(x + 0.6), GROUND - 1)
claws(4, GROUND - 1, forward=-1)
for x, _ in far_legs:
    img[GROUND - 1, int(x) + 2, :3] = C["light"]; img[GROUND - 1, int(x) + 2, 3] = 255

Image.fromarray(img, "RGBA").save(os.path.join(OUT_DIR, "tardigrade_side_48.png"))

# ---- preview on game background ----
S = 8
bg = Image.new("RGBA", (W * S + 64, H * S + 40), hx("080E0B") + (255,))
g = Image.new("RGBA", bg.size, (0, 0, 0, 0))
gp = g.load()
for y in range(bg.size[1]):
    for x in range(bg.size[0]):
        gy = (GROUND + 1) * S + 20
        if y >= gy:
            gp[x, y] = hx("2E241C") + (255,)
        elif y >= gy - 6:
            gp[x, y] = (hx("4E8A48") if (x // 8) % 3 else hx("2D5935")) + (255,)
bg = Image.alpha_composite(bg, g)
spr = Image.fromarray(img, "RGBA").resize((W * S, H * S), Image.NEAREST)
bg.alpha_composite(spr, (32, 20))
# 1x actual-size inset
bg.alpha_composite(Image.fromarray(img, "RGBA").resize((W * 2, H * 2), Image.NEAREST), (bg.size[0] - W * 2 - 8, 8))
bg.save(os.path.join(OUT_DIR, "tardigrade_side_48_preview.png"))
print("ok")
