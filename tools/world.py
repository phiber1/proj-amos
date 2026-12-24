#!/usr/bin/env python3
"""world.py: the world as the game reads it (build/world.inc), and the
proof that the game's way of drawing a room gives the rooms tool's
picture of it.

    world.py inc OUT        the include: rooms, barrier segments, the
                            masks a cell is drawn with, rock, wall colors
    world.py check          every room built the game's way (its cells
                            from its template, exits and barrier mask;
                            drawn from the cells' codes) matches
                            rooms/NNN.txt drawn by rooms.py, pixel for pixel

A room, 10 bytes (ROOM_SIZE):

    0-3   the rooms its N, E, S, W exits lead to ($FF: no exit)
    4     the side each exit enters by, two bits each (N in bits 7-6,
          then E, S, W): 0 N, 1 E, 2 S, 3 W (the links needn't be
          Euclidean: a west exit may enter a room from its west)
    5     bits 0-1 the area (0-3, A-D); bit 2 a hall (a tube; else the
          plus); bits 3-5 the kind (0 open, 1 start, 2 lair, 3 challenge,
          4 key challenge, 5 hall)
    6-7   the barrier segments (bit i: SEG i; 12 of them)
    8     the exits a gate shuts (bit 3 N, 2 E, 1 S, 0 W): a locked
          link's, on both its rooms' sides, till its keyhole's opened
    9     the key that opens this room's gate (1-9: a-i; 0: none)

The object spots (rspots): an open room's object goes in one of the 3x3
grid's boxes (the game picks); a keyhole's, a challenge's (and the
lair's) on its room's first spot: room, cell column, cell row, for those
rooms only ($FF ends the list).

A wall cell's code: its rock neighbors in the high nibble, its wall
neighbors in the low one (bit 3 left, 2 right, 1 up, 0 down; the screen's
edge counts as rock).  Its 6 lines are drawn with two masks a line: the
rock half-cells (rmask, by the high nibble) and the wall's middle and its
arms (wmask, by the low), each a 4-pixel byte, 2 bits a pixel: (rock &
rmask & ~wmask) | (wall color & wmask).  The world has only a few dozen
codes (wall_codes), so the game keeps a slot number in a wall's cell
(wslot: a code's slot, 1 on) and each slot's 12 bytes (wents: rmask &
~wmask for the 6 lines, then wmask).

The game makes a room's cells as build() does: all rock; the floor's
boxes (floor_boxes: from the exits, a hall's tube or the plus); every
rock cell touching the floor (diagonals too) a wall; the barrier
segments walls.

Public domain (Unlicense)."""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import maps                                         # noqa: E402
import rooms                                        # noqa: E402

COLS, ROWS, CX, CY = rooms.COLS, rooms.ROWS, rooms.CX, rooms.CY
SIDES = "NESW"
KINDS = "OSFCKH"
TILE_W, TILE_H = 8, 12          # rock: a tile of bytes repeated (8 across, 12 lines)


def pix(p0, p1):
    """a 4-pixel byte's mask: pixels p0 .. p1-1 on"""
    m = 0
    for p in range(p0, p1):
        m |= 3 << (6 - 2 * p)
    return m


def wmask(lrud):
    """the wall's middle and arms: 6 line masks"""
    l, r, u, d = (lrud >> 3) & 1, (lrud >> 2) & 1, (lrud >> 1) & 1, lrud & 1
    out = []
    for y in range(6):
        m = 0
        if 2 <= y < 5:
            m |= pix(0 if l else 1, 4 if r else 3)
        if (0 if u else 2) <= y < (6 if d else 5):
            m |= pix(1, 3)
        out.append(m)
    return out


def rmask(lrud):
    """the rock half-cells round a wall: 6 line masks"""
    l, r, u, d = (lrud >> 3) & 1, (lrud >> 2) & 1, (lrud >> 1) & 1, lrud & 1
    out = []
    for y in range(6):
        m = 0
        if l: m |= pix(0, 2)
        if r: m |= pix(2, 4)
        if u and y < 3: m |= pix(0, 4)
        if d and y >= 3: m |= pix(0, 4)
        out.append(m)
    return out


def segs():
    """the barrier segments: their cells' ends (x0, y0, x1, y1)"""
    out = []
    for t, a, b in rooms.SEGS:
        if t == "H":
            out.append((rooms.GX[b], rooms.GY[a], rooms.GX[b + 1], rooms.GY[a]))
        else:
            out.append((rooms.GX[a], rooms.GY[b], rooms.GX[a], rooms.GY[b + 1]))
    return out


def cells(g):
    """a room's cell codes from its characters"""
    at = lambda x, y: g[y][x] if 0 <= x < COLS and 0 <= y < ROWS else None
    out = []
    for y in range(ROWS):
        row = []
        for x in range(COLS):
            ch = g[y][x]
            if ch == "R":
                row.append(0xFF)
            elif ch == "#":
                nb = [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
                rock = sum(8 >> i for i, (u, v) in enumerate(nb) if at(u, v) in ("R", None))
                wall = sum(8 >> i for i, (u, v) in enumerate(nb) if at(u, v) == "#")
                # at the screen's edge, a wall running straight to it (none
                # across): on through it, to the edge's last pixel
                for edge, bit, mask, want in ((x == 0, 8, 7, 4), (x == COLS - 1, 4, 11, 8),
                                              (y == 0, 2, 13, 1), (y == ROWS - 1, 1, 14, 2)):
                    if edge and wall & mask == want:
                        rock &= ~bit
                        wall |= bit
                row.append(rock << 4 | wall)
            else:
                row.append(0)
        out.append(row)
    return out


def floor_boxes(hall, sides, lair=False):
    """the floor as the game makes it: boxes (x0, y0, x1, y1), every cell
    outside them that touches one (diagonals too) a wall, the rest rock"""
    t, b = rooms.TUBE_R[0] + 1, rooms.TUBE_R[1] - 1                 # rows 10-18
    if hall:
        l, r = rooms.TUBE_C[0] + 1, rooms.TUBE_C[1] - 1             # columns 13-19
        out = [(l, t, r, b)]
        if "W" in sides: out.append((0, t, r, b))
        if "E" in sides: out.append((l, t, COLS - 1, b))
        if "N" in sides: out.append((l, 0, r, b))
        if "S" in sides: out.append((l, t, r, ROWS - 1))
        return out
    l, r = rooms.CORNER_C + 1, COLS - 2 - rooms.CORNER_C            # columns 8-23
    out = [(l, 0 if "N" in sides else 1, r, ROWS - 1 if "S" in sides else ROWS - 2),
           (0 if "W" in sides else 1, t, COLS - 1 if "E" in sides else COLS - 2, b)]
    if lair:                # (the lair: its bottom half out to the corners, its escape east)
        out += [(1, t, COLS - 2, ROWS - 2), (l, t, COLS - 1, b)]
    return out


def build(w, n):
    """room n's characters the game's way: rock, its floor's boxes from
    its exits, walls round the floor, its barrier segments drawn in"""
    g = [["R"] * COLS for _ in range(ROWS)]
    for x0, y0, x1, y1 in floor_boxes(w.kind(n) == "H", set(w.exits[n]), w.kind(n) == "F"):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                g[y][x] = " "
    for y in range(ROWS):
        for x in range(COLS):
            if g[y][x] == "R" and any(0 <= y + dy < ROWS and 0 <= x + dx < COLS and g[y + dy][x + dx] == " "
                                      for dy in (-1, 0, 1) for dx in (-1, 0, 1)):
                g[y][x] = "#"
    head = open(rooms.path(n)).readline()
    _, es = rooms.parse(n) if "barriers:" in head else (None, frozenset())
    for e in es or ():
        for x, y in rooms.seg_cells(e):
            g[y][x] = "#"
    return ["".join(r) for r in g], es or frozenset()


def rock_tile(area):
    rock, _ = rooms.STYLE[area]
    out = []
    for y in range(TILE_H):
        for bx in range(TILE_W):
            b = 0
            for p in range(4):
                b |= rock(bx * 4 + p, y) << (6 - 2 * p)
            out.append(b)
    return out


def wall_bytes(area):
    """the walls' color: 36 bytes, a cell's 6 lines by its column (mod 3)
    and its row (mod 2): [col % 3][row % 2][line]"""
    _, wall = rooms.STYLE[area]
    out = []
    for k in range(3):
        for ph in range(2):
            for l in range(6):
                b = 0
                for p in range(4):
                    b |= wall(4 * k + p, 6 * ph + l) << (6 - 2 * p)
                out.append(b)
    return out


def draw(codes, area):
    """the play area as the game draws it: 2-bit pixels, PLAY lines"""
    tile, wc = rock_tile(area), wall_bytes(area)
    W, R = [wmask(i) for i in range(16)], [rmask(i) for i in range(16)]
    p = []
    for line in range(ROWS * CY):
        cy, l = divmod(line, CY)
        row = []
        for cx in range(COLS):
            c = codes[cy][cx]
            rk = tile[(line % TILE_H) * TILE_W + cx % TILE_W]
            if c == 0:
                b = 0
            elif c == 0xFF:
                b = rk
            else:
                wm, rm = W[c & 15][l], R[c >> 4][l]
                b = (rk & rm & ~wm) | (wc[(cx % 3) * 12 + (cy & 1) * 6 + l] & wm)
            for q in range(4):
                row.append((b >> (6 - 2 * q)) & 3)
        p.append(row)
    return p


def record(w, n):
    ex = w.exits[n]
    dest, entry, lock, gkey = [], 0, 0, 0
    for i, s in enumerate(SIDES):
        if s in ex:
            m, key = ex[s]
            back = [t for t, (u, k) in w.exits[m].items() if u == n and k == key]
            if len(back) != 1:
                sys.exit(f"world: room {n:03d}'s {s} exit: {len(back)} ways back")
            dest.append(m)
            entry |= SIDES.index(back[0]) << (6 - 2 * i)
            if key:
                lock |= 8 >> i
                gkey = maps.KEYS.index(key) + 1
        else:
            dest.append(0xFF)
    g, es = build(w, n)
    mask = sum(1 << rooms.SEGS.index(e) for e in es)
    k = w.kind(n)
    flags = "ABCD".index(w.at[n][0]) | (4 if k == "H" else 0) | KINDS.index(k) << 3
    return dest + [entry, flags, mask >> 8, mask & 255, lock, gkey]


def first_spot(n):
    """a room's first object spot (a fixed one first): cell column, row"""
    spots = [(x, y) for y, r in enumerate(rooms.read(n)) for x, c in enumerate(r) if c in "*?"]
    spots.sort(key=lambda s: (rooms.read(n)[s[1]][s[0]] != "?", s[1], s[0]))
    return spots[0] if spots else None


def fixed_spot_rooms(w):
    """the rooms whose object keeps its own spot: a keyhole's, a
    challenge's, the lair's (not an open room's, the start's)"""
    holes = {maps.keyhole_room(w, k) for k in maps.KEYS}
    return sorted(n for n in w.at if (n in holes or w.kind(n) not in "OSH") and first_spot(n))


def walls_listed(w):
    """the most walls the game lists building a room (each box's ring of
    rock made walls, then the barriers': see build in src/amos.asm)"""
    mx = 0
    for n in w.at:
        g = [["R"] * COLS for _ in range(ROWS)]
        listed = 0
        for x0, y0, x1, y1 in floor_boxes(w.kind(n) == "H", set(w.exits[n]), w.kind(n) == "F"):
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    g[y][x] = " "
            for y in range(y0 - 1, y1 + 2):
                for x in range(x0 - 1, x1 + 2):
                    if (y in (y0 - 1, y1 + 1) or x in (x0 - 1, x1 + 1)) and 0 <= x < COLS and 0 <= y < ROWS \
                            and g[y][x] == "R":
                        g[y][x] = "#"
                        listed += 1
        for e in build(w, n)[1]:
            for x, y in rooms.seg_cells(e):
                if g[y][x] != "#":
                    g[y][x] = "#"
                    listed += 1
        mx = max(mx, listed)
    return mx


def wall_codes(w):
    """every wall code in the world, sorted"""
    codes = set()
    for n in w.at:
        g, _ = build(w, n)
        codes |= {c for r in cells(g) for c in r if c not in (0, 0xFF)}
    return sorted(codes)


NVAR = 16                       # placements a play picks from (Mark: 16 is plenty; more is overdoing it for a game this long)
MAX_HELD = 6                    # keys a player may ever hold at once (the bar's room)


def variants(w):
    """NVAR plays' objects, each proven solvable (and every sub-area worth
    opening): the keys' rooms (all of KEYS, the fixed ones too), the free
    rooms' potions (bit set) and question marks (in order of room number)"""
    import random
    out = []
    seed = 0
    while len(out) < NVAR:
        rng = random.Random(1000 + seed)
        seed += 1
        placed, _ = maps.place(w, rng)
        if not maps.solve(w, placed) or maps.most_held(w, placed) > MAX_HELD:
            continue            # (the keys held: in the bar's MAX_HELD places)
        obj = maps.objects(w, placed, rng)
        start = w.find("S")
        free = sorted(n for n in obj if n != start)
        keys = [placed[k] for k in maps.KEYS]
        bits = 0
        for i, n in enumerate(free):
            if obj[n] == "p":
                bits |= 1 << i
        out.append((keys, bits, len(free)))
    return out


def inc(w, out):
    L = ["; world.inc: made by tools/world.py from maps/ and rooms/ (don't edit)",
         f"NROOMS          equ     {len(w.at)}",
         "ROOM_SIZE       equ     10",
         f"TILE_W          equ     {TILE_W}",
         f"TILE_H          equ     {TILE_H}",
         f"START_ROOM      equ     {w.find('S')}",
         ""]
    def fcb(label, vals, per=16):
        L.append(f"{label}:")
        for i in range(0, len(vals), per):
            L.append("                fcb     " + ",".join(f"${v:02X}" for v in vals[i:i + per]))
    fcb("rooms", [b for n in range(len(w.at)) for b in record(w, n)], per=10)
    fcb("rspots", [v for n in fixed_spot_rooms(w) for v in (n,) + first_spot(n)] + [0xFF])
    fcb("seg_tab", [v for s in segs() for v in s])
    L.append(f"MAX_WALLS       equ     {walls_listed(w)}")
    codes = wall_codes(w)
    if len(codes) > 60:
        sys.exit(f"world: {len(codes)} kinds of wall, more than 60")
    L.append(f"NWCODES         equ     {len(codes)}")
    slot = [0] * 256
    for i, c in enumerate(codes):
        slot[c] = i + 1
    fcb("wslot", slot)                  # (a wall's code -> its slot, 1 on)
    ents = []
    for c in codes:                     # (a slot's 12 bytes: rock mask & ~wall
        W, R = wmask(c & 15), rmask(c >> 4) # ... mask, line by line; the wall mask)
        ents += [R[l] & ~W[l] & 0xFF for l in range(6)] + W
    fcb("wents", ents, 12)
    fcb("wall_col", [v for a in "ABCD" for v in wall_bytes(a)], 12)
    fcb("mod3x12", [(x % 3) * 12 for x in range(COLS)])
    for a in "ABCD":
        fcb(f"rock_{a.lower()}", rock_tile(a), TILE_W)
    # objects: each keyhole's room; the plays' placements (the nine keys'
    # rooms, then the free rooms' potions:
    # a bit each, the free rooms in order of number)
    fcb("kh_room", [maps.keyhole_room(w, k) for k in maps.KEYS])
    V = variants(w)
    nfree = V[0][2]
    L.append(f"NVAR            equ     {NVAR}")
    L.append(f"MAX_HELD        equ     {MAX_HELD}")
    L.append(f"NFREE           equ     {nfree}")
    L.append(f"VAR_SIZE        equ     {9 + (nfree + 7) // 8}")
    k = len(L)
    fcb("variants", [b for keys, bits, _ in V for b in keys + [(bits >> (8 * i)) & 255 for i in range((nfree + 7) // 8)]],
        9 + (nfree + 7) // 8)
    var_lines, L[k:] = L[k:], []                     # (the placements: in the new game's
    L.append("rock_tab:       fdb     rock_a,rock_b,rock_c,rock_d")   # ... overlay, variants.inc)
    # the tables only building and drawing a room use (the rooms' records
    # to the walls' slots; the walls' colors and the rock): world_a.inc,
    # world_b.inc, their labels WLABEL(name) (src/amos.asm: labels in
    # place, none in the overlays that put them back after the lair, which
    # borrows them)
    def lift(first, last, name):
        i = L.index(f"{first}:")
        j = L.index(f"{last}:")
        part = [l for l in L[i:j] if " equ " not in l]
        keep = [l for l in L[i:j] if " equ " in l]
        L[i:j] = keep + [f'#include "{name}"']
        part = [f"WLABEL({l[:-1]})" if l.endswith(":") else l for l in part]
        open(os.path.join(os.path.dirname(out), name), "w").write(
            f"; {name}: made by tools/world.py (don't edit): tables the lair borrows\n" + "\n".join(part) + "\n")
    lift("rooms", "wents", "world_a.inc")
    lift("wall_col", "kh_room", "world_b.inc")
    open(out, "w").write("\n".join(L) + "\n")
    open(os.path.join(os.path.dirname(out), "variants.inc"), "w").write(
        "; variants.inc: made by tools/world.py (don't edit): the plays' placements\n" + "\n".join(var_lines) + "\n")


def check(w):
    bad = 0
    for n in sorted(w.at):
        g, _ = build(w, n)
        want = [r.replace("*", " ").replace("?", " ") for r in rooms.read(n)]
        if g != want:
            print(f"FAIL {n:03d}: the game's cells differ from rooms/{n:03d}.txt")
            bad += 1
            continue
        area = w.at[n][0]
        got = draw(cells(g), area)
        ref, _ = rooms.raster(want, area, rock=lambda x, y, a=area: rock_tile(a)[
            (y % TILE_H) * TILE_W + (x // 4) % TILE_W] >> (6 - 2 * (x % 4)) & 3)
        if got != ref:
            print(f"FAIL {n:03d}: the game's drawing differs from rooms.py's")
            bad += 1
    print(f"world: {len(w.at)} rooms built and drawn the game's way; {bad} differ")
    sys.exit(1 if bad else 0)


def main():
    w = maps.World()
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "inc":
        inc(w, sys.argv[2])
    else:
        check(w)


if __name__ == "__main__":
    main()
