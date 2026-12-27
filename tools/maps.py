#!/usr/bin/env python3
"""maps.py: AMOS's world (maps/*.map, maps/links.txt): read, checked,
drawn, and its random key placements proved solvable.

    maps.py check [N]      the rules, then N random games placed and solved
    maps.py png OUT.png    the four areas drawn as a player's map
    maps.py place SEED     one game's key placement, step by step

An area (maps/a.map .. d.map): a grid, rooms at even columns of even
lines, links between them:

    O   an open room (exits east, west or both: never north or south)
                            H   a hall (2 exits: straight or an L; 3: a T;
                                4: a cross); never an object in it
    S   the start (open)    F   the final showdown (open)
    C   a challenge room (exits east and west only; two cycling walls
        guard its center: a keyhole, or a potion or question mark)
    K   the key challenge room (its center: a fixed key)
    -   a link across       |   a link down
    a-i a keyhole on that link (its color: one of nine)

maps/links.txt: the links between areas (non-Euclidean: any room to any
other, but always a side to its OPPOSITE: out east, in west; out north,
in south.  Amos keeps his place across the opening, and an exit leads
on the way he went (Mark): checked), one a line:

    A 6,2 E  B 0,1 W        area x,y side ... (cell coordinates)
    A 3,4 S  C 2,0 N  c     ... and a keyhole on it (in the first room)
    key g  C 3,5            a key fixed in a room (the key challenge)
Rooms are numbered in reading order, area A 000-031, B 032-063, C
064-095, D 096-127; but the start room is always 000 (the rooms before it
in A's reading order follow it).
064-095, D 096-127.

Public domain (Unlicense)."""
import os
import random
import sys
from collections import deque

HERE = os.path.dirname(os.path.abspath(__file__))
MAPS = os.path.join(HERE, "..", "maps")
AREAS = "ABCD"
NAMES = {"A": "Dithered", "B": "Blue", "C": "White", "D": "Orange"}   # (its walls)
KEYS = "abcdefghi"
# each key's colors: its loop, then its stem (O orange, B blue, W white); its
# keyhole's plate the same, top half and bottom.  Each area after A has a
# color, its walls' (AREA_COLOR); its door (the one way in, from the area
# before) opens with the solid key of that color; its two sub-area keys
# (keyholes inside it, each opening a pocket worth having) have loops of
# that color.  A has no sub-area keyholes: its challenge guards its pocket.
POTIONS, MARKS = 22, 21     # a play's other objects: every plus room holds exactly one
                            # ... object (a key, a keyhole, a potion or a question mark), as
                            # ... does every challenge; the start's a question mark (points)
CHALLENGE_KEYS = "bdegh"    # keyholes in challenge rooms (the rest: plain open rooms)
COLORS = {"a": "BB", "b": "BO", "c": "BW",          # B's door, B's sub-areas
          "d": "WW", "e": "WB", "f": "WO",          # C's door, C's
          "g": "OO", "h": "OB", "i": "OW"}          # D's door, D's
AREA_COLOR = {"B": "B", "C": "W", "D": "O"}
RANDOM_AREA = {"c": "C", "e": "C", "f": "C"}    # the random keys: each in its area
SIDES = {"N": (0, -1), "S": (0, 1), "E": (1, 0), "W": (-1, 0)}
OPP = {"N": "S", "S": "N", "E": "W", "W": "E"}


def fail(msg):
    sys.exit("maps: " + msg)


class World:
    def __init__(self):
        self.rooms = {}         # (area, x, y): kind
        self.num = {}           # (area, x, y): room number
        self.at = {}            # number: (area, x, y)
        self.exits = {}         # number: {side: (other number, key or None)}
        self.keyarea = {}       # key: the area its keyhole is in
        self.keyroom = {}       # key: its keyhole's room, where a link names it
        self.fixed = {}         # key: the room it's fixed in (the key challenge)
        for ai, a in enumerate(AREAS):
            self.read_area(a, ai)
        self.read_links()

    def read_area(self, a, ai):
        path = os.path.join(MAPS, a.lower() + ".map")
        lines = [l.rstrip("\n") for l in open(path) if not l.startswith("#")]
        while lines and not lines[-1].strip():
            lines.pop()
        g = lambda r, c: lines[r][c] if 0 <= r < len(lines) and 0 <= c < len(lines[r]) else " "
        cells = []
        for r in range(0, len(lines), 2):
            for c in range(0, len(lines[r]), 2):
                ch = g(r, c)
                if ch in "OHSFCK":
                    cells.append((c // 2, r // 2, ch))
                elif ch not in " .":
                    fail(f"{path}: '{ch}' at line {r + 1}, column {c + 1}: not a room")
            for c in range(1, len(lines[r]), 2):
                if g(r, c) not in " .-" + KEYS:
                    fail(f"{path}: '{g(r, c)}' at line {r + 1}, column {c + 1}: not a link across")
        if len(cells) != 32:
            fail(f"area {a}: {len(cells)} rooms, not 32")
        cells.sort(key=lambda t: (t[2] != "S", t[1], t[0]))    # (the start room 000, then reading order)
        for i, (x, y, ch) in enumerate(cells):
            n = ai * 32 + i
            self.rooms[(a, x, y)] = ch
            self.num[(a, x, y)] = n
            self.at[n] = (a, x, y)
            self.exits[n] = {}
        for (x, y, ch) in cells:
            n = self.num[(a, x, y)]
            for side, (dx, dy) in (("E", (1, 0)), ("S", (0, 1))):
                lk = g(2 * y + dy, 2 * x + dx)
                if lk in " .":
                    continue
                if lk not in "-|" + KEYS:
                    fail(f"{path}: link '{lk}' by room {n:03d}")
                other = (a, x + dx, y + dy)
                if other not in self.num:
                    fail(f"{path}: room {n:03d}'s {side} link leads to no room")
                self.join(n, side, self.num[other], OPP[side], lk if lk in KEYS else None)
                if lk in KEYS:
                    self.keyarea[lk] = a

    def join(self, n, side, m, mside, key):
        for r, s in ((n, side), (m, mside)):
            if s in self.exits[r]:
                fail(f"room {r:03d}: two exits on its {s} side")
        self.exits[n][side] = (m, key)
        self.exits[m][mside] = (n, key)

    def read_links(self):
        path = os.path.join(MAPS, "links.txt")
        for ln, line in enumerate(open(path), 1):
            line = line.split("#")[0].split()
            if not line:
                continue
            if line[0] == "key":
                a, xy = line[2], line[3]
                x, y = map(int, xy.split(","))
                if (a, x, y) not in self.num:
                    fail(f"{path}:{ln}: no room {a} {xy}")
                self.fixed[line[1]] = self.num[(a, x, y)]
                continue
            if len(line) not in (6, 7):
                fail(f"{path}:{ln}: area x,y side area x,y side [key]")
            ends = []
            for a, xy, side in (line[0:3], line[3:6]):
                x, y = map(int, xy.split(","))
                if (a, x, y) not in self.num or side not in SIDES:
                    fail(f"{path}:{ln}: no room {a} {xy} (or side {side})")
                ends.append((self.num[(a, x, y)], side))
            key = line[6] if len(line) == 7 else None
            if key is not None and key not in KEYS:
                fail(f"{path}:{ln}: key '{key}'")
            self.join(ends[0][0], ends[0][1], ends[1][0], ends[1][1], key)
            if key:             # (a link's keyhole: in its first room)
                self.keyarea[key] = self.at[ends[0][0]][0]
                self.keyroom[key] = ends[0][0]

    def kind(self, n):
        return self.rooms[self.at[n]]

    def find(self, ch):
        r = [n for n in self.at if self.kind(n) == ch]
        if len(r) != 1:
            fail(f"{len(r)} rooms '{ch}', not one")
        return r[0]

    def locks(self):
        """each key: the two rooms its keyhole lies between"""
        out = {}
        for n, ex in self.exits.items():
            for side, (m, key) in ex.items():
                if key:
                    out.setdefault(key, set()).update((n, m))
        return out

    def reach(self, start, opened):
        dist = {start: 0}
        q = deque([start])
        while q:
            n = q.popleft()
            for m, key in self.exits[n].values():
                if m not in dist and (key is None or key in opened):
                    dist[m] = dist[n] + 1
                    q.append(m)
        return dist


def hall_type(w, n):
    """a hall's type, by its exits: straight across, straight down, an L, a
    T, a cross"""
    e = set(w.exits[n])
    if len(e) == 4: return "cross"
    if len(e) == 3: return "T"
    if e == {"E", "W"}: return "across"
    if e == {"N", "S"}: return "down"
    return "L"


def check_rules(w):
    errs = []
    opp = {"N": "S", "S": "N", "E": "W", "W": "E"}
    for n in sorted(w.at):  # (every link: a side to its opposite)
        for side, (m, _) in w.exits[n].items():
            back = [s for s, (k, _) in w.exits[m].items() if k == n]
            if opp[side] not in back:
                errs.append(f"{n:03d} {side} leads to {m:03d} {'/'.join(back)}: not the opposite side")
    if w.find("F") != 127:
        errs.append(f"the final room is {w.find('F'):03d}, not 127 (the last in D's reading order)")
    seen = set()
    for n in w.at:          # (no hall joined straight to a hall of its type; T's may meet)
        if w.kind(n) != "H":
            continue
        for m, _ in w.exits[n].values():
            if w.kind(m) == "H" and (min(n, m), max(n, m)) not in seen:
                seen.add((min(n, m), max(n, m)))
                t = hall_type(w, n)
                if t == hall_type(w, m) and t != "T":
                    errs.append(f"halls {n:03d} and {m:03d} joined: both {t}")
    for n in sorted(w.at):
        k, d = w.kind(n), len(w.exits[n])
        if k == "H" and not 2 <= d <= 4:
            errs.append(f"hall {n:03d}: {d} exits, not 2-4")
        if k in "OSF" and not 1 <= d <= 4:
            errs.append(f"room {n:03d}: {d} exits")
        if k in "OSFCK" and (not w.exits[n] or set(w.exits[n]) - {"E", "W"}):
            errs.append(f"room {n:03d}: exits {''.join(sorted(w.exits[n]))} (a room: east and west only)")
    chal = [n for n in w.at if w.kind(n) in "CK"]
    if len(chal) != 10 or sum(1 for n in chal if w.kind(n) == "K") != 1:
        errs.append(f"{len(chal)} challenge rooms (10 wanted, one of them the key's)")
    kr = {k: keyhole_room(w, k) for k in KEYS}
    reward = [n for n in chal if w.kind(n) == "C" and n not in kr.values()]
    for a in AREAS:         # (one reward challenge an area: A's on a way through,
        here = [n for n in reward if w.at[n][0] == a]       # ... guarding its pocket;
        if len(here) != 1:                                  # ... the others dead ends)
            errs.append(f"area {a}: {len(here)} reward challenge rooms, not one")
        for n in here:
            if (len(w.exits[n]) == 2) != (a == "A"):
                errs.append(f"challenge room {n:03d}: {len(w.exits[n])} exits "
                            f"({'a way through' if a == 'A' else 'a dead end'} wanted)")
    for n in chal:
        if w.kind(n) == "K" and len(w.exits[n]) != 1:
            errs.append(f"key challenge {n:03d}: not a dead end")
    for k in KEYS:
        r = kr[k]
        if r is None:
            continue
        if k in CHALLENGE_KEYS:
            side = [sd for sd, (m, kk) in w.exits[r].items() if kk == k]
            if w.kind(r) != "C" or side[0] not in "EW":
                errs.append(f"keyhole {k}: room {r:03d} not a challenge room locked east or west")
        elif w.kind(r) != "O":
            errs.append(f"keyhole {k}: room {r:03d} not a plain open room")
    for k, r in w.fixed.items():
        if w.kind(r) not in "KO":
            errs.append(f"key {k} fixed in room {r:03d}, a {w.kind(r)}")
    if sum(1 for r in w.fixed.values() if w.kind(r) == "K") != 1:
        errs.append("the key challenge holds no fixed key")
    lk = w.locks()
    for key in KEYS:
        if key not in lk:
            errs.append(f"key {key}: no keyhole")
    cnt = {}
    for n, ex in w.exits.items():
        for side, (m, key) in ex.items():
            if key:
                cnt[key] = cnt.get(key, 0) + 1
    for key, c in cnt.items():
        if c != 2:
            errs.append(f"key {key}: {c // 2} keyholes, not one")
    doors = {}              # one way into each area: its door, its solid key
    for n, ex in w.exits.items():
        for side, (m, key) in ex.items():
            a, b = w.at[n][0], w.at[m][0]
            if a != b and AREAS.index(b) > AREAS.index(a):
                doors.setdefault(b, []).append((n, m, key))
    for b in AREAS[1:]:
        ds = doors.get(b, [])
        if len(ds) != 1:
            errs.append(f"area {b}: {len(ds)} ways in, not one")
            continue
        n, m, key = ds[0]
        if AREAS.index(w.at[n][0]) != AREAS.index(b) - 1:
            errs.append(f"area {b}: its door not from the area before it")
        if key is None or COLORS[key] != AREA_COLOR[b] * 2:
            errs.append(f"area {b}: its door ({n:03d}-{m:03d}) not locked by its solid key")
    for key, rooms in lk.items():   # sub-area keyholes: inside an area after A,
        a = {w.at[n][0] for n in rooms}                     # ... loops its color
        if len(a) == 1:
            a = a.pop()
            if a == "A":
                errs.append(f"keyhole {key}: a sub-area keyhole in area A")
            elif COLORS[key][0] != AREA_COLOR[a] or COLORS[key][1] == COLORS[key][0]:
                errs.append(f"keyhole {key} ({COLORS[key]}): in area {a}, its loop not {AREA_COLOR[a]} (or solid)")
    for k in KEYS:
        if not subarea(w, k) and len({w.at[n][0] for n in lk.get(k, ())}) == 1:
            errs.append(f"keyhole {k}: opens nothing new")
    trips = [(k, kk) for k, r in w.fixed.items() for kk, a in RANDOM_AREA.items()
             if r in subarea(w, kk) and AREAS.index(a) > AREAS.index(w.at[r][0])
             and AREAS.index(w.at[keyhole_room(w, k)][0]) > AREAS.index(a)]
    if len(trips) != 1:     # (one trip back forced: a key in an earlier area's
        errs.append(f"{len(trips)} forced trips back, not one")   # ... pocket, its key found later)
    start, final = w.find("S"), w.find("F")
    for k in KEYS:          # (a keyhole: an object, so in an open room)
        r = keyhole_room(w, k)
        if r is not None and w.kind(r) == "H":
            errs.append(f"keyhole {k}: in hall {r:03d} (halls hold no objects)")
    if len(w.reach(start, set(KEYS))) != 128:
        errs.append("not every room reachable with every key")
    if final in w.reach(start, set()):
        errs.append("the final room reachable with no keys")
    return errs


def subarea(w, key):
    """the rooms only that keyhole lets a player reach (every other key held)"""
    start = w.find("S")
    return set(w.reach(start, set(KEYS))) - set(w.reach(start, set(KEYS) - {key}))


def strategic(w, placed):
    """every sub-area keyhole's pocket holds a key (or the way to the
    final room)"""
    final = w.find("F")
    lk = w.locks()
    for k in KEYS:
        if len({w.at[n][0] for n in lk[k]}) != 1:
            continue        # (an area's door)
        pocket = subarea(w, k)
        if final not in pocket and not any(r in pocket for kk, r in placed.items() if kk != k):
            return False
    return True


def most_held(w, placed):
    """the most keys a player could hold at once with these placements
    (every order of opening keyholes tried: keys kept when they can be)"""
    start = w.find("S")
    reach = {}
    seen, stack, top = {frozenset()}, [frozenset()], 0
    while stack:
        S = stack.pop()
        if S not in reach:
            reach[S] = set(w.reach(start, set(S)))
        have = {k for k, n in placed.items() if n in reach[S]}
        top = max(top, len(have) - len(S))
        for k in have - S:
            T = S | {k}
            if T not in seen:
                seen.add(T)
                stack.append(T)
    return top


def keyhole_room(w, key):
    """the room a keyhole stands in: of the two its door joins, the one
    nearer the start (players come to it from there)"""
    rooms = w.locks().get(key)
    if not rooms:
        return None
    if key in w.keyroom:
        return w.keyroom[key]
    dist = w.reach(w.find("S"), set(KEYS) - {key})
    return min(rooms, key=lambda n: dist.get(n, 10 ** 6))


def place(w, rng):
    """one game's keys (place_once), tried till every sub-area's worth opening"""
    for _ in range(500):
        placed, order = place_once(w, rng)
        if strategic(w, placed):
            return placed, order
    fail("no placement with every sub-area worth opening")


def place_once(w, rng):
    """one game's keys, placed as a player could find them: each in a
    room reachable with the keys before it (deeper rooms likelier); a
    fixed key (the key challenge's) counts once its room is in reach"""
    start = w.find("S")
    lk = w.locks()
    opened, placed = set(), dict(w.fixed)
    used = {start, w.find("F")} | set(w.fixed.values()) | {keyhole_room(w, k) for k in KEYS}
    order = []
    while len(opened) < len(KEYS):
        dist = w.reach(start, opened)
        ready = [k for k, r in w.fixed.items() if k not in opened and r in dist]
        if ready:
            opened.update(ready)
            order += ready
            continue
        cand = [k for k in KEYS if k not in placed and lk[k] & set(dist)]
        if not cand:
            fail("stuck: no key can be found for " + "".join(k for k in KEYS if k not in opened))
        k = rng.choice(cand)
        rooms = [n for n in dist if n not in used and w.kind(n) == "O"
                 and w.at[n][0] == RANDOM_AREA.get(k, w.at[n][0])]
        far = max(dist[n] for n in rooms)
        n = rng.choices(rooms, [1 + 3 * dist[n] / far for n in rooms])[0]
        placed[k] = n
        used.add(n)
        opened.add(k)
        order.append(k)
    return placed, order


def objects(w, placed, rng):
    """one play's potions and question marks: every plus room without a
    key or keyhole, and every reward challenge, gets one; {room: "p" or "?"}"""
    holes = {keyhole_room(w, k) for k in KEYS}
    start = w.find("S")
    slots = [n for n in sorted(w.at) if n != start and n not in holes and n not in placed.values()
             and w.kind(n) in "OC"]
    if len(slots) + 1 != POTIONS + MARKS:
        fail(f"{len(slots) + 1} rooms for potions and question marks, {POTIONS + MARKS} wanted")
    rng.shuffle(slots)
    out = {start: "?"}
    for i, n in enumerate(slots):
        out[n] = "p" if i < POTIONS else "?"
    return out


def check_objects(w, placed, obj):
    holes = {keyhole_room(w, k) for k in KEYS}
    have = {}
    for n in list(placed.values()) + list(holes) + list(obj):
        have[n] = have.get(n, 0) + 1
    for n in w.at:
        want = 1 if w.kind(n) in "OSCK" else 0
        if have.get(n, 0) != want:
            fail(f"room {n:03d} ({w.kind(n)}): {have.get(n, 0)} objects, {want} wanted")
    vals = list(obj.values())
    if vals.count("p") != POTIONS or vals.count("?") != MARKS:
        fail(f"{vals.count('p')} potions, {vals.count('?')} question marks")


def solve(w, placed):
    """a player: every key in reach taken, its keyhole opened, again;
    True if the final room is reached"""
    start, final = w.find("S"), w.find("F")
    have = set()
    while True:
        dist = w.reach(start, have)
        new = {k for k, n in placed.items() if n in dist} - have
        if not new:
            return final in dist
        have |= new


def main():
    w = World()
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd == "check":
        errs = check_rules(w)
        for e in errs:
            print("FAIL", e)
        if errs:
            sys.exit(1)
        N = int(sys.argv[2]) if len(sys.argv) > 2 else 5000
        lk = w.locks()
        cross = 0
        for seed in range(N):
            rng = random.Random(seed)
            placed, _ = place(w, rng)
            check_objects(w, placed, objects(w, placed, rng))
            if not solve(w, placed):
                print("FAIL seed", seed)
                sys.exit(1)
            cross += sum(1 for k, n in placed.items() if w.at[n][0] not in {w.at[r][0] for r in lk[k]})
        kinds = {k: sum(1 for n in w.at if w.kind(n) == k) for k in "OHSFCK"}
        print(f"ok: 128 rooms ({kinds['O'] + 2} open, {kinds['H']} halls, {kinds['C'] + kinds['K']} challenges), 9 keyholes; "
              f"{N} random games all solvable, one object in every plus room and challenge ({POTIONS} potions, "
              f"{MARKS} question marks); {cross / N:.1f} keys a game in another area than their keyhole")
    elif cmd == "place":
        rng = random.Random(int(sys.argv[2]))
        placed, order = place(w, rng)
        for k in order:
            n = placed[k]
            print(f"key {k}: room {n:03d} (area {w.at[n][0]})")
        obj = objects(w, placed, rng)
        for t, nm in (("p", "potions"), ("?", "question marks")):
            print(f"{nm}: " + " ".join(f"{n:03d}" for n in sorted(obj) if obj[n] == t))
    elif cmd == "png":
        draw(w, sys.argv[2])


def draw(w, out):
    from PIL import Image, ImageDraw
    CW, CH, M = 64, 44, 30
    col = {"A": (130, 130, 130), "B": (60, 90, 210), "C": (200, 200, 200), "D": (225, 120, 40)}
    rgb = {"O": (235, 130, 50), "B": (50, 110, 235), "W": (240, 240, 240)}

    def keyhole(cx, cy, key, r=7):
        top, bot = COLORS[key]
        d.rectangle([cx - r, cy - r, cx + r, cy], fill=rgb[top], outline=(0, 0, 0))
        d.rectangle([cx - r, cy, cx + r, cy + r], fill=rgb[bot], outline=(0, 0, 0))
        d.text((cx - 3, cy - 6), key, fill=(0, 0, 0))
    sizes = {}
    for a in AREAS:
        sizes[a] = (max(x for (b, x, y) in w.rooms if b == a) + 1, max(y for (b, x, y) in w.rooms if b == a) + 1)
    width = max(s[0] for s in sizes.values()) * CW + 2 * M + 60
    tops, h = {}, M
    for a in AREAS:
        tops[a] = h + 22
        h += 22 + sizes[a][1] * CH + M
    img = Image.new("RGB", (width, h), (24, 24, 28))
    d = ImageDraw.Draw(img)
    pos = lambda n: (M + w.at[n][1] * CW + CW // 2, tops[w.at[n][0]] + w.at[n][2] * CH + CH // 2)
    for a in AREAS:
        i = AREAS.index(a) * 32
        head = f"Area {a} ({NAMES[a]}): rooms {i:03d}-{i + 31:03d}"
        d.text((M, tops[a] - 20), head, fill=col[a])
        moving = sorted(k for k, b in RANDOM_AREA.items() if b == a)
        if moving:              # (the keys placed anew each game: drawn by the heading, a "?" each)
            x = M + int(d.textlength(head)) + 24
            for k in moving:
                top, bot = COLORS[k]
                d.rectangle([x, tops[a] - 22, x + 10, tops[a] - 16], fill=rgb[top])
                d.rectangle([x + 3, tops[a] - 16, x + 7, tops[a] - 10], fill=rgb[bot])
                d.text((x + 13, tops[a] - 20), "?", fill=(255, 200, 0))
                x += 28
            d.text((x + 4, tops[a] - 20), "these keys move: somewhere in this area, a different place each game",
                   fill=(255, 200, 0))
    for n, ex in w.exits.items():
        for side, (m, key) in ex.items():
            x0, y0 = pos(n)
            near = w.at[n][0] == w.at[m][0] and abs(w.at[n][1] - w.at[m][1]) + abs(w.at[n][2] - w.at[m][2]) == 1
            if near:
                if n < m:
                    x1, y1 = pos(m)
                    d.line([(x0, y0), (x1, y1)], fill=(200, 200, 200), width=3)
                    if key:
                        keyhole((x0 + x1) // 2, (y0 + y1) // 2, key)
            else:
                dx, dy = SIDES[side]
                x1, y1 = x0 + dx * CW // 2, y0 + dy * CH // 2
                d.line([(x0, y0), (x1, y1)], fill=col[w.at[m][0]], width=3)
                tx = x1 + 3 if dx >= 0 else x1 - 24
                ty = y1 - 14 if dy < 0 else (y1 + 1 if dy > 0 else y1 + 2)
                d.text((tx, ty), f"{m:03d}", fill=col[w.at[m][0]])
                if key:
                    keyhole(x1, y1, key, 6)
    for n in w.at:
        x, y = pos(n)
        k, a = w.kind(n), w.at[n][0]
        if k == "H":
            d.rectangle([x - 10, y - 7, x + 10, y + 7], fill=(44, 44, 50), outline=col[a])
            d.text((x - 8, y - 6), f"{n:03d}"[1:], fill=(170, 170, 170))
        else:
            fill = {"S": (235, 235, 235), "F": (255, 200, 0), "C": (150, 70, 170), "K": (150, 70, 170)}.get(k, col[a])
            d.rectangle([x - 18, y - 11, x + 18, y + 11], fill=fill, outline=(0, 0, 0))
            d.text((x - 10, y - 6), f"{n:03d}", fill=(0, 0, 0) if k in "SF" else (255, 255, 255))
            if k in "CK":       # (a challenge: its two walls, a key if it's the key's)
                d.line([(x - 24, y - 11), (x - 24, y + 11)], fill=(255, 255, 255), width=3)
                d.line([(x + 24, y - 11), (x + 24, y + 11)], fill=(255, 255, 255), width=3)
            if n in w.fixed.values():
                kk = [k2 for k2, r in w.fixed.items() if r == n][0]
                top, bot = COLORS[kk]
                d.rectangle([x + 20, y - 20, x + 30, y - 14], fill=rgb[top])
                d.rectangle([x + 23, y - 14, x + 27, y - 8], fill=rgb[bot])
    img.save(out)


if __name__ == "__main__":
    main()
