#!/usr/bin/env python3
"""Obiekty swiata w skali mikro (docs/WORLD_REDESIGN.md, czesc II).

python3 tools/generators/build_micro_props.py [katalog_wyjsciowy]

Zasada: kazda rzecz do interakcji ma ciemny obrys 1 px i kolor, ktorego nie uzywa tkanka.
Podstawa sprajtu to dolna krawedz (obiekt lezy na ziemi i jest w nia lekko wcisniety).
"""
import math
import sys
from pathlib import Path

from PIL import Image

OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[2] / "assets/sprites/props"
INK = (9, 13, 20, 255)


def hx(h, a=255):
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


class Cv:
    def __init__(self, w, h):
        self.im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        self.w, self.h = w, h

    def px(self, x, y, c):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < self.w and 0 <= y < self.h:
            self.im.putpixel((x, y), c)

    def get(self, x, y):
        return self.im.getpixel((x, y)) if 0 <= x < self.w and 0 <= y < self.h else (0, 0, 0, 0)

    def ball(self, cx, cy, r, ramp, squash=1.0):
        """Kula z 4 tonow, swiatlo z lewej-gory."""
        for y in range(self.h):
            for x in range(self.w):
                dx, dy = (x - cx) / r, (y - cy) / (r * squash)
                d = dx * dx + dy * dy
                if d <= 1.0:
                    l = -0.55 * dx - 0.75 * dy
                    t = 0 if l < -0.45 else 1 if l < 0.1 else 2 if l < 0.62 else 3
                    self.px(x, y, ramp[t])

    def line(self, x0, y0, x1, y1, c):
        n = int(max(abs(x1 - x0), abs(y1 - y0), 1) * 2)
        for i in range(n + 1):
            self.px(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n, c)

    def outline(self, c=INK):
        src = self.im.copy()
        for y in range(self.h):
            for x in range(self.w):
                if src.getpixel((x, y))[3] == 0:
                    for ox, oy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        a, b = x + ox, y + oy
                        if 0 <= a < self.w and 0 <= b < self.h and src.getpixel((a, b))[3] > 200:
                            self.im.putpixel((x, y), c)
                            break


def sheet(frames, name):
    w, h = frames[0].w, frames[0].h
    im = Image.new("RGBA", (w * len(frames), h), (0, 0, 0, 0))
    for i, f in enumerate(frames):
        im.paste(f.im, (i * w, 0))
    im.save(OUT / name)


POLLEN = [hx("b8741a"), hx("f0b52c"), hx("ffe36e"), hx("fffbd8")]
ALGAE = [hx("0f7a5c"), hx("26c48a"), hx("5cf0b4"), hx("e2fff0")]
DIATOM = [hx("5a86a8"), hx("a8dcec"), hx("e4fbff"), hx("ffffff")]
SPORE = [hx("7a2f9a"), hx("c65ae0"), hx("f0a0ff"), hx("fff0ff")]


def pollen(k):
    """Ziarno pylku: kula z kolcami i porem, jedno- lub dwuziarnowe."""
    c = Cv(16, 16)
    grains = [[(8, 10, 4.6)], [(5.4, 11, 3.6), (11, 10.6, 3.9)], [(8, 9.6, 4.9)]][k]
    for gx, gy, r in grains:
        for i in range(9):
            a = math.tau * i / 9 + k * 0.4
            c.line(gx, gy, gx + math.cos(a) * (r + 1.5), gy + math.sin(a) * (r + 1.5), POLLEN[1 if i % 2 else 2])
        c.ball(gx, gy, r, POLLEN)
        for ox, oy in ((-1, 1), (1.6, -0.6), (1, 2)):
            c.px(gx + ox, gy + oy, POLLEN[0])
    c.outline()
    return c


def algae(k):
    """Kolonia kulistych komorek: rozna liczba i uklad, lezy plasko."""
    c = Cv(16, 16)
    cells = [
        [(4.5, 12, 2.6), (11.5, 11.8, 2.8), (8, 10, 3.4)],
        [(3.6, 12.6, 2.1), (12, 12.2, 2.5), (7.8, 12, 2.6), (10, 8.6, 2.2)],
        [(5, 11, 3.5), (11, 12, 2.6)],
    ][k]
    for x, y, r in cells:
        c.ball(x, y, r, ALGAE)
        c.px(x + 0.6, y + 0.8, ALGAE[0])
    c.outline()
    return c


def diatom(k):
    """Pancerzyk okrzemki lezacy na boku: lodka, dysk albo lancuszek."""
    c = Cv(16, 16)
    if k == 0:
        for x in range(1, 15):
            t = (x - 7.5) / 7.0
            hgt = 3.2 * math.sqrt(max(0.0, 1 - t * t)) + 0.4
            for y in range(16):
                d = y - (11.5 + 1.2 * t)
                if abs(d) <= hgt:
                    c.px(x, y, DIATOM[3] if d < -hgt * 0.45 else (DIATOM[1] if x % 2 else DIATOM[2]))
            c.px(x, 11.5 + 1.2 * t, DIATOM[0])
    elif k == 1:
        c.ball(8, 10, 4.7, DIATOM, 0.95)
        for i in range(8):
            a = math.tau * i / 8
            c.line(8 + 2 * math.cos(a), 10 + 2 * math.sin(a), 8 + 3.6 * math.cos(a), 10 + 3.6 * math.sin(a), DIATOM[0])
        c.px(8, 10, DIATOM[3])
    else:
        for i in range(4):
            x0 = 1 + i * 3.6
            y0 = 12 - (i % 2) * 2
            for x in range(3):
                for y in range(4):
                    c.px(x0 + x, y0 - y + 1, DIATOM[3] if y == 3 else (DIATOM[1] if x == 2 else DIATOM[2]))
    c.outline()
    return c


def spore(k):
    """Tetrada zarodnikow w fiolecie magenty (turkus zostaje dla wody)."""
    c = Cv(16, 16)
    pts = [
        [(5.6, 11.4, 3), (10.6, 11.4, 3), (8, 8, 3)],
        [(5, 12, 2.6), (10.6, 11, 3.6)],
        [(4, 12.6, 2), (8, 12, 2.6), (12, 12.4, 2.2), (9.6, 8.6, 2)],
    ][k]
    for x, y, r in pts:
        c.ball(x, y, r, SPORE)
    c.outline()
    return c


def field(balls, x, y):
    """Metakule: > 1 wewnatrz."""
    return sum(r * r / max(0.01, (x - bx) ** 2 + (y - by) ** 2) for bx, by, r in balls)


def burrow():
    """Norka: zlepek pekatych pecherzykow; najwiekszy pekl i w srodku swieci cieplo.
    Brak podlogi i scian: miekkie faldy blony, pajeczyna nitek i krople."""
    w, h = 60, 40
    c = Cv(w, h)
    body = [(27, 24, 12.5), (43, 28, 7.5), (12, 30, 6.5), (36, 13, 5.5), (52, 35, 4), (18, 14, 3.6)]
    hole = [(26, 27, 8.6), (36, 30, 5.2), (18, 31, 4.6)]
    film = [hx("33285c"), hx("5f4f96"), hx("a08cd6"), hx("e6d6ff")]
    warm = [hx("2c1022"), hx("6a2432"), hx("b4522f"), hx("f0a04a"), hx("ffdc90")]
    for y in range(h):
        for x in range(w):
            f = field(body, x + 0.5, y + 0.5)
            if f < 1.0:
                continue
            q = field(hole, x + 0.5, y + 0.5)
            if q > 1.0:
                t = min(4, int((q - 1.0) * 1.25 + ((x * 3 + y * 5) % 4) * 0.12))
                c.px(x, y, warm[t])
                continue
            gx = field(body, x + 1.5, y + 0.5) - field(body, x - 0.5, y + 0.5)
            gy = field(body, x + 0.5, y + 1.5) - field(body, x + 0.5, y - 0.5)
            n = math.hypot(gx, gy) or 1.0
            lit = (gx * 0.55 + gy * 0.8) / n  # gradient w strone srodka
            if q > 0.82:
                t = 3 if lit < 0.2 else 2  # warga otworu
            elif f < 1.16:
                t = 3 if lit > 0.45 else (2 if lit > -0.1 else 1)
            else:
                t = 1 if lit > 0.2 else 0
                if (int(x * 0.9 + y * 0.4) % 7 == 0) ^ (int(x * 0.3 - y * 0.8) % 6 == 0):
                    t += 1
            c.px(x, y, film[t])
    # sprezyste nitki przez otwor: legowisko wisi, a nie stoi
    for x0, y0, x1, y1, sag in ((12, 27, 40, 29, 6), (15, 24, 38, 33, 4), (14, 32, 33, 22, 3)):
        for i in range(60):
            t = i / 59
            x, y = x0 + (x1 - x0) * t, y0 + (y1 - y0) * t + math.sin(t * math.pi) * sag
            if field(hole, x, y) > 1.02:
                c.px(x, y, hx("ffeec0") if i % 9 < 4 else hx("d98a48"))
    dew = [hx("1f6f8a"), hx("3fb4c8"), hx("9aeef6"), hx("ffffff")]
    c.ball(46.5, 25, 2.6, dew)
    c.ball(20, 11.5, 1.6, dew)
    c.outline()
    return c


def farm(stage):
    """Uprawa: osiadly polip ze sluzowych palcow. Pusty zwija sie i czeka, zasiany trzyma komorki
    na czubkach, dojrzaly peka od swiecacych kolonii."""
    w, h = 34, 24
    c = Cv(w, h)
    skin = [hx("3a1a4a"), hx("7a3a86"), hx("c07ac0"), hx("ffd0f4")]
    reach = [0.62, 0.85, 1.0][stage]
    lobes = [(-1.25, 11), (-0.62, 13.5), (0.02, 12), (0.6, 14), (1.2, 10.5)]
    tips = []
    for a0, ln in sorted(lobes, key=lambda v: -abs(v[0])):
        x, y, a = 17 + a0 * 4.5, 21.0, a0 * 0.9
        n = int(ln * reach * 2)
        for i in range(n):
            t = i / n
            a += (-0.05 * (1 if a0 > 0 else -1) if stage else 0.13 * (1 if a0 > 0 else -1)) * (0.4 + t)
            x += math.sin(a) * 0.55
            y -= math.cos(a) * 0.55
            r = 2.7 * (1 - t * 0.55)
            for oy in range(-3, 4):
                for ox in range(-3, 4):
                    if ox * ox + oy * oy <= r * r:
                        c.px(x + ox, y + oy, skin[2] if ox + oy < -r * 0.7 else skin[1] if ox + oy < r * 0.6 else skin[0])
            if i % 5 == 2:
                c.px(x, y, skin[3])
        tips.append((x, y))
    c.ball(17, 22, 8.5, skin, 0.42)
    for i, (x, y) in enumerate(tips):
        if stage == 0:
            c.px(x, y, skin[3])
        else:
            c.ball(x, y, [0, 1.7, 3.1][stage] + (i % 2) * 0.5, ALGAE)
    if stage == 2:
        c.ball(17, 13.5, 3.4, ALGAE)
    c.outline()
    return c


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    sheet([pollen(k) for k in range(3)], "ground_pollen.png")
    sheet([algae(k) for k in range(3)], "ground_algae.png")
    sheet([diatom(k) for k in range(3)], "ground_diatom.png")
    sheet([spore(k) for k in range(3)], "ground_spore.png")
    sheet([burrow()], "burrow_vesicle.png")
    sheet([farm(k) for k in range(3)], "algae_polyp.png")
