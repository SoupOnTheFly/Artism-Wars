#!/usr/bin/env python3
"""Placeholder art for the unlockable families, the title screen and menus.

    python3 tools/placeholder_art.py            # writes every SVG
    python3 tools/placeholder_art.py soup snow  # only these families

Each picture is a small SVG that Godot imports like a PNG. Real art replaces
one by changing the "sprite" path in data/presentation/families/<id>.json
(or "menu_art" in default.json); see art/PROMPTS.md and art/README.md.

A family is one line of creatures per role (LINES), a siege line, a paid troop
and two heroes. A line function takes a level from 1 to 4 (the last one is the
tier 6 milestone) and adds detail as it grows.
Creatures face right and stand on the bottom edge of a 192 x 192 picture.
"""
import math
import os
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art")
INK = "#1c1512"
SKIN = "#f3c9a0"
GOLD = "#f4c542"
STEEL = "#b9c4cf"
WOOD = "#9a6636"
WHITE = "#fdfaf0"


# --- pen --------------------------------------------------------------------

class Pic:
    def __init__(self, w=192, h=192):
        self.w, self.h, self.out = w, h, []

    def add(self, s):
        self.out.append(s)

    def style(self, fill, sw, stroke=INK, op=1.0):
        s = f'fill="{fill}" stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"'
        return s + (f' opacity="{op}"' if op < 1 else "")

    def e(self, x, y, rx, ry, fill, sw=5, op=1.0, stroke=INK):
        self.add(f'<ellipse cx="{x:g}" cy="{y:g}" rx="{rx:g}" ry="{ry:g}" {self.style(fill, sw, stroke, op)}/>')

    def r(self, x, y, w, h, fill, rad=6, sw=5, op=1.0, stroke=INK):
        self.add(f'<rect x="{x:g}" y="{y:g}" width="{w:g}" height="{h:g}" rx="{rad:g}" {self.style(fill, sw, stroke, op)}/>')

    def p(self, pts, fill, sw=5, op=1.0, stroke=INK):
        self.add(f'<polygon points="{" ".join(f"{x:g},{y:g}" for x, y in pts)}" {self.style(fill, sw, stroke, op)}/>')

    def d(self, path, fill="none", sw=5, stroke=INK, op=1.0):
        self.add(f'<path d="{path}" {self.style(fill, sw, stroke, op)}/>')

    def limb(self, path, col, w=12):
        """A thick outlined stroke: arms, legs, tails, poles."""
        self.d(path, "none", w + 8)
        self.d(path, "none", w, col)

    def eye(self, x, y, s=7, angry=False):
        self.e(x, y, s, s * 1.15, "#ffffff", 3)
        self.e(x + s * 0.35, y, s * 0.45, s * 0.55, INK, 0)
        if angry:
            self.d(f"M{x - s:g} {y - s * 1.5:g} L{x + s:g} {y - s * 0.8:g}", "none", 5)

    def wheel(self, x, y, r=20, col=WOOD):
        self.e(x, y, r, r, col, 6)
        self.e(x, y, r * 0.35, r * 0.35, GOLD, 4)

    def crown(self, x, y, s=1.0):
        self.p([(x - 18 * s, y), (x - 20 * s, y - 20 * s), (x - 9 * s, y - 10 * s), (x, y - 25 * s), (x + 9 * s, y - 10 * s),
                (x + 20 * s, y - 20 * s), (x + 18 * s, y)], GOLD, 4)

    def star(self, x, y, r, fill=GOLD, sw=3, n=5):
        pts = []
        for i in range(n * 2):
            a = -math.pi / 2 + i * math.pi / n
            k = r if i % 2 == 0 else r * 0.45
            pts.append((x + math.cos(a) * k, y + math.sin(a) * k))
        self.p(pts, fill, sw)

    def glow(self, x, y, r, col):
        for k, op in ((1.0, 0.18), (0.75, 0.22)):
            self.e(x, y, r * k, r * k, col, 0, op)

    def group(self, transform, fn):
        self.add(f'<g transform="{transform}">')
        fn()
        self.add("</g>")

    def save(self, rel):
        path = os.path.join(ROOT, rel)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, "w") as f:
            f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{self.w}" height="{self.h}" viewBox="0 0 {self.w} {self.h}">\n'
                    + "\n".join(self.out) + "\n</svg>\n")


def person(c, shirt, pants, lv=1, skin=SKIN, cape="", arm=True):
    """A stocky figure; returns the hand position for a weapon."""
    if cape:
        c.p([(70, 88), (110, 88), (92, 176), (34, 172)], cape)
    c.limb("M80 140 L76 178 L88 180", pants, 14)
    c.limb("M106 140 L110 178 L122 180", pants, 14)
    c.r(64, 86, 58, 62, shirt, 16)
    if lv >= 2:
        c.r(64, 126, 58, 10, INK, 2, 0)
        c.r(86, 122, 16, 16, GOLD, 3, 3)
    if lv >= 3:
        c.e(66, 94, 15, 12, GOLD if lv == 4 else STEEL)
        c.e(118, 94, 15, 12, GOLD if lv == 4 else STEEL)
    c.e(96, 58, 32, 31, skin)
    c.eye(102, 58, 6, lv >= 2)
    c.eye(118, 58, 6, lv >= 2)
    if arm:
        c.limb("M100 104 L134 116", shirt, 13)
        c.e(138, 117, 9, 9, skin, 4)
    return 138, 117


def tier_marks(c, lv):
    if lv == 4:
        c.star(24, 24, 15)


# --- archers ----------------------------------------------------------------

def bow(c, x, y, s, col, arrow="#e8e2d0"):
    c.d(f"M{x - 4} {y - 48 * s} L{x - 4} {y + 48 * s}", "none", 3, "#e8e2d0")
    c.limb(f"M{x - 4} {y - 48 * s} Q{x + 34 * s} {y} {x - 4} {y + 48 * s}", col, 6)
    c.d(f"M{x - 30} {y} L{x + 34} {y}", "none", 5, arrow)
    c.p([(x + 32, y - 8), (x + 48, y), (x + 32, y + 8)], STEEL, 3)


def hood(c, col, feather=""):
    c.d("M62 66 Q58 18 100 20 Q134 24 128 46 Q100 36 86 50 Q80 66 84 86 Q66 84 62 66 Z", col)
    if feather:
        c.p([(78, 32), (44, 4), (52, 34)], feather, 4)


def archers_t1(c):
    x, y = person(c, "#7fb84a", "#6b4a2e")
    hood(c, "#5f9436")
    bow(c, x, y, 0.8, WOOD)


def archers_a(c, lv):
    x, y = person(c, ["", "", "#5f9e3c", "#3f8050", "#2f6f6a"][lv], "#5a3e28", lv, cape="#2f5a33" if lv >= 3 else "")
    hood(c, ["", "", "#4a7f2c", "#2f6640", "#235a58"][lv], "#e24b3b" if lv < 4 else GOLD)
    if lv == 4:
        c.glow(x + 30, y, 40, "#8ff5e0")
    bow(c, x, y, 0.9 + 0.13 * lv, [0, 0, WOOD, "#d6b25a", "#8ff5e0"][lv], "#8ff5e0" if lv == 4 else "#e8e2d0")
    tier_marks(c, lv)


def archers_b(c, lv):
    x, y = person(c, ["", "", "#8a6a3f", "#7a7f88", "#56606e"][lv], "#4a3a2a", lv)
    c.d("M64 56 Q64 22 98 22 Q130 22 130 48 L64 56 Z", STEEL if lv < 4 else GOLD)
    s = 0.9 + 0.1 * lv
    c.limb(f"M{x - 30} {y} L{x + 34} {y}", WOOD, 9)
    c.limb(f"M{x + 12} {y - 34 * s} Q{x + 34} {y} {x + 12} {y + 34 * s}", "#6b7480", 7)
    c.p([(x + 30, y - 8), (x + 50, y), (x + 30, y + 8)], "#ff8a3a" if lv == 4 else STEEL, 3)
    tier_marks(c, lv)


def archers_s(c, lv):
    c.r(24, 122, 126, 26, WOOD)
    c.limb("M86 124 L86 92", WOOD, 12)
    s = 0.8 + 0.18 * lv
    c.limb(f"M{110} {92 - 46 * s} Q{148} 92 110 {92 + 34 * s}", "#6b7480" if lv > 1 else "#b5793c", 9)
    c.limb("M34 100 L150 88", "#7a5230", 10)
    c.p([(148, 76), (184, 86), (150, 100)], ["", STEEL, STEEL, GOLD, "#ff5a36"][lv], 4)
    if lv in (1, 4):
        c.d("M156 74 Q150 54 166 44 Q166 58 178 62 Q180 76 168 80 Z", "#ff9a2e", 4)
    if lv >= 3:
        c.p([(30, 122), (30, 66), (70, 78), (30, 92)], "#5f9436", 4)
    for x in ([50, 128] if lv < 3 else [42, 88, 134]):
        c.wheel(x, 162, 22)
    tier_marks(c, lv)


def archers_paid(c):
    c.r(20, 104, 130, 44, WOOD)
    for i in range(5):
        c.d(f"M{44 + i * 22} 112 L{70 + i * 22} {48 + i * 4}", "none", 6, "#e8e2d0")
        c.p([(62 + i * 22, 50 + i * 4), (76 + i * 22, 28 + i * 4), (80 + i * 22, 54 + i * 4)], STEEL, 3)
    c.r(20, 118, 130, 30, "#7fb84a")
    c.wheel(50, 162, 22)
    c.wheel(122, 162, 22)


# --- dogs -------------------------------------------------------------------

def dog(c, col, belly, lean=False, ear="flop", size=1.0, collar="#d9434a", spikes=False, angry=False, muzzle=None):
    h = 30 if lean else 40
    muzzle = muzzle or belly
    c.limb("M46 112 Q20 96 24 70", col, 10)
    for x in (52, 72, 112, 130):
        c.limb(f"M{x} 128 L{x + (6 if lean else 2)} 180", col, 11 if lean else 16)
    c.e(90, 118, 54, h, col)
    c.e(96, 132, 34, h * 0.42, belly, 0)
    c.limb("M122 104 L134 76", col, 20 if lean else 28)
    c.e(136, 66, 30 if not lean else 25, 28 if not lean else 22, col)
    c.e(160, 76, 21 if not lean else 24, 14 if not lean else 10, muzzle)
    c.e(177, 70, 7, 6, INK, 0)
    c.eye(142, 60, 7, angry)
    if ear == "flop":
        c.d("M120 46 Q98 50 104 84 Q120 84 126 58 Z", col)
    else:
        c.p([(112, 50), (112, 16), (134, 42)], col)
    c.d("M112 88 Q126 98 142 94", "none", 13)
    c.d("M112 88 Q126 98 142 94", "none", 7, collar)
    if spikes:
        for x, y in ((112, 92), (124, 97), (137, 97)):
            c.p([(x - 6, y), (x, y + 15), (x + 6, y)], STEEL, 3)


def dogs_t1(c):
    dog(c, "#e0aa66", "#f6e0b8")
    c.d("M160 88 Q164 106 172 90 Z", "#ff7b8a", 3)


def dogs_a(c, lv):
    dog(c, ["", "", "#a9aeb8", "#7c7f8a", "#4b4f60"][lv], ["", "", "#dfe3ea", "#c2c5d0", "#9aa0ba"][lv], True, "up", collar=GOLD if lv == 4 else "#d9434a", angry=lv > 2)
    if lv >= 3:
        c.p([(60, 92), (76, 66), (84, 90), (100, 66), (108, 92)], "#5b5e69" if lv == 3 else "#dfe6ff", 4)
    if lv == 4:
        c.crown(124, 40, 0.9)
    tier_marks(c, lv)


def dogs_b(c, lv):
    dog(c, ["", "", "#c79a72", "#8a5a3c", "#6a4030"][lv], ["", "", "#f4e6d2", "#e2c29c", "#d8b088"][lv], collar="#3a3a44", spikes=True, angry=True)
    c.p([(154, 86), (158, 74), (162, 87)], WHITE, 3)
    if lv >= 3:
        c.d("M44 104 Q90 62 134 98 L128 118 Q90 92 50 122 Z", STEEL if lv == 3 else GOLD)
    if lv == 4:
        c.crown(136, 40)
    tier_marks(c, lv)


def dogs_s(c, lv):
    dog(c, ["", "#8a5a34", "#b07a48", "#d59a55", "#6f7d8f"][lv], "#ecd2a4", ear="flop")
    c.d("M112 44 Q136 16 162 46 Z", GOLD)
    if lv == 1:
        c.limb("M150 118 L176 150", WOOD, 8)
        c.p([(166, 146), (188, 138), (188, 170), (174, 172)], STEEL)
    else:
        c.limb(f"M60 88 L{70 + lv * 6} {54 - lv * 6} L{104 + lv * 12} {24}", "#f0a81e", 12)
        c.p([(100 + lv * 12, 14), (134 + lv * 12, 20), (124 + lv * 12, 50), (104 + lv * 12, 44)], STEEL)
    if lv >= 3:
        c.r(40, 78, 62, 30, "#f0a81e")
    tier_marks(c, lv)


def dogs_paid(c):
    c.group("translate(66 40) scale(.66 .78)", lambda: dog(c, "#8fa0b4", "#eef3f8", ear="up", angry=True))
    c.d("M10 176 L92 176 Q108 176 104 160", "none", 9, WOOD)
    c.r(12, 112, 70, 50, "#d9434a")
    c.e(46, 104, 26, 20, "#6b7480")
    c.d("M80 126 L118 124", "none", 5, "#e8e2d0")


# --- soup -------------------------------------------------------------------

def bowl(c, x, y, w, col, soup, steam=True):
    if steam:
        for k in (-0.35, 0.05, 0.42):
            c.d(f"M{x + w * k:g} {y - 14} q-9 -12 0 -22 q9 -10 0 -20", "none", 5, "#ffffff", 0.8)
    c.d(f"M{x - w} {y} Q{x - w * 0.8:g} {y + w} {x - w * 0.3:g} {y + w} L{x + w * 0.3:g} {y + w} Q{x + w * 0.8:g} {y + w} {x + w} {y} Z", col)
    c.e(x, y, w, w * 0.24, soup)


def wings(c, x, y, s=1.0, col="#ffffff"):
    for side in (-1, 1):
        c.d(f"M{x + side * 30 * s:g} {y} q{side * 20 * s:g} {-54 * s:g} {side * 56 * s:g} {-52 * s:g} q{side * 6 * s:g} {20 * s:g} {side * -8 * s:g} {30 * s:g} "
            f"q{side * 2 * s:g} {16 * s:g} {side * -14 * s:g} {20 * s:g} q{side * -8 * s:g} {12 * s:g} {side * -34 * s:g} {10 * s:g} Z", col)


def soup_t1(c):
    c.limb("M78 158 L74 182 L88 182", "#e8c99a", 10)
    c.limb("M112 158 L116 182 L130 182", "#e8c99a", 10)
    c.d("M30 146 Q28 82 96 64 Q164 82 162 146 Q150 172 96 172 Q42 172 30 146 Z", "#f7e3bd")
    for x in (70, 84, 98, 112, 126):
        c.d(f"M96 62 Q{x} 78 {x + (x - 98) * 0.6:g} 104", "none", 4, "#c79d62")
    c.e(96, 60, 12, 9, "#f7e3bd")
    c.eye(108, 122, 9)
    c.eye(134, 122, 9)
    c.d("M112 142 Q124 152 136 142", "none", 5)


def soup_a(c, lv):
    x, y = person(c, ["", "", "#e2563b", "#b83a2e", "#7b2433"][lv], "#4a3a34", lv, cape="#e8c06a" if lv >= 3 else "")
    for k in range(6):
        c.limb(f"M{70 + k * 11} 34 q-6 12 0 22 q6 8 0 {14 + (k < 2) * 24}", "#f6d778", 5)
    c.d("M52 36 Q96 -6 140 36 Q96 48 52 36 Z", ["", "", "#f5f0e4", "#c23b32", GOLD][lv])
    c.eye(108, 64, 6, True)
    c.eye(124, 64, 6, True)
    c.limb(f"M{x} {y + 8} L{x + 30} {y - 44 - lv * 6}", STEEL if lv < 4 else "#ffe9a0", 8)
    if lv == 2:
        c.e(x + 34, y - 62, 13, 17, STEEL)
    else:
        c.limb(f"M{x + 12} {y + 10} L{x + 44} {y - 44 - lv * 6}", "#c98a4b", 6)
    bowl(c, 66, 118, 25, WHITE, "#e8873a", False)
    tier_marks(c, lv)


def soup_b(c, lv):
    """Soup on the Fly and its bigger flying relatives."""
    s = [0, 0, 1.0, 1.12, 1.2][lv]
    if lv == 4:
        c.glow(96, 100, 92, "#ffb02e")
        for a in range(8):
            x, y = 96 + math.cos(a * math.pi / 4) * 82, 104 + math.sin(a * math.pi / 4) * 78
            c.star(x, y, 9, "#fff0a0", 2)
    wings(c, 96, 104, s)
    bowl(c, 96, 96, 48 + lv * 3, ["", "", "#4f8fd0", "#8a4fa8", "#e2563b"][lv], ["", "", "#ef7a35", "#f4b04a", "#ffe36e"][lv])
    c.eye(110, 122, 10, lv > 2)
    c.eye(134, 122, 10, lv > 2)
    c.d("M112 140 Q124 150 136 140", "none", 5)
    c.e(80, 94, 9, 5, "#7fb84a", 3)
    c.e(110, 98, 9, 5, "#f7e3bd", 3)
    if lv >= 3:
        c.d("M60 92 Q60 58 96 56 Q100 66 74 92", "#7a5230", 4)
        c.e(104, 78, 14, 9, "#9be7ff", 4)
    if lv == 3:
        c.e(96, 168, 12, 15, "#3a3a44")
        c.p([(86, 180), (106, 180), (96, 190)], "#3a3a44", 3)


def soup_s(c, lv):
    if lv == 1:
        c.r(24, 128, 120, 20, WOOD)
        c.limb("M50 126 L132 52", "#8a8f99", 9)
        c.e(142, 42, 25, 17, STEEL)
        c.e(142, 36, 19, 8, "#ef7a35", 3)
    else:
        w = 38 + lv * 6
        c.limb(f"M110 100 L166 {70 - lv * 5}", "#6b7480", 22)
        c.e(168, 68 - lv * 5, 10, 14, "#ef7a35")
        c.e(82, 106, w, w * 0.86, ["", "", "#8f99a8", "#646d7c", "#33343f"][lv])
        c.r(82 - w * 0.75, 58 - lv * 2, w * 1.5, 14, "#c7ced8")
        c.e(82, 54 - lv * 2, 9, 8, GOLD)
        c.eye(92, 98, 9, True)
        c.eye(116, 98, 9, True)
        for x in (50, 74, 96):
            c.d(f"M{x} 148 q-8 14 4 20 q14 -6 6 -22", "#ff8a2e", 3)
    c.wheel(48, 164, 20)
    c.wheel(122, 164, 20)
    tier_marks(c, lv)


def soup_paid(c):
    c.r(20, 84, 72, 64, "#c23b32")
    c.r(14, 72, 84, 16, "#7b2433")
    c.r(88, 104, 74, 44, "#8a5a34")
    c.r(136, 66, 20, 40, "#5a3e28")
    c.e(146, 60, 17, 9, "#b06a34")
    c.r(32, 96, 32, 26, "#ffe9a0")
    c.d("M20 86 Q60 104 92 86 L92 98 Q60 116 20 98 Z", "#b06a34", 4)
    c.p([(162, 148), (186, 160), (162, 168)], STEEL)
    for x in (40, 84, 130):
        c.wheel(x, 164, 20, "#5b6470")


# --- bees -------------------------------------------------------------------

def bee(c, lv=1, body=GOLD, stripe=INK, fat=0, stinger=1.0, angry=False, wing="#d8f1ff"):
    c.e(78, 52, 20, 40, wing, 4, 0.9)
    c.e(108, 50, 20, 42, wing, 4, 0.9)
    c.p([(30, 112), (30 - 26 * stinger, 122), (34, 130)], STEEL if stinger > 1 else INK, 4)
    c.e(82, 118, 54, 36 + fat, body)
    for x in (56, 80):
        c.d(f"M{x} {84 - fat} Q{x - 10} 118 {x} {152 + fat}", "none", 13, stripe)
    c.e(134, 104, 31, 30, body)
    c.d("M128 76 Q128 50 146 46", "none", 5)
    c.d("M146 78 Q154 54 172 56", "none", 5)
    c.e(146, 45, 5, 5, INK, 0)
    c.e(172, 56, 5, 5, INK, 0)
    c.eye(138, 100, 9, angry)
    c.eye(156, 100, 8, angry)
    for x in (66, 88, 108):
        c.d(f"M{x} {150 + fat * 0.6:g} l4 16", "none", 5)


def bees_t1(c):
    bee(c)
    c.d("M136 118 Q146 126 156 116", "none", 4)
    c.d("M110 82 Q134 56 164 86 Z", "#f0a81e")


def bees_a(c, lv):
    if lv == 4:
        c.glow(90, 110, 86, "#ff5a36")
    bee(c, lv, ["", "", "#f0b429", "#f08a24", "#d8432e"][lv], stinger=1.0 + 0.15 * lv, angry=True, wing=["", "", "#d8f1ff", "#ffe6c4", "#ffb8a8"][lv])
    c.d("M106 86 Q134 50 166 88 Z", ["", "", "#6f8f4a", STEEL, "#33343f"][lv])
    c.limb("M110 140 L172 134", WOOD, 6)
    c.p([(166, 124), (190, 132), (168, 144)], STEEL, 4)
    tier_marks(c, lv)


def bees_b(c, lv):
    bee(c, lv, ["", "", "#ffcf4a", "#f7b52c", "#ffd76a"][lv], "#8a4f1c", fat=5 + lv * 2, angry=lv == 3)
    if lv == 2:
        c.d("M108 128 h40 l-4 34 h-32 Z", "#d98a2e")
        c.d("M106 128 q10 18 20 6 q10 14 24 -6 Z", "#ffe07a", 4)
    if lv == 3:
        c.p([(112, 122), (152, 122), (152, 150), (132, 170), (112, 150)], "#d98a2e")
        c.p([(132, 130), (143, 137), (143, 150), (132, 157), (121, 150), (121, 137)], "#ffe07a", 3)
    if lv == 4:
        c.crown(134, 74, 1.1)
        c.p([(34, 88), (8, 168), (70, 156), (72, 88)], "#b23a86")
    tier_marks(c, lv)


def hive(c, x, y, s, col="#e0a038"):
    for k, w in enumerate((26, 40, 48, 44)):
        c.r(x - w * s, y + (k * 19 - 38) * s, w * 2 * s, 22 * s, col, 11 * s)
    c.e(x + 14 * s, y + 18 * s, 12 * s, 12 * s, INK, 0)


def bees_s(c, lv):
    c.e(66, 46, 18, 38, "#d8f1ff", 4, 0.9)
    c.e(112, 44, 18, 38, "#d8f1ff", 4, 0.9)
    if lv == 1:
        bee(c, 1, fat=12)
        c.e(90, 172, 12, 14, "#3a3a44")
    else:
        if lv >= 3:
            c.e(28, 84, 16, 34, "#d8f1ff", 4, 0.9)
            c.e(160, 84, 16, 34, "#d8f1ff", 4, 0.9)
        hive(c, 92, 104, 0.95 + lv * 0.14, ["", "", "#e8b04a", "#d98f2e", "#8c93a0"][lv])
        c.limb("M124 128 L178 138", "#4a4f5a", 15)
        c.e(180, 138, 7, 11, INK, 0)
        for i in range(lv - 1):
            c.e(66 + i * 26, 174, 9, 11, "#3a3a44", 4)
    tier_marks(c, lv)


def bees_g(c, lv):
    """The ground line: honey badgers, black below and white along the back."""
    fur = ["", "#3a3a44", "#3a3a44", "#33343f", "#2b2c36"][lv]
    c.limb("M44 120 Q20 112 14 92", fur, 12)
    for x in (54, 76, 110, 130):
        c.limb(f"M{x} 138 L{x + 3} 176", fur, 17)
        c.d(f"M{x + 6} 184 l9 2", "none", 4, "#e8e2d0")
    c.e(90, 122, 56, 36, fur)
    c.d("M36 116 Q46 82 92 82 Q126 82 140 100 Q92 98 36 116 Z", "#e9e6dc")
    c.e(140, 96, 32, 27, fur)
    c.d("M110 90 Q118 62 144 66 Q166 70 170 90 Q140 80 110 90 Z", "#e9e6dc")
    c.e(118, 76, 8, 8, fur, 4)
    c.e(171, 100, 8, 7, INK, 0)
    c.eye(148, 93, 6, True)
    c.p([(148, 114), (153, 126), (158, 113)], WHITE, 3)
    if lv == 2:
        for x, y in ((52, 92), (72, 84), (94, 82)):
            c.p([(x - 8, y + 4), (x - 5, y - 20), (x + 8, y)], "#6f8f4a", 4)
    if lv >= 3:
        plate = "#e8a832" if lv == 3 else GOLD
        for x, y in ((62, 104), (92, 100), (77, 126), (107, 122)):
            c.p([(x, y - 17), (x + 15, y - 8), (x + 15, y + 8), (x, y + 17), (x - 15, y + 8), (x - 15, y - 8)], plate, 4)
    if lv == 3:
        c.d("M112 78 Q138 42 168 80 Z", "#e8a832")
    if lv == 4:
        c.crown(140, 66, 1.2)
    tier_marks(c, lv)


def bees_paid(c):
    c.limb("M70 150 L68 180", "#8a5a34", 22)
    c.limb("M116 150 L120 180", "#8a5a34", 22)
    c.e(92, 122, 48, 46, "#a06a3c")
    c.e(98, 130, 28, 30, "#e2b980", 0)
    c.e(74, 34, 13, 13, "#8a5a34")
    c.e(124, 32, 13, 13, "#8a5a34")
    c.e(100, 60, 38, 34, "#a06a3c")
    c.e(118, 70, 19, 14, "#e2b980", 4)
    c.e(126, 64, 7, 5, INK, 0)
    c.eye(96, 52, 7, True)
    c.eye(118, 50, 7, True)
    c.d("M130 100 h48 l-5 46 h-38 Z", "#d98a2e")
    c.d("M126 100 q12 24 26 8 q12 18 30 -8 Z", "#ffe07a", 4)


# --- snow -------------------------------------------------------------------

def snow_t1(c):
    x, y = person(c, "#4f9fd8", "#3b5f86")
    c.d("M62 50 Q64 18 98 18 Q132 20 130 46 Z", "#e0544b")
    c.r(58, 42, 78, 13, WHITE, 6)
    c.e(98, 16, 9, 9, WHITE)
    c.d("M70 88 Q96 100 122 86", "none", 13, "#ffd35a")
    c.e(x + 14, y - 12, 19, 19, "#f4fbff")


def snow_a(c, lv):
    if lv == 2:
        c.limb("M126 108 L166 92 M156 96 L164 78", WOOD, 5)
        c.e(94, 144, 48, 40, "#f4fbff")
        c.e(96, 92, 36, 32, "#f4fbff")
        c.e(98, 50, 27, 25, "#f4fbff")
        c.p([(118, 50), (152, 56), (118, 62)], "#ff8a2e", 4)
        c.eye(104, 42, 6, True)
        c.eye(120, 42, 6, True)
        c.r(72, 20, 54, 9, INK, 3)
        c.r(80, -4, 38, 28, "#33343f", 3)
        c.d("M72 72 Q98 86 124 70", "none", 11, "#e0544b")
        for yy in (92, 134, 154):
            c.e(112, yy, 4, 4, INK, 0)
        return
    fur = "#eaf6ff" if lv == 3 else "#b7dcf5"
    c.limb("M70 146 L66 178", fur, 26)
    c.limb("M116 146 L122 178", fur, 26)
    c.p([(40, 160), (32, 120), (44, 74), (74, 50), (120, 50), (148, 78), (154, 122), (142, 160), (120, 152), (96, 164), (70, 152)], fur)
    c.e(112, 74, 30, 25, "#8fb8d8")
    c.eye(108, 68, 7, True)
    c.eye(128, 68, 7, True)
    c.d("M98 86 L132 86 L128 96 L122 87 L110 87 L104 96 Z", WHITE, 3)
    c.limb("M136 104 L168 124", fur, 24)
    c.e(172, 128, 15, 14, "#8fb8d8")
    c.p([(78, 52), (62, 20), (94, 44)], "#d9c7a0", 4)
    c.p([(126, 46), (146, 16), (142, 56)], "#d9c7a0", 4)
    if lv == 4:
        for x in (50, 72, 94):
            c.p([(x - 10, 92), (x, 54), (x + 10, 92)], "#7fd0ff", 4)
    tier_marks(c, lv)


def snow_b(c, lv):
    x, y = person(c, ["", "", "#6fb7dc", "#3f78b8", "#33508f"][lv], "#2f4f78", lv, cape="#dff3ff" if lv >= 3 else "")
    c.d("M60 74 Q54 20 98 18 Q136 20 130 44 Q96 36 86 56 Q82 72 86 88 Z", ["", "", "#cfeaf8", "#5a96d0", "#4a68b0"][lv])
    if lv == 2:
        c.p([(x - 4, y - 6), (x + 50, y - 14), (x, y + 8)], "#a8e4ff")
        c.p([(x - 12, y - 26), (x + 34, y - 34), (x - 8, y - 14)], "#a8e4ff", 4)
    else:
        c.limb(f"M{x} {y + 58} L{x + 8} {y - 58}", "#7a90a8", 8)
        c.glow(x + 9, y - 70, 34, "#bff0ff")
        c.star(x + 9, y - 70, 24, "#bff0ff", 4, 6)
    if lv == 4:
        c.crown(98, 28)
        for a in ((24, 60), (40, 120), (174, 150), (22, 160)):
            c.star(a[0], a[1], 10, WHITE, 2, 6)


def snow_s(c, lv):
    if lv == 1:
        c.e(112, 124, 58, 58, "#f4fbff")
        c.d("M80 98 Q112 70 146 100", "none", 5, "#a9cfe6")
        c.group("translate(-6 74) scale(.6)", lambda: snow_t1(c))
        return
    col = ["", "", "#f0a81e", "#c2503f", "#4a68b0"][lv]
    c.r(24, 92, 104, 56, col)
    c.r(36, 50, 54, 48, col)
    c.r(48, 60, 34, 24, "#bfeaff")
    if lv == 2:
        c.d("M134 84 Q160 120 184 172 L132 172 Q144 128 134 84 Z", STEEL)
    else:
        n = lv
        for i in range(n):
            yy = 78 + i * (96 / n)
            c.p([(128, yy), (186, yy + 20), (128, yy + 34)], "#a8e4ff")
    if lv == 4:
        for x in (30, 56, 82, 106):
            c.p([(x - 12, 52), (x, 10 + (x % 3) * 6), (x + 12, 52)], "#a8e4ff", 4)
    c.r(20, 146, 114, 34, "#33343f", 17)
    for x in (40, 66, 92, 116):
        c.e(x, 163, 9, 9, STEEL, 3)
    tier_marks(c, lv)


def snow_paid(c):
    c.r(18, 88, 140, 66, "#4f9fd8", 12)
    c.r(18, 110, 140, 12, WHITE, 2, 4)
    c.e(56, 62, 20, 20, SKIN)
    c.d("M36 58 Q56 30 78 58 Z", "#e0544b")
    c.eye(64, 62, 5)
    c.limb("M92 88 L84 72", "#33343f", 5)
    c.r(140, 130, 44, 34, STEEL)
    c.r(10, 172, 170, 12, "#bfeaff", 5, 3)
    c.wheel(50, 160, 20, "#33343f")
    c.wheel(118, 160, 20, "#33343f")


# --- balloons ---------------------------------------------------------------

def shine(c, x, y, s=1.0):
    c.e(x, y, 7 * s, 12 * s, "#ffffff", 0, 0.75)


def balloons_t1(c):
    c.limb("M80 156 L76 182", "#4f9fd8", 8)
    c.limb("M108 156 L112 182", "#4f9fd8", 8)
    c.d("M96 40 Q160 76 150 128 Q136 166 96 166 Q56 166 42 128 Q34 76 96 40 Z", "#5cb8f0")
    c.p([(84, 26), (108, 26), (98, 44)], "#5cb8f0")
    shine(c, 66, 92, 1.3)
    c.eye(108, 108, 9)
    c.eye(130, 108, 9)
    c.d("M106 130 Q120 142 134 128", "none", 5)


def balloons_a(c, lv):
    col = ["", "", "#ff6fae", "#ffb52e", "#8b6cf0"][lv]
    neck = 0 if lv != 3 else 36
    oy = 0 if lv != 3 else 14
    for x in (46, 64, 110, 128):
        c.e(x, 156, 13, 30, col)
    c.e(86, 124 + oy * 0.3, 48, 24, col)
    c.e(34, 100, 10, 24, col)
    c.group(f"rotate(18 128 {92 - neck / 2})", lambda: c.e(128, 92 - neck / 2, 14, 26 + neck, col))
    hy = 62 - neck
    c.e(140, hy, 26, 20, col)
    c.e(170, hy + 4, 16, 12, col)
    if lv == 3:
        c.limb(f"M128 {hy - 14} L124 {hy - 26}", col, 5)
        c.limb(f"M144 {hy - 16} L146 {hy - 26}", col, 5)
        for x, y in ((70, 120), (94, 130), (126, 88), (112, 122)):
            c.e(x, y, 7, 6, "#e07a1e", 0)
    else:
        c.e(124, hy - 24, 9, 20, col)
        c.e(142, hy - 26, 9, 20, col)
    c.eye(148, hy - 4, 7, lv > 2)
    shine(c, 72, 114)
    if lv == 4:
        c.crown(136, 28, 0.9)
        for x, k in ((18, "#ff6fae"), (60, "#5cb8f0"), (96, GOLD)):
            c.d(f"M{x} 60 L86 104", "none", 3)
            c.e(x, 40, 15, 19, k, 4)


def balloons_b(c, lv):
    if lv == 2:
        c.limb("M78 150 L74 180", "#33343f", 9)
        c.limb("M104 150 L108 180", "#33343f", 9)
        c.p([(56, 152), (124, 152), (150, 74), (92, 52)], "#8b6cf0")
        c.p([(60, 140), (128, 140), (134, 122), (68, 118)], GOLD, 4)
        c.eye(100, 98, 8)
        c.eye(120, 104, 8)
        for i, (x, y) in enumerate(((124, 40), (150, 30), (170, 56), (178, 84), (104, 26), (152, 58))):
            c.star(x, y, 9, ["#ff6fae", GOLD, "#5cb8f0", "#7fd06a"][i % 4], 2)
        return
    n = 1 if lv == 3 else 3
    if lv == 4:
        c.glow(120, 60, 74, "#ffcf5a")
    for i in range(n):
        dx = (i - (n - 1) / 2) * 44
        col = ["#e0544b", "#5cb8f0", "#7fd06a"][i]
        c.limb(f"M{96 + dx} 150 L{96 + dx} 184", WOOD, 5)
        c.p([(74 + dx, 154), (62 + dx, 172), (130 + dx, 172), (118 + dx, 154)], GOLD, 4)
        c.r(74 + dx, 64, 44, 92, col)
        c.p([(68 + dx, 66), (96 + dx, 18), (124 + dx, 66)], GOLD)
        for yy in (84, 134):
            c.d(f"M{76 + dx} {yy} L{116 + dx} {yy - 10}", "none", 7, WHITE)
        c.eye(92 + dx, 104, 7, True)
        c.eye(108 + dx, 104, 7, True)
    for a in range(6):
        x, y = 150 + math.cos(a) * 24, 44 + math.sin(a * 1.7) * 26
        c.star(x, y, 7, "#ffe36e", 2)


def balloons_s(c, lv):
    if lv <= 2:
        col = "#ff6fae" if lv == 1 else "#4a4f6a"
        c.d("M96 6 Q164 10 156 74 Q148 106 112 128 L80 128 Q44 106 36 74 Q28 10 96 6 Z", col)
        c.d("M96 8 Q70 60 88 126 M96 8 Q124 60 104 126", "none", 5, WHITE if lv == 1 else "#e0544b")
        c.d("M80 128 L78 146 M112 128 L114 146", "none", 4)
        c.r(68, 144, 56, 36, WOOD)
        c.e(130, 164, 11, 11, "#33343f")
        if lv == 2:
            c.eye(90, 60, 10, True)
            c.eye(118, 60, 10, True)
    else:
        col = "#8fa0b4" if lv == 3 else "#6b3f8f"
        c.p([(34, 72), (4, 38), (4, 116), (34, 92)], "#e0544b" if lv == 3 else GOLD)
        c.e(102, 80, 82, 46, col)
        c.d("M24 80 L184 80", "none", 6, "#e0544b" if lv == 3 else GOLD)
        c.eye(136, 64, 9, True)
        c.eye(160, 66, 8, True)
        c.r(66, 124, 76, 30, "#5a4636")
        for x in (80, 100, 120):
            c.e(x, 138, 6, 6, "#ffe9a0", 3)
        for i in range(lv - 1):
            c.e(74 + i * 28, 170, 9, 12, "#33343f")
    tier_marks(c, lv)


def balloons_paid(c):
    c.r(16, 124, 140, 26, "#4f9fd8")
    c.r(124, 96, 46, 54, "#4f9fd8")
    c.r(138, 104, 26, 22, "#d8f1ff")
    cols = ["#ff6fae", GOLD, "#7fd06a", "#5cb8f0"]
    for i in range(4):
        c.r(28, 84 + i * 10, 74, 14, cols[i], 3, 3)
        c.r(78, 40 + i * 10, 34, 14, cols[(i + 1) % 4], 3, 3)
    c.eye(100, 54, 6)
    c.p([(82, 40), (78, 20), (94, 38)], GOLD, 4)
    c.wheel(46, 164, 20, "#33343f")
    c.wheel(132, 164, 20, "#33343f")


# --- ghosts -----------------------------------------------------------------

def ghost(c, col, op=0.95, arms=True):
    c.d("M40 172 Q30 26 98 24 Q160 28 152 168 L136 156 L120 174 L102 156 L84 176 L64 158 Z", col, 5, INK, op)
    if arms:
        c.limb("M136 100 Q160 96 166 78", col, 13)


def ghosts_t1(c):
    ghost(c, "#f7f4ff")
    c.e(106, 78, 9, 14, INK, 0)
    c.e(132, 78, 8, 13, INK, 0)
    c.e(118, 108, 9, 11, INK, 0)


def ghosts_a(c, lv):
    if lv == 4:
        c.glow(96, 96, 94, "#ff4fa0")
    ghost(c, ["", "", "#c9f0dc", "#8f7fe0", "#3a2a5a"][lv])
    glow = ["", "", "#2f8f5a", "#fff27a", "#ff4f6a"][lv]
    c.p([(92, 66), (116, 78), (94, 88)], glow, 3)
    c.p([(148, 66), (124, 78), (146, 88)], glow, 3)
    c.d("M94 108 L104 118 L114 108 L124 118 L134 108 L142 116 L134 130 L104 130 Z", INK, 2)
    c.limb("M58 104 Q30 96 24 74", ["", "", "#c9f0dc", "#8f7fe0", "#3a2a5a"][lv], 12)
    if lv >= 3:
        c.p([(66, 44), (52, 6), (88, 28)], INK, 3)
        c.p([(128, 32), (150, 4), (146, 52)], INK, 3)
    if lv == 2:
        c.p([(162, 52), (186, 40), (184, 76), (164, 78)], WHITE, 4)
    tier_marks(c, lv)


def ghosts_b(c, lv):
    if lv == 2:
        ghost(c, "#a8c8f0")
        c.d("M46 100 Q28 20 98 14 Q146 14 146 52 Q100 34 84 60 Q70 92 72 132 Z", "#4a5f8f")
        c.e(108, 78, 8, 9, WHITE, 3)
        c.e(132, 78, 8, 9, WHITE, 3)
        c.e(120, 110, 13, 19, INK, 0)
        for r in (12, 24):
            c.d(f"M{152 + r} {110 - r} Q{162 + r} 110 {152 + r} {110 + r}", "none", 5, "#c79bff")
        return
    robe = "#2f2a3c" if lv == 3 else "#16131f"
    c.d("M44 180 Q30 40 96 18 Q156 34 150 180 L124 168 L98 182 L70 168 Z", robe)
    c.e(112, 72, 28, 30, "#0c0a10", 0)
    c.e(114, 74, 22, 24, WHITE, 4)
    c.e(110, 72, 6, 8, "#8a4fe0" if lv == 3 else "#ff3a4a", 0)
    c.e(126, 72, 5, 8, "#8a4fe0" if lv == 3 else "#ff3a4a", 0)
    c.d("M106 90 L126 90", "none", 4)
    c.limb("M160 182 L150 26", WOOD, 7)
    c.d("M152 24 Q100 -8 66 34 Q110 14 156 46 Z", STEEL if lv == 3 else "#c79bff")
    c.e(154, 112, 9, 9, WHITE, 4)
    if lv == 4:
        c.crown(100, 24, 0.9)
        c.star(24, 60, 14)


def ghosts_s(c, lv):
    if lv == 1:
        c.d("M96 60 Q92 40 108 30", "none", 10, "#5f8f3a")
        for x, w in ((58, 34), (134, 34), (96, 42)):
            c.e(x, 118, w, 54, "#f08a24")
        c.p([(78, 100), (98, 100), (88, 82)], "#ffe36e", 4)
        c.p([(116, 100), (136, 100), (126, 82)], "#ffe36e", 4)
        c.p([(66, 122), (82, 132), (94, 122), (108, 132), (122, 122), (138, 132), (150, 120), (132, 154), (84, 154)], "#ffe36e", 4)
    elif lv == 2:
        c.d("M24 60 Q92 24 150 60 L142 144 L34 144 Z", "#3a2a5a")
        c.r(48, 76, 36, 38, "#c9f0dc")
        c.r(96, 76, 36, 38, "#c9f0dc")
        c.e(66, 94, 5, 8, INK, 0)
        c.e(76, 94, 5, 8, INK, 0)
        c.limb("M148 124 L184 120", WOOD, 7)
    else:
        n = lv
        col = "#5a4a78" if lv == 3 else "#33294a"
        c.r(26, 76, 136, 76, col)
        for i in range(n):
            x = 44 + i * (100 / (n - 1))
            c.r(x - 18, 46, 36, 70, col)
            c.p([(x - 24, 48), (x, 4 + (i % 2) * 14), (x + 24, 48)], "#1f1830")
            c.r(x - 8, 62, 16, 22, "#ffe36e", 8, 4)
        c.d("M74 152 L74 122 Q94 98 114 122 L114 152 Z", INK, 3)
        c.e(94, 134, 8, 10, "#9ff5b0", 0)
    c.wheel(46, 166, 18, "#4a3a5a")
    c.wheel(138, 166, 18, "#4a3a5a")
    tier_marks(c, lv)


def ghosts_paid(c):
    c.glow(96, 110, 88, "#9ff5e0")
    c.r(20, 72, 60, 76, "#3a5a6a")
    c.r(14, 60, 72, 16, "#22323f")
    c.r(76, 92, 84, 56, "#4f7f8f", 22)
    c.r(128, 52, 20, 42, "#22323f")
    c.d("M138 46 q-20 -18 -6 -32 q14 12 34 2 q-4 22 -28 30", "#e8fff8", 4)
    c.eye(132, 114, 10, True)
    c.r(32, 86, 34, 28, "#9ff5e0")
    c.p([(160, 142), (188, 170), (150, 170)], STEEL)
    for x in (42, 82, 122):
        c.wheel(x, 166, 18, "#22323f")


# --- pirates ----------------------------------------------------------------

def cutlass(c, x, y, s=1.0, col=STEEL):
    c.d(f"M{x} {y} Q{x + 46 * s:g} {y - 14 * s:g} {x + 34 * s:g} {y - 66 * s:g} Q{x + 22 * s:g} {y - 26 * s:g} {x - 6} {y - 12} Z", col)
    c.limb(f"M{x - 12} {y - 12} Q{x} {y + 14} {x + 14} {y + 4}", GOLD, 4)


def bandana(c, col):
    c.d("M62 50 Q66 22 98 22 Q130 24 130 48 Q96 40 62 50 Z", col)
    c.p([(64, 48), (36, 42), (44, 66)], col, 4)


def tricorn(c, col, trim=GOLD):
    c.d("M46 42 Q96 -18 152 38 Q98 24 46 42 Z", col)
    c.d("M46 42 Q98 24 152 38", "none", 6, trim)
    c.e(100, 16, 8, 8, WHITE, 3)


def pirates_t1(c):
    x, y = person(c, WHITE, "#3d6f8f")
    for yy in (100, 116, 132):
        c.d(f"M68 {yy} L118 {yy}", "none", 6, "#3d6f8f")
    bandana(c, "#e0544b")
    c.limb("M100 104 L134 116", WHITE, 12)
    cutlass(c, x, y, 0.8)


def pirates_a(c, lv):
    x, y = person(c, ["", "", "#8a2f3a", "#2f4f78", "#1f1f2c"][lv], "#4a3a2a", lv, cape=["", "", "", "#c23b32", "#5a1f2c"][lv])
    if lv == 2:
        bandana(c, "#33343f")
    else:
        tricorn(c, ["", "", "", "#22304a", "#14141c"][lv])
    c.e(104, 58, 9, 8, INK, 0)
    c.d("M70 44 L130 66", "none", 4)
    if lv >= 3:
        c.d("M80 74 Q104 112 128 74 Q104 84 80 74 Z", "#5a3a22" if lv == 3 else "#3fd0a0", 4)
    cutlass(c, x, y, 0.85 + lv * 0.1, STEEL if lv < 4 else "#8ff5d0")
    tier_marks(c, lv)


def pirates_b(c, lv):
    def gunner():
        person(c, ["", "", "#c98a4b", "#5a6a4a", "#7a2f2f"][lv], "#3a3a44", lv)
        if lv == 4:
            tricorn(c, "#22304a")
        else:
            bandana(c, ["", "", "#e8c06a", "#e0544b"][lv])
    c.group("translate(-26 28) scale(.84)", gunner)
    n = 1 if lv < 4 else 2
    for i in range(n):
        yy = 122 - i * 34
        c.limb(f"M96 {yy + 6} L160 {yy - 8 - lv * 2}", "#3f4652" if lv < 4 else "#8a6a2a", 20 + lv * 3)
        c.e(164, yy - 9 - lv * 2, 9, 14 + lv, INK, 4)
    c.wheel(116, 162, 22)
    if lv == 2:
        c.d("M86 116 q-14 -14 -2 -26", "none", 5, "#ff8a2e")
    tier_marks(c, lv)


def pirates_s(c, lv):
    hull = ["", "#a8713c", "#8f5a30", "#6f4426", "#2f4a4a"][lv]
    top = 118 - lv * 6
    c.d(f"M12 {top} L176 {top - 6} Q170 150 142 156 L44 156 Q18 150 12 {top} Z", hull)
    if lv == 1:
        c.p([(172, 122), (190, 134), (166, 146)], STEEL)
        c.group("translate(34 28) scale(.56)", lambda: pirates_t1(c))
    else:
        sail = WHITE if lv < 4 else "#9ff5d0"
        for i in range(lv - 1):
            x = 92 if lv == 2 else (56 + i * (84 / (lv - 2)))
            c.limb(f"M{x} {top} L{x} 12", WOOD, 6)
            c.d(f"M{x - 22} 22 Q{x + 34} 30 {x + 24} {top - 16} L{x - 22} {top - 18} Q{x} 56 {x - 22} 22 Z", sail, 5)
        c.p([(92, 14), (92, -4), (122, 4)], INK, 3)
        for i in range(lv):
            c.e(48 + i * 26, 132, 8, 8, INK, 3)
    c.wheel(52, 166, 19)
    c.wheel(132, 166, 19)
    tier_marks(c, lv)


def pirates_paid(c):
    for p, w in (("M60 78 Q24 50 34 18 Q42 8 48 20", 12), ("M84 74 Q74 30 96 12", 12), ("M112 76 Q124 34 160 38 Q174 46 160 56", 12), ("M122 92 Q160 84 178 106", 12)):
        c.limb(p, "#b04a8f", w)
    c.e(96, 78, 38, 30, "#c85aa4")
    c.eye(92, 68, 9, True)
    c.eye(116, 68, 9, True)
    c.d("M44 88 L148 88 Q160 132 144 178 L50 178 Q34 132 44 88 Z", WOOD)
    for yy in (104, 160):
        c.d(f"M42 {yy} L150 {yy}", "none", 10, "#6b7480")


# --- orchestra --------------------------------------------------------------

def tails(c, lv, col="#2c2c38"):
    x, y = person(c, col, "#2c2c38", lv, cape="#8a2f3a" if lv == 4 else "")
    c.p([(82, 88), (106, 88), (94, 122)], WHITE, 3)
    c.p([(84, 90), (94, 97), (84, 104)], "#e0544b", 3)
    c.p([(104, 90), (94, 97), (104, 104)], "#e0544b", 3)
    return x, y


def note(c, x, y, col=GOLD):
    c.d(f"M{x + 6} {y} L{x + 6} {y - 24} L{x + 18} {y - 18}", "none", 5, col)
    c.e(x, y, 8, 6, col, 3)


def orchestra_t1(c):
    x, y = tails(c, 1, "#d9a441")
    c.d("M64 48 Q66 18 98 20 Q130 22 128 44 Q96 34 64 48 Z", "#7a4a2a")
    c.d(f"M{x + 8} {y - 44} L{x + 36} {y + 2} L{x - 20} {y + 2} Z", "none", 13)
    c.d(f"M{x + 8} {y - 44} L{x + 36} {y + 2} L{x - 20} {y + 2} Z", "none", 6, STEEL)
    note(c, 168, 50)


def orchestra_a(c, lv):
    x, y = tails(c, lv)
    c.d("M60 56 Q58 16 98 18 Q134 20 130 44 Q100 30 60 56 Z", ["", "", "#5a3a22", "#d8d8e0", "#f7f4ff"][lv])
    if lv == 2:
        c.e(138, 96, 19, 15, "#b5652c")
        c.e(160, 90, 15, 12, "#b5652c")
        c.limb("M166 88 L186 78", "#5a3a22", 5)
        c.d("M120 128 L176 60", "none", 4, "#e8e2d0")
    else:
        c.limb(f"M{x} {y} L{x + 30} {y - 52}", WHITE if lv == 3 else GOLD, 5)
        c.limb("M70 104 L40 84", "#2c2c38", 12)
        c.e(36, 81, 8, 8, WHITE, 4)
        for a in ((166, 40), (30, 50), (184, 96)):
            note(c, *a, col="#ffe08a")
    if lv == 4:
        c.glow(168, 62, 30, "#ffe08a")
        c.crown(98, 24, 0.9)


def orchestra_b(c, lv):
    if lv == 2:
        person(c, "#c23b32", WHITE, 2)
        c.r(66, 6, 62, 40, "#c23b32", 6)
        c.r(60, 40, 76, 10, INK, 3, 2)
        c.r(70, 104, 84, 50, WHITE, 6)
        c.r(66, 100, 92, 12, GOLD, 4)
        c.r(66, 146, 92, 12, GOLD, 4)
        c.d("M72 112 L92 146 L112 112 L132 146 L152 112", "none", 4, "#c23b32")
        c.limb("M150 92 L122 100", WOOD, 5)
        return
    brass = "#e0ad3a" if lv == 3 else "#f7cf5a"
    c.limb("M74 146 L68 180", brass, 18)
    c.limb("M114 146 L122 180", brass, 18)
    c.e(94, 116, 46, 44, brass)
    c.e(94, 116, 24, 22, "#a8772a")
    c.limb("M64 92 Q46 56 74 40", brass, 18)
    c.p([(44, 40), (36, 6), (118, 6), (104, 40)], brass)
    c.e(77, 8, 40, 9, "#7a5218")
    c.eye(108, 82, 8, True)
    c.eye(128, 84, 8, True)
    c.limb("M132 116 L166 122", brass, 16)
    c.e(170, 122, 14, 14, brass)
    if lv == 4:
        c.crown(134, 62, 0.8)
        c.star(94, 116, 16)


def orchestra_s(c, lv):
    if lv == 1:
        c.d("M30 86 Q34 150 96 154 Q158 150 162 86 Z", "#b5652c")
        c.e(96, 84, 68, 19, WHITE)
        c.limb("M112 74 L152 32", WOOD, 6)
        c.e(156, 28, 12, 12, "#e8e2d0")
    elif lv == 2:
        c.limb("M62 120 L156 74", "#d9a441", 32)
        c.e(162, 72, 14, 21, INK)
        c.r(34, 126, 100, 22, "#8a2f3a")
        note(c, 178, 40)
    elif lv == 3:
        c.d("M20 76 Q90 28 176 76 L176 112 L20 112 Z", "#22222c")
        c.p([(24, 70), (60, 6), (168, 34), (172, 72)], "#33333f")
        c.r(28, 106, 146, 16, WHITE, 2, 4)
        for x in range(42, 170, 18):
            c.r(x, 106, 7, 10, INK, 0, 0)
        for x in (44, 150):
            c.limb(f"M{x} 124 L{x} 150", "#22222c", 10)
    else:
        for i, h in enumerate((70, 96, 118, 130, 118, 96, 70)):
            c.r(24 + i * 21, 140 - h, 18, h, GOLD if i % 2 else "#f7dc8a", 6, 4)
        c.r(16, 116, 160, 40, "#6f3426")
        c.r(40, 124, 112, 14, WHITE, 2, 4)
        c.eye(84, 104, 10, True)
        c.eye(112, 104, 10, True)
    c.wheel(48, 166, 18)
    c.wheel(144, 166, 18)
    tier_marks(c, lv)


def orchestra_paid(c):
    c.e(58, 112, 40, 40, WHITE)
    c.e(58, 112, 40, 40, "none", 12)
    c.e(58, 112, 40, 40, "none", 6, stroke="#c23b32")
    c.group("translate(14 0)", lambda: person(c, "#2f7a5a", "#33343f", 2))
    c.d("M76 46 Q110 -10 146 44 Z", "#d9a441")
    c.e(112, 8, 24, 6, GOLD, 4)
    c.limb("M140 76 L176 66", GOLD, 10)
    c.p([(170, 48), (190, 40), (190, 92), (172, 82)], GOLD)
    c.r(88, 104, 58, 26, "#e0544b", 5)
    for x in (98, 110, 122, 134):
        c.d(f"M{x} 106 L{x} 128", "none", 4)


# --- dinosaurs --------------------------------------------------------------

def theropod(c, col, belly, s=1.0, jaw=1.0, stripes="", spikes=""):
    c.d("M4 96 Q44 86 66 104 L74 132 Q40 126 4 96 Z", col)
    c.limb("M84 140 L70 160 L82 180 L98 180", col, 18)
    c.limb("M106 138 L104 160 L118 180 L134 180", col, 18)
    c.d("M58 104 Q90 80 104 50 L142 58 Q140 116 122 146 Q86 164 60 134 Z", col)
    c.d("M128 80 Q130 118 114 142 Q104 140 104 128 Q122 104 122 76 Z", belly, 0)
    c.limb("M126 98 L146 108", col, 8)
    c.d(f"M96 28 Q116 8 146 20 L{182 + 4 * jaw:g} 36 L{184 + 4 * jaw:g} 52 L140 58 L{176} {66 + 8 * jaw:g} Q140 {84 + 6 * jaw:g} 106 66 Q90 50 96 28 Z", col)
    for x in (148, 160, 172):
        c.p([(x - 5, 52), (x, 63), (x + 5, 51)], WHITE, 2)
    c.eye(130, 32, 7, True)
    if stripes:
        for x, y in ((66, 104), (82, 92), (96, 74)):
            c.d(f"M{x} {y} l10 18", "none", 7, stripes)
    if spikes:
        for x, y in ((44, 92), (64, 90), (82, 72), (94, 48), (100, 24)):
            c.p([(x - 8, y + 6), (x - 10, y - 16), (x + 10, y)], spikes, 4)


def dinos_t1(c):
    theropod(c, "#6fae5a", "#e6e0a8", stripes="#3f7a3a")


def dinos_a(c, lv):
    col = ["", "", "#7a9a5a", "#a8804a", "#5f6a7a"][lv]
    c.d("M4 122 Q34 98 56 104 L56 136 Q26 136 4 122 Z", col)
    if lv >= 3:
        c.e(12, 122, 16, 15, STEEL if lv == 3 else GOLD)
    for x in (56, 78, 108, 126):
        c.limb(f"M{x} 138 L{x} 178", col, 19)
    c.e(90, 116, 58, 42, col)
    if lv == 2:
        c.d("M118 118 Q100 62 142 50 Q160 80 146 118 Z", "#d98a4a")
        c.e(154, 104, 26, 22, col)
        c.p([(150, 88), (178, 50), (164, 92)], WHITE, 4)
        c.p([(134, 82), (152, 38), (148, 88)], WHITE, 4)
        c.p([(172, 96), (186, 80), (182, 104)], WHITE, 4)
        c.eye(156, 102, 7, True)
    else:
        c.d("M32 112 Q40 62 92 62 Q144 64 148 112 Q92 90 32 112 Z", ["", "", "", "#6f5230", "#c9d2dc"][lv])
        for x, y in ((48, 82), (70, 68), (94, 64), (118, 70), (136, 88)):
            c.p([(x - 10, y + 6), (x, y - 22), (x + 10, y + 6)], WHITE if lv == 3 else GOLD, 4)
        c.e(158, 122, 24, 19, col)
        c.eye(162, 116, 7, True)
        if lv == 4:
            c.d("M138 112 Q156 84 182 112 Z", "#c9d2dc")
    tier_marks(c, lv)


def dinos_b(c, lv):
    theropod(c, ["", "", "#c2703a", "#8a4f3a", "#7a2f3f"][lv], "#f0d8a8", jaw=lv * 0.8,
             stripes="#7a3a1e" if lv == 2 else "", spikes=["", "", "", "#5a2f24", GOLD][lv])
    if lv == 4:
        c.crown(120, 20)
        c.star(24, 40, 14)


def dinos_s(c, lv):
    col = ["", "#8fc0a0", "#6aa58c", "#5a84a8", "#6f5a9a"][lv]
    c.d("M2 142 Q30 104 58 104 L58 136 Q26 134 2 142 Z", col)
    for x in (54, 76, 104, 122):
        c.limb(f"M{x} 138 L{x} 178", col, 21)
    c.e(86, 118, 54, 40, col)
    ny = 74 - lv * 13
    c.limb(f"M122 106 Q150 90 146 {ny + 10}", col, 27)
    c.e(160, ny, 26, 17, col)
    c.eye(160, ny - 5, 6)
    c.d(f"M164 {ny + 7} L182 {ny + 5}", "none", 4)
    if lv >= 2:
        c.r(52, 62, 66, 24, WOOD)
        c.limb("M84 62 L118 34", "#6b7480", 14)
    if lv >= 3:
        c.r(44, 72, 82, 12, "#c23b32")
        c.p([(56, 62), (56, 14), (90, 26), (56, 38)], "#c23b32" if lv == 3 else GOLD, 4)
    tier_marks(c, lv)


def dinos_paid(c):
    c.d("M84 82 Q50 20 6 34 Q34 54 28 82 Q58 78 78 112 Z", "#c2874a")
    c.d("M104 80 Q120 16 176 16 Q154 44 166 70 Q132 72 116 108 Z", "#d99a56")
    c.e(94, 104, 34, 22, "#c2874a")
    c.p([(122, 90), (188, 100), (122, 116)], "#e8c06a")
    c.p([(120, 88), (74, 62), (112, 104)], "#c23b32", 4)
    c.eye(126, 96, 7, True)
    c.limb("M84 124 L82 142 M104 124 L106 142", "#e8c06a", 5)
    c.e(94, 160, 22, 21, "#33343f")
    c.star(94, 160, 11, "#e0544b", 2)


# --- the four roles (Mike, Dec 23): lines and heroes added to the families ----

def pick(lv, *cols):
    return cols[lv - 1]


def shield(c, x, y, s, col, mark=""):
    c.d(f"M{x - 24 * s:g} {y - 36 * s:g} Q{x:g} {y - 46 * s:g} {x + 24 * s:g} {y - 36 * s:g} L{x + 24 * s:g} {y + 8 * s:g} Q{x + 18 * s:g} {y + 34 * s:g} {x:g} {y + 46 * s:g} "
        f"Q{x - 18 * s:g} {y + 34 * s:g} {x - 24 * s:g} {y + 8 * s:g} Z", col, 6)
    if mark:
        c.star(x, y, 14 * s, mark)


def helmet(c, col, plume=""):
    if plume:
        c.d("M92 28 Q60 0 40 40 Q70 30 92 42 Z", plume, 4)
    c.d("M62 66 Q58 20 98 20 Q136 20 132 62 L118 62 L118 48 L92 48 L92 78 Q70 80 62 66 Z", col)


def robe(c, col, lv, trim=GOLD, skin=SKIN):
    """A figure in a long robe: singers, friars, mages."""
    c.d("M70 88 L120 88 L142 180 L50 180 Z", col)
    if lv >= 2:
        c.d("M54 168 L138 168", "none", 8, trim)
    if lv >= 3:
        c.p([(86, 88), (104, 88), (108, 180), (82, 180)], trim, 4)
    c.e(96, 58, 31, 30, skin)
    c.eye(104, 58, 6)
    c.eye(120, 58, 6)
    c.limb("M106 106 L140 112", col, 14)
    c.e(144, 113, 9, 9, skin, 4)


def staff(c, lv, col, x=150):
    c.limb(f"M{x} 176 L{x} 48", WOOD, 7)
    if lv >= 3:
        c.glow(x, 38, 30, col)
    c.star(x, 38, 13 + lv * 3, col, 4)


def archers_tank(c, lv):
    person(c, pick(lv, "#8a9a5a", "#6f8f4a", "#5a7a6a", "#3f6f7a"), "#5a3e28", lv, cape="#2f5a33" if lv >= 3 else "")
    helmet(c, STEEL if lv < 4 else GOLD, "" if lv < 3 else "#e24b3b")
    shield(c, 142, 116, 0.85 + lv * 0.17, pick(lv, WOOD, "#7fb84a", "#8f99a8", GOLD), pick(lv, "", WHITE, GOLD, "#8ff5e0"))
    tier_marks(c, lv)


def archers_support(c, lv):
    robe(c, pick(lv, "#a8743c", "#8a5a34", "#6b4a2e", "#3f6f4a"), lv, "#e8d8a0")
    c.d("M66 46 Q70 26 96 26 Q124 26 128 46", "none", 13, "#6b3f1e")
    if lv == 1:
        c.r(132, 96, 34, 40, "#c23b32", 4)
        c.d("M149 104 L149 126 M140 114 L158 114", "none", 5, GOLD)
    else:
        staff(c, lv, "#d8f0a0")
    tier_marks(c, lv)


def dogs_pup(c):
    c.group("translate(24 44) scale(.8)", lambda: dog(c, "#d9b48c", "#f7ead8", collar="#3a3a44", angry=True))


def dogs_support(c, lv):
    """Howlers: head up, singing at the moon."""
    col = pick(lv, "#d8a868", "#b5723c", "#7f8a9a", "#e8ecf8")
    if lv >= 3:
        c.glow(150, 34, 38, "#fff2b0")
        c.e(150, 34, 20, 20, "#fff2b0", 4)
    c.limb("M46 132 Q18 116 20 88", col, 11)
    for x in (54, 74, 104, 120):
        c.limb(f"M{x} 138 L{x + 2} 180", col, 15)
    c.e(86, 128, 48, 36, col)
    c.e(104, 134, 26, 24, "#fbf1de", 0)
    c.limb("M112 112 L118 80", col, 26)
    c.e(116, 68, 27, 25, col)
    c.p([(118, 46), (152, 26), (160, 42), (136, 66)], col)
    c.e(158, 32, 7, 6, INK, 0)
    c.d("M94 60 Q76 78 88 104 Q102 98 104 72 Z", pick(lv, "#8a5a34", "#7a4a2a", "#4a5566", "#a8b4d8"))
    c.eye(120, 60, 6)
    c.d("M98 96 Q112 106 128 98", "none", 11, pick(lv, "#5cb8f0", "#e0544b", "#8b6cf0", GOLD))
    for i in range(lv):
        c.d(f"M{170 + i * 6} {60 - i * 4} q10 10 2 24", "none", 4, "#ffffff")
    if lv == 4:
        c.crown(110, 42, 0.8)
    tier_marks(c, lv)


def soup_support(c, lv):
    person(c, WHITE, pick(lv, "#8a9aa8", "#4f8fd0", "#33343f", "#7b2433"), lv, arm=False)
    c.limb("M100 104 L136 116", WHITE, 13)
    for x, y in ((74, 26), (96, 16), (120, 26)) if lv >= 3 else ((96, 24),):
        c.e(x, y, 17, 16, WHITE)
    c.r(66, 30, 60, 16, WHITE if lv != 2 else "#e0544b")
    if lv == 4:
        c.crown(96, 12, 0.8)
    c.d("M80 96 L112 96 L118 148 L74 148 Z", pick(lv, "#e8c06a", "#e0544b", "#e2563b", GOLD), 4)
    bowl(c, 150, 108, 22 + lv * 3, pick(lv, "#b9c4cf", "#4f8fd0", "#8a4fa8", GOLD), "#ef7a35")
    tier_marks(c, lv)


def soup_b_line(c, lv):
    """Soup on the Fly comes first; its big relatives follow."""
    soup_b(c, max(lv, 2))
    if lv == 2:
        c.p([(74, 92), (96, 30), (118, 92)], "#c9803c", 4)
        c.r(128, 84, 34, 14, WOOD, 4)


def bees_nectar(c):
    bee(c, 1, "#ffe07a", "#b5762a", fat=2)
    c.e(120, 160, 17, 16, "#ff9fca")
    c.e(120, 160, 7, 7, GOLD, 3)


def snow_penguin(c):
    c.e(82, 178, 17, 8, "#ff9a2e")
    c.e(112, 178, 17, 8, "#ff9a2e")
    c.e(94, 112, 48, 64, "#33415a")
    c.e(106, 122, 32, 48, WHITE, 0)
    c.eye(106, 76, 8, True)
    c.eye(126, 76, 8, True)
    c.p([(122, 86), (152, 94), (122, 102)], "#ff9a2e", 4)
    c.d("M54 56 Q60 24 96 24 Q134 26 136 54 Z", "#8fd3f0")
    c.limb("M58 100 L36 134", "#33415a", 14)
    shield(c, 142, 132, 0.75, "#a8e4ff", WHITE)


def snow_support(c, lv):
    col = pick(lv, "#dff3ff", "#bfe6ff", "#8fb8f0", "#b8a8ff")
    if lv >= 3:
        c.glow(96, 90, 90, "#bff0ff")
    for s in (-1, 1):
        k = 0.8 + lv * 0.12
        c.d(f"M{92 + s * 8} 96 q{s * 58 * k:g} {-62 * k:g} {s * 66 * k:g} {-8 * k:g} q{s * -6 * k:g} {32 * k:g} {s * -40 * k:g} {24 * k:g} q{s * 18 * k:g} {30 * k:g} {s * -22 * k:g} {14 * k:g} Z", "#eafaff", 4, op=0.9)
    c.p([(76, 88), (114, 88), (132, 164), (58, 164)], col)
    c.e(96, 58, 28, 27, "#d8ecfa")
    c.d("M66 60 Q62 24 98 24 Q132 26 128 50 Q100 36 82 52 Z", WHITE)
    c.eye(104, 60, 6)
    c.eye(119, 60, 6)
    c.limb("M106 104 L140 96", "#d8ecfa", 9)
    c.star(150, 86, 14 + lv * 3, "#a8e4ff", 4, 6)
    if lv == 4:
        c.crown(98, 26, 0.9)
    tier_marks(c, lv)


def balloons_sparkler(c):
    c.limb("M84 150 L80 182", "#33343f", 9)
    c.limb("M108 150 L112 182", "#33343f", 9)
    c.r(78, 62, 36, 92, "#e0544b", 10)
    c.d("M80 92 L112 82 M80 122 L112 112", "none", 7, WHITE)
    c.eye(92, 104, 6)
    c.eye(107, 104, 6)
    c.limb("M96 60 L96 44", "#8a8f99", 5)
    c.glow(96, 30, 34, "#ffe36e")
    c.star(96, 30, 24, "#ffe36e", 3, 8)


def balloons_support(c, lv):
    person(c, pick(lv, "#5cb8f0", "#ffb52e", "#d9434a", "#6b3f8f"), pick(lv, "#ff6fae", "#8b6cf0", "#33343f", "#33343f"), lv)
    if lv <= 2:
        for x, y in ((64, 50), (76, 28), (124, 32)):
            c.e(x, y, 14, 14, pick(lv, "#ff8a2e", "#7fd06a", "", ""), 4)
        c.e(128, 66, 8, 8, "#e0544b", 4)
    else:
        c.r(72, -4, 54, 36, "#22222c" if lv == 3 else "#4a2a6a", 4)
        c.r(60, 28, 78, 10, "#22222c" if lv == 3 else GOLD, 4)
        c.d("M108 74 q8 -8 14 0 q6 -8 14 0", "none", 5)
    for i in range(lv):
        x = 142 + (i % 2) * 26
        y = 44 + (i // 2) * -8 + i * 6
        c.d(f"M138 117 L{x} {y + 18}", "none", 3)
        c.e(x, y, 15, 19, ["#ff6fae", GOLD, "#7fd06a", "#5cb8f0"][i], 4)
    tier_marks(c, lv)


def ghosts_tank(c, lv):
    """Empty armor; from tier 3 the head is gone."""
    plate = pick(lv, "#a8745a", "#8f99a8", "#5a5f78", "#33294a")
    glow = pick(lv, "#9ff5b0", "#9ff5e0", "#c79bff", "#ff4f8a")
    if lv >= 3:
        c.p([(66, 88), (112, 88), (90, 178), (26, 174)], "#5a1f3c" if lv == 3 else "#7a1f2f")
    for x in (78, 110):
        c.limb(f"M{x} 142 L{x + 2} 178", plate, 19)
    c.r(58, 84, 70, 66, plate, 14)
    c.e(62, 92, 17, 14, plate)
    c.e(124, 92, 17, 14, plate)
    c.d("M76 118 L110 118 M80 132 L106 132", "none", 5, glow)
    if lv <= 2:
        c.r(66, 24, 58, 58, plate, 18)
        c.r(84, 44, 42, 12, INK, 3, 0)
        c.e(100, 50, 5, 5, glow, 0)
        c.e(116, 50, 5, 5, glow, 0)
    else:
        c.glow(94, 62, 34, glow)
        c.d("M80 82 Q70 56 90 44 Q88 26 104 16 Q104 38 114 48 Q124 64 110 82 Z", glow, 4)
        c.e(50, 122, 17, 18, plate)
        c.r(44, 114, 18, 7, INK, 2, 0)
    c.limb("M122 110 L146 122", plate, 14)
    c.limb(f"M146 132 L{158 + lv * 3} {62 - lv * 8}", STEEL if lv < 4 else glow, 11)
    c.d("M134 118 L164 130", "none", 9)
    if lv == 4:
        c.crown(50, 104, 0.8)
    tier_marks(c, lv)


def ghosts_wisp(c):
    c.glow(100, 100, 74, "#9fd0ff")
    c.d("M60 118 Q50 60 100 24 Q104 52 130 70 Q152 100 132 130 Q112 156 84 148 Q92 168 70 176 Q76 152 60 118 Z", "#cfe6ff")
    c.e(94, 96, 8, 12, INK, 0)
    c.e(118, 96, 8, 12, INK, 0)
    c.e(106, 122, 8, 10, INK, 0)


def pirates_sling(c):
    x, y = person(c, "#d98a4a", "#5a6a4a")
    bandana(c, "#7fb84a")
    c.limb(f"M{x} {y + 6} L{x + 4} {y - 26}", WOOD, 7)
    c.limb(f"M{x + 4} {y - 24} L{x - 12} {y - 54} M{x + 4} {y - 24} L{x + 22} {y - 54}", WOOD, 7)
    c.d(f"M{x - 12} {y - 54} Q{x - 34} {y - 24} {x + 22} {y - 54}", "none", 4, "#e8e2d0")
    c.e(x - 18, y - 36, 10, 10, "#3a3a44", 4)


def pirates_support(c, lv):
    if lv == 4:
        c.d("M66 118 Q44 176 88 176 Q120 178 146 156 L176 146 L170 176 L186 184 Q150 188 112 188 Q30 196 56 116 Z", "#3fb0a0")
        c.d("M66 92 L118 92 L122 134 L62 134 Z", "#8b6cf0")
        c.e(94, 58, 29, 28, SKIN)
        c.d("M58 90 Q46 14 98 16 Q136 18 128 50 Q104 34 84 50 Q84 96 66 128 Q50 116 58 90 Z", "#e0544b")
        c.eye(104, 58, 6)
        c.eye(119, 58, 6)
        c.e(114, 76, 6, 7, INK, 0)
        c.star(76, 28, 11, "#ffe36e", 3)
        c.limb("M112 104 L146 88", SKIN, 11)
        for a in ((162, 60), (176, 96), (150, 34)):
            note(c, *a, col="#9ff5e0")
        tier_marks(c, lv)
        return
    x, y = person(c, pick(lv, "#5a8fb8", "#c23b32", "#3d6f8f", ""), "#4a3a2a", lv)
    bandana(c, pick(lv, "#ffb52e", "#33343f", "#e0544b", ""))
    c.e(114, 78, 7, 6, INK, 0)
    if lv == 1:
        c.r(128, 94, 22, 40, "#8a2f3a", 4)
        c.p([(150, 96), (160, 90), (170, 96), (170, 132), (160, 138), (150, 132)], WHITE, 4)
        c.r(168, 94, 16, 40, "#8a2f3a", 4)
    elif lv == 2:
        c.e(136, 98, 17, 13, "#b5652c")
        c.e(156, 90, 13, 11, "#b5652c")
        c.limb("M162 88 L182 78", "#5a3a22", 5)
        c.d("M120 126 L172 60", "none", 4, "#e8e2d0")
    else:
        c.r(118, 110, 62, 48, WOOD, 8)
        c.e(149, 110, 32, 10, WHITE)
        c.limb("M126 78 L142 104 M170 76 L156 104", "#e8c06a", 5)
    note(c, 164, 44)
    tier_marks(c, lv)


def orchestra_snare(c):
    person(c, "#3d6fb8", WHITE)
    c.r(72, 12, 52, 34, "#3d6fb8", 6)
    c.r(66, 40, 64, 9, INK, 3, 2)
    c.star(98, 26, 9)
    c.r(106, 112, 52, 32, WHITE, 5)
    c.r(102, 108, 60, 9, GOLD, 3, 4)
    c.limb("M154 88 L132 106", WOOD, 5)


def orchestra_dps(c, lv):
    x, y = person(c, pick(lv, "#c23b32", "#8a2f3a", "#4a3a7a", "#22222c"), "#2c2c38", lv, cape="#d9434a" if lv == 4 else "")
    c.d("M62 48 Q66 20 98 20 Q130 22 130 44 Q96 34 62 48 Z", pick(lv, "#5a3a22", "#e0b060", "#2a2a34", "#8a5a34"))
    brass = GOLD if lv < 4 else "#ffe27a"
    if lv == 3:
        c.limb("M122 82 L176 70 M122 98 L168 90 L176 70", brass, 7)
        c.p([(166, 48), (190, 36), (190, 96), (170, 86)], brass)
    else:
        n = 1 if lv < 4 else 3
        for i in range(n):
            yy = 78 - i * 26
            c.limb(f"M118 {yy} L160 {yy - 4}", brass, 8)
            c.p([(156, yy - 14), (184, yy - 28), (184, yy + 22), (156, yy + 8)], brass)
        if lv >= 2:
            c.e(138, 90, 14, 9, "none", 11)
            c.e(138, 90, 14, 9, "none", 5, stroke=brass)
    tier_marks(c, lv)


def dinos_proto(c):
    c.group("translate(18 40) scale(.8)", lambda: dinos_a(c, 2))


def dinos_support(c, lv):
    """Crested dinosaurs that honk."""
    col = pick(lv, "#a8d08a", "#e0a860", "#5fb0a0", "#8f7fd0")
    crest = pick(lv, "#e0544b", "#d9434a", "#ffb52e", GOLD)
    c.d("M4 130 Q34 98 62 104 L68 136 Q34 140 4 130 Z", col)
    c.limb("M78 140 L70 160 L78 180 L94 180", col, 18)
    c.limb("M106 138 L108 160 L114 180 L130 180", col, 18)
    c.d("M54 112 Q86 78 112 52 L140 62 Q138 118 118 146 Q80 164 54 132 Z", col)
    c.e(104, 126, 20, 26, "#f6eecb", 0)
    c.limb("M122 104 L142 118", col, 9)
    if lv <= 2:
        c.limb(f"M124 38 Q{88 - lv * 10} {24 - lv * 6} {70 - lv * 8} {48 - lv * 4}", crest, 11 + lv * 3)
    else:
        c.d("M104 40 Q92 -4 134 0 Q160 8 148 34 Z", crest)
    c.e(130, 46, 29, 21, col)
    c.d("M144 34 L182 46 Q188 58 176 62 L140 62 Z", col)
    c.eye(134, 40, 7)
    if lv >= 2:
        c.d("M172 34 q12 -4 16 -16 M180 72 q10 6 10 16", "none", 5, "#ffffff")
    if lv >= 3:
        for x, y in ((58, 104), (74, 90), (92, 74)):
            c.p([(x - 8, y + 4), (x - 8, y - 14), (x + 8, y - 4)], crest, 4)
    if lv == 4:
        c.crown(130, 4, 0.8)
    tier_marks(c, lv)


def army_support(c, lv):
    """Medical and shield drones."""
    col = pick(lv, "#e8eef4", "#cfe0ea", "#5fb8d8", "#f4f0ff")
    light = pick(lv, "#7ff0a0", "#7ff0d0", "#6fd8ff", "#ffd76a")
    c.e(96, 176, 40, 8, "#38d6e8", 0, 0.35)
    if lv >= 3:
        c.e(96, 100, 84, 74, light, 4, 0.22, light)
    c.limb("M52 88 L22 68 M140 88 L170 68", "#6b7480", 8)
    for x in (22, 170):
        c.e(x, 60, 24, 7, "#9fb4c4", 4)
    c.p([(74, 140), (118, 140), (108, 164), (84, 164)], light, 4)
    c.e(96, 104, 46 + lv * 2, 40 + lv, col)
    c.r(70, 76, 66, 32, "#1f2f3f", 14, 4)
    c.e(90, 92, 7, 8, light, 0)
    c.e(116, 92, 7, 8, light, 0)
    if lv <= 2:
        c.d("M96 114 L96 134 M86 124 L106 124", "none", 8, "#e0544b")
    else:
        shield(c, 96, 126, 0.36, light)
    if lv >= 2:
        c.limb("M136 120 L160 134", "#6b7480", 7)
        c.p([(156, 124), (176, 130), (160, 146)], STEEL, 4)
    if lv == 4:
        c.crown(96, 62)
    tier_marks(c, lv)


def army_trainee(c):
    c.limb("M80 140 L76 178 L90 180", "#2f6f7a", 17)
    c.limb("M108 140 L112 178 L126 180", "#2f6f7a", 17)
    c.r(62, 86, 62, 62, "#4fb0b8", 16)
    c.e(96, 56, 34, 32, "#4fb0b8")
    c.r(84, 42, 46, 26, "#1f3f4f", 11, 4)
    c.d("M94 50 L108 50", "none", 5, "#9ff5ff")
    c.limb("M100 106 L136 118", "#4fb0b8", 14)
    c.limb("M120 132 L160 92", "#6b7480", 8)
    c.p([(144, 74), (170, 64), (184, 90), (160, 104)], "#d060e8")


def windup_ladybug(c):
    for x in (60, 92, 124):
        c.limb(f"M{x} 146 L{x - 4} 176", INK, 7)
        c.e(x, 178, 13, 7, "#ffb030", 4)
    c.e(144, 112, 29, 27, "#33343f")
    c.d("M28 142 Q26 64 88 62 Q142 64 142 142 Z", "#e8432e")
    c.d("M92 64 L98 142", "none", 5)
    for x, y in ((58, 94), (62, 124), (116, 90), (118, 122)):
        c.e(x, y, 10, 10, INK, 0)
    c.d("M148 88 Q150 66 166 62 M160 94 Q170 76 184 80", "none", 5)
    c.eye(148, 108, 9)
    c.eye(166, 110, 8)


# Heroes: one melee and one ranged per family.

def hero_glow(c, col):
    c.glow(96, 100, 94, col)


def archers_hero_melee(c):
    hero_glow(c, "#a8e070")
    x, y = person(c, "#5f8f3a", "#5a3e28", 3)
    c.d("M66 60 Q64 100 98 98 Q132 98 130 66 Q112 80 98 76 Q82 80 66 60 Z", "#7a4a22", 4)
    c.d("M60 40 Q80 12 132 30 L128 44 Z", "#3f6f2f")
    c.limb("M150 180 L134 22", WOOD, 11)


def archers_hero_ranged(c):
    hero_glow(c, "#a8e070")
    x, y = person(c, "#3f7f3f", "#6b4a2e", 4, cape="#2f6f3a")
    hood(c, "#2f6f3a", GOLD)
    bow(c, x, y, 1.35, GOLD, "#a8ff8a")


def dogs_hero_melee(c):
    hero_glow(c, "#ffc070")
    dog(c, "#f0e2c8", "#ffffff", ear="up", collar=GOLD, angry=True)
    c.d("M40 108 Q88 64 132 100 L126 124 Q88 96 48 128 Z", STEEL)
    c.d("M108 58 Q116 20 158 40 L162 54 Q134 46 122 74 Z", STEEL)
    c.d("M128 30 Q104 -6 92 24 Q112 20 126 40 Z", "#d9434a", 4)


def dogs_hero_ranged(c):
    hero_glow(c, "#ffc070")
    dog(c, "#e8b84a", "#fff0c8", ear="flop", collar="#5cb8f0")
    c.d("M110 50 Q138 36 164 54", "none", 15)
    c.d("M110 50 Q138 36 164 54", "none", 8, WHITE)
    for x, y in ((180, 92), (150, 18), (84, 40)):
        c.e(x, y, 12, 12, "#c8e84a", 4)
        c.d(f"M{x - 9} {y - 4} Q{x} {y + 4} {x + 9} {y - 4}", "none", 3, WHITE)


def soup_hero_melee(c):
    hero_glow(c, "#ffb070")
    x, y = person(c, "#8f99a8", "#7b2433", 4, cape="#c23b32")
    c.d("M52 44 Q54 2 98 4 Q142 6 140 44 Z", STEEL)
    c.limb("M44 44 L148 44", "#8f99a8", 8)
    c.limb(f"M{x - 6} {y + 26} L{x + 18} 46", STEEL, 9)
    c.e(x + 22, 34, 25, 18, STEEL)
    c.e(x + 22, 29, 18, 8, "#ef7a35", 3)


def soup_hero_ranged(c):
    hero_glow(c, "#ffb070")
    soup_support(c, 3)
    c.d("M104 76 q8 -9 14 0 q6 -9 14 0", "none", 6)
    c.d("M56 88 Q92 104 128 88", "none", 12, "#e0544b")


def bees_hero_melee(c):
    hero_glow(c, "#ffd34d")
    bee(c, 4, "#ffc22e", stinger=1.5, angry=True)
    c.d("M102 88 Q132 44 170 88 Z", STEEL)
    c.p([(112, 66), (92, 36), (128, 54)], WHITE, 4)
    c.p([(150, 54), (182, 32), (166, 68)], WHITE, 4)
    c.limb("M118 146 L172 150", WOOD, 7)
    c.d("M160 128 Q192 130 190 164 Q176 150 162 160 Z", STEEL)


def bees_hero_ranged(c):
    hero_glow(c, "#ffd34d")
    x, y = person(c, "#f2e6b8", "#e8dca8", 2)
    c.e(96, 34, 56, 13, "#e8c86a")
    c.d("M68 32 Q70 4 96 4 Q122 4 124 32 Z", "#e8c86a")
    c.d("M52 40 L140 40 L132 88 L62 88 Z", "#ffffff", 3, op=0.45)
    c.r(132, 96, 30, 36, STEEL, 6)
    c.p([(140, 96), (176, 74), (156, 98)], STEEL, 4)
    for px, py, r in ((172, 60, 12), (182, 38, 9), (164, 30, 14)):
        c.e(px, py, r, r, "#e8e8ee", 3, 0.85)


def snow_hero_melee(c):
    hero_glow(c, "#bff0ff")
    x, y = person(c, "#4a7fc0", "#2f4f78", 4, "#bfe0f5", cape="#dff3ff")
    c.p([(62, 48), (58, 8), (78, 28), (90, -2), (104, 24), (124, 0), (130, 46)], "#a8e4ff")
    c.d(f"M{x - 4} {y - 6} L{x + 28} {y - 84} L{x + 40} {y - 76} L{x + 12} {y + 4} Z", "#a8e4ff")


def snow_hero_ranged(c):
    hero_glow(c, "#bff0ff")
    robe(c, "#6fa8e0", 3, WHITE, "#e4f2fb")
    c.d("M62 60 Q60 22 98 22 Q134 24 130 48 Q102 34 82 52 Q78 100 62 124 Q52 90 62 60 Z", WHITE)
    c.p([(68, 28), (70, 2), (84, 16), (98, -4), (112, 16), (126, 2), (128, 28)], "#a8e4ff", 4)
    c.limb("M152 178 L152 60", "#a8e4ff", 7)
    c.star(152, 44, 27, "#dff8ff", 4, 6)


def balloons_hero_melee(c):
    hero_glow(c, "#ff9fca")
    x, y = person(c, "#e0544b", "#33343f", 2)
    c.d("M84 88 L84 124 M108 88 L108 124", "none", 7, WHITE)
    c.d("M94 74 q10 -10 18 0 q8 -10 18 0 q-8 10 -18 5 q-10 5 -18 -5 Z", "#5a3a22", 3)
    c.limb(f"M{x - 4} {y + 28} L{x + 8} 48", WOOD, 9)
    c.r(118, 18, 62, 38, "#ffb52e", 8)
    c.star(149, 37, 12, "#e0544b")


def balloons_hero_ranged(c):
    hero_glow(c, "#ff9fca")
    robe(c, "#8b6cf0", 3, "#ff6fae")
    c.d("M60 62 Q54 8 98 10 Q140 12 134 52 Q104 30 84 52 Z", "#ff6fae")
    c.limb("M128 130 L172 78", GOLD, 18)
    for i, (x, y) in enumerate(((178, 50), (158, 30), (184, 22), (140, 50), (170, 8))):
        c.star(x, y, 9, ["#5cb8f0", "#7fd06a", GOLD, "#ff6fae", "#e0544b"][i], 2)


def ghosts_hero_melee(c):
    hero_glow(c, "#b9a6e8")
    c.p([(66, 88), (120, 88), (138, 180), (40, 180)], "#4a2f6a")
    c.r(74, 92, 44, 50, WHITE, 8)
    for y in (104, 116, 128):
        c.d(f"M80 {y} L112 {y}", "none", 5)
    c.e(96, 56, 32, 30, WHITE)
    c.r(84, 78, 30, 14, WHITE, 4)
    c.e(100, 56, 9, 10, "#8a4fe0", 3)
    c.e(120, 56, 8, 10, "#8a4fe0", 3)
    c.crown(96, 30, 1.3)
    c.limb("M112 106 L142 116", WHITE, 9)
    c.limb("M146 130 L164 36", "#c79bff", 11)
    c.d("M132 112 L162 124", "none", 9)


def ghosts_hero_ranged(c):
    hero_glow(c, "#b9a6e8")
    robe(c, "#5a3f8f", 3, "#9ff5e0")
    c.d("M54 70 Q44 14 98 14 Q144 16 134 50 Q100 32 82 50 Q82 92 62 116 Q50 96 54 70 Z", "#3a2a5a")
    c.e(98, 32, 7, 7, "#9ff5e0", 3)
    c.glow(152, 96, 36, "#9ff5e0")
    c.e(152, 96, 23, 23, "#c9f0dc", 5)
    c.e(146, 88, 7, 6, "#ffffff", 0)


def pirates_hero_melee(c):
    hero_glow(c, "#6fc0e0")
    x, y = person(c, "#c23b32", "#2f2f3a", 4, cape="#22304a")
    c.r(102, 142, 20, 46, "#2f2f3a", 2, 0, 0.01)
    c.limb("M112 146 L114 180", WOOD, 9)
    c.d("M60 62 Q46 96 58 124 Q76 104 72 60 Z", "#d9702e")
    tricorn(c, "#22304a")
    cutlass(c, x, y, 1.3, "#e8f2f8")


def pirates_hero_ranged(c):
    hero_glow(c, "#6fc0e0")
    person(c, "#5a4a7a", "#3a3a44", 3)
    c.d("M80 74 Q104 124 130 74 Q104 86 80 74 Z", "#c9ced8", 4)
    tricorn(c, "#4a2a2a")
    c.limb("M96 122 L166 98", "#8a5a34", 11)
    c.limb("M124 110 L176 92", "#6b7480", 14)
    c.e(178, 91, 9, 14, INK, 4)


def orchestra_hero_melee(c):
    hero_glow(c, "#ffe08a")
    x, y = person(c, "#22222c", "#4a3a7a", 4)
    c.p([(62, 58), (40, 44), (58, 34), (44, 12), (70, 20), (78, -4), (96, 14), (116, -4), (120, 18), (142, 14), (130, 44), (98, 34), (78, 50)], "#f0eef5")
    c.limb(f"M{x - 34} {y + 30} L{x + 30} {y - 56}", "#5a3a22", 9)
    c.e(110, 140, 25, 21, "#d9434a")
    c.e(110, 140, 8, 8, INK, 0)


def orchestra_hero_ranged(c):
    hero_glow(c, "#ffe08a")
    tails(c, 4, "#33405a")
    c.d("M56 74 Q40 10 98 12 Q144 12 134 50 Q110 26 82 48 Q80 90 60 92 Z", "#b8bcc8")
    c.limb("M138 117 L166 66", WHITE, 5)
    c.p([(168, 6), (146, 40), (162, 40), (150, 68), (184, 30), (168, 30), (180, 6)], "#ffe36e", 4)
    for a in ((30, 44), (28, 104)):
        note(c, *a, col="#ffe08a")


def dinos_hero_melee(c):
    hero_glow(c, "#a8d88a")
    x, y = person(c, "#d98a3a", "#8a5a34", 1)
    for a in ((74, 100), (92, 130), (110, 106)):
        c.e(a[0], a[1], 7, 6, "#5a3a22", 0)
    c.p([(58, 66), (44, 40), (62, 38), (58, 12), (84, 22), (100, 2), (114, 22), (138, 16), (132, 46), (96, 38), (80, 52)], "#4a2f22")
    c.d("M76 72 Q100 112 128 72 Q102 84 76 72 Z", "#4a2f22", 4)
    c.limb(f"M{x - 8} {y + 22} L{x + 10} {y - 30}", WOOD, 12)
    c.e(158, 58, 24, 34, WOOD)
    for a in ((148, 44), (168, 56), (152, 74)):
        c.p([(a[0] - 5, a[1] + 5), (a[0], a[1] - 9), (a[0] + 5, a[1] + 5)], WHITE, 3)


def dinos_hero_ranged(c):
    hero_glow(c, "#a8d88a")
    person(c, "#d8c08a", "#8a7a4a", 2)
    c.e(96, 34, 54, 12, "#b08a54")
    c.d("M66 32 Q70 6 96 10 Q122 6 126 32 Z", "#b08a54")
    c.e(104, 60, 11, 11, "none", 4)
    c.e(124, 60, 11, 11, "none", 4)
    for x, y, r in ((146, 96, -30), (168, 60, 20), (150, 28, -60)):
        def bone():
            c.r(-18, -5, 36, 10, WHITE, 5, 4)
            for a in (-19, 19):
                c.e(a, -5, 7, 7, WHITE, 4)
                c.e(a, 5, 7, 7, WHITE, 4)
        c.group(f"translate({x} {y}) rotate({r})", bone)


def custom_hero_melee(c):
    """Wobbly on purpose: a doodle that stands in for a drawing."""
    hero_glow(c, "#ff9fca")
    c.d("M84 128 L74 180 M108 128 L120 180 M96 84 L98 130", "none", 9)
    c.e(98, 56, 32, 30, WHITE, 7)
    c.d("M84 48 L92 56 M92 48 L84 56 M108 48 L116 56 M116 48 L108 56 M88 72 Q100 80 114 70", "none", 5)
    c.d("M98 98 L62 116 M98 98 L140 104", "none", 9)
    c.crown(98, 28, 1.2)
    c.d("M140 114 L160 32 M126 98 L156 108", "none", 9, "#ff6fae")
    shield(c, 54, 122, 0.7, "#ffb8d8", "#ff6fae")


def custom_hero_ranged(c):
    hero_glow(c, "#9fd0ff")
    c.d("M96 84 L58 178 L138 176 Z", "#bfe0ff", 7)
    c.e(98, 58, 30, 28, WHITE, 7)
    c.p([(58, 38), (102, -4), (136, 36)], "#5cb8f0", 7)
    c.d("M90 54 L90 62 M112 54 L112 62 M92 74 Q102 80 112 72", "none", 6)
    c.d("M104 108 L146 104 M150 176 L150 60", "none", 8)
    c.star(150, 46, 22, GOLD, 5)


def hero_scene(c):
    """The Hero Painting: a banner, crossed blades and a crown."""
    c.glow(96, 100, 90, "#fff2b0")
    c.limb("M40 176 L150 44", STEEL, 12)
    c.limb("M152 176 L42 44", STEEL, 12)
    c.d("M34 152 L62 176 M158 152 L130 176", "none", 10, WOOD)
    shield(c, 96, 112, 1.35, "#d9434a", GOLD)
    c.crown(96, 46, 1.7)


# --- paintings, workers, menu -------------------------------------------------

LOOK = {
    # family: (sky, ground, frame, worker coat)
    "archers": ("#bfe3a0", "#5f9436", "#7a5230", "#5f9436"),
    "dogs": ("#bfe6ff", "#7fbf5a", "#c98a4b", "#c98a4b"),
    "soup": ("#ffe0b0", "#b5532f", "#c23b32", "#fdfaf0"),
    "bees": ("#fff0b8", "#8fbf4a", "#d98f2e", "#f2e6b8"),
    "snow": ("#cfeaff", "#f4fbff", "#7fb8dc", "#5a96d0"),
    "balloons": ("#c8ecff", "#ffb8d8", "#ff6fae", "#8b6cf0"),
    "ghosts": ("#2f2850", "#4a3f70", "#5a4a78", "#5a3f8f"),
    "pirates": ("#8fd0e8", "#2f7fa8", "#6f4426", "#2f4f78"),
    "orchestra": ("#7a2430", "#b5652c", "#d9a441", "#2c2c38"),
    "dinos": ("#ffd9a0", "#5f8f4a", "#6b7f4a", "#c9b080"),
    "army": ("#a8e4f0", "#5a7a8a", "#4a5a68", ""),
    "windup": ("#ffe6b0", "#c9a05a", "#b5762a", ""),
    "hero": ("#5a3a7a", "#8a4a5a", "#e0a82e", ""),
}

# Every family's lines by role: the drawing for each printed tier (1, 2, 3 and
# the tier 6 milestone). A plain name is one picture; (name, level) is a step
# of a line that grows.
def grow(name, first=1):
    return [(name, lv) for lv in range(first, 5)]


LINES = {
    "archers": {"tank": grow("archers_tank"), "support": grow("archers_support"), "dps": ["archers_t1"] + grow("archers_a", 2)},
    "dogs": {"tank": ["dogs_pup"] + grow("dogs_b", 2), "support": grow("dogs_support"), "dps": ["dogs_t1"] + grow("dogs_a", 2)},
    "soup": {"tank": ["soup_t1"] + grow("soup_a", 2), "support": grow("soup_support"), "dps": grow("soup_b_line")},
    "bees": {"tank": grow("bees_g"), "support": ["bees_nectar"] + grow("bees_b", 2), "dps": ["bees_t1"] + grow("bees_a", 2)},
    "snow": {"tank": ["snow_penguin"] + grow("snow_a", 2), "support": grow("snow_support"), "dps": ["snow_t1"] + grow("snow_b", 2)},
    "balloons": {"tank": ["balloons_t1"] + grow("balloons_a", 2), "support": grow("balloons_support"), "dps": ["balloons_sparkler"] + grow("balloons_b", 2)},
    "ghosts": {"tank": grow("ghosts_tank"), "support": ["ghosts_wisp"] + grow("ghosts_b", 2), "dps": ["ghosts_t1"] + grow("ghosts_a", 2)},
    "pirates": {"tank": ["pirates_t1"] + grow("pirates_a", 2), "support": grow("pirates_support"), "dps": ["pirates_sling"] + grow("pirates_b", 2)},
    "orchestra": {"tank": ["orchestra_snare"] + grow("orchestra_b", 2), "support": ["orchestra_t1"] + grow("orchestra_a", 2), "dps": grow("orchestra_dps")},
    "dinos": {"tank": ["dinos_proto"] + grow("dinos_a", 2), "support": grow("dinos_support"), "dps": ["dinos_t1"] + grow("dinos_b", 2)},
}
TIERS = ("1", "2", "3", "prime")


def painting(fam, creature, kind):
    """A framed picture of the family's troop on the shared easel shape."""
    sky, ground, frame, _ = LOOK[fam]
    c = Pic(262, 384)
    c.limb("M131 20 L131 370", WOOD, 18)
    c.limb("M92 246 L40 372", "#b5793c", 20)
    c.limb("M170 246 L222 372", "#b5793c", 20)
    c.r(14, 44, 234, 186, frame, 14, 8)
    c.r(36, 66, 190, 142, sky, 4, 6)
    c.p([(39, 170), (90, 152), (150, 166), (223, 148), (223, 205), (39, 205)], ground, 0)
    c.e(192, 92, 14, 14, "#fff6d0", 0, 0.9)
    c.group("translate(62 72) scale(.7)", lambda: creature(c))
    for x, y in ((26, 56), (236, 56), (26, 218), (236, 218)):
        c.e(x, y, 9, 9, GOLD, 4)
    c.r(8, 234, 246, 24, "#b5793c", 6, 7)
    c.save(f"paintings/{fam}_{kind}.svg")


def worker(fam):
    coat = LOOK[fam][3]
    c = Pic()
    c.d("M66 88 L122 88 L136 182 L54 182 Z", coat)
    c.r(74, 104, 42, 78, WHITE, 6, 4)
    for x, y, k in ((86, 124, "#e0544b"), (102, 142, "#4f9fd8"), (88, 162, GOLD)):
        c.e(x, y, 5, 5, k, 0)
    c.e(96, 58, 31, 30, SKIN)
    c.eye(104, 58, 6)
    c.eye(120, 58, 6)
    c.d("M104 74 Q112 80 120 74", "none", 4)
    hats = {
        "archers": lambda: hood(c, "#5f9436", "#e24b3b"),
        "dogs": lambda: (c.d("M62 48 Q68 18 98 18 Q128 18 130 44 Z", "#c98a4b"), c.r(118, 38, 32, 9, "#8a5a34", 4)),
        "soup": lambda: (c.e(76, 22, 18, 17, WHITE), c.e(116, 22, 18, 17, WHITE), c.e(96, 14, 20, 17, WHITE), c.r(66, 26, 60, 20, WHITE)),
        "bees": lambda: (c.e(96, 34, 54, 12, "#f2e6b8"), c.d("M68 32 Q70 6 96 6 Q122 6 124 32 Z", "#f2e6b8")),
        "snow": lambda: (c.d("M62 46 Q66 14 98 14 Q132 16 130 44 Z", "#e0544b"), c.r(58, 38, 78, 13, WHITE)),
        "balloons": lambda: (c.e(60, 38, 13, 20, "#ff6fae"), c.e(82, 24, 13, 20, GOLD), c.e(106, 22, 13, 20, "#5cb8f0"), c.e(128, 34, 13, 20, "#7fd06a")),
        "ghosts": lambda: (c.d("M56 52 Q56 14 98 14 Q138 16 134 48 Q96 28 56 52 Z", "#8a4fe0"), c.e(98, 32, 8, 8, "#9ff5e0")),
        "pirates": lambda: bandana(c, "#e0544b"),
        "orchestra": lambda: c.d("M56 66 Q42 14 98 14 Q140 14 132 44 Q100 28 74 48 Q70 84 56 66 Z", "#f0eef5"),
        "dinos": lambda: (c.e(96, 38, 52, 11, "#b08a54"), c.d("M66 36 Q70 10 96 14 Q122 10 126 36 Z", "#b08a54")),
    }
    hats[fam]()
    c.limb("M114 104 L148 120", coat, 13)
    c.limb("M146 140 L170 74", WOOD, 6)
    c.p([(164, 78), (178, 82), (184, 54), (172, 48)], LOOK[fam][2], 4)
    c.e(150, 121, 9, 9, SKIN, 4)
    c.save(f"workers/{fam}.svg")


def menu():
    # Paint, the currency: an open tin with a drip.
    c = Pic(96, 96)
    c.d("M18 34 Q48 0 78 34", "none", 5)
    c.r(16, 34, 64, 54, STEEL, 6)
    c.e(48, 34, 32, 10, "#ff5fa2")
    c.d("M22 38 Q24 66 33 66 Q41 66 40 44 Q48 48 50 58 Q58 62 58 42 L74 38 Q48 46 22 38 Z", "#ff5fa2", 4)
    c.save("menu/paint.svg")

    # Title background: a studio at dusk, the framed battlefield in the middle.
    c = Pic(1280, 720)
    c.r(0, 0, 1280, 720, "#3a2b3f", 0, 0)
    for i in range(16):
        c.r(i * 80, 0, 40, 560, "#40304a", 0, 0)
    c.r(0, 548, 1280, 172, "#5a3d2b", 0, 0)
    for i in range(9):
        c.d(f"M{i * 170 - 60} 720 L{i * 130 + 120} 548", "none", 4, "#4a3122")
    c.r(0, 538, 1280, 14, "#2c1f1a", 0, 0)
    c.r(252, 26, 776, 474, "#c9962e", 14, 8)
    c.r(270, 44, 740, 438, "#8a6420", 8, 5)
    c.add('<g transform="translate(290 64)">')
    c.r(0, 0, 700, 398, "#ffcf9a", 0, 0)
    c.r(0, 0, 700, 130, "#f2a07a", 0, 0)
    c.e(350, 176, 62, 62, "#fff0c0", 0)
    c.p([(0, 250), (90, 150), (190, 240), (270, 170), (370, 250), (480, 160), (590, 236), (700, 170), (700, 398), (0, 398)], "#a87aa0", 0)
    c.p([(0, 262), (160, 236), (350, 262), (540, 232), (700, 258), (700, 398), (0, 398)], "#6f9a55", 0)
    c.p([(300, 254), (400, 254), (560, 398), (140, 398)], "#d9bd84", 0)
    c.add("</g>")
    army = [(archers_a, 3), (snow_a, 3), (soup_b, 2), (dogs_t1, 0)], [(dinos_b, 3), (ghosts_b, 3), (bees_t1, 0), (pirates_a, 3)]
    places = [[(300, 268, .92), (392, 300, .85), (438, 116, .8), (310, 374, .62)], [(980, 262, 1.0), (872, 296, .85), (822, 120, .72), (956, 366, .64)]]
    for side in (0, 1):
        for (fn, lv), (x, y, s) in zip(army[side], places[side]):
            flip = f"translate({x} {y}) scale({-s if side else s} {s})"
            c.group(flip, (lambda f=fn, l=lv: f(c, l) if l else f(c)))
    for x, y, r, k in ((92, 640, 46, "#ff5fa2"), (150, 670, 20, "#ff5fa2"), (1160, 650, 52, "#4fb8f0"), (1098, 682, 18, "#4fb8f0"), (640, 660, 40, GOLD), (700, 684, 15, GOLD), (330, 628, 16, "#7fd06a"), (930, 622, 18, "#8b6cf0")):
        c.e(x, y, r * 1.5, r * 0.45, k, 0)
    c.save("menu/title.svg")

    # Logo: letters are drawn by the game; this is the brush stroke under them.
    c = Pic(720, 170)
    c.d("M34 96 Q180 34 380 62 T686 54 Q700 92 660 112 Q480 100 330 130 T60 142 Q20 128 34 96 Z", "#d9434a", 0)
    c.d("M70 120 Q260 78 420 100 T640 84", "none", 14, "#ff7b6a", 0.7)
    for x, y, r in ((700, 128, 11), (22, 60, 9), (676, 26, 7), (110, 158, 6)):
        c.e(x, y, r, r, "#d9434a", 0)
    c.save("menu/logo_stroke.svg")


def draw(step, c):
    if isinstance(step, tuple):
        globals()[step[0]](c, step[1])
    else:
        globals()[step](c)


def unit(uid, step):
    c = Pic()
    draw(step, c)
    c.save(f"units/{uid}.svg")


def family(fam):
    for role, line in {**LINES[fam], "siege": grow(f"{fam}_s")}.items():
        for tier, step in zip(TIERS, line):
            unit(f"{fam}_{role}_{tier}", step)
        painting(fam, lambda c, first=line[0]: draw(first, c), role)
    for name in ("paid", "hero_melee", "hero_ranged"):
        unit(f"{fam}_{name}", f"{fam}_{name}")
    worker(fam)


def extras():
    """What the starters, the player-made family and every player still need."""
    for tier, step in zip(TIERS, grow("army_support")):
        unit(f"army_support_{tier}", step)
    unit("trainee", "army_trainee")
    unit("ladybug", "windup_ladybug")
    unit("custom_hero_melee", "custom_hero_melee")
    unit("custom_hero_ranged", "custom_hero_ranged")
    painting("army", lambda c: army_support(c, 1), "support")
    painting("army", army_trainee, "dps")
    painting("windup", windup_ladybug, "tank")
    painting("hero", hero_scene, "painting")
    # Out of play (data/retired/creatures.json): the Archers' crossbows.
    for tier, uid in ((2, "b2"), (3, "b3"), (4, "b3_prime")):
        unit(f"archers_{uid}", ("archers_b", tier))


def main():
    for name in sys.argv[1:] or list(LINES) + ["extras", "menu"]:
        if name == "menu":
            menu()
        elif name == "extras":
            extras()
        else:
            family(name)


if __name__ == "__main__":
    main()
