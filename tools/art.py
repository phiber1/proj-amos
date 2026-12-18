#!/usr/bin/env python3
"""art.py: Amos's frames, pre-shifted for the game's own drawing (not
compiled sprites: ten frames of those would take 8K).

    art.py SPR OUT          OUT: amos_pre, every frame of SPR (sprites
                            named amos_*, 8 x 12, artifact) at each of
                            the 4 pixel shifts, his pixels and the rest
    art.py shots SPR OUT    OUT: shot_pre, the shots' shapes (shot_n,
                            shot_ne ... shot_nw: at most 6 x 6), each at
                            the 4 shifts, 6 rows of 3 bytes (XORed on and
                            off); shot_half, each shape's half width, height

Amos is drawn pixel by pixel: his old frame's pixels erased and his new
one's drawn, row by row (never missing to the beam), nothing else on the
screen touched; he dies when one of his pixels would land on a wall's.
A frame at shift s (his left pixel's place in its byte): 12 rows of 6
bytes, the 3 bytes he covers: their pixels NOT his (kept: AND), then his
pixels (OR) (AF_SIZE = 4 x 72 bytes).

Public domain (Unlicense)."""
import sys

VAL = {"O": 2, "B": 1, "W": 3}
ORDER = ["s", "d0", "d1", "u0", "u1", "r0", "r1", "l0", "l1", "x"]


def frames(path):
    out, name, rows = {}, None, []
    for line in open(path):
        t = line.rstrip("\n")
        if t.startswith("sprite "):
            name, rows = t.split()[1], []
        elif t.strip() == "end" and name:
            out[name] = rows
            name = None
        elif name:
            rows.append(t)
    return out


def shifted(rows, s):
    """12 rows of 6 bytes at shift s: 3 bytes kept (not his pixels), 3 his"""
    out = []
    for r in range(12):
        art = rows[r].ljust(8, "K")
        keep, data = 0xFFFFFF, 0
        for i, c in enumerate(art[:8]):
            if c in "OBW":
                sh = 22 - 2 * (s + i)
                keep &= ~(3 << sh)
                data |= VAL[c] << sh
        out += [(keep >> 16) & 255, (keep >> 8) & 255, keep & 255,
                (data >> 16) & 255, (data >> 8) & 255, data & 255]
    return out


SHOTS = ["n", "ne", "e", "se", "s", "sw", "w", "nw"]


def shots(spr, out):
    f = frames(spr)
    L = ["; shots_art.inc: made by tools/art.py from " + spr + " (don't edit)",
         "SHOT_ROWS       equ     6",
         "SHOT_SIZE       equ     4*6*3"]
    halves = [[], []]
    data = []
    for d in SHOTS:
        rows = [r for r in f["shot_" + d]]
        w, h = max(len(r) for r in rows), len(rows)
        if w > 6 or h > 6:
            sys.exit(f"art: shot_{d}: bigger than 6 x 6")
        halves[0].append(w // 2)
        halves[1].append(h // 2)
        for s_ in range(4):
            for r in range(6):
                art = rows[r] if r < h else ""
                v = 0
                for i, c in enumerate(art):
                    v |= VAL.get(c, 0) << (22 - 2 * (s_ + i))
                data += [(v >> 16) & 255, (v >> 8) & 255, v & 255]
    L.append("shot_half:      fcb     " + ",".join(map(str, halves[0])) + "         ; (half a shape's width,")
    L.append("                fcb     " + ",".join(map(str, halves[1])) + "         ; ... height)")
    L.append("shot_pre:")
    for i in range(0, len(data), 18):
        L.append("                fcb     " + ",".join(f"${v:02X}" for v in data[i:i + 18]))
    open(out, "w").write("\n".join(L) + "\n")


def main():
    if sys.argv[1] == "shots":
        return shots(sys.argv[2], sys.argv[3])
    spr, out = sys.argv[1], sys.argv[2]
    f = frames(spr)
    L = ["; amos_art.inc: made by tools/art.py from " + spr + " (don't edit)",
         "AF_SIZE         equ     4*12*6"]
    for i, k in enumerate(ORDER):
        L.append(f"AF_{k.upper():<12}equ     {i}")
    L.append("amos_pre:")
    for k in ORDER:
        rows = f["amos_" + k]
        if len(rows) != 12 or any(len(r) > 8 for r in rows):
            sys.exit(f"art: amos_{k}: not 8 x 12")
        for s in range(4):
            b = shifted(rows, s)
            for i in range(0, len(b), 18):
                L.append("                fcb     " + ",".join(f"${v:02X}" for v in b[i:i + 18]))
    open(out, "w").write("\n".join(L) + "\n")


if __name__ == "__main__":
    main()
