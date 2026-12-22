#!/usr/bin/env python3
"""Zestaw UI "Prochno": drewno widziane przez niesporczaka. python3 tools/generators/build_ui_kit.py
Zapisuje assets/sprites/ui/kit/*.png. Elementy HUD maja blizniaka *_dry (susza), miesza je ui_wood.gdshader.
Potem: godot --headless --path . --import i build_ui_theme.gd. Koncept: docs/UI_CONCEPT.md."""
import math
import os
import numpy as np
from PIL import Image
import ui_wood as uw
from ui_wood import WET, DRY, AMB, MOSS, MOSSD, X, Y, Cv, hx

OUT = os.path.join(os.path.dirname(__file__), "../../assets/sprites/ui/kit")
os.makedirs(OUT, exist_ok=True)


def h(c, a=255):
    return (int(c[0:2], 16), int(c[2:4], 16), int(c[4:6], 16), a)


GREY = [c * .55 for c in DRY]
P = 8  # zapas plotna wokol elementu


def save(im, name):
    im.save(os.path.join(OUT, name + ".png"))


def rnd(x, y, s=0):
    n = math.sin(x * 127.1 + y * 311.7 + s * 74.7) * 43758.5453
    return n - math.floor(n)


def disc(im, cx, cy, r, col, hl=None):
    for y in range(im.height):
        for x in range(im.width):
            if math.hypot(x - cx, y - cy) <= r:
                im.putpixel((x, y), h(col))
    if hl:
        im.putpixel((int(cx - r * 0.4), int(cy - r * 0.5)), h(hl))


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
        art(rows, n, dict(M, m="dcb377", g="ab7a4c", d="5a382c") if n.startswith("icon_") else M, ink)
    # rdzen plastra pogody: kropla / kropla w sloncu / slonce
    C = {"#": "10212b", "w": "e6ffff", "b": "3f9fb4", "d": "1f5b6b", "o": "e0662a", "y": "ffd77a", "r": "6a200e"}
    art(["....#....", "...#w#...", "..#wbb#..", ".#wbbbb#.", "#wbbbbbd#", "#bbbbbbd#", "#bbbbbdd#", ".#bbddd#.", "..#####.."], "core_humid", C)
    art(["r...r...r", ".r.ror.r.", "..royor..", ".royyyor.", "royy#yyor", ".ry#b#yr.", "..#bbd#..", ".r#bdd#r.", "r..###..r"], "core_drying", C)
    art(["r...r...r", ".r.ror.r.", "..royor..", ".royyyor.", "royywyyor", ".royyyor.", "..royor..", ".r.ror.r.", "r...r...r"], "core_drought", C)


def sheet():
    fs = sorted(x for x in os.listdir(OUT) if x.endswith(".png"))
    im = Image.new("RGBA", (560, 900), h("16302f"))
    x = y = 4
    rowh = 0
    for n in fs:
        if n.endswith("_dry.png"):
            continue
        s = Image.open(os.path.join(OUT, n)).convert("RGBA")
        if x + s.width > 556:
            x, y, rowh = 4, y + rowh + 4, 0
        im.alpha_composite(s, (x, y))
        x += s.width + 4
        rowh = max(rowh, s.height)
    im = im.crop((0, 0, 560, y + rowh + 4)).resize((1120, (y + rowh + 4) * 2), 0)
    im.save(os.path.join(os.path.dirname(__file__), "../../docs/concept/ui_kit.png"))


def out(cv, name, w, h_, x=0, y=0):
    save(cv.crop(x, y, w, h_), name)


def pair(name, draw, w, h_):
    """ten sam ksztalt mokry i suchy"""
    for suf, pal, mp in (("", WET, MOSS), ("_dry", DRY, MOSSD)):
        cv = Cv()
        draw(cv, pal, mp)
        out(cv, name + suf, w, h_)


# ------------------------------------------------------------------ HUD
def hud():
    # pniak z dziupla: 30x50, dziupla 12x26 od (8, 17)
    def hole(k):
        hw, hh = 12, 26
        q = np.hypot(np.maximum(np.abs(X + .5 - 14) - (hw / 2 - 5), 0), np.maximum(np.abs(Y + .5 - 30) - (hh / 2 - 5), 0)) + .9 * uw.vn(X / 4, Y / 5, 2)
        return q < k

    def stump(cv, pal, mp):
        m = uw.slab(cv, 2, 9, 25, 40, 2, pal, 5, 1.5, vert=True)
        o = hole(5.6)
        cv.put(~o & np.roll(o, 1, 0) & m, pal[5]); cv.put(o, pal[0]); cv.put(hole(4.7), hx("100b10"))
        for k in range(3):
            yy = int(17 + 26 * (k + 1) / 4)
            cv.put((X >= 22) & (X <= 23) & (Y >= yy) & (Y <= yy + 1), pal[1])
        uw.moss(cv, m, 3, mp, .8, 4)
    pair("hydro_stump", stump, 30, 50)
    cv = Cv()
    i = hole(4.7)
    cv.put(i, hx("2f7f92")); cv.put(i & (Y > 33), hx("1f5b6b")); cv.put(i & (X < 12) & (uw.vn(X, Y / 4, 3) > .4), hx("4aa6b4"))
    out(cv, "hydro_water", 30, 50)
    cv = Cv()
    for a, b in ((0, 0), (1, 1), (1, 2), (2, 3), (1, 4), (2, 5), (3, 6), (2, 7), (2, 8)):
        cv.put((X == 20 + a) & (Y >= 13 + b * 2) & (Y <= 14 + b * 2), WET[0])
    out(cv, "hydro_crack", 30, 50)

    # plaster pogody 31x31 i maska slojow-zegara
    def disc_(cv, pal, mp):
        q = uw.slice_(cv, 15, 15, 14, 1.0, pal, False)
        cv.put((q < 11.7) & (q >= 8.8), pal[1])
        cv.put(q < 8.8, pal[2]); cv.put(q < 8, pal[6]); cv.put((q < 8) & (q >= 7.1) & (Y > 15), pal[4])
    pair("weather_slice", disc_, 31, 31)
    cv = Cv()
    q = uw.slice_(cv, 15, 15, 14, 1.0, WET, False)
    cv.a[:] = uw.KEY
    cv.put((q < 11.7) & (q >= 8.8), hx("a0a0a0")); cv.put((q < 11.7) & (q >= 10.5) & (Y < 17), hx("ffffff"))
    out(cv, "weather_ring", 31, 31)

    def label(cv, pal, mp):
        m = uw.slab(cv, 0, 4, 72, 15, 14, pal, 6, 1.2, dark=.35)
        uw.moss(cv, m, 6, mp, .5, 3, 14, 60)
    pair("weather_label", label, 72, 20)

    # galazka brzucha: osobna na kazda pojemnosc (3..7)
    for n in range(3, 8):
        def twig(cv, pal, mp, n=n):
            ks = [(10 + 11 * i, 11) for i in range(n)]
            m = uw.slab(cv, 0, 4, 9 + 11 * n, 15, 5 + n, pal, 5, 1.1, knots=[(a, b, 4) for a, b in ks])
            uw.moss(cv, m, 5 + n, mp, .42, 3)
            for a, b in ks:
                q = np.hypot(X - a, Y - b)
                cv.put(q < 5, pal[1]); cv.put((q < 5) & (Y > b + 2), pal[5])
                cv.put(q < 4.3, pal[0]); cv.put(q < 3.6, hx("170f14"))
        pair("belly_%d" % n, twig, 9 + 11 * n, 20)
    cv = Cv()
    grey = lambda v: hx("%02x%02x%02x" % (v, v, v))
    q = np.hypot(X - 4, Y - 4)
    cv.put(q < 4.2, grey(60)); cv.put(q < 3.4, grey(176)); cv.put(np.hypot(X - 3.4, Y - 3.4) < 2.2, grey(224)); cv.put((X == 3) & (Y == 2), grey(255)); cv.put((X == 2) & (Y == 3), grey(255))
    out(cv, "food_orb", 9, 9)

    # zwijanie: rowek wypelniany zywica od srodka
    cv = Cv(); uw.slab(cv, 0, 0, 96, 11, 90, WET, 5, .8, dark=.3); groove(cv, 5, 4, 86, 3); out(cv, "curl_back", 96, 11)
    cv = Cv(); resin_line(cv, 0, 0, 86, 3); out(cv, "curl_fill", 86, 3)


def groove(cv, x, y, w, h_):
    m = (X >= x) & (X < x + w) & (Y >= y) & (Y < y + h_)
    cv.put(m, hx("0b0709")); cv.put((X >= x) & (X < x + w) & (Y == y + h_), WET[4])


def resin_line(cv, x, y, w, h_):
    m = (X >= x) & (X < x + w) & (Y >= y) & (Y < y + h_)
    cv.put(m, AMB[4]); cv.put(m & (Y == y), AMB[5]); cv.put(m & (Y == y + h_ - 1), AMB[2])
    cv.put(m & (Y == y) & (uw.vn(X / 3, Y, 4) > .72), AMB[6])


# ------------------------------------------------------------------ okna i przyciski
def frame(name, w, h_, seed, rim=9, md=.5, skip=(), drip=True, dark=None):
    """okno na miare: P px zapasu z kazdej strony (mech, zywica)"""
    cv = Cv()
    m = uw.slab(cv, P, P, w, h_, seed, WET, 7, 1.6, bow=min(5, h_ / 16), knots=((P + w * .1, P + 5, 4), (P + w * .8, P + h_ - 5, 4)))
    uw.hollow(cv, P + rim + 1, P + rim, w - 2 * rim - 2, h_ - 2 * rim, seed)
    if md:
        uw.moss(cv, m, seed - 4, MOSS, md, 6, skip=skip)
    uw.resin(cv, P + 8, P + h_ - 9, 2.4)
    if drip:
        uw.resin(cv, P + w - 9, P + 10, 2.6, 6)
    out(cv, name, w + 2 * P, h_ + 2 * P)


def slat(name, w, h_, seed, pal, dark=.25, tear=6, green=False):
    """drzazga-przycisk; 8 px zapasu u gory na mech"""
    cv = Cv()
    m = uw.slab(cv, 0, P, w, h_, seed, pal, tear, 1.1, dark=dark)
    if green:
        uw.moss(cv, m, seed, MOSS, .4, 3)
        uw.resin(cv, 9, P + h_ - 3, 2, 4)
    out(cv, name, w, h_ + P + 6)


def windows():
    frame("win_burrow", 268, 156, 21)
    frame("win_options", 248, 140, 23, skip=((P + 8, P + 214),), drip=False)
    frame("win_pause", 148, 146, 27, md=.55)
    frame("win_banner", 248, 66, 33, 8)
    # ogolne 9-latki dla nowych okien (margines 14)
    for n, pal in (("panel", WET), ("panel_alt", DRY), ("panel_danger", [hx(c) for c in ("0e0505", "2a0f0c", "571d12", "86331a", "b8522a", "e08048", "ffc090")])):
        cv = Cv()
        uw.slab(cv, 0, 0, 64, 48, 35, pal, 4, 1.0)
        uw.hollow(cv, 8, 7, 48, 34, 35, pal)
        out(cv, n, 64, 48)
    for k, w in enumerate((112, 96, 104, 90, 78)):
        slat("slat_%d" % k, w, 15, 40 + k, WET)
        slat("slat_%d_focus" % k, w, 15, 40 + k, AMB, .18, green=True)
        slat("slat_%d_press" % k, w, 15, 40 + k, AMB, .55)
    for n, pal, d in (("button", WET, .25), ("button_focus", AMB, .18), ("button_pressed", AMB, .55), ("button_disabled", GREY, .5)):
        cv = Cv(); uw.slab(cv, 0, 0, 72, 15, 47, pal, 5, .9, dark=d); out(cv, n, 72, 15)
    for n, pal, d in (("slot", WET, .55), ("slot_selected", AMB, .6)):
        cv = Cv(); uw.slab(cv, 0, 0, 72, 20, 49, pal, 5, 1.0, dark=d); out(cv, n, 72, 20)
    for n, pal, d in (("row_focus", AMB, .62), ("row_deny", GREY, .4)):
        cv = Cv(); uw.slab(cv, 0, 0, 238, 16, 61, pal, 6, 1.0, dark=d); out(cv, n, 238, 16)
    for n, pal, d in (("tab", WET, .35), ("tab_active", AMB, .18)):
        cv = Cv(); uw.slab(cv, 0, 0, 72, 17, 70, pal, 4, .9, dark=d); out(cv, n, 72, 17)
    cv = Cv(); uw.slab(cv, 0, 0, 40, 18, 52, WET, 3, .8, dark=.7); out(cv, "panel_inset", 40, 18)
    # konar na ekranie tytulowym
    cv = Cv()
    b = uw.slab(cv, -8, 14, 352, 9, 31, WET, 4, 2.2, knots=((58, 18, 3), (251, 18, 3)))
    uw.moss(cv, b, 12, MOSS, .62, 5)
    out(cv, "title_beam", 320, 26)


def controls():
    # suwak: rowek z zywica, uchwyt = plasterek galazki
    cv = Cv(); uw.slab(cv, 0, 0, 72, 7, 80, WET, 3, .5, dark=.3); groove(cv, 2, 2, 68, 2); out(cv, "slider_track", 72, 7)
    cv = Cv(); uw.slab(cv, 0, 0, 72, 7, 80, WET, 3, .5, dark=.3); resin_line(cv, 2, 2, 70, 3); out(cv, "slider_fill", 72, 7)
    for n, pal in (("slider_grab", WET), ("slider_grab_focus", AMB)):
        cv = Cv(); q = np.hypot(X - 6, Y - 6)
        cv.put(q < 6.3, pal[0]); cv.put(q < 5.3, pal[3]); cv.put(q < 4.4, pal[6]); cv.put((q < 3.3) & (q >= 2.3), pal[4]); cv.put(q < 1.2, pal[3])
        out(cv, n, 13, 13)

    def pit(cv, cx, cy, r=6):
        q = np.hypot(X - cx, Y - cy)
        cv.put(q < r + 1, WET[0]); cv.put(q < r, WET[4]); cv.put((q < r) & (Y > cy + r * .5), WET[5]); cv.put(q < r - 1.4, hx("0b0709"))
    for n, x, c in (("toggle_off", 7, "8a7a68"), ("toggle_on", 23, "9be85a")):
        cv = Cv(); pit(cv, 7, 7); pit(cv, 23, 7); uw.orb(cv, x, 7, c, 3.2); out(cv, n, 31, 15)
    for n, c in (("check_off", None), ("check_on", "9be85a"), ("radio_off", None), ("radio_on", "ffc860")):
        cv = Cv(); pit(cv, 6, 6, 5.4)
        if c:
            uw.orb(cv, 6, 6, c, 2.6)
        out(cv, n, 13, 13)
    cv = Cv(); pit(cv, 3, 3, 3.2); out(cv, "pip_off", 7, 7)
    cv = Cv(); pit(cv, 3, 3, 3.2); cv.put(np.hypot(X - 3, Y - 3) < 2.2, AMB[4]); cv.put(np.hypot(X - 2.6, Y - 2.6) < 1.2, AMB[5]); cv.put((X == 2) & (Y == 2), AMB[6]); out(cv, "pip_on", 7, 7)
    cv = Cv(); uw.slab(cv, 0, 0, 72, 9, 90, WET, 3, .6, dark=.3); groove(cv, 3, 3, 66, 3); out(cv, "bar_back", 72, 9)
    cv = Cv(); resin_line(cv, 0, 0, 24, 3); out(cv, "bar_fill", 24, 3)
    cv = Cv(); uw.slab(cv, 0, 0, 7, 20, 91, WET, 3, .6, vert=True); out(cv, "scroll_grab", 7, 20)
    # przegroda: strzepka grzybni
    cv = Cv()
    for x in range(48):
        y = 2 + round(math.sin(x / 48 * math.tau))
        cv.put((X == x) & (Y == y), WET[4] if x % 7 else WET[5])
        if x in (9, 31):
            cv.put((X == x) & (Y == y - 1), WET[5])
    out(cv, "divider", 48, 5)
    # strzepka, na ktorej wisza przyciski
    cv = Cv()
    for y in range(24):
        x = 2 + round(1.2 * math.sin(y * .5))
        cv.put((abs(X - x) == 1) & (Y == y), WET[0]); cv.put((X == x) & (Y == y), hx("a39a86") * (.7 if y % 5 == 0 else 1))
    out(cv, "thread", 5, 24)
    art(["#........", "##.......", "#o#......", "#oo#.....", "#ooo#....", "#oooo#...", "#ooooo#..", "#oomm##..",
         "#om#.....", "#m#......", "##......."], "cursor", {"#": "120804", "o": "fff2b8", "m": "f0a040"})
    art(["##.....", "#mm#...", ".#mo#..", "..#oo#.", "...#oo#", "..#oo#.", ".#mo#..", "#mm#...", "##....."],
        "pointer", {"#": "120804", "o": "fff2b8", "m": "f0a040"})


def logo():
    """MOSSBEAR z galazek; O to plaster drewna z kropla zywicy w rdzeniu"""
    cv = Cv()
    a, xs = uw.twigs(cv, "M@SSBEAR", 126, 16, 2.6, 2.7, 1, 8.6)
    cx = xs[1]
    cv.put(np.hypot(X - cx, Y - 29) < 17, uw.KEY)
    q = uw.slice_(cv, cx, 29, 15.5, 1.0)
    uw.resin(cv, cx, 29, 3.4)
    a = (a & (np.hypot(X - cx, Y - 29) >= 17)) | (q < 15.5)
    uw.moss(cv, a, 3, MOSS, .6, 5)
    out(cv, "logo", 252, 50)


def sheet():
    fs = sorted(x for x in os.listdir(OUT) if x.endswith(".png"))
    im = Image.new("RGBA", (560, 900), h("16302f"))
    x = y = 4
    rowh = 0
    for n in fs:
        if n.endswith("_dry.png"):
            continue
        s = Image.open(os.path.join(OUT, n)).convert("RGBA")
        if x + s.width > 556:
            x, y, rowh = 4, y + rowh + 4, 0
        im.alpha_composite(s, (x, y))
        x += s.width + 4
        rowh = max(rowh, s.height)
    im = im.crop((0, 0, 560, y + rowh + 4)).resize((1120, (y + rowh + 4) * 2), 0)
    im.save(os.path.join(os.path.dirname(__file__), "../../docs/concept/ui_kit.png"))


hud()
windows()
controls()
icons()
logo()
sheet()
print(len([f for f in os.listdir(OUT) if f.endswith(".png")]), "plikow")
