#!/usr/bin/env python3
"""tart.py OUT.inc: the title's pictures (src/title.asm), from the game's
sprites (sprites/*.spr), plain: each its bytes a row (2 bits a pixel,
O orange 10, B blue 01, W white 11, else black), unshifted, its blank
rows at the bottom left off; TA_name_W its bytes across, TA_name_R its
rows.  The key and keyhole in key h's colors (tools/maps.py COLORS).

Public domain (Unlicense)."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import art                                          # noqa: E402
import maps                                         # noqa: E402

VAL = {"O": 2, "B": 1, "W": 3}
SPR = os.path.join(HERE, "..", "sprites")
KEY = "h"                                           # (the key shown: its colors)
PICS = [("amos", "amos.spr", "amos_s"), ("haze", "haze.spr", "haze"),
        ("thug", "robots.spr", "thug0"), ("goon", "robots.spr", "goon0"), ("dork", "robots.spr", "dork0"),
        ("key", "objects.spr", "key"), ("hole", "objects.spr", "keyhole"),
        ("potion", "objects.spr", "potion"), ("qmark", "objects.spr", "qmark")]


def plain(rows):
    loop, stem = maps.COLORS[KEY]
    rows = [r.replace("c", loop).replace("d", stem) for r in rows]
    while rows and not any(ch in VAL for ch in rows[-1]):
        rows.pop()
    w = (max(len(r) for r in rows) + 3) // 4
    out = []
    for r in rows:
        v = 0
        for i, ch in enumerate(r.ljust(4 * w)):
            v = v << 2 | VAL.get(ch, 0)
        out += [(v >> 8 * (w - 1 - k)) & 255 for k in range(w)]
    return w, len(rows), out


def main():
    lines = ["; title_art.inc: made by tools/tart.py from the sprites (do not edit)"]
    cache = {}
    for name, f, spr in PICS:
        if f not in cache:
            cache[f] = art.frames(os.path.join(SPR, f))
        w, h, b = plain(cache[f][spr])
        lines.append(f"TA_{name.upper()}_W equ {w}")
        lines.append(f"TA_{name.upper()}_R equ {h}")
        lines.append(f"ta_{name}:")
        for k in range(0, len(b), 12):
            lines.append("                fcb     " + ",".join(f"${v:02X}" for v in b[k:k + 12]))
    open(sys.argv[1], "w").write("\n".join(lines) + "\n")


if __name__ == "__main__":
    main()
