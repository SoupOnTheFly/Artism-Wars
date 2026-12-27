#!/usr/bin/env python3
"""Cuts the Japanese, Korean and Chinese fonts down to what the game needs.

    pip install fonttools
    python3 tools/lang_fonts.py FOLDER

FOLDER holds the full fonts, saved as ja.ttf, ko.ttf and zh_CN.ttf:
  https://github.com/google/fonts/tree/main/ofl/notosansjp  (also notosanskr, notosanssc)
Each cut font in art/fonts/ keeps the everyday characters of its language, so
that chat and names look right too, and every character of data/lang. Rerun
when tests/test_words.gd misses a character.
"""
import json
import pathlib
import sys

from fontTools import subset, ttLib
from fontTools.varLib import instancer

ROOT = pathlib.Path(__file__).resolve().parent.parent
WEIGHT = 600  # like the engine's own font
# The rows of each national character set that hold its everyday characters.
SETS = {"ja": ("euc_jp", range(1, 48)), "ko": ("euc_kr", range(1, 41)), "zh_CN": ("gb2312", range(1, 56))}
NAMES = "日本語한국어简体中文"


def everyday(codec, rows):
    out = set()
    for row in rows:
        for cell in range(1, 95):
            try:
                out.add(bytes([0xA0 + row, 0xA0 + cell]).decode(codec))
            except UnicodeDecodeError:
                pass
    return out


for code, (codec, rows) in SETS.items():
    texts = json.loads((ROOT / f"data/lang/{code}.json").read_text(encoding="utf-8"))
    chars = everyday(codec, rows) | set("".join(texts.values())) | set(NAMES)
    font = ttLib.TTFont(pathlib.Path(sys.argv[1]) / f"{code}.ttf")
    font = instancer.instantiateVariableFont(font, {"wght": WEIGHT})
    options = subset.Options()
    options.layout_features = ["kern", "locl", "ccmp"]
    options.hinting = False
    cutter = subset.Subsetter(options)
    cutter.populate(unicodes=[ord(c) for c in chars if ord(c) >= 32])
    cutter.subset(font)
    path = ROOT / f"art/fonts/{code}.ttf"
    font.save(path)
    print(f"{path.relative_to(ROOT)}: {len(chars)} characters, {path.stat().st_size // 1024} KB")
