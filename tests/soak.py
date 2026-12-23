#!/usr/bin/env python3
"""soak.py: AMOS played at random for a long while (headless), its state
read every so often and checked against what can't happen; for the bugs a
long play turns up and a short check doesn't (Mark: no one must get stuck
far into the game).

  soak.py [SEEDS] [FRAMES] [JOBS]   SEEDS runs (default 8), FRAMES each
                                    (default 20000: 5.5 minutes of play),
                                    JOBS side by side (AMOS_JOBS, 8)

Each run: robots on, every gate open, lives topped up (no GAME OVER); the
stick and fire pressed at random (walks, taps, shots, waits), and every so
often Amos put at a random exit of a random room (the whole world, not
only the start's neighbours).  Read every segment (a pass's end):

  the game going (passes made), a room 0-127, Amos on the play area, dead
  no longer than a death lasts, each live robot and HAZE on the play area
  (a way in that kills, a death loop: make check's `entries` stands him
  at every one; random walking dies too often to tell)

A run's report: its seed, the rooms it saw, the deaths, and each thing
wrong with the moment it happened (seed + segment: replayable).

Public domain (Unlicense)."""
import os, random, sys
from concurrent.futures import ThreadPoolExecutor

ARGS = sys.argv[1:]
_src = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'check.py')
C = type(sys)('check')                               # (check.py's helpers only: none of its checks)
C.__file__ = _src
_code = open(_src).read()
exec(compile(_code[:_code.index('results = []')], _src, 'exec'), C.__dict__)

SEEDS = int(ARGS[0]) if len(ARGS) > 0 else 8
FRAMES = int(ARGS[1]) if len(ARGS) > 1 else 20000
JOBS = int(ARGS[2]) if len(ARGS) > 2 else int(os.environ.get('AMOS_JOBS', 8))
at, SYM, W = C.at, C.SYM, C.W
PLAY, OS = 29 * 6, 14
AXM, AYM = 128 - 8, PLAY - 12
MIDY, MIDX = 10*6 + (9*6 - 12)//2, 60
EXITS = [(n, s) for n in sorted(W.at) for s in W.exits[n]]
READ = [f'until:{at("lp_end")}', f'mem:{at("loops")},1', f'mem:{at("room")},1', f'mem:{at("ax")},2',
        f'mem:{at("dead")},1', f'mem:{at("deaths")},1', f'mem:{at("robs")},{8*OS}', f'mem:{at("hz_on")},1',
        f'mem:{at("hz_x")},2', f'poke:{at("lives")},09']


def plan(seed):
    """the run's segments: (what's done, its frames)"""
    rnd = random.Random(seed)
    segs, t = [], 0
    while t < FRAMES:
        r = rnd.random()
        if r < 0.04:                                 # (somewhere else in the world)
            n, s = rnd.choice(EXITS)
            x, y = {'N': (MIDX, 1), 'S': (MIDX, AYM - 1), 'W': (1, MIDY), 'E': (AXM - 1, MIDY)}[s]
            cmds, f = [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},{x:02X}{y:02X}', f'poke:{at("goto")},01', 'frames:5'], 5
        elif r < 0.25:                               # (a shot or two: fire held, a way tapped)
            d = rnd.choice(['01', '02', '04', '08', '05', '09', '06', '0A'])
            cmds = ['mpjoy:0,10', 'frames:2', f'mpjoy:0,{int(d, 16) | 0x10:02X}', 'frames:6', 'mpjoy:0,10', 'frames:4', 'mpjoy:0,00']
            f = 12
        elif r < 0.32:                               # (standing)
            f = rnd.randint(10, 90)
            cmds = ['mpjoy:0,00', f'frames:{f}']
        else:                                        # (a walk)
            d = rnd.choice(['01', '02', '04', '08', '05', '09', '06', '0A'])
            f = rnd.randint(8, 70)
            cmds = [f'mpjoy:0,{d}', f'frames:{f}', 'mpjoy:0,00']
        segs.append((cmds, f))
        t += f
    return segs


def soak(seed):
    segs = plan(seed)
    cmds = ['frames:30', f'poke:{at("opened")},FFFF']
    for c, _ in segs:
        cmds += c + READ
    o = C.mems(C.run(cmds, robots=True))
    k = 9 - 1                                        # (mems per read: the poke reads nothing)
    wrong, rooms, last, dead_n, t, last_d = [], set(), None, 0, 30, None
    for i in range(len(segs)):
        m = o[i*k:(i + 1)*k]
        if len(m) < k:
            wrong.append(f'seg {i}: the run stopped (the emulator read {len(o)} of {len(segs)*k})')
            break
        loops, room, (ax, ay), dead, deaths, robs, hz_on, (hx, hy) = (m[0][0], m[1][0], m[2], m[3][0], m[4][0], m[5],
                                                                     m[6][0], m[7])
        t += segs[i][1]
        where = f'seg {i} (frame ~{t}, room {room:03d})'
        if last is not None and loops == last and segs[i][1] >= 3:
            wrong.append(f'{where}: no pass made (the game stuck)')
        last = loops
        if room >= 128:
            wrong.append(f'{where}: room {room}')
        rooms.add(room)
        if ax > AXM or ay > AYM:
            wrong.append(f'{where}: Amos at ({ax}, {ay}), off the play area')
        if deaths != last_d:                         # (a new death: its own count)
            dead_n = 0
        last_d = deaths
        dead_n = dead_n + segs[i][1] if dead else 0
        if dead_n > 200:
            wrong.append(f'{where}: dead {dead_n} frames (a death lasts 60)')
            dead_n = -10**9
        for r in range(8):
            b = robs[r*OS:(r + 1)*OS]
            if (b[8] or b[9]) and b[10] != 0xFF and (b[0] > 128 or b[2] > PLAY):
                wrong.append(f'{where}: robot {r} at ({b[0]}, {b[2]}), off the play area')
        if hz_on and (hx > 128 - 10 or hy > PLAY - 14):
            wrong.append(f'{where}: HAZE at ({hx}, {hy}), off the play area')
    return seed, len(rooms), deaths if o else 0, wrong


def main():
    seeds = [1000 + i for i in range(SEEDS)]
    bad = 0
    with ThreadPoolExecutor(JOBS) as ex:
        for seed, nrooms, deaths, wrong in ex.map(soak, seeds):
            print(f'{"ok  " if not wrong else "FAIL"} seed {seed}: {nrooms} rooms seen, {deaths} deaths'
                  + ''.join(f'\n       {w}' for w in wrong[:8]))
            sys.stdout.flush()
            bad += bool(wrong)
    print(f'{SEEDS - bad}/{SEEDS} runs clean ({FRAMES} frames each)')
    sys.exit(1 if bad else 0)


if __name__ == '__main__':
    main()
