#!/usr/bin/env python3
"""Placeholder art for the 20 families of Dec 26: one SVG per creature, hero
and painting, on the pen of placeholder_art.py.

    python3 tools/placeholder_art_more.py              # every family
    python3 tools/placeholder_art_more.py cats ocean   # only these

A creature is a body (BODIES), a color and a few extras: a hat (HATS),
something to hold (HOLDS) and marks of rank that grow with the level, 1 to 4.
LOOKS lists them family by family. Creatures face right and stand on the
bottom edge of a 192 x 192 picture.
"""
import math
import sys

import placeholder_art as base
from placeholder_art import GOLD, INK, SKIN, STEEL, WHITE, WOOD, Pic, tier_marks

DARK = "#3a3a44"
RED = "#d9434a"
STONE = "#9aa0a8"


def shade(col, k):
    """The color, darker below 1 and lighter above."""
    v = [int(col[i:i + 2], 16) for i in (1, 3, 5)]
    v = [int(x * k) if k <= 1 else int(x + (255 - x) * (k - 1)) for x in v]
    return "#%02x%02x%02x" % tuple(max(0, min(255, x)) for x in v)


# --- things on heads (x, y is the top of the head) ----------------------------

def h_crown(c, x, y, col): c.crown(x, y + 6, 1.1)


def h_top(c, x, y, col):
    c.r(x - 22, y - 34, 44, 38, col, 3)
    c.r(x - 22, y - 8, 44, 9, RED, 0, 3)
    c.r(x - 36, y, 72, 9, col, 4)


def h_witch(c, x, y, col):
    c.p([(x - 26, y + 4), (x - 12, y - 46), (x + 14, y - 34), (x + 4, y - 24), (x + 28, y + 4)], col)
    c.e(x, y + 6, 44, 9, col)


def h_brim(c, x, y, col):
    c.d(f"M{x - 22} {y + 4} Q{x - 20} {y - 26} {x - 4} {y - 18} Q{x + 18} {y - 28} {x + 24} {y + 4} Z", col)
    c.e(x, y + 6, 46, 9, col)


def h_hard(c, x, y, col):
    c.d(f"M{x - 30} {y + 10} Q{x - 28} {y - 22} {x} {y - 22} Q{x + 28} {y - 22} {x + 30} {y + 10} Z", col)
    c.r(x - 6, y - 26, 12, 30, col, 4, 4)
    c.r(x - 34, y + 6, 74, 8, col, 4)


def h_helm(c, x, y, col):
    c.d(f"M{x - 32} {y + 24} Q{x - 34} {y - 16} {x} {y - 18} Q{x + 34} {y - 16} {x + 32} {y + 10} L{x - 4} {y + 12} L{x - 6} {y + 28} Z", col)


def h_horns(c, x, y, col):
    c.d(f"M{x - 24} {y + 4} Q{x - 52} {y - 4} {x - 44} {y - 34} Q{x - 34} {y - 14} {x - 18} {y - 10} Z", WHITE)
    c.d(f"M{x + 24} {y + 4} Q{x + 52} {y - 4} {x + 44} {y - 34} Q{x + 34} {y - 14} {x + 18} {y - 10} Z", WHITE)
    c.d(f"M{x - 30} {y + 12} Q{x - 28} {y - 20} {x} {y - 20} Q{x + 28} {y - 20} {x + 30} {y + 12} Z", col)


def h_band(c, x, y, col):
    c.r(x - 32, y + 8, 64, 11, col, 3)
    c.p([(x - 30, y + 10), (x - 56, y + 2), (x - 50, y + 24)], col, 4)


def h_hood(c, x, y, col):
    c.d(f"M{x - 34} {y + 52} Q{x - 46} {y - 14} {x} {y - 14} Q{x + 34} {y - 10} {x + 32} {y + 18} Q{x + 4} {y + 2} {x - 10} {y + 18} Q{x - 16} {y + 34} {x - 10} {y + 56} Z", col)


def h_cap(c, x, y, col):
    c.d(f"M{x - 28} {y + 12} Q{x - 26} {y - 16} {x} {y - 16} Q{x + 28} {y - 14} {x + 28} {y + 10} Z", col)
    c.r(x + 14, y + 6, 34, 8, shade(col, 0.7), 4, 4)


def h_nurse(c, x, y, col):
    c.r(x - 24, y - 14, 48, 22, WHITE)
    c.r(x - 3, y - 11, 6, 16, RED, 0, 0)
    c.r(x - 8, y - 6, 16, 6, RED, 0, 0)


def h_hair(c, x, y, col):
    for dx, dy, r in ((-30, 14, 16), (-22, -4, 16), (0, -10, 17), (20, -2, 15)):
        c.e(x + dx, y + dy, r, r, col)


def h_bun(c, x, y, col):
    c.e(x - 4, y - 14, 13, 12, col)
    c.d(f"M{x - 32} {y + 26} Q{x - 36} {y - 10} {x} {y - 10} Q{x + 32} {y - 8} {x + 30} {y + 14} Q{x} {y - 2} {x - 18} {y + 14} Z", col)


def h_long(c, x, y, col):
    c.d(f"M{x - 28} {y + 74} Q{x - 54} {y + 20} {x - 28} {y - 6} Q{x} {y - 22} {x + 30} {y - 2} L{x + 30} {y + 14} Q{x} {y} {x - 14} {y + 18} Q{x - 12} {y + 50} {x - 28} {y + 74} Z", col)


def h_flower(c, x, y, col):
    for k in range(6):
        a = k * math.tau / 6
        c.e(x - 14 + math.cos(a) * 12, y + math.sin(a) * 12, 8, 8, col, 3)
    c.e(x - 14, y, 7, 7, GOLD, 3)


def h_fez(c, x, y, col):
    c.p([(x - 18, y + 6), (x - 13, y - 24), (x + 13, y - 24), (x + 18, y + 6)], col)
    c.d(f"M{x} {y - 24} L{x + 24} {y - 14}", "none", 4, GOLD)


def h_flame(c, x, y, col):
    c.d(f"M{x - 16} {y + 6} Q{x - 24} {y - 20} {x} {y - 44} Q{x + 4} {y - 26} {x + 16} {y - 22} Q{x + 24} {y - 4} {x + 12} {y + 6} Z", "#ff9a2e")
    c.e(x, y - 4, 7, 10, "#ffe36e", 0)


def h_goggles(c, x, y, col):
    c.r(x - 32, y + 10, 64, 8, DARK, 2, 0)
    c.e(x + 6, y + 14, 12, 11, "#9fe8ff", 4)
    c.e(x + 24, y + 14, 9, 10, "#9fe8ff", 4)


HATS = {k[2:]: v for k, v in globals().items() if k.startswith("h_")}


# --- things in hands (x, y is the hand) ---------------------------------------

def w_sword(c, x, y, s, col):
    c.p([(x - 4, y - 8), (x + 26 * s, y - 62 * s), (x + 38 * s, y - 64 * s), (x + 34 * s, y - 52 * s), (x + 8, y + 2)], col or STEEL)
    c.limb(f"M{x - 12} {y - 12} L{x + 14} {y + 8}", GOLD, 5)


def w_axe(c, x, y, s, col):
    c.limb(f"M{x - 10} {y + 20} L{x + 20 * s} {y - 56 * s}", WOOD, 7)
    c.d(f"M{x + 16 * s} {y - 60 * s} Q{x + 50 * s} {y - 62 * s} {x + 48 * s} {y - 22 * s} Q{x + 34 * s} {y - 34 * s} {x + 10 * s} {y - 30 * s} Z", col or STEEL)


def w_hammer(c, x, y, s, col):
    c.limb(f"M{x - 8} {y + 20} L{x + 14 * s} {y - 50 * s}", WOOD, 7)
    c.r(x - 10 * s, y - 74 * s, 54 * s, 30 * s, col or STONE, 5)


def w_club(c, x, y, s, col):
    c.d(f"M{x - 6} {y + 8} L{x + 14 * s} {y - 60 * s} Q{x + 34 * s} {y - 72 * s} {x + 40 * s} {y - 48 * s} L{x + 8} {y + 10} Z", col or WOOD)


def w_staff(c, x, y, s, col):
    c.limb(f"M{x + 4} {y + 58} L{x + 12} {y - 52 * s}", WOOD, 7)
    c.glow(x + 12, y - 58 * s, 26 * s, col or GOLD)
    c.e(x + 12, y - 58 * s, 12 * s, 12 * s, col or GOLD)


def w_bow(c, x, y, s, col): base.bow(c, x, y, 0.8 * s, col or WOOD)


def w_gun(c, x, y, s, col):
    c.limb(f"M{x - 34} {y + 10} L{x - 6} {y}", WOOD, 11)
    c.limb(f"M{x - 8} {y} L{x + 42 * s} {y - 10 * s}", col or "#5b6470", 8)


def w_pistol(c, x, y, s, col):
    c.limb(f"M{x - 2} {y + 6} L{x + 2} {y - 8}", WOOD, 8)
    c.limb(f"M{x} {y - 10} L{x + 28 * s} {y - 12}", col or "#5b6470", 7)


def w_shield(c, x, y, s, col):
    c.e(x + 6, y + 4, 24 * s, 34 * s, col or WOOD, 6)
    c.e(x + 6, y + 4, 8 * s, 11 * s, GOLD, 4)


def w_wall(c, x, y, s, col):
    c.r(x - 10, y - 42 * s, 36 * s, 92 * s, col or STEEL, 5, 6)
    for k in range(3):
        c.d(f"M{x - 6} {y - 18 * s + k * 24 * s} L{x + 22 * s} {y - 18 * s + k * 24 * s}", "none", 4)


def w_mug(c, x, y, s, col):
    c.r(x - 6, y - 26, 30 * s, 30 * s, col or WOOD, 4)
    c.e(x + 8 * s, y - 28, 18 * s, 8, WHITE, 4)


def w_pie(c, x, y, s, col):
    c.p([(x - 14, y - 10), (x + 32 * s, y - 10), (x + 22 * s, y + 4), (x - 6, y + 4)], "#d59a55", 4)
    c.e(x + 9 * s, y - 14, 22 * s, 13, col or WHITE, 4)
    c.e(x + 9 * s, y - 28, 5, 5, RED, 3)


def w_flask(c, x, y, s, col):
    c.d(f"M{x + 2} {y - 40 * s} L{x + 14} {y - 40 * s} L{x + 14} {y - 26 * s} Q{x + 34 * s} {y - 6} {x + 20 * s} {y + 4} L{x - 6} {y + 4} Q{x - 18 * s} {y - 6} {x + 2} {y - 26 * s} Z", col or "#8ff05a")


def w_flag(c, x, y, s, col):
    c.limb(f"M{x} {y + 20} L{x + 6} {y - 64 * s}", WOOD, 6)
    for i in range(4):
        for j in range(3):
            c.r(x + 8 + i * 12, y - 64 * s + j * 12, 12, 12, WHITE if (i + j) % 2 else (col or INK), 0, 2)


def w_wrench(c, x, y, s, col):
    c.limb(f"M{x - 6} {y + 14} L{x + 22 * s} {y - 44 * s}", col or STEEL, 11)
    c.d(f"M{x + 12 * s} {y - 50 * s} L{x + 12 * s} {y - 70 * s} M{x + 34 * s} {y - 44 * s} L{x + 46 * s} {y - 60 * s}", "none", 12)


def w_lantern(c, x, y, s, col):
    c.d(f"M{x} {y} L{x + 14} {y + 10}", "none", 4)
    c.glow(x + 16, y + 28, 32 * s, col or GOLD)
    c.r(x + 4, y + 12, 25, 32, col or GOLD, 5)


def w_book(c, x, y, s, col):
    c.p([(x - 14, y - 26), (x + 10, y - 16), (x + 34, y - 30), (x + 34, y + 4), (x + 10, y + 16), (x - 14, y + 6)], col or "#8a5ac0")
    c.d(f"M{x + 10} {y - 16} L{x + 10} {y + 16}", "none", 4)


def w_ball(c, x, y, s, col):
    c.glow(x + 14, y - 10, 34 * s, col or GOLD)
    c.e(x + 14, y - 10, 19 * s, 19 * s, col or GOLD)
    c.e(x + 8, y - 17, 5, 4, WHITE, 0)


def w_claws(c, x, y, s, col):
    for k in (-10, 0, 10):
        c.p([(x + 2, y + k - 5), (x + 26 * s, y + k + 4), (x + 2, y + k + 6)], col or WHITE, 3)


def w_star(c, x, y, s, col): c.star(x + 18, y - 6, 22 * s, col or STEEL, 4, 4)


def w_harp(c, x, y, s, col):
    c.d(f"M{x - 4} {y + 12} L{x + 6} {y - 48 * s} Q{x + 26} {y - 30 * s} {x + 40 * s} {y - 40 * s} L{x + 24} {y + 10} Z", col or GOLD)
    for k in (10, 18, 26):
        c.d(f"M{x + k} {y - 26 * s} L{x + k - 4} {y + 4}", "none", 2)


def w_lolly(c, x, y, s, col):
    c.limb(f"M{x} {y + 20} L{x + 8} {y - 30 * s}", WHITE, 5)
    c.e(x + 10, y - 48 * s, 24 * s, 24 * s, col or "#ff6fae")
    c.d(f"M{x + 10} {y - 48 * s} Q{x + 20} {y - 60 * s} {x + 24 * s} {y - 44 * s} Q{x + 8} {y - 28 * s} {x - 4} {y - 48 * s}", "none", 4, WHITE)


def w_umbrella(c, x, y, s, col):
    c.limb(f"M{x} {y + 16} L{x + 6} {y - 44 * s}", WOOD, 5)
    c.d(f"M{x - 34 * s} {y - 40 * s} Q{x + 6} {y - 96 * s} {x + 46 * s} {y - 40 * s} Z", col or RED)


def w_broom(c, x, y, s, col):
    c.limb(f"M{x - 20} {y + 40} L{x + 18} {y - 40 * s}", WOOD, 7)
    c.p([(x + 10, y - 38 * s), (x + 26, y - 34 * s), (x + 50 * s, y - 74 * s), (x + 14 * s, y - 84 * s)], col or "#e0b45a")


HOLDS = {k[2:]: v for k, v in globals().items() if k.startswith("w_")}


# --- bodies: (c, lv, col, o); each returns head top and hand --------------------

def b_person(c, lv, col, o):
    x, y = base.person(c, col, o.get("pants", "#4a3a2e"), 1 if o.get("plain") else lv, o.get("skin", SKIN), o.get("cape", ""))
    if o.get("beard"):
        c.d("M78 70 Q84 112 110 106 Q130 98 128 70 Q112 82 78 70 Z", o["beard"])
    if o.get("bones"):
        for k in range(3):
            c.d(f"M76 {104 + k * 13} L112 {104 + k * 13}", "none", 5)
        c.r(98, 76, 26, 8, WHITE, 2, 3)
    return (98, 30), (x, y)


def b_furry(c, lv, col, o):
    """An animal on two legs: ears by kind, a muzzle and a tail."""
    c.limb("M70 146 Q30 146 30 104", col, 14)
    if o.get("ringed"):
        c.d("M31 118 L31 110 M40 140 L36 134", "none", 15, DARK)
    x, y = base.person(c, o.get("shirt", col), col, 1 if o.get("plain") else lv, col, o.get("cape", ""))
    if "shirt" not in o:
        c.e(94, 124, 18, 22, shade(col, 1.5), 0)
    ear = o.get("ears", "cat")
    if ear == "cat":
        c.p([(70, 46), (66, 10), (92, 30)], col)
        c.p([(104, 30), (126, 8), (126, 44)], col)
    elif ear == "round":
        c.e(72, 32, 12, 12, col)
        c.e(120, 30, 12, 12, col)
    elif ear == "bunny":
        c.e(82, 14, 9, 26, col)
        c.e(108, 14, 9, 26, col)
    elif ear == "fin":
        c.p([(78, 36), (72, 2), (110, 30)], col)
    if o.get("mask"):
        c.d("M82 60 Q110 42 130 58 Q126 72 106 70 Q92 72 82 60 Z", DARK, 0)
        c.eye(104, 59, 6)
        c.eye(120, 59, 6)
    if o.get("stripes"):
        c.d("M72 60 L84 62 M74 74 L86 72 M88 32 L92 42 M100 28 L102 40 M70 112 L82 114 M70 128 L82 128", "none", 6, DARK)
    c.e(118, 74, 15, 10, shade(col, 1.6), 4)
    c.e(127, 69, 5, 4, INK, 0)
    if o.get("fangs"):
        c.p([(110, 82), (114, 98), (118, 82)], WHITE, 3)
        c.p([(120, 82), (124, 98), (128, 80)], WHITE, 3)
    if o.get("mane"):
        for k in range(7):
            a = math.pi * (0.55 + k * 0.17)
            c.e(92 + math.cos(a) * 34, 60 - math.sin(a) * 30, 13, 13, o["mane"], 4)
    return (98, 26), (x, y)


def b_blob(c, lv, col, o):
    w, h = 44 + lv * 9, 36 + lv * 9
    if o.get("legs"):
        c.limb("M78 160 L76 180 L88 181", o["legs"], 10)
        c.limb("M112 160 L114 180 L126 181", o["legs"], 10)
    bottom = 168 if o.get("legs") else 182
    c.d(f"M{96 - w} {bottom} Q{96 - w - 4} {bottom - 2 * h} 96 {bottom - 2 * h} Q{96 + w + 4} {bottom - 2 * h} {96 + w} {bottom} Q96 {bottom + 8} {96 - w} {bottom} Z", col, op=o.get("op", 1.0))
    c.d(f"M{96 - w * .55} {bottom - h * 1.45} Q{96 - w * .3} {bottom - h * 1.8} {96 - w * .05} {bottom - h * 1.82}", "none", 7, shade(col, 1.6))
    cy = bottom - h * 1.05
    for px, py in ((-.6, .3), (-.2, .62), (.45, .7), (-.45, -.25)) if o.get("dots") else ():
        c.e(96 + px * w, bottom - h + py * h * .8, 7, 7, o["dots"], 3)
    if o.get("spines"):
        for k in range(12):
            a = math.pi * (0.04 + k * 0.084)
            px, py = 96 + math.cos(a) * w, bottom - h * .7 - math.sin(a) * h * 1.25
            c.d(f"M{px:.0f} {py:.0f} L{px + math.cos(a) * 15:.0f} {py - math.sin(a) * 15:.0f}", "none", 4, o["spines"])
    c.eye(104, cy, 8, lv > 2)
    c.eye(124, cy, 8, lv > 2)
    c.d(f"M104 {cy + 18} Q116 {cy + 26} 128 {cy + 16}", "none", 5)
    return (96, bottom - 2 * h + 4), (96 + w - 6, bottom - h * .7)


def b_mushroom(c, lv, col, o):
    s = 0.86 + 0.1 * lv
    top = 182 - 150 * s
    c.d(f"M{96 - 26 * s} {182 - 84 * s} Q{96 - 38 * s} 184 96 183 Q{96 + 38 * s} 184 {96 + 26 * s} {182 - 84 * s} Z", o.get("stem", "#f2e6cf"))
    c.d(f"M{96 - 66 * s} {182 - 78 * s} Q{96 - 60 * s} {top} 96 {top} Q{96 + 60 * s} {top} {96 + 66 * s} {182 - 78 * s} Q96 {182 - 60 * s} {96 - 66 * s} {182 - 78 * s} Z", col)
    for px, py, r in ((-36, 104, 10), (-6, 126, 12), (28, 108, 9)):
        c.e(96 + px * s, 182 - py * s, r * s, r * s, o.get("dots", WHITE), 3)
    if o.get("glow"):
        c.glow(96, 182 - 88 * s, 74 * s, o["glow"])
    c.eye(104, 182 - 46 * s, 7, lv > 2)
    c.eye(120, 182 - 46 * s, 7, lv > 2)
    c.limb(f"M{96 + 28 * s} {182 - 34 * s} L{96 + 48 * s} {182 - 38 * s}", o.get("stem", "#f2e6cf"), 9)
    return (96, top + 4), (96 + 50 * s, 182 - 38 * s)


def b_cactus(c, lv, col, o):
    s = 0.8 + 0.08 * lv
    c.limb(f"M96 112 L{96 - 48 * s} 112 L{96 - 48 * s} {112 - 40 * s}", col, 20 * s)
    c.limb(f"M96 126 L{96 + 50 * s} 126 L{96 + 50 * s} {126 - 34 * s}", col, 20 * s)
    c.r(96 - 32 * s, 184 - 158 * s, 64 * s, 158 * s, col, 30 * s)
    for px, py in ((-20, 40), (4, 30), (20, 62), (-14, 96), (12, 120), (-6, 140), (-22, 130)):
        c.d(f"M{96 + px * s - 5:.0f} {184 - py * s - 5:.0f} l10 10 m0 -10 l-10 10", "none", 3, shade(col, 1.7))
    c.eye(102, 184 - 112 * s, 7, lv > 1)
    c.eye(118, 184 - 112 * s, 7, lv > 1)
    return (96, 184 - 158 * s + 6), (96 + 52 * s, 96)


def b_pillar(c, lv, col, o):
    """A chess piece: a foot, a waist and a top by kind."""
    s = 0.84 + 0.07 * lv
    c.r(96 - 46 * s, 166, 92 * s, 17, col, 6)
    c.d(f"M{96 - 34 * s} 166 Q{96 - 10 * s} 130 {96 - 22 * s} {182 - 92 * s} L{96 + 22 * s} {182 - 92 * s} Q{96 + 10 * s} 130 {96 + 34 * s} 166 Z", col)
    y = 182 - 92 * s
    top = o.get("top", "ball")
    if top == "rook":
        c.p([(96 - 34 * s, y), (96 - 36 * s, y - 56 * s), (96 - 18 * s, y - 56 * s), (96 - 18 * s, y - 42 * s), (96 - 8 * s, y - 42 * s), (96 - 8 * s, y - 56 * s),
             (96 + 8 * s, y - 56 * s), (96 + 8 * s, y - 42 * s), (96 + 18 * s, y - 42 * s), (96 + 18 * s, y - 56 * s), (96 + 36 * s, y - 56 * s), (96 + 34 * s, y)], col)
        eye = y - 20 * s
    elif top == "horse":
        c.d(f"M{96 - 26 * s} {y} Q{96 - 40 * s} {y - 70 * s} {96 + 4 * s} {y - 78 * s} L{96 + 12 * s} {y - 64 * s} L{96 + 52 * s} {y - 34 * s} L{96 + 42 * s} {y - 18 * s} L{96 + 14 * s} {y - 26 * s} L{96 + 26 * s} {y} Z", col)
        c.d(f"M{96 - 28 * s} {y - 20 * s} L{96 - 14 * s} {y - 24 * s} M{96 - 26 * s} {y - 42 * s} L{96 - 10 * s} {y - 42 * s}", "none", 6, shade(col, .6))
        eye = y - 50 * s
    elif top == "mitre":
        c.d(f"M{96 - 28 * s} {y - 4} Q{96 - 34 * s} {y - 50 * s} 96 {y - 78 * s} Q{96 + 34 * s} {y - 50 * s} {96 + 28 * s} {y - 4} Z", col)
        c.d(f"M{96 + 4 * s} {y - 60 * s} L{96 + 18 * s} {y - 40 * s}", "none", 6)
        eye = y - 24 * s
    else:
        c.e(96, y - 26 * s, 28 * s, 28 * s, col)
        eye = y - 26 * s
    c.r(96 - 32 * s, y - 6, 64 * s, 12, GOLD if lv > 2 else shade(col, .8), 5)
    c.eye(100, eye, 6, lv > 2)
    c.eye(114, eye, 6, lv > 2)
    c.limb(f"M{96 + 14 * s} {y + 22} L138 {y + 30}", col, 9)
    return (96, y - (56 if top == "rook" else 52 if top == "ball" else 74) * s + 4), (142, y + 30)


def b_plant(c, lv, col, o):
    """A flower or vegetable on a stem with leaves for arms."""
    s = 0.8 + 0.09 * lv
    c.limb(f"M92 180 Q84 140 96 {182 - 88 * s}", "#4f8f3c", 11)
    c.d(f"M90 158 Q46 160 {40 - lv * 2} 126 Q80 122 90 158 Z", "#6fb04a")
    c.d("M92 146 Q120 148 146 118 Q106 108 92 146 Z", "#6fb04a")
    y = 182 - 108 * s
    if o.get("petals"):
        for k in range(12):
            a = k * math.tau / 12
            c.e(98 + math.cos(a) * 40 * s, y + math.sin(a) * 40 * s, 14 * s, 14 * s, o["petals"], 4)
    if o.get("cob"):
        c.e(98, y, 28 * s, 48 * s, col)
        for i in range(3):
            for j in range(4):
                c.e(84 + i * 11, y - 26 * s + j * 16 * s, 4, 4, shade(col, .75), 0)
    else:
        c.e(98, y, 34 * s, 33 * s, col)
    c.eye(106, y - 3, 7, lv > 2)
    c.eye(122, y - 3, 7, lv > 2)
    return (98, y - 34 * s), (146, 118)


def b_tree(c, lv, col, o):
    s = 0.8 + 0.08 * lv
    c.limb(f"M80 {184 - 80 * s} L36 {184 - 92 * s}", col, 14)
    c.limb(f"M116 {184 - 76 * s} L152 {184 - 70 * s}", col, 14)
    c.d(f"M58 184 Q72 150 {96 - 30 * s} {184 - 118 * s} L{96 + 30 * s} {184 - 118 * s} Q120 150 138 184 Z", col)
    if o.get("leaves"):
        for dx, dy, r in ((-40, 118, 28), (38, 118, 28), (0, 138, 34), (-22, 142, 24), (24, 142, 24)):
            c.e(96 + dx * s, 184 - dy * s, r * s, r * s, o["leaves"])
    c.eye(100, 184 - 84 * s, 7, lv > 1)
    c.eye(118, 184 - 84 * s, 7, lv > 1)
    c.d(f"M96 {184 - 62 * s} Q110 {184 - 54 * s} 124 {184 - 64 * s}", "none", 5)
    return (96, 184 - 162 * s if o.get("leaves") else 184 - 118 * s), (154, 184 - 70 * s)


def b_cloud(c, lv, col, o):
    s = 0.7 + 0.1 * lv
    for dx, dy, r in ((-44, 0, 28), (44, 2, 28), (-20, -24, 32), (18, -28, 34), (0, 8, 36)):
        c.e(96 + dx * s, 92 + dy * s, r * s, r * s, col, 6)
    c.e(96, 94, 56 * s, 28 * s, col, 0)
    c.eye(104, 90, 8, True)
    c.eye(124, 90, 8, True)
    c.d("M106 112 Q116 104 126 112", "none", 5)
    drop = o.get("drop", "bolt")
    for k in range(1 + lv // 2):
        x = 66 + k * 30
        if drop == "bolt":
            c.p([(x + 12, 124), (x - 6, 152), (x + 4, 152), (x - 4, 180), (x + 22, 144), (x + 10, 144), (x + 24, 124)], GOLD, 4)
        else:
            c.d(f"M{x} 128 Q{x - 12} 150 {x} 154 Q{x + 12} 150 {x} 128 Z", "#5cb8f0", 4)
    return (96, 92 - 60 * s), (150, 108)


def b_drop(c, lv, col, o):
    s = 0.8 + 0.09 * lv
    c.d(f"M96 {182 - 146 * s} Q{96 - 62 * s} {182 - 60 * s} {96 - 46 * s} {182 - 22 * s} Q96 {188} {96 + 46 * s} {182 - 22 * s} Q{96 + 62 * s} {182 - 60 * s} 96 {182 - 146 * s} Z", col)
    c.e(78, 182 - 54 * s, 7, 13, WHITE, 0)
    c.eye(106, 182 - 52 * s, 8, lv > 2)
    c.eye(124, 182 - 52 * s, 8, lv > 2)
    return (96, 182 - 146 * s + 8), (96 + 50 * s, 182 - 40 * s)


def b_swirl(c, lv, col, o):
    n = 4 + lv
    for k in range(n):
        w = 14 + (k + 1) * (46 + lv * 6) / n
        c.e(96 + (7 if k % 2 else -7), 178 - k * 152 / n, w, 15, shade(col, 1 + k * .07), 5)
    c.eye(104, 178 - (n - 1) * 152 / n, 7, True)
    c.eye(122, 178 - (n - 1) * 152 / n, 7, True)
    if lv > 1:
        c.r(34, 92, 24, 16, WOOD, 3, 4)
    if lv > 2:
        c.r(140, 120, 26, 18, WHITE, 5, 4)
    return (96, 22), (150, 90)


def b_beast(c, lv, col, o):
    base.dog(c, col, shade(col, 1.5), False, o.get("ears", "up"), collar=o.get("collar", RED), spikes=lv > 1, angry=lv > 1)
    if o.get("stripes"):
        c.d("M60 88 L66 108 M80 82 L84 104 M100 84 L102 104", "none", 7, DARK)
    if o.get("horns"):
        c.d("M118 42 Q104 16 124 10 Q122 30 134 40 Z", WHITE)
        c.d("M146 40 Q152 14 168 16 Q160 32 158 44 Z", WHITE)
    if o.get("trunk"):
        c.limb("M160 74 Q186 90 176 128", col, 15)
        c.e(116, 70, 22, 28, col)
    if o.get("heads"):
        for x, y in ((104, 34), (160, 28)):
            c.limb(f"M128 90 L{x} {y + 12}", col, 16)
            c.e(x, y, 22, 19, col)
            c.eye(x + 8, y - 3, 6, True)
            c.p([(x + 8, y + 12), (x + 12, y + 22), (x + 16, y + 11)], WHITE, 3)
    if o.get("blanket"):
        c.d("M56 86 Q90 74 122 88 L118 126 Q90 134 60 126 Z", o["blanket"])
        c.star(90, 106, 12)
    if o.get("rider"):
        c.group("translate(52 -8) scale(.52)", lambda: BODIES["person"](c, lv, o["rider"], {}))
    return (134, 40), (170, 90)


def b_shell(c, lv, col, o):
    s = 0.82 + 0.08 * lv
    for x in (52, 84, 116):
        c.limb(f"M{x} 156 L{x + 2} 180", o.get("skin", "#7fb84a"), 14)
    c.limb("M130 136 Q152 130 150 108", o.get("skin", "#7fb84a"), 22)
    c.e(152, 98, 25, 22, o.get("skin", "#7fb84a"))
    c.eye(160, 94, 7, lv > 1)
    c.d(f"M{88 - 62 * s} 158 Q{88 - 60 * s} {158 - 100 * s} 88 {158 - 100 * s} Q{88 + 60 * s} {158 - 100 * s} {88 + 62 * s} 158 Z", col)
    c.p([(88, 158 - 84 * s), (110, 158 - 60 * s), (102, 158 - 30 * s), (74, 158 - 30 * s), (66, 158 - 60 * s)], shade(col, 1.3), 4)
    if o.get("palm"):
        c.limb(f"M88 {158 - 100 * s} Q96 40 92 26", WOOD, 7)
        for dx in (-34, 34, -20, 22):
            c.d(f"M92 26 Q{92 + dx * .6} 4 {92 + dx} 28 Q{92 + dx * .5} 20 92 26 Z", "#5fb04a", 4)
    return (152, 78), (176, 110)


def b_crab(c, lv, col, o):
    s = 0.74 + 0.08 * lv
    for x in (-1, 1):
        for k in range(3):
            c.limb(f"M{96 + x * 30} 150 L{96 + x * (54 + k * 9)} {152 + k * 10} L{96 + x * (60 + k * 9)} {168 + k * 6}", col, 7)
        c.limb(f"M{96 + x * 40} 132 L{96 + x * 66 * s} {108 - 14 * s}", col, 11)
        c.d(f"M{96 + x * 56 * s} {104 - 14 * s} Q{96 + x * 98 * s} {96 - 10 * s} {96 + x * 88 * s} {58 - 14 * s} L{96 + x * 72 * s} {82 - 14 * s} L{96 + x * 58 * s} {58 - 14 * s} Q{96 + x * 44 * s} {80 - 14 * s} {96 + x * 56 * s} {104 - 14 * s} Z", col)
    if o.get("spiral"):
        c.e(84, 104, 50, 44, o["spiral"])
        c.d("M84 104 Q98 92 104 108 Q98 130 74 122 Q54 100 78 82 Q112 72 122 104", "none", 5)
    c.e(96, 146, 52 * s, 32 * s, col)
    c.eye(88, 112 if not o.get("spiral") else 140, 8, lv > 1)
    c.eye(110, 112 if not o.get("spiral") else 140, 8, lv > 1)
    return (96, 100), (160, 90)


def b_fish(c, lv, col, o):
    s = 0.66 + 0.1 * lv
    c.p([(96 - 50 * s, 100), (96 - 92 * s, 100 - 38 * s), (96 - 84 * s, 100), (96 - 92 * s, 100 + 38 * s)], shade(col, .8))
    c.p([(80, 100 - 30 * s), (96, 100 - 66 * s), (116, 100 - 30 * s)], shade(col, .8))
    c.e(98, 100, 62 * s, 40 * s, col)
    if o.get("bands"):
        c.d(f"M84 {100 - 34 * s} Q76 100 84 {100 + 34 * s} M112 {100 - 34 * s} Q104 100 112 {100 + 34 * s}", "none", 10, o["bands"])
    if o.get("bill"):
        c.p([(98 + 54 * s, 92), (188, 96), (98 + 54 * s, 108)], STEEL, 4)
    c.eye(98 + 30 * s, 92, 8, lv > 1)
    if o.get("bowl"):
        c.e(100, 100, 62, 58, "#bfeaff", 5, .35)
        c.limb("M80 156 L78 180", DARK, 8)
        c.limb("M118 156 L120 180", DARK, 8)
    else:
        c.d("M60 170 Q80 160 100 170 T140 170", "none", 7, "#8fdcff")
    return (98, 100 - 40 * s), (98 + 54 * s, 112)


def b_squid(c, lv, col, o):
    s = 0.74 + 0.08 * lv
    for k in range(5):
        x = 66 + k * 15
        c.limb(f"M{x} 126 Q{x + (-14 if k % 2 else 14)} 156 {x + (k - 2) * 8} 180", col, 9)
    c.d(f"M{96 - 40 * s} 128 Q{96 - 48 * s} {128 - 100 * s} 96 {128 - 106 * s} Q{96 + 48 * s} {128 - 100 * s} {96 + 40 * s} 128 Q96 142 {96 - 40 * s} 128 Z", col, op=o.get("op", 1.0))
    c.eye(102, 108, 9, lv > 2)
    c.eye(124, 108, 9, lv > 2)
    return (96, 128 - 104 * s), (138, 130)


def b_bird(c, lv, col, o):
    s = 0.74 + 0.08 * lv
    leg = o.get("legs", 24)
    y = 178 - leg - 40 * s
    if not o.get("fly"):
        for x in (84, 106):
            c.limb(f"M{x} {y + 24} L{x + 2} 178 L{x + 14} 179", "#f0a03a", 6)
    c.p([(96 - 44 * s, y), (96 - 84 * s, y - 26 * s), (96 - 88 * s, y + 6), (96 - 74 * s, y + 24 * s)], shade(col, .75))
    if o.get("fan"):
        for k in range(7):
            a = math.pi * (.5 + k * .11)
            px, py = 84 + math.cos(a) * 78 * s, y - math.sin(a) * 78 * s
            c.d(f"M84 {y} L{px:.0f} {py:.0f}", "none", 9, o["fan"])
            c.e(px, py, 11, 11, o["fan"], 4)
            c.e(px, py, 5, 5, GOLD, 0)
    c.e(92, y, 50 * s, 38 * s, col)
    c.e(100, y + 10, 32 * s, 22 * s, o.get("belly", shade(col, 1.6)), 0)
    neck = o.get("neck", 0)
    if neck:
        c.limb(f"M{92 + 30 * s} {y - 12} L{92 + 40 * s} {y - 26 - neck}", shade(col, 1.6), 12)
    hx, hy = 92 + 40 * s, y - 30 * s - neck
    c.e(hx, hy, 25 * s, 24 * s, col)
    if o.get("comb"):
        for k in (-10, 0, 10):
            c.e(hx + k, hy - 26 * s, 7, 9, RED, 3)
    beak = o.get("beak", 1.0)
    c.p([(hx + 20 * s, hy - 8), (min(hx + 20 * s + 28 * beak, 189), hy + 4), (hx + 20 * s, hy + 12)], "#f0a03a", 4)
    c.eye(hx + 8, hy - 4, 7, lv > 1)
    if o.get("fly"):
        c.d(f"M96 {y + 4} Q{60 - lv * 6} {y - 92 * s} {26 - lv * 4} {y - 66 * s} Q{40 - lv * 3} {y - 18} 76 {y + 18} Z", shade(col, .85))
        c.d(f"M70 {y + 2} Q{30 - lv * 5} {y + 34 * s} {16 - lv * 3} {y + 62 * s} Q{64} {y + 60 * s} 108 {y + 22} Z", shade(col, .75))
    else:
        c.d(f"M{92 - 28 * s} {y - 10} Q{92 - 6} {y - 26 * s} {92 + 18 * s} {y - 4} Q88 {y + 34 * s} {92 - 28 * s} {y - 10} Z", shade(col, .85))
    if o.get("glow"):
        c.glow(92, y, 90, o["glow"])
    return (hx, hy - 24 * s), (hx + 30 * s, hy + 20)


def b_car(c, lv, col, o):
    tall = o.get("tall", 0)
    r = o.get("wheel", 18 + lv * 2)
    y = 176 - r - tall
    c.d(f"M18 {y + 8} L22 {y - 28} L58 {y - 32} L74 {y - 62} L120 {y - 62} L140 {y - 32} L176 {y - 22} L178 {y + 8} Z", col)
    c.p([(68, y - 34), (80, y - 55), (114, y - 55), (128, y - 34)], "#bfeaff", 4)
    c.r(16, y - 6, 164, 13, shade(col, .7), 5)
    c.e(168, y - 14, 7, 7, GOLD, 4)
    if o.get("flames"):
        c.d(f"M150 {y - 24} Q120 {y - 34} 90 {y - 18} Q112 {y - 16} 84 {y - 6} Q124 {y - 4} 150 {y - 8} Z", "#ff9a2e", 3)
    if o.get("rocket"):
        c.p([(20, y - 28), (-2, y - 14), (20, y)], "#ffb43a", 4)
    for x in (50, 146):
        c.e(x, 180 - r, r, r, DARK, 6)
        c.e(x, 180 - r, r * .45, r * .45, STEEL, 4)
    return (98, y - 62), (160, y - 40)


def b_bike(c, lv, col, o):
    c.group("translate(48 6) scale(.62)", lambda: BODIES["person"](c, 1, o["rider"], {}))
    c.limb("M46 150 L84 122 L122 126 L148 150", col, 13)
    c.limb("M122 126 L138 92 L154 90", DARK, 7)
    c.p([(40, 116), (92, 110), (96, 124), (54, 128)], col)
    for x in (46, 150):
        c.e(x, 152, 27, 27, DARK, 6)
        c.e(x, 152, 11, 11, STEEL, 4)
    return (108, 26), (154, 90)


def b_hut(c, lv, col, o):
    for x in (74, 116):
        c.limb(f"M{x} 128 L{x - 8} 154 L{x} 176 M{x - 14} 180 L{x} 176 L{x + 16} 180", "#f0a03a", 9)
    c.r(44, 66, 106, 66, col, 5)
    c.p([(28, 74), (104, 12), (168, 74)], o["roof"])
    c.r(58, 88, 24, 44, WOOD, 4)
    c.eye(108, 94, 10, True)
    c.eye(134, 94, 10, True)
    return (104, 14), (158, 100)


def b_cart(c, lv, col, o):
    """A siege piece: what LOADS names, on two to four wheels."""
    w = 56 + lv * 7
    LOADS[o.get("load", "cannon")](c, lv, col, o)
    c.r(92 - w, 132, w * 2, 22, o.get("deck", WOOD), 5)
    n = 2 if lv < 3 else 3
    for k in range(n):
        c.wheel(92 - w + 20 + k * (2 * w - 40) / (n - 1), 164, 18, o.get("wheel", WOOD))
    return (92, 40), (160, 90)


# --- what a siege piece carries (it stands on y = 132) --------------------------

def l_cannon(c, lv, col, o):
    c.e(76, 116, 28 + lv * 2, 28, col)
    c.p([(64, 88), (146 + lv * 6, 62 - lv * 4), (156 + lv * 6, 92 - lv * 4), (84, 132)], col)
    c.p([(140 + lv * 6, 58 - lv * 4), (152 + lv * 6, 54 - lv * 4), (164 + lv * 6, 92 - lv * 4), (150 + lv * 6, 98 - lv * 4)], o.get("trim", shade(col, .7)))
    if o.get("stripes"):
        c.d("M88 80 L102 122 M112 74 L124 114", "none", 10, o["stripes"])
    if o.get("fire"):
        c.d("M168 70 Q178 48 190 60 Q184 74 190 88 Q176 92 168 84 Z", "#ff9a2e", 4)


def l_pile(c, lv, col, o):
    n = 2 + lv
    r = o.get("r", 22)
    for row in range(1 + lv // 2):
        for k in range(n - row):
            x = 92 + (k - (n - row - 1) / 2) * r * 1.5
            c.e(x, 122 - row * r * 1.35, r, r, col if (k + row) % 2 == 0 else o.get("second", shade(col, .85)))
            if o.get("ring"):
                c.e(x, 122 - row * r * 1.35, r * .42, r * .42, o["ring"], 4)


def l_arm(c, lv, col, o):
    c.p([(54, 134), (84, 78), (98, 78), (124, 134)], o.get("frame", WOOD))
    c.limb(f"M44 122 L{132 + lv * 4} {58 - lv * 7}", o.get("frame", WOOD), 11)
    c.e(138 + lv * 4, 46 - lv * 7 + 6, 17 + lv * 2, 17 + lv * 2, col)
    if o.get("face"):
        c.eye(142 + lv * 4, 48 - lv * 7, 6, True)


def l_ball(c, lv, col, o):
    r = 40 + lv * 5
    c.e(92, 132 - r * .8, r, r, col, 6)
    c.d(f"M{92 - r * .8} {132 - r * .9} Q92 {132 - r * 1.7} {92 + r * .8} {132 - r * .9} M{92 - r * .7} {132 - r * .4} Q92 {132 - r} {92 + r * .8} {132 - r * .3} M{92 - r * .3} {132 - r * 1.6} Q{92 - r * .2} {132 - r} {92 - r * .4} {132 - r * .1}", "none", 5, shade(col, .65))
    if o.get("spikes"):
        for k in range(9):
            a = math.pi * k / 8
            c.p([(92 + math.cos(a + .1) * r, 132 - r * .8 - math.sin(a + .1) * r), (92 + math.cos(a) * (r + 17), 132 - r * .8 - math.sin(a) * (r + 17)),
                 (92 + math.cos(a - .1) * r, 132 - r * .8 - math.sin(a - .1) * r)], o["spikes"], 3)


def l_tower(c, lv, col, o):
    for k in range(lv + 1):
        w = 50 - k * 6 + lv * 3
        h = 74 / (lv + 1) + 10
        c.r(92 - w, 134 - (k + 1) * h, 2 * w, h, col if k % 2 == 0 else o.get("second", shade(col, .8)), 5)
        c.r(92 - 9, 134 - (k + .75) * h, 16, h * .5, o.get("window", INK), 3, 3)
    top = 134 - (lv + 1) * (74 / (lv + 1) + 10)
    if o.get("roof"):
        c.p([(92 - 46, top + 4), (98, top - 38), (92 + 46, top + 4)], o["roof"])
    else:
        c.limb(f"M100 {top + 24} L166 {top + 8}", DARK, 12)


def l_box(c, lv, col, o):
    w, h = 44 + lv * 6, 62 + lv * 8
    c.r(92 - w, 134 - h, 2 * w, h, col, o.get("rad", 8))
    if o.get("face"):
        c.eye(102, 134 - h * .66, 9, True)
        c.eye(126, 134 - h * .66, 9, True)
        c.r(76, 134 - h * .45, w + 8, h * .28, "#5a1f2a", 6)
        for k in range(4):
            c.p([(82 + k * 13, 134 - h * .45), (88 + k * 13, 134 - h * .28), (94 + k * 13, 134 - h * .45)], WHITE, 2)
    else:
        c.r(92 - w * .6, 134 - h * .84, w * 1.2, h * .38, o.get("window", "#bfeaff"), 5, 4)
        c.limb(f"M{92 + w - 8} {134 - h * .5} L{min(92 + w + 34, 180)} {134 - h * .66}", DARK, 11)


def l_boat(c, lv, col, o):
    c.p([(24, 92), (156, 92), (176, 66), (166, 134), (44, 134)], col)
    for k in range(lv + 1):
        c.e(56 + k * 24, 106, 11, 11, RED if k % 2 else WHITE, 4)
    c.limb("M92 92 L92 26", WOOD, 7)
    c.d("M54 34 L132 34 Q124 58 132 80 L54 80 Q64 56 54 34 Z", WHITE)
    c.d("M72 34 L72 80 M94 34 L94 80 M114 34 L114 80", "none", 7, RED)
    c.e(178, 56, 12, 12, col)
    if o.get("fire"):
        c.p([(176, 40), (191, 48), (178, 60)], "#ff9a2e", 3)


def l_digger(c, lv, col, o):
    c.r(36, 86, 78, 50, col)
    c.r(44, 50, 46, 42, "#bfeaff", 5)
    if lv < 3:
        c.limb("M108 118 L150 122", col, 10)
        c.p([(146, 92), (166, 92), (182, 138), (148, 138)], STEEL)
    else:
        c.limb(f"M100 92 L132 {40 - lv * 3} L166 {58}", col, 13)
        c.d("M166 58 L166 80", "none", 6, STEEL)
        c.e(166, 98, 20 + lv, 20 + lv, DARK)


def l_pot(c, lv, col, o):
    w = 40 + lv * 5
    c.d(f"M{92 - w} 74 Q{92 - w - 14} 134 92 136 Q{92 + w + 14} 134 {92 + w} 74 Z", col)
    c.e(92, 74, w + 5, 13, o.get("brew", "#8ff05a"))
    for k in range(lv + 1):
        c.e(70 + k * 15, 58 - (k % 2) * 16, 8 - k % 3, 8 - k % 3, o.get("brew", "#8ff05a"), 3)
    if o.get("spout"):
        c.d("M80 70 Q74 34 96 20 Q104 40 112 34 Q118 56 104 70 Z", o["spout"])


def l_skull(c, lv, col, o):
    s = .8 + lv * .1
    c.e(88, 134 - 44 * s, 46 * s, 42 * s, col)
    c.r(88, 134 - 30 * s, 50 * s, 28 * s, col, 6)
    c.e(104, 134 - 48 * s, 12 * s, 13 * s, INK, 0)
    c.e(74, 134 - 48 * s, 12 * s, 13 * s, INK, 0)
    c.d(f"M{100} {134 - 14 * s} L{100} 132 M{114} {134 - 14 * s} L{114} 132", "none", 4)
    if lv > 3:
        c.d("M142 96 Q176 70 190 100 Q176 128 142 116 Z", "#8ff05a", 4)
        c.d("M54 78 Q26 60 34 32 Q52 48 72 60 Z", col)


def l_rockets(c, lv, col, o):
    for k in range(lv + 1):
        x = 52 + k * 22
        c.group(f"rotate(24 {x} 130)", lambda x=x, k=k: (c.r(x - 9, 62, 18, 70, col if k % 2 else WHITE, 3, 4), c.p([(x - 12, 64), (x, 36), (x + 12, 64)], GOLD, 4)))


def l_train(c, lv, col, o):
    c.r(30, 66, 48, 70, col)
    c.r(40, 78, 26, 22, "#bfeaff", 4, 4)
    c.r(74, 92, 88, 44, col, 14)
    c.r(134, 58, 18, 36, col, 3)
    for k in range(3):
        c.e(140 - k * 22, 44 - k * 12, 11 + k * 3, 10 + k * 2, "#d8d8de", 3, .9)
    c.p([(160, 118), (182, 142), (156, 142)], GOLD)


LOADS = {k[2:]: v for k, v in globals().items() if k.startswith("l_")}
BODIES = {k[2:]: v for k, v in globals().items() if k.startswith("b_")}


# --- families -------------------------------------------------------------------

def look(body, col, hat="", hold="", **o):
    """hat and hold are "kind" or "kind:color"."""
    return (body, col, hat, hold, o)


BONE = "#ece6d2"
SKEL = dict(skin=BONE, pants=BONE, bones=True)
COON = dict(ears="round", ringed=True, mask=True)
GREY = "#8f98a8"

# Family: sky, ground and frame of its paintings, then the four creatures of
# each role and the two heroes.
LOOKS = {
    "cats": (("#ffe3c0", "#c98a5a", "#a8642e"), {
        "tank": [look("beast", "#8f8f98"), look("furry", "#e08a3a", "", "claws", stripes=True), look("furry", "#f2ece0", "helm:#b9c4cf", "shield", shirt=STEEL), look("furry", "#d9a045", "crown", "shield:#c9a24a", mane="#9a5a24", shirt="#c9a24a")],
        "support": [look("furry", "#f4e2c4", "", "ball:#ff8fc0"), look("furry", "#fdfaf0", "", "ball:#f4c542", cape=RED), look("furry", "#6a5a7a", "", "staff:#5cd8c0", shirt="#c9a24a"), look("furry", "#ffd9a0", "crown", "ball:#ffe9a0", cape="#ffb86a")],
        "dps": [look("furry", "#3a3a46", "", "claws"), look("beast", "#2f2f3f"), look("beast", "#f09a3a", stripes=True), look("furry", "#c98a4a", "", "claws", fangs=True, stripes=True)],
        "siege": [look("cart", "#e8567a", load="ball"), look("cart", "#d8c0a0", load="tower"), look("cart", "#7fb8d8", load="arm", face=True), look("cart", "#c9a27a", load="tower", second="#8a6a4a")],
        "melee": look("furry", "#e08a3a", "brim:#7a2f3a", "sword", shirt="#7a2f3a", cape=RED), "ranged": look("person", "#b07ab8", "bun:#d8d8de", "ball:#e8567a", skin="#f0c8a8")}),
    "chess": (("#d8d2c0", "#5a4a3a", "#3a2a1e"), {
        "tank": [look("pillar", "#f0eadc", "", "shield"), look("pillar", "#cfc6b0", "", "shield:#8a8070", top="rook"), look("pillar", "#7a8088", "", "wall", top="rook"), look("pillar", "#e8dcb8", "crown", "wall:#c9a24a", top="rook")],
        "support": [look("pillar", "#f0eadc", "", "book", top="mitre"), look("pillar", "#e6dfcc", "", "staff:#ff6a5a", top="mitre"), look("pillar", "#e8dcb8", "", "staff:#ffb43a", top="mitre"), look("person", "#3a3a44", "", "ball:#ff6a5a", beard="#e8e8ee", cape="#6a2f3a")],
        "dps": [look("pillar", "#b5793c", "", "club", top="horse"), look("pillar", "#4a4a58", "", "sword", top="horse"), look("pillar", "#c9c0d8", "", "sword:#f4c542", top="horse"), look("pillar", "#33303f", "crown", "sword")],
        "siege": [look("cart", "#e6dfcc", load="tower"), look("cart", "#5a5a68", load="cannon"), look("cart", "#8a9098", load="tower", second="#5a6068"), look("cart", "#d8cba8", load="tower", second="#a8977a")],
        "melee": look("person", "#f0eadc", "crown", "sword", skin="#f4efe2", pants="#d8d2c0", cape="#c9a24a", beard=WHITE), "ranged": look("person", "#2f2a3a", "crown", "staff:#ff4a4a", skin="#5a5468", pants="#1f1a2a", cape="#7a2f3a")}),
    "garden": (("#cfeeff", "#7fc45a", "#7a5230"), {
        "tank": [look("blob", "#a8d86a", legs="#5f8f3c"), look("blob", "#f0903a", "", "shield:#5f9e3c", legs="#5f8f3c"), look("tree", "#9a6a3e"), look("tree", "#7a5230", leaves="#5f9e3c")],
        "support": [look("plant", "#9fe06a"), look("plant", "#6fb04a", "flower:#c79bff"), look("plant", "#ff8fa8", petals="#e8567a"), look("person", "#7fc45a", "flower:#ff8fc0", "staff:#ff9fd0", cape="#4f8f3c")],
        "dps": [look("plant", "#7fd06a", "", "gun:#4f8f3c"), look("plant", "#a8642e", petals="#f4c542"), look("plant", "#f7d84a", "", "gun:#5f9e3c", cob=True), look("plant", "#c97a2e", "crown", "", petals="#ffb43a")],
        "siege": [look("cart", "#d8b0d0", load="pile", r=16), look("cart", "#5fae4a", load="pile", second="#3f8a3a"), look("cart", "#f0903a", load="arm"), look("cart", "#bfeedd", load="box", window="#6fb04a")],
        "melee": look("tree", "#8a7a5a", "", "club", leaves="#9fc46a"), "ranged": look("person", "#5f9e3c", "brim:#e8cf8a", "flask:#7fc8f0", pants="#4a6aa0")}),
    "mushrooms": (("#c8dcc0", "#4f7a4a", "#5a3e28"), {
        "tank": [look("mushroom", "#f4ead8", dots="#e0d0b0"), look("mushroom", "#d9434a", "", "shield"), look("mushroom", "#a87a4a", "", "club", dots="#d8b088"), look("mushroom", "#c8323a", "crown", "shield:#c9a24a")],
        "support": [look("blob", "#f4efe0", dots="#c8d89a"), look("mushroom", "#7a9a5a", "", "lantern:#b6e04a"), look("mushroom", "#8a5ab0", "", "staff:#b6e04a"), look("mushroom", "#d86a8a", "", "staff:#8ff5c0", glow="#b6e04a")],
        "dps": [look("mushroom", "#5cb8f0", "", "ball:#8fe8ff", glow="#8fe8ff"), look("mushroom", "#33303f", "", "ball:#6a6ad0", dots="#6a6a80"), look("mushroom", "#3fc0a8", "", "ball:#5cf0d0", glow="#5cf0d0"), look("mushroom", "#d8dcf0", "", "ball:#f0f4ff", glow="#e0e8ff")],
        "siege": [look("cart", "#8a6a3f", load="ball"), look("cart", "#7a5a3a", load="pot", brew="#b6e04a"), look("cart", "#c98a6a", load="ball", spikes="#d9434a"), look("cart", "#5f8a4a", load="tower", roof="#d9434a")],
        "melee": look("mushroom", "#9a6a4a", "band:#d9434a", "sword:#d8b088", dots="#c99a70"), "ranged": look("mushroom", "#b04a9a", "goggles", "flask:#b6e04a")}),
    "cacti": (("#ffd9a0", "#e0a860", "#9a5a2e"), {
        "tank": [look("blob", "#5fa05a", "flower:#ff8fc0", spines="#f4efe0"), look("cactus", "#5fb06a"), look("cactus", "#3f8a5a", "", "shield:#c97a4a"), look("cactus", "#4f9a7a", "flower:#e0544b", "wall:#b8643a")],
        "support": [look("blob", "#8fc05a", "flower:#e8567a", spines="#f4efe0"), look("plant", "#7fd0a0"), look("plant", "#7fb8c0", petals="#5f98a8"), look("cactus", "#5fb06a", "flower:#ffb0d8", "staff:#ff9fd0")],
        "dps": [look("cactus", "#7fc46a", "", "bow"), look("cactus", "#5fa05a", "band:#d9434a", "star"), look("cactus", "#4f8a5a", "brim:#c98a4a", "gun"), look("blob", "#3f9a7a", spines="#ffe9a0")],
        "siege": [look("cart", "#c9a05a", load="ball"), look("cart", "#c97a4a", load="pot", brew="#5fb06a"), look("cart", "#5fb06a", load="arm"), look("cart", "#c8643a", load="tower", second="#5fb06a")],
        "melee": look("cactus", "#4f9a5a", "band:#e8c03a", "claws"), "ranged": look("person", "#d86a8a", "flower:#e0304a", "staff:#ff9fb8", skin="#7fc48a", pants="#8a3a5a", cape="#e8a0b0")}),
    "skeletons": (("#4a4a68", "#3a3a3a", "#5a5a5a"), {
        "tank": [look("person", BONE, "", "shield", plain=True, **SKEL), look("person", BONE, "helm:#8a7a6a", "shield", **SKEL), look("person", "#7a6a5a", "helm:#a87a4a", "axe", **SKEL), look("person", BONE, "horns:#8a7a6a", "club:#f4efe0", cape="#5a3a3a", **SKEL)],
        "support": [look("person", BONE, "flame", "", plain=True, **SKEL), look("person", "#5a4a7a", "hood:#5a4a7a", "ball:#8ff05a", **SKEL), look("person", "#3a5a5a", "hood:#3a5a5a", "staff:#8ff05a", **SKEL), look("person", "#6a3a8a", "crown", "staff:#5cf0a0", cape="#4a2a6a", **SKEL)],
        "dps": [look("person", BONE, "", "club:#f4efe0", plain=True, **SKEL), look("person", BONE, "", "bow", **SKEL), look("person", "#3f5a4a", "hood:#3f5a4a", "bow:#f4efe0", **SKEL), look("person", "#7a2f3a", "brim:#7a2f3a", "gun:#e8e0cc", cape="#5a1f2a", **SKEL)],
        "siege": [look("cart", BONE, load="pile", r=17), look("cart", "#6a4a34", load="cannon"), look("cart", BONE, load="arm", frame="#d8d0b8"), look("cart", BONE, load="skull", deck="#d8d0b8")],
        "melee": look("person", "#3a4a7a", "brim:#2f2f3f", "sword", cape=RED, **SKEL), "ranged": look("person", "#33333f", "top:#22222c", "lantern:#8ff05a", skin="#d8d8d0", pants="#22222c", cape="#44444f")}),
    "ninjas": (("#2f3a6a", "#3f4a5a", "#7a2f2f"), {
        "tank": [look("person", "#e0c07a", "", "club", skin="#e0c07a", pants="#c9a05a"), look("person", "#f0c8a0", "bun:#2f2a2a", "claws", pants="#4a6ad0"), look("person", "#b8323a", "horns:#8a2a30", "shield:#b8323a", pants="#4a2a2a"), look("person", "#8a2a3a", "horns:#c9a24a", "flag:#d9434a", pants="#3a2a2a", cape="#c9a24a")],
        "support": [look("person", "#6a7a9a", "hood:#6a7a9a", "ball:#d8dce8", pants="#4a5a7a"), look("person", "#9aa4b8", "hood:#9aa4b8", "ball:#e8ecf8", pants="#7a8498"), look("person", "#4a4a6a", "hood:#4a4a6a", "lantern:#c8d0f0", pants="#3a3a5a"), look("person", "#e8ecf4", "bun:#f4f4f8", "staff:#aab4d8", beard=WHITE, pants="#aab4d8")],
        "dps": [look("person", "#5a5a78", "band:#d9434a", "sword:#b5793c", pants="#4a4a64"), look("person", "#2f2f3f", "hood:#2f2f3f", "sword", pants="#22222e"), look("person", "#2a3a6a", "hood:#2a3a6a", "sword:#8fe8ff", pants="#1f2a4a"), look("person", "#4a1f2a", "horns:#d9434a", "sword:#ff9a2e", pants="#2f1a1f", cape="#d9434a")],
        "siege": [look("cart", RED, load="rockets"), look("cart", "#e8567a", load="arm"), look("cart", "#a8744a", load="cannon", trim=GOLD), look("cart", "#d9434a", load="rockets", deck="#c9a24a")],
        "melee": look("person", "#33334a", "long:#22222e", "claws:#b9c4cf", pants="#22222e", cape="#e0303a"), "ranged": look("person", "#7a6a5a", "bun:#e8e8ee", "star", beard=WHITE, pants="#5a4a3a")}),
    "vikings": (("#cfe4f0", "#8a9a7a", "#7a5230"), {
        "tank": [look("person", "#a87a4a", "cap:#8a9098", "shield"), look("person", "#5a7aa0", "long:#e8c05a", "shield:#4a7ad0"), look("person", "#7a8088", "horns:#8a9098", "shield:#d9434a", beard="#b5642e"), look("person", "#6a4a34", "horns:#c9a24a", "wall:#c9a24a", beard="#d8d8de", cape="#5a3e28")],
        "support": [look("person", "#c9a06a", "", "mug"), look("person", "#5f8a5a", "cap:#4a6a44", "harp"), look("person", "#a8642e", "horns:#8a9098", "mug:#c98a4a", beard="#c9824a"), look("person", "#6a6a8a", "hood:#6a6a8a", "ball:#7fe8ff", cape="#4a4a6a")],
        "dps": [look("person", "#b04a3a", "hair:#e8c05a", "axe"), look("person", "#8a5a34", "horns:#8a9098", "axe", beard="#c8502e"), look("person", "#e8b890", "hair:#c8642e", "axe", beard="#c8642e", pants="#6a4a34"), look("person", "#4a5a8a", "horns:#c9a24a", "axe:#ffe36e", beard="#e8e0d0", cape="#5a3e28")],
        "siege": [look("cart", WOOD, load="cannon"), look("cart", "#a8744a", load="arm"), look("cart", "#a8642e", load="boat"), look("cart", "#8a4a2e", load="boat", fire=True, deck="#c9a24a")],
        "melee": look("person", "#7a4a5a", "long:#e08a3a", "hammer", cape="#5a4a3a"), "ranged": look("person", "#4a5a6a", "brim:#3a4454", "staff:#8fd8ff", beard="#c8ccd4", cape="#33404f")}),
    "weather": (("#9fc8f0", "#7a9a8a", "#5a7a9a"), {
        "tank": [look("blob", "#dcecf8", legs="#a8c8e0"), look("blob", "#f4f8ff", dots="#c8e0f4"), look("blob", "#8fd0f0", spines="#c8ecff"), look("blob", "#e8f2fc", "crown", "club:#8fd0f0", dots="#8a98a8")],
        "support": [look("cloud", "#c8ccd8"), look("cloud", "#8a90a4"), look("cloud", "#6a7088"), look("cloud", "#565c78", "crown")],
        "dps": [look("drop", "#5cb8f0"), look("cloud", "#a8b8cc", drop="rain"), look("person", "#ffd34d", "band:#e8567a", "bow:#5cb8f0", skin="#c8f0d0", pants="#8a6ad0", cape="#ff8a5a"), look("drop", "#7ff0c0", "crown", "ball:#ff9fe0")],
        "siege": [look("swirl", "#d8c49a"), look("swirl", "#a8b0bc"), look("swirl", "#7a8494"), look("swirl", "#5a7a9a")],
        "melee": look("person", "#bfe4f8", "hair:#f4faff", "hammer:#8fd0f0", skin="#d8f0ff", pants="#7fb0d0"), "ranged": look("person", "#e8567a", "long:#e8c05a", "umbrella:#4a7ad0", pants="#4a4a6a")}),
    "ocean": (("#7fd0e8", "#e0cf9a", "#3a7a8a"), {
        "tank": [look("crab", "#e88a5a", spiral="#f0d8b0"), look("shell", "#4f7a4a"), look("crab", "#d9434a"), look("shell", "#6a8a4a", palm=True, skin="#5f9a7a")],
        "support": [look("fish", "#f0803a", bands=WHITE, bowl=True), look("fish", "#3fb8a8", "crown", bands="#8fe8d8"), look("squid", "#ff9fd0", op=.85), look("person", "#7fd8d0", "long:#e8709a", "ball:#f8f4ff", skin="#f0d8c8", pants="#3f9aa8")],
        "dps": [look("squid", "#9a6ad0"), look("fish", "#6a8ab0", bill=True), look("fish", "#e8d04a", "", "bow", bands=INK), look("squid", "#b0405a", "crown", "sword")],
        "siege": [look("cart", "#6a7a7a", load="cannon"), look("cart", "#c9963a", load="ball"), look("cart", "#f4c93a", load="box", rad=30), look("cart", "#4a7ab8", load="ball", deck="#3a5a8a")],
        "melee": look("furry", "#7a94a8", "", "shield:#f0a03a", ears="fin", fangs=True, shirt="#e8567a"), "ranged": look("person", "#8fd8c0", "crown", "ball:#9fe8ff", skin="#f0d0b8", pants="#2f9a9a", cape="#3fb8b0")}),
    "candy": (("#ffd8ea", "#ffb0c8", "#c8567a"), {
        "tank": [look("blob", "#e8404a", legs="#fdfaf0", dots="#ff9a9f"), look("person", "#b5743c", "", "shield:#fdfaf0", skin="#b5743c", pants="#b5743c", plain=True), look("blob", "#8fd0f0", dots="#e8567a", legs="#fdfaf0"), look("person", "#5a3420", "crown", "wall:#7a4a2e", skin="#6a4028", pants="#4a2a18")],
        "support": [look("person", "#5cb8f0", "cap:#e8567a", "lolly"), look("cloud", "#ffb8dc", drop="rain"), look("mushroom", "#ff9fd0", "nurse", "", dots="#fff0a0", stem="#d59a55"), look("person", "#c79bff", "crown", "staff:#ff9fd0", cape="#ffd0ec", pants="#8a6ad0")],
        "dps": [look("blob", "#6fd06a", "", "bow"), look("pillar", "#e8564a", "hair:#fff0c0", "ball:#fff0c0"), look("drop", "#7a4a2e", "", "ball:#c98a4a"), look("mushroom", "#5a3420", "flame", "ball:#ff7a3a", stem="#7a4a2e", dots="#ff9a2e")],
        "siege": [look("cart", "#ff8fc0", load="ball"), look("cart", "#e8404a", load="box", window="#8fe8ff"), look("cart", "#fdfaf0", load="arm", frame="#e8404a"), look("cart", "#fff4e4", load="tower", second="#ffb0d0", window="#e8567a")],
        "melee": look("blob", "#c8567a", "top:#5a2a4a", "club:#fdfaf0", legs="#5a2a4a", dots="#ffd0e4"), "ranged": look("person", "#ff9fc8", "bun:#e8e8ee", "pie:#ffb0d0", pants="#8a5a7a")}),
    "monsters": (("#3a2f5a", "#4a3f4a", "#2a2036"), {
        "tank": [look("blob", "#5a9af0", legs="#3a6ac0"), look("furry", "#5fb05a", "horns:#5fb05a", "claws", ears="none"), look("person", "#8a9a5a", "", "club", skin="#8a9a5a", pants="#6a4a34"), look("furry", "#8a5ad0", "horns:#8a5ad0", "claws", ears="none", fangs=True)],
        "support": [look("furry", "#a8a8b0", "", "", ears="bunny", plain=True), look("blob", "#9ab8c8", "", "lantern", op=.95), look("person", "#2f2a3f", "top:#1f1a2a", "ball:#8a5ad0", skin="#5a5470", pants="#1f1a2a", cape="#1f1a2a"), look("person", "#4a2f6a", "crown", "staff:#c79bff", skin="#8a7aa8", pants="#2f1f4a", cape="#2f1f4a")],
        "dps": [look("blob", "#e8a0a0", dots="#ffffff"), look("furry", "#6fb05a", "", "claws", ears="cat", fangs=True), look("furry", "#7a808c", "", "claws", ears="cat", fangs=True, shirt="#6a4a34"), look("beast", "#c8404a", heads=True)],
        "siege": [look("cart", "#5cb8f0", load="box", face=True), look("cart", "#8a5a34", load="box", face=True, rad=3), look("cart", "#d8a0b8", load="box", face=True, rad=14), look("cart", "#7a5a8a", load="tower", second="#a87a4a", roof="#5cb8f0")],
        "melee": look("furry", "#6a4ab0", "top:#2a2036", "claws", ears="none", fangs=True), "ranged": look("person", "#e8c05a", "long:#6a3a2a", "lantern", cape="#2a2036", pants="#4a4a7a")}),
    "circus": (("#ffe9b0", "#d8a060", "#c8323a"), {
        "tank": [look("person", "#f4c542", "hair:#e8567a", "club", pants="#4a7ad0"), look("person", "#d9434a", "", "hammer:#4a4a58", beard="#4a2f22", pants="#33333f"), look("furry", "#8a5a34", "fez:#d9434a", "claws:#d9434a", ears="round"), look("beast", "#a0a8b8", trunk=True, blanket="#d9434a")],
        "support": [look("person", "#7fb8f0", "hair:#5a7ad0", "pie", skin="#fdf4ea", pants="#4a5a9a"), look("person", "#f4c542", "hair:#e0443a", "pie", skin="#fdf4ea", pants="#5fb05a"), look("person", "#33333f", "top:#22222c", "staff:#fff0a0", cape="#c8323a", pants="#22222c"), look("person", "#5a2f8a", "top:#3a1f5a", "star:#fff0a0", cape="#e8c05a", pants="#3a1f5a")],
        "dps": [look("person", "#e8567a", "band:#f4c542", "claws", pants="#fdfaf0"), look("person", "#3f9a8a", "bun:#33262a", "sword", pants="#2f5a5a"), look("person", "#c8502e", "long:#33262a", "ball:#ff9a2e", pants="#5a2a2a"), look("beast", "#f09a3a", stripes=True, rider="#d9434a")],
        "siege": [look("cart", "#d9434a", load="cannon", stripes=WHITE), look("cart", "#4a7ad0", load="cannon", stripes=GOLD), look("cart", "#d9434a", load="box", window="#fff0c0"), look("cart", "#c8323a", load="train", deck="#c9a24a")],
        "melee": look("person", "#c8323a", "top:#22222c", "staff:#f4c542", pants="#fdfaf0", beard="#33262a", cape="#8a1f2a"), "ranged": look("person", "#6a3a9a", "band:#f4c542", "ball:#9fe8ff", pants="#4a2a6a", cape="#e8567a")}),
    "builders": (("#bfe0f0", "#c9b08a", "#5a6068"), {
        "tank": [look("person", "#f08a3a", "hard:#f4c542", "shield"), look("person", "#4a7ad0", "hard:#f4c542", "wall:#c8643a"), look("person", "#7a8088", "helm:#8a9098", "wall"), look("person", "#a8a8a8", "", "wall:#b8b8b8", skin="#b8b8b0", pants="#8a8a88")],
        "support": [look("person", "#f08a3a", "hard:#fdfaf0", "book:#e8cf9a"), look("person", "#e8c03a", "hard:#fdfaf0", "staff:#e0443a"), look("person", "#4a6a9a", "hard:#d9434a", "umbrella:#f4c542"), look("person", "#f4f4f8", "hard:#4a7ad0", "book:#4a7ad0", pants="#4a5a7a", cape="#4a7ad0")],
        "dps": [look("person", "#5f8ac0", "hard:#f4c542", "hammer"), look("person", "#d8803a", "hard:#f4c542", "hammer", beard="#5a3a24"), look("person", "#e8c03a", "helm:#f4c542", "gun"), look("person", "#f4c542", "helm:#e8a02a", "hammer:#33333f", pants="#5a6068")],
        "siege": [look("cart", "#f4c542", load="digger", deck=DARK), look("cart", "#f0a83a", load="digger", deck=DARK), look("cart", "#f4c542", load="digger", deck=DARK), look("cart", "#f0a02a", load="digger", deck=DARK)],
        "melee": look("person", "#4a7ad0", "hard:#e8567a", "wrench", pants="#33507a"), "ranged": look("person", "#3f6a9a", "band:#d9434a", "gun", pants="#2f4a6a")}),
    "raccoons": (("#4a5a7a", "#5a5a5a", "#4a4a44"), {
        "tank": [look("furry", GREY, "", "shield:#b9c4cf", **COON), look("furry", GREY, "helm:#b9c4cf", "sword", shirt=STEEL, **COON), look("furry", "#7a8494", "hard:#6a8a5a", "wall:#5f8a5a", **COON), look("furry", "#a0a8b8", "crown", "wall:#7a6a4a", cape="#7a5a3a", **COON)],
        "support": [look("furry", GREY, "cap:#5a5a68", "ball:#f4c542", **COON), look("furry", GREY, "brim:#5a4a3a", "ball:#f4c542", shirt="#a88a5a", **COON), look("furry", "#7a8494", "band:#33333f", "book:#8a9098", shirt="#33333f", **COON), look("furry", "#a0a8b8", "brim:#33333f", "staff:#f4c542", shirt="#33334a", **COON)],
        "dps": [look("furry", GREY, "", "bow", **COON), look("furry", GREY, "goggles", "gun:#d9434a", **COON), look("furry", "#7a8494", "hard:#f4c542", "gun", **COON), look("furry", "#a0a8b8", "goggles", "gun:#c9a24a", cape="#6a4a34", **COON)],
        "siege": [look("cart", "#a8b0bc", load="pile", r=17, second="#d9434a"), look("cart", "#b8564a", load="box", window="#d88a7a"), look("cart", "#5f9a5a", load="box"), look("cart", "#a8744a", load="tower", second="#7a8494")],
        "melee": look("furry", "#7a8494", "band:#d9434a", "shield:#b9c4cf", shirt="#d9434a", **COON), "ranged": look("furry", GREY, "goggles", "gun:#5fb0a0", shirt="#a8744a", **COON)}),
    "witches": (("#4a3a6a", "#4a5a3a", "#33264a"), {
        "tank": [look("pillar", "#c9a05a", "", "broom"), look("crab", "#4a4a58"), look("furry", "#8a8f98", "horns:#8a8f98", "claws", ears="none", cape="#6a7078"), look("hut", "#8a6a4a", roof="#5a3a6a")],
        "support": [look("person", "#7a4fb0", "witch:#5a3a8a", "staff:#b06ae0", pants="#4a2f6a"), look("person", "#5a7a4a", "witch:#3f5a3a", "flask:#b06ae0", pants="#3f5a3a"), look("person", "#4a4a6a", "witch:#33334f", "staff:#b06ae0", cape="#5a3a8a", pants="#33334f"), look("person", "#6a3a4a", "witch:#4a2433", "broom", skin="#b8c89a", cape="#4a2433", pants="#4a2433")],
        "dps": [look("furry", "#2f2a3a", "witch:#7a4fb0", "flask:#8ff05a"), look("person", "#3f7a5a", "witch:#2f5a44", "flask:#8ff05a", pants="#2f4a3a"), look("person", "#8a3a7a", "witch:#6a2a5a", "ball:#e06aff", pants="#4a1f44"), look("person", "#c8d0e8", "witch:#6a7ab0", "staff:#f0f4ff", cape="#8a9ad0", pants="#6a7ab0")],
        "siege": [look("cart", "#4a4a58", load="pot"), look("cart", "#f0903a", load="cannon"), look("cart", "#7a4fb0", load="box", window="#f4ead0", rad=3), look("cart", "#6a5a8a", load="tower", roof="#33264a")],
        "melee": look("blob", "#6fa04a", "witch:#5a3a8a", "club", dots="#4f7a34", legs="#4f7a34"), "ranged": look("person", "#2f3a7a", "witch:#1f2a5a", "staff:#8fd0ff", cape="#1f2a5a", pants="#1f2a5a")}),
    "racers": (("#cfe8f8", "#8a8f98", "#33333f"), {
        "tank": [look("car", "#5cb8f0", wheel=14), look("car", "#f4a83a", wheel=20, tall=6), look("car", "#6a8a4a", wheel=26, tall=8), look("car", "#8a3ad0", wheel=36, tall=20, flames=True)],
        "support": [look("person", "#fdfaf0", "cap:#d9434a", "flag", pants="#33333f"), look("person", "#4a7ad0", "cap:#33507a", "ball:#33333f", pants="#33507a"), look("person", "#f08a3a", "goggles", "wrench", pants="#33333f"), look("person", "#33333f", "cap:#c9a24a", "flag:#c9a24a", pants="#22222c", cape="#c9a24a")],
        "dps": [look("car", "#e0443a", wheel=15), look("bike", "#f4c542", "helm:#e8567a", rider="#4a7ad0"), look("car", "#d9232f", wheel=19), look("car", "#c8ccd8", wheel=20, rocket=True, flames=True)],
        "siege": [look("cart", "#3a3a44", load="pile", ring="#b9c4cf"), look("cart", "#d9434a", load="cannon", deck=DARK), look("cart", "#3f9ae0", load="cannon", deck="#33333f", fire=True), look("cart", "#f4c542", load="tower", second="#fdfaf0", deck="#d9434a")],
        "melee": look("person", "#d9232f", "helm:#d9232f", "wrench", pants="#a81a24"), "ranged": look("person", "#f4a83a", "hair:#5a3a24", "staff:#33333f", pants="#4a4ab0")}),
    "slimes": (("#c8e8d0", "#5a7a6a", "#3f5a4a"), {
        "tank": [look("blob", "#6fd06a", op=.95), look("blob", "#4fb85a", dots="#f4efe0"), look("blob", "#5fc07a", "helm:#b9c4cf", "shield"), look("blob", "#3fa85a", "crown", "", dots="#8ff0a0")],
        "support": [look("drop", "#f0e04a"), look("blob", "#d8f04a", dots="#fdffc0"), look("blob", "#a8d84a", "", "flask:#ff8a5a"), look("blob", "#f4c542", "crown", "staff:#c8f04a", op=.92)],
        "dps": [look("blob", "#5cb8f0", "", "ball:#8fd8ff"), look("blob", "#ff8fc0", "", "ball:#ffb0d8", dots="#ffd0e8"), look("blob", "#ff7a2e", "", "ball:#ffd34d", dots="#ffd34d"), look("blob", "#a87af0", "", "ball:#fff0a0", dots="#7ff0d0")],
        "siege": [look("cart", "#a8744a", load="pot", brew="#6fd06a"), look("cart", "#6fd06a", load="arm"), look("cart", "#7fb88a", load="box", window="#6fd06a", rad=28), look("cart", "#8a5a4a", load="pot", brew="#6fd06a", spout="#8ff05a")],
        "melee": look("blob", "#5fc8a0", "top:#33333f", "claws:#5fc8a0", dots="#9ff0d0"), "ranged": look("person", "#f4f4f8", "goggles", "flask:#6fd06a", skin="#8fd87a", pants="#6fd06a")}),
    "cowboys": (("#ffc890", "#d8a060", "#7a4a2a"), {
        "tank": [look("person", "#a8744a", "brim:#8a5a34", "shield"), look("person", "#fdfaf0", "cap:#33333f", "wall:#8a5a34", beard="#33262a", pants="#33333f"), look("beast", "#8a4a34", horns=True, rider="#4a7ad0"), look("person", "#7a8088", "brim:#5a4a3a", "wall", beard="#c8c8c8", pants="#4a4a58")],
        "support": [look("person", "#c9a06a", "brim:#a8743a", "pistol", pants="#4a6aa0"), look("person", "#33333f", "brim:#22222c", "pistol", pants="#22222c"), look("person", "#a83a3a", "brim:#6a4a34", "pistol:#b9c4cf", pants="#33507a", cape="#6a4a34"), look("person", "#e8ecf4", "brim:#fdfaf0", "pistol:#f4c542", skin="#d8e4f0", pants="#c8d0e0", cape="#fdfaf0")],
        "dps": [look("person", "#5f8a5a", "cap:#8a5a34", "gun", pants="#6a4a34"), look("person", "#8a6a3f", "cap:#8a7a6a", "gun", beard="#5a3a24"), look("person", "#7a5a4a", "brim:#4a3a2e", "gun", cape="#a8643a", pants="#4a3a2e"), look("person", "#4a5a7a", "brim:#d8d8de", "gun:#d8dce8", cape="#33404f", pants="#33404f")],
        "siege": [look("cart", RED, load="rockets"), look("cart", "#f4ead0", load="ball"), look("cart", "#8a9098", load="cannon", trim=GOLD), look("cart", "#33333f", load="train", deck="#5a5a68")],
        "melee": look("person", "#4a6aa0", "brim:#c9a05a", "wrench:#c98a4a", beard="#8a8a90", pants="#5a4a3a"), "ranged": look("person", "#c8323a", "brim:#8a4a34", "pistol:#b9c4cf", skin="#f0c8a8", pants="#5a3a6a", cape="#8a4a34")}),
    "birds": (("#bfeaff", "#7fc48a", "#8a6a3f"), {
        "tank": [look("bird", "#c8643a", comb=True), look("bird", "#f4f4f8", neck=18, beak=.8), look("bird", "#5a4a4a", neck=30, legs=44), look("bird", "#7a8a5a", "crown", neck=6, beak=1.5, legs=40)],
        "support": [look("bird", "#5cb8f0", beak=.5), look("bird", "#a8744a", beak=.6), look("bird", "#2f8ab8", fan="#3fb890", beak=.6), look("bird", "#ff7a2e", "flame", fan="#ffb43a", glow="#ffb43a", beak=.8)],
        "dps": [look("bird", "#b08a5a", fly=True, beak=.5), look("bird", "#33333f", fly=True, belly=WHITE, beak=.7), look("bird", "#8a5a34", fly=True, beak=.8), look("bird", "#d8a83a", fly=True, beak=1.0)],
        "siege": [look("cart", "#fdf4e0", load="pile", r=17), look("cart", "#fdf4e0", load="arm", frame="#8a6a3f"), look("cart", "#f0a83a", load="pot", brew="#fdf4e0"), look("cart", "#a8844a", load="tower", second="#c9a86a")],
        "melee": look("bird", "#f4f4f8", "brim:#33507a", "sword", neck=16, beak=.8), "ranged": look("bird", "#9a7a5a", "top:#33333f", "book", beak=.4)}),
}


def creature(c, lv, spec):
    body, col, hat, hold, o = spec
    head, hand = BODIES[body](c, lv, col, o)
    if hat:
        kind, _, tint = hat.partition(":")
        HATS[kind](c, round(head[0]), round(head[1]), tint or GOLD)
    if hold:
        kind, _, tint = hold.partition(":")
        HOLDS[kind](c, round(hand[0]), round(hand[1]), 0.8 + 0.08 * lv, tint)


def family(fam):
    (sky, ground, frame), roles = LOOKS[fam]
    base.LOOK[fam] = (sky, ground, frame, "")
    for role in ("tank", "support", "dps", "siege"):
        for lv, (tier, spec) in enumerate(zip(base.TIERS, roles[role]), 1):
            c = Pic()
            creature(c, lv, spec)
            tier_marks(c, lv)
            c.save(f"units/{fam}_{role}_{tier}.svg")
        base.painting(fam, lambda c, first=roles[role][0]: creature(c, 1, first), role)
    for side in ("melee", "ranged"):
        c = Pic()
        base.hero_glow(c, frame if fam in ("cats", "candy", "circus") else GOLD)
        creature(c, 3, roles[side])
        c.save(f"units/{fam}_hero_{side}.svg")


if __name__ == "__main__":
    for name in sys.argv[1:] or LOOKS:
        family(name)
