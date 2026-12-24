#!/usr/bin/env python3
"""art.py: Amos's frames, pre-shifted for the game's own drawing (not
compiled sprites: ten frames of those would take 8K).

    art.py SPR OUT          OUT: amos_pre, every frame of SPR (sprites
                            named amos_*, 8 x 12, artifact) at each of
                            the 4 pixel shifts, his pixels and the rest
    art.py objects SPR AMOS OUT   OUT: obj_art, the objects (keys and
                            keyholes in their colors, potion, question
                            mark) and a life (Amos), 2 bytes x 12 rows
    art.py haze SPR OUT     OUT: haze_pre, HAZE at the 4 shifts (XORed)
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
         "SHOT_SIZE       equ     4*6*3",
         "NSHAPES         equ     10"]
    halves = [[], []]
    data = []
    for d in SHOTS + ["rt", "rg"]:          # (8 ways of Amos's; a Thug's, a Goon's)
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


def objects(spr, amos_spr, out):
    """obj_art: 2 bytes x 12 rows a picture, byte-aligned: 0 unused, 1-9
    the keys, 10-18 the keyholes (a-i), 19 a potion, 20 a question mark,
    21 Amos (a life)"""
    sys.path.insert(0, __import__("os").path.dirname(__file__))
    import maps
    f, a = frames(spr), frames(amos_spr)
    def colored(rows, c, d):
        return [r.replace("c", c).replace("d", d) for r in rows]
    pics = [["........"] * 12]
    pics += [colored(f["key"], *maps.COLORS[k]) for k in maps.KEYS]
    pics += [colored(f["keyhole"], *maps.COLORS[k]) for k in maps.KEYS]
    pics += [f["potion"], f["qmark"], a["amos_s"]]
    L = ["; objects_art.inc: made by tools/art.py from " + spr + " (don't edit)",
         "OB_KEY          equ     1               ; (+ the key: 0-8)",
         "OB_HOLE         equ     10",
         "OB_POTION       equ     19",
         "OB_QMARK        equ     20",
         "OB_LIFE         equ     21",
         "obj_art:"]
    for rows in pics:
        b = []
        for r in rows:
            v = 0
            for i, c in enumerate(r.ljust(8, ".")[:8]):
                v |= VAL.get(c, 0) << (14 - 2 * i)
            b += [v >> 8, v & 255]
        L.append("                fcb     " + ",".join(f"${x:02X}" for x in b))
    open(out, "w").write("\n".join(L) + "\n")


def haze(spr, out):
    """haze_pre: HAZE (Dr. Eggbert Hayes: the egg), at most 10 x 14, each
    of the 4 shifts: HZ_ROWS rows of 4 bytes, XORed on and off"""
    rows = frames(spr)["haze"]
    w, h = max(len(r) for r in rows), len(rows)
    if w > 10 or h > 14:
        sys.exit("art: haze: bigger than 10 x 14")
    L = ["; haze_art.inc: made by tools/art.py from " + spr + " (don't edit)",
         f"HZ_W            equ     {w}",
         f"HZ_ROWS         equ     {h}",
         "haze_pre:"]
    for s_ in range(4):
        for r in rows:
            v = 0
            for i, c in enumerate(r):
                v |= VAL.get(c, 0) << (30 - 2 * (s_ + i))
            L.append("                fcb     " + ",".join(f"${(v >> k) & 255:02X}" for k in (24, 16, 8, 0)))
    open(out, "w").write("\n".join(L) + "\n")


def lair(spr, out):
    """the lair's missile: runs of like rows (REPEAT n ROW in the file: n
    rows), each: its rows, its left and right pixel, its 4 bytes"""
    rows, name = [], None
    for line in open(spr):
        t = line.rstrip("\n")
        if t.startswith("sprite "):
            name = t.split()[1]
        elif t.strip() == "end":
            name = None
        elif name == "missile" and t.strip():
            if t.startswith("REPEAT "):
                _, n, r = t.split()
                rows += [r] * int(n)
            else:
                rows.append(t)
    runs = []
    for r in rows:
        if len(r) != 16:
            sys.exit(f"art: missile row not 16 wide: {r!r}")
        if runs and runs[-1][1] == r:
            runs[-1][0] += 1
        else:
            runs.append([1, r])
    L = ["; lair_art.inc: made by tools/art.py from " + spr + " (don't edit)",
         f"MISSILE_H       equ     {len(rows)}",
         "missile:                                ; (rows, left, right, 4 bytes)"]
    for n, r in runs:
        px = [i for i, c in enumerate(r) if c in "OBW"]
        v = 0
        for i, c in enumerate(r):
            v = v << 2 | VAL.get(c, 0)
        L.append(f"                fcb     {n},{px[0]},{px[-1]}," + ",".join(f"${(v >> k) & 255:02X}" for k in (24, 16, 8, 0)))
    L.append("                fcb     0")
    open(out, "w").write("\n".join(L) + "\n")


def main():
    if sys.argv[1] == "lair":
        return lair(sys.argv[2], sys.argv[3])
    if sys.argv[1] == "haze":
        return haze(sys.argv[2], sys.argv[3])
    if sys.argv[1] == "objects":
        return objects(sys.argv[2], sys.argv[3], sys.argv[4])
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
        for s in range(1 if k == "x" else 4):   # (the blank: one shift does: it's nothing)
            b = shifted(rows, s)
            for i in range(0, len(b), 18):
                L.append("                fcb     " + ",".join(f"${v:02X}" for v in b[i:i + 18]))
    open(out, "w").write("\n".join(L) + "\n")


if __name__ == "__main__":
    main()
