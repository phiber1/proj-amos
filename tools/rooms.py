#!/usr/bin/env python3
"""rooms.py: AMOS's room interiors (rooms/NNN.txt): drawn as the game's
screen, checked against the map.

    rooms.py new NNN        write rooms/NNN.txt: the room's template (an
                            open room's plus, a hall's tube), from the map
    rooms.py check          every room file: its exits the map's, Amos able
                            to get from each exit to each other, an open
                            room's object spots
    rooms.py png OUT N...   rooms drawn (crisp, and as a CRT shows them)

A room: 29 lines of 32 characters over the play area (128 pixels by 174
lines: a character 4 pixels by 6 lines):

    #   a wall (drawn thin: 2 pixels by 3 lines, joined to the walls
        beside it, right angles only)
    R   rock (the area's grain)
    *   floor where an object may be put
        (a space) floor

The status sits on the rock in the corners (score, lives, keys) and in a
bar under the play area (the room, the area); the template keeps those
corners rock.

Public domain (Unlicense)."""
import os
import subprocess
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
ROOMS = os.path.join(ROOT, "rooms")
sys.path.insert(0, HERE)
import maps                                         # noqa: E402

COLS, ROWS = 32, 29
CX, CY = 4, 6               # a cell: pixels across, lines down
PLAY = ROWS * CY            # 174 lines of play; the bar under them
K, B, O, W = 0, 1, 2, 3
AMOS_W, AMOS_H = 8, 12      # Amos's box (pixels, lines)
MARGIN_X, MARGIN_Y = 1, 2   # room to spare round him (the walls kill)
CORNER_C, CORNER_R = 7, 9   # a standard open room's rock corners (cells): its east-west arms a tube's height (they meet the halls), its north-south part wider


def grain(x, y):
    v = (x * 374761393 + y * 668265263) & 0xFFFFFFFF
    v = (v ^ (v >> 13)) * 1274126177 & 0xFFFFFFFF
    return v ^ (v >> 16)


# each area: its rock, its walls (paired for contrast; see the mockups)
STYLE = {
    "A": (lambda x, y: B if grain(x, y) % 5 == 0 else K, lambda x, y: O if (x + y // 2) % 2 == 0 else K),
    "B": (lambda x, y: O if grain(x, y) % 5 == 0 else K, lambda x, y: B if (x + y // 2) % 2 == 0 else K),
    "C": (lambda x, y: W if grain(x, y) % 6 == 0 else K, lambda x, y: O if (x + y // 2) % 2 == 0 else K),
    "D": (lambda x, y: (O if grain(x, y) % 2 else B) if grain(x, y) % 9 < 2 else K,
          lambda x, y: B if (x + y // 2) % 2 == 0 else W),
}


def path(n):
    return os.path.join(ROOMS, f"{n:03d}.txt")


def read(n):
    lines = [l.rstrip("\n") for l in open(path(n)) if not l.startswith(";")]
    if len(lines) != ROWS:
        sys.exit(f"rooms: {n:03d}: {len(lines)} lines, not {ROWS}")
    g = []
    for i, l in enumerate(lines):
        if len(l) > COLS:
            sys.exit(f"rooms: {n:03d}: line {i + 1}: {len(l)} characters, more than {COLS}")
        l = l.ljust(COLS)
        bad = set(l) - set("#R* ")
        if bad:
            sys.exit(f"rooms: {n:03d}: line {i + 1}: {''.join(sorted(bad))}")
        g.append(l)
    return g


# ---------------------------------------------------------------- templates
def plus(sides):
    """the standard open room: rock corners, walls round the plus, its arms
    open to the screen's edge on its exits' sides"""
    g = [[" "] * COLS for _ in range(ROWS)]
    r0, r1 = CORNER_R, ROWS - 1 - CORNER_R          # the across arm's walls' rows
    c0, c1 = CORNER_C, COLS - 1 - CORNER_C          # the up-down arm's walls' columns
    for y in range(ROWS):
        for x in range(COLS):
            if (x < c0 or x > c1) and (y < r0 or y > r1):
                g[y][x] = "R"
    for x in range(COLS):                           # the across arm's walls
        if x <= c0 or x >= c1:
            g[r0][x] = g[r1][x] = "#"
    for y in range(ROWS):                           # the up-down arm's walls
        if y <= r0 or y >= r1:
            g[y][c0] = g[y][c1] = "#"
    # an exit: its opening the same width as a hall's tube (jambs narrowing
    # the arm's end to it), so rooms and halls meet exactly
    if "N" in sides or "S" in sides:
        for y in ([0] if "N" in sides else []) + ([ROWS - 1] if "S" in sides else []):
            for x in range(c0, c1 + 1):
                if x <= TUBE_C[0] or x >= TUBE_C[1]:
                    g[y][x] = "#"
    if "W" in sides or "E" in sides:
        for x in ([0] if "W" in sides else []) + ([COLS - 1] if "E" in sides else []):
            for y in range(r0, r1 + 1):
                if y <= TUBE_R[0] or y >= TUBE_R[1]:
                    g[y][x] = "#"
    if "N" not in sides:
        for x in range(c0, c1 + 1):
            g[0][x] = "#"
    if "S" not in sides:
        for x in range(c0, c1 + 1):
            g[ROWS - 1][x] = "#"
    if "W" not in sides:
        for y in range(r0, r1 + 1):
            g[y][0] = "#"
    if "E" not in sides:
        for y in range(r0, r1 + 1):
            g[y][COLS - 1] = "#"
    g[ROWS // 2][COLS // 2] = "*"
    return ["".join(r) for r in g]


TUBE_R = (9, 19)            # a hall's tube: across, its walls' rows (its floor
TUBE_C = (12, 20)           # ... the middle third, about); down, its walls' columns (as wide on a TV as the across part is high)


def tube(sides):
    """a hall: rock all round, a tube from the middle out to each exit's
    side: two sides a straight or an L, three a T, four a cross"""
    floor = [[False] * COLS for _ in range(ROWS)]
    r0, r1, c0, c1 = TUBE_R[0] + 1, TUBE_R[1] - 1, TUBE_C[0] + 1, TUBE_C[1] - 1
    def box(x0, y0, x1, y1):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                floor[y][x] = True
    box(c0, r0, c1, r1)                             # the middle
    if "W" in sides: box(0, r0, c1, r1)
    if "E" in sides: box(c0, r0, COLS - 1, r1)
    if "N" in sides: box(c0, 0, c1, r1)
    if "S" in sides: box(c0, r0, c1, ROWS - 1)
    g = [["R"] * COLS for _ in range(ROWS)]
    for y in range(ROWS):
        for x in range(COLS):
            if floor[y][x]:
                g[y][x] = " "
            elif any(0 <= y + dy < ROWS and 0 <= x + dx < COLS and floor[y + dy][x + dx]
                     for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                g[y][x] = "#"                       # (the tube's walls, round its floor)
    return ["".join(r) for r in g]


def template(w, n):
    """a room's template: a hall's tube; an open room's plus (a challenge
    room's too: its north and south arms closed by end walls, no exits
    there; the game draws its cycling walls, top to bottom)"""
    sides = set(w.exits[n])
    return tube(sides) if w.kind(n) == "H" else plus(sides)


# ---------------------------------------------------------------- drawing
def raster(g, area):
    """the play area's pixels (128 by PLAY): floor 0, a wall's or rock's color"""
    rock, wall = STYLE[area]
    p = [[K] * 128 for _ in range(PLAY)]
    solid = [[False] * 128 for _ in range(PLAY)]    # (a wall's own pixels: deadly)
    at = lambda x, y: g[y][x] if 0 <= x < COLS and 0 <= y < ROWS else None
    for cy in range(ROWS):
        for cx in range(COLS):
            ch = g[cy][cx]
            x0, y0 = cx * CX, cy * CY
            if ch == "R":
                for y in range(y0, y0 + CY):
                    for x in range(x0, x0 + CX):
                        p[y][x] = rock(x, y)
                        solid[y][x] = True
            elif ch == "#":
                # rock on a side: the cell's half that way rock too
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if at(cx + dx, cy + dy) in ("R", None):     # (beyond the screen: rock)
                        xs = range(x0 + 2, x0 + 4) if dx > 0 else range(x0, x0 + 2) if dx < 0 else range(x0, x0 + 4)
                        ys = range(y0 + 3, y0 + 6) if dy > 0 else range(y0, y0 + 3) if dy < 0 else range(y0, y0 + 6)
                        for y in ys:
                            for x in xs:
                                p[y][x] = rock(x, y)
                                solid[y][x] = True
                xs, ys = [x0 + 1, x0 + 3], [y0 + 2, y0 + 5]     # the wall's middle
                if at(cx - 1, cy) == "#": xs[0] = x0
                if at(cx + 1, cy) == "#": xs[1] = x0 + 4
                for y in range(ys[0], ys[1]):
                    for x in range(xs[0], xs[1]):
                        p[y][x] = wall(x, y); solid[y][x] = True
                xs, ys = [x0 + 1, x0 + 3], [y0 + 2, y0 + 5]
                if at(cx, cy - 1) == "#": ys[0] = y0
                if at(cx, cy + 1) == "#": ys[1] = y0 + 6
                for y in range(ys[0], ys[1]):
                    for x in range(xs[0], xs[1]):
                        p[y][x] = wall(x, y); solid[y][x] = True
    return p, solid


CHAL_X = (44, 80)           # a challenge's cycling walls: their left pixels,
CHAL_W = 5                  # ... their thickness,
SLIT_H = 16                 # ... their slits' height (lines)


def screen(g, area, n, kind="O", slit=60):
    """the whole screen: the play area, the status on it and under it (a
    challenge room: its cycling walls shown, their slits at line slit)"""
    p, _ = raster(g, area)
    if kind in "CK":
        top, bot = (CORNER_R - 8) * CY + 5, (ROWS - 1) * CY + 2
        for x0 in CHAL_X:
            for y in range(top, bot):
                if not slit <= y < slit + SLIT_H:
                    for x in range(x0, x0 + CHAL_W):
                        p[y][x] = W
        for y in range(PLAY // 2 - 6, PLAY // 2 + 6):     # (the center object: a stand-in)
            for x in range(60, 68):
                p[y][x] = B if (y - PLAY // 2) % 4 < 2 else O
    p = p + [[K] * 128 for _ in range(192 - PLAY)]
    font = {}
    src = open(os.path.expanduser("~/mc10-game-engine/tools/mkfont.py")).read()
    exec(src[:src.index("def row")], font)
    def text(col, y, s, c=O):
        for i, ch in enumerate(s):
            for r, row in enumerate(font["G"].get(ch, "... ... ... ... ...").split()):
                for k, b in enumerate(row):
                    if b == "#":
                        p[y + r][(col + i) * 4 + k] = c
    def box(x0, y0, x1, y1):
        for y in range(y0, y1):
            for x in range(x0, x1):
                p[y][x] = K
    if all(g[y][x] == "R" for y in range(3) for x in range(7)):
        box(1, 2, 27, 21); text(1, 4, "001500"); text(1, 12, "024200")
    text(0, PLAY + 6, f"ROOM {n:03d}")
    text(25, PLAY + 6, "AREA " + area)
    return p


def to_bytes(p):
    b = bytearray()
    for row in p:
        for i in range(32):
            v = 0
            for k in range(4):
                v = v << 2 | row[i * 4 + k]
            b.append(v)
    return bytes(b)


# ---------------------------------------------------------------- checks
def edge_open(solid, side):
    """the floor's pixels along a screen edge (an exit there)"""
    if side == "N": return [x for x in range(128) if not solid[0][x]]
    if side == "S": return [x for x in range(128) if not solid[PLAY - 1][x]]
    if side == "W": return [y for y in range(PLAY) if not solid[y][0]]
    return [y for y in range(PLAY) if not solid[y][127]]


def check_room(w, n):
    errs = []
    g = read(n)
    area = w.at[n][0]
    _, solid = raster(g, area)
    sides = set(w.exits[n])
    for s in "NSEW":
        op = edge_open(solid, s)
        if s in sides and not op:
            errs.append(f"{n:03d}: no opening on its {s} side (the map has an exit there)")
        if s not in sides and op:
            errs.append(f"{n:03d}: an opening on its {s} side (the map has none)")
    # Amos (his box and a margin) from each exit to each other: positions on a 1x1 grid
    bw, bh = AMOS_W + 2 * MARGIN_X, AMOS_H + 2 * MARGIN_Y
    ok = [[True] * 128 for _ in range(PLAY)]
    for y in range(PLAY):           # (prefix sums: a box clear of walls and rock)
        pass
    S = [[0] * 129 for _ in range(PLAY + 1)]
    for y in range(PLAY):
        for x in range(128):
            S[y + 1][x + 1] = S[y][x + 1] + S[y + 1][x] - S[y][x] + solid[y][x]
    def clear(x, y):
        if x < 0 or y < 0 or x + bw > 128 or y + bh > PLAY:
            return False
        return S[y + bh][x + bw] - S[y][x + bw] - S[y + bh][x] + S[y][x] == 0
    def starts(s):
        if s == "N": return [(x, 0) for x in range(128 - bw + 1) if clear(x, 0)]
        if s == "S": return [(x, PLAY - bh) for x in range(128 - bw + 1) if clear(x, PLAY - bh)]
        if s == "W": return [(0, y) for y in range(PLAY - bh + 1) if clear(0, y)]
        return [(128 - bw, y) for y in range(PLAY - bh + 1) if clear(128 - bw, y)]
    ss = sorted(sides)
    if ss:
        st = starts(ss[0])
        if not st:
            errs.append(f"{n:03d}: Amos doesn't fit through its {ss[0]} exit")
        else:
            seen = set(st)
            q = deque(st)
            while q:
                x, y = q.popleft()
                for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                    if (nx, ny) not in seen and clear(nx, ny):
                        seen.add((nx, ny))
                        q.append((nx, ny))
            for s in ss[1:]:
                if not any(p in seen for p in starts(s)):
                    errs.append(f"{n:03d}: Amos can't get from its {ss[0]} exit to its {s} exit")
            spots = [(cx, cy) for cy in range(ROWS) for cx in range(COLS) if g[cy][cx] == "*"]
            if w.kind(n) in "OSFCK" and not spots:
                errs.append(f"{n:03d}: no object spot (*)")
            for cx, cy in spots:
                x, y = cx * CX + CX // 2 - bw // 2, cy * CY + CY // 2 - bh // 2
                if not any((x + dx, y + dy) in seen for dx in range(-4, 5) for dy in range(-6, 7)):
                    errs.append(f"{n:03d}: object spot at column {cx + 1}, line {cy + 1} out of Amos's reach")
    return errs


# ---------------------------------------------------------------- design
# a room's barriers (open rooms only: halls, challenges and the lair none):
# lone vertical (9 rooms), lone horizontal (4), the rest two-axis: right
# angles and T's, evenly, some touching the room's top or bottom wall
CX0, CY0 = 15.5, 14         # the room's middle (cells)


def run(x0, y0, x1, y1):
    return [(x, y) for y in range(min(y0, y1), max(y0, y1) + 1) for x in range(min(x0, x1), max(x0, x1) + 1)]


def mirror(cells):
    """point-symmetric through the room's middle"""
    return [(int(2 * CX0 - x), int(2 * CY0 - y)) for x, y in cells]


XL, XR = 10, 21             # barriers: in the plus's middle columns (clear of the
                            # ... east and west passages, 3 from its side walls)


def barriers(kind, rng):
    """a room's barriers (each a list of cells): a lone upright or bar; or a
    two-axis design dividing the plus into sub-rooms: a center C, wall L's,
    shelves, staggered dividers; fewer floating pairs, an L with a T.  Set
    centered and point-symmetric where there are two"""
    attach = rng.random() < 0.45
    if kind == "vert":
        x = rng.randint(14, 17)
        if attach:                          # (a divider from the top or bottom wall)
            n = rng.randint(10, 16)
            return [run(x, 1, x, n)] if rng.random() < 0.5 else [run(x, 27 - n + 1, x, 27)]
        h = rng.randint(5, 8)
        return [run(x, 14 - h, x, 14 + h)]
    if kind == "horiz":
        y, a = rng.randint(12, 16), rng.randint(4, 6)
        return [run(16 - a, y, 15 + a, y)]
    if kind == "C":                         # (a bracket round the middle, open east or west)
        x0, wd = rng.randint(11, 13), rng.randint(5, 7)
        y0 = rng.randint(7, 10)
        y1 = 28 - y0
        c = run(x0, y0, x0, y1) + run(x0, y0, x0 + wd, y0) + run(x0, y1, x0 + wd, y1)
        return [c if rng.random() < 0.5 else [(int(2 * CX0 - x), y) for x, y in c]]
    if kind == "LLw":                       # (an L down from the top wall, its twin up from the bottom)
        x, n, a = rng.randint(XL + 1, 13), rng.randint(9, 12), rng.randint(4, 6)
        one = run(x, 1, x, n) + run(x, n, x + a, n)
        return [one, mirror(one)]
    if kind == "shelf":                     # (from the north part's side wall; its twin in the south)
        y, a = rng.randint(4, 6), rng.randint(6, 9)
        one = run(8, y, 8 + a, y)
        if rng.random() < 0.5:              # (a drop at its end: a sub-room's corner)
            one += run(8 + a, y, 8 + a, y + rng.randint(2, 3))
        return [one, mirror(one)]
    if kind == "stagger":                   # (dividers from the top and bottom, offset: an S)
        x, n, a = rng.randint(11, 12), rng.randint(9, 11), rng.randint(2, 3)
        one = run(x, 1, x, n) + run(x, n, x + a, n)
        return [one, mirror(one)]
    if kind == "float":                     # (a free pair of right angles)
        a, b = rng.randint(5, 8), rng.randint(5, 9)
        cx, cy = rng.randint(XL, 13), rng.randint(5, 9)
        one = run(cx, cy, cx + a, cy) + run(cx, cy, cx, cy + b)
        return [one, mirror(one)]
    r0, r1 = CORNER_R, ROWS - 1 - CORNER_R
    if kind == "ext":                       # (a corner's arm wall run on into the room, perhaps
        a = rng.randint(6, 10)              # ... turning at its end; its twin from the far corner)
        one = run(CORNER_C + 1, r0, CORNER_C + a, r0)
        d = rng.choice((0, 2, 3, 4, -2, -3, -4))
        if d:
            one += run(CORNER_C + a, r0, CORNER_C + a, r0 + d)
        return [one, mirror(one)]
    if kind == "extV":                      # (both walls of one arm run on: a passage into the
        a = rng.randint(5, 8)               # ... room, perhaps a nook turned into each lobe;
        d = rng.choice((0, 3, 4))           # ... a divider in the other half)
        top = run(CORNER_C + 1, r0, CORNER_C + a, r0)
        if d:
            top += run(CORNER_C + a, r0 - d, CORNER_C + a, r0)
        bot = [(x, 2 * CY0 - y) for x, y in top]
        x = rng.randint(18, 20)
        n = rng.randint(9, 13)
        div = run(x, 1, x, n) if rng.random() < 0.5 else run(x, 27 - n + 1, x, 27)
        parts = [top, [(x, int(y)) for x, y in bot], div]
        if rng.random() < 0.5:              # (the passage from the east instead)
            parts = [[(int(2 * CX0 - x), y) for x, y in p] for p in parts]
        return parts
    if kind == "U":                         # (a three-sided bay in the middle, open up or down)
        wd, b = rng.randint(6, 9), rng.randint(4, 6)
        x0 = int(CX0 - wd / 2 + rng.choice((0, 0.5)))
        y0 = rng.randint(9, 11)
        one = run(x0, y0, x0 + wd, y0) + run(x0, y0, x0, y0 + b) + run(x0 + wd, y0, x0 + wd, y0 + b)
        return [one if rng.random() < 0.5 else [(x, 28 - y) for x, y in one]]
    if kind == "hook":                      # (down from the top wall, across, down again; its twin up)
        x, n, a = rng.randint(XL + 1, 13), rng.randint(6, 9), rng.randint(3, 5)
        one = run(x, 1, x, n) + run(x, n, x + a, n) + run(x + a, n, x + a, n + rng.randint(2, 3))
        return [one, mirror(one)]
    # LT: a long right angle (perhaps from the top wall), a free T opposite
    if attach:
        x, n, a = rng.randint(XL + 1, 13), rng.randint(9, 12), rng.randint(3, 5)
        L = run(x, 1, x, n) + run(x, n, x + a, n)
    else:
        a, b = rng.randint(4, 6), rng.randint(5, 8)
        x, y = rng.randint(XL, 13), rng.randint(5, 9)
        L = run(x, y, x + a, y) + run(x, y, x, y + b)
    t, st = rng.randint(2, 3), rng.randint(3, 5)
    tx, ty = rng.randint(18, XR - t), rng.randint(17, 22)
    T = run(tx - t, ty, tx + t, ty) + run(tx, ty - st, tx, ty)
    return [L, T]


def design(w, n, kind):
    """room n's barriers of the kind given; tried until they're clear of one
    another (6 cells: they're electrified), of the room's sides (2: only the top or bottom wall
    may be met), the whole centered, and the room checks"""
    import random
    rng = random.Random(n * 7919 + 17)
    base = template(w, n)
    for _ in range(6000):
        g = [list(r.replace("*", " ")) for r in base]
        parts = barriers(kind, rng)
        cells = [c for part in parts for c in part]
        lobe = lambda y: y < CORNER_R or y > ROWS - 1 - CORNER_R
        arm = lambda y: y in (CORNER_R, ROWS - 1 - CORNER_R)
        if not all((CORNER_C + 1 <= x <= COLS - 2 - CORNER_C if lobe(y) or arm(y) else XL <= x <= XR)
                   and 0 < y < ROWS - 1 and g[y][x] == " " for x, y in cells):
            continue
        across = [(x, y) for x, y in cells if (x - 1, y) in set(cells) or (x + 1, y) in set(cells)]
        if any(y <= 4 or y >= ROWS - 5 for _, y in across):
            continue                        # (no crossbar by the top or bottom wall: no box-ins)
        ok = True
        for i, part in enumerate(parts):    # (apart from one another)
            for other in parts[i + 1:]:
                if min(max(abs(x - u), abs(y - v)) for x, y in part for u, v in other) < 6:
                    ok = False
        cs = set(cells)
        exempt = set()                      # (a run's end meeting a wall head-on: its last
        for x, y in cells:                  # ... three cells needn't keep the clearance)
            nb = [(x + ex, y + ey) for ex, ey in ((1, 0), (-1, 0), (0, 1), (0, -1)) if (x + ex, y + ey) in cs]
            if len(nb) != 1:
                continue
            sx, sy = x - nb[0][0], y - nb[0][1]
            u, v = x + sx, y + sy
            if 0 <= u < COLS and 0 <= v < ROWS and g[v][u] in "#R":
                exempt.update((x - sx * k, y - sy * k) for k in range(3))
        for x, y in cells:                  # (else clear of the room's walls and rock by two)
            if (x, y) in exempt:
                continue
            if any(0 <= x + dx < COLS and 0 <= y + dy < ROWS and g[y + dy][x + dx] in "#R"
                   for dx in (-2, -1, 0, 1, 2) for dy in (-2, -1, 0, 1, 2)):
                ok = False
        xs, ys = [x for x, _ in cells], [y for _, y in cells]
        if kind != "extV" and (abs((min(xs) + max(xs)) / 2 - CX0) > 2.5 or abs((min(ys) + max(ys)) / 2 - CY0) > 3):
            ok = False
        if not ok:
            continue
        for x, y in cells:
            g[y][x] = "#"
        free = [(x, y) for y in range(2, ROWS - 2) for x in range(2, COLS - 2)
                if all(g[y + dy][x + dx] == " " for dy in range(-2, 3) for dx in range(-2, 3))]
        if len(free) < 3:
            continue
        for x, y in rng.sample(free, 3):
            g[y][x] = "*"
        lines = ["".join(r).rstrip() for r in g]
        open(path(n), "w").write(f"; room {n:03d}: open room, area {w.at[n][0]}, exits "
                                 f"{''.join(sorted(w.exits[n]))}, barriers: {kind}\n" + "\n".join(lines) + "\n")
        if not check_room(w, n):
            return kind
    sys.exit(f"rooms: {n:03d}: no {kind} barriers that pass")


def design_all(w):
    """every room: halls, challenges, the lair from their templates; the
    open rooms' barriers: 9 lone vertical, 4 lone horizontal, the rest
    two-axis (right angles, T's, both: evenly), spread through the areas"""
    os.makedirs(ROOMS, exist_ok=True)
    opens = [n for n in sorted(w.at) if w.kind(n) in "OS"]
    kinds = {}
    step = len(opens) / 13
    picks = [opens[int(i * step + step / 2)] for i in range(13)]
    for i, n in enumerate(picks):
        kinds[n] = "vert" if i % 3 != 1 or i >= 12 else "horiz"
    nv = sum(1 for k in kinds.values() if k == "vert")
    for n in picks:         # (exactly 9 vertical, 4 horizontal)
        if nv > 9 and kinds[n] == "vert":
            kinds[n] = "horiz"; nv -= 1
    cycle = ["ext", "C", "extV", "LLw", "U", "shelf", "ext", "hook", "stagger", "extV", "C", "LT", "hook"]
    rest = [n for n in opens if n not in kinds]
    for i, n in enumerate(rest):
        kinds[n] = cycle[i % len(cycle)]
    for n in sorted(w.at):
        if w.kind(n) in "OS":
            design(w, n, kinds[n])
        else:
            kind = {"H": "hall", "C": "challenge room", "K": "key challenge room", "F": "the HAZE lair"}[w.kind(n)]
            open(path(n), "w").write(f"; room {n:03d}: {kind}, area {w.at[n][0]}, exits "
                                     f"{''.join(sorted(w.exits[n]))}\n" + "\n".join(template(w, n)) + "\n")
    from collections import Counter
    print(Counter(kinds.values()))


def main():
    w = maps.World()
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "new":
        n = int(sys.argv[2])
        os.makedirs(ROOMS, exist_ok=True)
        if os.path.exists(path(n)) and "--force" not in sys.argv:
            sys.exit(f"rooms: {path(n)} is there already")
        kind = {"O": "open room", "H": "hall", "S": "the start", "F": "the final room",
                "C": "challenge room", "K": "key challenge room"}[w.kind(n)]
        open(path(n), "w").write(f"; room {n:03d}: {kind}, area {w.at[n][0]}, exits {''.join(sorted(w.exits[n]))}\n"
                                 + "\n".join(template(w, n)) + "\n")
        print(path(n))
    elif cmd == "design":
        design_all(w)
    elif cmd == "check":
        have = sorted(int(f[:3]) for f in os.listdir(ROOMS) if f.endswith(".txt"))
        errs = []
        for n in have:
            errs += check_room(w, n)
        for e in errs:
            print("FAIL", e)
        print(f"{len(have)} rooms drawn of 128; {len(errs)} problems")
        sys.exit(1 if errs else 0)
    elif cmd == "png":
        from PIL import Image
        out, ns = sys.argv[2], [int(a) for a in sys.argv[3:]]
        view = os.path.expanduser("~/mc10-game-engine/tools/rg6view.py")
        lut = os.path.expanduser("~/proj-vmc10/private-notes/vmcx_artifact_lut5.json")
        tmp = os.path.join(ROOT, "build", "rooms")
        os.makedirs(tmp, exist_ok=True)
        ims = []
        for n in ns:
            f = os.path.join(tmp, f"{n:03d}")
            open(f + ".bin", "wb").write(to_bytes(screen(read(n), w.at[n][0], n, w.kind(n))))
            args = ["python3", view, f + ".bin", f + ".png"]
            if os.path.exists(lut):
                args += ["--both", "--lut", lut, "--glow", "0.3"]
            subprocess.run(args, check=True)
            ims.append(Image.open(f + ".png"))
        wd, ht = ims[0].size
        sheet = Image.new("RGB", (wd, ht * len(ims) + 8 * (len(ims) - 1)), (90, 90, 90))
        for i, im in enumerate(ims):
            sheet.paste(im, (0, i * (ht + 8)))
        sheet.save(out)
        print(out)


if __name__ == "__main__":
    main()
