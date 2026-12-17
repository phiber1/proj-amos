#!/usr/bin/env python3
"""art.py: Amos's frames, pre-shifted for the game's own drawing (not
compiled sprites: ten frames of those would take 8K).

    art.py SPR OUT          OUT: amos_pre, every frame of SPR (sprites
                            named amos_*, 8 x 12, artifact) at each of
                            the 4 pixel shifts; amask, the box's pixels
    art.py shots SPR OUT    OUT: shot_pre, the shots' shapes (shot_n,
                            shot_ne ... shot_nw: at most 6 x 6), each at
                            the 4 shifts, 6 rows of 3 bytes (XORed on and
                            off); shot_half, each shape's half width, height

Amos is drawn as a solid box: his 8 x 12 pixels and a black pixel round
them (10 x 14), so a move of a pixel, or a new frame, leaves nothing
behind.  A frame at shift s (the box's left pixel's place in its byte):
14 rows of 4 bytes, the box's 10 pixels from pixel s of the first byte
on (FRAME_SIZE = 4 x 56 bytes).  amask: for each shift, the 4 bytes'
pixels outside the box (kept: AND), the box's own written.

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
    """14 rows of 4 bytes: the box (a black pixel round the art) at shift s"""
    out = []
    for r in range(14):
        px = [0] * 10
        if 1 <= r <= 12:
            art = rows[r - 1].ljust(8, ".")
            px[1:9] = [VAL.get(c, 0) for c in art[:8]]
        v = 0
        for i, p in enumerate(px):
            v |= p << (30 - 2 * (s + i))
        out += [(v >> 24) & 255, (v >> 16) & 255, (v >> 8) & 255, v & 255]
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
         "AF_SIZE         equ     4*14*4"]
    for i, k in enumerate(ORDER):
        L.append(f"AF_{k.upper():<12}equ     {i}")
    L.append("amask:")
    for s in range(4):
        m = 0
        for i in range(10):
            m |= 3 << (30 - 2 * (s + i))
        k = ~m & 0xFFFFFFFF
        L.append("                fcb     " + ",".join(f"${(k >> sh) & 255:02X}" for sh in (24, 16, 8, 0)))
    L.append("amos_pre:")
    for k in ORDER:
        rows = f["amos_" + k]
        if len(rows) != 12 or any(len(r) > 8 for r in rows):
            sys.exit(f"art: amos_{k}: not 8 x 12")
        for s in range(4):
            b = shifted(rows, s)
            for i in range(0, len(b), 16):
                L.append("                fcb     " + ",".join(f"${v:02X}" for v in b[i:i + 16]))
    open(out, "w").write("\n".join(L) + "\n")


if __name__ == "__main__":
    main()
