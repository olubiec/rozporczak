#!/usr/bin/env python3
"""Makiety koncepcyjne interfejsu 'Prochno' (drewno w skali niesporczaka). Nie generuje zasobow gry.
python3 tools/generators/build_ui_wood_concept.py docs/concept/tlo_mokro.png docs/concept/tlo_glebia.png docs/concept"""
import math, os, re, sys
import numpy as np
from PIL import Image

ROOT = os.environ.get("ROZ", os.path.join(os.path.dirname(os.path.abspath(__file__)), "../.."))
W, H = 320, 180
hx = lambda c: np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)
# obrys, cien, ciemne, srednie, jasne, swiatlo, przelom
WET = [hx(c) for c in ("0b0709", "1e1214", "3a2322", "5a382c", "7e5239", "ab7a4c", "dcb377")]
DRY = [hx(c) for c in ("0e0b0b", "2a2220", "4a3d36", "6c5b4c", "8f7c65", "b7a384", "e2d3ad")]
AMB = [hx(c) for c in ("1a0a05", "4a1f0c", "86400f", "b9661a", "e8962f", "ffc860", "fff2b8")]
MOSS = [hx(c) for c in ("12301c", "2c6a2e", "5aa03a", "a2d65a", "e6ffa0")]
MOSSD = [hx(c) for c in ("2a2014", "57421f", "87692e", "b8974a", "e0c884")]
CREAM, GOLD, DIM = hx("f5e6b8"), hx("ffd77a"), hx("a58a68")


def rnd(*a):
    n = math.sin(sum(v * k for v, k in zip(a, (127.1, 311.7, 74.7, 19.3)))) * 43758.5453
    return n - math.floor(n)


def vn(x, y, s):
    """gladki szum wartosci (tablice)"""
    xi, yi = np.floor(x), np.floor(y)
    f, g = x - xi, y - yi
    f, g = f * f * (3 - 2 * f), g * g * (3 - 2 * g)
    r = lambda a, b: (lambda n: n - np.floor(n))(np.sin(a * 127.1 + b * 311.7 + s * 74.7) * 43758.5453)
    return (r(xi, yi) * (1 - f) + r(xi + 1, yi) * f) * (1 - g) + (r(xi, yi + 1) * (1 - f) + r(xi + 1, yi + 1) * f) * g


Y, X = np.mgrid[0:H, 0:W].astype(float)


def depth(m, n=14):
    """odleglosc od brzegu w px (erozja)"""
    d, c = np.zeros(m.shape), m.copy()
    for i in range(n):
        d += c
        p = np.pad(c, 1)
        c = c & p[:-2, 1:-1] & p[2:, 1:-1] & p[1:-1, :-2] & p[1:-1, 2:]
        if i % 2:
            c = c & p[:-2, :-2] & p[2:, 2:] & p[:-2, 2:] & p[2:, :-2]
    return d


class Cv:
    def __init__(s, bg):
        s.a = np.array(Image.open(bg).convert("RGB") if isinstance(bg, str) else bg, float)

    def px(s, x, y, c, a=1.0):
        x, y = int(x), int(y)
        if 0 <= x < W and 0 <= y < H:
            s.a[y, x] = s.a[y, x] * (1 - a) + c * a

    def put(s, m, c, a=1.0):
        s.a[m] = s.a[m] * (1 - a) + c * a

    def dim(s, k=0.42):
        s.a = s.a * k + hx("0a0a10") * (1 - k) * 0.6

    def img(s):
        return Image.fromarray(s.a.clip(0, 255).astype("uint8"))


def slab_mask(x, y, w, h, seed, tear=5, wob=1.3, vert=False, bow=0.0):
    """drzazga: dluzsze brzegi faluja, konce sa oderwane wzdluz wlokien"""
    u, v = (Y - y, X - x) if vert else (X - x, Y - y)
    L, T = (h, w) if vert else (w, h)
    top = wob * vn(u / 13, u * 0, seed) * 1.6
    bot = T - wob * vn(u / 11, u * 0, seed + 9) * 1.6
    if bow:   # duza deska jest krzywa jak kawalek kory, nie prostokat
        top = top + bow * vn(u / 47, u * 0, seed + 21)
        bot = bot - bow * vn(u / 58, u * 0, seed + 22)
    band = np.floor(v / (3.4 if T > 30 else 2.2) + 1.6 * vn(v / 7, u * 0, seed + 3))
    j = lambda q: (lambda n: n - np.floor(n))(np.sin(band * 91.7 + q * 37.3 + seed * 11.1) * 43758.5)
    c = np.abs(v / T - 0.5) * 2
    lo = tear * j(1) * (0.45 + 0.55 * c)
    hi = L - tear * j(2) * (0.45 + 0.55 * c)
    return (v >= top) & (v < bot) & (u >= lo) & (u < hi)


def wood(cv, m, seed, pal=WET, knots=(), vert=False, base=0, dark=0.0):
    """slojowanie oplywa seki; swiatlo z gory; konce wlokien jasne jak swiezy przelom"""
    d = depth(m, 5)
    u, v = (Y, X) if vert else (X, Y)
    f = v + 2.2 * vn(u / 26, v / 9, seed) + 0.8 * vn(u / 7, v / 4, seed + 4)
    for kx, ky, r in knots:
        a, b = (ky, kx) if vert else (kx, ky)
        q = np.hypot((u - a) / 2.1, v - b)
        f = f + np.sign(v - b + 0.01) * r * 1.5 * np.exp(-(q / (r * 1.5)) ** 2)
    g = (f / 3.4) % 1.0
    lv = np.where(g < 0.22, 1, np.where(g < 0.6, 2, 3)) + (vn(u / 9, v / 1.6, seed + 7) > 0.74)
    lv = lv - (vn(u / 14, v / 1.2, seed + 12) > 0.8)
    p = np.pad(m, 2)
    up = ~p[1:-3, 2:-2]
    dn = ~p[3:-1, 2:-2]
    sd = ~p[2:-2, 1:-3] | ~p[2:-2, 3:-1]
    lv = np.where(d == 2, np.where(~p[0:-4, 2:-2], 5, np.where(~p[4:, 2:-2], 1, lv + 1)), lv)
    end = (d == 2) & (~p[2:-2, 0:-4] | ~p[2:-2, 4:]) if not vert else (d == 2) & ~p[0:-4, 2:-2]
    lv = np.where(end, np.where(vn(X / 3, Y / 2.6, seed + 30) > .52, 6, 4), lv)
    for kx, ky, r in knots:
        q = np.hypot((X - kx) / (1 if vert else 1.35), (Y - ky) / (1.35 if vert else 1)) + 0.5 * vn(X / 3, Y / 3, seed)
        lv = np.where(q < r, np.where(q < r * 0.35, 1, np.where((q % 2) < 1, 2, 4)), lv)
    lv = np.clip(lv + base, 1, 6).astype(int)
    lv = np.where(d == 1, 0, lv)
    col = np.array(pal)[lv]
    if dark:
        col = np.where((d > 1)[..., None], col * (1 - dark) + np.array(pal[1]) * dark, col)
    cv.a[m] = col[m]
    return d


def hollow(cv, x, y, w, h, seed, pal=WET, r=7):
    """dziupla: ciemne wnetrze z ledwie widocznym slojem; tu stoi tekst"""
    cx, cy = x + w / 2, y + h / 2
    e = 1.5 * vn(X / 9, Y / 9, seed)
    qx, qy = np.abs(X + 0.5 - cx) - (w / 2 - r), np.abs(Y + 0.5 - cy) - (h / 2 - r)
    s = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r + e + 1.6 * vn(X / 40, Y / 40, seed + 5)
    m = s < 0
    f = (Y + 3 * vn(X / 34, Y / 12, seed + 2)) / 5 % 1.0
    base = np.where((f < 0.2)[..., None], hx("1c1214"), hx("140d10"))
    cv.a[m] = base[m] if pal is WET else (base + 6)[m]
    p = np.pad(m, 1)
    cv.put(m & ~p[:-2, 1:-1], pal[0]); cv.put(m & ~p[1:-1, :-2], pal[0])
    cv.put(~m & np.roll(m, 1, 0), pal[5]);  cv.put(~m & np.roll(m, -1, 0), pal[1])
    return m


def moss(cv, m, seed, pal=MOSS, dens=0.6, hi=4, x0=0, x1=W, skip=()):
    """mech rosnie na gornej krawedzi, kepkami, nie rowna listwa"""
    for x in range(max(0, int(x0)), min(W, int(x1))):
        if any(a <= x <= b for a, b in skip):
            continue
        ys = np.nonzero(m[:, x])[0]
        if not len(ys):
            continue
        k = float(vn(np.array(x / 11.0), np.array(0.0), seed))
        if k < 1 - dens:
            continue
        y0 = ys[0]
        t = (k - 1 + dens) / dens
        n = int(1 + t * hi * (0.55 + 0.6 * rnd(x, seed)))
        for i in range(-1, n):
            c = 0 if i < 0 else min(4, 1 + int(2.6 * i / max(1, n - 1)) + (rnd(x, i, seed) > 0.75))
            cv.px(x, y0 - i, pal[c])
        cv.px(x, y0 + 2, pal[0]) if rnd(x, 5, seed) > 0.4 else None
        if n > 2 and rnd(x, 8, seed) > 0.72:   # listek w bok
            s = 1 if rnd(x, 9) > 0.5 else -1
            cv.px(x + s, y0 - n, pal[3]); cv.px(x + 2 * s, y0 - n - 1, pal[4])
        if n > 2 and rnd(x, 21, seed) > 0.93:   # zarodnia
            for q in range(3):
                cv.px(x, y0 - n - q, pal[1])
            cv.px(x, y0 - n - 3, hx("f0a040")); cv.px(x, y0 - n - 4, hx("ffe08a"))


def resin(cv, x, y, r=2.0, drip=0):
    """kropla zywicy zamiast nita"""
    q = np.hypot(X - x, Y - y)
    cv.put(q < r + 1, AMB[0]); cv.put(q < r, AMB[3]); cv.put(np.hypot(X - x + .4, Y - y + .5) < r * 0.62, AMB[4])
    for i in range(drip):
        cv.px(x - 1, y + r + i, AMB[0]); cv.px(x + 1, y + r + i, AMB[0]); cv.px(x, y + r + i, AMB[3])
    if drip:
        cv.px(x, y + r + drip, AMB[5]); cv.px(x, y + r + drip + 1, AMB[0])
    cv.px(x - 1, y - 1, AMB[6])


def thread(cv, a, b, sag, c=hx("a39a86"), seed=0, ink=True):
    """strzepka grzybni: wiesza i wiaze elementy"""
    n = int(max(abs(a[0] - b[0]), abs(a[1] - b[1]))) + 1
    pts = [(a[0] + (b[0] - a[0]) * i / n + 1.2 * math.sin(i * 0.5 + seed), a[1] + (b[1] - a[1]) * i / n + sag * math.sin(math.pi * i / n)) for i in range(n + 1)]
    if ink:
        for x, y in pts:
            for o in ((1, 0), (-1, 0)):
                cv.px(x + o[0], y, WET[0])
    for i, (x, y) in enumerate(pts):
        cv.px(x, y, c * (0.7 if i % 5 == 0 else 1))


# --- czcionka gry
FNT = {}
_im = np.array(Image.open(ROOT + "/assets/fonts/pixel_8px.png").convert("RGBA"))[..., 3] > 100
for l in open(ROOT + "/assets/fonts/pixel_8px.fnt", encoding="utf8"):
    if l.startswith("char id"):
        k = {a: int(b) for a, b in re.findall(r"(\w+)=(-?\d+)", l)}
        FNT[chr(k["id"])] = k


def tw(s):
    return sum(FNT.get(c, FNT[" "])["xadvance"] for c in s)


def text(cv, x, y, s, c=CREAM, right=False, mid=False, sh=hx("0b0709")):
    x = int(x - (tw(s) if right else tw(s) // 2 if mid else 0))
    for o, col in ((1, sh), (0, c)):
        cx = x
        for ch in s:
            k = FNT.get(ch, FNT[" "])
            for yy in range(k["height"]):
                for xx in range(k["width"]):
                    if _im[k["y"] + yy, k["x"] + xx]:
                        cv.px(cx + xx + k["xoffset"] + o, y + yy + k["yoffset"] + o, col)
            cx += k["xadvance"]


def orb(cv, x, y, c, r=2.6):
    c = hx(c) if isinstance(c, str) else c
    q = np.hypot(X - x, Y - y)
    cv.put(q < r + 1, c * 0.22); cv.put(q < r, c * 0.72); cv.put(np.hypot(X - x + .5, Y - y + .5) < r * .65, c)
    cv.px(x - 1, y - 1, hx("ffffff"))


# --- elementy
def disc_mask(cx, cy, r, seed):
    a = np.arctan2(Y - cy, X - cx)
    return np.hypot(X - cx, Y - cy) < r + 0.7 * np.sin(a * 3 + seed) + 0.5 * np.sin(a * 5 + seed * 2)


def rings(cv, cx, cy, r, left, col, seed, pal=WET):
    """plaster galazki: zewnetrzny sloj swieci tyle, ile fazy pogody zostalo"""
    an = np.arctan2(Y - cy, X - cx)
    q = np.hypot(X - cx, Y - cy) - .7 * np.sin(an * 3 + seed) - .4 * np.sin(an * 5 + seed * 2)
    m = q < r
    t = (np.arctan2(X - cx, -(Y - cy)) / math.tau) % 1.0
    cv.put(m, pal[0]); cv.put(q < r - 1, pal[3]); cv.put((q < r - 1) & (Y < cy - r * .35), pal[5])
    ring = (q < r - 2.3) & (q >= r - 5.2)
    cv.put(ring, pal[1]); cv.put(ring & (t < left), col); cv.put(ring & (t < left) & (q >= r - 3.4) & (Y < cy + 2), col * .5 + 127)
    cv.put(q < r - 5.2, pal[2]); cv.put(q < r - 6, pal[6]); cv.put((q < r - 6) & (q >= r - 6.9) & (Y > cy), pal[4])
    return m


def drop(cv, cx, cy, st):
    A = {"humid": ["...#...", "..#b#..", ".#wbb#.", "#wbbbb#", "#bbbbd#", "#bbbdd#", ".#####."], "dry": ["#..#..#", ".#ooo#.", ".oyyyo.", "#oyyyo#", ".oyyyo.", ".#ooo#.", "#..#..#"]}[st]
    P = {"#": hx("10212b"), "w": hx("e6ffff"), "b": hx("3f9fb4"), "d": hx("1f5b6b"), "o": hx("e0662a"), "y": hx("ffd77a")}
    if st == "dry":
        P["#"] = hx("5a1c0c")
    for j, r in enumerate(A):
        for i, ch in enumerate(r):
            if ch in P:
                cv.px(cx - 3 + i, cy - 3 + j, P[ch])


def hydro(cv, x, y, val, pal, mp, seed=2):
    """pusty pniak: woda stoi w dziupli, jamki naczyn obok sa podzialka co 25%"""
    w, h = 25, 40
    m = slab_mask(x, y, w, h, seed, 5, 1.5, True)
    wood(cv, m, seed, pal, vert=True)
    hx0, hy0, hw, hh = x + 6, y + 8, 12, 26
    q = np.hypot(np.maximum(np.abs(X + .5 - hx0 - hw / 2) - (hw / 2 - 5), 0), np.maximum(np.abs(Y + .5 - hy0 - hh / 2) - (hh / 2 - 5), 0)) + .9 * vn(X / 4, Y / 5, seed)
    o = q < 5.6; i = q < 4.7
    cv.put(o, pal[0]); cv.put(~o & np.roll(o, 1, 0) & m, pal[5]); cv.put(i, hx("100b10"))
    lvl = hy0 + 1 + (hh - 2) * (1 - val)
    wet = i & (Y >= lvl)
    cv.put(wet, hx("2f7f92")); cv.put(wet & (Y > hy0 + hh * .62), hx("1f5b6b")); cv.put(wet & (X < hx0 + 4) & (vn(X, Y / 4, 3) > .4), hx("4aa6b4"))
    cv.put(wet & (Y < lvl + 1), hx("d8ffff"))
    if val < .3:
        for (a, b) in ((0, 0), (1, 1), (1, 2), (2, 3), (1, 4), (2, 5), (3, 6), (2, 7)):   # pekniecie
            cv.px(x + 18 + a, y + 5 + b * 2, pal[0]); cv.px(x + 18 + a, y + 6 + b * 2, pal[0])
    for k in range(3):
        yy = int(hy0 + hh * (k + 1) / 4)
        on = val > 1 - (k + 1) / 4
        cv.px(x + 21, yy, hx("9fe6ee") if on else pal[1]); cv.px(x + 20, yy, pal[1]); cv.px(x + 21, yy + 1, pal[1])
    moss(cv, m, seed + 1, mp, .8, 4)


def belly(cv, x, y, foods, n, pal, mp, seed=5):
    """galazka z dziuplami po sekach: jedna dziupla = jeden kes"""
    w = 12 + 12 * n
    m = slab_mask(x, y, w, 15, seed, 6, 1.2)
    ks = [(x + 11 + 12 * i, y + 7, 5) for i in range(n)]
    wood(cv, m, seed, pal, [(a, b, 4) for a, b, _ in ks])
    for i, (a, b, _) in enumerate(ks):
        q = np.hypot(X - a, Y - b)
        cv.put(q < 5.3, pal[4]); cv.put((q < 5.3) & (Y < b - 2), pal[2]); cv.put((q < 5.3) & (Y > b + 3), pal[5]); cv.put(q < 4.3, pal[0]); cv.put(q < 3.4, hx("170f14"))
        if i < len(foods):
            orb(cv, a, b, foods[i], 3.3)
    moss(cv, m, seed, mp, .45, 3)


def hud(cv, val, left, phase, dry, foods, rain):
    pal, mp = (DRY, MOSSD) if dry else (WET, MOSS)
    hydro(cv, 4, 6, val, pal, mp)
    text(cv, 17, 47, "%d%%" % round(val * 100), hx("ff8a5a") if val < .3 else CREAM, mid=True)
    # pogoda: drzazga + plaster
    tx = tw(phase)
    x0 = W - tx - 38
    m = slab_mask(x0 + 12, 9, tx + 22, 15, 14, 6, 1.2)
    wood(cv, m, 14, pal, dark=.35)
    moss(cv, m, 6, mp, .5, 3, x0 + 26)
    rings(cv, x0 + 11, 17, 14, left, hx("ff7a3a") if dry else hx("62d0d8"), 1.0, pal)
    drop(cv, x0 + 11, 17, "dry" if dry else "humid")
    text(cv, x0 + 28, 12, phase)
    text(cv, W - 6, 28, rain, right=True)
    belly(cv, 4, 160, foods, 4, pal, mp)


def frame(cv, x, y, w, h, seed, pal=WET, mp=MOSS, rim=9, knots=()):
    m = slab_mask(x, y, w, h, seed, 7, 1.6, bow=5)
    wood(cv, m, seed, pal, knots)
    i = hollow(cv, x + rim + 1, y + rim, w - 2 * rim - 2, h - 2 * rim, seed, pal)
    return m, i


def slat(cv, x, y, w, h, seed, label, st="n", tear=5, icon=None):
    """przycisk: osobna drzazga; wybrana przesiakla zywica, niedostepna wyschla na szaro"""
    m = slab_mask(x, y, w, h, seed, tear, 1.1)
    if st == "f":
        glow = np.zeros((H, W), bool)
        g = m.copy()
        for k in range(3):
            g = g | np.roll(g, 1, 0) | np.roll(g, -1, 0) | np.roll(g, 1, 1) | np.roll(g, -1, 1)
            cv.put(g & ~m, hx("ffb040"), .13)
        wood(cv, m, seed, AMB, dark=.18)
    elif st == "d":
        wood(cv, m, seed, [c * .55 for c in DRY], dark=.5)
    else:
        wood(cv, m, seed, WET, dark=.25)
    text(cv, x + w // 2, y + (h - 9) // 2 + 1, label, hx("fff6d0") if st == "f" else DIM * .75 if st == "d" else CREAM, mid=True, sh=hx("2a0f04") if st == "f" else hx("0b0709"))
    return m


GL = {"R": [[(0, 10), (0, 0), (4, 0), (6, 2.5), (4, 5), (0, 5)], [(3, 5), (6, 10)]], "O": [[(3.2, 0), (0, 3), (0, 7), (3.2, 10), (6.4, 7), (6.4, 3), (3.2, 0)]],
      "W": [[(0, 0), (1.8, 10), (4, 3.5), (6.2, 10), (8, 0)]], "A": [[(0, 10), (3.2, 0), (6.4, 10)], [(1.2, 6.5), (5.2, 6.5)]], "T": [[(-.4, 0), (6.6, 0)], [(3.1, 0), (3.1, 10)]],
      "E": [[(5.6, 0), (0, 0), (0, 10), (5.6, 10)], [(0, 5), (4.4, 5)]], "B": [[(0, 0), (0, 10), (4.6, 10), (7, 7.6), (4.6, 5), (0, 5)], [(0, 0), (4.2, 0), (6.4, 2.4), (4.6, 5)]],
      "L": [[(0, 0), (0, 10), (5.4, 10)]], "D": [[(0, 0), (0, 10), (3.4, 10), (6.2, 7), (6.2, 3), (3.4, 0), (0, 0)]]}


def twigs(cv, word, cx, y, sc, thick, seed, gap=5.2):
    """litery z galazek: kora, slad sloja, jasne przelomy na koncach"""
    ws = [max(p[0] for l in GL[c] for p in l) * sc if c != " " else 8 for c in word]
    x = cx - (sum(ws) + gap * (len(word) - 1)) / 2
    allm = np.zeros((H, W), bool)
    for i, ch in enumerate(word):
        if ch != " ":
            dy = 1.2 * math.sin(i * 1.7 + seed)
            for line in GL[ch]:
                P = [(x + a * sc, y + dy + b * sc) for a, b in line]
                for (a, b) in zip(P, P[1:]):
                    vx, vy = b[0] - a[0], b[1] - a[1]
                    L = math.hypot(vx, vy)
                    ex = 1.6 / L
                    t = np.clip(((X - a[0]) * vx + (Y - a[1]) * vy) / L ** 2, -ex, 1 + ex)
                    r = np.hypot(X - a[0] - vx * t, Y - a[1] - vy * t)
                    side = ((X - a[0]) * vy - (Y - a[1]) * vx) / L * (1 if vx + vy * .3 >= 0 else -1)
                    th = thick + .5 * vn(t * L / 4, t * 0, seed + i)
                    m = r < th
                    lit = side * (1 if vx > abs(vy) * .3 or True else 1)
                    lv = np.where(lit > th * .3, 5, np.where(lit > -th * .25, 4, np.where(lit > -th * .7, 3, 2)))
                    lv = np.where(vn(t * L / 5, lit / .9, seed + i * 3) > .7, lv - 1, lv)
                    cv.put((r < th + 1) & ~m & ~allm, WET[0])
                    cv.a[m] = np.array(WET)[lv][m]
                    cv.put(m & (t <= -ex * .7) & (r < th - .6), WET[6])
                    allm |= m
        x += ws[i] + gap
    return allm


def title(bg):
    cv = Cv(bg); cv.dim(.62)
    # konar, na ktorym wisi menu
    b = slab_mask(-8, 62, 336, 9, 31, 4, 2.2)
    b &= True
    wood(cv, b, 31, WET, [(58, 66, 3), (251, 66, 3)])
    moss(cv, b, 12, MOSS, .62, 5, 0, W, ((118, 202),))
    a = twigs(cv, "WATER BEAR", 160, 9, 1.75, 2.3, 1)
    c = twigs(cv, "WORLD", 160, 35, 2.0, 2.7, 4)
    moss(cv, a, 3, MOSS, .42, 3); moss(cv, c & ~a, 8, MOSS, .34, 3)
    items = [("Continue", "f", 104), ("New game", "n", 92), ("Load", "d", 80), ("Options", "n", 88), ("Quit", "n", 66)]
    ox = (-3, 4, -2, 3, 0)
    for k in range(5):
        for q in (-1, 1):
            thread(cv, (160 + ox[k] + q * 24, 66 + 19 * k), (160 + ox[k] + q * 24, 82 + 19 * k), 0, seed=k + q)
    for k, (t, s, w) in enumerate(items):
        x, y = 160 - w // 2 + ox[k], 78 + 19 * k
        m = slat(cv, x, y, w, 15, 40 + k, t, s, 7)
        if s == "f":
            moss(cv, m, 5, MOSS, .5, 4)
            resin(cv, x + 9, y + 12, 2, 4)
    text(cv, W - 5, 170, "concept", DIM * .7, right=True)
    return cv


def burrow(bg):
    cv = Cv(bg); hud(cv, 1, .7, "HUMID", False, ["7ea84e"], "Rain 0/8"); cv.dim()
    m, _ = frame(cv, 26, 14, 268, 156, 21, knots=((52, 19, 4), (238, 165, 4)))
    moss(cv, m, 17, MOSS, .5, 6)
    resin(cv, 35, 158, 2.4); resin(cv, 284, 26, 2.6, 6)
    text(cv, 46, 27, "BURROW", GOLD); text(cv, 92, 27, "Instar 2"); text(cv, 276, 27, "6 rains to Great Drought", DIM, right=True)
    text(cv, 46, 40, "Pantry", DIM)
    F = ["7ec850", "ffd75a", "b4d3de", "4ae0c0"]
    for i, (c, n) in enumerate(zip(F, (4, 2, 1, 0))):
        orb(cv, 86 + i * 24, 44, c); text(cv, 92 + i * 24, 40, str(n))
    text(cv, 276, 40, "Colony 3  Eggs 2", CREAM, right=True)
    thread(cv, (44, 53), (276, 53), 1.5, WET[4], 2, False)
    rows = [("Big Belly", 4, 2, "4/3", True), ("Thick Cuticle", 3, 1, "2/3", False), ("Silica Stylets", 2, 0, "1/2", False), ("Biolumen", 2, 0, "0/2", False)]
    for i, (n, mx, lv, cost, can) in enumerate(rows):
        y = 58 + i * 18
        if i == 0:
            s = slab_mask(41, y, 238, 16, 61, 6, 1); wood(cv, s, 61, AMB, dark=.62)
        c = CREAM if can else DIM
        orb(cv, 51, y + 8, F[i]); text(cv, 59, y + 4, n, c)
        for k in range(mx):   # poziom = krople zywicy w dziurkach po korniku
            q = np.hypot(X - 150 - 9 * k, Y - y - 8)
            cv.put(q < 3.4, WET[3]); cv.put(q < 2.6, hx("0b0709"))
            if k < lv:
                orb(cv, 150 + 9 * k, y + 8, AMB[5], 2.3)
        text(cv, 270, y + 4, cost, hx("b8f08a") if can else DIM, right=True)
    text(cv, 46, 133, "+1 belly slot, +15 moisture"); text(cv, 46, 146, "[E] MOLT - leaves 2 eggs", hx("b8f08a")); text(cv, 276, 146, "[Q] back", DIM, right=True)
    return cv


def options(bg):
    cv = Cv(bg); cv.dim(.5)
    m, _ = frame(cv, 40, 30, 240, 138, 23, knots=((256, 160, 4),))
    for i, (t, w) in enumerate((("Sound", 58), ("Controls", 66), ("Display", 60))):   # zakladki: drzazgi wbite w rame
        slat(cv, (54, 116, 186)[i], (17, 20, 20)[i], w, 17, 70 + i, t, "f" if i == 0 else "n", 4)
    moss(cv, m, 9, MOSS, .45, 5, skip=((52, 250),)); resin(cv, 47, 158, 2.4)
    for i, (n, v) in enumerate((("Music", .7), ("Effects", .9), ("Ambience", .45))):
        y = 48 + i * 18
        text(cv, 60, y, n)
        s = slab_mask(122, y + 1, 134, 8, 80 + i, 4, .8); d = wood(cv, s, 80 + i, WET, dark=.3)
        x1 = 126 + 126 * v
        cv.put(s & (d >= 3) & (X < x1), AMB[3]); cv.put(s & (d == 3) & (X < x1) & (Y < y + 5), AMB[5])   # zywica w rowku
        qq = np.hypot(X - round(x1), Y - y - 4); k = qq < 6.3
        cv.put(k, WET[0]); cv.put(qq < 5.3, WET[3]); cv.put(qq < 4.4, WET[6]); cv.put((qq < 3.3) & (qq >= 2.3), WET[4]); cv.put(qq < 1.2, WET[3])
    for i, (n, on) in enumerate((("Screen shake", True), ("Vibration", False))):
        y = 104 + i * 18
        text(cv, 60, y, n)
        for cxx, act in ((224, not on), (242, on)):   # nasiono lezy w jednej z dwoch dziupli
            q = np.hypot(X - cxx, Y - y - 4); cv.put(q < 7, WET[0]); cv.put(q < 6, WET[4]); cv.put(q < 4.6, hx("0b0709"))
            if act:
                orb(cv, cxx, y + 4, "9be85a" if on else "8a7a68", 3.4)
    text(cv, 160, 142, "[E] change   [Q] back", DIM, mid=True)
    return cv


def sheet(imgs, k, cols, path, pad=8):
    w, h = W * k, H * k
    r = (len(imgs) + cols - 1) // cols
    o = Image.new("RGB", (cols * (w + pad) + pad, r * (h + pad) + pad), (12, 10, 12))
    for i, im in enumerate(imgs):
        o.paste(im.resize((w, h), 0), (pad + (i % cols) * (w + pad), pad + (i // cols) * (h + pad)))
    o.save(path)


if __name__ == "__main__":
    a, b, out = sys.argv[1:4]
    h1 = Cv(a); hud(h1, .82, .7, "HUMID", False, ["7ec850", "7ec850", "ffd75a"], "Rain 2/8")
    h2 = Cv(b); h2.a = h2.a * [1.06, .97, .86]; hud(h2, .22, .35, "DROUGHT", True, ["ffd75a"], "Rain 2/8")
    P = {"hud_mokro": h1, "hud_susza": h2, "norka": burrow(a), "tytul": title(a), "opcje": options(b)}
    for n, c in P.items():
        c.img().resize((W * 4, H * 4), 0).save("%s/ui_prochno_%s.png" % (out, n))
    sheet([P[k].img() for k in ("tytul", "norka", "hud_mokro", "hud_susza", "opcje")], 3, 2, out + "/ui_prochno_plansza.png")
