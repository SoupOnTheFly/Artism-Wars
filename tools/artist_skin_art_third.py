#!/usr/bin/env python3
"""Placeholder Artist skins of the 20 families of Dec 29 and the five of Dec 30, on the puppet of
artist_skin_art.py.

    python3 tools/artist_skin_art_third.py              # every sheet
    python3 tools/artist_skin_art_third.py ants egypt   # only these
"""
import math
import sys

import artist_skin_art as base
from artist_skin_art import BLUE, GREEN, PINK, RED, belt, beret, coat, eyes, face, mouth, mustache, palette, scarf, splashes, tool
from placeholder_art import GOLD, INK, SKIN, STEEL, WHITE, WOOD


def skin(col, head, trim="", hand=SKIN, pants="#4a4a5a", shoe=INK, extra=None, tip=RED, spots=True, sleeve="", **more):
    """The usual smock with splashes; `extra` draws on top of it."""
    def body(c, p):
        coat(c, col, trim, hem=40, length=20)
        if spots:
            splashes(c)
        if extra:
            extra(c)
    return dict(dict(sleeve=sleeve or col, pants=pants, shoe=shoe, hand=hand, head=head, body=body, off=palette,
                     tool=lambda c: tool(c, tip)), **more)


def hair(c, col):
    c.d("M-36 14 Q-46 -36 0 -40 Q38 -38 35 -12 Q14 -26 -10 -18 Q-20 -8 -22 14 Z", col)


def zombies():
    def head(c, p):
        face(c, p, skin="#8fb06a", brow="#4a5a3a")
        hair(c, "#4a3a2e")
        c.d("M-14 14 L2 20 M-10 11 L-13 20 M-3 13 L-6 23", "none", 3)
        beret(c, "#7a3a4a", -28)

    def holes(c):
        for x in (-30, -10, 10, 28):
            c.p([(x - 7, 26), (x, 10), (x + 7, 26)], "#4a5a3a", 0)
    return skin("#a8a08a", head, hand="#8fb06a", extra=holes, tip="#a8f05a", pants="#5a5a4a")


def vampires():
    def head(c, p):
        face(c, p, skin="#ece4f0")
        c.d("M-36 10 Q-46 -40 4 -42 Q40 -40 36 -12 L16 -22 L4 -6 L-8 -22 Q-22 -12 -22 12 Z", "#2a2230")
        c.p([(14, 22), (18, 33), (22, 22)], WHITE, 3)
        c.p([(27, 21), (31, 32), (34, 20)], WHITE, 3)

    def back(c):
        c.d("M-24 -64 L-58 34 L-34 28 L-16 40 L24 20 L20 -60 Z", "#b02a4a")

    def collar(c):
        c.p([(-28, -52), (-40, -88), (-8, -64)], "#b02a4a")
        c.p([(24, -54), (38, -84), (10, -64)], "#b02a4a")
    return skin("#33303a", head, hand="#ece4f0", back=back, extra=collar, tip="#d9203a", spots=False, pants="#22222c")


def appliances():
    def head(c, p):
        for x in (-22, 4):
            c.r(x, -52, 22, 26, "#c98a4a", 6, 4)
        c.r(-38, -34, 78, 68, "#d8e4ea", 12)
        c.d("M-34 -24 H36", "none", 5, STEEL)
        c.r(-34, 20, 70, 9, STEEL, 2, 0)
        eyes(c, p, 8, -4, 20, brow="")
        mouth(c, p, 18, 13)

    def knobs(c):
        c.e(18, -32, 7, 7, RED, 4)
        c.e(18, -12, 7, 7, GOLD, 4)

    def cord(c):
        c.d("M-24 0 Q-70 20 -66 -20 Q-64 -44 -84 -40", "none", 5)
    return skin("#a8c4d8", head, hand=STEEL, extra=knobs, back=cord, spots=False, tip="#ffd08a", sleeve=STEEL)


def games():
    def head(c, p):
        face(c, p)
        c.d("M-36 -8 Q-66 -50 -30 -46 Q-10 -70 4 -44 Q34 -66 44 -34 Q62 -26 38 -8 Q0 -24 -36 -8 Z", "#8a3ac0")
        c.d("M4 -44 Q34 -66 44 -34 Q62 -26 38 -8 Q20 -18 2 -18 Z", GOLD)
        c.e(-40, -44, 7, 7, WHITE, 4)
        c.e(52, -28, 7, 7, WHITE, 4)

    def suits(c):
        for x, y, k in ((-16, -20, RED), (12, -34, INK), (18, 2, RED), (-20, 10, INK)):
            c.p([(x, y - 10), (x + 8, y), (x, y + 10), (x - 8, y)], k, 0)

    def cards(c):
        for a in (-30, 0, 30):
            c.group(f"rotate({a})", lambda: (c.r(-12, -40, 25, 36, WHITE, 3, 4), c.p([(0, -30), (6, -22), (0, -14), (-6, -22)], RED, 0)))
    return skin(WHITE, head, "#8a3ac0", extra=suits, off=cards, spots=False, sleeve=GOLD, tip="#8a3ac0", pants="#8a3ac0")


def disco():
    def head(c, p):
        c.e(-6, -14, 56, 50, "#5a2f1a")
        face(c, p, skin="#c98a5a", brow="")
        c.d("M-34 -10 Q0 -40 36 -14 Q10 -24 -14 -16 Q-22 -8 -24 8 Z", "#5a2f1a", 0)
        c.r(0, -14, 20, 17, "#ff5ad0", 6, 4)
        c.r(22, -14, 18, 17, "#ff5ad0", 6, 4)
        mustache(c, "#5a2f1a", w=14)

    def star(c):
        c.p([(-6, -66), (26, -60), (16, -30)], "#c98a5a", 4)
        c.star(12, -40, 9)

    def ball(c):
        c.e(0, 4, 24, 24, "#d8e4f8")
        c.d("M-22 -4 H22 M-22 12 H22 M-8 -18 Q-14 4 -8 26 M8 -18 Q14 4 8 26", "none", 3, "#6a7ab0")
    return skin("#fdf4ff", head, "#ff5ad0", hand="#c98a5a", extra=star, off=ball, spots=False, tip="#ff5ad0", pants="#fdf4ff", shoe="#ff5ad0")


def pajamas():
    def head(c, p):
        face(c, dict(p, shut=True))
        c.d("M-37 -12 Q-30 -60 -76 -14 Q-60 -78 4 -52 Q34 -44 36 -14 Q0 -30 -37 -12 Z", "#5a6ad0")
        c.d("M-38 -13 Q0 -31 38 -14", "none", 13)
        c.d("M-38 -13 Q0 -31 38 -14", "none", 7, WHITE)
        c.e(-78, -10, 11, 11, WHITE, 4)

    def stripes(c):
        for x in (-26, -9, 9, 26):
            c.d(f"M{x * .7:g} -58 L{x * 1.2:g} 22", "none", 5, "#5a6ad0")

    def pillow(c):
        c.d("M-32 -22 Q0 -14 32 -22 Q24 0 32 22 Q0 14 -32 22 Q-24 0 -32 -22 Z", WHITE)
    return skin("#c8d4ff", head, extra=stripes, off=pillow, spots=False, tip="#ffe9a0", pants="#c8d4ff", shoe=PINK)


def turtles():
    green = "#8ac46a"

    def head(c, p):
        c.e(0, 2, 37, 32, green)
        c.e(28, 12, 17, 13, "#b0dc8a", 0)
        eyes(c, p, 8, -6, 20, brow="")
        mouth(c, p, 22, 16)
        beret(c, "#c8643a", -24)

    def back(c):
        c.d("M-6 -72 Q-76 -66 -70 -10 Q-64 26 -10 20 Z", "#4f7a4a")
        c.d("M-20 -58 L-44 -40 L-42 -12 L-18 2 M-44 -40 L-64 -36 M-42 -12 L-64 -4", "none", 4, "#8ab86a")
    return skin("#e8d8a0", head, "#4f7a4a", hand=green, back=back, pants=green, shoe="#6a9a4a", tip="#4a9ad8", sleeve=green)


def cavemen():
    def head(c, p):
        c.d("M-10 -46 Q-62 -44 -52 20 Q-40 46 -18 28 Z", "#5a3420")
        face(c, p, skin="#d89a6a", nose=13, brow="")
        c.d("M-12 14 Q-16 56 16 58 Q48 50 40 20 Q22 32 -12 14 Z", "#5a3420")
        c.d("M-38 -8 Q-40 -46 4 -46 Q44 -44 38 -16 Q10 -26 -38 -8 Z", "#5a3420")
        c.r(-2, -22, 40, 8, "#5a3420", 3, 0)
        c.limb("M-20 -50 L24 -58", WHITE, 7)

    def spots(c):
        for x, y in ((-20, -20), (4, -38), (20, -8), (-8, 6)):
            c.e(x, y, 8, 6, "#8a4a1e", 0)
        for x in (-28, -8, 12, 30):
            c.p([(x - 9, 16), (x, 34), (x + 9, 16)], "#e0943a", 4)
    return skin("#e0943a", head, hand="#d89a6a", extra=spots, spots=False, pants="#d89a6a", shoe="#d89a6a", sleeve="#d89a6a", tip="#c8482e")


def fireworks():
    def head(c, p):
        face(c, p, brow="")
        c.star(-2, -34, 40, "#ff8a2e", 5, 9)
        c.d("M-34 -8 Q0 -28 36 -12", "none", 13)
        c.d("M-34 -8 Q0 -28 36 -12", "none", 8, "#33447a")
        c.e(10, -20, 11, 10, "#9fe8ff", 4)
        c.e(30, -18, 9, 9, "#9fe8ff", 4)
        c.e(-10, 14, 7, 5, "#5a4a44", 0, .7)

    def back(c):
        for x, k in ((-44, RED), (-26, BLUE)):
            c.r(x - 9, -74, 18, 60, k, 3)
            c.p([(x - 12, -72), (x, -100), (x + 12, -72)], GOLD, 4)

    def spark(c):
        c.limb("M-26 0 L52 0", STEEL, 6)
        c.glow(66, 0, 34, GOLD)
        c.star(66, 0, 25, "#ffe36e", 4, 9)
    return skin("#33447a", head, GOLD, back=back, tool=spark, pants="#33447a")


def scientists():
    def head(c, p):
        for x, y, r in ((-36, -12, 18), (-26, -34, 18), (2, -44, 18), (30, -34, 14)):
            c.e(x, y, r, r, WHITE)
        face(c, p, brow="")
        c.e(9, -5, 14, 14, "#9ffff0", 4, .8)
        c.e(32, -5, 11, 13, "#9ffff0", 4, .8)
        eyes(c, p, 10, -5, 21, 5, brow="")

    def flask(c):
        c.d("M-7 -30 H7 V-12 L26 20 Q28 28 18 28 H-18 Q-28 28 -26 20 L-7 -12 Z", "#8ff05a")
        c.e(-4, 12, 5, 5, WHITE, 0, .8)
        c.e(8, 18, 4, 4, WHITE, 0, .8)
    return skin("#fdfdff", head, off=flask, tip="#4ad0c0", pants="#4a5a6a", extra=lambda c: c.d("M6 -62 V22", "none", 4))


def doctors():
    def head(c, p):
        face(c, p)
        c.d("M-4 8 Q18 2 40 8 L36 32 Q18 42 0 32 Z", "#a8f0ff", 4)
        c.r(-34, -46, 70, 26, WHITE, 8)
        c.r(4, -42, 7, 18, RED, 0, 0)
        c.r(-2, -36, 19, 7, RED, 0, 0)

    def scope(c):
        c.d("M-16 -62 Q-8 -20 10 -22 Q26 -24 24 -60", "none", 5, "#33447a")
        c.e(10, -20, 8, 8, STEEL, 4)
    return skin("#8fe0f0", head, WHITE, extra=scope, tip="#ff6a7a", pants="#8fe0f0", shoe=WHITE)


def safari():
    def head(c, p):
        face(c, p)
        mustache(c, "#8a5a34", w=22)
        c.d("M-34 -14 Q-32 -56 2 -56 Q36 -54 38 -16 Z", "#e8d8a8")
        c.e(2, -15, 54, 10, "#e8d8a8")
        c.d("M-32 -22 Q2 -32 37 -24", "none", 7, "#8a5a34")

    def straps(c):
        belt(c)
        c.r(-26, -44, 18, 17, "#a88a4a", 3, 4)
        c.r(8, -44, 18, 17, "#a88a4a", 3, 4)
    return skin("#c8b07a", head, extra=straps, pants="#a8905a", shoe="#6f4426", spots=False, tip=GREEN)


def ants():
    red = "#b8543a"

    def head(c, p):
        c.d("M-10 -26 Q-24 -60 -2 -72 M12 -28 Q14 -62 38 -64", "none", 6)
        c.e(-2, -72, 6, 6, red, 4)
        c.e(38, -64, 6, 6, red, 4)
        c.e(0, 0, 38, 33, red)
        eyes(c, p, 8, -6, 20, 8, brow="")
        mouth(c, p, 20, 14)
        beret(c, "#4a7ad0", -20)

    def back(c):
        c.e(-44, 4, 34, 26, red)
        c.d("M-50 -20 Q-60 4 -50 28 M-34 -20 Q-44 4 -34 28", "none", 5, "#7a2f1e")
        c.limb("M-14 -30 L-52 -40 L-62 -24", red, 7)
    return skin("#fdf3dc", head, hand=red, back=back, sleeve=red, pants=red, shoe="#7a2f1e", tip=GREEN, arm_w=9)


def space():
    def head(c, p):
        c.e(2, -2, 50, 48, WHITE)
        c.e(8, 0, 40, 36, "#33447a")
        face(c, p, r=30)
        c.e(8, 0, 40, 36, "#9fd8ff", 4, .28)
        c.d("M-14 -22 Q-2 -34 12 -34", "none", 5, WHITE)

    def panel(c):
        c.r(-6, -44, 34, 24, "#8a98a8", 4)
        for x, k in ((3, RED), (12, GOLD), (21, GREEN)):
            c.e(x, -32, 4, 4, k, 0)
        c.d("M-40 12 Q0 22 40 12", "none", 6, "#4a5ad8")
    return skin("#eceef8", head, extra=panel, back=lambda c: c.r(-52, -64, 36, 62, "#8a98a8", 8), hand="#4a5ad8", pants="#eceef8", shoe="#4a5ad8", spots=False, tip="#b48aff")


def sports():
    def head(c, p):
        face(c, p)
        hair(c, "#8a4a24")
        c.d("M-37 -8 Q0 -30 37 -14", "none", 15)
        c.d("M-37 -8 Q0 -30 37 -14", "none", 9, RED)

    def number(c):
        c.d("M4 -44 L14 -50 L14 -18", "none", 8, WHITE)
        c.d("M-40 14 Q0 24 40 14", "none", 7, WHITE)

    def ball(c):
        c.e(0, 2, 24, 24, "#e8843a")
        c.d("M-24 2 H24 M0 -22 V26 M-16 -16 Q-4 2 -16 20 M16 -16 Q4 2 16 20", "none", 3)
    return skin("#3a8ae0", head, extra=number, off=ball, spots=False, sleeve=SKIN, pants=SKIN, shoe=WHITE, tip=RED)


def movies():
    def head(c, p):
        face(c, p)
        c.r(0, -13, 20, 15, INK, 4, 0)
        c.r(22, -13, 17, 15, INK, 4, 0)
        c.d("M-24 -8 H36", "none", 4)
        beret(c, "#33303a", -24)
        c.p([(12, 34), (18, 50), (26, 34)], "#5a3420", 4)

    def clap(c):
        c.r(-28, -8, 56, 36, "#33303a", 3)
        c.p([(-28, -10), (24, -34), (29, -22), (-24, 2)], WHITE, 4)
        c.p([(-14, -16), (-4, -21), (0, -10), (-10, -5)], INK, 0)
        c.p([(6, -26), (16, -30), (20, -19), (10, -14)], INK, 0)
    return skin("#c8a45a", head, off=clap, extra=lambda c: scarf(c, RED), tip=GOLD, pants="#33303a")


def office():
    def head(c, p):
        face(c, p)
        hair(c, "#7a5a3a")
        c.e(9, -4, 12, 11, WHITE, 4, .5)
        c.e(30, -4, 10, 11, WHITE, 4, .5)
        c.limb("M-34 -16 L4 -26", GOLD, 5)

    def tie(c):
        c.p([(4, -60), (16, -60), (22, -18), (12, -6), (2, -18)], RED, 4)

    def paper(c):
        for k in (8, 4, 0):
            c.r(-20 + k, -26 - k, 42, 50, WHITE, 2, 4)
        c.d("M-12 -12 h24 M-12 0 h24 M-12 12 h16", "none", 4, "#8a9ab8")
    return skin("#d8e4f4", head, off=paper, extra=tie, tip=BLUE, pants="#4a5468")


def fastfood():
    def head(c, p):
        face(c, p)
        c.d("M-34 -14 Q-34 -46 4 -46 Q38 -44 36 -16 Z", RED)
        c.r(10, -22, 52, 10, RED, 5)
        c.star(6, -32, 11)

    def apron(c):
        c.d("M-16 -44 L26 -44 L34 20 Q4 28 -26 20 Z", WHITE, 4)
        splashes(c, ((-6, -10, RED), (16, 4, GOLD), (14, -28, RED)))

    def burger(c):
        c.r(-27, 8, 54, 14, "#e0a050", 6)
        c.r(-30, -2, 60, 11, "#6a3a20", 4, 4)
        c.r(-31, -9, 62, 8, GREEN, 3, 3)
        c.d("M-28 -9 Q-26 -38 0 -38 Q26 -38 28 -9 Z", "#e0a050")
    return skin(RED, head, off=burger, extra=apron, spots=False, tip="#d9203a", pants="#33303a")


def egypt():
    brown = "#c98a5a"

    def head(c, p):
        c.d("M-14 -44 L-52 40 L-18 44 L-6 0 Z", GOLD)
        c.d("M-22 -22 L-10 -14 M-30 0 L-12 4 M-40 22 L-14 26", "none", 7, "#3a6ac0")
        face(c, p, skin=brown)
        c.d("M-36 4 Q-40 -44 4 -46 Q42 -44 38 -14 Q0 -30 -36 4 Z", GOLD)
        c.d("M-16 -40 L-10 -20 M4 -45 L6 -24 M24 -40 L22 -21", "none", 6, "#3a6ac0")
        c.d("M4 2 Q18 8 44 0", "none", 3)
        c.p([(12, 34), (17, 58), (27, 33)], "#22181a", 4)

    def collar(c):
        c.d("M-30 -58 Q0 -28 30 -58 L26 -40 Q0 -12 -28 -40 Z", "#3a9ac0")
        c.d("M-28 -49 Q0 -20 28 -49", "none", 5, GOLD)
        belt(c, "#3a6ac0")
    return skin(WHITE, head, GOLD, hand=brown, extra=collar, spots=False, sleeve=brown, pants=brown, shoe=GOLD, tip="#3a6ac0")


def fruits():
    def head(c, p):
        for k in range(5):
            a = math.pi * (.2 + k * .15)
            c.p([(-10, -26), (math.cos(a) * 62, -14 - math.sin(a) * 56), (12, -26)], "#4f9a4a", 4)
        c.e(0, 0, 38, 36, "#f0b83a")
        c.d("M-28 -16 L-6 28 M-10 -30 L-24 22 M-34 6 L-14 -28", "none", 3, "#b87a2a")
        eyes(c, p, 9, -4, 19, brow="")
        mouth(c, p, 20, 16)

    def leaf(c):
        scarf(c, GREEN, False)

    def bowl(c):
        for x, y, k in ((-14, -14, RED), (4, -20, "#ff9a2e"), (18, -12, "#8a4ac0")):
            c.e(x, y, 13, 13, k, 4)
        c.d("M-32 -8 H32 Q28 24 0 24 Q-28 24 -32 -8 Z", "#5a9ad0")
    return skin("#fdf3dc", head, hand=WHITE, extra=leaf, off=bowl, tip="#d9203a", pants="#f0b83a", shoe=GREEN)


def firefighters():
    def head(c, p):
        face(c, p)
        mustache(c, "#a8502e")
        c.d("M-56 -10 Q-30 -26 40 -20 Q30 -8 0 -8 Q-34 -2 -56 -10 Z", RED)
        c.d("M-34 -16 Q-30 -58 2 -58 Q34 -56 36 -18 Q0 -28 -34 -16 Z", RED)
        c.r(6, -48, 22, 22, "#ffd04a", 6, 4)

    def bucket(c):
        c.p([(-24, -12), (24, -12), (17, 28), (-17, 28)], STEEL)
        c.e(0, -12, 24, 8, "#9ae0ff", 4)
    return skin("#3a3a4a", head, "#ffd04a", off=bucket, extra=lambda c: belt(c, "#ffd04a"), spots=False, tip="#5ab4f0", pants="#3a3a4a")


def detectives():
    def head(c, p):
        face(c, p)
        mustache(c, "#6a4a30")
        c.d("M-52 -14 Q0 -30 54 -12 Q40 -2 0 -12 Q-36 -10 -52 -14 Z", "#a8764a")
        c.d("M-34 -18 Q-28 -56 2 -54 Q32 -52 34 -16 Q0 -28 -34 -18 Z", "#c8905a")
        c.d("M-22 -30 H26 M-6 -52 V-22 M12 -52 V-22", "none", 3, "#8a5a34")

    def glass(c):
        c.limb("M0 26 L0 6", WOOD, 9)
        c.e(0, -12, 24, 24, "#cfeeff")
        c.d("M-12 -14 q4 -12 14 -12", "none", 5, WHITE)
    return skin("#a8875a", head, "#6a5238", off=glass, extra=lambda c: belt(c, "#6a4a30"), spots=False, pants="#5a4a3a")


def miners():
    def head(c, p):
        face(c, p)
        c.d("M-30 10 Q-34 48 4 52 Q36 46 34 12 Q16 26 -6 20 Z", "#a8502e")
        c.d("M-42 -14 Q-38 -56 0 -56 Q38 -56 42 -14 Q0 -28 -42 -14 Z", "#e8b43a")
        c.e(14, -40, 11, 11, "#fff4b0")

    def coal(c):
        c.p([(-26, 8), (-14, -20), (12, -24), (28, 2), (14, 22), (-14, 22)], "#3a3a44")
        c.d("M-14 -20 L0 0 L28 2 M0 0 L-14 22", "none", 3, "#6a6a78")
    return skin("#8a7a6a", head, "#e8b43a", off=coal, extra=belt, tip=INK, pants="#4a5a7a")


def knights():
    def head(c, p):
        c.e(0, 0, 38, 40, STEEL)
        c.r(-6, -14, 46, 13, INK, 4, 0)
        for x in (6, 24):
            c.e(x, -8, 4, 4, WHITE, 0)
        c.d("M10 10 V26 M20 10 V26 M30 8 V22", "none", 4)
        c.d("M-4 -38 Q-26 -74 -56 -44 Q-34 -46 -18 -26 Z", RED)

    def cross(c):
        c.r(-6, -44, 12, 54, RED, 2, 0)
        c.r(-24, -30, 48, 12, RED, 2, 0)

    def shield(c):
        c.d("M-26 -28 H26 V2 Q22 26 0 36 Q-22 26 -26 2 Z", "#c04a5a")
        for x, y, k in ((-10, -12, GOLD), (10, -12, BLUE), (0, 10, GREEN)):
            c.e(x, y, 7, 7, k, 0)
    return skin("#fdfaf0", head, "#c04a5a", hand=STEEL, extra=cross, off=shield, spots=False, sleeve=STEEL, pants=STEEL, shoe=STEEL)


def farm():
    def head(c, p):
        for d in (-1, 1):
            c.d(f"M{d * 14} -28 Q{d * 20} -66 {d * 50} -54 Q{d * 32} -48 {d * 30} -22 Z", "#a89878")
        c.d("M-34 -6 L-62 4 L-36 14 Z", "#f0ece4")
        face(c, p, skin="#f0ece4", nose=0, brow="")
        c.e(28, 10, 16, 13, "#e8d8d0", 4)
        c.d("M4 32 Q8 60 20 56 Q22 44 18 30 Z", "#d8d0c4")
        c.d("M-40 -26 Q0 -42 40 -26 L28 -34 Q20 -56 0 -54 Q-22 -54 -28 -34 Z", GOLD)

    def bib(c):
        c.r(-20, -30, 40, 46, "#4a6aa8", 4, 4)
        c.e(-14, -24, 4, 4, GOLD, 2)
        c.e(14, -24, 4, 4, GOLD, 2)
    return skin("#d9434a", head, hand="#f0ece4", extra=bib, spots=False, pants="#4a6aa8", shoe=WOOD)


def holy():
    def head(c, p):
        c.d("M-34 -12 Q-44 22 -26 26 L-20 -8 Z", "#8a5a34", 5)
        face(c, p)
        c.d("M-26 -56 a30 10 0 1 0 60 0 a30 10 0 1 0 -60 0 Z", "none", 11, INK)
        c.d("M-26 -56 a30 10 0 1 0 60 0 a30 10 0 1 0 -60 0 Z", "none", 6, GOLD)

    def cloud(c):
        for x, y, r in ((-16, 6, 17), (14, 6, 18), (0, -8, 20)):
            c.e(x, y, r, r, WHITE)
        for x, y, k in ((-14, 2, GOLD), (2, -10, BLUE), (15, 4, "#ffb0c0")):
            c.e(x, y, 6, 6, k, 0)
    return skin("#8a6a44", head, "#e8c860", off=cloud, extra=lambda c: belt(c, "#fdf3dc"), spots=False, tip=GOLD, pants="#6a5238", shoe=WOOD)


def electric():
    def head(c, p):
        face(c, p)
        for a in range(7):
            t = math.pi * (.1 + a * .13)
            c.p([(-math.cos(t) * 26 - 8, -20 - math.sin(t) * 8), (-math.cos(t) * 58, -22 - math.sin(t) * 46), (-math.cos(t) * 26 + 8, -20 - math.sin(t) * 8)], "#fff27a", 4)
        c.r(-34, -14, 72, 9, INK, 3, 0)
        c.e(8, -8, 12, 11, "#9fe8ff", 4)
        c.e(28, -8, 10, 10, "#9fe8ff", 4)

    def battery(c):
        c.r(-20, -16, 40, 46, "#e8a02e", 5)
        c.r(-8, -26, 16, 12, STEEL, 2)
        for x, y, k in ((-8, 2, RED), (8, 2, BLUE), (0, 18, WHITE)):
            c.e(x, y, 6, 6, k, 0)
    return skin("#33406a", head, "#ffd83a", off=battery, extra=lambda c: belt(c, "#ffd83a"), spots=False, tip="#fff27a", pants="#5a6a9a")


def dragons():
    def head(c, p):
        c.p([(-26, -24), (-46, -58), (-4, -36)], WHITE)
        face(c, p, skin="#e0522e", nose=0, brow="")
        c.e(28, 10, 20, 14, "#e0522e", 5)
        c.e(38, 5, 3, 3, INK, 0)
        beret(c, "#33406a", -30)

    def wings(c):
        c.d("M-26 -20 Q-70 -70 -92 -30 Q-70 -24 -66 4 Q-44 -4 -26 16 Z", "#a8402e")
    return skin("#fdf3dc", head, "#ffb43a", hand="#e0522e", extra=wings, tip="#ff8a3a", pants="#a8402e", shoe="#a8402e")


SKINS = {f.__name__: f for f in (
    zombies, vampires, appliances, games, disco, pajamas, turtles, cavemen, fireworks, scientists, doctors, safari, ants, space,
    sports, movies, office, fastfood, egypt, fruits, detectives, miners, knights, farm, firefighters, holy, electric, dragons)}
base.SKINS.update(SKINS)


if __name__ == "__main__":
    for name in sys.argv[1:] or SKINS:
        base.sheet(name)
