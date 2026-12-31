#!/usr/bin/env python3
"""Placeholder art for the towers players build (Mike, Dec 28: one tower, a
series of upgrades per family). Three pictures per family, for tiers 2-4, 5-7
and 8-10, on the pen of placeholder_art.py.

    python3 tools/tower_art.py              # every family
    python3 tools/tower_art.py witches bees # only these

TOWERS gives each family a body (BODIES), two colors and a top. Pictures are
160 x 240 and stand on the bottom edge; each stage is taller and richer.
"""
import math
import sys

from placeholder_art import GOLD, INK, STEEL, WHITE, WOOD, Pic
from placeholder_art_more import DARK, RED, h_witch, shade

X = 80        # the middle
FOOT = 234    # the ground
GLASS = "#ffe9a0"


def width(y, top, low, high):
    """Half width of a tapered body at height y."""
    return low + (high - low) * (FOOT - y) / (FOOT - top)


# --- bodies: draw from the ground up to `top`, windows by stage ---------------

def window(c, y, col=INK, w=9, h=20):
    c.d(f"M{X - w} {y + h} L{X - w} {y} Q{X} {y - w * 1.5} {X + w} {y} L{X + w} {y + h} Z", col, 4)


def windows(c, top, s, col):
    for k in range(s):
        window(c, top + 28 + k * 38, col)


def b_stone(c, top, s, a, b):
    c.p([(X - 44, FOOT), (X - 32, top + 14), (X + 32, top + 14), (X + 44, FOOT)], a)
    for k in range(3 + s):
        y = FOOT - 16 - k * 24
        if y > top + 24:
            w = width(y, top + 14, 44, 32)
            x = X - w + 12 + (k % 2) * 12
            c.d(f"M{x} {y} h16 M{X + w - 30} {y - 8} h16", "none", 4, shade(a, .7))
    c.r(X - 42, top, 84, 18, b, 3)
    for k in range(4):
        c.r(X - 42 + k * 23, top - 12, 15, 15, b, 2, 4)
    windows(c, top, s, GLASS)


def b_wood(c, top, s, a, b):
    c.limb(f"M{X - 42} {FOOT - 4} L{X - 26} {top + 16} M{X + 42} {FOOT - 4} L{X + 26} {top + 16}", a, 9)
    n = 1 + s
    h = (FOOT - top - 24) / n
    for k in range(n):
        y = FOOT - 8 - k * h
        w1, w2 = width(y, top, 40, 26), width(y - h, top, 40, 26)
        c.limb(f"M{X - w1} {y} L{X + w2} {y - h + 8} M{X + w1} {y} L{X - w2} {y - h + 8}", shade(a, .85), 5)
    c.r(X - 42, top, 84, 20, b, 3)


def b_round(c, top, s, a, b):
    c.d(f"M{X - 38} {FOOT - 4} L{X - 34} {top + 8} H{X + 34} L{X + 38} {FOOT - 4} Q{X} {FOOT + 6} {X - 38} {FOOT - 4} Z", a)
    for k in range(1 + s):
        y = FOOT - 26 - k * (FOOT - top - 40) / (1 + s)
        w = width(y, top, 38, 34)
        c.p([(X - w, y), (X + w, y - 8), (X + w, y - 24), (X - w, y - 16)], b, 4)
    c.e(X, top + 6, 42, 11, b)


def b_box(c, top, s, a, b):
    n = 1 + s
    h = (FOOT - top) / n
    for k in range(n):
        w = 46 - k * 5
        y = FOOT - (k + 1) * h
        c.r(X - w, y, 2 * w, h, a if k % 2 == 0 else b, 5)
        c.r(X - 11, y + h * .28, 22, h * .42, GLASS, 3, 4)


def b_blob(c, top, s, a, b):
    n = 2 + s
    h = (FOOT - top) / n
    for k in range(n):
        w = 50 - k * (24 / n) - (8 if k == n - 1 else 0)
        c.e(X, FOOT - (k + .5) * h, w, h * .66, a if k % 2 == 0 else b)
    c.e(X, FOOT - h * .55, 12, 13, INK, 0)


def b_cone(c, top, s, a, b):
    c.p([(X - 58, FOOT), (X - 40, FOOT - 46), (X - 24, top + 6), (X + 24, top + 6), (X + 36, FOOT - 60), (X + 58, FOOT)], a)
    for k in range(1 + s):
        x = X - 18 + k * 13
        c.d(f"M{x} {top + 8} L{x - 5 + k * 4} {top + 34 + (k % 2) * 28}", "none", 9, b)


def b_post(c, top, s, a, b):
    c.r(X - 50, FOOT - 16, 100, 16, b, 4)
    c.r(X - 17, top + 4, 34, FOOT - top - 18, a, 8)
    for y in range(int(top) + 22, FOOT - 24, 13):
        c.d(f"M{X - 15} {y} L{X + 15} {y - 6}", "none", 4, shade(a, .7))
    for k in range(s):
        y = FOOT - 58 - k * 42
        side = 1 if k % 2 == 0 else -1
        c.r(X + (4 if side > 0 else -58), y, 54, 13, b, 5)


def b_plant(c, top, s, a, b):
    c.limb(f"M{X} {FOOT - 4} Q{X - 14} {(FOOT + top) / 2} {X} {top + 6}", a, 30)
    for k in range(2 + s):
        y = FOOT - 30 - k * 28
        side = 1 if k % 2 else -1
        if y > top + 8:
            c.d(f"M{X + side * 12} {y} Q{X + side * 34} {y - 30} {X + side * 58} {y - 12} Q{X + side * 40} {y + 10} {X + side * 12} {y} Z", b, 4)


def b_pagoda(c, top, s, a, b):
    n = 1 + s
    h = (FOOT - top) / n
    for k in range(n):
        w = 42 - k * 7
        y = FOOT - (k + 1) * h
        c.r(X - w + 6, y + 10, 2 * w - 12, h - 8, a, 2)
        c.r(X - 9, y + 26, 18, h - 30, GLASS, 2, 4)
        c.d(f"M{X - w - 18} {y + 14} Q{X - w} {y + 8} {X - w + 16} {y - 8} H{X + w - 16} Q{X + w} {y + 8} {X + w + 18} {y + 14} Q{X} {y + 26} {X - w - 18} {y + 14} Z", b)


def b_pipes(c, top, s, a, b):
    n = 3 + s
    for k in range(n):
        x = X - (n * 16) / 2 + k * 16
        up = top + abs(k - (n - 1) / 2) * 16
        c.r(x, up, 15, FOOT - 40 - up, a, 5, 4)
        c.p([(x + 3, FOOT - 74), (x + 12, FOOT - 74), (x + 7.5, FOOT - 60)], INK, 0)
    c.r(X - 54, FOOT - 48, 108, 48, b)
    c.r(X - 40, FOOT - 34, 80, 14, WHITE, 2, 4)
    for k in range(6):
        c.r(X - 33 + k * 12, FOOT - 34, 6, 8, INK, 0, 0)


# --- tops: stand on (X, y), k is the size -------------------------------------

def t_cannon(col):
    def f(c, y, k, s):
        c.e(X - 6, y - 10 * k, 24 * k, 20 * k, col)
        c.p([(X - 4, y - 28 * k), (X + 50 * k, y - 38 * k), (X + 54 * k, y - 18 * k), (X, y - 4 * k)], col)
        c.p([(X + 46 * k, y - 42 * k), (X + 57 * k, y - 43 * k), (X + 61 * k, y - 13 * k), (X + 50 * k, y - 13 * k)], GOLD if s == 3 else shade(col, .7), 4)
    return f


def t_turret(c, y, k, s):
    c.d(f"M{X - 32 * k} {y} Q{X - 30 * k} {y - 40 * k} {X} {y - 40 * k} Q{X + 30 * k} {y - 40 * k} {X + 32 * k} {y} Z", "#e8eef4")
    for i in range(s):
        c.limb(f"M{X + 4} {y - (12 + i * 10) * k} L{X + 58 * k} {y - (16 + i * 10) * k}", "#38d6e8", 5)
    c.e(X - 4, y - 20 * k, 10 * k, 10 * k, "#38d6e8", 4)


def t_crystal(col):
    def f(c, y, k, s):
        c.glow(X, y - 34 * k, 44 * k, col)
        for i in range(s - 1):
            x = X + (-30 if i == 0 else 30) * k
            c.p([(x, y - 38 * k), (x + 9 * k, y - 20 * k), (x, y), (x - 9 * k, y - 20 * k)], shade(col, 1.3), 4)
        c.p([(X, y - 66 * k), (X + 17 * k, y - 34 * k), (X, y - 2), (X - 17 * k, y - 34 * k)], col)
        c.d(f"M{X} {y - 64 * k} L{X - 4 * k} {y - 32 * k} L{X} {y - 6}", "none", 4, WHITE)
    return f


def t_anvil(c, y, k, s):
    c.limb(f"M{X - 30} {y} L{X - 30} {y - 62 * k} L{X + 40 * k} {y - 62 * k} L{X + 40 * k} {y - 48 * k}", WOOD, 8)
    x = X + 40 * k
    c.p([(x - 27, y - 46 * k), (x + 27, y - 46 * k), (x + 12, y - 32 * k), (x + 18, y - 16 * k), (x - 18, y - 16 * k), (x - 12, y - 32 * k)], DARK if s < 3 else GOLD)


def t_bow(c, y, k, s):
    c.d(f"M{X + 14} {y - 62 * k} Q{X + 60 * k} {y - 32 * k} {X + 14} {y - 2}", "none", 13)
    c.d(f"M{X + 14} {y - 62 * k} Q{X + 60 * k} {y - 32 * k} {X + 14} {y - 2}", "none", 6, WOOD if s < 3 else GOLD)
    c.d(f"M{X + 14} {y - 62 * k} L{X - 16} {y - 32 * k} L{X + 14} {y - 2}", "none", 3)
    for i in range(s):
        o = (i - (s - 1) / 2) * 11
        c.limb(f"M{X - 16} {y - 32 * k + o * .4} L{X + 54 * k} {y - 32 * k + o}", WHITE, 3)


def t_balloon(c, y, k, s):
    for i, (dx, col) in enumerate(((0, "#3f9ae0"), (-26, RED), (26, GOLD))[:s]):
        c.d(f"M{X} {y} L{X + dx * k} {y - 24 * k}", "none", 4)
        c.e(X + dx * k, y - 46 * k, 20 * k, 25 * k, col)
        c.e(X + dx * k - 6, y - 54 * k, 5, 7, WHITE, 0, .8)


def t_bees(c, y, k, s):
    c.e(X, y - 14 * k, 26 * k, 18 * k, "#e0a038")
    for i in range(s + 1):
        x, z = X - 44 * k + i * 30 * k, y - 34 * k - (i % 2) * 18
        c.e(x - 3, z - 9, 6, 8, "#d8f1ff", 3)
        c.e(x, z, 11, 8, GOLD, 4)
        c.d(f"M{x - 1} {z - 6} V{z + 6}", "none", 4)


def t_nest(c, y, k, s):
    c.e(X, y - 36 * k, 18 * k, 20 * k, "#5cb8f0" if s < 3 else "#ff7a2e")
    c.eye(X + 7, y - 42 * k, 5, s > 1)
    c.p([(X + 17 * k, y - 40 * k), (X + 34 * k, y - 34 * k), (X + 17 * k, y - 29 * k)], GOLD, 4)
    c.d(f"M{X - 42 * k} {y - 22 * k} H{X + 42 * k} Q{X + 34 * k} {y + 6} {X} {y + 6} Q{X - 34 * k} {y + 6} {X - 42 * k} {y - 22 * k} Z", WOOD)
    c.d(f"M{X - 34 * k} {y - 14 * k} L{X + 20 * k} {y - 2} M{X - 14 * k} {y - 16 * k} L{X + 32 * k} {y - 8}", "none", 4, "#6f4826")


def t_crane(c, y, k, s):
    c.limb(f"M{X - 34} {y - 24 * k} L{X + 52 * k} {y - 52 * k}", GOLD, 9)
    c.r(X - 28, y - 30 * k, 40, 30 * k, GOLD)
    c.r(X - 6, y - 24 * k, 14, 13 * k, "#bfeaff", 2, 3)
    c.d(f"M{X + 48 * k} {y - 50 * k} V{y - 18 * k}", "none", 4)
    c.e(X + 48 * k, y - 4, (11 + 4 * s) * k, (11 + 4 * s) * k, DARK)


def t_cactus(c, y, k, s):
    c.r(X - 17, y - 52 * k, 34, 56 * k, "#5fae57", 17)
    c.limb(f"M{X + 14} {y - 14 * k} H{X + 34 * k} V{y - 34 * k}", "#5fae57", 12)
    if s > 1:
        c.limb(f"M{X - 14} {y - 20 * k} H{X - 34 * k} V{y - 42 * k}", "#5fae57", 12)
    for i in range(3 + s):
        a = math.pi * (i + .5) / (3 + s)
        c.d(f"M{X + math.cos(a) * 19} {y - 36 * k - math.sin(a) * 18} l{math.cos(a) * 14} {-math.sin(a) * 14}", "none", 4)
    c.star(X, y - 52 * k, 13, "#ff7ab8", 3, 6)


def t_candy(c, y, k, s):
    c.p([(X - 48, y + 4), (X, y - 48 * k), (X + 48, y + 4)], WHITE)
    c.d(f"M{X - 40} {y} q8 14 16 0 q8 14 16 0 q8 14 16 0 q8 14 16 0 q8 14 16 0", WHITE, 4)
    c.limb(f"M{X} {y - 46 * k} V{y - 60 * k}", WHITE, 4)
    c.e(X, y - 66 * k, 16 * k, 16 * k, "#ff8fc0")
    c.d(f"M{X} {y - 66 * k} q8 -6 10 4 q-2 12 -14 8 q-12 -8 -2 -20", "none", 4, WHITE)
    for i in range(s * 2):
        c.e(X - 24 + i * 10, y - 8 - (i % 2) * 12, 5, 5, (RED, GOLD, "#5fd08a")[i % 3], 3)


def t_cat(c, y, k, s):
    col = ("#f0a050", "#8a8a96", "#3a3a44")[s - 1]
    c.e(X, y - 12 * k, 30 * k, 18 * k, col)
    c.limb(f"M{X - 26 * k} {y - 10} Q{X - 54 * k} {y - 12} {X - 44 * k} {y - 44 * k}", col, 7)
    c.p([(X - 6, y - 46 * k), (X - 4, y - 68 * k), (X + 12, y - 54 * k)], col, 4)
    c.p([(X + 18, y - 54 * k), (X + 32, y - 68 * k), (X + 34, y - 44 * k)], col, 4)
    c.e(X + 14, y - 38 * k, 22 * k, 20 * k, col)
    c.eye(X + 9, y - 40 * k, 5, s == 3)
    c.eye(X + 23, y - 40 * k, 5, s == 3)


def t_flag(col):
    def f(c, y, k, s):
        c.limb(f"M{X} {y} V{y - 60 * k}", WOOD, 5)
        for i in range(s):
            z = y - (60 - i * 20) * k
            c.p([(X + 2, z), (X + 42 * k, z + 9 * k), (X + 2, z + 18 * k)], col if i % 2 == 0 else WHITE, 4)
    return f


def t_crown(c, y, k, s):
    c.crown(X, y + 2, 1.2 * k + .2)
    c.e(X, y - 34 * k, 6, 6, RED, 3)


def t_tent(c, y, k, s):
    c.p([(X - 52, y + 6), (X, y - 46 * k), (X + 52, y + 6)], RED)
    for x in (-24, 10):
        c.p([(X + x, y + 6), (X, y - 46 * k), (X + x + 16, y + 6)], WHITE, 3)
    c.group(f"translate({X * .5} {(y - 34 * k) * .5}) scale(.5)", lambda: t_flag(GOLD)(c, y - 10, 1, s))
    if s > 1:
        c.star(X, y - 14, 14)


def t_barrel(c, y, k, s):
    c.r(X - 40, y - 50 * k, 80, 54 * k, "#b8743c")
    c.d(f"M{X - 40} {y - 34 * k} h80 M{X - 40} {y - 10 * k} h80", "none", 6, STEEL)
    c.p([(X - 48, y - 48 * k), (X, y - 78 * k), (X + 48, y - 48 * k)], RED if s == 3 else "#6f4826")
    for i in range(s):
        c.limb(f"M{X + 36} {y - (8 + i * 14) * k} h24", DARK, 5)


def t_canvas(c, y, k, s):
    c.r(X - 34 * k, y - 58 * k, 68 * k, 58 * k, GOLD if s == 3 else WOOD, 3)
    c.r(X - 25 * k, y - 49 * k, 50 * k, 40 * k, WHITE, 1, 4)
    for i, col in enumerate((RED, "#3f9ae0", GOLD, "#5fae57")[:s + 1]):
        c.e(X + (i - 1.5) * 11 * k, y - (24 + (i % 2) * 12) * k, 8 * k, 7 * k, col, 0)


def t_lava(c, y, k, s):
    for i in range(s + 1):
        x = X + (i - s / 2) * 17
        h = (34 + (i % 2) * 20) * k
        c.d(f"M{x - 12} {y + 4} Q{x - 15} {y - h * .6} {x} {y - h} Q{x + 16} {y - h * .6} {x + 12} {y + 4} Z", "#ff7a2e", 4)
        c.d(f"M{x - 5} {y + 4} Q{x - 6} {y - h * .3} {x} {y - h * .55} Q{x + 7} {y - h * .3} {x + 5} {y + 4} Z", GOLD, 0)
    c.e(X + 42, y - 44 * k, 10 + s * 2, 9 + s * 2, "#6a5a50", 4)


def t_dog(c, y, k, s):
    c.p([(X - 50, y + 4), (X, y - 34 * k), (X + 50, y + 4)], RED)
    col = "#b8804a"
    c.e(X + 4, y - 38 * k, 24 * k, 21 * k, col)
    c.e(X - 18 * k, y - 36 * k, 9, 18 * k, shade(col, .7), 4)
    c.e(X + 22 * k, y - 32 * k, 14 * k, 10 * k, "#f0d8b0", 4)
    c.e(X + 32 * k, y - 36 * k, 5, 4, INK, 0)
    c.eye(X + 9, y - 45 * k, 5, s > 1)
    if s == 3:
        c.crown(X, y - 56 * k, .8)


def t_flower(c, y, k, s):
    for i in range(6 + s * 2):
        a = i * math.tau / (6 + s * 2)
        c.e(X + math.cos(a) * 25 * k, y - 26 * k + math.sin(a) * 25 * k, 12 * k, 12 * k, ("#ff7ab8", "#ffb43a", "#b46cf0")[s - 1], 4)
    c.e(X, y - 26 * k, 17 * k, 17 * k, GOLD)
    c.eye(X - 5, y - 28 * k, 4)
    c.eye(X + 8, y - 28 * k, 4)


def t_ghost(c, y, k, s):
    c.p([(X - 44, y + 4), (X, y - 30 * k), (X + 44, y + 4)], "#4a4460")
    c.d(f"M{X - 22 * k} {y - 14 * k} V{y - 50 * k} Q{X} {y - 84 * k} {X + 22 * k} {y - 50 * k} V{y - 14 * k} l-11 -9 l-11 9 l-11 -9 Z", "#e6f0ff", 5, INK, .93)
    c.e(X - 3, y - 50 * k, 5, 7, INK, 0)
    c.e(X + 12, y - 50 * k, 5, 7, INK, 0)
    c.e(X + 5, y - 34 * k, 5, 4 + s * 2, INK, 0)


def t_monster(c, y, k, s):
    col = ("#5fb87a", "#8a5fc0", "#d9434a")[s - 1]
    c.e(X, y - 20 * k, 36 * k, 26 * k, col)
    for i in range(s):
        c.eye(X + (i - (s - 1) / 2) * 20, y - 30 * k, 8, True)
    c.r(X - 22, y - 15 * k, 44, 13, INK, 5, 0)
    for i in range(4):
        c.p([(X - 20 + i * 10, y - 15 * k), (X - 15 + i * 10, y - 6 * k), (X - 10 + i * 10, y - 15 * k)], WHITE, 0)
    for d in (-1, 1):
        c.p([(X + d * 20, y - 38 * k), (X + d * 34, y - 60 * k), (X + d * 32, y - 28 * k)], WHITE, 4)


def t_shroom(c, y, k, s):
    c.d(f"M{X - 56} {y + 4} Q{X - 50} {y - 56 * k} {X} {y - 58 * k} Q{X + 50} {y - 56 * k} {X + 56} {y + 4} Q{X} {y + 18} {X - 56} {y + 4} Z", (RED, "#b46cf0", "#5fa86a")[s - 1])
    for dx, dy, r in ((-24, -14, 9), (4, -36, 10), (28, -12, 8), (-2, -8, 6)):
        c.e(X + dx, y + dy * k, r, r * .85, WHITE, 0)
    for i in range(s):
        c.e(X - 36 + i * 34, y - 66 * k - (i % 2) * 8, 5, 5, "#b6e04a", 3)


def t_shuriken(c, y, k, s):
    c.limb(f"M{X} {y} V{y - 14}", GOLD, 5)
    c.star(X, y - 38 * k, 30 * k, STEEL if s < 3 else GOLD, 5, 4)
    c.e(X, y - 38 * k, 6, 6, INK, 0)


def t_lamp(c, y, k, s):
    for d in range(s):
        c.p([(X, y - 26 * k), (X + 74, y - (50 - d * 20) * k), (X + 74, y - (36 - d * 20) * k)], "#ffe36e", 0, .55)
    c.r(X - 22, y - 42 * k, 44, 44 * k, "#bfeaff", 2)
    c.e(X, y - 22 * k, 11, 13, "#ffe36e", 4)
    c.d(f"M{X - 30} {y - 40 * k} Q{X} {y - 80 * k} {X + 30} {y - 40 * k} Z", RED)


def t_note(c, y, k, s):
    for i in range(s):
        x, z = X - 24 + i * 24, y - 24 * k - (i % 2) * 14
        c.d(f"M{x + 7} {z} V{z - 28} l14 7", "none", 7)
        c.e(x, z, 9, 7, GOLD, 4)


def t_mast(c, y, k, s):
    c.d(f"M{X - 34 * k} {y - 24 * k} H{X + 34 * k} L{X + 26 * k} {y + 4} H{X - 26 * k} Z", WOOD)
    c.limb(f"M{X} {y - 24 * k} V{y - 76 * k}", WOOD, 6)
    c.p([(X + 3, y - 76 * k), (X + 46 * k, y - 70 * k), (X + 40 * k, y - 58 * k), (X + 46 * k, y - 46 * k), (X + 3, y - 46 * k)], DARK, 4)
    c.e(X + 20 * k, y - 62 * k, 8, 7, WHITE, 0)
    for i in range(s):
        c.e(X - 20 + i * 20, y - 12 * k, 6, 6, INK, 0)


def t_junk(c, y, k, s):
    c.r(X - 26, y - 46 * k, 52, 50 * k, STEEL, 4)
    c.d(f"M{X - 12} {y - 40 * k} V{y - 4} M{X + 10} {y - 40 * k} V{y - 4}", "none", 4, shade(STEEL, .7))
    c.group(f"rotate(-14 {X} {y - 50 * k})", lambda: c.r(X - 34, y - 58 * k, 68, 11, shade(STEEL, .85), 5))
    c.e(X, y - 30 * k, 15, 13, "#6a6a76", 4)
    c.r(X - 13, y - 35 * k, 26, 9, INK, 4, 0)
    c.eye(X - 5, y - 31 * k, 4)
    c.eye(X + 7, y - 31 * k, 4)
    for i in range(s - 1):
        c.e(X - 38 + i * 76, y - 4, 11, 11, GOLD, 4)


def t_lights(c, y, k, s):
    c.r(X - 20, y - 66 * k, 40, 68 * k, DARK, 8)
    for i, col in enumerate((RED, GOLD, "#5fd05a")):
        c.e(X, y - (54 - i * 21) * k, 9 * k, 9 * k, col if i < s or s == 3 else shade(col, .5), 3)
    for i in range(6):
        c.r(X + 22 + (i % 3) * 10, y - 60 * k + (i // 3) * 10, 10, 10, INK if i % 2 else WHITE, 0, 2)


def t_skull(c, y, k, s):
    c.e(X, y - 32 * k, 31 * k, 28 * k, WHITE)
    c.r(X - 16, y - 14 * k, 32, 17 * k, WHITE, 4)
    c.e(X - 10, y - 32 * k, 8 * k, 9 * k, INK if s < 3 else "#8ff05a", 3)
    c.e(X + 13, y - 32 * k, 8 * k, 9 * k, INK if s < 3 else "#8ff05a", 3)
    c.d(f"M{X - 6} {y - 8 * k} V{y + 2} M{X + 6} {y - 8 * k} V{y + 2}", "none", 4)
    if s > 1:
        for d in (-1, 1):
            c.d(f"M{X + d * 24} {y - 46 * k} Q{X + d * 52} {y - 52 * k} {X + d * 46} {y - 80 * k} Q{X + d * 34} {y - 62 * k} {X + d * 14} {y - 58 * k} Z", WHITE, 4)


def t_goo(c, y, k, s):
    col = ("#7fe05a", "#5fd0c0", "#c07af0")[s - 1]
    c.d(f"M{X - 46} {y - 4} Q{X - 42} {y - 40 * k} {X - 12} {y - 40 * k} Q{X} {y - 82 * k} {X + 14} {y - 40 * k} Q{X + 44} {y - 38 * k} {X + 46} {y - 4} q-6 26 -14 0 q-8 36 -18 2 q-10 24 -20 0 q-10 32 -20 0 q-10 20 -20 2 Z", col)
    c.eye(X - 8, y - 24 * k, 7)
    c.eye(X + 13, y - 24 * k, 7)


def t_ice(c, y, k, s):
    for i in range(1 + s):
        x = X + (i - s / 2) * 20
        h = (66 - abs(i - s / 2) * 22) * k
        c.p([(x - 12, y + 4), (x - 5, y - h), (x + 3, y - h - 8), (x + 13, y + 4)], "#bfeaff", 4)
        c.d(f"M{x - 1} {y - h + 8} L{x - 4} {y - 8}", "none", 4, WHITE)


def t_soup(c, y, k, s):
    for i in range(s):
        c.d(f"M{X - 18 + i * 18} {y - 46 * k} q-9 -11 0 -21 q8 -9 0 -18", "none", 5, "#c8c8d0")
    c.d(f"M{X - 46} {y - 36 * k} Q{X - 42} {y + 6} {X} {y + 6} Q{X + 42} {y + 6} {X + 46} {y - 36 * k} Z", "#e8e2d0" if s < 3 else GOLD)
    c.e(X, y - 36 * k, 46, 11, "#e8743a")
    c.e(X - 12, y - 38 * k, 8, 5, "#8a4a2a", 3)
    c.e(X + 14, y - 36 * k, 8, 5, "#5fae57", 3)


def t_axe(c, y, k, s):
    for d in ((1,) if s == 1 else (1, -1)):
        c.limb(f"M{X - d * 22} {y} L{X + d * 24 * k} {y - 60 * k}", WOOD, 7)
        c.d(f"M{X + d * 16 * k} {y - 66 * k} Q{X + d * 54 * k} {y - 70 * k} {X + d * 50 * k} {y - 26 * k} Q{X + d * 36 * k} {y - 42 * k} {X + d * 10 * k} {y - 38 * k} Z", STEEL if s < 3 else GOLD)
    c.e(X, y - 12 * k, 17, 17, RED)
    c.e(X, y - 12 * k, 6, 6, STEEL, 3)


def t_storm(c, y, k, s):
    c.limb(f"M{X} {y} V{y - 26 * k}", STEEL, 5)
    col = ("#dfe6ee", "#a8b4c4", "#6a7488")[s - 1]
    for dx, dy, r in ((-28, -42, 17), (26, -40, 18), (0, -52, 24), (0, -36, 19)):
        c.e(X + dx * k, y + dy * k, r * k, r * .8 * k, col)
    c.e(X, y - 42 * k, 30 * k, 13 * k, col, 0)
    for i in range(s):
        x = X - 24 + i * 28
        c.p([(x + 6, y - 30 * k), (x - 6, y - 12 * k), (x + 2, y - 12 * k), (x - 4, y + 6), (x + 13, y - 17 * k), (x + 4, y - 17 * k), (x + 13, y - 30 * k)], GOLD, 3)


def t_witch(c, y, k, s):
    c.glow(X, y - 20 * k, 54 * k, "#8ff05a")
    c.e(X, y - 18 * k, 22 * k, 20 * k, "#8ff05a")
    c.e(X - 5, y - 18 * k, 5, 8, INK, 0)
    c.e(X + 10, y - 18 * k, 5, 8, INK, 0)
    h_witch(c, X, round(y - 38 * k), ("#5a3f8a", "#7a4fb0", "#33264a")[s - 1])
    for i in range(s):
        c.e(X - 40 + i * 40, y - 48 * k - (i % 2) * 24, 6, 6, "#b06ae0", 3)


# --- the 20 families of Dec 29 ------------------------------------------------

def t_grave(c, y, k, s):
    for i in range(s):
        x = X + (i - (s - 1) / 2) * 34
        c.d(f"M{x - 15} {y + 4} V{y - 30 * k} Q{x} {y - 58 * k} {x + 15} {y - 30 * k} V{y + 4} Z", "#9aa0a8")
        c.d(f"M{x} {y - 36 * k} V{y - 12} M{x - 7} {y - 28 * k} h14", "none", 4)
    c.limb(f"M{X + 44} {y + 2} V{y - 26 * k} M{X + 44} {y - 26 * k} l-8 -14 M{X + 44} {y - 26 * k} l3 -16 M{X + 44} {y - 26 * k} l12 -11", "#8fb06a", 6)


def t_bat(c, y, k, s):
    col = ("#7a6a8a", "#5a2a5a", "#8a1f34")[s - 1]
    c.limb(f"M{X} {y} V{y - 20 * k}", STEEL, 5)
    for d in (-1, 1):
        c.d(f"M{X} {y - 38 * k} Q{X + d * 30} {y - 78 * k} {X + d * 62} {y - 58 * k} Q{X + d * 46} {y - 46 * k} {X + d * 50} {y - 28 * k} Q{X + d * 28} {y - 38 * k} {X} {y - 22 * k} Z", col)
        c.p([(X + d * 4, y - 52 * k), (X + d * 14, y - 72 * k), (X + d * 18, y - 48 * k)], col, 4)
    c.e(X, y - 38 * k, 19 * k, 19 * k, col)
    c.eye(X - 6, y - 41 * k, 5, True)
    c.eye(X + 8, y - 41 * k, 5, True)


def t_pylon(c, y, k, s):
    c.limb(f"M{X - 18} {y} L{X} {y - 64 * k} L{X + 18} {y}", STEEL, 6)
    for i in range(s):
        z = y - (22 + i * 16) * k
        c.limb(f"M{X - 40 + i * 6} {z} H{X + 40 - i * 6}", STEEL, 5)
        for d in (-1, 1):
            c.e(X + d * (40 - i * 6), z, 6, 8, "#7fe8ff", 3)
    c.glow(X, y - 66 * k, 30, "#7fe8ff")
    c.p([(X + 6, y - 92 * k), (X - 10, y - 66 * k), (X, y - 66 * k), (X - 6, y - 44 * k), (X + 14, y - 74 * k), (X + 3, y - 74 * k)], GOLD, 3)


def t_cards(c, y, k, s):
    for i in range(s + 1):
        a = (i - s / 2) * 26

        def card(i=i):
            c.r(-15, -64 * k, 30, 46 * k, WHITE, 3, 4)
            red = RED if i % 2 == 0 else INK
            c.p([(0, -54 * k), (8, -41 * k), (0, -28 * k), (-8, -41 * k)], red, 0)
        c.group(f"translate({X} {y + 6}) rotate({a})", card)


def t_mirror(c, y, k, s):
    r = (22 + s * 3) * k
    c.glow(X, y - r - 6, r + 22, "#ff8fe0")
    c.e(X, y - r - 6, r, r, "#c8d8f0")
    for d in (-.5, 0, .5):
        c.d(f"M{X - r * .85} {y - r - 6 + d * r} h{r * 1.7} M{X + d * r} {y - 2 * r - 2} q{d * r} {r} 0 {r * 1.8}", "none", 3, "#6a7ab0")
    for i, (dx, dy) in enumerate(((-34, -52), (36, -40), (30, -72))[:s]):
        c.star(X + dx, y + dy * k, 9, (GOLD, "#ff5ad0", "#5cffd0")[i], 3, 4)


def t_bed(c, y, k, s):
    for i in range(1 + (s > 1)):
        z = y - i * 30 * k
        c.r(X - 40, z - 18, 80, 18, WHITE, 4, 4)
        c.r(X - 12, z - 22, 52, 20, ("#7f8ad8", "#ff9fc0")[i], 5, 4)
    top = y - (66 if s > 1 else 34) * k
    c.limb(f"M{X - 42} {y + 2} V{top} M{X + 42} {y + 2} V{top + 12}", WOOD, 7)
    if s == 3:
        c.star(X - 4, top - 4, 16, "#ffe9a0")
    c.d(f"M{X + 20} {top - 6} h12 l-12 13 h12", "none", 4)


def t_turtle(c, y, k, s):
    for i in range(s):
        z = y - i * 21 * k
        w = 36 - i * 7
        c.e(X + w, z - 9, 11, 9, "#8ac46a", 4)
        c.eye(X + w + 3, z - 12, 4)
        c.d(f"M{X - w} {z} Q{X - w} {z - 32 * k} {X} {z - 32 * k} Q{X + w} {z - 32 * k} {X + w} {z} Z", ("#4f8a5a", "#c08a3a", "#5a7ac0")[i])


def t_tusk(c, y, k, s):
    c.e(X, y - 26 * k, 24 * k, 24 * k, WHITE)
    c.e(X - 8, y - 30 * k, 6, 7, INK, 0)
    c.e(X + 10, y - 30 * k, 6, 7, INK, 0)
    for d in (-1, 1):
        c.d(f"M{X + d * 12} {y - 14 * k} Q{X + d * 60} {y - 4} {X + d * (46 + s * 3)} {y - (40 + s * 9) * k} Q{X + d * 38} {y - 22 * k} {X + d * 14} {y - 26 * k} Z", "#f4e8c8")
    if s > 1:
        c.e(X, y - 52 * k, 8, 10, "#ff7a2e", 4)


def t_rockets(c, y, k, s):
    for i in range(s):
        x = X + (i - (s - 1) / 2) * 30
        col = (RED, "#5a8ad0", "#8a5ad0")[i]
        c.p([(x - 9, y), (x - 17, y + 4), (x - 9, y - 22)], GOLD, 4)
        c.p([(x + 9, y), (x + 17, y + 4), (x + 9, y - 22)], GOLD, 4)
        c.r(x - 9, y - 50 * k, 18, 52 * k, col, 3)
        c.p([(x - 13, y - 48 * k), (x, y - 76 * k), (x + 13, y - 48 * k)], WHITE, 4)


def t_laser(c, y, k, s):
    c.r(X - 22, y - 18 * k, 44, 20 * k, "#c8d4dc", 4)
    c.limb(f"M{X - 18} {y - 28 * k} L{X + 34 * k} {y - 50 * k}", STEEL, 14)
    c.glow(X + 40 * k, y - 53 * k, 26, "#5cffd0")
    c.e(X + 40 * k, y - 53 * k, 9, 9, "#5cffd0", 4)
    for i in range(s):
        c.r(X - 24 + i * 18, y - 62 * k, 11, 26 * k, ("#8ff05a", "#ff8fc0", "#5cb8f0")[i], 5, 4)


def t_cross(c, y, k, s):
    c.r(X - 30, y - 60 * k, 60, 60 * k, WHITE if s < 3 else "#fff0c0", 8)
    c.r(X - 8, y - 51 * k, 16, 42 * k, RED, 0, 0)
    c.r(X - 21, y - 38 * k, 42, 16 * k, RED, 0, 0)
    for i in range(s - 1):
        c.e(X - 40 + i * 80, y - 8, 10, 10, "#5ab0ff", 4)


def t_treehouse(c, y, k, s):
    for dx, dy, r in ((-36, -40, 20), (36, -40, 20), (0, -62, 26), (-20, -56, 20), (22, -58, 20)):
        c.e(X + dx, y + dy * k, r, r * .85, "#6fae4a", 4)
    c.r(X - 24, y - 34 * k, 48, 36 * k, WOOD, 3)
    c.p([(X - 32, y - 32 * k), (X, y - 56 * k), (X + 32, y - 32 * k)], ("#d8a83a", "#c8643a", GOLD)[s - 1])
    for i in range(s):
        c.r(X - 19 + i * 14, y - 24 * k, 10, 12, INK, 2, 0)


def t_ants(c, y, k, s):
    c.d(f"M{X - 36} {y + 4} Q{X - 14} {y - 20} {X - 9} {y - 34 * k} H{X + 9} Q{X + 14} {y - 20} {X + 36} {y + 4} Z", "#a8784a")
    c.e(X, y - 34 * k, 10, 5, INK, 3)
    for i in range(s + 1):
        x, z = X - 42 + i * 28, y - 12 - (i % 2) * 36
        c.d(f"M{x - 5} {z} l-4 9 M{x + 1} {z} v9 M{x + 6} {z} l4 9", "none", 3)
        for dx, r in ((-8, 7), (0, 5), (8, 6)):
            c.e(x + dx, z - 2, r, r, "#c8482e", 3)


def t_scope(c, y, k, s):
    c.d(f"M{X - 38} {y + 2} Q{X - 38} {y - 40 * k} {X} {y - 40 * k} Q{X + 38} {y - 40 * k} {X + 38} {y + 2} Z", ("#8a98c0", "#5a6ad8", "#33306a")[s - 1])
    c.limb(f"M{X - 6} {y - 20 * k} L{X + 40 * k} {y - 66 * k}", STEEL if s < 3 else GOLD, 15)
    c.e(X + 42 * k, y - 68 * k, 11, 11, "#9fe8ff", 4)
    for i in range(s):
        c.star(X - 50 + i * 24, y - (50 + (i % 2) * 18) * k, 8, GOLD, 3)


def t_score(c, y, k, s):
    c.limb(f"M{X - 24} {y} V{y - 20} M{X + 24} {y} V{y - 20}", DARK, 6)
    c.r(X - 44, y - 62 * k, 88, 46 * k, "#2a4a3a", 5)
    c.r(X - 34, y - 52 * k, 26, 26 * k, INK, 2, 0)
    c.r(X + 8, y - 52 * k, 26, 26 * k, INK, 2, 0)
    c.d(f"M{X - 21} {y - 48 * k} v{18 * k} M{X + 14} {y - 48 * k} h14 l-9 {18 * k}", "none", 5, GOLD)
    for i in range(s):
        c.e(X - 26 + i * 26, y - 70 * k, 8, 8, "#ffffd0", 3)


def t_projector(c, y, k, s):
    c.p([(X + 26, y - 26 * k), (X + 78, y - 52 * k), (X + 78, y - 2)], "#ffffb0", 0, .6)
    c.r(X - 34, y - 40 * k, 60, 40 * k, DARK, 5)
    c.r(X + 22, y - 32 * k, 14, 18 * k, STEEL, 2, 4)
    for i in range(min(s + 0, 2)):
        x = X - 20 + i * 34
        c.e(x, y - 54 * k, 17, 17, "#c8a45a" if s == 3 else STEEL)
        c.e(x, y - 54 * k, 5, 5, INK, 0)


def t_office(c, y, k, s):
    c.r(X - 30, y - 30 * k, 60, 32 * k, "#8fb0d0", 2)
    for i in range(3):
        c.r(X - 22 + i * 17, y - 22 * k, 10, 14, "#ffe9a0", 1, 3)
    c.limb(f"M{X + 14} {y - 30 * k} V{y - (46 + s * 9) * k}", STEEL, 4)
    c.e(X + 14, y - (48 + s * 9) * k, 5, 5, RED, 3)
    for i in range(s):
        x, z = X - 44 + i * 22, y - (48 + (i % 2) * 18) * k
        c.p([(x, z), (x + 26, z - 8), (x + 9, z + 10)], WHITE, 3)


def t_burger(c, y, k, s):
    c.r(X - 34, y - 14 * k, 68, 14 * k, "#e0a050", 7)
    z = y - 14 * k
    for i in range(s):
        z -= 11 * k
        c.r(X - 37, z, 74, 11 * k, "#6a3a20" if i % 2 == 0 else "#ffd04a", 4, 4)
    c.r(X - 40, z - 7, 80, 8, "#7fc45a", 4, 4)
    c.d(f"M{X - 35} {z - 7} Q{X - 34} {z - 42 * k} {X} {z - 42 * k} Q{X + 34} {z - 42 * k} {X + 35} {z - 7} Z", "#e0a050")
    for dx, dy in ((-16, -20), (0, -29), (16, -20)):
        c.e(X + dx, z + dy * k, 4, 3, "#fff0d0", 0)


def t_sun(c, y, k, s):
    c.p([(X - 24, y + 2), (X, y - 30 * k), (X + 24, y + 2)], "#e8c070")
    c.glow(X, y - 50 * k, 40, GOLD)
    c.star(X, y - 50 * k, 26 + s * 3, "#ffb43a", 4, 8 + s * 2)
    c.e(X, y - 50 * k, 14, 14, GOLD, 4)


def t_juice(c, y, k, s):
    c.r(X - 40, y - 12, 80, 14, WOOD, 3)
    for i in range(s):
        x = X + (i - (s - 1) / 2) * 27
        c.p([(x - 12, y - 46 * k), (x + 12, y - 46 * k), (x + 8, y - 12), (x - 8, y - 12)], ("#ff9a2e", "#ff5a7a", "#b0e04a")[i], 4)
        c.limb(f"M{x + 2} {y - 44 * k} l6 -20", RED, 4)
        c.e(x - 10, y - 48 * k, 9, 9, ("#ffc04a", "#d9203a", "#8fd05a")[i], 3)


def t_glass(c, y, k, s):
    r = (18 + s * 4) * k
    c.limb(f"M{X - 26} {y + 2} L{X - 4} {y - 26 * k}", WOOD, 9)
    c.e(X + 10, y - 26 * k - r * .7, r, r, "#cfeeff", 6)
    c.d(f"M{X + 10 - r * .55} {y - 26 * k - r * .8} q{r * .2} {-r * .5} {r * .7} {-r * .5}", "none", 5, WHITE)


def t_pit(c, y, k, s):
    c.limb(f"M{X - 34} {y} L{X - 6} {y - 56 * k} M{X + 34} {y} L{X + 6} {y - 56 * k} M{X - 22} {y - 22 * k} H{X + 22}", WOOD, 7)
    c.e(X, y - 60 * k, 13 + s * 3, 13 + s * 3, STEEL)
    c.e(X, y - 60 * k, 5, 5, INK, 0)
    c.limb(f"M{X} {y - 50 * k} V{y - 14}", INK, 3)
    c.r(X - 11, y - 18, 22, 16, ("#6a6058", GOLD, "#8ff5ff")[s - 1], 3, 4)


def t_banner(c, y, k, s):
    for i in range(s):
        x = X + (i - (s - 1) / 2) * 30
        c.limb(f"M{x} {y} V{y - 62 * k}", WOOD, 5)
        c.p([(x, y - 62 * k), (x + 30, y - 52 * k), (x, y - 40 * k)], ("#c04a5a", "#5a8ad0", GOLD)[i], 4)
    c.d(f"M{X - 16} {y - 28} H{X + 16} V{y - 12} Q{X + 12} {y + 6} {X} {y + 12} Q{X - 12} {y + 6} {X - 16} {y - 12} Z", STEEL, 5)


def t_mill(c, y, k, s):
    c.p([(X - 30, y + 2), (X, y - 34 * k), (X + 30, y + 2)], RED)
    for i in range(4):
        def sail():
            c.limb(f"M0 0 V{-50 * k}", WOOD, 5)
            c.r(2, -50 * k, 14 + s, 38 * k, WHITE, 2, 4)
        c.group(f"translate({X} {y - 22 * k}) rotate({i * 90 + 20})", sail)
    c.e(X, y - 22 * k, 7, 7, GOLD, 4)


def t_hose(c, y, k, s):
    c.limb(f"M{X} {y} V{y - 40 * k}", RED, 14)
    for i in range(s):
        side = (1, -1, 1)[i]
        h = y - (40 + (20 if i == 2 else 0)) * k
        c.limb(f"M{X} {h} L{X + side * 28} {h - 8 * k}", GOLD, 9)
        c.e(X + side * 42, h - 12 * k, 8, 8, "#9ae0ff", 4)
        c.e(X + side * 54, h - 6 * k, 5, 5, "#9ae0ff", 3)
    c.e(X, y - 44 * k, 13, 11, GOLD, 5)


def t_bell(c, y, k, s):
    c.limb(f"M{X - 32} {y} V{y - 50 * k} M{X + 32} {y} V{y - 50 * k}", WOOD, 7)
    c.p([(X - 42, y - 48 * k), (X, y - (70 + s * 5) * k), (X + 42, y - 48 * k)], "#5a8ad0")
    c.d(f"M{X - 20} {y - 10} Q{X - 14} {y - 16} {X - 13} {y - 28 * k} Q{X} {y - 50 * k} {X + 13} {y - 28 * k} Q{X + 14} {y - 16} {X + 20} {y - 10} Z", GOLD)
    c.e(X, y - 7, 6, 6, INK, 0)


def t_tesla(c, y, k, s):
    c.limb(f"M{X} {y} V{y - 44 * k}", STEEL, 12)
    for i in range(1 + s):
        c.e(X, y - (8 + i * 12) * k, 22 - i * 3, 6, "#d8843a", 4)
    c.glow(X, y - 56 * k, 40, "#fff27a")
    c.e(X, y - 56 * k, (18 + s * 4) * k, 13 * k, "#c8d4dc", 5)
    for i in range(s):
        d = (1, -1, 1)[i]
        z = y - (56 + (24 if i == 2 else 0)) * k
        c.p([(X + d * 22, z - 4), (X + d * 40, z - 16), (X + d * 38, z - 6), (X + d * 58, z + 4), (X + d * 40, z + 4), (X + d * 42, z - 4)], "#fff27a", 3)


def t_dragon(c, y, k, s):
    col = ("#7fc48a", "#e8743a", "#a8402e")[s - 1]
    q = (.55 + s * .15) * k
    for d in (-1, 1):
        c.d(f"M{X} {y - 30 * q} Q{X + d * 34 * q} {y - 104 * q} {X + d * 70 * q} {y - 74 * q} Q{X + d * 52 * q} {y - 56 * q} {X + d * 54 * q} {y - 30 * q} Q{X + d * 28 * q} {y - 40 * q} {X} {y - 10} Z", shade(col, .75))
    c.e(X, y - 24 * q, 24 * q, 28 * q, col)
    c.e(X + 6, y - 66 * q, 22 * q, 19 * q, col)
    c.e(X + 26 * q, y - 60 * q, 14 * q, 10 * q, col, 4)
    c.eye(X + 8, y - 70 * q, 5)
    c.p([(X - 10, y - 80 * q), (X - 18, y - 104 * q), (X + 4, y - 84 * q)], WHITE, 4)


BODIES = {k[2:]: v for k, v in globals().items() if k.startswith("b_")}

# family: (body, color, second color, top)
TOWERS = {
    "army": ("box", "#8fa4b4", "#5a7284", t_turret),
    "anime": ("stone", "#c8b8e0", "#9a7ad0", t_crystal("#b46cf0")),
    "windup": ("round", "#ffb030", "#e8643a", t_anvil),
    "archers": ("wood", "#8a6a3f", "#5f8f4a", t_bow),
    "balloons": ("round", "#8fd0f8", "#ff8fc0", t_balloon),
    "bees": ("blob", "#f0b840", "#d8963a", t_bees),
    "birds": ("post", "#9a7248", "#7fc48a", t_nest),
    "builders": ("wood", "#e8a82e", "#d88a1e", t_crane),
    "cacti": ("round", "#d89a5a", "#b8643a", t_cactus),
    "candy": ("box", "#c8844a", "#b8703a", t_candy),
    "cats": ("post", "#d8b888", "#e08a9a", t_cat),
    "chess": ("stone", "#f0e6d0", "#5a4a4a", t_crown),
    "circus": ("round", "#fdfaf0", RED, t_tent),
    "cowboys": ("wood", "#9a6636", "#7a4a26", t_barrel),
    "custom": ("wood", "#b89060", "#e8dcc0", t_canvas),
    "dinos": ("cone", "#7a5a4a", "#ff7a2e", t_lava),
    "dogs": ("box", "#c89058", "#e0b078", t_dog),
    "garden": ("plant", "#5f9a4a", "#7fc45a", t_flower),
    "ghosts": ("stone", "#8a86a8", "#5f5a80", t_ghost),
    "monsters": ("box", "#7a5230", "#8f6238", t_monster),
    "mushrooms": ("round", "#f0e4cc", "#dcc8a0", t_shroom),
    "ninjas": ("pagoda", "#e8dcc8", "#3a3a4a", t_shuriken),
    "ocean": ("round", "#fdfaf0", "#3f9ae0", t_lamp),
    "orchestra": ("pipes", "#e8c050", "#7a3f2a", t_note),
    "pirates": ("wood", "#8a5a34", "#5f3d24", t_mast),
    "raccoons": ("box", "#7f8a7a", "#9a8a6a", t_junk),
    "racers": ("wood", "#b9c4cf", RED, t_lights),
    "skeletons": ("post", "#ece4d0", "#b8ac94", t_skull),
    "slimes": ("cone", "#8a94a4", "#7fe05a", t_goo),
    "snow": ("stone", "#bfe0f4", "#eef8ff", t_ice),
    "soup": ("box", "#e8c8a0", "#d8845a", t_soup),
    "vikings": ("wood", "#7a5230", "#a8743c", t_axe),
    "weather": ("stone", "#a8b8cc", "#7f94b0", t_storm),
    "witches": ("stone", "#6a5a8a", "#54486e", t_witch),
    "zombies": ("stone", "#7a8a72", "#5a6a4a", t_grave),
    "vampires": ("stone", "#5a4a68", "#8a1f3a", t_bat),
    "appliances": ("box", "#e8f0f4", "#a8c4d8", t_pylon),
    "games": ("box", "#fdfaf0", "#d9434a", t_cards),
    "disco": ("round", "#5a2a8a", "#ff5ad0", t_mirror),
    "pajamas": ("post", "#b89060", "#7f8ad8", t_bed),
    "turtles": ("cone", "#7a9a6a", "#8fd0e0", t_turtle),
    "cavemen": ("blob", "#a89878", "#8a7a60", t_tusk),
    "fireworks": ("wood", "#d9434a", "#33447a", t_rockets),
    "scientists": ("round", "#e8f4f4", "#4ad0c0", t_laser),
    "doctors": ("round", "#fdfdff", "#5ac0e8", t_cross),
    "safari": ("plant", "#7a5a3a", "#6fae4a", t_treehouse),
    "ants": ("cone", "#a8784a", "#6a4a2e", t_ants),
    "space": ("round", "#c8d0e8", "#4a5ad8", t_scope),
    "sports": ("wood", "#c8ccd4", "#3a8ae0", t_score),
    "movies": ("box", "#8a2f3a", "#c8a45a", t_projector),
    "office": ("box", "#a8b8d0", "#8a9ab8", t_office),
    "fastfood": ("round", "#fdfaf0", RED, t_burger),
    "egypt": ("cone", "#e8c070", "#c89a4a", t_sun),
    "fruits": ("plant", "#8a6a3a", "#7fc45a", t_juice),
    "detectives": ("box", "#a86a4a", "#33447a", t_glass),
    "miners": ("wood", "#8a6a4a", "#6a6058", t_pit),
    "knights": ("stone", "#b0b4bc", "#8a909c", t_banner),
    "farm": ("round", "#f4ecd8", "#a83a2e", t_mill),
    "firefighters": ("box", "#d9534a", "#f4ecd8", t_hose),
    "holy": ("stone", "#f0e6cc", "#d8c8a0", t_bell),
    "electric": ("wood", "#8a98a8", "#33406a", t_tesla),
    "dragons": ("stone", "#8a7a74", "#6a5a58", t_dragon),
}


def draw(fam, s):
    body, a, b, top = TOWERS[fam]
    c = Pic(160, 240)
    y = {1: 134, 2: 116, 3: 98}[s]
    if s == 3:
        c.p([(X - 64, FOOT + 2), (X - 54, FOOT - 14), (X + 54, FOOT - 14), (X + 64, FOOT + 2)], shade(b, .8))
    BODIES[body](c, y, s, a, b)
    if s >= 2:   # a sash of gold for the better ones
        c.star(X - 34, FOOT - 22, 11 + s)
    if s == 3:
        c.star(X + 34, FOOT - 22, 14)
    top(c, y, (.86, .96, 1.05)[s - 1], s)
    c.save(f"structures/tower_{fam}_{s}.svg")


if __name__ == "__main__":
    for name in sys.argv[1:] or TOWERS:
        for stage in (1, 2, 3):
            draw(name, stage)
