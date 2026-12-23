#!/usr/bin/env python3
"""One shared paint treatment for finished sprite sheets (a trial, not used by the game).

  python3 tools/paint_treatment.py IN.png OUT.png [--palette=fantasy] [--cols=3] [--rows=2]

Merges fine detail into patches, dulls glossy highlights, pulls every color
toward one short palette and roughens the outer edge like a dry brush. The
size and the grid of the sheet stay the same. Needs Pillow and numpy.
"""
import sys
import numpy as np
from PIL import Image

PALETTES = {
    # Warm umbers, ochres and bone with a few muted accents.
    "fantasy": """120e0c 2a1c14 4a2e1c 70452a 9a6536 c48f4e e0bd80 f0e2c0
                  5a1c16 98341f c4582c 2c3320 535c34 83874e 27343a 4d6468 8a9c98 4a3040 7a5668""",
}


def to_lab(rgb):
    c = rgb / 255.0
    c = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = np.array([[.4122, .5363, .0515], [.2119, .6807, .1074], [.0883, .2817, .6300]], np.float32)
    n = np.array([[.2105, .7936, -.0041], [1.9780, -2.4286, .4506], [.0259, .7828, -.8087]], np.float32)
    return np.cbrt(c @ m.T) @ n.T


def box(a, r):
    p = np.pad(a, [(r + 1, r), (r + 1, r)] + [(0, 0)] * (a.ndim - 2), "edge").cumsum(0).cumsum(1)
    k = 2 * r + 1
    return (p[k:, k:] - p[:-k, k:] - p[k:, :-k] + p[:-k, :-k]) / (k * k)


def patches(rgb, a, r):
    """Kuwahara filter: each pixel takes the calmest of its four corners."""
    w = a[..., None] + 1e-4
    q = r // 2
    s = box(np.concatenate([rgb * w, rgb ** 2 * w, w], 2).astype(np.float64), q)
    mean = s[..., :3] / s[..., 6:]
    var = (s[..., 3:6] / s[..., 6:] - mean ** 2).sum(2) + (1 - np.clip(s[..., 6], 0, 1)) * 400
    best, out = None, None
    for dy in (-q, q):
        for dx in (-q, q):
            v, m = np.roll(var, (dy, dx), (0, 1)), np.roll(mean, (dy, dx), (0, 1))
            if best is None:
                best, out = v, m
            else:
                t = v < best
                best = np.where(t, v, best)
                out = np.where(t[..., None], m, out)
    return out


def strokes(h, w, length, seed):
    """Noise smeared along one diagonal, -1..1: the direction of the brush."""
    n = np.random.default_rng(seed).normal(size=(h, w))
    s = sum(np.roll(n, (-i // 2, i), (0, 1)) for i in range(length))
    s = box(s, 1)
    return np.clip(s / (s.std() * 2), -1, 1)


def treat(cell, palette, seed=7):
    px = np.asarray(cell.convert("RGBA")).astype(np.float64)
    rgb, a = px[..., :3], px[..., 3] / 255
    h, w = a.shape
    brush = strokes(h, w, 14, seed)
    soft = patches(rgb, a, 4)
    # Keep the dark line work and the eyes: only the paint between is merged.
    line = np.clip((70 - rgb @ [.3, .59, .11]) / 40, 0, 1)[..., None]
    rgb = soft * (1 - line) + rgb * line
    # Dull the gloss: highlights roll off, shadows sink, colors calm down.
    grey = rgb @ [.3, .59, .11]
    rgb = grey[..., None] + (rgb - grey[..., None]) * .82
    v = np.clip(rgb / 255, 0, 1)
    v = v ** 1.12
    v = np.where(v > .72, .72 + (v - .72) * .6, v)
    lab = to_lab(v * 255) + np.stack([brush * .03, brush * 0, brush * 0], 2)
    # Fewer colors: mostly the nearest palette color, a little of the original.
    pal = np.array([[int(c[i:i + 2], 16) for i in (0, 2, 4)] for c in palette.split()], np.float64)
    d = ((lab[:, :, None] - to_lab(pal)[None, None]) ** 2 * [1, 4, 4]).sum(3)
    out = pal[d.argmin(2)] * .55 + v * 255 * .45 + brush[..., None] * 9
    # Rough edge: the cut-out line wanders along the brush strokes.
    edge = box(a, 2) + strokes(h, w, 9, seed + 1) * .22
    alpha = np.clip((edge - .5) * 5 + .5, 0, 1) * np.clip(box(a, 3) * 6, 0, 1)
    return Image.fromarray(np.dstack([np.clip(out, 0, 255), alpha * 255]).astype(np.uint8), "RGBA")


def main():
    opts = dict(x[2:].split("=") for x in sys.argv[1:] if x.startswith("--"))
    src, dst = [x for x in sys.argv[1:] if not x.startswith("--")]
    cols, rows = int(opts.get("cols", 3)), int(opts.get("rows", 2))
    img = Image.open(src).convert("RGBA")
    cw, ch = img.width // cols, img.height // rows
    out = Image.new("RGBA", img.size)
    for r in range(rows):
        for c in range(cols):
            box_ = (c * cw, r * ch, (c + 1) * cw, (r + 1) * ch)
            out.paste(treat(img.crop(box_), PALETTES[opts.get("palette", "fantasy")]), box_[:2])
    out.save(dst)


if __name__ == "__main__":
    main()
