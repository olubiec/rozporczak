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

GROUND = 29
BELLY = 20

# ---- simple plump bear-like body: one rounded loaf + blunt snout ----
body = (ell(20, 13, 14, 8) | ell(31, 14, 9, 7.5) | ell(39, 16.5, 5, 4.6) | ell(42.5, 17.5, 2.8, 2.6))
body &= yy <= BELLY
body &= ~((yy >= BELLY - 1) & ((xx < 9) | (xx > 42)))

# ---- 4 pairs of short thick stump legs, evenly spaced, all vertical ----
near_x = [10.5, 18.5, 26.5, 34]
far_x = [14.5, 22.5, 30.5, 38]
leg_near = np.zeros_like(body); leg_far = np.zeros_like(body)
for x in near_x:
    leg_near |= capsule(x, BELLY - 3, x, GROUND - 2, 2.3)
for x in far_x:
    leg_far |= capsule(x, BELLY - 3, x, GROUND - 3, 1.9)
leg_far &= ~(body | leg_near)
silh = body | leg_near

dist = ndi.distance_transform_edt(silh)
img = np.zeros((H, W, 4), np.uint8)
def put(mask, col):
    img[mask, :3] = col; img[mask, 3] = 255

put(leg_far, C["leg_far"])
ramp = [C["deep"], C["base"], C["mid"], C["light"]]
top_bias = np.clip((19 - yy) / 11, 0, 1)
val = 0.15 + 0.85 * top_bias
idx = np.clip((val * len(ramp)).astype(int), 0, len(ramp) - 1)
for i, col in enumerate(ramp):
    put(silh & (idx == i), col)
# legs: flat base tone with darker foot
legs_only = leg_near & ~body
put(legs_only, C["base"])
put(legs_only & (xx < np.array(near_x)[np.argmin(np.abs(xx[..., None] - np.array(near_x)), -1)] - 0.5), C["deep"])
put(legs_only & (yy >= GROUND - 3), C["deep"])

# soft translucent gut hint + a few cells
gut = ell(24, 15.5, 4.5, 1.8) & (dist >= 2.5)
put(gut, C["gut"])
for (x, y) in [(15, 10), (21, 8), (29, 9), (13, 14)]:
    if silh[y, x]:
        img[y, x, :3] = C["cream"]
# dorsal folds: 3 short marks
for fx in (14, 22, 30):
    top = int(np.argmax(silh[:, fx]))
    for k in range(2, 4):
        img[top + k, fx, :3] = C["fold"]

# outline
o = ndi.binary_dilation(silh) & ~silh
o &= ~leg_far | (yy < BELLY)
put(o & (yy < 15), C["out_top"])
put(o & (yy >= 15), C["out_bot"])
# rim light along top edge
inner = silh & ~ndi.binary_erosion(silh)
put(inner & (yy < 11) & (xx > 8), C["rim"])
# face: tiny muted eye + mouth dot
img[14, 38, :3] = C["out_bot"]
img[18, 44, :3] = C["out_bot"]; img[18, 44, 3] = 255
# claws: two cream pixels per foot
for x in near_x:
    for dx in (-1, 1):
        img[GROUND - 1, int(round(x)) + dx, :3] = C["cream"]; img[GROUND - 1, int(round(x)) + dx, 3] = 255
for x in far_x:
    img[GROUND - 2, int(round(x)), :3] = C["light"]; img[GROUND - 2, int(round(x)), 3] = 255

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
