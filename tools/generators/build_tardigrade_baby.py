#!/usr/bin/env python3
"""Mlody niesporczak do norki: osobny, maly rysunek 18x12 (zmniejszony dorosly gubil oko i nogi).

Mlode sa bledsze i bardziej przezroczyste niz dorosle, a w brzuchu widac glony.
Klatki w rzedzie: 0-1 bezruch (oddech), 2-5 chod. Stopy na y=11, srodek x=8.
Uruchom: python3 tools/generators/build_tardigrade_baby.py
"""
import os
import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(ROOT, "assets", "sprites", "player", "tardigrade_baby.png")
W, H = 18, 12
PAL = {"o": (0x7A, 0x52, 0x36, 255), "a": (0xEC, 0xCB, 0x94, 235), "h": (0xFF, 0xF0, 0xC8, 245),
       "s": (0xC9, 0x96, 0x62, 240), "g": (0xB9, 0xBE, 0x78, 235), "d": (0xA8, 0x78, 0x50, 240),
       "e": (0x2A, 0x0F, 0x08, 255), "c": (0xFF, 0xF8, 0xE4, 255)}

BODY = """
..................
.....hhhh.........
...hhahhshhh......
..hasaagsahhhh....
.aasaggsagsahhh...
.aasaggsagsaaea...
.aasaaasaasaaaa...
.sasssassassaas...
"""
# noga: (x biodra, przesuniecie stopy w kolejnych klatkach chodu, uniesienie)
NEAR = (2, 5, 8, 11)
STEP = ((1, 0), (0, 0), (-1, 0), (0, 1))


def frame(i):
    walk = i >= 2
    im = np.full((H, W), ".", "<U1")
    dy = 1 if i == 1 else 0
    rows = BODY.strip("\n").split("\n")
    for far in (True, False):
        for k, x in enumerate(NEAR):
            dx, up = STEP[(i - 2 + k * 3 + (2 if far else 0)) % 4] if walk else (0, 0)
            x0 = x + (0 if not far else 1 if k == 3 else 2)  # przednia dalsza nie wystaje jak traba
            for y in (8, 9 - up):
                for w in (0, 1):
                    im[y, x0 + w + (dx if y > 8 else 0)] = "d" if far else "a"
            if not far:
                im[10 - up, x0 + dx] = im[10 - up, x0 + dx + 1] = "c"
        if far:
            continue
    body = np.array([list(r) for r in rows])
    for y in range(len(rows)):
        for x in range(W):
            if body[y, x] != ".":
                im[y + dy, x] = body[y, x]
    out = im.copy()
    for y in range(H):
        for x in range(W):
            if im[y, x] == "." and any(0 <= y + b < H and 0 <= x + a < W and im[y + b, x + a] != "."
                                       for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                out[y, x] = "o"
    return out


sheet = Image.new("RGBA", (W * 6, H))
for i in range(6):
    f = frame(i)
    for y in range(H):
        for x in range(W):
            if f[y, x] != ".":
                sheet.putpixel((i * W + x, y), PAL[f[y, x]])
sheet.save(OUT)
print("ok", OUT)
