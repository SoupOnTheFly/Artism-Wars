#!/usr/bin/env python3
"""Ground tiles and props for map skins (art/skins/<skin>/).

    python3 tools/skin_art.py                 # placeholder art of every skin
    python3 tools/skin_art.py snow            # only this one
    python3 tools/skin_art.py --tile IN.png art/skins/snow/grass.webp
                                              # make a ready picture seamless

A skin has six seamless ground tiles (grass, road, court, yard, ridge, cliff),
drawn here as thick brush strokes in the palettes below, and standing props
(SVG). Real art replaces a file under the same name; see art/README.md. Needs
numpy and Pillow; the game itself never runs this.
"""
import math
import os
import sys

import numpy as np
from PIL import Image, ImageFilter

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "skins")
SIZE = 768

# slot: (stroke length, stroke width, direction in degrees or None for swirls,
#        strokes, thickness of the paint)
STROKES = {
    "grass": (74, 20, None, 1500, 1.0),
    "road": (120, 30, None, 800, 0.9),
    "court": (56, 34, None, 1000, 1.0),
    "yard": (110, 24, 0, 1000, 0.7),
    "ridge": (60, 26, None, 1300, 1.2),
    "cliff": (120, 34, 90, 800, 1.7),
}

# The first color is the ground itself, the rest are strokes mixed into it.
# Keep them close together: troops have to stand out.
PALETTES = {
    "meadow": {
        "grass": ["#6b9a4c", "#7aa851", "#5d8c49", "#88b05a", "#648f55", "#95b45c"],
        "road": ["#c4a877", "#cfb587", "#b99b6b", "#d6bf93", "#bfa07a"],
        "court": ["#d3c5a0", "#dccfae", "#c7b792", "#e2d7ba", "#cbbda3"],
        "yard": ["#cdb581", "#d6c08f", "#c2a873", "#dcc99b"],
        "ridge": ["#8d9853", "#9ba55c", "#7f8b4c", "#a8ab66", "#87904f"],
        "cliff": ["#94795c", "#a4886a", "#836a50", "#b09476", "#7b6350"],
    },
    "snow": {
        "grass": ["#dbe6ee", "#e6eef3", "#cddce8", "#f0f4f5", "#d3dcec", "#c6d7e6"],
        "road": ["#a9adb6", "#b6b9c0", "#9ca1ac", "#c0c0c3", "#a39fa6"],
        "court": ["#b9cbdc", "#c6d6e4", "#adc0d4", "#d1dde7"],
        "yard": ["#c9bfb2", "#d4cbbf", "#bdb2a5", "#dcd5cb"],
        "ridge": ["#b4cadd", "#c3d5e4", "#a6bed4", "#cfdde8"],
        "cliff": ["#74869d", "#8596ab", "#66778f", "#98a8ba", "#6a7288"],
    },
    "desert": {
        "grass": ["#dfb877", "#e6c386", "#d6ab69", "#ebcc93", "#d9a96e"],
        "road": ["#b98a5e", "#c4966a", "#ad7e54", "#cba077"],
        "court": ["#cfa98a", "#d9b599", "#c49c7d", "#e0c0a6"],
        "yard": ["#ecd7a8", "#f1dfb6", "#e4cc9a", "#f4e5c2"],
        "ridge": ["#cc8a5b", "#d79a6b", "#bf7c4f", "#dda87b"],
        "cliff": ["#a95f42", "#ba6f4f", "#965239", "#c58261", "#8b4c3c"],
    },
    "sweets": {
        "grass": ["#a9dcc0", "#b7e4cb", "#9bd2b4", "#c5ead4", "#b0dcd0"],
        "road": ["#f3dcb4", "#f7e5c3", "#ebd0a5", "#faecd1"],
        "court": ["#f4c6d3", "#f8d3dd", "#edb8c7", "#fbdfe6"],
        "yard": ["#f6ead6", "#faf1e2", "#efdfc8", "#f8e6dd"],
        "ridge": ["#c9b4e4", "#d5c3eb", "#bca5da", "#dfd0f0"],
        "cliff": ["#9a6a4e", "#a97a5c", "#8a5c43", "#b98a6b", "#7d5342"],
    },
}


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)], np.float32)


def brush(rng, length, width, angle):
    """One bristle stroke: (coverage, height), both 0..1."""
    n = int(length + width) + 4
    y, x = np.mgrid[0:n, 0:n].astype(np.float32) - n / 2
    c, s = math.cos(angle), math.sin(angle)
    u, v = x * c + y * s, -x * s + y * c
    v = v + (u / length) ** 2 * width * rng.uniform(-0.8, 0.8)      # a slight bend
    bristles = np.interp(v, np.linspace(-width / 2, width / 2, 11), rng.uniform(0.25, 1, 11)).astype(np.float32)
    ragged = np.interp(v, np.linspace(-width / 2, width / 2, 9), rng.uniform(0.62, 1, 9)).astype(np.float32)
    side = np.clip((width / 2 - abs(v)) / 2.0, 0, 1)
    ends = np.clip((length / 2 * ragged - abs(u)) / 4.0, 0, 1)
    cover = side * ends
    ridge = 0.55 + 0.45 * np.clip(abs(v) / (width / 2), 0, 1) ** 3   # paint piles up at the rim
    return cover * (0.72 + 0.28 * bristles), bristles * ridge * cover


def paint(slot, colors, seed):
    """A seamless tile of layered strokes, lit a little from the upper left."""
    rng = np.random.default_rng(seed)
    length, width, direction, count, thick = STROKES[slot]
    cols = [rgb(c) for c in colors]
    img = np.empty((SIZE, SIZE, 3), np.float32)
    img[:] = cols[0]
    height = np.zeros((SIZE, SIZE), np.float32)
    waves = [(rng.integers(-2, 3, 2), rng.uniform(0, math.tau)) for _ in range(4)]
    for i in range(count):
        px, py = rng.uniform(0, SIZE, 2)
        if direction is None:
            a = sum(math.sin(math.tau * (kx * px + ky * py) / SIZE + ph) for (kx, ky), ph in waves) * 0.9
        else:
            a = math.radians(direction)
        a += rng.normal(0, 0.22)
        # Broad strokes first, finer ones on top.
        f = (1.35 - 0.7 * i / count) * rng.uniform(0.8, 1.2)
        cover, bump = brush(rng, length * f, width * f, a)
        n = cover.shape[0]
        pick = cols[0] if rng.random() < 0.35 else cols[rng.integers(1, len(cols))]
        col = pick + rng.normal(0, 3.0) + rng.normal(0, 1.5, 3)
        iy = (np.arange(n) + int(py) - n // 2) % SIZE
        ix = (np.arange(n) + int(px) - n // 2) % SIZE
        at = np.ix_(iy, ix)
        k = (cover * 0.86)[..., None]
        img[at] = img[at] * (1 - k) + col * k
        height[at] = height[at] * (1 - cover) + bump * cover
    light = (np.roll(height, 1, 0) - np.roll(height, -1, 0)) + (np.roll(height, 1, 1) - np.roll(height, -1, 1))
    img -= np.clip(light, -1, 1)[..., None] * 15.0 * thick
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8))


def seamless(path, size=1024):
    """Hide the seams of a ready picture: its edges fade into a copy that is
    shifted by half, whose own edges are the picture's middle."""
    im = Image.open(path).convert("RGB")
    side = min(im.size)
    left, top = (im.width - side) // 2, (im.height - side) // 2
    im = im.crop((left, top, left + side, top + side)).resize((size, size), Image.LANCZOS)
    a = np.asarray(im, np.float32)
    # Even out slow light changes first, or the tiles show as a grid.
    small = im.resize((8, 8), Image.BOX).resize((size, size), Image.BICUBIC).filter(ImageFilter.GaussianBlur(size / 12))
    slow = np.asarray(small, np.float32)
    a = np.clip(a - (slow - slow.mean((0, 1))) * 0.8, 0, 255)
    b = np.roll(a, (size // 2, size // 2), (0, 1))
    d = np.minimum(np.arange(size), size - 1 - np.arange(size)) / size
    edge = np.clip(np.minimum(d[:, None], d[None, :]) / 0.12, 0, 1)
    # The shifted copy has its own seam through the middle of each side's
    # crossing, so it only shows close to the edge.
    k = (edge * edge * (3 - 2 * edge))[..., None]
    mid = np.abs(np.arange(size) - size / 2) / size
    cross = np.clip(np.minimum(mid[:, None], mid[None, :]) / 0.08, 0, 1)[..., None]
    soft = np.asarray(Image.fromarray(b.astype(np.uint8)).filter(ImageFilter.GaussianBlur(3)), np.float32)
    b = b * cross + soft * (1 - cross)
    return Image.fromarray((a * k + b * (1 - k)).astype(np.uint8))


# --- props -------------------------------------------------------------------

def svg(w, h, *parts):
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}" '
            f'stroke-linejoin="round" stroke-linecap="round">' + "".join(parts) + "</svg>\n")


def path(d, fill="none", stroke="none", sw=0, op=1):
    return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" opacity="{op}"/>'


def ell(x, y, rx, ry, fill, stroke="none", sw=0, op=1, turn=0):
    return (f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}" '
            f'opacity="{op}" transform="rotate({turn} {x} {y})"/>')


def dabs(rng, cx, cy, rx, ry, colors, n, size=(15, 7)):
    """Leaves as brush dabs: dark ones low and first, light ones up left."""
    pts = []
    for _ in range(n):
        a, r = rng.uniform(0, math.tau), math.sqrt(rng.random())
        x, y = math.cos(a) * r, math.sin(a) * r
        pts.append((x * 0.4 + y + rng.normal(0, 0.28), x, y))
    pts.sort(reverse=True)
    out = []
    for i, (_, x, y) in enumerate(pts):
        c = colors[min(int(i / n * len(colors)), len(colors) - 1)]
        out.append(ell(round(cx + x * rx, 1), round(cy + y * ry, 1), round(size[0] * rng.uniform(0.8, 1.25), 1),
                       round(size[1] * rng.uniform(0.8, 1.2), 1), c, turn=round(rng.uniform(-60, 20))))
    return "".join(out)


def leafy(rng, ink, trunk, colors, tall):
    blobs = [(80, 92, 58, 50), (52, 118, 38, 32), (110, 116, 38, 32)] if tall else [(80, 122, 62, 44), (62, 100, 40, 32)]
    back = "".join(ell(x, y, rx + 11, ry + 9, ink) for x, y, rx, ry in blobs)
    back += "".join(ell(x, y, rx + 5, ry + 3, colors[1]) for x, y, rx, ry in blobs)
    stem = path("M70 214 Q76 170 74 130 L88 130 Q87 170 94 214 Z", trunk, ink, 5)
    return svg(160, 220, stem, back, *[dabs(rng, x, y, rx, ry, colors, 70) for x, y, rx, ry in reversed(blobs)])


def pine(rng, ink, trunk, green, cap):
    out = [path("M72 216 L73 178 H88 L89 216 Z", trunk, ink, 5)]
    for i, (top, bot, half) in enumerate([(110, 188, 62), (66, 146, 50), (20, 100, 36)]):
        out.append(path(f"M80 {top} L{80 + half} {bot} Q{80 + half * .5} {bot - 8} 80 {bot + 5} Q{80 - half * .5} {bot - 8} {80 - half} {bot} Z", green[i], ink, 5))
        for _ in range(9):
            t = rng.uniform(0.35, 0.9)
            x = 80 + half * t * rng.uniform(-0.8, 0.8)
            y = top + (bot - top) * t
            out.append(path(f"M{x:.0f} {y:.0f} l{rng.uniform(-5, 5):.0f} 13", stroke=green[(i + 1) % 3], sw=5, op=.8))
        out.append(path(f"M80 {top} L{80 + half * .62:.0f} {top + (bot - top) * .62:.0f} Q{80 + half * .3:.0f} {top + (bot - top) * .45:.0f} {80 + half * .1:.0f} {top + (bot - top) * .66:.0f} Q{80 - half * .25:.0f} {top + (bot - top) * .4:.0f} {80 - half * .62:.0f} {top + (bot - top) * .62:.0f} Z", cap))
    return svg(160, 220, *out)


def bare(ink, trunk, cap):
    limbs = "M80 214 Q74 150 82 96 M80 150 Q50 130 38 92 M81 128 Q112 112 122 70 M82 100 Q70 70 76 40 M50 118 Q36 116 24 122 M108 104 Q128 104 140 94"
    return svg(160, 220, path(limbs, stroke=ink, sw=20), path(limbs, stroke=trunk, sw=12),
               path("M41 92 Q50 116 66 130 M118 72 Q112 98 96 112 M72 44 Q68 66 76 84", stroke=cap, sw=6))


def rock(rng, ink, base, light, cap=None):
    out = [path("M12 86 Q10 48 42 36 Q62 10 92 24 Q122 28 126 62 Q134 78 126 88 Z", base, ink, 6),
           path("M30 58 Q42 42 60 40 M70 28 Q90 26 102 38", stroke=light, sw=9),
           path("M52 78 Q72 66 98 74 M108 56 l8 14", stroke=ink, sw=5, op=.35)]
    if cap:
        out.append(path("M24 50 Q32 38 44 34 Q64 10 92 22 Q112 24 120 44 Q104 36 94 46 Q80 34 66 46 Q46 40 24 50 Z", cap))
    return svg(140, 92, *out)


def tuft(rng, ink, colors, dots=None):
    out = []
    for i in range(13):
        x = 60 + (i - 6) * 5
        tip = 60 + (i - 6) * 9 + rng.normal(0, 3)
        out.append(path(f"M{x} 76 Q{x} 50 {tip:.0f} {rng.uniform(16, 40):.0f}", stroke=ink if i % 4 == 0 else colors[i % len(colors)], sw=6))
    for i in range(6 if dots else 0):
        x, y = 22 + i * 15 + rng.normal(0, 3), rng.uniform(16, 40)
        out += [ell(round(x), round(y), 8, 7, dots[i % len(dots)], ink, 2.5), ell(round(x), round(y), 2.5, 2.5, "#fff3c4")]
    return svg(120, 80, *out)


def cactus(ink, green, light, flower=None):
    body = "M80 214 V56 M80 150 H42 V108 M80 128 H120 V84"
    out = [path(body, stroke=ink, sw=40), path(body, stroke=green, sw=30),
           path("M73 208 V58 M36 134 V110 M113 112 V86", stroke=light, sw=5),
           path("M86 200 V60", stroke=ink, sw=3, op=.4)]
    if flower:
        out += [ell(80, 36, 13, 9, flower, ink, 4), ell(120, 66, 9, 7, flower, ink, 4)]
    return svg(160, 220, *out)


def palm(ink, trunk, green, light):
    stem = "M84 214 Q66 150 86 76"
    out = [path(stem, stroke=ink, sw=22), path(stem, stroke=trunk, sw=14)]
    for d in ["Q40 40 12 86", "Q36 66 28 122", "Q128 36 150 80", "Q136 66 140 118", "Q80 20 48 22", "Q100 20 128 28"]:
        out.append(path("M86 76 " + d, stroke=ink, sw=22))
    for i, d in enumerate(["Q40 40 12 86", "Q36 66 28 122", "Q128 36 150 80", "Q136 66 140 118", "Q80 20 48 22", "Q100 20 128 28"]):
        out.append(path("M86 76 " + d, stroke=[green, light][i % 2], sw=13))
    return svg(160, 220, *out, ell(80, 84, 8, 8, trunk, ink, 4), ell(95, 82, 8, 8, trunk, ink, 4))


def lolly(ink, main, swirl):
    pts = " ".join(f"{'M' if i == 0 else 'L'}{80 + math.cos(i * .32) * i * .92:.1f} {72 + math.sin(i * .32) * i * .92:.1f}" for i in range(58))
    return svg(160, 220, path("M80 120 V214", stroke=ink, sw=18), path("M80 120 V214", stroke="#fffaf0", sw=10),
               ell(80, 72, 60, 60, main, ink, 6), path(pts, stroke=swirl, sw=10), path("M42 48 Q54 28 74 24", stroke="#ffffff", sw=7, op=.8))


def floss(rng, ink, colors):
    blobs = [(80, 70, 48, 42), (52, 98, 34, 28), (110, 98, 34, 28)]
    return svg(160, 220, path("M66 124 L82 214 L96 124 Z", "#f3d9a8", ink, 5), *[ell(x, y, a + 9, b + 8, ink) for x, y, a, b in blobs],
               *[dabs(rng, x, y, a, b, colors, 45, (17, 12)) for x, y, a, b in blobs])


def gumdrops(ink, a, b):
    return svg(140, 92, path("M10 88 Q12 26 44 26 Q76 26 78 88 Z", a, ink, 6), path("M64 88 Q66 44 96 44 Q126 44 128 88 Z", b, ink, 6),
               path("M28 58 Q32 42 44 40 M82 70 Q86 58 96 56", stroke="#ffffff", sw=7, op=.8))


def cane(ink, a, b):
    hook = "M48 78 V34 Q48 14 66 14 Q84 14 84 34"
    return svg(120, 80, path(hook, stroke=ink, sw=20), path(hook, stroke=a, sw=13),
               path("M43 66 l11 -8 M43 48 l11 -8 M46 26 l12 4 M66 9 l3 12 M80 24 l9 -5", stroke=b, sw=6))


def drift(ink, base, light):
    return svg(120, 80, path("M6 77 Q22 40 50 48 Q70 26 92 50 Q110 54 115 77 Z", base, ink, 5), path("M28 58 Q38 50 50 54 M66 46 Q76 40 86 50", stroke=light, sw=6))


def props(skin):
    r = np.random.default_rng(sum(map(ord, skin)))
    if skin == "meadow":
        ink = "#26331f"
        return {"tree_a": leafy(r, ink, "#7a5636", ["#3f6b35", "#4f7f3d", "#639247", "#7ca854", "#a3c169"], True),
                "tree_b": leafy(r, ink, "#83603f", ["#4b6f2f", "#66893a", "#829f45", "#a2b455", "#c4c76f"], False),
                "rock": rock(r, "#3a3833", "#99968c", "#c4c0b2"),
                "small_a": tuft(r, "#3b5a30", ["#4f7d3c", "#6d9a4a", "#8db35b"]),
                "small_b": tuft(r, "#3b5a30", ["#568341", "#739c4d"], ["#f2e9f5", "#f0c94e", "#b99ae0"]),
                "small_c": tuft(r, "#3b5a30", ["#568341", "#739c4d"], ["#ffffff", "#f7d9e4"])}
    if skin == "snow":
        ink = "#2b3a4d"
        return {"tree_a": pine(r, ink, "#6d5547", ["#3f6e70", "#4a7d7b", "#5a8f88"], "#f4f8fa"),
                "tree_b": bare(ink, "#8a7568", "#f4f8fa"),
                "rock": rock(r, ink, "#8c9bb0", "#b9c6d6", "#f4f8fa"),
                "small_a": drift("#8fa6bd", "#f0f5f8", "#ffffff"),
                "small_b": tuft(r, "#51677c", ["#8fb0c2", "#b7cfdb", "#dfeaf0"]),
                "small_c": tuft(r, "#4d5f4d", ["#6d8a78", "#8aa594"], ["#d9564f", "#c94843"])}
    if skin == "desert":
        ink = "#4a2c22"
        return {"tree_a": cactus(ink, "#6f8f4e", "#a3b96b", "#e88a9a"),
                "tree_b": palm(ink, "#a5754c", "#6f8a45", "#91a556"),
                "rock": rock(r, ink, "#b8694a", "#dc9470"),
                "small_a": tuft(r, "#8a6637", ["#a98a4a", "#c4a55c", "#d8bd76"]),
                "small_b": tuft(r, "#5b6b3a", ["#7d9150", "#98a861"], ["#e88a9a", "#f0b45a"]),
                "small_c": rock(r, ink, "#c98660", "#e8b590")}
    ink = "#5c3a4a"
    return {"tree_a": lolly(ink, "#ff9fb8", "#fff2f5"),
            "tree_b": floss(r, ink, ["#c99ae0", "#d9b0ea", "#e9c6f2", "#f6dcf8"]),
            "rock": gumdrops(ink, "#8fcdf0", "#ffd27a"),
            "small_a": cane(ink, "#fffaf5", "#ef6f80"),
            "small_b": tuft(r, "#5f9c86", ["#7cc3a6", "#93d3b8"], ["#ff9fb8", "#ffd27a", "#a9b8f5"]),
            "small_c": gumdrops(ink, "#c8a4ec", "#ff9fb8")}


def make(skin):
    out = os.path.join(ROOT, skin)
    os.makedirs(out, exist_ok=True)
    for i, slot in enumerate(STROKES):
        paint(slot, PALETTES[skin][slot], i + 1).save(os.path.join(out, slot + ".webp"), quality=82, method=4)
    for name, text in props(skin).items():
        with open(os.path.join(out, name + ".svg"), "w") as f:
            f.write(text)


def main():
    args = sys.argv[1:]
    if args and args[0] == "--tile":
        seamless(args[1]).save(args[2], quality=88)
        return
    for skin in args or PALETTES:
        make(skin)
        print("wrote", skin)


if __name__ == "__main__":
    main()
