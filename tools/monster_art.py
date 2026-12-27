#!/usr/bin/env python3
"""Placeholder pictures of the neutral monsters (art/monsters/<id>.svg).

    python3 tools/monster_art.py

Same pen as placeholder_art.py on a 256 x 256 picture: feet on the bottom
edge. Real art replaces one by changing "sprite" under "monsters" in
data/presentation/default.json.
"""
from placeholder_art import GOLD, INK, Pic, STEEL

DARK_GOLD = "#b8862b"
STONE = "#8d8598"
PURPLE = "#4b2a78"
MARBLE = "#e9e6ee"
SHADE = "#c3bdd0"


def golem():
    """A walking picture frame with stone fists; its canvas is its face."""
    c = Pic(256, 256)
    for x in (88, 168):
        c.r(x - 22, 196, 44, 54, STONE, 14)
        c.r(x - 28, 232, 56, 20, DARK_GOLD, 8)
    for x, s in ((34, -1), (222, 1)):
        c.limb(f"M{128 + s * 70} 104 L{x} 150 L{x} 190", STONE, 26)
        c.e(x, 202, 27, 25, STONE)
        c.d(f"M{x - 12} 194 L{x - 12} 210 M{x} 192 L{x} 212 M{x + 12} 194 L{x + 12} 210", "none", 4)
    c.r(46, 34, 164, 172, GOLD, 12)
    c.r(58, 46, 140, 148, DARK_GOLD, 8)
    c.r(72, 60, 112, 120, "#6fa8b8", 4)
    c.p([(72, 150), (104, 118), (128, 140), (156, 108), (184, 146), (184, 180), (72, 180)], "#55803f", 4)
    for x, y in ((46, 34), (210, 34), (46, 206), (210, 206)):
        c.star(x, y, 20, "#ffe08a", 4, 6)
    c.eye(108, 98, 15, True)
    c.eye(146, 98, 15, True)
    c.p([(98, 148), (112, 158), (124, 148), (136, 158), (148, 148), (160, 158), (160, 168), (98, 168)], INK, 3)
    c.crown(128, 36, 1.5)
    c.save("monsters/golem.svg")


def inkbeast():
    """A spilled ink bottle that woke up."""
    c = Pic(256, 256)
    for d in ("M92 190 C40 190 60 130 22 128", "M164 190 C216 190 196 130 234 128", "M100 208 C60 250 40 214 16 232", "M156 208 C196 250 216 214 240 232"):
        c.limb(d, PURPLE, 20)
    c.d("M40 236 C34 180 52 172 60 120 C68 54 104 40 128 40 C152 40 188 54 196 120 C204 172 222 180 216 236"
        " C200 256 188 230 172 246 C156 260 144 236 128 248 C112 260 100 236 84 246 C68 256 56 254 40 236 Z", PURPLE, 7)
    c.d("M78 132 C82 84 100 66 118 62", "none", 7, "#8f63cf")
    c.r(98, 6, 60, 40, "#a7d3e6", 8)
    c.r(92, 0, 72, 14, STEEL, 5)
    c.e(94, 118, 21, 23, "#ffe86b", 5)
    c.e(162, 118, 21, 23, "#ffe86b", 5)
    c.e(128, 88, 13, 14, "#ffe86b", 5)
    for x, y in ((98, 120), (158, 120), (128, 90)):
        c.e(x, y, 6, 10, INK, 0)
    c.d("M84 164 C104 152 152 152 172 164 C168 206 88 206 84 164 Z", INK, 5)
    for x in (98, 116, 134, 152):
        c.p([(x - 8, 160), (x + 8, 160), (x, 178)], "#fdfaf0", 3)
    for x, y, r in ((30, 90, 9), (226, 84, 11), (206, 50, 6), (52, 58, 6)):
        c.e(x, y, r, r, PURPLE, 4)
    c.save("monsters/inkbeast.svg")


def muse():
    """A cracked marble muse with wings and a harp."""
    c = Pic(256, 256)
    c.glow(128, 116, 122, "#8dffb0")
    for s in (-1, 1):
        for k, (dx, dy) in enumerate(((112, 24), (116, 62), (104, 98))):
            c.d(f"M{128 + s * 24} {112 + k * 10} Q{128 + s * 74} {dy - 6} {128 + s * dx} {dy} Q{128 + s * 84} {dy + 48} {128 + s * 24} {134 + k * 10} Z", MARBLE if k % 2 == 0 else SHADE, 6)
    c.d("M94 116 C82 170 66 214 56 250 L200 250 C190 214 174 170 162 116 Z", MARBLE, 7)
    c.d("M104 150 C98 190 92 220 86 248 M128 154 L128 248 M152 150 C158 190 164 220 170 248", "none", 5, SHADE)
    c.limb("M156 128 L188 160 L168 184", MARBLE, 16)
    c.d("M186 122 C230 118 224 206 180 210 L176 198 C202 192 206 142 180 138 Z", GOLD, 5)
    for x in (186, 194, 202):
        c.d(f"M{x} 140 L{x - 4} 198", "none", 2)
    c.limb("M100 128 L70 158 L92 178", MARBLE, 16)
    c.e(128, 74, 34, 36, MARBLE, 7)
    c.d("M92 72 C88 30 168 30 164 72 C152 54 104 54 92 72 Z", SHADE, 6)
    c.e(114, 78, 7, 5, "#5cff95", 3)
    c.e(142, 78, 7, 5, "#5cff95", 3)
    c.d("M118 95 Q128 90 138 95", "none", 4)
    c.d("M140 46 L132 60 L142 68 L136 82", "none", 3)
    for k in range(7):
        c.e(96 + k * 11, 46 - (3 - abs(3 - k)) * 5, 7, 6, "#6fbf73", 3)
    c.save("monsters/muse.svg")


if __name__ == "__main__":
    golem()
    inkbeast()
    muse()
