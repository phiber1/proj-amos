#!/usr/bin/env python3
"""rooms.py: AMOS's room interiors (rooms/NNN.txt): drawn as the game's
screen, checked against the map.

    rooms.py new NNN        write rooms/NNN.txt: the room's template (an
                            open room's plus, a hall's tube), from the map
    rooms.py design [--fresh]  every room drawn: open rooms' barriers (a room
                            whose design still passes is kept, unless --fresh)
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
    ?   (one of those) where the room's object is always a question mark
        giving bonus points, always 500 (room 000, the start: see FIXED)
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


# each area: its rock, its walls.  A's walls a dither of blue, orange and
# white (a diagonal checker, 3 pixels across, 3 line pairs down); the later
# areas' walls solid, each its color (its door's key's: tools/maps.py).  (A
# wall's color may repeat only every 3 pixels across, and 2 or 3 line pairs
# down: the game keeps 36 bytes an area, tools/world.py)
DITHER = [B, O, W]
STYLE = {
    "A": (lambda x, y: B if grain(x, y) % 5 == 0 else K, lambda x, y: DITHER[(x + y // 2) % 3]),
    "B": (lambda x, y: O if grain(x, y) % 5 == 0 else K, lambda x, y: B),
    "C": (lambda x, y: W if grain(x, y) % 6 == 0 else K, lambda x, y: W),
    "D": (lambda x, y: (O if grain(x, y) % 2 else B) if grain(x, y) % 9 < 2 else K, lambda x, y: O),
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
        bad = set(l) - set("#R*? ")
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


def lair(sides):
    """the HAZE lair (Mark): shaped like no other room: a plus on top (its
    top capped by a wall), the bottom half a rectangle out to the lower
    corners; its way in (west) and, east, the way out the game keeps sealed
    till the missile's self-destruct (the escape: no room beyond it)"""
    g = []
    for r in range(ROWS):
        if r == 0:
            g.append("R" * CORNER_C + "#" * (COLS - 2 * CORNER_C) + "R" * CORNER_C)
        elif r < CORNER_R:
            g.append("R" * CORNER_C + "#" + " " * (COLS - 2 * CORNER_C - 2) + "#" + "R" * CORNER_C)
        elif r == CORNER_R:
            g.append("#" * (CORNER_C + 1) + " " * (COLS - 2 * CORNER_C - 2) + "#" * (CORNER_C + 1))
        elif r <= 18:
            row = (" " if "W" in sides else "#") + " " * (COLS - 2) + " "
            g.append(row[:16] + "*" + row[17:] if r == 14 else row)     # (its spot: the middle)
        elif r < ROWS - 1:
            g.append("#" + " " * (COLS - 2) + "#")
        else:
            g.append("#" * COLS)
    return g


def template(w, n):
    """a room's template: a hall's tube; an open room's plus (a challenge
    room's too: its north and south arms closed by end walls, no exits
    there; the game draws its cycling walls, top to bottom); the lair's own"""
    sides = set(w.exits[n])
    if w.kind(n) == "F":
        return lair(sides)
    return tube(sides) if w.kind(n) == "H" else plus(sides)


# ---------------------------------------------------------------- drawing
def raster(g, area, rock=None):
    """the play area's pixels (128 by PLAY): floor 0, a wall's or rock's color
    (rock: the rock's pixels, else the area's grain)"""
    rock, wall = rock or STYLE[area][0], STYLE[area][1]
    p = [[K] * 128 for _ in range(PLAY)]
    solid = [[False] * 128 for _ in range(PLAY)]    # (a wall's own pixels: deadly)
    at = lambda x, y: g[y][x] if 0 <= x < COLS and 0 <= y < ROWS else None

    def wl(cx, cy, dx, dy):
        """a wall that way: a wall cell, or beyond the screen's edge when the
        wall runs straight to it (a wall the other way, none across)"""
        n = at(cx + dx, cy + dy)
        if n == "#":
            return True
        if n is not None:
            return False
        across = at(cx + dy, cy + dx) == "#" or at(cx - dy, cy - dx) == "#"
        return at(cx - dx, cy - dy) == "#" and not across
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
                    if at(cx + dx, cy + dy) in ("R", None) and not wl(cx, cy, dx, dy):   # (beyond the screen: rock)
                        xs = range(x0 + 2, x0 + 4) if dx > 0 else range(x0, x0 + 2) if dx < 0 else range(x0, x0 + 4)
                        ys = range(y0 + 3, y0 + 6) if dy > 0 else range(y0, y0 + 3) if dy < 0 else range(y0, y0 + 6)
                        for y in ys:
                            for x in xs:
                                p[y][x] = rock(x, y)
                                solid[y][x] = True
                xs, ys = [x0 + 1, x0 + 3], [y0 + 2, y0 + 5]     # the wall's middle
                if wl(cx, cy, -1, 0): xs[0] = x0
                if wl(cx, cy, 1, 0): xs[1] = x0 + 4
                for y in range(ys[0], ys[1]):
                    for x in range(xs[0], xs[1]):
                        p[y][x] = wall(x, y); solid[y][x] = True
                xs, ys = [x0 + 1, x0 + 3], [y0 + 2, y0 + 5]
                if wl(cx, cy, 0, -1): ys[0] = y0
                if wl(cx, cy, 0, 1): ys[1] = y0 + 6
                for y in range(ys[0], ys[1]):
                    for x in range(xs[0], xs[1]):
                        p[y][x] = wall(x, y); solid[y][x] = True
    return p, solid


CHAL_X = (40, 76)           # a challenge's cycling walls: their left pixels,
CHAL_W = 12                 # ... their thickness,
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
FIXED = {0: "?"}            # rooms whose object is set: the start's is always a
                            # ... question mark giving 500 points, nothing else (Mark)


def in_grid(cx, cy):
    """an object spot inside the plus's upright part, the barriers' 3x3 grid
    (its picture, the spot's cell and the one left of it, 12 lines round
    its middle, between the side walls: never out in an arm by an exit)"""
    return CORNER_C + 3 <= cx <= COLS - 1 - CORNER_C - 3 and 3 <= cy <= ROWS - 4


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
    if w.kind(n) == "F":
        sides.add("E")      # (the lair's escape: open, no room beyond)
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
            spots = [(cx, cy) for cy in range(ROWS) for cx in range(COLS) if g[cy][cx] in "*?"]
            fixed = sum(r.count("?") for r in g)
            if fixed != (1 if n in FIXED else 0):
                errs.append(f"{n:03d}: {fixed} fixed question-mark spots (?), {1 if n in FIXED else 0} wanted")
            if w.kind(n) in "OSFCK" and not spots:
                errs.append(f"{n:03d}: no object spot (*)")
            for cx, cy in spots:
                if not in_grid(cx, cy):
                    errs.append(f"{n:03d}: object spot at column {cx + 1}, line {cy + 1} out of the 3x3 grid")
                x, y = cx * CX + CX // 2 - bw // 2, cy * CY + CY // 2 - bh // 2
                if not any((x + dx, y + dy) in seen for dx in range(-4, 5) for dy in range(-6, 7)):
                    errs.append(f"{n:03d}: object spot at column {cx + 1}, line {cy + 1} out of Amos's reach")
    return errs


# ---------------------------------------------------------------- design
# an open room's barriers (halls, challenges and the lair have none), snapped
# to a 3x3 grid over the plus's upright part (its walls' columns 7 and 24,
# rows 0 and 28): lines at columns 13 and 18, rows 9 and 19 (the arms' walls).
# A barrier is made of whole grid segments (5 to 10 cells: none shorter than
# a segment).  9 rooms get a lone upright, 4 a lone level bar (a free one in
# the middle never alone: a centered pair instead), the rest
# two-axis designs; every grid box stays reachable (sub-rooms, no sealed ones),
# separate barriers 6 cells apart (they're electrified; the middle pair 5), at most 5 segments
GX, GY = (7, 13, 18, 24), (0, 9, 19, 28)
SEGS = [("H", j, i) for j in (1, 2) for i in range(3)] + [("V", i, j) for i in (1, 2) for j in range(3)]


def run(x0, y0, x1, y1):
    return [(x, y) for y in range(min(y0, y1), max(y0, y1) + 1) for x in range(min(x0, x1), max(x0, x1) + 1)]


def seg_cells(e):
    t, a, b = e
    return run(GX[b], GY[a], GX[b + 1], GY[a]) if t == "H" else run(GX[a], GY[b], GX[a], GY[b + 1])


def seg_ends(e):
    t, a, b = e
    return {(b, a), (b + 1, a)} if t == "H" else {(a, b), (a, b + 1)}


def seg_boxes(e):
    """the two grid boxes a segment parts (column, row)"""
    t, a, b = e
    return ((b, a - 1), (b, a)) if t == "H" else ((a - 1, b), (a, b))


def pieces(es):
    """the barriers: segments joined end to end"""
    out = []
    for e in es:
        joined = [p for p in out if any(seg_ends(e) & seg_ends(f) for f in p)]
        for p in joined:
            out.remove(p)
        out.append(sum(joined, [e]))
    return out


def grid_ok(es):
    adj = {(c, r): [] for c in range(3) for r in range(3)}
    for e in SEGS:
        if e not in es:
            p, q = seg_boxes(e)
            adj[p].append(q)
            adj[q].append(p)
    seen, st = {(0, 0)}, [(0, 0)]
    while st:
        for q in adj[st.pop()]:
            if q not in seen:
                seen.add(q)
                st.append(q)
    if len(seen) < 9:
        return False                # (a sealed box)
    for r in range(3):              # (a middle-column box walled both sides and at one
        if (("V", 1, r) in es and ("V", 2, r) in es        # ... end: a narrow upright dead
                and (r == 0 or ("H", r, 1) in es or r == 2 or ("H", r + 1, 1) in es)):
            return False            # ... end, too tight to turn in at fast step)
    ps = [[c for e in p for c in seg_cells(e)] for p in pieces(es)]
    return all(min(max(abs(x - u), abs(y - v)) for x, y in ps[i] for u, v in ps[k]) >= 6
               for i in range(len(ps)) for k in range(i))


def flip_x(e):
    t, a, b = e
    return (t, a, 2 - b) if t == "H" else (t, 3 - a, b)


def flip_y(e):
    t, a, b = e
    return (t, 3 - a, b) if t == "H" else (t, a, 2 - b)


TURNS = [lambda e: e, flip_x, flip_y, lambda e: flip_x(flip_y(e))]


MID_V = frozenset({("V", 1, 1), ("V", 2, 1)})         # the free middle uprights, the pair
MID_H = frozenset({("H", 1, 1), ("H", 2, 1)})         # the free middle bars, the pair
MIDDLE = [{e} for e in MID_V | MID_H]                   # (one of them alone: not used)


def designs():
    """every grid design, grouped by shape (its mirror images together):
    {kind: [[design, its mirror images...], ...]}"""
    groups = {}
    for m in range(1, 1 << len(SEGS)):
        es = frozenset(SEGS[i] for i in range(len(SEGS)) if m >> i & 1)
        if len(es) > 5 or not grid_ok(es):
            continue
        key = min(tuple(sorted(map(t, es))) for t in TURNS)
        groups.setdefault(key, set()).add(es)
    out = {"vert": [], "horiz": [], "two": []}
    for key, g in sorted(groups.items()):
        axes = {e[0] for e in key}
        if len(axes) == 2:
            out["two"].append(sorted(g, key=sorted))
        elif len(pieces(key)) == 1 and len({e[1] for e in key}) == 1 and set(key) not in MIDDLE:
            out["vert" if axes == {"V"} else "horiz"].append(sorted(g, key=sorted))
    for k, pair in (("vert", MID_V), ("horiz", MID_H)):     # (a free bar: never alone; two,
        out[k].append([pair])                               # ... centered, 5 apart allowed)
    return out


def name(es):
    return " ".join(f"{t}{GY[a]}:{GX[b]}-{GX[b + 1]}" if t == "H" else f"{t}{GX[a]}:{GY[b]}-{GY[b + 1]}"
                    for t, a, b in sorted(es))


def design(w, n, kind, es, rng):
    """room n with the barrier segments given and three object spots; its problems"""
    g = [list(r.replace("*", " ")) for r in template(w, n)]
    for e in es:
        for x, y in seg_cells(e):
            g[y][x] = "#"
    free = [(x, y) for y in range(2, ROWS - 2) for x in range(2, COLS - 2) if in_grid(x, y)
            and all(g[y + dy][x + dx] == " " for dy in range(-2, 3) for dx in range(-2, 3))]
    for i, (x, y) in enumerate(rng.sample(free, 3)):
        g[y][x] = "?" if i == 0 and n in FIXED else "*"
    lines = ["".join(r).rstrip() for r in g]
    open(path(n), "w").write(f"; room {n:03d}: open room, area {w.at[n][0]}, exits "
                             f"{''.join(sorted(w.exits[n]))}, barriers: {kind} {name(es)}\n" + "\n".join(lines) + "\n")
    return check_room(w, n)


def parse(n):
    """an open room's barrier kind and segments, from its file's first line"""
    try:
        head = open(path(n)).readline()
    except OSError:
        return None, None
    if "barriers:" not in head:
        return None, None
    kind, *names = head.split("barriers:")[1].split()
    es = set()
    for nm in names:
        t, rest = nm[0], nm[1:]
        at, span = rest.split(":")
        lo = int(span.split("-")[0])
        es.add((t, GY.index(int(at)), GX.index(lo)) if t == "H" else (t, GX.index(int(at)), GY.index(lo)))
    return kind, frozenset(es)


def design_all(w, fresh=False):
    """every room: halls, challenges, the lair from their templates; the
    open rooms' barriers: 9 lone upright, 4 lone level (spread through
    the areas), the rest two-axis.  A room whose design still passes the
    rules keeps it (unless fresh); the others get the shape least used,
    so a rule change redraws only the rooms it rules out"""
    import random
    os.makedirs(ROOMS, exist_ok=True)
    opens = sorted((n for n in w.at if w.kind(n) in "OS"), key=lambda n: (w.at[n][0], w.at[n][2], w.at[n][1]))   # (reading order)
    D = designs()
    shape = {es: (k, i) for k in D for i, g in enumerate(D[k]) for es in g}
    keep, rewrite = {}, {}
    kinds = {}
    if not fresh:           # (rooms whose design still passes keep it and its kind;
        for n in opens:     # ... one whose exits changed, redrawn with the same barriers)
            k, es = parse(n)
            if k is not None and shape.get(es, (None,))[0] == k:
                kinds[n] = k
                head = open(path(n)).readline()
                spots_ok = all(in_grid(x, y) for y, r in enumerate(read(n)) for x, c in enumerate(r) if c in "*?")
                if f"exits {''.join(sorted(w.exits[n]))}," in head and spots_ok:
                    keep[n] = es
                else:
                    rewrite[n] = es
    want = {"vert": 9, "horiz": 4}
    have = {k: sum(1 for v in kinds.values() if v == k) for k in want}
    new = [n for n in opens if n not in kinds]
    if fresh or not kinds:  # (fresh: spread through the areas)
        step = len(opens) / 13
        picks = [opens[int(i * step + step / 2)] for i in range(13)]
        for i, n in enumerate(picks):
            kinds[n] = "horiz" if i in (1, 4, 7, 10) else "vert"
    else:                   # (else the new rooms make up the counts)
        for n in new:
            for k in ("vert", "horiz"):
                if have[k] < want[k]:
                    kinds[n] = k
                    have[k] += 1
                    break
    for n in opens:
        kinds.setdefault(n, "two")
    used = {k: [0] * len(D[k]) for k in D}
    for n, es in keep.items():
        k, i = shape[es]
        used[k][i] += 1
    redrawn = []
    for n in sorted(w.at):
        if w.kind(n) not in "OS":
            kind = {"H": "hall", "C": "challenge room", "K": "key challenge room", "F": "the HAZE lair"}[w.kind(n)]
            open(path(n), "w").write(f"; room {n:03d}: {kind}, area {w.at[n][0]}, exits "
                                     f"{''.join(sorted(w.exits[n]))}\n" + "\n".join(template(w, n)) + "\n")
            continue
        if n in keep:
            continue
        k = kinds[n]
        rng = random.Random(n * 7919 + 17)
        if n in rewrite:
            if design(w, n, k, rewrite[n], rng):
                sys.exit(f"rooms: {n:03d}: its barriers no longer pass")
            redrawn.append(n)
            continue
        order = sorted(range(len(D[k])), key=lambda i: (used[k][i], rng.random()))
        for i in order:
            es = rng.choice(D[k][i])
            if not design(w, n, k, es, rng):
                used[k][i] += 1
                redrawn.append(n)
                break
        else:
            sys.exit(f"rooms: {n:03d}: no {k} design that passes")
    from collections import Counter
    print(Counter(kinds.values()), {k: len(v) for k, v in D.items()}, "shapes;",
          f"redrawn: {' '.join(f'{n:03d}' for n in redrawn) or 'none'}")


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
        design_all(w, "--fresh" in sys.argv)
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
