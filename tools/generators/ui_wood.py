"""Rysowanie drewna, mchu i zywicy w skali niesporczaka. Uzywa tego build_ui_kit.py."""
import math
import numpy as np
from PIL import Image

W, H = 336, 200
KEY = np.array([255.0, 0.0, 255.0])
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
    """plotno; kolor KEY = przezroczyste"""

    def __init__(s):
        s.a = np.zeros((H, W, 3)) + KEY

    def px(s, x, y, c, a=1.0):
        x, y = int(x), int(y)
        if 0 <= x < W and 0 <= y < H:
            s.a[y, x] = s.a[y, x] * (1 - a) + c * a

    def put(s, m, c, a=1.0):
        s.a[m] = s.a[m] * (1 - a) + c * a

    def crop(s, x, y, w, h):
        a = s.a[y:y + h, x:x + w]
        o = np.zeros((h, w, 4), "uint8")
        o[..., :3] = a.clip(0, 255)
        o[..., 3] = np.where((a == KEY).all(-1), 0, 255)
        o[o[..., 3] == 0] = 0
        return Image.fromarray(o)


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


def orb(cv, x, y, c, r=2.6):
    c = hx(c) if isinstance(c, str) else c
    q = np.hypot(X - x, Y - y)
    cv.put(q < r + 1, c * 0.22); cv.put(q < r, c * 0.72); cv.put(np.hypot(X - x + .5, Y - y + .5) < r * .65, c)
    cv.px(x - 1, y - 1, hx("ffffff"))


# --- elementy
GL = {"@": [[(1, 5), (9.6, 5)]], "M": [[(0, 10), (0.6, 0), (4, 6), (7.4, 0), (8, 10)]], "S": [[(6, 1.2), (3.4, 0), (.4, 1.8), (1, 4.2), (5.4, 5.8), (6, 8.2), (3, 10), (0, 8.8)]],
      "R": [[(0, 10), (0, 0), (4, 0), (6, 2.5), (4, 5), (0, 5)], [(3, 5), (6, 10)]], "O": [[(3.2, 0), (0, 3), (0, 7), (3.2, 10), (6.4, 7), (6.4, 3), (3.2, 0)]],
      "W": [[(0, 0), (1.8, 10), (4, 3.5), (6.2, 10), (8, 0)]], "A": [[(0, 10), (3.2, 0), (6.4, 10)], [(1.2, 6.5), (5.2, 6.5)]], "T": [[(-.4, 0), (6.6, 0)], [(3.1, 0), (3.1, 10)]],
      "E": [[(5.6, 0), (0, 0), (0, 10), (5.6, 10)], [(0, 5), (4.4, 5)]], "B": [[(0, 0), (0, 10), (4.6, 10), (7, 7.6), (4.6, 5), (0, 5)], [(0, 0), (4.2, 0), (6.4, 2.4), (4.6, 5)]],
      "L": [[(0, 0), (0, 10), (5.4, 10)]], "D": [[(0, 0), (0, 10), (3.4, 10), (6.2, 7), (6.2, 3), (3.4, 0), (0, 0)]]}


def twigs(cv, word, cx, y, sc, thick, seed, gap=5.2):
    """litery z galazek: kora, slad sloja, jasne przelomy na koncach"""
    ws = [max(p[0] for l in GL[c] for p in l) * sc if c != " " else 8 for c in word]
    x = cx - (sum(ws) + gap * (len(word) - 1)) / 2
    allm = np.zeros((H, W), bool)
    xs = []
    for i, ch in enumerate(word):
        xs.append(x + ws[i] / 2)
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
    return allm, xs


def slab(cv, x, y, w, h, seed, pal=WET, tear=5, wob=1.1, dark=0.0, vert=False, knots=(), bow=0.0):
    m = slab_mask(x, y, w, h, seed, tear, wob, vert, bow)
    wood(cv, m, seed, pal, knots, vert, dark=dark)
    return m


def slice_(cv, cx, cy, r, seed, pal=WET, core=True):
    """plaster galazki: kora, luby, jasny rdzen ze slojami"""
    an = np.arctan2(Y - cy, X - cx)
    q = np.hypot(X - cx, Y - cy) - .7 * np.sin(an * 3 + seed) - .4 * np.sin(an * 5 + seed * 2)
    cv.put(q < r, pal[0]); cv.put(q < r - 1, pal[3]); cv.put((q < r - 1) & (Y < cy - r * .35), pal[5])
    if core:
        cv.put(q < r - 2.4, pal[2]); cv.put(q < r - 3.2, pal[6])
        cv.put((q < r - 3.2) & ((q + .6 * np.sin(an * 4 + seed)) % 2.6 < 1), pal[4])
        cv.put(q < 1.6, pal[2])
    return q
