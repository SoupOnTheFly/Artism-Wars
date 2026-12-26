#!/usr/bin/env python3
"""Placeholder Artist skins, one for every family that isn't a starter.

    python3 tools/artist_skin_art.py            # writes every sheet
    python3 tools/artist_skin_art.py bees dogs  # only these

Writes art/workers/<family>.svg: a 3 x 3 sheet like the drawn ones (walking,
painting, the flourish and bow), facing right. Real art replaces one by
changing "artist" in data/presentation/families/<family>.json; the prompts
are in art/PROMPTS_ARTIST_SKINS.md.

Every skin is the same puppet in the same nine poses (POSES). A skin says
what hangs on it (SKINS): the head, the body, what is on the back, in the
other hand and in the painting hand, and may set `size` or `rise`. Those functions draw around the point
the puppet hands them: the middle of the head, the hip, or the hand.
"""
import math
import sys

from placeholder_art import GOLD, INK, SKIN, STEEL, WHITE, WOOD, Pic

CELL_W, CELL_H = 288, 256
GROUND = 246
HIP = (106, 192)
RED, BLUE, GREEN, PINK = "#e0544b", "#4f9fd8", "#6fb552", "#ff6fae"

# feet: (x, lift) of the back and the front foot; lean: the upper body, in
# degrees; arm and tool: their direction, 0 is right and -90 is up.
POSES = [
    dict(feet=((-26, 8), (26, 0)), lean=2, arm=38, tool=-48, up=0),
    dict(feet=((-9, 0), (13, 0)), lean=0, arm=44, tool=-54, up=4),
    dict(feet=((-20, 0), (30, 9)), lean=3, arm=34, tool=-44, up=0),
    dict(feet=((-34, 0), (32, 0)), lean=-6, arm=-40, tool=-58, up=-6, joy=True),
    dict(feet=((-30, 0), (32, 0)), lean=2, arm=-14, tool=-28, up=-6),
    dict(feet=((-38, 0), (38, 0)), lean=12, arm=4, tool=0, up=-10, joy=True),
    dict(feet=((-22, 0), (22, 0)), lean=-7, arm=-36, tool=-62, up=0, joy=True),
    dict(feet=((-14, 0), (14, 0)), lean=48, arm=30, tool=8, up=-4, shut=True),
    dict(feet=((-14, 0), (16, 0)), lean=-3, arm=-32, tool=-70, up=3, shut=True),
]


# --- pieces -----------------------------------------------------------------

def eyes(c, p, x=10, y=-4, gap=17, s=7, brow=INK):
    """Two eyes looking right, happily shut in the bow."""
    for ex in (x, x + gap):
        if p.get("shut"):
            c.d(f"M{ex - s} {y} Q{ex} {y + s} {ex + s} {y}", "none", 4)
        else:
            c.eye(ex, y, s)
    if brow:
        c.d(f"M{x - 8} {y - 14} L{x + 6} {y - 13}", "none", 5, brow)
        c.d(f"M{x + gap - 5} {y - 13} L{x + gap + 8} {y - 16}", "none", 5, brow)


def mouth(c, p, x=18, y=17):
    if p.get("joy"):
        c.d(f"M{x - 8} {y - 2} Q{x} {y + 15} {x + 11} {y - 3} Z", "#8a2f2a", 3)
    else:
        c.d(f"M{x - 7} {y} Q{x + 2} {y + 6} {x + 10} {y - 2}", "none", 4)


def face(c, p, skin=SKIN, nose=9, brow=INK, r=36):
    c.e(0, 0, r, r - 2, skin)
    c.e(-20, 4, 8, 10, skin, 4)
    eyes(c, p, brow=brow)
    c.e(27, 8, nose, nose * 0.8, skin, 4)
    mouth(c, p, 20, 20)


def mustache(c, col, x=22, y=17, w=20):
    c.d(f"M{x} {y - 3} Q{x - w * .6} {y - 2} {x - w} {y + 9} Q{x - 4} {y + 11} {x} {y + 3} Q{x + 5} {y + 11} {x + w} {y + 7} Q{x + w * .6} {y - 3} {x} {y - 3} Z", col, 4)


def beret(c, col, y=-24):
    c.d(f"M-36 {y + 6} Q-52 {y - 20} -8 {y - 26} Q38 {y - 28} 36 {y + 2} Q0 {y - 8} -36 {y + 6} Z", col)
    c.d(f"M-6 {y - 25} L-10 {y - 35}", "none", 6)


def coat(c, col, trim="", w=30, hem=44, length=26):
    """A smock from the shoulders (-70) to below the hip, with splashes."""
    c.d(f"M{-w} -58 Q-6 -76 {w - 4} -58 L{hem} {length} Q0 {length + 9} {-hem} {length} Z", col)
    if trim:
        c.d(f"M{-hem + 2} {length - 5} Q0 {length + 3} {hem - 2} {length - 5}", "none", 7, trim)


def splashes(c, spots=((-16, 4, RED), (10, -8, BLUE), (22, 14, GOLD), (-4, 16, GREEN))):
    for x, y, k in spots:
        c.e(x, y, 7, 6, k, 0)
        c.e(x + 7, y + 6, 3, 3, k, 0)


def belt(c, col=WOOD, buckle=GOLD, w=37):
    c.d(f"M{-w} -8 Q0 0 {w} -8", "none", 13)
    c.d(f"M{-w} -8 Q0 0 {w} -8", "none", 7, col)
    c.r(4, -13, 15, 15, buckle, 3, 4)


def scarf(c, col, tail=True):
    c.d("M-26 -66 Q0 -50 26 -66 L24 -52 Q0 -38 -26 -53 Z", col)
    if tail:
        c.p([(-18, -52), (-46, -34), (-40, -18), (-10, -44)], col)


def palette(c, col="#c98a4b", dots=(RED, GOLD, BLUE, GREEN)):
    c.d("M-30 2 Q-28 -26 4 -25 Q32 -22 30 4 Q28 26 2 25 Q-6 24 -5 15 Q-6 8 -14 12 Q-28 18 -30 2 Z", col)
    for (x, y), k in zip(((-14, -8), (3, -14), (17, -4), (13, 12)), dots):
        c.e(x, y, 6, 5, k, 2)


def tool(c, tip, stick=WOOD, ring=STEEL, size=1.0):
    """A big brush pointing right, held at 0, 0."""
    c.limb("M-26 0 L44 0", stick, 7)
    c.r(40, -9, 14, 18, ring, 3, 4)
    s = size
    c.d(f"M54 {-12 * s} Q{70 * s} {-15 * s} {84 * s} 0 Q{70 * s} {15 * s} 54 {12 * s} Z", tip)


def stick_legs(c, p, pants, shoe, hip):
    """Bent legs from the hip to the feet."""
    for i, (x, lift) in enumerate(p["feet"]):
        hx, hy = hip[0] + (-12 if i == 0 else 10), hip[1] + 6
        fx, fy = hip[0] + x, GROUND - 9 - lift
        c.limb(f"M{hx} {hy} Q{(hx + fx) / 2 + 8:g} {(hy + fy) / 2:g} {fx:g} {fy:g}", pants, 15)
        c.d(f"M{fx - 12:g} {fy + 7:g} L{fx - 11:g} {fy - 8:g} L{fx + 6:g} {fy - 8:g} Q{fx + 24:g} {fy - 5:g} {fx + 23:g} {fy + 7:g} Z", shoe)


# --- the skins ----------------------------------------------------------------

def archers():
    green, dark = "#6da544", "#4c7a30"

    def head(c, p):
        face(c, p, brow="#a4562a")
        c.d("M4 32 Q24 44 34 26 Q40 44 22 52 Q4 50 4 32 Z", "#a4562a", 4)
        c.d("M-34 34 Q-52 -30 -6 -44 Q34 -52 62 -20 Q26 -26 2 -18 Q-14 -8 -14 30 Z", green)
        c.d("M-14 -38 Q-40 -58 -62 -52 Q-44 -34 -18 -28 Z", RED, 4)

    def body(c, p):
        coat(c, green, dark, hem=38, length=18)
        c.d("M-20 -64 L30 -16", "none", 12)
        c.d("M-20 -64 L30 -16", "none", 6, WOOD)
        belt(c)

    def back(c):
        def quiver():
            for x, k in ((-9, RED), (1, GOLD), (11, BLUE)):
                c.limb(f"M{x} -30 L{x * 1.4:g} -52", WOOD, 4)
                c.e(x * 1.4, -58, 6, 9, k, 4)
            c.r(-16, -34, 34, 66, "#9a6636", 8)
            c.r(-16, -26, 34, 9, GOLD, 2, 4)
        c.group("translate(-30 -40) rotate(-24)", quiver)

    def arrow(c):
        for y in (-1, 1):
            c.p([(-34, 0), (-46, 13 * y), (-26, 13 * y), (-16, 0)], RED, 4)
        tool(c, green)
    return dict(sleeve=dark, pants="#8a6a42", shoe="#6f4426", hand=SKIN, head=head, body=body, back=back, off=palette, tool=arrow)


def dogs():
    fur, dark = "#d9a05b", "#8a5a34"

    def head(c, p):
        c.e(0, 0, 36, 34, fur)
        c.e(28, 12, 24, 16, "#f6e3c0")
        c.e(45, 3, 9, 7, INK, 3)
        eyes(c, p, 6, -8, 19)
        if p.get("joy"):
            c.d("M16 22 Q28 44 40 20 Z", PINK, 4)
        else:
            c.d("M18 20 Q28 28 40 18", "none", 4)
        c.d("M-14 -24 Q-48 -22 -42 22 Q-34 38 -22 26 Q-12 4 -10 -20 Z", dark)
        beret(c, RED)

    def body(c, p):
        coat(c, "#fdf3dc", "", hem=36, length=16)
        splashes(c)
        scarf(c, BLUE, False)

    def back(c):
        c.limb("M-26 4 Q-66 4 -62 -38", fur, 13)
    return dict(sleeve="#fdf3dc", pants=fur, shoe=dark, hand=fur, head=head, body=body, back=back, off=palette,
                tool=lambda c: tool(c, RED))


def soup():
    red = "#d5463c"

    def head(c, p):
        face(c, p, skin="#f5bf94", nose=12)
        mustache(c, "#4a2f22", w=24)
        for x, y, r in ((-24, -56, 18), (24, -56, 18), (0, -66, 21)):
            c.e(x, y, r, r * .9, WHITE)
        c.r(-32, -48, 64, 25, WHITE, 5)
        c.e(0, -56, 24, 9, WHITE, 0)

    def body(c, p):
        coat(c, WHITE, "", w=34, hem=46, length=22)
        c.d("M-26 -22 L30 -22 L36 22 Q0 30 -32 22 Z", red)
        for x in (4, 20):
            for y in (-50, -36):
                c.e(x, y, 4, 4, red, 3)
        scarf(c, red, False)

    def bowl(c):
        c.d("M-30 -6 L30 -6 Q26 26 0 26 Q-26 26 -30 -6 Z", BLUE)
        c.e(0, -6, 30, 10, "#f09a3c")
        c.e(-8, -7, 6, 3, GREEN, 0)
        c.e(9, -5, 6, 3, WHITE, 0)
        c.d("M-8 -24 Q-16 -34 -8 -44 M8 -24 Q0 -34 8 -44", "none", 4, "#ffffff")

    def ladle(c):
        c.limb("M-26 0 L52 0", STEEL, 6)
        c.d("M50 -20 Q92 -22 90 0 Q88 22 50 18 Z", "#f09a3c")
        c.d("M50 -20 Q40 0 50 18", "none", 10, STEEL)
    return dict(sleeve=WHITE, pants="#4a5a68", shoe=INK, hand="#f5bf94", head=head, body=body, off=bowl, tool=ladle, size=.93)


def bees():
    cream = "#f2e6b8"

    def head(c, p):
        face(c, p, brow="#7a5230")
        c.d("M-42 -20 L46 -20 L40 38 Q2 50 -36 38 Z", "#dff2ff", 4, op=0.42)
        for x in (-24, -8, 8, 24):
            c.d(f"M{x} -18 L{x * .9:g} 40", "none", 2, "#7a8a94", 0.5)
        c.e(2, -22, 60, 13, cream)
        c.d("M-30 -24 Q-28 -56 2 -56 Q34 -56 34 -24 Q2 -14 -30 -24 Z", cream)
        c.d("M-30 -29 Q2 -18 34 -29", "none", 9, GOLD)

    def body(c, p):
        coat(c, cream, "", hem=42, length=24)
        for y in (-34, -8, 16):
            c.d(f"M{-34 - y * .12:g} {y} Q0 {y + 9} {34 + y * .12:g} {y}", "none", 11, INK)
        c.e(0, -58, 24, 9, GOLD)

    def back(c):
        c.d("M-22 -46 Q-74 -76 -72 -42 Q-66 -22 -22 -34 Z", "#d8f1ff", 5)
        c.d("M-22 -34 Q-64 -26 -56 -6 Q-42 2 -20 -22 Z", "#d8f1ff", 5)

    def comb(c):
        for x, y in ((-13, -8), (13, -8), (0, 13)):
            c.p([(x + 15 * math.cos(a * math.pi / 3 + .52), y + 15 * math.sin(a * math.pi / 3 + .52)) for a in range(6)], GOLD, 4)
        c.e(0, 13, 6, 6, "#d98f2e", 0)

    def dipper(c):
        c.limb("M-26 0 L46 0", WOOD, 7)
        c.e(66, 0, 22, 16, "#e0a038")
        for x in (56, 66, 76):
            c.d(f"M{x} -13 Q{x + 4} 0 {x} 13", "none", 4)
        c.d("M60 14 Q62 30 68 30 Q74 28 72 13 Z", GOLD, 4)
    return dict(sleeve=cream, pants=cream, shoe="#6f4426", hand="#d9a05b", head=head, body=body, back=back, off=comb, tool=dipper)


def snow():
    white, shade = "#f7fcff", "#cfe6f5"

    def legs(c, p, hip):
        for i, (x, lift) in enumerate(p["feet"]):
            c.e(hip[0] + x * .8 + 4, GROUND - 11 - lift, 21, 11, white)

    def head(c, p):
        c.e(0, 0, 36, 34, white)
        for x in (10, 29):
            if p.get("shut"):
                c.d(f"M{x - 6} -6 Q{x} 1 {x + 6} -6", "none", 4)
            else:
                c.e(x, -7, 5, 6, INK, 0)
        c.p([(20, -1), (62, 7), (20, 13)], "#f08a2c", 4)
        for x, y in ((4, 17), (13, 22), (24, 22)):
            c.e(x, y, 3, 3, INK, 0)
        c.d("M-34 -4 Q-14 -30 14 -34", "none", 11, WHITE)
        c.e(-26, 4, 13, 13, WHITE, 4)
        beret(c, "#3f7fbf")

    def body(c, p):
        c.e(0, -8, 45, 42, white)
        c.d("M-34 10 Q0 40 36 8", "none", 5, shade)
        for y in (-22, -4):
            c.e(20, y, 5, 5, INK, 0)
        scarf(c, RED)

    def twig(c):
        c.d("M-30 0 L-6 0", "none", 8, "#6f4426")
        palette(c, "#a9d8ee")
    return dict(sleeve="#8a5a34", arm_w=5, hand=WHITE, legs=legs, head=head, body=body, off=twig,
                tool=lambda c: tool(c, "#8fd3f0", "#8a5a34"))


def balloons():
    violet = "#8b6cf0"

    def head(c, p):
        for x, y, k in ((-34, -8, GOLD), (-32, 12, GOLD), (-24, -26, GOLD)):
            c.e(x, y, 15, 15, "#f58a2c")
        c.e(0, 0, 34, 33, "#fff1e2")
        c.e(12, -5, 13, 15, "#bfe6ff", 0)
        eyes(c, p, 10, -5, 18, brow="")
        c.d("M4 16 Q22 40 38 14 Q22 24 4 16 Z", RED, 4)
        c.e(30, 7, 11, 11, RED, 4)
        c.e(33, 3, 3, 3, WHITE, 0)
        for x, y, r, k in ((-22, -36, -28, PINK), (0, -44, 0, GOLD), (22, -38, 24, BLUE)):
            c.group(f"translate({x} {y}) rotate({r})", lambda k=k: (c.e(0, 0, 12, 21, k), c.e(-3, -8, 3, 6, WHITE, 0, .8)))

    def body(c, p):
        coat(c, violet, "", w=32, hem=48, length=20)
        for x, y, k in ((-20, -10, GOLD), (8, -26, PINK), (24, 4, GOLD), (-6, 10, PINK)):
            c.e(x, y, 7, 7, k, 0)
        for x in (-24, -8, 8, 24):
            c.e(x, -60, 12, 9, WHITE, 4)

    def pup(c):
        for x, y, rx, ry in ((-14, 16, 6, 12), (12, 16, 6, 12), (0, 2, 19, 8), (16, -14, 7, 12), (28, -18, 12, 7), (-24, -10, 5, 12)):
            c.e(x, y, rx, ry, PINK, 4)

    def blower(c):
        c.limb("M-26 0 L40 0", GOLD, 7)
        c.p([(38, -7), (50, 0), (38, 7)], "#e0407f", 4)
        c.e(68, 0, 23, 17, PINK)
        c.e(74, -7, 7, 3, WHITE, 0, .8)
    return dict(sleeve=violet, pants=GOLD, shoe=RED, hand=WHITE, head=head, body=body, off=pup, tool=blower)


def ghosts():
    sheet, lilac = "#f4f0ff", "#b9a6e8"

    def legs(c, p, hip):
        pass

    def head(c, p):
        if p.get("shut"):
            for x in (8, 28):
                c.d(f"M{x - 7} -2 Q{x} 7 {x + 7} -2", "none", 5)
        else:
            c.e(8, -3, 7, 11, INK, 0)
            c.e(28, -3, 7, 11, INK, 0)
            c.e(10, -7, 2.5, 3, WHITE, 0)
            c.e(30, -7, 2.5, 3, WHITE, 0)
        c.e(19, 17, 6, 9 if p.get("joy") else 4, INK, 0)
        c.e(-4, 12, 6, 4, PINK, 0, .6)
        c.e(37, 12, 5, 4, PINK, 0, .6)
        beret(c, "#7a4fd0", -28)

    def body(c, p):
        sway = p["feet"][1][0] * .25
        c.d(f"M-36 -104 Q-30 -146 4 -146 Q42 -146 42 -102 L48 0 Q46 30 {52 - sway:g} 44 Q36 52 28 34 Q16 54 4 36 Q-8 56 -18 34"
            f" Q-34 54 {-60 - sway:g} 38 Q-42 14 -40 -20 Z", sheet)
        c.d("M-24 0 Q-28 16 -36 26 M8 4 Q8 16 6 24", "none", 4, lilac)
        splashes(c, ((-14, -18, "#7a4fd0"), (18, -34, "#6fd0b8"), (22, 4, PINK)))

    return dict(rise=16, sleeve=sheet, hand=sheet, legs=legs, head=head, body=body, off=lambda c: palette(c, "#6a5a88", (PINK, "#9ff5e0", GOLD, WHITE)),
                tool=lambda c: tool(c, "#9ff5e0", "#6a5a88"))


def pirates():
    green = "#3f7a5c"

    def legs(c, p, hip):
        stick_legs(c, {"feet": p["feet"][1:]}, "#e8dcc0", INK, (hip[0] + 6, hip[1]))
        x, lift = p["feet"][0]
        c.limb(f"M{hip[0] + 4} {hip[1] + 6} L{hip[0] + 4 + x * .6:g} {GROUND - 30 - lift}", "#e8dcc0", 15)
        c.limb(f"M{hip[0] + 4 + x * .6:g} {GROUND - 30 - lift} L{hip[0] + x * .8:g} {GROUND - 6 - lift}", WOOD, 7)

    def head(c, p):
        face(c, p, skin="#e8b184", nose=11, brow="")
        c.d("M-8 24 Q-14 56 18 58 Q44 48 38 22 Q20 32 -8 24 Z", "#2e2430")
        mouth(c, p, 20, 28)
        c.d("M-34 -14 L38 -10", "none", 5)
        c.e(9, -4, 10, 10, INK, 0)
        c.d("M-52 -14 Q-40 -58 4 -56 Q46 -56 58 -14 Q4 -34 -52 -14 Z", "#2e2430")
        c.d("M-50 -16 Q4 -36 56 -16", "none", 5, GOLD)
        c.limb("M-24 -36 L-50 -58", WOOD, 4)
        c.d("M-46 -50 Q-68 -52 -70 -72 Q-50 -76 -42 -58 Z", RED, 4)

    def body(c, p):
        coat(c, green, GOLD, w=33, hem=48, length=24)
        c.p([(4, -64), (28, -58), (32, 26), (12, 30)], WHITE, 4)
        belt(c, INK)

    return dict(sleeve=green, hand="#e8b184", legs=legs, head=head, body=body, off=palette,
                tool=lambda c: (tool(c, RED), c.d("M-8 -4 Q-2 -24 16 -4", "none", 8, INK), c.d("M-8 -4 Q-2 -24 16 -4", "none", 4, GOLD)))


def orchestra():
    black = "#33323f"

    def head(c, p):
        c.d("M-6 -40 Q-60 -52 -54 -14 Q-68 4 -50 18 Q-48 38 -22 32 Q-10 0 6 -24 Z", "#eceaf2")
        face(c, p, nose=11, brow="#cfccd8")
        c.d("M-34 -10 Q-34 -44 6 -42 Q38 -40 34 -20 Q14 -34 -8 -22 Q-20 -14 -22 0 Z", "#eceaf2")
        mustache(c, "#eceaf2", w=16)

    def body(c, p):
        c.p([(-26, -10), (-52, 40), (-32, 42), (-4, 8)], black)
        coat(c, black, "", w=31, hem=34, length=8)
        c.p([(2, -64), (28, -58), (30, 6), (14, 8)], WHITE, 4)
        for y in (-28, -12):
            c.e(20, y, 3, 3, INK, 0)
        c.p([(14, -54), (-2, -64), (-2, -44)], RED, 4)
        c.p([(14, -54), (30, -64), (30, -44)], RED, 4)

    def score(c):
        c.p([(-28, -20), (0, -12), (28, -20), (28, 18), (0, 26), (-28, 18)], WHITE)
        c.d("M0 -12 L0 26", "none", 4)
        for x in (-16, 12):
            c.d(f"M{x + 6} 6 L{x + 6} -8", "none", 3)
            c.e(x + 2, 7, 5, 4, INK, 0)

    return dict(sleeve=black, pants=black, shoe=INK, hand=WHITE, head=head, body=body, off=score,
                tool=lambda c: tool(c, GOLD, WHITE, GOLD, .92))


def dinos():
    fur, tan = "#9a6a3c", "#e0a878"

    def head(c, p):
        c.d("M-4 -46 Q-60 -50 -50 0 Q-62 26 -36 40 Q-14 46 -8 20 Z", "#4a3022")
        face(c, p, skin=tan, nose=13, brow="")
        c.d("M-14 14 Q-18 58 16 60 Q48 52 40 20 Q22 34 -14 14 Z", "#4a3022")
        mouth(c, p, 20, 28)
        c.d("M-34 -8 Q-44 -46 0 -48 Q36 -48 40 -16 Q22 -22 14 -14 Q0 -26 -14 -14 Q-22 -4 -34 -8 Z", "#4a3022")
        c.r(-22, -58, 44, 13, "#f6efdc", 7)
        for x in (-22, 22):
            c.e(x, -57, 8, 7, "#f6efdc", 4)
            c.e(x, -46, 8, 7, "#f6efdc", 4)
        c.r(-20, -57, 40, 11, "#f6efdc", 4, 0)

    def body(c, p):
        c.d("M-32 -58 Q0 -74 30 -58 L36 0 L-36 0 Z", tan)
        c.d("M-34 -60 Q0 -40 34 -10 L44 18 L30 12 L22 28 L8 16 L-6 30 L-16 16 L-32 26 L-42 12 Z", fur)
        for x, y in ((-18, -26), (4, -10), (-12, 4), (24, 2)):
            c.e(x, y, 6, 4, "#5f3f24", 0)
        c.e(16, -46, 7, 8, "#c9542e", 0)

    def slab(c):
        c.d("M-28 -12 L-6 -26 L26 -16 L30 10 L6 26 L-24 16 Z", "#a8a8a0")
        for x, y, k in ((-10, -8, "#c9542e"), (10, -8, GOLD), (2, 10, INK)):
            c.e(x, y, 7, 5, k, 0)

    def branch(c):
        c.limb("M-26 2 L20 -2 L56 2", "#7a5230", 9)
        c.d("M52 -13 L66 -9 L74 -16 L76 -4 L88 0 L76 6 L74 16 L64 10 L52 14 Z", "#c9542e")
    return dict(sleeve=tan, pants=tan, shoe=tan, hand=tan, head=head, body=body, off=slab, tool=branch)

def cats():
    fur, cream = "#f0a35a", "#fff3dc"

    def head(c, p):
        for x in (-22, 18):
            c.p([(x - 13, -20), (x - 6, -54), (x + 14, -26)], fur)
            c.p([(x - 6, -28), (x - 3, -42), (x + 6, -28)], PINK, 0)
        c.e(0, 0, 38, 32, fur)
        for y in (-8, 2, 12):
            c.d(f"M-37 {y} L-22 {y + 2}", "none", 5, "#c9702a")
        c.e(20, 12, 19, 13, cream, 4)
        eyes(c, p, 6, -7, 21, 8, brow="")
        c.p([(16, 5), (28, 5), (22, 12)], PINK, 3)
        c.d("M12 16 Q18 22 22 15 Q27 22 34 15", "none", 4)
        for y in (6, 14):
            c.d(f"M34 {y} L58 {y - 4 + (y - 6)}", "none", 3)
        c.d("M6 24 Q10 46 22 52 Q32 42 34 23 Q20 32 6 24 Z", WHITE, 4)
        c.e(-2, -31, 36, 8, "#e8c878")
        c.d("M-22 -33 Q-20 -54 -2 -54 Q16 -54 18 -33 Z", "#e8c878")

    def body(c, p):
        coat(c, "#5a7fa8", "", hem=38, length=18)
        splashes(c, ((-14, 0, "#b9e0a0"), (8, -14, PINK), (20, 8, WHITE)))

    def back(c):
        c.limb("M-26 6 Q-74 14 -66 -30 Q-62 -52 -46 -46", fur, 11)
    return dict(sleeve="#5a7fa8", pants=fur, shoe=cream, hand=fur, head=head, body=body, back=back, off=palette,
                tool=lambda c: tool(c, "#7ab8d8"))


def chess():
    ivory, black = "#f3ead2", "#3a3640"

    def head(c, p):
        c.d("M-30 30 Q-44 -10 -34 -36 L38 -36 Q46 -10 32 30 Z", ivory)
        eyes(c, p)
        c.e(28, 9, 9, 7, ivory, 4)
        c.d("M0 24 Q-2 52 20 54 Q36 46 34 22 Q18 30 0 24 Z", black)
        mouth(c, p, 20, 26)
        c.r(-42, -48, 88, 15, black, 5)
        c.p([(-34, -48), (-42, -72), (-16, -60), (2, -78), (20, -60), (46, -72), (38, -48)], ivory)
        c.d("M2 -78 L2 -98 M-7 -90 L11 -90", "none", 7, GOLD)

    def body(c, p):
        coat(c, ivory, "", w=30, hem=46, length=27)
        for row in range(3):
            for col in range(-2, 3):
                if (row + col) % 2 == 0:
                    c.r(col * 16 - 8, -20 + row * 16, 16, 16, black, 0, 0)
        c.d("M-34 -56 Q0 -38 32 -56", "none", 17)
        c.d("M-34 -56 Q0 -38 32 -56", "none", 10, WHITE)

    def board(c):
        c.r(-26, -26, 52, 52, WOOD, 4)
        for i in range(16):
            c.r(-20 + i % 4 * 10, -20 + i // 4 * 10, 10, 10, ivory if (i + i // 4) % 2 else black, 0, 0)
    return dict(size=.92, sleeve=ivory, pants=black, shoe=black, hand=ivory, head=head, body=body, off=board,
                tool=lambda c: tool(c, black, ivory, GOLD))


def garden():
    leaf, stem = "#6fb552", "#4f8f3c"

    def head(c, p):
        for i in range(14):
            a = i * 360 / 14
            c.group(f"rotate({a:g})", lambda: c.e(0, -40, 10, 18, GOLD, 4))
        c.e(0, 0, 33, 32, "#a8683a")
        eyes(c, p, 6, -5, 18, brow="")
        mouth(c, p, 15, 13)

    def body(c, p):
        c.limb("M0 -70 L0 10", stem, 20)
        c.d("M-28 -56 Q0 -66 24 -56 L40 20 Q0 32 -40 20 Z", "#5a86b8")
        c.r(-14, -24, 32, 22, "#7aa6d6", 4, 4)
        splashes(c, ((-22, 6, GOLD), (24, 8, RED)))

    def can(c):
        c.limb("M18 4 L38 -16", "#8fb0b8", 6)
        c.r(-22, -14, 40, 36, "#8fb0b8", 5)
        c.d("M-18 -14 Q-2 -40 14 -14", "none", 6)
    return dict(sleeve=leaf, arm_w=11, pants="#5a86b8", shoe="#8a5a34", hand=leaf, head=head, body=body, off=can,
                tool=lambda c: tool(c, GOLD, stem, leaf))


def mushrooms():
    stalk, cap = "#fbeed2", "#d9485f"

    def head(c, p):
        c.d("M-28 -22 Q-34 34 0 36 Q36 34 32 -22 Z", stalk)
        eyes(c, p, 6, 0, 18, brow="")
        mouth(c, p, 16, 18)
        c.e(-10, 14, 7, 5, PINK, 0, .7)
        c.d("M-62 -12 Q-58 -70 2 -72 Q64 -70 64 -12 Q2 -30 -62 -12 Z", cap)
        for x, y, r in ((-34, -32, 10), (-4, -54, 11), (30, -42, 12), (50, -22, 6), (4, -30, 5)):
            c.e(x, y, r, r * .8, WHITE, 0)

    def body(c, p):
        c.d("M-24 -62 Q0 -70 24 -62 Q52 24 30 24 L-30 24 Q-52 24 -24 -62 Z", stalk)
        c.d("M-30 -14 L34 -14 L38 20 Q0 32 -36 20 Z", "#8a5a34")
        c.d("M-14 -58 L-20 -14 M16 -58 L22 -14", "none", 8, "#8a5a34")
        scarf(c, GREEN, False)
    return dict(sleeve=stalk, pants=stalk, shoe="#8a5a34", hand=stalk, head=head, body=body,
                off=lambda c: palette(c, "#e8c79a", (cap, WHITE, "#8b6cf0", GREEN)), tool=lambda c: tool(c, cap, stalk, "#8a5a34"))


def cacti():
    green, dark = "#5fae74", "#3a7a50"

    def spikes(c, pts):
        for x, y in pts:
            c.d(f"M{x - 4} {y - 4} L{x} {y} L{x + 4} {y - 4}", "none", 3, WHITE)

    def head(c, p):
        c.d("M-34 40 L-34 -14 Q-32 -52 0 -52 Q36 -52 36 -14 L36 40 Z", green)
        c.d("M-14 -46 L-14 34", "none", 4, dark)
        spikes(c, ((-24, -20), (-24, 6), (-4, -34), (18, -36)))
        eyes(c, p, 8, -6, 18, brow=dark)
        mustache(c, INK, 18, 14, 20)
        for i in range(6):
            c.group(f"translate(-4 -54) rotate({i * 60})", lambda: c.e(0, -11, 6, 9, PINK, 3))
        c.e(-4, -54, 6, 6, GOLD, 3)

    def body(c, p):
        c.d("M-34 -62 L36 -62 L38 10 Q0 28 -36 10 Z", green)
        stripes = (RED, GOLD, BLUE, WHITE)
        c.d("M-40 -58 Q0 -40 40 -58 L46 -8 L0 14 L-46 -8 Z", "#e8dcc0")
        for i, k in enumerate(stripes):
            c.d(f"M{-39 - i * 1.4:g} {-46 + i * 11} L0 {-32 + i * 11} L{39 + i * 1.4:g} {-46 + i * 11}", "none", 6, k)
        spikes(c, ((-22, 10), (20, 12)))
    return dict(sleeve=green, arm_w=18, pants=green, shoe="#8a5a34", hand=green, head=head, body=body, off=palette,
                tool=lambda c: tool(c, PINK))


def skeletons():
    bone = "#f6f0dc"

    def head(c, p):
        c.d("M-14 14 L-10 38 L30 38 L32 14 Z", bone)
        c.e(0, -6, 37, 32, bone)
        for x in (9, 30):
            if p.get("shut"):
                c.d(f"M{x - 8} -3 Q{x} 6 {x + 8} -3", "none", 5)
            else:
                c.e(x, -4, 9, 11, INK, 0)
                c.e(x + 3, -5, 3, 3, GOLD, 0)
        c.p([(20, 9), (15, 17), (25, 17)], INK, 0)
        c.d(f"M-6 {27 if not p.get('joy') else 24} L30 {27 if not p.get('joy') else 24}", "none", 4)
        for x in (4, 13, 22):
            c.d(f"M{x} 21 L{x} 33", "none", 3)
        beret(c, "#4a4458", -26)

    def body(c, p):
        c.limb("M0 -66 L0 6", bone, 9)
        for y, w in ((-54, 27), (-40, 29), (-26, 25)):
            c.limb(f"M{-w} {y + 6} Q0 {y - 9} {w} {y + 6}", bone, 6)
        c.d("M-26 0 Q0 -14 26 0 L16 16 L-14 16 Z", bone)
        c.d("M-22 2 L26 2 L34 26 L-30 26 Z", "#8a7a92")
        c.r(8, 8, 14, 12, RED, 2, 3)
        scarf(c, RED)

    return dict(sleeve=bone, arm_w=6, pants=bone, shoe="#6f4426", hand=bone, head=head, body=body, off=lambda c: palette(c, "#8a7a92"),
                tool=lambda c: tool(c, "#7a4fd0", bone))


def ninjas():
    navy, light = "#3d4a72", "#5f70a4"

    def head(c, p):
        c.d("M-30 -2 L-70 -16 L-62 0 L-74 12 L-30 10 Z", RED, 4)
        c.e(0, 0, 37, 35, navy)
        c.r(-8, -15, 45, 21, SKIN, 10)
        eyes(c, p, 10, -5, 18, 6)
        c.d("M-36 -14 Q0 -32 36 -16", "none", 14)
        c.d("M-36 -14 Q0 -32 36 -16", "none", 8, RED)

    def body(c, p):
        coat(c, navy, "", w=30, hem=36, length=14)
        c.d("M-22 -62 L18 -16 M24 -60 L-12 -16", "none", 6, light)
        c.d("M-35 -8 Q0 2 35 -8", "none", 15)
        c.d("M-35 -8 Q0 2 35 -8", "none", 9, RED)

    def back(c):
        c.group("translate(-8 -46) rotate(-128)", lambda: tool(c, GOLD, INK, GOLD, .9))

    def ink(c):
        c.r(-20, -8, 40, 28, "#2e2430", 8)
        c.e(0, -9, 20, 7, INK, 4)
        c.r(-10, 0, 20, 12, WHITE, 2, 3)
        c.d("M-5 6 L5 6 M0 2 L0 10", "none", 3)
    return dict(sleeve=navy, pants=navy, shoe=INK, hand=light, head=head, body=body, back=back, off=ink,
                tool=lambda c: tool(c, INK, "#c9a05a", RED))


def vikings():
    ginger, fur = "#d9702c", "#8a6a4a"

    def head(c, p):
        face(c, p, nose=13, brow=ginger)
        c.d("M-20 10 Q-24 60 14 74 Q48 56 40 16 Q22 32 -20 10 Z", ginger)
        c.d("M6 70 L14 88 L22 68", ginger, 4)
        mustache(c, "#f08a3c", w=22)
        c.d("M-36 -40 Q-66 -44 -62 -74 Q-46 -56 -22 -56 Z", "#f6efdc")
        c.d("M36 -40 Q66 -44 62 -74 Q46 -56 22 -56 Z", "#f6efdc")
        c.d("M-38 -16 Q-38 -60 0 -60 Q40 -60 40 -16 Z", STEEL)
        c.r(-42, -26, 86, 13, GOLD, 5)

    def body(c, p):
        coat(c, "#4f7a9a", "", w=33, hem=42, length=20)
        for x in (-28, -10, 8, 26):
            c.e(x, -56, 15, 12, fur, 4)
        belt(c, "#5f3f24")

    def shield(c):
        c.e(0, 0, 31, 30, RED)
        c.d("M-29 0 L29 0 M0 -28 L0 28", "none", 12, WHITE)
        c.e(0, 0, 31, 30, "none", 6)
        for x, y, k in ((-14, -13, BLUE), (14, -13, GOLD), (14, 13, GREEN)):
            c.e(x, y, 5, 5, k, 0)

    def axe(c):
        c.limb("M-28 0 L74 0", WOOD, 7)
        c.d("M44 -6 Q40 -34 30 -38 Q64 -48 74 -30 Q66 -20 64 -6 Z", STEEL)
        c.d("M30 -38 Q64 -48 74 -30 Q52 -34 30 -38 Z", RED, 4)
        c.d("M70 -9 Q84 -10 92 0 Q84 10 70 9 Z", RED)
    return dict(sleeve="#4f7a9a", pants="#7a5a3a", shoe=fur, hand=SKIN, head=head, body=body, off=shield, tool=axe)


def weather():
    yellow = "#f7cf3c"

    def head(c, p):
        puffs = ((-32, 6, 21), (-22, -20, 22), (6, -32, 24), (32, -14, 21), (34, 10, 18), (0, 12, 27))
        for x, y, r in puffs:
            c.e(x, y, r + 3, r + 3, INK, 0)
        for x, y, r in puffs:
            c.e(x, y, r - 2, r - 2, "#eaf4fc", 0)
        eyes(c, p, 8, -4, 20, brow="#6f86a8")
        mouth(c, p, 20, 15)
        c.p([(-34, -34), (-52, -58), (-40, -58), (-50, -82), (-22, -52), (-34, -52), (-24, -36)], GOLD, 4)

    def body(c, p):
        coat(c, yellow, "", w=32, hem=48, length=26)
        c.d("M4 -62 L8 30", "none", 4, "#b98f1c")
        for y in (-40, -18, 4):
            c.e(16, y, 4, 4, INK, 0)
        c.p([(-26, -62), (0, -48), (26, -62), (18, -72), (-18, -72)], yellow)

    def umbrella(c):
        c.limb("M0 -10 L0 34 Q0 44 -10 42", WOOD, 5)
        c.d("M-36 0 Q-30 -36 0 -36 Q30 -36 36 0 Q24 -8 12 0 Q0 -8 -12 0 Q-24 -8 -36 0 Z", BLUE)
        c.d("M-12 0 Q-12 -24 0 -36 Q12 -24 12 0", "none", 4)
    return dict(size=.95, sleeve=yellow, pants="#5a6a8a", shoe=RED, hand="#eaf4fc", head=head, body=body, off=umbrella,
                tool=lambda c: tool(c, BLUE))


def ocean():
    canvas, brass = "#d9b888", "#d99a3c"

    def head(c, p):
        c.e(0, 0, 46, 44, brass)
        c.d("M-30 -26 Q-12 -42 8 -40", "none", 6, "#f6d08a")
        c.r(-8, -56, 18, 14, brass, 4)
        c.e(16, 0, 30, 28, "#a8dff0", 7)
        c.group("translate(6 2)", lambda: (eyes(c, p, 4, -5, 18, 6), mouth(c, p, 14, 12)))
        c.d("M30 -20 Q38 -14 40 -4", "none", 5, WHITE)
        for x, y in ((-32, 8), (-26, 26), (-36, -12)):
            c.e(x, y, 4, 4, "#8a5a1c", 0)

    def body(c, p):
        c.d("M-34 -56 Q0 -74 32 -56 L40 12 Q0 26 -40 12 Z", canvas)
        c.d("M-36 -52 Q0 -34 36 -52", "none", 18)
        c.d("M-36 -52 Q0 -34 36 -52", "none", 11, brass)
        belt(c, "#6f4426")

    def back(c):
        c.limb("M-20 -50 Q-60 -50 -56 -92 Q-52 -116 -30 -108", "#5a6a72", 7)

    def jar(c):
        c.e(0, 2, 26, 24, "#d8f3fb")
        c.d("M-22 2 Q0 -6 22 2 Q20 24 0 24 Q-20 24 -22 2 Z", "#5cc0dc", 0)
        c.d("M-10 10 Q0 0 10 10 Q0 20 -10 10 L-18 4 L-18 16 Z", "#f08a2c", 3)
        c.e(0, -20, 15, 5, "#d8f3fb", 4)
    return dict(sleeve=canvas, pants=canvas, shoe="#5a6a72", hand=brass, head=head, body=body, back=back, off=jar,
                tool=lambda c: tool(c, "#3fa7c9", WOOD, brass))


def candy():
    ginger, ice = "#c67a3c", WHITE

    def head(c, p):
        c.e(0, 0, 40, 38, ginger)
        c.d("M-30 -20 Q-24 -8 -14 -18 Q-6 -8 4 -18 Q14 -8 24 -20", "none", 5, ice)
        for x in (9, 28):
            if p.get("shut"):
                c.d(f"M{x - 6} -1 Q{x} 6 {x + 6} -1", "none", 4)
            else:
                c.e(x, -2, 6, 7, INK, 0)
                c.e(x + 2, -4, 2, 2, WHITE, 0)
        c.d("M4 14 Q20 32 34 12", "none", 5, ice)
        c.e(-2, 9, 6, 5, PINK, 0)
        c.group("translate(-4 -40) rotate(-10)", lambda: (c.r(-20, -20, 40, 24, PINK, 9), c.e(0, -22, 9, 9, RED, 4), c.d("M-18 -4 Q-9 4 0 -4 Q9 4 18 -4", "none", 5, WHITE)))

    def body(c, p):
        c.d("M-30 -60 Q0 -74 28 -60 L36 14 Q0 28 -36 14 Z", ginger)
        c.d("M-34 8 Q-24 -2 -14 10 Q-4 0 6 12 Q18 0 34 8", "none", 5, ice)
        for y, k in ((-42, RED), (-24, GREEN), (-7, GOLD)):
            c.e(12, y, 6, 6, k, 3)

    def pop(c):
        c.limb("M0 10 L0 36", WHITE, 4)
        c.e(0, -4, 25, 24, PINK)
        c.d("M0 -4 Q8 -10 10 0 Q8 12 -4 10 Q-18 4 -12 -12 Q-2 -24 14 -16", "none", 5, WHITE)

    def cane(c):
        c.limb("M-26 0 L46 0", WHITE, 9)
        for x in (-16, 0, 16, 32):
            c.d(f"M{x} 4 L{x + 6} -4", "none", 6, RED)
        c.d("M48 -13 Q70 -18 88 0 Q70 18 48 13 Q42 0 48 -13 Z", "#ff8fc0")
    return dict(sleeve=ginger, pants=ginger, shoe=ginger, hand=ginger, head=head, body=body, off=pop, tool=cane)


def monsters():
    fur, belly = "#8a6ad0", "#cdb8f4"

    def head(c, p):
        for m in (-1, 1):
            c.d(f"M{m * 16} -34 Q{m * 20} -58 {m * 42} -60 Q{m * 44} -38 {m * 32} -24 Z", "#f6efdc")
        spikes = " ".join(f"L{x} {y}" for x, y in ((-46, -10), (-36, 0), (-48, 14), (-34, 20), (-36, 36), (-18, 34), (0, 44), (16, 34), (34, 36), (36, 20), (46, 10), (38, -4), (42, -20), (30, -24), (24, -40), (6, -34), (-8, -44), (-18, -34)))
        c.d(f"M-34 -28 {spikes} Z", fur)
        if p.get("shut"):
            c.d("M-2 -6 Q16 12 34 -6", "none", 6)
        else:
            c.e(16, -7, 20, 20, WHITE)
            c.e(22, -7, 9, 10, "#6fb552", 3)
            c.e(24, -7, 4, 5, INK, 0)
        c.d("M-4 18 Q16 34 34 16 Q18 22 -4 18 Z", "#4a2f5f", 4)
        c.p([(4, 20), (12, 22), (7, 29)], WHITE, 2)
        c.p([(20, 21), (28, 19), (25, 28)], WHITE, 2)

    def body(c, p):
        c.d("M-30 -58 L-44 -40 L-38 -30 L-50 -14 L-40 -4 L-46 14 L-28 16 L-14 28 L0 18 L16 28 L28 16 L46 14 L40 -4 L48 -16 L38 -30 L40 -44 L28 -58 Z", fur)
        c.e(6, -10, 25, 28, belly, 0)
        splashes(c, ((-26, -4, GOLD), (14, 0, PINK)))
    return dict(sleeve=fur, arm_w=17, pants=fur, shoe="#5f4699", hand=fur, head=head, body=body,
                off=lambda c: palette(c, "#e8c79a"), tool=lambda c: tool(c, "#9be05a"))


def circus():
    white = "#fffdf6"

    def head(c, p):
        c.d("M-30 -22 Q-44 6 -28 28 L-12 20 Z", INK)
        c.e(0, 0, 35, 34, white)
        c.e(-22, 4, 8, 10, white, 4)
        for x in (9, 28):
            c.p([(x - 6, -4), (x, -22), (x + 6, -4), (x, 14)], INK, 0)
        eyes(c, p, 9, -5, 19, 7, brow="")
        c.e(31, 6, 7, 6, white, 4)
        c.e(20, 20, 8, 7 if p.get("joy") else 4, RED, 3)
        beret(c, INK, -22)

    def body(c, p):
        c.d("M-28 -60 Q0 -74 26 -60 L32 8 Q0 20 -32 8 Z", white)
        for y in (-48, -32, -16):
            c.d(f"M-30 {y} Q0 {y + 9} 29 {y}", "none", 8, INK)
        c.d("M-18 -62 L-22 0 M16 -62 L22 0", "none", 8, RED)
        c.d("M-32 -4 Q0 6 32 -4 L36 12 Q0 24 -36 12 Z", INK, 3)
    return dict(sleeve=white, pants=INK, shoe=RED, hand=white, head=head, body=body, off=lambda c: palette(c, white),
                tool=lambda c: tool(c, RED, INK, white))


def builders():
    white, orange = "#fdfaf0", "#f2902c"

    def head(c, p):
        face(c, p, skin="#c98a5e", nose=12)
        c.d("M-6 22 Q10 38 34 20", "none", 4, "#8a5a3a")
        c.p([(-46, -14), (-30, -46), (4, -62), (36, -44), (48, -14)], "#f0ead8")
        c.p([(-46, -14), (4, -28), (48, -14), (44, -8), (4, -18), (-44, -8)], "#fffdf4", 4)
        for y in (-44, -36):
            c.d(f"M-14 {y} L20 {y}", "none", 3, "#8f8a80")

    def body(c, p):
        c.d("M-28 -60 Q0 -72 26 -60 L30 0 L-30 0 Z", "#7a9ac0")
        c.d("M-20 -44 L22 -44 L28 -10 L36 24 Q0 34 -36 24 L-28 -10 Z", white)
        c.d("M-18 -62 L-16 -40 M18 -62 L18 -40", "none", 13)
        c.d("M-18 -62 L-16 -40 M18 -62 L18 -40", "none", 7, white)
        splashes(c, ((-14, -16, orange), (12, -28, BLUE), (18, 8, orange), (-8, 12, GREEN)))

    def tin(c):
        c.d("M-20 -8 Q0 -44 20 -8", "none", 4)
        c.r(-22, -10, 44, 36, STEEL, 4)
        c.e(0, -10, 22, 7, orange, 4)
        c.d("M-20 -8 Q-14 16 -8 -4 Q-2 10 4 -3 Z", orange, 0)

    def roller(c):
        c.limb("M-26 0 L46 0 L52 0", WOOD, 7)
        c.d("M50 0 L58 0 L58 -24 L68 -24", "none", 6, STEEL)
        c.r(62, -30, 24, 60, orange, 8)
    return dict(sleeve="#7a9ac0", pants=white, shoe="#8a5a34", hand="#c98a5e", head=head, body=body, off=tin, tool=roller)


def raccoons():
    gray, dark = "#a3abb8", "#444a58"

    def head(c, p):
        for x in (-26, 18):
            c.e(x, -30, 12, 13, gray)
            c.e(x, -29, 5, 6, dark, 0)
        c.e(0, 0, 40, 32, gray)
        c.d("M-14 -4 Q4 -20 20 -10 Q34 -20 40 -4 Q34 12 20 6 Q2 16 -14 -4 Z", dark, 0)
        c.e(26, 15, 18, 12, WHITE, 4)
        c.e(38, 9, 7, 6, INK, 0)
        eyes(c, p, 9, -4, 20, 7, brow="")
        c.d("M20 21 Q28 26 36 20", "none", 3)
        c.group("translate(-4 -4) rotate(-10)", lambda: beret(c, "#8a4f7a", -26))

    def body(c, p):
        c.e(0, -18, 40, 46, gray)
        c.e(8, -12, 26, 32, "#dfe3ea", 0)
        scarf(c, RED)

    def back(c):
        c.limb("M-24 10 Q-72 16 -66 -36", gray, 24)
        c.d("M-50 2 L-42 24 M-75 -4 L-52 -10 M-78 -24 L-54 -26", "none", 9, dark)

    def lid(c):
        c.e(0, 0, 31, 29, STEEL)
        c.e(0, 0, 21, 19, "#d6dee6", 3)
        for x, y, k in ((-11, -8, RED), (8, -11, GOLD), (12, 6, BLUE), (-6, 11, GREEN)):
            c.e(x, y, 6, 5, k, 0)
    return dict(sleeve=gray, pants=gray, shoe=dark, hand=dark, head=head, body=body, back=back, off=lid,
                tool=lambda c: tool(c, "#8a4f7a"))


def witches():
    violet, skin = "#6a429f", "#b5d68a"

    def head(c, p):
        c.d("M-10 -30 Q-58 -10 -46 48 Q-24 40 -14 18 Z", "#e8762c")
        face(c, p, skin=skin, nose=14, brow="#e8762c")
        c.e(34, 4, 3, 3, "#6f9a4a", 0)
        c.e(2, -24, 60, 12, violet)
        c.d("M-34 -26 Q-18 -62 -44 -88 Q0 -84 34 -26 Q0 -16 -34 -26 Z", violet)
        c.d("M-31 -32 Q0 -20 31 -32", "none", 9, GOLD)

    def body(c, p):
        coat(c, violet, "", w=29, hem=48, length=27)
        for x, y in ((-22, 8), (6, -8), (26, 18), (-6, 22)):
            c.star(x, y, 8, GOLD, 0)
        scarf(c, "#e8762c", False)

    def cauldron(c):
        c.e(0, 4, 29, 25, "#4a4654")
        c.e(0, -14, 26, 9, "#8ee05a")
        for x, y, r in ((-10, -26, 6), (6, -32, 8), (14, -20, 5)):
            c.e(x, y, r, r, "#8ee05a", 3)

    def broom(c):
        c.limb("M-30 0 L48 0", WOOD, 7)
        c.d("M46 -9 Q66 -22 88 -18 L84 -6 L92 0 L84 8 L88 18 Q66 22 46 9 Z", "#e0b04a")
        c.d("M84 -17 L92 0 L84 17 Q76 0 84 -17 Z", "#8ee05a", 3)
        c.r(42, -11, 10, 22, RED, 3, 4)
    return dict(size=.94, sleeve=violet, pants="#e8762c", shoe=INK, hand=skin, head=head, body=body, off=cauldron, tool=broom)


def racers():
    red, white = "#ee4a36", WHITE

    def head(c, p):
        c.e(0, 0, 43, 41, red)
        c.d("M-40 -14 Q-6 -34 30 -30", "none", 11, white)
        c.d("M-2 -20 Q30 -28 41 -8 L42 14 Q20 20 -4 14 Z", SKIN)
        eyes(c, p, 13, -3, 18, 7, brow="")
        c.d("M-6 -20 Q26 -44 46 -18 Q24 -24 -6 -20 Z", "#8fd3f0", 4)
        c.d("M6 22 Q24 28 38 20", "none", 6, white)

    def body(c, p):
        coat(c, red, "", w=31, hem=36, length=12)
        c.d("M4 -64 L4 12", "none", 9, white)
        for i in range(8):
            c.r(-32 + i * 8, -10 + i % 2 * 7, 8, 7, INK, 0, 0)
            c.r(-32 + i * 8, -3 - i % 2 * 7, 8, 7, white, 0, 0)
        c.e(20, -38, 11, 11, white, 4)
        c.d("M20 -44 L20 -32", "none", 4)

    def wheel(c):
        c.e(0, 0, 29, 29, "#33323f")
        c.e(0, 0, 16, 16, STEEL, 4)
        for i, k in enumerate((RED, GOLD, BLUE, GREEN)):
            a = i * math.pi / 2 + .6
            c.e(math.cos(a) * 9, math.sin(a) * 9, 5, 5, k, 0)

    def spray(c):
        for y, w in ((-8, 26), (2, 34), (11, 22)):
            c.d(f"M{-26 - w} {y} L-24 {y}", "none", 4, white)
        tool(c, red, "#33323f")
    return dict(sleeve=red, pants=red, shoe=white, hand="#33323f", head=head, body=body, off=wheel, tool=spray)


def slimes():
    goo, dark = "#76d86f", "#3f9a4a"

    def legs(c, p, hip):
        x = p["feet"][1][0]
        c.d(f"M{hip[0] - 50 - x * .3:g} {GROUND} Q{hip[0] - 48} {GROUND - 46} {hip[0]} {GROUND - 50} Q{hip[0] + 48} {GROUND - 46} {hip[0] + 50 + x * .3:g} {GROUND} Z", goo)

    def head(c, p):
        eyes(c, p, 2, -6, 24, 10, brow="")
        mouth(c, p, 18, 18)
        c.e(-20, -18, 6, 10, WHITE, 0, .7)
        beret(c, PINK, -30)

    def body(c, p):
        c.d("M-34 -96 Q-32 -142 4 -142 Q44 -142 42 -94 Q42 -60 50 -28 Q58 26 0 30 Q-58 26 -50 -28 Q-36 -60 -34 -96 Z", goo)
        for x, y, r in ((-18, -30, 8), (16, -12, 11), (-8, 4, 6), (24, -48, 6)):
            c.e(x, y, r, r, "#a8f09a", 3, 1, dark)
        for x, y, k in ((-28, -8, RED), (4, -34, BLUE), (30, 6, GOLD)):
            c.e(x, y, 7, 6, k, 0)
    return dict(sleeve=goo, arm_w=16, hand=goo, legs=legs, head=head, body=body, off=palette, tool=lambda c: tool(c, PINK))


def cowboys():
    tan, denim = "#c08a4a", "#4f6f9f"

    def head(c, p):
        face(c, p, skin="#eebb8c", nose=11, brow="#6f4426")
        c.d("M-30 14 Q0 26 40 12 L20 52 Q8 56 -4 46 Z", RED)
        for x, y in ((0, 26), (14, 34), (24, 24)):
            c.e(x, y, 3, 3, WHITE, 0)
        c.d("M-62 -26 Q-54 -14 0 -16 Q56 -14 66 -28 Q50 -30 34 -26 L-30 -26 Q-46 -26 -62 -26 Z", tan)
        c.d("M-30 -26 Q-34 -60 -16 -62 Q2 -52 20 -62 Q38 -60 34 -26 Q0 -18 -30 -26 Z", tan)
        c.d("M-30 -29 Q0 -20 34 -29", "none", 7, "#5f3f24")

    def body(c, p):
        coat(c, "#f0dcae", "", w=30, hem=34, length=8)
        c.d("M-30 -58 L-12 -64 L-14 8 L-34 4 Z", "#7a4f2a")
        c.d("M28 -58 L18 -62 L22 8 L34 4 Z", "#7a4f2a")
        c.star(-22, -34, 11, GOLD, 3)
        belt(c, "#5f3f24")
        c.r(-26, 0, 17, 26, "#5f3f24", 5)
        for x, k in ((-22, RED), (-13, BLUE)):
            c.e(x, -4, 4, 8, k, 3)

    def lasso(c):
        for r in (26, 17):
            c.e(0, 0, r, r * .9, "none", 11)
            c.e(0, 0, r, r * .9, "none", 5, 1, "#e0b878")
    return dict(sleeve="#f0dcae", pants=denim, shoe="#7a4f2a", hand="#eebb8c", head=head, body=body, off=lasso,
                tool=lambda c: tool(c, "#e8762c"))


def birds():
    teal, blue = "#2fa89a", "#2f7fb8"

    def head(c, p):
        for a, k in ((-34, GOLD), (-12, PINK), (10, GOLD)):
            c.group(f"translate(-4 -26) rotate({a})", lambda k=k: (c.d("M0 0 L0 -32", "none", 4), c.e(0, -36, 7, 8, k, 4)))
        c.e(0, 0, 33, 32, blue)
        c.e(14, -4, 17, 14, WHITE, 0)
        c.d("M26 -8 Q56 -4 60 14 Q42 14 26 12 Z", GOLD)
        if p.get("joy"):
            c.d("M28 14 L46 24 L24 20 Z", "#d98f2e", 4)
        eyes(c, p, 7, -6, 17, 7, brow="")

    def body(c, p):
        c.d("M-26 -66 Q0 -76 24 -66 Q46 -20 32 14 Q0 30 -34 14 Q-46 -20 -26 -66 Z", blue)
        c.d("M4 -56 Q32 -30 24 8 Q8 16 -4 8 Z", teal, 0)
        c.p([(16, -56), (0, -66), (0, -46)], RED, 4)
        c.p([(16, -56), (32, -66), (32, -46)], RED, 4)

    def back(c):
        for a, k in ((-100, PINK), (-82, GOLD), (-64, RED), (-46, GOLD), (-28, PINK)):
            c.group(f"translate(-16 0) rotate({a})", lambda k=k: (c.e(0, -46, 14, 34, teal), c.e(0, -62, 8, 10, k, 4), c.e(0, -62, 4, 5, INK, 0)))
    return dict(size=.9, sleeve=blue, pants="#e0a038", shoe="#e0a038", hand=teal, head=head, body=body, back=back, off=palette,
                tool=lambda c: tool(c, teal))


# One function per family, named like it.
SKINS = {f.__name__: f for f in (
    archers, balloons, bees, birds, builders, cacti, candy, cats, chess, circus, cowboys, dinos, dogs, garden, ghosts,
    monsters, mushrooms, ninjas, ocean, orchestra, pirates, raccoons, racers, skeletons, slimes, snow, soup, vikings,
    weather, witches)}


# --- the puppet ---------------------------------------------------------------

def frame(c, s, p):
    hip = (HIP[0], HIP[1] - p["up"] - s.get("rise", 0))
    if "legs" in s:
        s["legs"](c, p, hip)
    else:
        stick_legs(c, p, s["pants"], s["shoe"], hip)
    lean = p["lean"]
    w = s.get("arm_w", 14)

    def upper():
        if "back" in s:
            s["back"](c)
        s["body"](c, p)
        # The other arm holds something in front of the hip.
        c.limb("M-22 -48 Q-46 -36 -42 -14", s["sleeve"], w)
        c.group(f"translate(-46 -8) rotate({-lean * .6:g})", lambda: s["off"](c))
        c.e(-40, -8, 9, 9, s["hand"], 4)
        c.group(f"translate(4 -98) rotate({-lean * .3:g})", lambda: s["head"](c, p))
        # The painting arm, given as seen on screen.
        a = math.radians(p["arm"] - lean)
        sx, sy = 20, -46
        hx, hy = sx + 46 * math.cos(a), sy + 46 * math.sin(a)
        c.limb(f"M{sx} {sy} Q{(sx + hx) / 2 - 8 * math.sin(a):g} {(sy + hy) / 2 + 8 * math.cos(a):g} {hx:g} {hy:g}", s["sleeve"], w)
        c.group(f"translate({hx:g} {hy:g}) rotate({p['tool'] - lean:g})", lambda: s["tool"](c))
        c.e(hx, hy, 11, 11, s["hand"], 4)

    c.group(f"translate({hip[0]} {hip[1]}) rotate({lean})", upper)


def sheet(fam):
    s = SKINS[fam]()
    c = Pic(CELL_W * 3, CELL_H * 3)
    for i, p in enumerate(POSES):
        k = s.get("size", 1)
        x, y = i % 3 * CELL_W + HIP[0] * (1 - k), i // 3 * CELL_H + GROUND * (1 - k)
        c.group(f"translate({x:g} {y:g}) scale({k})", lambda: frame(c, s, p))
    c.save(f"workers/{fam}.svg")


if __name__ == "__main__":
    for name in sys.argv[1:] or SKINS:
        sheet(name)
