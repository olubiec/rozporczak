"""Pixel-art props for the core loop (diatom, glow spore pod, silica cyst).
Run: python tools/generators/build_core_loop_props.py
"""
from PIL import Image
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "sprites", "props")


def save(name, rows, pal):
    h = len(rows)
    w = len(rows[0])
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != ".":
                im.putpixel((x, y), pal[ch])
    im.save(os.path.join(OUT, name))
    print("wrote", name)


# Okrzemka (pennate diatom): wydluzona krzemionkowa skorupka z prazkami
save("diatom.png", [
    "................",
    "................",
    "................",
    "................",
    "................",
    "...oooooooooo...",
    "..olwlwlwlwlwo..",
    ".olsmsmsmsmsmso.",
    ".olsmsmcmsmsmso.",
    "..odmdmdmdmdmo..",
    "...oooooooooo...",
    "................",
    "................",
    "................",
    "................",
    "................",
], {
    "o": (58, 96, 110, 255), "l": (232, 250, 252, 255), "w": (191, 227, 234, 255),
    "s": (150, 200, 212, 255), "m": (120, 170, 186, 255), "d": (96, 140, 156, 255),
    "c": (255, 236, 160, 255),
})

# Zarodnik grzybni: swiecaca kulka na trzonku
save("spore_pod.png", [
    "................",
    "................",
    "................",
    "......oooo......",
    ".....oLLlLo.....",
    "....oLLlllgo....",
    "....olllllgo....",
    "....olllggdo....",
    ".....oggddo.....",
    "......oddo......",
    ".......ss.......",
    ".......ss.......",
    "......s..s......",
    "................",
    "................",
    "................",
], {
    "o": (24, 84, 80, 255), "L": (230, 255, 248, 255), "l": (111, 240, 216, 255),
    "g": (60, 190, 172, 255), "d": (36, 130, 120, 255), "s": (210, 200, 170, 255),
})

# Cysta krzemionkowa: twarda szklista skorupa z widocznym lupem w srodku (2 klatki: cala / pekajaca)
cyst = [
    "........oooooo..........oooooo..",
    "......oollwwllo.......oollw.llo.",
    ".....olwwssssslo.....olwws.sslo.",
    "....olwsscbbsssdo...olwssc.bssdo",
    "....owssbbttbssdo...owss.bttbsdo",
    "....olsbttyytbsdo...ols.btty.bdo",
    "....olsbtyyytbsdo...olsbty.ytbdo",
    "....owssbttbssddo...ows.sbttb.do",
    ".....oddsssssddo.....odd.ssssdo.",
    "......oodddddoo.......oodd.ddoo.",
    "........oooooo..........oooooo..",
]
save("silica_cyst.png", [r + "" for r in cyst], {
    "o": (52, 80, 92, 255), "l": (240, 252, 252, 255), "w": (200, 232, 238, 255),
    "s": (150, 196, 208, 255), "d": (98, 140, 154, 255), "c": (255, 255, 255, 255),
    "b": (90, 160, 140, 255), "t": (111, 240, 216, 255), "y": (255, 227, 110, 255),
})
