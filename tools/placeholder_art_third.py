#!/usr/bin/env python3
"""Placeholder art for the 20 families of Dec 29 and the five of Dec 30, on the bodies, hats and
hands of placeholder_art_more.py plus the ones below.

    python3 tools/placeholder_art_third.py               # every family
    python3 tools/placeholder_art_third.py ants egypt    # only these
"""
import math
import sys

import placeholder_art_more as more
from placeholder_art import GOLD, INK, SKIN, STEEL, WHITE, WOOD
from placeholder_art_more import DARK, RED, STONE, look, shade


# --- hats ---------------------------------------------------------------------

def h_afro(c, x, y, col):
    c.e(x - 2, y + 6, 44, 34, col)
    c.e(x + 8, y + 32, 27, 24, SKIN, 0)
    c.eye(x + 5, y + 30, 6)
    c.eye(x + 21, y + 30, 6)


def h_chef(c, x, y, col):
    for dx, dy in ((-17, -22), (17, -22), (0, -32)):
        c.e(x + dx, y + dy, 17, 16, col)
    c.r(x - 25, y - 16, 50, 22, col, 4)
    c.e(x, y - 22, 20, 9, col, 0)


def h_sleep(c, x, y, col):
    c.d(f"M{x - 28} {y + 8} Q{x - 20} {y - 36} {x - 58} {y + 18} Q{x - 40} {y - 52} {x + 8} {y - 26} Q{x + 26} {y - 14} {x + 28} {y + 8} Z", col)
    c.r(x - 31, y + 4, 62, 11, WHITE, 5, 4)
    c.e(x - 57, y + 20, 9, 9, WHITE, 4)


def h_nemes(c, x, y, col):
    c.d(f"M{x - 30} {y + 6} Q{x} {y - 26} {x + 30} {y + 6} L{x + 28} {y + 14} Q{x} {y - 2} {x - 14} {y + 14} L{x - 12} {y + 62} L{x - 46} {y + 62} Z", col)
    c.d(f"M{x - 32} {y + 18} L{x - 16} {y + 22} M{x - 36} {y + 34} L{x - 14} {y + 36} M{x - 41} {y + 50} L{x - 13} {y + 50}", "none", 5, "#3a6ac0")
    c.e(x + 6, y - 9, 6, 8, GOLD, 3)


def h_jackal(c, x, y, col):
    c.p([(x - 26, y + 6), (x - 26, y - 44), (x - 4, y - 8)], col)
    c.p([(x + 2, y - 8), (x + 16, y - 46), (x + 26, y + 4)], col)


def h_antenna(c, x, y, col):
    c.limb(f"M{x - 8} {y + 4} L{x - 18} {y - 26} M{x + 10} {y + 4} L{x + 24} {y - 26}", DARK, 4)
    c.e(x - 18, y - 28, 7, 7, col, 4)
    c.e(x + 24, y - 28, 7, 7, col, 4)


def h_leaf(c, x, y, col):
    c.limb(f"M{x} {y + 6} L{x + 3} {y - 12}", WOOD, 6)
    c.d(f"M{x + 2} {y - 8} Q{x + 14} {y - 34} {x + 40} {y - 22} Q{x + 26} {y - 2} {x + 2} {y - 8} Z", col)


def h_tuft(c, x, y, col):
    for k in range(5):
        a = math.pi * (.15 + k * .175)
        c.p([(x - 9, y + 6), (x + math.cos(a) * 40, y - math.sin(a) * 42), (x + 9, y + 6)], col, 4)


def h_ballhelm(c, x, y, col):
    c.d(f"M{x - 34} {y + 40} Q{x - 40} {y - 14} {x} {y - 14} Q{x + 34} {y - 12} {x + 32} {y + 14} L{x} {y + 16} L{x - 8} {y + 42} Z", col)
    c.d(f"M{x} {y + 34} L{x + 40} {y + 34} L{x + 40} {y + 16} M{x + 2} {y + 46} L{x + 38} {y + 44} L{x + 40} {y + 34}", "none", 5, WHITE)


def h_bulb(c, x, y, col):
    c.d(f"M{x} {y + 6} L{x} {y - 8}", "none", 5)
    c.glow(x, y - 20, 26, col)
    c.e(x, y - 20, 13, 14, col)


def h_fuse(c, x, y, col):
    c.d(f"M{x} {y + 6} Q{x - 4} {y - 12} {x + 14} {y - 16}", "none", 5, WHITE)
    c.star(x + 18, y - 18, 14, col, 3, 7)


def h_mirror(c, x, y, col):
    c.r(x - 26, y + 6, 58, 14, DARK, 5, 0)
    c.r(x + 2, y + 8, 14, 9, col, 3, 0)
    c.r(x + 20, y + 8, 12, 9, col, 3, 0)


def h_halo(c, x, y, col):
    c.d(f"M{x - 26} {y - 14} a26 9 0 1 0 52 0 a26 9 0 1 0 -52 0 Z", "none", 10, INK)
    c.d(f"M{x - 26} {y - 14} a26 9 0 1 0 52 0 a26 9 0 1 0 -52 0 Z", "none", 5, col)


# --- things in hands ------------------------------------------------------------

def w_pillow(c, x, y, s, col):
    c.group(f"translate({x + 6} {y - 26}) rotate(-20) scale({s})", lambda: c.d("M-32 -20 Q0 -12 32 -20 Q24 0 32 20 Q0 12 -32 20 Q-24 0 -32 -20 Z", col or WHITE))


def w_drum(c, x, y, s, col):
    c.r(x - 24, y - 4, 48 * s, 34 * s, col or RED, 5)
    c.e(x - 24 + 24 * s, y - 4, 24 * s, 9, WHITE)
    c.limb(f"M{x + 4} {y - 14} L{x + 26} {y - 40}", WOOD, 5)


def w_camera(c, x, y, s, col):
    c.r(x - 16, y - 34, 42 * s, 31 * s, col or DARK, 5)
    c.e(x + 6, y - 20, 11 * s, 11 * s, "#9fe8ff", 4)
    c.star(x + 30, y - 44, 15 * s, "#ffffd0", 3, 8)


def w_syringe(c, x, y, s, col):
    c.limb(f"M{x + 8} {y - 12} L{x + 40 * s} {y - 40 * s}", STEEL, 3)
    c.limb(f"M{x - 12} {y + 6} L{x + 18 * s} {y - 20 * s}", col or "#7fe8b0", 13)
    c.limb(f"M{x - 22} {y + 6} L{x - 8} {y + 18}", STEEL, 5)


def w_cards(c, x, y, s, col):
    for k, a in enumerate((-32, -4, 24)):
        def one(k=k):
            c.r(-11, -46, 23, 36, WHITE, 3, 4)
            c.p([(0, -38), (7, -28), (0, -18), (-7, -28)], RED if k % 2 == 0 else INK, 0)
        c.group(f"translate({x + 4} {y + 8}) rotate({a}) scale({s})", one)


def w_mic(c, x, y, s, col):
    c.limb(f"M{x - 6} {y + 8} L{x + 10 * s} {y - 24 * s}", DARK, 8)
    c.e(x + 13 * s, y - 32 * s, 12 * s, 13 * s, col or STEEL)


def w_case(c, x, y, s, col):
    c.d(f"M{x - 8} {y + 6} Q{x + 2} {y - 8} {x + 12} {y + 6}", "none", 5)
    c.r(x - 20, y + 5, 44 * s, 32 * s, col or "#7a4a26", 4)
    c.r(x - 2, y + 14, 9, 8, GOLD, 2, 3)


def w_torch(c, x, y, s, col):
    c.limb(f"M{x - 6} {y + 18} L{x + 10 * s} {y - 34 * s}", WOOD, 8)
    c.d(f"M{x} {y - 30 * s} Q{x - 10} {y - 54 * s} {x + 14 * s} {y - 78 * s} Q{x + 14 * s} {y - 60 * s} {x + 28 * s} {y - 52 * s} Q{x + 30 * s} {y - 34 * s} {x + 16 * s} {y - 28 * s} Z", col or "#ff9a2e")


def w_spear(c, x, y, s, col):
    c.limb(f"M{x - 12} {y + 48} L{x + 14 * s} {y - 56 * s}", WOOD, 6)
    c.p([(x + 6 * s, y - 52 * s), (x + 20 * s, y - 88 * s), (x + 24 * s, y - 50 * s)], col or STEEL, 4)


def w_paper(c, x, y, s, col):
    for k in (12, 6, 0):
        c.r(x - 12 + k, y - 34 - k, 30 * s, 38 * s, col or WHITE, 2, 3)
    c.d(f"M{x - 6} {y - 24} h18 M{x - 6} {y - 16} h18 M{x - 6} {y - 8} h12", "none", 3, "#8a9ab8")


def w_bottle(c, x, y, s, col):
    c.r(x - 8, y - 34 * s, 24 * s, 42 * s, col or RED, 6)
    c.p([(x - 2, y - 34 * s), (x + 4 * s, y - 54 * s), (x + 12 * s, y - 34 * s)], WHITE, 4)


def w_popcorn(c, x, y, s, col):
    for dx, dy in ((-6, -28), (8, -32), (20, -27), (2, -38), (14, -39)):
        c.e(x + dx, y + dy, 8, 7, "#fff0b0", 3)
    c.p([(x - 16, y - 26), (x + 30, y - 26), (x + 22, y + 10), (x - 8, y + 10)], col or RED, 4)
    c.p([(x + 2, y - 26), (x + 12, y - 26), (x + 10, y + 10), (x + 4, y + 10)], WHITE, 0)


def w_plug(c, x, y, s, col):
    c.d(f"M{x - 6} {y + 4} Q{x - 40} {y + 50} {x - 70} {y + 56}", "none", 5)
    c.r(x - 6, y - 18, 24 * s, 24 * s, col or DARK, 5)
    c.d(f"M{x + 18 * s} {y - 12} h13 M{x + 18 * s} {y} h13", "none", 5, GOLD)


def w_magnifier(c, x, y, s, col):
    """A magnifying glass."""
    c.limb(f"M{x - 4} {y + 12} L{x + 14} {y - 16 * s}", WOOD, 8)
    c.e(x + 22, y - 32 * s, 20 * s, 20 * s, "#cfeeff", 6)
    c.d(f"M{x + 12} {y - 34 * s} q4 -10 12 -10", "none", 4, WHITE)


def w_hose(c, x, y, s, col):
    """A fire hose with a brass nozzle and a splash."""
    c.limb(f"M{x - 34} {y + 30} Q{x - 6} {y + 34} {x} {y}", col, 9)
    c.limb(f"M{x} {y} L{x + 24} {y - 12 * s}", "#ffd04a", 10)
    c.e(x + 38, y - 20 * s, 9, 9, "#9ae0ff", 4)
    c.e(x + 54, y - 14 * s, 6, 6, "#9ae0ff", 3)


def w_pickaxe(c, x, y, s, col):
    c.limb(f"M{x - 8} {y + 18} L{x + 16} {y - 46 * s}", WOOD, 8)
    c.d(f"M{x - 18} {y - 38 * s} Q{x + 14} {y - 66 * s} {x + 46} {y - 26 * s} Q{x + 16} {y - 48 * s} {x - 18} {y - 38 * s} Z", col or STEEL, 4)


def w_disc(c, x, y, s, col):
    c.e(x + 12, y - 12, 24 * s, 24 * s, INK)
    c.e(x + 12, y - 12, 16 * s, 16 * s, "none", 2, 1, STONE)
    c.e(x + 12, y - 12, 8 * s, 8 * s, col or "#ff5ad0", 3)


def w_cane(c, x, y, s, col):
    c.d(f"M{x} {y + 58} L{x + 4} {y - 24 * s} Q{x + 6} {y - 44 * s} {x + 22} {y - 34 * s}", "none", 12)
    c.d(f"M{x} {y + 58} L{x + 4} {y - 24 * s} Q{x + 6} {y - 44 * s} {x + 22} {y - 34 * s}", "none", 6, col or WOOD)


def w_banana(c, x, y, s, col):
    c.d(f"M{x - 4} {y + 4} Q{x + 34 * s} {y - 4} {x + 30 * s} {y - 48 * s} Q{x + 12 * s} {y - 16 * s} {x - 8} {y - 12} Z", col or "#ffe04a")


def w_burger(c, x, y, s, col):
    c.r(x - 12, y - 8, 46 * s, 12 * s, "#e0a050", 5, 4)
    c.r(x - 15, y - 15, 52 * s, 9, "#6a3a20", 3, 3)
    c.d(f"M{x - 12} {y - 15} Q{x + 11 * s} {y - 46 * s} {x - 12 + 46 * s} {y - 15} Z", "#e0a050", 4)


# --- bodies ---------------------------------------------------------------------

def _legs(c, xs, col, top=150):
    for x in xs:
        c.limb(f"M{x} {top} L{x} 179 L{x + 11} 180", col, 10)


def _face(c, x, y, lv, gap=20, s=8):
    c.eye(x, y, s, lv > 2)
    c.eye(x + gap, y, s, lv > 2)
    c.d(f"M{x} {y + 17} Q{x + gap / 2} {y + (22 if lv < 3 else 11)} {x + gap} {y + 16}", "none", 5)


def b_box(c, lv, col, o):
    """A thing with corners: `kind` draws its front."""
    w = o.get("w", 40) + lv * 3
    h = o.get("h", 96) + lv * 9
    y = 170 - h
    _legs(c, (96 - w * .5, 96 + w * .5), o.get("legs", DARK))
    c.r(96 - w, y, 2 * w, h, col, o.get("rad", 9))
    kind = o.get("kind", "")
    fy = y + h * .3
    if kind == "fridge":
        c.d(f"M{96 - w + 4} {y + h * .56} H{96 + w - 4}", "none", 5)
        c.limb(f"M{96 - w + 13} {y + h * .64} V{y + h * .84}", STEEL, 5)
        if lv > 3:
            c.d(f"M96 {y + h * .56} V{y + h - 4}", "none", 5)
    elif kind == "washer":
        c.e(96, y + h * .68, w * .58, h * .24, "#9fe0ff", 6)
        c.d(f"M{96 - w * .4} {y + h * .7} q8 -9 16 0 q8 9 16 0 q8 -9 14 0", "none", 5, WHITE)
        fy = y + h * .2
    elif kind == "stove":
        c.r(96 - w * .7, y + h * .58, w * 1.4, h * .32, INK, 5, 0)
        c.d(f"M{96 - w * .5} {y + h * .86} l10 -22 l10 14 l10 -20 l12 28 Z", "#ff9a2e", 0)
    elif kind == "speaker":
        c.e(96, y + h * .7, w * .62, h * .22, INK, 5)
        c.e(96, y + h * .7, w * .25, h * .09, STONE, 3)
    elif kind == "lines":     # drawers, a pile of paper, bricks
        for k in range(1, 3 + lv // 2):
            z = y + h * .45 + k * h * .5 / (3 + lv // 2)
            c.d(f"M{96 - w + 4} {z} H{96 + w - 4} M{90} {z - 8} h14", "none", 4)
    elif kind == "dots":      # a domino
        c.d(f"M{96 - w + 4} {y + h * .56} H{96 + w - 4}", "none", 5)
        for dx, dy in ((-.45, .68), (.45, .68), (0, .78), (-.45, .88), (.45, .88))[:2 + lv]:
            c.e(96 + dx * w, y + h * dy, 6, 6, INK, 0)
    elif kind == "cross":
        c.r(96 - 7, y + h * .58, 14, 34, RED, 0, 0)
        c.r(96 - 17, y + h * .58 + 10, 34, 14, RED, 0, 0)
    elif kind == "slots":     # a toaster
        for dx in (-.5, .15):
            c.r(96 + dx * w, y - 14, w * .5, 22, "#c98a4a", 5, 4)
        c.r(96 - w, y, 2 * w, 13, shade(col, .8), 5, 4)
    elif kind == "grid":
        c.r(96 - w * .8, y + h * .5, w * 1.1, h * .38, INK, 4, 0)
        for k in range(3):
            c.e(96 + w * .62, y + h * (.56 + k * .13), 4, 4, GOLD, 2)
    elif kind == "pages":
        c.r(96 - w + 7, y + h * .55, 2 * w - 14, h * .3, WHITE, 2, 3)
        c.star(96, y + h * .7, 14, RED)
    _face(c, 96, fy, lv)
    c.limb(f"M{96 + w - 6} {y + h * .5} L{min(96 + w + 14, 162)} 116", o.get("legs", DARK), 9)
    return (96, y + 2), (min(96 + w + 16, 164), 116)


def b_ball(c, lv, col, o):
    """Round things: planets, fruit, a mirror ball."""
    r = o.get("r", 36) + lv * 6
    cy = 170 - r
    if o.get("legs") != "none":
        _legs(c, (84, 108), o.get("legs", DARK), 154)
    if o.get("spikes"):
        for k in range(16):
            a = k * math.tau / 16
            c.p([(96 + math.cos(a + .17) * r, cy + math.sin(a + .17) * r), (96 + math.cos(a) * (r + 13), cy + math.sin(a) * (r + 13)),
                 (96 + math.cos(a - .17) * r, cy + math.sin(a - .17) * r)], o["spikes"], 4)
    if o.get("glow"):
        c.glow(96, cy, r + 26, o["glow"])
    c.e(96, cy, r * o.get("wide", 1), r, col, 6)
    if o.get("grid"):
        for k in (-.5, 0, .5):
            c.d(f"M{96 - r * .85} {cy + k * r} H{96 + r * .85}", "none", 3, o["grid"])
            c.d(f"M{96 + k * r} {cy - r * .85} Q{96 + k * r * 1.5} {cy} {96 + k * r} {cy + r * .85}", "none", 3, o["grid"])
    if o.get("bands"):
        for k in (-.6, -.2, .2, .6):
            c.d(f"M{96 + k * r} {cy - r * .75} Q{96 + k * r * 1.6} {cy} {96 + k * r} {cy + r * .75}", "none", 7, o["bands"])
    if o.get("cross"):
        c.d("".join(f"M{96 + k * r * .3 - 26} {cy - 26 + abs(k) * 4} l52 52 M{96 + k * r * .3 + 26} {cy - 26 + abs(k) * 4} l-52 52" for k in (-1, 0, 1)), "none", 3, o["cross"])
    if o.get("spots"):
        for dx, dy, q in ((-.55, -.2, .16), (-.2, .55, .2), (.5, .5, .13), (-.1, -.65, .12)):
            c.e(96 + dx * r, cy + dy * r, q * r, q * r, o["spots"], 3)
    if o.get("ring"):
        c.d(f"M{96 - r * .95} {cy - 4} Q{96 - r * 2} {cy + r * .7} 96 {cy + r * .5} Q{96 + r * 2} {cy + r * .1} {96 + r * .95} {cy - r * .3}", "none", 15)
        c.d(f"M{96 - r * .95} {cy - 4} Q{96 - r * 2} {cy + r * .7} 96 {cy + r * .5} Q{96 + r * 2} {cy + r * .1} {96 + r * .95} {cy - r * .3}", "none", 8, o["ring"])
    _face(c, 100, cy - 6, lv)
    c.limb(f"M{96 + r * .8} {cy + r * .4} L{96 + r + 10} {cy + r * .4 - 4}", o.get("legs", DARK) if o.get("legs") != "none" else col, 9)
    return (96, cy - r + 4), (min(96 + r + 12, 160), cy + r * .4 - 4)


def b_star(c, lv, col, o):
    r = 50 + lv * 7
    c.glow(96, 104, r + 24, col)
    if o.get("tail"):
        c.p([(60, 86), (4, 40), (50, 120), (8, 130), (70, 132)], "#ffb43a", 4)
    c.star(96, 106, r, col, 6, o.get("n", 5))
    _face(c, 90, 102, lv, 18, 7)
    return (96, 106 - r * .7), (140, 116)


def b_bat(c, lv, col, o):
    s = .72 + lv * .08
    for d in (-1, 1):
        c.d(f"M96 {96 - 8 * s} Q{96 + d * 50 * s} {96 - 74 * s} {96 + d * 98 * s} {96 - 34 * s} Q{96 + d * 76 * s} {96 - 10 * s} {96 + d * 78 * s} {96 + 26 * s} Q{96 + d * 56 * s} {96 + 4 * s} {96 + d * 46 * s} {96 + 32 * s} Q{96 + d * 28 * s} {96 + 10 * s} 96 {96 + 28 * s} Z", shade(col, .75))
    c.p([(96 - 24 * s, 92 - 16 * s), (96 - 24 * s, 92 - 60 * s), (96 - 2 * s, 92 - 28 * s)], col)
    c.p([(96 + 4 * s, 92 - 28 * s), (96 + 26 * s, 92 - 60 * s), (96 + 26 * s, 92 - 14 * s)], col)
    c.e(96, 98, 31 * s, 33 * s, col)
    c.eye(98, 92, 7, True)
    c.eye(114, 92, 7, True)
    c.p([(98, 108), (102, 121), (106, 108)], WHITE, 3)
    c.p([(110, 108), (114, 121), (118, 107)], WHITE, 3)
    return (96, 98 - 30 * s), (130, 116)


def b_coffin(c, lv, col, o):
    s = .82 + lv * .06
    _legs(c, (82, 110), o.get("legs", DARK), 156)
    c.p([(96 - 28 * s, 168 - 146 * s), (96 + 28 * s, 168 - 146 * s), (96 + 48 * s, 168 - 104 * s), (96 + 28 * s, 168), (96 - 28 * s, 168), (96 - 48 * s, 168 - 104 * s)], col, 6)
    if o.get("bands"):
        for k in range(4):
            c.d(f"M{96 - 34 * s} {168 - (18 + k * 17) * s} H{96 + 34 * s}", "none", 6, GOLD if k % 2 else o["bands"])
    else:
        c.r(92, 168 - 62 * s, 9, 42, GOLD, 0, 3)
        c.r(82, 168 - 50 * s, 29, 9, GOLD, 0, 3)
    _face(c, 90, 168 - 108 * s, lv, 20, 7)
    c.limb("M132 104 L150 116", o.get("legs", DARK), 9)
    return (96, 168 - 146 * s + 2), (152, 116)


def b_ant(c, lv, col, o):
    """An insect on six legs: `horn` makes it a beetle, `wings` a queen."""
    s = .74 + lv * .08
    for x in (66, 88, 110):
        c.d(f"M{x} 138 L{x - 12} 156 L{x - 18} 180 M{x + 8} 138 L{x + 20} 156 L{x + 24} 180", "none", 7, shade(col, .6))
    if o.get("wings"):
        c.d("M88 112 Q40 20 14 60 Q14 96 80 122 Z", "#d8f1ff", 4, op=.85)
    if o.get("shell"):
        c.d(f"M{84 - 60 * s} 146 Q{84 - 56 * s} {146 - 92 * s} 84 {146 - 90 * s} Q{84 + 50 * s} {146 - 86 * s} {84 + 48 * s} 146 Z", o["shell"])
        c.d(f"M84 {146 - 88 * s} L78 144", "none", 5)
    else:
        c.e(52, 122, 36 * s, 30 * s, col)
        if o.get("stripes"):
            c.d(f"M42 {122 - 26 * s} Q32 122 42 {122 + 26 * s} M60 {122 - 28 * s} Q50 122 60 {122 + 28 * s}", "none", 7, o["stripes"])
        c.e(94, 126, 21 * s, 18 * s, col)
    hx, hy = 132, 118 - 8 * s
    c.e(hx, hy, 27 * s, 25 * s, col)
    c.eye(hx + 4, hy - 4, 6, lv > 1)
    c.eye(hx + 19 * s, hy - 4, 6, lv > 1)
    if o.get("horn"):
        c.d(f"M{hx + 4} {hy - 20 * s} Q{hx + 10} {hy - 74 * s} {hx + 46 * s} {hy - 72 * s} Q{hx + 24} {hy - 50 * s} {hx + 22 * s} {hy - 16 * s} Z", o["horn"])
    else:
        c.d(f"M{hx + 2} {hy - 22 * s} Q{hx + 4} {hy - 50 * s} {hx + 24} {hy - 52 * s} M{hx - 8} {hy - 22 * s} Q{hx - 14} {hy - 48 * s} {hx + 2} {hy - 58 * s}", "none", 5)
    c.d(f"M{hx + 18 * s} {hy + 12 * s} Q{hx + 46 * s} {hy + 14 * s} {hx + 36 * s} {hy + 30 * s} L{hx + 14 * s} {hy + 20 * s} Z", o.get("jaw", shade(col, .6)), 4)
    return (hx - 2, hy - 23 * s), (150, 128)


def b_burger(c, lv, col, o):
    n = o.get("n", 1)
    w = 46 + lv * 5
    _legs(c, (80, 114), DARK)
    y = 156
    c.r(96 - w, y - 16, 2 * w, 22, col, 10)
    for k in range(n):
        y -= 34 if k == 0 else 26
        c.r(96 - w - 3, y, 2 * w + 6, 18, "#6a3a20", 8)
        c.p([(96 - w, y), (96 + w, y), (96 + w * .5, y + 13), (96 + w * .1, y)], "#ffd04a", 3)
    c.d(f"M{96 - w - 6} {y} q10 -12 20 0 q10 12 20 0" + " q10 -12 20 0 q10 12 20 0" * (1 + lv // 3), "none", 9, "#7fc45a")
    c.d(f"M{96 - w} {y - 6} Q{96 - w} {y - 62} 96 {y - 62} Q{96 + w} {y - 62} {96 + w} {y - 6} Z", col)
    for dx, dy in ((-24, -44), (-4, -52), (20, -48), (-34, -28)):
        c.e(96 + dx, y + dy, 5, 3, "#fff0d0", 0)
    _face(c, 100, y - 28, lv)
    c.limb(f"M{96 + w - 4} 130 L{96 + w + 10} 122", DARK, 9)
    return (96, y - 60), (min(96 + w + 12, 162), 122)


def b_tube(c, lv, col, o):
    """A rocket, a candle, a cardboard tube."""
    w = o.get("w", 23) + lv * 2
    h = o.get("h", 88) + lv * 8
    y = 168 - h
    if o.get("fly"):
        c.d(f"M{96 - w * .8} 160 Q{96 - w} 176 {96} 190 Q{96 + w} 176 {96 + w * .8} 160 Z", "#ffb43a", 4)
    else:
        _legs(c, (86, 106), DARK, 158)
    if o.get("cone"):
        c.p([(96 - w, 168), (96 - w - 22, 172), (96 - w, 128)], o["cone"])
        c.p([(96 + w, 168), (96 + w + 22, 172), (96 + w, 128)], o["cone"])
    c.r(96 - w, y, 2 * w, h, col, 6)
    if o.get("stripes"):
        for k in range(3):
            z = y + h * (.62 + k * .13)
            c.p([(96 - w + 3, z), (96 + w - 3, z - 10), (96 + w - 3, z), (96 - w + 3, z + 10)], o["stripes"], 0)
    if o.get("cone"):
        c.p([(96 - w - 6, y + 4), (96, y - 34), (96 + w + 6, y + 4)], o["cone"])
    _face(c, 94, y + h * .3, lv, 16, 7)
    c.limb(f"M{96 + w - 4} 116 L{96 + w + 26} 118", o.get("arm", DARK), 8)
    return (96, y - (30 if o.get("cone") else 0) + 2), (96 + w + 28, 118)


def b_pillow(c, lv, col, o):
    w, h = 44 + lv * 6, 40 + lv * 7
    y = 166 - h
    _legs(c, (82, 110), "#7f8ad8", 150)
    c.d(f"M{96 - w - 10} {y - h - 6} Q96 {y - h + 12} {96 + w + 10} {y - h - 6} Q{96 + w - 4} {y} {96 + w + 10} {y + h} Q96 {y + h - 10} {96 - w - 10} {y + h} Q{96 - w + 4} {y} {96 - w - 10} {y - h - 6} Z", col, 6)
    if o.get("stripes"):
        c.d("".join(f"M{96 + k * w * .5} {y - h + 8} V{y + h - 10}" for k in (-1.4, -.7, 1.4)), "none", 6, o["stripes"])
    _face(c, 96, y - 6, lv)
    c.limb(f"M{96 + w} {y + 12} L{min(96 + w + 14, 160)} 118", col, 10)
    return (96, y - h + 8), (min(96 + w + 16, 162), 118)


def b_banana(c, lv, col, o):
    s = .8 + lv * .07
    _legs(c, (84, 106), "#7a5a2a", 156)
    c.d(f"M{96 - 22 * s} {168 - 142 * s} Q{96 + 60 * s} {168 - 90 * s} {96 + 22 * s} 166 Q96 176 {96 - 18 * s} 164 Q{96 + 14 * s} {168 - 80 * s} {96 - 34 * s} {168 - 134 * s} Z", col, 6)
    c.p([(96 - 36 * s, 168 - 134 * s), (96 - 36 * s, 168 - 150 * s), (96 - 20 * s, 168 - 148 * s), (96 - 18 * s, 168 - 138 * s)], "#7a5a2a", 4)
    _face(c, 102, 168 - 84 * s, lv, 16, 7)
    c.limb("M126 116 L146 118", col, 9)
    return (90, 168 - 140 * s), (150, 118)


def b_big(c, lv, col, o):
    """A heavy animal on four legs: hippo, rhino, elephant, bear."""
    s = .8 + lv * .06
    c.group(f"translate({96 * (1 - s):.1f} {182 * (1 - s):.1f}) scale({s})", lambda: _big(c, lv, col, o))
    return (138, 182 - 122 * s), (164, 104)


def _big(c, lv, col, o):
    for x in (44, 68, 104, 126):
        c.limb(f"M{x} 140 L{x} 178", shade(col, .85), 19)
    c.d("M22 100 Q8 108 14 128", "none", 6)
    c.e(82, 112, 64, 42, col, 6)
    if o.get("fur"):
        for k in range(6):
            c.p([(32 + k * 19, 140), (42 + k * 19, 166), (52 + k * 19, 138)], o["fur"], 4)
        c.e(82, 104, 60, 36, o["fur"], 0)
    c.e(140, 86, 34, 32, col, 6)
    if o.get("trunk"):
        c.limb("M164 90 Q184 104 176 142", col, 15)
        c.e(116, 86, 21, 29, shade(col, .88))
        c.d("M152 112 Q172 130 188 112 Q170 116 162 104 Z", WHITE, 4)
    elif o.get("horn"):
        c.p([(160, 78), (186, 42), (176, 88)], WHITE, 4)
        c.p([(144, 58), (154, 40), (158, 62)], WHITE, 4)
        c.e(166, 100, 18, 15, col, 4)
    else:
        c.e(162, 98, 23, 18, shade(col, 1.25), 4)
        c.e(170, 92, 3, 3, INK, 0)
        if o.get("tusks"):
            c.d("M156 106 Q156 84 168 78 M174 106 Q180 88 184 84", "none", 6, WHITE)
        c.e(118, 60, 10, 10, col, 4)
        c.e(148, 54, 10, 10, col, 4)
    c.eye(140, 80, 7, True)
    if o.get("rider"):
        c.group("translate(30 -42) scale(.56)", lambda: more.BODIES["person"](c, lv, o["rider"], {}))


def b_dragon(c, lv, col, o):
    """A dragon on two legs, or in the air with `fly`; `belly` and `spikes` are colors."""
    s = .74 + lv * .07
    belly, spikes = o.get("belly", "#ffe0a0"), o.get("spikes", GOLD)

    def draw():
        wing = shade(col, .75)
        if o.get("fly") or lv > 1:
            c.d("M80 104 Q40 10 -6 34 Q10 52 6 76 Q26 70 30 92 Q50 88 56 116 Z", wing)
        if o.get("fly"):
            c.d("M100 100 Q120 20 176 26 Q160 46 168 68 Q148 66 142 88 Q128 84 118 112 Z", wing)
            c.d("M72 134 Q24 150 6 116", "none", 13, col)
        else:
            c.d("M66 150 Q14 176 10 128", "none", 20)
            c.d("M66 150 Q14 176 10 128", "none", 11, col)
            for x in (78, 108):
                c.limb(f"M{x} 150 L{x} 178 L{x + 14} 180", col, 13)
        c.p([(0, 128), (10, 108), (22, 130)], spikes, 4)
        c.e(92, 122, 32, 38, col, 6)
        c.e(102, 126, 18, 28, belly, 0)
        for k in range(3):
            c.p([(64 + k * 2, 88 + k * 16), (46 + k * 2, 90 + k * 18), (62, 104 + k * 16)], spikes, 4)
        c.p([(84, 46), (66, 12), (102, 38)], WHITE, 4)
        c.e(104, 64, 31, 28, col, 6)
        c.e(134, 74, 23, 16, col, 6)
        c.e(146, 67, 3, 3, INK, 0)
        c.d("M122 82 Q138 90 154 80", "none", 4)
        c.eye(108, 56, 8, lv > 2)
        c.eye(124, 56, 7, lv > 2)
        c.limb("M112 114 L142 116", col, 10)
    c.group(f"translate({96 * (1 - s):.1f} {182 * (1 - s):.1f}) scale({s})", draw)
    return (96 * (1 - s) + 102 * s, 182 * (1 - s) + 38 * s), (96 * (1 - s) + 146 * s, 182 * (1 - s) + 116 * s)


# --- what siege pieces carry ------------------------------------------------------

def l_pyramid(c, lv, col, o):
    w, h = 54 + lv * 4, 78 + lv * 9
    c.p([(92 - w, 134), (92, 134 - h), (92 + w, 134)], col, 6)
    for k in range(1, 4):
        t = k / 4
        c.d(f"M{92 - w * t + 6} {134 - h * (1 - t)} H{92 + w * t - 6}", "none", 4, shade(col, .7))
    c.p([(92 - w * .24, 134 - h * .76), (92, 134 - h), (92 + w * .24, 134 - h * .76)], GOLD, 4)


def l_ufo(c, lv, col, o):
    w = 62 + lv * 6
    c.e(92, 84, w * .5, 34, "#bfeaff", 5, .85)
    c.e(92, 84, 13, 16, "#8ff05a", 4)
    c.eye(88, 82, 5)
    c.eye(98, 82, 5)
    c.e(92, 104, w, 22, col, 6)
    for k in range(5):
        c.e(92 + (k - 2) * w * .36, 108, 7, 7, GOLD, 3)


def l_rocket(c, lv, col, o):
    h = 80 + lv * 8
    c.p([(62, 134), (44, 142), (62, 96)], RED)
    c.p([(122, 134), (140, 142), (122, 96)], RED)
    c.d(f"M62 134 V{152 - h} Q66 {112 - h} 92 {100 - h * .7} Q118 {112 - h} 122 {152 - h} V134 Z", col, 6)
    c.e(92, 154 - h * .8, 14, 14, "#9fe8ff")


def l_truck(c, lv, col, o):
    c.r(30, 134 - 70 - lv * 4, 92, 70 + lv * 4, col, 6)
    c.p([(120, 134), (120, 80), (150, 80), (170, 108), (170, 134)], shade(col, .85))
    c.p([(128, 88), (146, 88), (158, 108), (128, 108)], "#bfeaff", 4)
    kind = o.get("kind", "")
    if kind == "cross":
        c.r(69, 76, 13, 40, RED, 0, 0)
        c.r(56, 89, 40, 13, RED, 0, 0)
        c.r(128, 70, 16, 10, "#4a8aff", 3, 4)
    elif kind == "shop":
        c.r(42, 82, 68, 30, "#fff0c0", 3, 4)
        for k in range(4):
            c.r(36 + k * 20, 70 - lv * 2, 20, 16, WHITE if k % 2 else RED, 3, 4)
    elif kind == "party":
        for k, x in enumerate((36, 62, 88)):
            c.r(x, 82, 20, 24, ("#ff5ad0", "#5cd8ff", GOLD)[k], 3, 4)
        c.e(76, 56, 14, 14, "#e8f0ff", 4)
    elif kind == "dark":
        c.d("M40 84 Q56 72 76 84 Q96 72 112 84 L112 110 L40 110 Z", "#b9a6d8", 4)


def l_bed(c, lv, col, o):
    for k in range(1 + (1 if lv == 3 else 0)):
        y = 128 - k * 48
        c.r(30, y - 28, 128, 30, WHITE, 6)
        c.r(66, y - 34, 92, 32, col, 8)
        c.d(f"M36 {y - 36} Q50 {y - 28} 64 {y - 36} L62 {y - 16} Q50 {y - 22} 38 {y - 16} Z", "#fff8e0", 4)
    top = 26 if lv > 2 else 74
    c.limb(f"M28 134 V{top} M162 134 V{top if lv > 2 else 96}", WOOD, 9)
    if lv > 3:
        c.p([(18, 34), (94, 6), (172, 34)], col)


def l_clock(c, lv, col, o):
    r = 42 + lv * 4
    c.e(66, 134 - 2 * r + 6, 17, 15, GOLD)
    c.e(118, 134 - 2 * r + 6, 17, 15, GOLD)
    c.e(92, 134 - r, r, r, col, 6)
    c.e(92, 134 - r, r * .74, r * .74, WHITE, 4)
    c.limb(f"M92 {134 - r} V{134 - r * 1.5} M92 {134 - r} L{92 + r * .4} {134 - r * .8}", INK, 4)


def l_pizza(c, lv, col, o):
    c.p([(52, 134), (92, 84), (132, 134)], WOOD)
    c.e(96, 66, 46, 46, "#d8944a", 6)
    c.e(96, 66, 37, 37, "#ffd04a", 0)
    for dx, dy in ((-16, -12), (10, -18), (18, 8), (-6, 14), (-22, 6)):
        c.e(96 + dx, 66 + dy, 7, 7, RED, 3)


def l_beast(c, lv, col, o):
    """A giant animal carrying the gun."""
    c.group("translate(6 -24) scale(.92)", lambda: _big(c, lv, col, o))
    if o.get("gun"):
        c.p([(40, 52), (108, 18), (120, 40), (52, 74)], DARK)


# --- the families ----------------------------------------------------------------

ROT = "#8fb06a"
MUMMY = "#e8dcc0"


def P(shirt, hat="", hold="", **o): return look("person", shirt, hat, hold, **o)
def zom(shirt, hat="", hold="", **o): return look("person", shirt, hat, hold, skin=ROT, **o)
def pale(shirt, hat="", hold="", **o): return look("person", shirt, hat, hold, skin="#ece4f0", **o)
def siege(col, load, **o): return look("cart", col, load=load, **o)


LOOKS = {
    "zombies": (("#5a6a7a", "#4a5a3a", "#4a4038"), {
        "tank": [zom("#7a6a5a", pants="#4a4a5a"), zom("#d9434a", "cap:#d9434a", "wrench", pants="#3a5a9a"), zom("#3a6ac0", "ballhelm:#3a6ac0", "", pants="#d8d8de"), zom("#5a4a3a", "tuft:#3a3a3a", "club", pants="#3a3a3a", cape="#4a3a4a")],
        "support": [zom("#8a9ab0", "hair:#5a4a3a", "ball:#a8d86a"), zom("#d8f0e8", "nurse", "syringe:#a8d86a", pants="#a8c8c0"), look("bird", "#33303a", "brim:#22202a", "staff:#a8d86a", legs=14, beak=1.5), zom("#a8d86a", "crown", "flask:#a8f05a", cape="#4a6a3a")],
        "dps": [zom("#6a7a5a", "hair:#3a3a2a", "claws"), zom("#ff8a4a", "band:#ffd04a", "claws", pants="#3a3a4a"), look("bike", "#5a3a5a", "helm:#6a6a72", rider="#5a6a4a"), zom("#ff8fc0", "crown", "axe", pants="#d86a9a", cape="#ffb8dc")],
        "siege": [siege(STONE, "ball"), siege("#f09ab0", "arm"), siege("#33303a", "truck", kind="dark"), siege("#6a7a5a", "tower", roof="#4a4038", window="#a8f05a")],
        "melee": zom("#d9434a", "cap:#3a3a44", "mic", pants="#d8d8de"), "ranged": zom("#e8f0ec", "goggles", "flask:#a8f05a", pants="#6a7a72")}),
    "vampires": (("#3a2a4a", "#4a2a3a", "#7a1f34"), {
        "tank": [look("coffin", "#6a4430"), pale("#2a2a34", "hair:#22222c", "mug:#c02040", pants="#22222c"), pale("#7a1f34", "helm:#5a5a68", "sword", pants="#33303a", cape="#b02a4a"), pale("#33222e", "hair:#e8e8ee", "cane:#c9a24a", pants="#22181f", cape="#b02a4a", beard="#e8e8ee")],
        "support": [pale("#b02a4a", "hair:#2a2230", "bottle:#d9203a"), pale("#33303a", "fez:#7a1f34", "flask:#d9203a", pants="#22222c"), pale("#7a2f5a", "long:#22182a", "ball:#ff3a5a", cape="#33222e"), pale("#4a1f4a", "crown", "staff:#ff3a5a", cape="#b02a4a")],
        "dps": [look("bat", "#7a6a8a"), look("bat", "#4a3f5a"), look("bat", "#5a2a3a"), look("bat", "#33222e", "crown")],
        "siege": [siege("#f4efe0", "cannon", trim="#c8b8d0"), siege(GOLD, "arm"), siege("#4a2f4a", "truck", kind="dark"), siege("#5a5068", "tower", roof="#b02a4a", window="#ffe36e")],
        "melee": pale("#22222c", "top:#22222c", "claws", pants="#22222c", cape="#d9203a"), "ranged": pale("#5a2a6a", "long:#e8e0f0", "ball:#b46cf0", cape="#33224a")}),
    "appliances": (("#d8ecf4", "#c8b89a", "#6a8a9a"), {
        "tank": [look("box", "#e8f0f4", kind="fridge", h=80), look("box", "#f4f8fa", kind="washer", h=84, w=44), look("box", "#4a4a54", kind="stove", h=88, w=42), look("box", "#c8d4dc", kind="fridge", h=104, w=44)],
        "support": [look("box", "#fdfaf0", "", "plug", h=44, w=26), look("box", "#f4c542", "", "plug", h=50, w=36, kind="dots"), look("box", "#8a98a8", "bulb:#7fe8ff", "plug", h=62, kind="lines"), look("box", "#e8643a", "bulb:#7fe8ff", "plug", h=76, w=44, kind="grid")],
        "dps": [look("box", "#d9434a", kind="slots", h=48, w=40), P("#5cb8c8", "", "gun:#ff6fae", skin="#5cb8c8", pants="#5cb8c8"), look("tube", "#9fe0d0", "", "ball:#ff8fc0", stripes="#ff8fc0"), look("box", "#5a6270", "", "ball:#ffe36e", kind="grid", h=62, w=48)],
        "siege": [siege("#c04a5a", "cannon", trim=DARK), siege("#c8d4dc", "pot", brew="#e8743a"), siege("#e8f0f4", "box", window="#5cb8f0"), siege("#9fd0c8", "tower", second="#e8f0f4", window="#ff9a2e")],
        "melee": look("box", "#ff8fa8", "", "club:#c8d4dc", h=66, kind="washer"), "ranged": look("box", "#3a3a44", "antenna:#d9434a", "ball:#7fe8ff", h=86, w=24, kind="lines")}),
    "games": (("#d8c8f0", "#5a8a5a", "#8a5a2a"), {
        "tank": [look("box", "#fdfaf0", kind="dots", w=30, h=86), look("box", "#5cb8f0", "", "shield:#ffb43a", w=42), look("box", "#d9434a", kind="lines", w=44), look("box", "#5a3a8a", "crown", "shield:#d9434a", kind="pages", w=48)],
        "support": [look("ball", "#d8843a", r=26), look("furry", "#f4ead8", ears="bunny"), look("plant", "#6fc45a", "", "ball:#a8f07a", petals="#4fae4a"), P("#4fae6a", "long:#e8a03a", "ball:#ffe36e", cape="#ffe36e")],
        "dps": [P("#d9434a", "cap:#33303a", "cards"), P("#5a8ad0", "", "star"), P("#33303a", "top:#22222c", "cards", pants="#22222c"), look("box", "#fdfaf0", "crown", "sword", w=34, kind="pages")],
        "siege": [siege("#fdfaf0", "pile"), siege("#c98a4a", "tower", window="#5cb8f0"), siege("#8a5ad0", "cannon", stripes="#ffe36e"), siege("#d8a860", "box", face=True)],
        "melee": P("#ffb43a", "crown", "hammer:#d9434a", pants="#5a3a8a"), "ranged": P("#e0304a", "crown", "cards", pants="#fdfaf0", cape="#b01f3a")}),
    "disco": (("#5a2a7a", "#c04ab0", "#ffb43a"), {
        "tank": [look("box", "#4a4a5a", kind="speaker", h=84), P("#5cd8ff", "helm:#ff5ad0", "shield:#ffe36e", pants="#ff5ad0"), P("#ff8a3a", "afro:#5a2f1a", "", pants="#fdfaf0"), look("box", "#8a5ad0", "bulb:#ff5ad0", "", kind="grid", w=46)],
        "support": [P("#ff5ad0", "", "ball:#ffe36e"), look("ball", "#c8d8f0", grid="#7a8ab0"), look("box", "#33303a", "bulb:#5cff9a", "ball:#ff5ad0", kind="grid", h=70), P("#c8a0ff", "afro:#3a2230", "staff:#ff5ad0", cape="#ffe36e")],
        "dps": [P("#ffb43a", "band:#ff5ad0", "disc"), P("#5cd8c0", "afro:#7a3a1f", "star:#ffe36e", pants="#5cd8c0"), P("#5a5ad8", "mirror:#ff5ad0", "disc:#ffe36e"), P("#fdfaf0", "tuft:#ff5ad0", "gun:#5cffd0", pants="#fdfaf0")],
        "siege": [siege("#ff5ad0", "cannon", stripes="#ffe36e"), siege("#5a4ad8", "cannon", trim=GOLD), siege("#33303a", "box", window="#8a5ad0"), siege("#ff8a3a", "truck", kind="party")],
        "melee": P("#fdfaf0", "tuft:#22222c", "", pants="#fdfaf0", cape="#c8a0ff"), "ranged": P("#33303a", "mirror:#5cffd0", "disc", pants="#5a2a7a")}),
    "pajamas": (("#4a5a9a", "#8a7ab8", "#c8a8e0"), {
        "tank": [look("pillow", "#fdfaf0"), look("pillow", "#c8d8f4", stripes="#7f9ad8"), look("furry", "#c98a4a", "", "", ears="round"), look("furry", "#a86a3a", "sleep:#7f8ad8", "pillow", ears="round")],
        "support": [look("cloud", "#fdfaf4", drop="rain"), P("#b8c0ff", "sleep:#ff9fc0", "mic"), P("#e8d08a", "hood:#c8a860", "ball:#ffe9a0", pants="#c8a860"), P("#5a5ac0", "sleep:#33337a", "staff:#ffe9a0", beard=WHITE, cape="#33337a")],
        "dps": [P("#9fd0f0", "sleep:#5a8ad0", "pillow", pants="#9fd0f0"), P("#d8c8f0", "hair:#7a5230", "lantern", pants="#d8c8f0"), P("#ff9f9f", "", "pillow:#ff6f6f", cape="#5a8ad0", pants="#ff9f9f"), P("#8fd0a0", "sleep:#4a9a6a", "burger", pants="#8fd0a0")],
        "siege": [siege("#e8564a", "clock"), siege("#fdfaf0", "arm", frame="#b89060"), siege("#7f9ad8", "bed"), siege("#8a5ac0", "bed")],
        "melee": P("#7f8ad8", "sleep:#d9434a", "pillow", pants="#7f8ad8", cape="#5a5ac0"), "ranged": P("#ff9fc0", "bun:#e8e8ee", "mug:#fdfaf0", pants="#d87a9a")}),
    "turtles": (("#b8e0d0", "#8ab86a", "#4a7a5a"), {
        "tank": [look("shell", "#8a6a3a"), look("shell", "#3f8a5a", skin="#c8c04a"), look("shell", "#7a8088", skin="#6a9a5a"), look("shell", "#5a7a3a", "crown", skin="#8a9a5a")],
        "support": [look("shell", "#a8743a", "band:#d9434a", "drum"), look("shell", "#4f7a9a", "goggles", "book"), look("shell", "#e8943a", "", "staff:#8fe0a0", skin="#9ac46a"), look("shell", "#4a5a4a", "bun:#e8e8ee", "staff:#8fe0a0", skin="#9aa88a")],
        "dps": [look("shell", "#7a5a3a", "", "claws", skin="#8a7a4a"), look("shell", "#4a5a3a", "tuft:#3a4a2a", "claws", skin="#6a7a4a"), look("shell", "#5a5ac0", "band:#33303a", "sword"), look("shell", "#d9643a", "band:#ffe36e", "claws", skin="#5fae5a")],
        "siege": [siege("#5f9a5a", "arm"), siege("#8a8a7a", "pile"), siege("#7a8a6a", "tower", roof="#4a7a5a"), siege("#4a8ab0", "ball", spikes="#5fb04a")],
        "melee": look("shell", "#6a8a3a", "helm:#c9a24a", "shield:#c9a24a"), "ranged": look("shell", "#5a7ab0", "witch:#4a5aa0", "staff:#8fe8ff", skin="#8ac49a")}),
    "cavemen": (("#ffd8a0", "#b88a5a", "#6a4a34"), {
        "tank": [P("#c98a4a", "hair:#5a3420", "shield"), P("#a8643a", "tuft:#3a2418", "shield:#a89878", beard="#3a2418"), look("big", "#7a5a44"), look("big", "#8a5a3a", trunk=True, fur="#6a4028", rider="#c98a4a")],
        "support": [P("#b5743c", "tuft:#4a2a1a", "drum:#a8643a"), P("#c98a4a", "hair:#a8502e", "torch"), P("#8a6a4a", "horns:#6a4a34", "staff:#ff9a4a", beard="#8a8078"), P("#6a3a2a", "flame", "staff:#ff5a2e", beard=WHITE, cape="#a83a1e")],
        "dps": [P("#c98a4a", "hair:#3a2418", "club"), P("#a8743a", "band:#f4efe0", "club:#f4efe0"), P("#7a5a44", "tuft:#5a3420", "hammer"), P("#d8a04a", "horns:#c98a3a", "spear:#f4efe0", cape="#e0a040")],
        "siege": [siege(STONE, "ball"), siege("#8a8078", "arm"), siege("#a89878", "pile", ring="#6a6058"), siege("#7a4a30", "beast", trunk=True, fur="#5a3420")],
        "melee": P("#d8843a", "tuft:#22181a", "club", beard="#22181a", cape="#e0a040"), "ranged": P("#c98a4a", "long:#d8502e", "torch")}),
    "fireworks": (("#2a2a5a", "#3a3a4a", "#d9434a"), {
        "tank": [look("tube", "#c98a4a", w=30), look("box", "#d9434a", "", "", h=62, w=40, rad=3), P("#d9434a", "hard:#d9434a", "axe:#d9434a", pants="#3a3a44"), P("#c8ccd4", "hard:#e8a82e", "wall:#8a9098", pants="#8a9098")],
        "support": [P("#5a8ad0", "", "torch"), P("#ffb43a", "band:#d9434a", "torch"), P("#33303a", "goggles", "torch:#5cd8ff", pants="#22222c"), P("#8a3a9a", "flame", "staff:#ffb43a", cape="#d9434a")],
        "dps": [look("tube", "#d9434a", "fuse:#ffe36e", "", h=56), look("tube", "#5a8ad0", "flame", "", stripes=GOLD), look("tube", "#4fae6a", "", "", cone="#ffb43a", stripes=WHITE), look("tube", "#5a3a9a", "", "", cone="#ff5a7a", stripes="#ffe36e", fly=True)],
        "siege": [siege("#5a8ad0", "rockets"), siege("#ff8a3a", "ball", spikes="#ffe36e"), siege("#3a3a44", "cannon", fire=True, trim=RED), siege("#d9434a", "boat", fire=True)],
        "melee": P("#ff6a2e", "hair:#d9434a", "hammer:#33303a", pants="#33303a", cape="#ffb43a"), "ranged": P("#5a3a9a", "top:#d9434a", "torch:#8fe8ff", cape="#ffe36e")}),
    "scientists": (("#c8f0e8", "#7a9aa8", "#4a6a7a"), {
        "tank": [look("furry", "#e8e8ec", ears="round"), P("#ffb43a", "bulb:#ff5a5a", "shield", pants="#ffb43a"), look("box", "#a8b8c4", "antenna:#4ad0c0", "claws:#8a98a4", kind="grid", w=36), look("blob", "#7a5ac0", "horns:#5a3a9a", "claws", dots="#8ff05a", legs="#5a3a9a")],
        "support": [P("#fdfdff", "hair:#c8642e", "flask:#8ffff0", pants="#5a7a9a"), P("#fdfdff", "goggles", "gun:#4ad0c0", pants="#4a5a6a"), P("#fdfdff", "bun:#a8a8b0", "gun:#4ad0c0", beard="#a8a8b0"), P("#fdfdff", "tuft:#e8e8f0", "staff:#8ffff0", cape="#4ad0c0")],
        "dps": [P("#fdfdff", "hair:#7a5230", "flask:#ff8fc0"), P("#fdfdff", "goggles", "flask:#5cb8f0", pants="#33303a"), P("#e8f05a", "goggles", "flask:#8ff05a", pants="#e8d83a"), P("#33303a", "bulb:#ff9a2e", "ball:#5cffd0", pants="#22222c")],
        "siege": [siege("#d9434a", "arm", frame="#8a98a4"), siege("#d8843a", "tower", second="#c8d4dc", window="#7fe8ff"), siege("#c8d4dc", "cannon", trim="#4ad0c0"), siege("#5a5a68", "skull")],
        "melee": P("#4a4a3a", "hair:#22222c", "claws", skin="#8fc07a", pants="#33303a"), "ranged": P("#fdfdff", "tuft:#c8f05a", "flask:#ff5ad0", pants="#4a5a6a", cape="#c8e8e0")}),
    "doctors": (("#d8f4fa", "#a8d0d8", "#5a9ab0"), {
        "tank": [P("#f4f8fa", "band:#f4f8fa", "cane:#c8ccd4", pants="#f4f8fa"), P("#8fd0e0", "cap:#5ab0c8", "shield:#fdfdff", pants="#8fd0e0"), P("#ff8a3a", "helm:#fdfdff", "shield:#d9434a", pants="#33447a"), P("#5a8a5a", "nurse", "wall:#fdfdff", pants="#4a6a4a", cape="#fdfdff")],
        "support": [P("#fdfdff", "nurse", "ball:#ffd8e0", pants="#ff9fb0"), P("#fdfdff", "", "case:#33303a", beard="#8a6a4a"), P("#7fd0c0", "cap:#7fd0c0", "syringe", pants="#7fd0c0"), P("#fdfdff", "crown", "staff:#8ff5ff", cape="#5ac0e8")],
        "dps": [P("#fdfdff", "", "bottle:#ff8a3a"), P("#fdfdff", "nurse", "syringe:#ff6a7a"), P("#a8e0f0", "goggles", "wrench"), P("#3a4a6a", "mirror:#8fe8ff", "gun:#c8d4dc", pants="#33405a")],
        "siege": [siege("#fdfdff", "bed", deck=STEEL), siege("#4fae6a", "cannon", trim="#fdfdff"), siege("#fdfdff", "truck", kind="cross"), siege("#e8f8fc", "tower", second="#8fd0e0", window="#d9434a")],
        "melee": P("#fdfdff", "nurse", "hammer:#ff6a7a", pants="#fdfdff", cape="#ff9fb0"), "ranged": P("#fdfdff", "bulb:#ffe9a0", "book:#5ac0e8", pants="#33447a")}),
    "safari": (("#ffe0a0", "#c8a85a", "#7a5a34"), {
        "tank": [look("big", "#8a5a44", tusks=True), look("big", "#a88a9a"), look("big", "#8a9098", horn=True), look("big", "#7a8490", trunk=True)],
        "support": [look("furry", "#d8b07a", "", "drum", ears="round"), look("furry", "#f4f4f4", "tuft:#22222c", "drum:#d8843a", stripes=True), look("furry", "#4a4a54", "", "claws:#4a4a54", ears="round"), look("big", "#a8a0b0", "flower:#ff8fc0", trunk=True)],
        "dps": [look("beast", "#c8a05a"), look("beast", "#a8906a", stripes=True), look("beast", "#f0b84a", stripes=True), look("beast", "#d8a04a", collar=GOLD)],
        "siege": [siege("#8a5a3a", "arm", face=True), siege("#f0c04a", "arm", frame="#f0c04a", face=True), siege("#8a9a5a", "truck", kind="dark"), siege("#8a9070", "tower", roof="#5f8a3c")],
        "melee": look("furry", "#8a9098", "tuft:#e8e8ee", "hammer", shirt="#a8743a", ears="round"), "ranged": P("#c8b07a", "brim:#c8a85a", "gun", pants="#a8905a")}),
    "ants": (("#c8e8a0", "#a8784a", "#6a4a2e"), {
        "tank": [look("ant", "#4a4a5a", shell="#5a5a8a"), look("ant", "#5a3420", shell="#8a4a2a", horn="#5a3420"), look("ant", "#33403a", shell="#4a7a5a", horn="#22302a"), look("ant", "#4a4030", shell="#c8b040", horn="#33281a")],
        "support": [look("ant", "#d88a5a", "nurse"), look("ant", "#a8603a", "hard:#e8a82e"), look("ant", "#a8503a", "band:#5a3a9a", "flag:#5a3a9a"), look("ant", "#c04a3a", "crown", wings=True)],
        "dps": [look("ant", "#8a4a34"), look("ant", "#6a2f24", "helm:#8a9098"), look("ant", "#e0502e"), look("ant", "#33222a", "", "", stripes="#d9434a")],
        "siege": [siege("#d8a860", "ball"), siege("#a8743a", "arm"), siege("#6fb04a", "boat"), siege("#a8784a", "pyramid")],
        "melee": look("ant", "#c0503a", "helm:#c9a24a", "sword"), "ranged": look("ant", "#a8506a", "bun:#e8e8ee", "umbrella")}),
    "space": (("#1f1f4a", "#5a5a7a", "#4a5ad8"), {
        "tank": [look("ball", "#a8a8b0", spots="#8a8a94", r=32), P("#f4f4fa", "helm:#f4f4fa", "shield:#5a8ad0", pants="#e0e0ea"), look("ball", "#4a9ad8", spots="#5fb06a", r=38), look("ball", "#e0b070", ring="#c8905a", r=36)],
        "support": [P("#33447a", "witch:#33447a", "ball:#ffe9a0"), look("box", "#c8d4dc", "antenna:#ff6a4a", "", kind="grid", h=54, w=30), P("#5a3a9a", "hood:#5a3a9a", "staff:#ffb07a"), look("swirl", "#8a5ae0")],
        "dps": [look("star", "#ffe36e"), look("star", "#fff4b0", tail=True), look("star", "#ff6a4a"), look("star", "#8fd8ff", n=9)],
        "siege": [siege("#a8b8c8", "ufo"), siege("#c8a04a", "arm", frame="#c8d4dc"), siege("#f4f4fa", "rocket"), siege("#5a5a7a", "ufo")],
        "melee": P("#ff8a3a", "goggles", "hammer:#5cd8ff", pants="#ff8a3a", cape="#33447a"), "ranged": P("#c8c8f0", "crown", "staff:#e8f0ff", skin="#d8d8f4", pants="#8a8ad0", cape="#4a5ad8")}),
    "sports": (("#a8d8ff", "#5fae5a", "#2a5a9a"), {
        "tank": [P("#ffe04a", "cap:#33303a", "shield:#33303a", pants="#33303a"), P("#d9434a", "ballhelm:#d9434a", "", pants="#fdfaf0"), P("#3a5ad0", "band:#d9434a", "hammer:#d9434a", pants="#3a5ad0"), P("#8a3a9a", "", "ball:#e8c04a", pants="#d9434a", cape="#ffe04a")],
        "support": [P("#8fd0ff", "cap:#3a8ae0", "bottle:#5cb8f0"), P("#ff6a8a", "long:#ffd04a", "ball:#ffd04a", pants="#fdfaf0"), P("#3a8ae0", "band:#fdfaf0", "flag:#3a8ae0"), P("#33447a", "cap:#d9434a", "mic", beard="#8a8a94")],
        "dps": [P("#5fd06a", "band:#fdfaf0", ""), P("#d9434a", "ballhelm:#33447a", "cane"), P("#fdfaf0", "cap:#3a5ad0", "club"), P("#ffd04a", "flower:#5fae5a", "star:#ffd04a", pants="#fdfaf0")],
        "siege": [siege("#fdfaf0", "pile", second="#33303a"), siege("#c8f04a", "cannon", trim=WHITE), siege("#d9434a", "boat"), siege("#5a8ad0", "tower", second="#fdfaf0", window="#5fae5a")],
        "melee": P("#d9434a", "long:#7a3a1f", "hammer:#d9434a", pants="#fdfaf0"), "ranged": P("#ff8a2a", "band:#fdfaf0", "ball:#e8843a", skin="#8a5a3a", pants="#ff8a2a")}),
    "movies": (("#3a3444", "#8a2f3a", "#c8a45a"), {
        "tank": [P("#8a8a94", "helm:#d9434a", "", pants="#5a5a68"), look("box", "#c98a4a", "helm:#d8a860", "sword:#d8a860", w=30, h=72), P("#3a3a44", "mirror:#8a8a94", "gun", pants="#33447a"), look("furry", "#5fae5a", "horns:#4a8a4a", "claws", fangs=True, ears="fin")],
        "support": [P("#a8743a", "cap:#5a4a3a", "camera"), P("#33303a", "cap:#33303a", "camera"), P("#6a7a5a", "brim:#5a5a4a", "camera", cape="#4a5a44"), P("#33303a", "fez:#d9434a", "camera", beard="#5a4030", cape="#d9434a")],
        "dps": [P("#d9434a", "cap:#fdfaf0", "popcorn"), P("#5a8ad0", "hair:#e8a03a", "paper:#33303a"), P("#4a4a5a", "goggles", "disc:#c8d4dc"), P("#c8a45a", "mirror:#33303a", "star:#ffd04a", cape="#d9434a")],
        "siege": [siege("#ffe9a0", "cannon", trim=DARK), siege("#33303a", "digger"), siege("#5a5a8a", "truck", kind="party"), siege("#c8a45a", "tower", second="#8a2f3a", window="#ffe36e")],
        "melee": P("#5a3a2a", "brim:#6a4a34", "torch", pants="#8a7a5a"), "ranged": P("#c8205a", "long:#ffe08a", "mic:#ffd04a", pants="#8a1f44", cape="#fdfaf0")}),
    "office": (("#d8e0ea", "#8a94a8", "#5a6478"), {
        "tank": [look("box", "#8a98a8", kind="lines", h=84, w=34), look("tube", "#8fd0f0", "", "", w=30), P("#33447a", "cap:#33447a", "shield:#33447a", pants="#22304a"), look("box", "#e0e4ea", kind="grid", h=84, w=50)],
        "support": [P("#fdfdff", "", "mug", pants="#5a6478"), P("#fdfdff", "goggles", "paper", pants="#4a5468"), P("#a8b8d0", "", "case", beard="#5a4030", pants="#33303a"), P("#33303a", "bun:#a8a8b0", "paper:#ffe9a0", pants="#22222c", cape="#8a2f3a")],
        "dps": [P("#8fc8f0", "hair:#7a5230", "bow:#d9434a"), P("#ffb43a", "", "pistol:#d9434a", pants="#5a6478"), look("box", "#4a5468", "", "paper", kind="slots", h=60, w=38), P("#fdfdff", "tuft:#3a2f2a", "mug", pants="#33303a")],
        "siege": [siege("#5a6ad0", "arm", frame="#33303a"), siege("#c98a4a", "pile", second="#fdfaf0"), siege("#e0e4ea", "box", window="#5cb8f0"), siege("#8fb0d0", "tower", second="#c8d4e0", window="#ffe9a0")],
        "melee": P("#fdfdff", "band:#d9434a", "case", pants="#33303a"), "ranged": P("#8a5ac0", "bun:#a8502e", "paper", pants="#33303a")}),
    "fastfood": (("#ffe8a8", "#e8b87a", "#d9434a"), {
        "tank": [look("burger", "#e0a050"), look("tube", "#e8d0a0", "", "", w=28, stripes="#c8d4dc"), look("burger", "#d8944a", n=2), look("burger", "#c98040", "crown", n=3)],
        "support": [P("#fdfaf0", "chef:#fdfaf0", "popcorn", pants="#d9434a"), P("#d9434a", "cap:#ffd04a", "burger"), P("#fdfaf0", "chef:#fdfaf0", "wrench", pants="#33303a", beard="#5a3420"), P("#d9434a", "crown", "burger", cape="#ffd04a")],
        "dps": [look("tube", "#d9303a", "", "bottle", cone=WHITE, h=60), P("#ffb43a", "brim:#e8c05a", "pie:#ffd04a"), look("tube", "#ffc0d8", "", "bottle:#ff8fc0", w=26, h=72), look("tube", "#e0301e", "flame", "bottle:#ff5a1e", h=78)],
        "siege": [siege("#ffd04a", "truck", kind="shop"), siege("#ffd04a", "pizza"), siege("#4fae6a", "truck", kind="shop"), siege("#e8743a", "tower", second="#ffd04a", window="#fdfaf0")],
        "melee": look("box", "#ffd04a", "crown", "sword", h=66, w=46, kind="dots"), "ranged": P("#fdfaf0", "chef:#fdfaf0", "disc:#ffd04a", pants="#4fae6a", beard="#33222a")}),
    "egypt": (("#ffe0a0", "#e0b86a", "#3a6ac0"), {
        "tank": [look("person", MUMMY, "band:#f8f0dc", "", skin=MUMMY, pants=MUMMY, bones=True, plain=True), look("coffin", "#e0b040", bands="#3a6ac0"), look("beast", "#e0b86a", "nemes:#ffd04a", collar="#3a6ac0"), P("#ffd04a", "nemes:#ffd04a", "wall:#c9a24a", skin="#ffd86a", pants="#e0b040")],
        "support": [P("#fdfaf0", "hair:#22181a", "paper:#e8d8a8", skin="#c98a5a", pants="#fdfaf0"), look("furry", "#33303a", "band:#ffd04a", "staff:#ffe9a0", shirt="#fdfaf0"), P("#3a6ac0", "jackal:#2a2a34", "staff:#ffe9a0", skin="#2a2a34", pants="#ffd04a"), P("#fdfaf0", "nemes:#ffd04a", "book:#c9a24a", skin="#5fa87a", cape="#3a6ac0")],
        "dps": [P("#d8b07a", "band:#fdfaf0", "star:#a89878", skin="#c98a5a"), P("#3a9ac0", "hair:#22181a", "bow", skin="#c98a5a"), look("bike", "#d9843a", "nemes:#ffd04a", "bow", rider="#fdfaf0"), P("#ffd04a", "bulb:#ffb43a", "bow:#ffd04a", skin="#c98a5a", cape="#fdfaf0")],
        "siege": [siege("#3a8a8a", "ball"), siege("#e0b86a", "tower", second="#d0a85a"), siege("#e0b040", "boat"), siege("#e8c070", "pyramid")],
        "melee": P("#3a6ac0", "nemes:#ffd04a", "cane:#ffd04a", skin="#c98a5a", pants="#fdfaf0", cape="#d9434a"), "ranged": P("#fdfaf0", "long:#22181a", "staff:#ffd04a", skin="#c98a5a", pants="#fdfaf0", cape="#3ab0b0")}),
    "fruits": (("#d8f4c0", "#a8784a", "#e0643a"), {
        "tank": [look("ball", "#8a5a3a", spots="#5a3420", r=34), look("ball", "#e8b03a", "tuft:#4f9a4a", "", cross="#a8742a", r=34), look("ball", "#4fae4a", "", "shield:#ff6a7a", bands="#2f7a3a", r=40), look("ball", "#a8b04a", "leaf:#5a8a3a", "", spikes="#7a8a34", r=36)],
        "support": [look("ball", "#ffe04a", "leaf:#5fae4a", "bottle:#ffe04a", r=28), look("ball", "#ff9a2e", "leaf:#5fae4a", "flask:#ff9a2e", spots="#ffb85a", r=30), look("tube", "#ff8fb0", "leaf:#5fae4a", "flask:#ff8fb0", w=26, stripes="#fdfaf0"), look("ball", "#ffc04a", "crown", "staff:#ffc04a", spots="#ffe08a", r=32)],
        "dps": [look("ball", "#8a4ac0", "leaf:#5fae4a", "gun:#4f8f3c", spots="#a86ae0", r=28), look("banana", "#ffe04a", "", "banana"), look("ball", "#d9203a", "leaf:#4f8f3c", "ball:#d9203a", r=30), look("ball", "#ff5a9a", "flame", "ball:#ff9a2e", spikes="#8fd05a", r=30)],
        "siege": [siege("#e0403a", "pile", second="#8fc04a", r=17), siege("#5fae5a", "cannon", stripes="#2f7a3a"), siege("#ff9a2e", "arm"), siege("#c98a4a", "pile", second="#8a4ac0", r=20)],
        "melee": look("banana", "#ffe04a", "brim:#33447a", "sword"), "ranged": look("ball", "#d9434a", "bun:#e8e8ee", "cane", r=32)}),
    # The counter families of Dec 30.
    "detectives": (("#c8c0b0", "#8a8478", "#6a5238"), {
        "tank": [P("#33447a", "cap:#33447a", "lantern:#ffe36e", beard="#8a8a94"), P("#33447a", "cap:#22305a", "club:#33303a", pants="#22305a"), look("furry", "#c8a07a", "cap:#33447a", "shield:#33447a", shirt="#33447a", fangs=True), look("box", "#7a8694", "", "claws:#5a6674", kind="dots", h=84, w=50)],
        "support": [P("#d9843a", "cap:#8a5a34", "magnifier"), P("#8a9ab8", "goggles", "paper", pants="#4a5468"), P("#a8875a", "brim:#8a6a44", "magnifier", pants="#5a4a3a", cape="#a8875a"), P("#7a5a3a", "cap:#a8764a", "magnifier", beard="#5a4030", cape="#8a6a44")],
        "dps": [P("#8fb0d0", "cap:#5a4a3a", "paper"), P("#33303a", "brim:#33303a", "pistol:#8a98a4", pants="#33303a"), P("#c8b07a", "brim:#6a5238", "camera", pants="#5a4a3a"), P("#6a3a7a", "top:#33303a", "pistol:#ffd04a", pants="#33303a", cape="#33303a")],
        "siege": [siege("#ffe36e", "ball"), siege("#8a5a34", "cannon", trim=STEEL), siege("#33447a", "truck", kind="party"), siege("#5a6a8a", "tower", second="#33447a", window="#ffe36e")],
        "melee": P("#33447a", "helm:#33447a", "club:#33303a", pants="#22305a", beard="#a8502e"), "ranged": P("#c8506a", "bun:#e8e8ee", "magnifier", pants="#5a3a4a")}),
    "miners": (("#4a4038", "#6a5a4a", "#b8864a"), {
        "tank": [look("beast", "#8a6a4a"), P("#c8743a", "hard:#e8b43a", "wall:#a8743c", pants="#4a5a7a"), look("box", "#8a8078", "", "claws:#6a6058", kind="slots", h=80, w=46), P("#5a6a8a", "crown", "axe:#c8d4dc", beard=WHITE, cape="#8a2f3a")],
        "support": [P("#c8743a", "hard:#e8b43a", "lantern:#ffe04a", pants="#4a5a7a"), P("#6a7a8a", "hard:#d9843a", "torch", pants="#3a4a5a"), P("#a8643a", "goggles", "hammer", pants="#4a4a5a", beard="#5a3420"), P("#5a3a7a", "hood:#5a3a7a", "staff:#8ff5ff", cape="#3a2a5a")],
        "dps": [P("#4a6a9a", "hard:#e8b43a", "pickaxe"), P("#c8743a", "hard:#d9843a", "wrench", beard="#a8502e", pants="#4a4a5a"), P("#5a6a5a", "goggles", "spear:#c8d4dc", pants="#3a4a3a"), P("#33303a", "hard:#8ff5ff", "pickaxe:#8ff5ff", beard="#22181a", cape="#5ac0e8")],
        "siege": [siege("#6a6058", "pile", second="#e8b43a"), siege("#8a5a34", "arm"), siege("#7a7068", "digger"), siege("#e8b43a", "rocket")],
        "melee": P("#d8643a", "hard:#e8b43a", "hammer:#6a6058", pants="#4a5a7a", cape="#e8b43a"), "ranged": P("#8a7a6a", "tuft:#33303a", "torch:#ffb43a", beard="#33303a", pants="#4a4038")}),
    "knights": (("#c8d8f0", "#8aa87a", "#c04a5a"), {
        "tank": [P("#a8743a", "helm:#a8b0bc", "shield:#a8743a"), P("#c04a5a", "helm:#a8b0bc", "shield:#c04a5a", pants="#8a98a4"), P("#8a98a4", "helm:#8a98a4", "wall:#c04a5a", pants="#6a7884"), P("#5a6470", "horns:#5a6470", "wall:#ffd04a", pants="#4a5460", cape="#c04a5a")],
        "support": [P("#5a8ad0", "cap:#c04a5a", "flag:#ffd04a"), P("#c04a5a", "fez:#ffd04a", "flag:#5a8ad0", pants="#fdfaf0"), P("#6a5a4a", "", "hammer", beard="#5a3420", pants="#4a4038"), P("#fdfaf0", "crown", "shield:#ffd04a", cape="#c04a5a")],
        "dps": [look("bike", "#a8743a", "helm:#a8b0bc", rider="#5a8ad0"), look("beast", "#a8743a", rider="#5a8ad0"), look("beast", "#fdfaf0", rider="#c04a5a", blanket="#c04a5a"), look("beast", "#33303a", rider="#ffd04a", blanket="#ffd04a")],
        "siege": [siege("#a8743a", "arm"), siege("#8a5a34", "cannon", trim=STEEL), siege("#6a4a2e", "arm", frame="#c04a5a"), siege("#a8a8b0", "tower", second="#c04a5a", window="#ffe36e")],
        "melee": P("#a8b0bc", "helm:#a8b0bc", "sword", pants="#8a98a4", cape="#c04a5a"), "ranged": P("#c04a5a", "long:#e8b43a", "bow:#ffd04a", pants="#8a98a4", cape="#fdfaf0")}),
    "farm": (("#bfe4ff", "#a8c45a", "#a83a2e"), {
        "tank": [look("beast", "#f0ece4", horns=True), look("big", "#ff9fb0"), look("ball", "#e8c04a", "brim:#c89a3a", "", spikes="#c89a3a", r=42), look("beast", "#6a3a2a", horns=True, blanket="#4a7ad0")],
        "support": [P("#d9434a", "brim:#e8c04a", "club:#a8743a", pants="#4a6aa8"), look("person", "#c8743a", "brim:#a8743a", "broom", skin="#e8d08a", pants="#4a6aa8"), P("#5a8a4a", "tuft:#d9434a", "lantern", pants="#6a5238"), P("#e8c04a", "flower:#ff8a3a", "staff:#ffb43a", cape="#d9843a")],
        "dps": [P("#5a8ad0", "hair:#d8843a", "bow:#a8743a", pants="#6a5238"), P("#ffd04a", "brim:#e8c04a", "gun:#ffd04a", pants="#4a6aa8"), P("#d9434a", "brim:#c89a3a", "spear:#c8d4dc", pants="#4a6aa8"), P("#4a6aa8", "brim:#8a5a34", "spear:#ffd04a", beard=WHITE, pants="#33447a")],
        "siege": [siege("#a8743a", "cannon", trim="#c8a05a"), siege("#e8c04a", "ball"), siege("#d9434a", "truck", kind="dark"), siege("#5fae4a", "digger")],
        "melee": P("#d9434a", "long:#e8c04a", "spear:#c8d4dc", pants="#4a6aa8"), "ranged": P("#5f8a3c", "brim:#e8c04a", "staff:#7fc45a", beard="#e8e8ee", pants="#6a5238")}),
    "firefighters": (("#4a4a6a", "#8a8478", "#d9434a"), {
        "tank": [look("beast", "#fdfaf0", blanket="#d9434a"), P("#33303a", "hard:#d9434a", "axe:#c8d4dc", pants="#33303a"), look("box", "#d9434a", "", "claws:#ffd04a", kind="dots", h=88, w=42), P("#c8d0d8", "helm:#c8d0d8", "wall:#d9434a", pants="#a8b0bc")],
        "support": [P("#d9434a", "cap:#33447a", "hammer", pants="#33447a"), P("#ffb43a", "hard:#d9434a", "flag:#ffd04a", pants="#33303a"), P("#fdfaf0", "hard:#fdfaf0", "case:#d9434a", pants="#33447a"), P("#fdfaf0", "hard:#ffd04a", "lantern", beard="#e8e8ee", cape="#d9434a", pants="#33447a")],
        "dps": [P("#5a8ad0", "hair:#a8502e", "bottle:#8fd0f8", pants="#4a4a5a"), P("#33303a", "hard:#d9434a", "hose:#d9434a", pants="#33303a"), P("#e0862a", "hard:#e0862a", "hose:#fdfaf0", pants="#33303a"), P("#33447a", "hard:#ffd04a", "hose:#5a8ad0", cape="#5a8ad0", pants="#33447a")],
        "siege": [siege("#a8743a", "ball"), siege("#d9434a", "cannon", trim=GOLD), siege("#d9434a", "digger"), siege("#d9434a", "truck", kind="party")],
        "melee": P("#33303a", "hard:#d9434a", "axe:#ffd04a", beard="#a8502e", pants="#33303a"), "ranged": P("#e0562a", "hard:#ffd04a", "hose:#5a8ad0", pants="#33447a")}),
    # Against the undead, Dec 31.
    "holy": (("#fff0c0", "#d8c8a0", "#e8c860"), {
        "tank": [look("furry", "#c8b8a8", "halo", "shield:#e8c860", ears="round", shirt="#fdfaf0"), look("ball", "#e8b43a", "halo", "", r=42), P("#c8ccd4", "halo", "wall:#b0b4bc", skin="#d8dce4", pants="#b0b4bc", cape="#e8ecf4"), P("#ffd04a", "helm:#ffd04a", "wall:#fdfaf0", pants="#d8a83a", cape="#fdfaf0")],
        "support": [P("#fdfaf0", "halo", "torch:#ffe36e", pants="#c8a0a0"), P("#9ac8f0", "halo", "harp:#ffd04a", pants="#fdfaf0"), P("#fdfaf0", "halo", "case:#e8c860", pants="#9ac8f0", cape="#ffe9a0"), P("#ffe9a0", "halo", "staff:#ffb43a", cape="#fdfaf0", pants="#e8c860")],
        "dps": [P("#ffc0c8", "halo", "bow:#ffd04a", pants="#fdfaf0"), P("#c04a5a", "halo", "book:#fdfaf0", pants="#8a2f3a"), P("#fdfaf0", "halo", "bow:#ffd04a", cape="#e8ecf4", pants="#9ac8f0"), P("#5a8ad0", "halo", "spear:#ffd04a", cape="#fdfaf0", pants="#e8c860")],
        "siege": [siege("#a8743a", "pot", brew="#9ae0ff"), siege("#8a5a34", "rockets"), siege("#fdfaf0", "ball", second="#e8b43a"), siege("#e8dcc0", "tower", second="#5a8ad0", window="#ffe36e")],
        "melee": P("#8a6a44", "halo", "hammer:#ffd04a", pants="#6a5238", beard="#a8502e"), "ranged": P("#fdfaf0", "halo", "lantern:#ffe36e", cape="#9ac8f0", pants="#e8c860")}),
    # Lightning and fire, Dec 31.
    "electric": (("#33406a", "#5a6a9a", "#ffd83a"), {
        "tank": [look("tube", "#33303a", "", "", w=30, h=70, stripes="#ffd83a"), look("tube", "#e8a02e", "bulb:#ffe36e", "", w=32, h=82, stripes="#33303a"), look("box", "#6a7684", "bulb:#ffe36e", "wall:#ffd83a", kind="grid", h=86, w=44), look("box", "#c8d4dc", "antenna:#ffe36e", "claws:#ffd83a", kind="stove", h=104, w=50)],
        "support": [look("pillow", "#8fc8f0", "", "ball:#fff27a", stripes="#d9434a"), look("ball", "#c86af0", "", "ball:#ffb0ff", glow="#c86af0", r=34), P("#5a6ad0", "bulb:#fff27a", "staff:#fff27a", pants="#33406a"), P("#33406a", "crown", "ball:#fff27a", skin="#e8e0f0", cape="#ffd83a", pants="#33406a")],
        "dps": [look("ball", "#ffe98a", "", "", glow="#ffe36e", r=28), look("tube", "#5ab88a", "tuft:#ffd83a", "ball:#fff27a", w=20, h=92), look("box", "#ff5a9a", "", "star:#ffe36e", kind="grid", h=74, w=40), look("star", "#fff27a", n=9)],
        "siege": [siege("#ff8a3a", "ball"), siege("#d9434a", "cannon", trim="#33303a"), siege("#8a98a8", "rockets"), siege("#33406a", "tower", second="#ffd83a", window="#fff27a")],
        "melee": P("#ffb43a", "hard:#ffd83a", "wrench:#c8d4dc", pants="#33406a", beard="#5a3420"), "ranged": P("#fdfaf0", "tuft:#e8e8ee", "staff:#fff27a", beard="#e8e8ee", pants="#33406a")}),
    "dragons": (("#ffb86a", "#8a5a4a", "#e0522e"), {
        "tank": [look("ball", "#7fc48a", spots="#4f9a6a", r=36), look("dragon", "#5f9a5a", "", "shield:#c9a24a"), look("dragon", "#c89a2e", "helm:#8a98a4", "wall:#ffd04a"), look("dragon", "#6a6a7a", "crown", "claws", spikes="#c8d4dc")],
        "support": [look("dragon", "#ff9a6a", "", "", spikes="#ffe36e"), look("dragon", "#e8743a", "", "torch"), look("dragon", "#a8402e", "flame", "ball:#ff8a3a"), look("dragon", "#8a2f3a", "bun:#e8e8ee", "staff:#ff8a3a", cape="#5a2a3a")],
        "dps": [look("dragon", "#7fc8d8", fly=True), look("dragon", "#5a9ad0", fly=True), look("dragon", "#6a5ab0", fly=True), look("dragon", "#33303a", fly=True, spikes="#ff5a2e", belly="#8a3a34")],
        "siege": [siege("#8a5a34", "pile", second="#7fc48a", r=17), siege("#8a5a34", "pile", second="#ffd04a", r=18), siege("#5a5a68", "cannon", trim="#ff8a3a"), siege("#7a7068", "tower", second="#a8402e", window="#ff8a3a")],
        "melee": look("dragon", "#e0522e", "helm:#a8b0bc", "sword"), "ranged": look("dragon", "#c04a7a", "crown", "ball:#ff8a3a", spikes="#ffe36e")}),
}

for kinds, start in ((more.HATS, "h_"), (more.HOLDS, "w_"), (more.BODIES, "b_"), (more.LOADS, "l_")):
    for name, fn in list(globals().items()):
        if name.startswith(start):
            kinds[name[2:]] = fn
more.LOOKS.update(LOOKS)


if __name__ == "__main__":
    for fam in sys.argv[1:] or LOOKS:
        more.family(fam)
