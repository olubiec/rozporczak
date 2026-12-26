#!/usr/bin/env python3
"""Swiecaca grzybnia + zarodniki (16x16) zamiast grzybkow z kapeluszem.

W skali niesporczaka (1 px ~ 14 um) kapelusz grzyba bylby wiekszy niz caly ekran
(docs/research/HABITAT_RESEARCH.md §2), wiec zrodlem cieplego swiatla w Podlozu jest grzybnia:
klebek strzepek 1 px wyrastajacy z podloza i kilka swiecacych zarodnikow (2x2 / 1x1).

Uzycie: python3 tools/generators/build_glow_mycelium.py
"""
import math
import os
import random

from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites", "props")

HYPHA = (170, 186, 164, 230)      # #AABAA4
HYPHA_DIM = (96, 112, 98, 190)    # strzepki w cieniu
BASE = (46, 32, 25, 255)          # #2E2019 torf pod grzybnia

VARIANTS = {
    "glow_mycelium_teal.png": ((111, 240, 216, 255), (214, 255, 246, 255)),   # #6FF0D8 / #D6FFF6
    "glow_mycelium_amber.png": ((255, 182, 72, 255), (255, 240, 196, 255)),   # #FFB648 / #FFF0C4
}


def put(img, x, y, c):
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def build(name, glow, core, seed):
    rng = random.Random(seed)
    img = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    # grudka podloza
    for x in range(4, 12):
        put(img, x, 15, BASE)
    for x in range(6, 10):
        put(img, x, 14, BASE)
    tips = []
    # 5 strzepek rozchodzacych sie wachlarzem w gore
    for i in range(5):
        ang = -math.pi / 2 + (i - 2) * 0.42 + rng.uniform(-0.12, 0.12)
        x, y = 8.0, 14.0
        length = rng.randint(7, 11)
        for k in range(length):
            ang += rng.uniform(-0.25, 0.25)
            x += math.cos(ang)
            y += math.sin(ang)
            put(img, int(round(x)), int(round(y)), HYPHA if k > 2 else HYPHA_DIM)
            # krotkie odgalezienie
            if k == length // 2 and rng.random() < 0.6:
                bx = int(round(x + math.cos(ang + 1.2) * 2))
                by = int(round(y + math.sin(ang + 1.2) * 2))
                put(img, bx, by, HYPHA_DIM)
        tips.append((int(round(x)), int(round(y))))
    # swiecace zarodniki na czubkach: 2x2 z jasnym rdzeniem albo 1 px
    for i, (tx, ty) in enumerate(tips):
        if i % 2 == 0:
            # duzy zarodnik: krzyzyk 3x3 z jasnym rdzeniem
            for dx, dy in ((0, -1), (-1, 0), (1, 0), (0, 1)):
                put(img, tx + dx, ty - 1 + dy, glow)
            put(img, tx, ty - 1, core)
        else:
            put(img, tx, ty - 1, glow)
            put(img, tx + 1, ty - 1, glow)
    img.save(os.path.join(OUT, name))


if __name__ == "__main__":
    for i, (name, (glow, core)) in enumerate(VARIANTS.items()):
        build(name, glow, core, 77 + i * 13)
        print("wrote", name)
