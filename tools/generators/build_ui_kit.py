#!/usr/bin/env python3
"""Interfejs jako zywa tkanka: panele to komorki z blona, paski to sznury pecherzykow.
Zadnego drewna, mosiadzu, szkla ani slonca. python3 tools/generators/build_ui_kit.py
Zapisuje assets/sprites/ui/kit/*.png. Motyw Godota sklada z nich tools/generators/build_ui_theme.gd."""
import math
import os
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "../../assets/sprites/ui/kit")
os.makedirs(OUT, exist_ok=True)


def h(c, a=255):
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


# obrys, blona w cieniu, blona, blona w swietle, wnetrze ciemne, wnetrze jasne
MINT = dict(ink="050e10", lo="1d5a4c", mid="4aa581", hi="d6ffe0", deep="0a1b1e", body="112c2d")
AMBER = dict(ink="120804", lo="8a4318", mid="f0a040", hi="fff2b8", deep="1c1a16", body="33291a")
PRESS = dict(ink="120804", lo="5e2c12", mid="c0702a", hi="ffd27a", deep="0c1213", body="1a1c18")
GREY = dict(ink="050a0c", lo="1c2c30", mid="33484a", hi="5c7674", deep="0a1416", body="0f1d20")
PLUM = dict(ink="0a0610", lo="42204f", mid="8d4a86", hi="f2c0c8", deep="140d1c", body="22152c")
RUST = dict(ink="140705", lo="6a2614", mid="d4583a", hi="ffc0a0", deep="1a0d0c", body="2c1512")
CREAM = "f5e6b8"


def save(im, name):
    im.save(os.path.join(OUT, name + ".png"))


def rnd(x, y, s=0):
    n = math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453
    return n - math.floor(n)


def shade(w, h_, dist, pal, alpha=240, speck=True, seed=0):
    """dist(x, y) > 0 w srodku; kolor z odleglosci od brzegu i kierunku swiatla (z gory)."""
    im = Image.new("RGBA", (w, h_))
    for y in range(h_):
        for x in range(w):
            d = dist(x + 0.5, y + 0.5)
            if d <= 0:
                continue
            up = dist(x + 0.5, y - 0.6) - dist(x + 0.5, y + 1.6)  # < 0: brzeg gorny
            if d < 1.0:
                c = h(pal["ink"], 255)
            elif d < 2.0:
                c = h(pal["hi"] if up < -0.9 else (pal["mid"] if up < 0.5 else pal["lo"]))
            elif d < 3.0:
                c = h(pal["lo"] if up < 0.5 else pal["deep"], 255)
            else:
                t = rnd(x // 2, y // 2, seed)
                c = h(pal["body"] if speck and t > 0.86 else pal["deep"], alpha)
            im.putpixel((x, y), c)
    return im


def rbox(w, h_, r, wob=None):
    def f(x, y):
        e = wob(x, y) if wob else 0.0
        qx = abs(x - w / 2) - (w / 2 - r)
        qy = abs(y - h_ / 2) - (h_ / 2 - r)
        o = math.hypot(max(qx, 0), max(qy, 0)) + min(max(qx, qy), 0) - r
        return -o - e
    return f


def patch(w, h_, m, r, pal, name, amp=0.8, alpha=238, seed=0):
    """9-patch: brzeg faluje z okresem srodka, wiec kafelkuje sie bez szwu."""
    cw, ch = w - 2 * m, h_ - 2 * m

    def wob(x, y):
        a = 0.0
        if m <= x <= w - m:
            u = (x - m) / cw * math.tau
            a += amp * (0.5 - 0.5 * math.cos(u)) * (1.0 if y < h_ / 2 else 0.6)
        if m <= y <= h_ - m:
            u = (y - m) / ch * math.tau
            a += amp * (0.5 - 0.5 * math.cos(u))
        return a
    im = shade(w, h_, rbox(w, h_, r, wob), pal, alpha, seed=seed)
    save(im, name)
    return im


def panels():
    patch(32, 32, 8, 8, MINT, "panel", 1.0)
    patch(32, 32, 8, 8, PLUM, "panel_alt", 1.0, seed=3)
    patch(32, 32, 8, 8, RUST, "panel_danger", 1.0, seed=5)
    patch(20, 20, 6, 6, MINT, "panel_small", 0.6, 225)
    patch(20, 20, 6, 6, GREY, "panel_inset", 0.4, 235)
    patch(24, 17, 7, 7, MINT, "button", 0.5)
    patch(24, 17, 7, 7, AMBER, "button_focus", 0.5)
    patch(24, 17, 7, 7, PRESS, "button_pressed", 0.5)
    patch(24, 17, 7, 7, GREY, "button_disabled", 0.5)
    patch(24, 24, 7, 7, GREY, "slot", 0.6)
    patch(24, 24, 7, 7, AMBER, "slot_selected", 0.6)
    # zakladka: komorka bez dolnej blony
    for nm, pal in (("tab", GREY), ("tab_active", MINT)):
        im = shade(24, 24, rbox(24, 24, 7), pal)
        save(im.crop((0, 0, 24, 14)), nm)


def blob(size, pal, r, name=None, nucleus=None, seed=0, lumpy=0.0):
    c = size / 2

    def f(x, y):
        a = math.atan2(y - c, x - c)
        return r + lumpy * math.sin(a * 3 + seed) - math.hypot(x - c, y - c)
    im = shade(size, size, f, pal, 255, speck=False)
    if nucleus:
        disc(im, c - 0.5, c - 0.5, nucleus[1], nucleus[0])
    if name:
        save(im, name)
    return im


def disc(im, cx, cy, r, col, hl=None):
    for y in range(im.height):
        for x in range(im.width):
            if math.hypot(x - cx, y - cy) <= r:
                im.putpixel((x, y), h(col))
    if hl:
        im.putpixel((int(cx - r * 0.4), int(cy - r * 0.5)), h(hl))


def controls():
    # suwak: sznur pecherzykow, uchwyt = komorka z jadrem
    for nm, a, b in (("slider_track", "0a1b1e", "1d5a4c"), ("slider_fill", "2b8a6a", "9be8bb")):
        im = Image.new("RGBA", (12, 7))
        for k in (0, 1):
            disc(im, 3 + 6 * k - 0.5, 3, 2.6, "050e10")
            disc(im, 3 + 6 * k - 0.5, 3, 1.7, a)
            im.putpixel((2 + 6 * k, 2), h(b))
        save(im, nm)
    blob(11, MINT, 5.4, "slider_grab", (CREAM, 1.3))
    blob(11, AMBER, 5.4, "slider_grab_focus", (CREAM, 1.3))
    blob(11, GREY, 5.4, "check_off")
    blob(11, MINT, 5.4, "check_on", ("9bf0a8", 2.3))
    blob(11, GREY, 4.6, "radio_off")
    blob(11, AMBER, 4.6, "radio_on", ("ffe08a", 1.4))
    # przelacznik: jadro wedruje w komorce
    for nm, pal, x, col in (("toggle_off", GREY, 5, "5c7674"), ("toggle_on", MINT, 15, "9bf0a8")):
        im = shade(21, 11, rbox(21, 11, 5.4), pal, 255, False)
        disc(im, x, 5, 2.6, col, "ffffff" if x > 9 else None)
        save(im, nm)
    # pasek postepu
    patch(16, 9, 4, 4, GREY, "bar_back", 0.0, 255)
    im = Image.new("RGBA", (6, 5))
    disc(im, 2.5, 2, 2.4, "c0702a")
    disc(im, 2.3, 1.7, 1.5, "ffc860")
    im.putpixel((1, 1), h("fff2b8"))
    save(im, "bar_bead")
    im = Image.new("RGBA", (7, 16))
    im = shade(7, 16, rbox(7, 16, 3.4), MINT, 255, False)
    save(im, "scroll_grab")
    # przegroda: nitka z wezlami
    im = Image.new("RGBA", (48, 5))
    for x in range(48):
        y = 2 + round(math.sin(x / 48 * math.tau))
        im.putpixel((x, y), h("4aa581", 200))
    for x, r in ((8, 1.2), (24, 1.9), (39, 1.2)):
        y = 2 + round(math.sin(x / 48 * math.tau))
        disc(im, x, min(3, max(1, y)), r, "9be8bb")
    save(im, "divider")
    # kursor myszy i wskaznik wyboru: pazurek niesporczaka
    art(["#........", "##.......", "#o#......", "#oo#.....", "#ooo#....", "#oooo#...", "#ooooo#..", "#oomm##..",
         "#om#.....", "#m#......", "##......."], "cursor", {"#": "120804", "o": "fff2b8", "m": "f0a040"})
    art(["##.....", "#mm#...", ".#mo#..", "..#oo#.", "...#oo#", "..#oo#.", ".#mo#..", "#mm#...", "##....."],
        "pointer", {"#": "120804", "o": "fff2b8", "m": "f0a040"})


def art(rows, name, pal, outline=None):
    w = max(len(r) for r in rows)
    im = Image.new("RGBA", (w, len(rows)))
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            if ch in pal:
                im.putpixel((x, y), h(pal[ch]))
    if outline:
        big = Image.new("RGBA", (w + 2, len(rows) + 2))
        for y in range(big.height):
            for x in range(big.width):
                def on(a, b):
                    return 0 <= a - 1 < w and 0 <= b - 1 < len(rows) and im.getpixel((a - 1, b - 1))[3] > 0
                if on(x, y):
                    big.putpixel((x, y), im.getpixel((x - 1, y - 1)))
                elif on(x - 1, y) or on(x + 1, y) or on(x, y - 1) or on(x, y + 1):
                    big.putpixel((x, y), h(outline))
        im = big
    save(im, name)
    return im


def hydration():
    """Wodniczka 24x28: under / progress / over dla TextureProgressBar."""
    w, hh = 24, 28

    def f(x, y):
        # kropla-pecherz: szersza na dole, lekko krzywa
        cy = 15.5
        r = 11.2 - max(0.0, (cy - y)) * 0.24
        return r - math.hypot((x - 12 - 0.35 * math.sin(y * 0.5)) * 1.02, (y - cy) * 0.94)
    under = shade(w, hh, f, dict(MINT, deep="071315", body="0c2022"), 235)
    save(under, "hydro_under")
    fill = Image.new("RGBA", (w, hh))
    over = Image.new("RGBA", (w, hh))
    for y in range(hh):
        for x in range(w):
            d = f(x + 0.5, y + 0.5)
            if d >= 2.0:
                t = y / hh
                c = "3f97a6" if t < 0.45 else ("2f7f92" if t < 0.75 else "1f5b6b")
                if rnd(x // 2, y // 3, 9) > 0.9:
                    c = "62bcc4"
                if d < 3.0:
                    c = "1f5b6b"
                fill.putpixel((x, y), h(c))
            if 1.0 <= d < 2.0:
                over.putpixel((x, y), under.getpixel((x, y)))
    for x, y in ((7, 9), (6, 10), (6, 11), (6, 12), (8, 8)):
        over.putpixel((x, y), h("ffffff", 190))
    save(fill, "hydro_fill")
    save(over, "hydro_over")


def icons():
    ink = "050e10"
    # pogoda jako stan komorki: jedrna -> zapada sie -> popekana; deszcz, rosa, wiatr
    W = {"b": "2f7f92", "c": "62bcc4", "w": "e6ffff", "g": "4aa581", "y": "e0b050", "o": "c0702a", "d": "6a3418", "k": "120804", "h": "fff2b8"}
    art(["....cccc...", "..ccbbbbcc.", ".cbwwbbbbc.", ".cbwbbbbbc.", "cbbbbbbbbbc", "cbbbbbbcbbc", "cbbbbbbbbbc", ".cbbbcbbbc.", ".ccbbbbbcc.", "...ccccc..."], "weather_humid", W, ink)
    art(["....yy.....", "..yybbyyy..", ".ybhbbbyoo.", ".ybbbbbo...", "yybbbbbbo..", "ybbbbcbboy.", ".ybbbbbbbo.", "..yobbbbo..", ".yo.ooooyo.", "..........."], "weather_drying", W, ink)
    art(["....oo.....", "..oyyoook..", ".oyhykoodk.", ".oyykkyook.", "okkkyyookd.", "oyykyokkkd.", ".oyykyokod.", ".ooykoodk..", "..dokodd...", "....dd....."], "weather_drought", W, ink)
    art([".c...c...c.", ".b...b..cb.", "cb..cb..bb.", "bb..bb.....", "...c....c..", "...b....b..", "..cb...cb..", "..bb...bb..", "...........", "ggggggggggg"], "weather_rain", W, ink)
    art(["...........", "....ccc....", "...cwbbc...", "...cbbbc...", ".cc.ccc.cc.", "cwbc...cwbc", "cbbc...cbbc", ".cc.ccc.cc.", "ggggggggggg", ".g...g...g."], "weather_dew", W, ink)
    art(["...........", "..hhhhh....", ".......h...", "hhhhhhh..h.", "........h..", ".hhhhhhh...", "...........", "hhhhh..hh..", ".....hh....", "..........."], "weather_wind", W, ink)

    M = {"m": "9be8bb", "g": "4aa581", "d": "1d5a4c", "h": "fff2b8", "a": "f0a040", "o": "c0702a", "r": "d4583a", "p": "b8688f", "b": "3f97a6", "w": "e6ffff", "s": "8f744a", "q": "b4d3de"}
    maps = {
        # mapa: ksztalt niesie stan, nie tylko kolor (M15-E2)
        "map_home": ["..ppppp..", ".pp...pp.", "pp.aaa.pp", "p.ahhha.p", "p.ahhha.p", "pp.aaa.pp", ".ppppppp."],
        "map_niche": ["..ppp..", ".p...p.", "p.....p", "p.....p", ".ppppp."],
        "map_tun": [".ooooo.", "oaoaoao", "oaoaoao", "oaoaoao", ".ooooo."],
        "map_patch_wet": ["..m.m..", ".mgmgm.", "mgmmmgm", ".mgmgm.", "...b...", "..bwb..", "...b..."],
        "map_patch_dry": ["..s.s..", ".ss.ss.", "ss.s.ss", ".ss.ss.", ".......", ".s.s.s."],
        "map_patch_dying": ["r.....r", ".r.s.r.", "..rsr..", ".ssrss.", "..rsr..", ".r...r.", "r.....r"],
        "map_spring": ["...w...", "..bwb..", ".b.b.b.", "b..b..b", "...b...", "..bbb..", ".bbbbb."],
        "map_player": ["..aaaa..", ".ahaaaa.", "aaaaaaah", "aaaaaaa.", "o.oo.oo."],
        "map_marker": [".aaa.", "ahhha", "ahaha", "ahhha", ".aaa.", "..a..", "..a.."],
        # menu
        "icon_play": ["mm.....", "mhmm...", "mhhhmm.", "mhhhhhm", "mhhhmm.", "mhmm...", "mm....."],
        "icon_pause": ["mm..mm", "hm..hm", "hm..hm", "hm..hm", "hm..hm", "hm..hm", "mm..mm"],
        "icon_new": ["...m...", "..mhm..", "..mhm..", "mmhhhmm", "..mhm..", "..mhm..", "...m..."],
        "icon_save": ["..mmm..", ".m...m.", "m..h..m", "m.hhh.m", "m..h..m", ".m...m.", "..mmm.."],
        "icon_load": ["...h...", "..hhh..", ".hhhhh.", "...h...", "m..h..m", "m.....m", ".mmmmm."],
        "icon_options": ["..m.m..", ".mmmmm.", "mm.h.mm", ".mhhhm.", "mm.h.mm", ".mmmmm.", "..m.m.."],
        "icon_audio": ["..m..h.", ".mm...h", "mmm.h.h", "mmm.h.h", "mmm.h.h", ".mm...h", "..m..h."],
        "icon_controls": [".mm.mm.", "mhhmhhm", "mhhmhhm", ".mmhmm.", "..mhm..", ".mhhhm.", "..mmm.."],
        "icon_display": ["..mmm..", ".m...m.", "m.hhh.m", "m.hdh.m", "m.hhh.m", ".m...m.", "..mmm.."],
        "icon_back": ["...m...", "..mm...", ".mhmmm.", "mhhhhhm", ".mhmmm.", "..mm...", "...m..."],
        "icon_quit": ["r.....r", ".r...r.", "..rhr..", "...h...", "..rhr..", ".r...r.", "r.....r"],
        "icon_delete": ["..rr.r.", ".r..r..", "r.....r", "r..h...", ".....r.", ".r..r.r", "..rr..."],
        "icon_map": ["m..m..m", ".mm.mm.", "m.mhm.m", ".mhhhm.", "m.mhm.m", ".mm.mm.", "m..m..m"],
        "icon_lock": [".a...a.", "a.aaa.a", ".aoooa.", ".aohoa.", ".aoooa.", "a.aaa.a", ".a...a."],
        "icon_ok": ["......m", ".....mh", "m...mh.", "hm.mh..", ".hmh...", "..h...."],
        "icon_molt": ["..aaa..", ".a...aa", "a.hhh.a", "a.hhh.a", "a.hhh.a", ".a...a.", "..a.a.."],
        "icon_egg": ["..hhh..", ".hwhhh.", ".hhhha.", "hhhhhaa", ".hhhaa.", "..aaa.."],
        "icon_colony": [".aa..aa", "ahaaahaa", "o.o.o.o.", "...aa...", "..ahaa..", "..o.o..."],
        "icon_rain": ["...b...", "...b...", "..bbb..", ".bwbbb.", ".bwbbb.", ".bbbbb.", "..bbb.."],
        # odmowy (M15-E1): powod pociagniecia, ktorego pedzel nie wykona
        "no_quartz": ["..qqq..", ".qwqqq.", "qwqqqqq", "qqqqqqr", ".qqqqr.", "..qqr..", "...r..."],
        "no_felt": ["o.o.o.o", ".oao.oa", "o.oao.o", "oa.oaor", ".oao.r.", "o.oar.o", "..or.o."],
        "no_full": [".aa.aa.", "ahaahaa", "aaaaaaa", ".aa.aa.", "..aaa..", "r.....r", ".rrrrr."],
        "no_empty": ["..sss..", ".s...s.", "s.....s", "s..r..s", "s.....s", ".s...s.", "..sss.."],
        "no_self": [".aaaaa.", "ahaaaaa", "aaaaaaa", "o.o.o.o", ".......", ".r.r.r."],
        "no_support": ["..mmm..", ".mmmmm.", "..mmm..", ".......", "..r.r..", ".......", "r.r.r.r"],
        "no_shell": [".ppppp.", "p.ppp.p", "pp.p.pp", "ppp.ppp", "pp.p.pp", "p.ppp.p", ".ppppp."],
    }
    for n, rows in maps.items():
        art(rows, n, M, ink)
    # slot brzucha: szary, barwi go kolor pokarmu
    im = Image.new("RGBA", (9, 9))
    disc(im, 4, 4, 4.3, "1a1a1a")
    disc(im, 4, 4, 3.3, "a8a8a8")
    disc(im, 3.6, 3.4, 2.1, "d8d8d8")
    im.putpixel((3, 2), h("ffffff"))
    im.putpixel((2, 3), h("ffffff"))
    save(im, "food_vesicle")
    im = Image.new("RGBA", (9, 9))
    for y in range(9):
        for x in range(9):
            d = math.hypot(x - 4, y - 4)
            if 2.9 <= d <= 4.3:
                im.putpixel((x, y), h("4aa581" if y < 4 else "1d5a4c", 200))
            elif d < 2.9:
                im.putpixel((x, y), h("071315", 200))
    save(im, "food_empty")


GLYPHS = {
    "R": [[(0, 10), (0, 0)], [(0, 0), (4, 0), (6, 2.5), (4, 5), (0, 5)], [(3, 5), (6, 10)]],
    "O": [[(3.2, 0), (0, 3), (0, 7), (3.2, 10), (6.4, 7), (6.4, 3), (3.2, 0)]],
    "Z": [[(0, 0), (6, 0), (0, 10), (6, 10)]],
    "P": [[(0, 10), (0, 0)], [(0, 0), (4, 0), (6, 2.7), (4, 5.4), (0, 5.4)]],
    "C": [[(6, 1.4), (3.4, 0), (0, 3), (0, 7), (3.4, 10), (6, 8.6)]],
    "A": [[(0, 10), (3.2, 0), (6.4, 10)], [(1.2, 6.5), (5.2, 6.5)]],
    "K": [[(0, 10), (0, 0)], [(6, 0), (0, 5.5), (6, 10)]],
}


def logo(word="ROZPORCZAK"):
    """Napis z rurkowatych komorek: kreski o zmiennej grubosci, koncowki z koralikami."""
    sc, adv, pad = 1.9, 17, 6
    w, hh = adv * len(word) + pad * 2 - 2, 34
    segs, beads = [], []
    for i, ch in enumerate(word):
        ox, oy = pad + i * adv, 7 + round(1.6 * math.sin(i * 1.9))
        for k, line in enumerate(GLYPHS[ch]):
            pts = [(ox + x * sc, oy + y * sc) for x, y in line]
            segs += [(a, b, i) for a, b in zip(pts, pts[1:])]
            if rnd(i, k, 4) > 0.45:
                beads.append(pts[-1])

    def f(x, y):
        best = -9.0
        for a, b, i in segs:
            dx, dy = b[0] - a[0], b[1] - a[1]
            t = max(0, min(1, ((x - a[0]) * dx + (y - a[1]) * dy) / (dx * dx + dy * dy + 1e-6)))
            d = math.hypot(x - a[0] - dx * t, y - a[1] - dy * t)
            best = max(best, 2.9 + 0.5 * math.sin((x + y) * 0.55 + i) - d)
        for bx, by in beads:
            best = max(best, 3.6 - math.hypot(x - bx, y - by))
        return best
    pal = dict(ink="050e10", lo="2b8a55", mid="6cc455", hi="f0ffc0", deep="17503f", body="2b8a55")
    save(shade(w, hh, f, pal, 255), "logo")


def sheet():
    fs = sorted(x for x in os.listdir(OUT) if x.endswith(".png"))
    im = Image.new("RGBA", (320, 200), h("16302f"))
    x = y = 4
    rowh = 0
    for n in fs:
        s = Image.open(os.path.join(OUT, n)).convert("RGBA")
        if x + s.width > 316:
            x, y, rowh = 4, y + rowh + 4, 0
        im.alpha_composite(s, (x, y))
        x += s.width + 4
        rowh = max(rowh, s.height)
    im = im.crop((0, 0, 320, y + rowh + 4)).resize((1280, (y + rowh + 4) * 4), 0)
    im.save(os.path.join(os.path.dirname(__file__), "../../docs/concept/ui_kit.png"))


panels()
controls()
hydration()
icons()
logo()
sheet()
print(len(os.listdir(OUT)), "plikow")
