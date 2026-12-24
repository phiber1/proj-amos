#!/usr/bin/env python3
"""play.py: a whole game of AMOS played through headless, by its rules,
from the first key to HAZE's lair (Mark: no one must get stuck far into
the game).

  play.py [-v] [N ...]      the game the start picks; or placements N
                            (0-31: tools/world.py's, written into the
                            objects' table as new_game would); -v each step
  play.py --all [JOBS]      every placement, JOBS at a time (make play)

The game's own placement (read from its objects' table after the start)
is solved as tools/maps.py's solve does it: every key in reach taken,
every keyhole whose key is held opened (its gate walked through), again,
till the lair's in reach.  Each step in the emulator, by the game's own
mechanics: Amos into the room by a way open to him; a challenge's object
shot through its slit (the slit's moment found by trying); then Amos put
on a place in reach next to the object (the room's model: tests/check.py's
fits and flood) and walked into it: a key must come into his hand, a
keyhole must open, its gate must go, and walking out through it must take
him to the room beyond.  The reward challenges are cleared and taken too.
Robots off, HAZE's clock held, and no deaths allowed.

Each step replays the game from the start with everything before it (the
emulator's exact: the same game, the same rolls), then reads where things
are before choosing where to put Amos.

Public domain (Unlicense)."""
import os, sys

VERBOSE = '-v' in sys.argv
ARGS = [a for a in sys.argv[1:] if a != '-v']
_src = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'check.py')
C = type(sys)('check')                               # (check.py's helpers: none of its checks)
C.__file__ = _src
_code = open(_src).read()
exec(compile(_code[:_code.index('# ---------------------------------------------------------------- the runner')], _src, 'exec'),
     C.__dict__)
at, SYM, W, maps, world, mems, run = C.at, C.SYM, C.W, C.maps, C.world, C.mems, C.run
START, FINAL = W.find('S'), W.find('F')
KEYS = maps.KEYS
OB_KEY, OB_HOLE, OB_KIND, OB_TAKEN = 1, 10, 0x1F, 0x80
ENTRY = {'W': (2, 81), 'E': (118, 81)}               # (way in by each side: the arm's middle)
ARM = {'W': (16, 81), 'E': (104, 81)}                # (a challenge's shooting place)
JOY = {'N': 0x01, 'S': 0x02, 'W': 0x04, 'E': 0x08}
OPP = {'N': 'S', 'S': 'N', 'E': 'W', 'W': 'E'}
END = f'until:{at("lp_end")}'
HOLD = f'poke:{at("hz_st")},007FFF'                 # (HAZE's clock: held off)
OBI = f'mem:{at("ob_on")},7'


def say(*a):
    if VERBOSE:
        print(*a)
        sys.stdout.flush()


def variants():
    """tools/world.py's placements (build/variants.inc): each the nine keys'
    rooms, then a bit a free room (open or challenge, not the start's): 1 a
    potion, 0 a question mark"""
    nums, on = [], False
    for line in open(os.path.join(C.BUILD, 'variants.inc')):
        on = on or line.startswith('variants:')
        if on and 'fcb' in line:
            nums += [int(v.strip().lstrip('$'), 16) for v in line.split('fcb')[1].split(';')[0].split(',')]
    size = int(next(l.split()[2] for l in open(os.path.join(C.BUILD, 'world.inc')) if l.startswith('VAR_SIZE')))
    return [nums[i:i + size] for i in range(0, len(nums), size)]


def objs_of(v):
    """the objects' table new_game makes from placement v"""
    t = [0] * 128
    for i, k in enumerate(KEYS):
        t[maps.keyhole_room(W, k)] = OB_HOLE + i
    for i in range(9):
        t[v[i]] = OB_KEY + i
    t[START] = 20                                    # (the start's question mark)
    bit = 0
    for n in range(128):
        if n == START or t[n] or W.kind(n) not in 'OC':
            continue
        t[n] = 19 if v[9 + bit // 8] >> (bit % 8) & 1 else 20
        bit += 1
    return t


class Game:
    def __init__(self, var=None):
        self.cmds = ['frames:60']
        if var is not None:                          # (a placement of our choosing)
            self.cmds += [END, f'poke:{at("objs")},' + ''.join(f'{b:02X}' for b in objs_of(variants()[var]))]
        self.opened = set()          # (keyholes opened)
        self.fail = None

    def read(self, extra):
        return mems(run(self.cmds + extra + [END]))

    def objs(self):
        return self.read([f'mem:{at("objs")},128'])[0]

    def side_in(self, n):
        """a way into room n open to Amos (its link not locked, or opened)"""
        for s, (m, key) in sorted(W.exits[n].items()):
            if s in ENTRY and (key is None or key in self.opened):
                return s
        return None

    def enter(self, n):
        s = self.side_in(n)
        x, y = ENTRY[s]
        self.cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},{x:02X}{y:02X}', f'poke:{at("goto")},01',
                      'frames:3', END, HOLD]
        return s

    def fit(self, n):
        """where Amos's box fits in room n now: its gates shut but those
        opened, its keyhole solid till opened"""
        blocks = [(0, 60, 3, 113) if s == 'W' else (124, 60, 127, 113)
                  for s, (m, key) in W.exits[n].items() if key and key not in self.opened]
        hole = [k for k in KEYS if maps.keyhole_room(W, k) == n and k not in self.opened]
        if hole:
            blocks.append(C.obox(*world.first_spot(n)))
        return C.fits(C.model(n), blocks)

    def shoot(self, n, s):
        """a challenge's object shot through its slit from its arm"""
        sl = slit(n, s)
        if sl is None:
            return self.bad(f'{n:03d}: no moment of its slit lets a shot through from the {s}')
        x, y = ARM[s]
        d = 0x18 if s == 'W' else 0x14
        for t in (sl, sl - 1, sl + 1, sl - 2, sl + 2, sl - 3, sl + 3):     # (the moment found from a fresh
            shot = [f'poke:{at("ax")},{x:02X}{y:02X}', 'frames:2', f'poke:{at("slit_y")},{t:02X}', 'mpjoy:0,10',   # ... start:
                    'frames:2', f'mpjoy:0,{d:02X}', 'frames:20', 'mpjoy:0,00', 'frames:5', END]   # ... its neighbours
            if not mems(run(self.cmds + shot + [END, f'mem:{at("chal_on")},1']))[0][0]:     # ... too, here)
                self.cmds += shot
                say(f'  {n:03d}: challenge cleared (slit {t})')
                return True
        return self.bad(f'{n:03d}: shot through its slit (and the moments round it), the walls still up')

    def touch(self, n, s):
        """Amos put next to the room's object, in reach of his way in, and
        walked into it"""
        o = self.read([OBI])[0]
        if not o[0]:
            return self.bad(f'{n:03d}: no object shown')
        ox, oy = o[3], o[4]
        seen = C.flood(self.fit(n), C.edge(s))
        for x, y, d in ((ox - 8, oy, 'E'), (ox + 8, oy, 'W'), (ox, oy - 12, 'S'), (ox, oy + 12, 'N')):
            if 0 <= x <= C.AXM and 0 <= y <= C.AYM and seen[y][x]:
                self.cmds += [f'poke:{at("ax")},{x:02X}{y:02X}', 'frames:2', f'mpjoy:0,{JOY[d]:02X}', 'frames:25',
                              'mpjoy:0,00', 'frames:5', END]
                return True
        return self.bad(f'{n:03d}: no place in reach next to its object at ({ox}, {oy})')

    def bad(self, msg):
        self.fail = msg
        return False

    def take(self, k, n):
        say(f'take key {k} in {n:03d}')
        s = self.enter(n)
        if W.kind(n) in 'CK' and not self.shoot(n, s):
            return False
        if not self.touch(n, s):
            return False
        b = self.read([f'mem:{at("objs")},128', f'mem:{at("deaths")},1'])
        objs, deaths = b[0], b[1][0]
        if not objs[n] & OB_TAKEN or deaths:
            return self.bad(f'{n:03d}: key {k} not taken' + (' (Amos died)' if deaths else ''))
        return True

    def open(self, k):
        n = maps.keyhole_room(W, k)
        say(f'open keyhole {k} in {n:03d}')
        s = self.enter(n)
        if W.kind(n) in 'CK' and not self.shoot(n, s):
            return False
        if not self.touch(n, s):
            return False
        g = self.read([f'mem:{at("gate_on")},1', f'mem:{at("deaths")},1'])
        objs = self.objs()
        if not objs[n] & OB_TAKEN or g[0][0] or g[1][0]:
            return self.bad(f'{n:03d}: keyhole {k} not opened' + (', its gate still shut' if g[0][0] else '')
                            + (' (Amos died)' if g[1][0] else ''))
        self.opened.add(k)
        # through its gate: to the room beyond
        gs = [(gs, m) for gs, (m, key) in W.exits[n].items() if key == k][0]
        side, m = gs
        seen = C.flood(self.fit(n), C.edge(s))
        x, y = (1, 81) if side == 'W' else (C.AXM - 1, 81)
        if not seen[y][x]:
            return self.bad(f'{n:03d}: its opened {side} exit out of reach')
        self.cmds += [f'poke:{at("ax")},{x:02X}{y:02X}', 'frames:2', f'mpjoy:0,{JOY[side]:02X}', 'frames:15',
                      'mpjoy:0,00', 'frames:5', END, HOLD]
        r = self.read([f'mem:{at("room")},1'])[0][0]
        if r != m:
            return self.bad(f'{n:03d}: out through its opened gate ({side}): room {r:03d}, not {m:03d}')
        say(f'  through its gate to {m:03d}')
        return True

    def reward(self, n):
        say(f'reward challenge {n:03d}')
        s = self.enter(n)
        if not self.shoot(n, s) or not self.touch(n, s):
            return False
        if not self.objs()[n] & OB_TAKEN:
            return self.bad(f'{n:03d}: its reward not taken')
        return True


import threading
_slit, _slit_lock = {}, threading.Lock()
def slit(n, s):
    """the slit's place when fired that lets a shot through room n's walls
    from its s arm (tried from a fresh start: the room entered, fired)"""
    with _slit_lock:                                 # (one search a room, the games waiting on it)
        if (n, s) not in _slit:
            _slit[(n, s)] = _find_slit(n, s)
        return _slit[(n, s)]


def _find_slit(n, s):
    if True:
        x, y = ENTRY[s]
        ax, ay = ARM[s]
        d = 0x18 if s == 'W' else 0x14
        go = ['frames:60', f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},{x:02X}{y:02X}', f'poke:{at("goto")},01',
              'frames:3', END, f'poke:{at("ax")},{ax:02X}{ay:02X}', 'frames:2']
        for sl in range(30, 160):
            o = mems(run(go + [f'poke:{at("slit_y")},{sl:02X}', 'mpjoy:0,10', 'frames:2', f'mpjoy:0,{d:02X}', 'frames:20',
                               END, f'mem:{at("chal_on")},1']))
            if not o[0][0]:
                return sl
        return None


def play(var=None):
    g = Game(var)
    objs = g.objs()
    placed = {KEYS[(v & OB_KIND) - OB_KEY]: n for n, v in enumerate(objs) if OB_KEY <= (v & OB_KIND) < OB_KEY + 9}
    holes = {KEYS[(v & OB_KIND) - OB_HOLE]: n for n, v in enumerate(objs) if OB_HOLE <= (v & OB_KIND) < OB_HOLE + 9}
    say('keys:', ' '.join(f'{k}@{n:03d}' for k, n in sorted(placed.items())))
    wrong = [f'keyhole {k} in {n:03d}, the map says {maps.keyhole_room(W, k):03d}' for k, n in holes.items()
             if maps.keyhole_room(W, k) != n]
    if len(placed) != 9 or len(holes) != 9 or wrong:
        print(f'FAIL the placement: {len(placed)} keys, {len(holes)} keyholes ' + '; '.join(wrong))
        return 1
    taken, steps, ok, order = set(), 0, True, []
    while ok and FINAL not in W.reach(START, g.opened):
        reach = W.reach(START, g.opened)
        new = [k for k in KEYS if k not in taken and placed[k] in reach]
        doors = [k for k in KEYS if k in taken and k not in g.opened and maps.keyhole_room(W, k) in reach]
        if not new and not doors:
            g.fail = 'stuck: no key in reach, no keyhole to open (the map says it can be done)'
            ok = False
            break
        for k in new:
            ok = ok and g.take(k, placed[k])
            taken.add(k)
            order.append(k)
            steps += 1
        for k in doors:
            ok = ok and g.open(k)
            steps += 1
    if ok:
        r = g.read([f'mem:{at("room")},1'])[0][0]
        if r != FINAL:
            ok, g.fail = False, f'the lair in reach by the map, but Amos in room {r:03d}, not {FINAL:03d}'
        else:
            say(f'in the lair, room {FINAL:03d}')
    if ok:
        for n in sorted(W.at):
            if W.kind(n) == 'C' and not any(maps.keyhole_room(W, k) == n for k in KEYS):
                ok = ok and g.reward(n)
                steps += 1
    if ok:
        r = g.read([f'mem:{at("room")},1', f'mem:{at("deaths")},1', f'mem:{at("score")},3'])
        return True, (f'{"placement " + str(var) if var is not None else "the start\'s game"}: {steps} steps, keys in '
                      f'order {"".join(order)}, every keyhole opened and walked through, the lair reached, the reward '
                      f'challenges taken; {r[1][0]} deaths, score {r[2].hex()}')
    return False, f'{"placement " + str(var) if var is not None else "the start\'s game"}, step {steps}: {g.fail}'


def main():
    if ARGS and ARGS[0] == '--all':
        from concurrent.futures import ThreadPoolExecutor
        jobs = int(ARGS[1]) if len(ARGS) > 1 else int(os.environ.get('AMOS_JOBS', 8))
        vs = list(range(len(variants())))
        with ThreadPoolExecutor(jobs) as ex:
            res = list(ex.map(play, vs))
    else:
        res = [play(int(a)) for a in ARGS] if ARGS else [play()]
    for ok, msg in res:
        print(f'{"ok  " if ok else "FAIL"} {msg}')
    bad = sum(1 for ok, _ in res if not ok)
    print(f'{len(res) - bad}/{len(res)} games played through')
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
