#!/usr/bin/env python3
"""check.py: AMOS (build/amos.bin) run headless in the VMC10 for Linux
emulator (its tests/headless); make check runs it.

  rooms    every room as the game draws it, byte for byte, against
           tools/world.py's model of it (itself proven against the
           rooms tool's pictures), and the bar under it
  walk     Amos walked east out of the start: the room the map says
  wall     Amos walked into a wall: dead, and back where he came in
  figure   Amos on the screen exactly his frame (nothing of an old one
           left, none of him missing), read mid-walk each of 8 ways
  touch    dead only when one of his pixels would land on a wall's: north
           into the arm's wall (its lines 56-58), his hat stops on line
           59; west to the start's end wall (pixels 1-2), his hat's brim
           on pixel 3
  shoot    fire held and a direction pressed: a shot; east out the
           start's exit, north into a wall: gone both, the screen as it
           was (the wall whole); taps fast: never more than two in flight
  diagonal a diagonal's two keys pressed a frame apart: one shot, diagonal
  taps     fast taps changing way, fire held, each let go within the
           gathering time: every one a shot (none lost)
  contact  a shot at a wall: its last frame drawn touching it (its tip
           on the line next to the wall's)
"""
import os, re, subprocess, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, 'tools'))
import maps, world                                  # noqa: E402

VMC10 = os.environ.get('VMC10', os.path.expanduser('~/vmc10-linux'))
HEADLESS = os.path.join(VMC10, 'build', 'headless')
ROMS = os.path.join(VMC10, 'roms')
BUILD = os.path.join(ROOT, 'build')
LST = open(os.path.join(BUILD, 'amos.lst')).read()
SYM = {m[1]: int(m[2], 16) for m in re.finditer(r'(\w+) :\s+([0-9A-F]+) \S \|', LST)}
W = maps.World()

def segments():
    """the DECB binary's segments, each to a raw file loaded at its address"""
    b = open(os.path.join(BUILD, 'amos.bin'), 'rb').read()
    i, out = 0, []
    while b[i] == 0:
        n, a = b[i+1]*256 + b[i+2], b[i+3]*256 + b[i+4]
        f = os.path.join(BUILD, f'seg_{a:04X}.raw')
        open(f, 'wb').write(b[i+5:i+5+n])
        out.append(f'load:{f},{a:04X}')
        i += 5 + n
    return out

def run(cmds):
    pre = [HEADLESS, os.path.join(ROMS, 'MC10.BIN'), 'mcx32sd:' + os.path.join(ROMS, 'mcx32sd_flash.bin'),
           '8k', 'frames:200'] + segments() + [f'pc:{SYM["start"]:04X}']
    return subprocess.run(pre + cmds, capture_output=True, text=True, timeout=3000).stdout

def mems(out): return [bytes.fromhex(h.replace(' ', '')) for h in re.findall(r'mem [0-9A-F]{4}:([0-9A-F ]+)', out)]
def at(name): return f'{SYM[name]:04X}'

results = []
def check(name, ok, detail):
    results.append(ok); print(f'{"ok  " if ok else "FAIL"} {name}: {detail}'); sys.stdout.flush()

def model(n):
    """the play area's bytes as tools/world.py draws room n"""
    g, _ = world.build(W, n)
    p = world.draw(world.cells(g), W.at[n][0])
    return bytes(sum(row[x*4 + q] << (6 - 2*q) for q in range(4)) for row in p for x in range(32))

PLAY = 29 * 6
# rooms: each entered (the test hook; Amos in its middle, floor in every
# room), drawn, its screen read
cmds = ['frames:60']
for n in sorted(W.at):
    cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:50', 'mem:4000,' + str(PLAY * 32),
             f'mem:{0x4000 + 180*32:04X},96', f'mem:{at("ax")},2']
out = mems(run(cmds))
def unfig(scr, ax, ay):
    """the screen without Amos: his box and its halo (2 pixels) cleared"""
    b = bytearray(scr)
    for y in range(max(0, ay - 2), min(PLAY, ay + 14)):
        for x in range(max(0, ax - 2) // 4, min(127, ax + 9) // 4 + 1):
            b[y*32 + x] = 0
    return bytes(b)
bad = [n for n in sorted(W.at) if unfig(out[3*n], *out[3*n + 2]) != unfig(model(n), *out[3*n + 2])]
bars = [n for n in sorted(W.at) if not any(out[3*n + 1])]
check('rooms', not bad and not bars, f'{len(W.at)} rooms drawn as the model' if not bad and not bars
      else f'differ: {" ".join(f"{n:03d}" for n in bad[:12])}; no bar: {" ".join(f"{n:03d}" for n in bars[:12])}')

# walk: east out of the start (the arm's middle), to the room the map says
start = W.find('S')
east = W.exits[start]['E'][0]
o = mems(run(['mpjoy:0,08', 'frames:300', f'mem:{at("room")},1', f'mem:{at("deaths")},1']))
check('walk', o[0][0] == east and o[1][0] == 0,
      f'east from {start:03d}: in room {o[0][0]:03d} (the map: {east:03d}), {o[1][0]} deaths')

# wall: up from the start's way in: into the arm's wall
o = mems(run(['frames:30', 'mpjoy:0,01', 'frames:60', f'mem:{at("deaths")},1', f'mem:{at("dead")},1',
              'mpjoy:0,00', 'frames:80', f'mem:{at("ax")},2', f'mem:{at("ex")},2']))
check('wall', o[0][0] == 1 and o[1][0] > 0 and o[2] == o[3],
      f'{o[0][0]} deaths, dying {o[1][0]}; back at {tuple(o[2])} (came in at {tuple(o[3])})')

# figure: walking each way from a hall's or room's middle, read while moving
import re as _re
_art = open(os.path.join(BUILD, 'amos_art.inc')).read()
ART = [int(v, 16) for v in _re.findall(r'\$([0-9A-F]{2})', _art.split('amos_pre:')[1])]
def figure(scr, room, ax, ay, f):
    """the screen as it should be: the room's model, Amos drawn in it"""
    b = bytearray(model(room))
    base = (f*4 + (ax & 3))*72
    for r in range(12):
        for k in range(3):
            i = (ay + r)*32 + (ax >> 2) + k
            if i < len(b):
                b[i] = (b[i] & ART[base + r*6 + k]) | ART[base + r*6 + 3 + k]
    return bytes(b) == scr
bad = []
for room, d in ((2, 0x02), (2, 0x01), (1, 0x08), (1, 0x04), (1, 0x0A), (1, 0x09), (1, 0x06), (1, 0x05)):
    for n in (5, 9, 14):
        o = mems(run(['frames:30', f'poke:{at("room")},{room:02X}', f'poke:{at("ex")},3C40', f'poke:{at("goto")},01',
                      'frames:40', f'mpjoy:0,{d:02X}', f'frames:{n}', 'mem:4000,' + str(PLAY * 32),
                      f'mem:{at("ax")},2', f'mem:{at("frame")},1', f'mem:{at("dead")},1']))
        if o[3][0] == 0 and not figure(o[0], room, *o[1], o[2][0]):
            bad.append(f'{d:02X}/{n}')
check('figure', not bad, 'drawn exactly, every way' if not bad else 'wrong: ' + ' '.join(bad))

# touch: north, then west, from the start's way in (16, 81)
o = mems(run(['frames:60', 'mpjoy:0,01', 'frames:60', f'mem:{at("ax")},2', f'mem:{at("dead")},1']))
o2 = mems(run(['frames:60', 'mpjoy:0,04', 'frames:60', f'mem:{at("ax")},2', f'mem:{at("dead")},1']))
check('touch', o[1][0] > 0 and o[0][1] == 59 and o2[1][0] > 0 and o2[0][0] == 2,
      f'north: dead with his top at line {o[0][1]} (59 wanted); west: dead with his box at pixel {o2[0][0]} '
      f'(his brim at {o2[0][0] + 1}; 2 wanted)')

# shoot: from the start's way in
SH = f'mem:{at("shots")},8'
o = mems(run(['frames:60', 'mpjoy:0,10', 'frames:3', 'mpjoy:0,18', 'frames:6', SH, 'frames:40', SH,
              'mpjoy:0,10', 'frames:2', 'mpjoy:0,11', 'frames:6', SH, 'frames:30', SH,
              'mpjoy:0,00', 'frames:2', 'mem:4000,' + str(PLAY * 32), f'mem:{at("ax")},2',
              'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:5', 'mpjoy:0,10', 'frames:1', 'mpjoy:0,18', 'frames:5',
              'mpjoy:0,10', 'frames:1', 'mpjoy:0,18', 'frames:5', SH]))
on = lambda m: sum(1 for i in (0, 4) if m[i])
clean = unfig(o[4], *o[5]) == unfig(model(start), *o[5])
check('shoot', on(o[0]) == 1 and o[0][3] == 2 and on(o[1]) == 0 and on(o[2]) == 1 and on(o[3]) == 0
      and clean and on(o[6]) == 2,
      f'east: {on(o[0])} in flight, then {on(o[1])}; north: {on(o[2])}, then {on(o[3])}; '
      f'screen {"as it was" if clean else "NOT as it was"}; quick taps: {on(o[6])} in flight')

# diagonal: up, then right a frame later (fire held), in an open room's middle
o = mems(run(['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:40',
              'mpjoy:0,10', 'frames:2', 'mpjoy:0,11', 'frames:1', 'mpjoy:0,19', 'frames:6', SH]))
on = [o[0][i*4:i*4+4] for i in range(2) if o[0][i*4]]
check('diagonal', len(on) == 1 and on[0][3] == 1,
      f'{len(on)} shot(s), going {["N","NE","E","SE","S","SW","W","NW"][on[0][3]] if on else "-"}')

# taps: in the start's arm (walls close above and below: each shot soon
# gone, a slot free), fire held: N, S, N, S, N tapped two frames each, a
# frame apart; then fire let go mid-gather (its shot goes)
F = f'mem:{at("fired")},1'
seq = ['frames:60', 'mpjoy:0,10', 'frames:2', F]
for d in (0x11, 0x12, 0x11, 0x12, 0x11):
    seq += [f'mpjoy:0,{d:02X}', 'frames:2', 'mpjoy:0,10', 'frames:1']
seq += ['frames:8', F, 'mpjoy:0,18', 'frames:1', 'mpjoy:0,00', 'frames:3', F]
o = mems(run(seq))
n1, n2 = (o[1][0] - o[0][0]) % 256, (o[2][0] - o[1][0]) % 256
check('taps', n1 == 5 and n2 == 1, f'{n1} shots from 5 quick taps, the way changing each time; '
      f'fire let go mid-gather: {n2} shot')

# contact: north from the start's arm into the wall above (row 9: lines
# 56-58 its middle): the shot's last place drawn, tip just under it
o = mems(run(['frames:60', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,11'] + sum([['frames:1', SH] for _ in range(12)], [])))
last = [m for m in o if m[0] == 2]
tipy = last[0][2] - 3 if last else None
check('contact', bool(last) and 57 <= tipy <= 59, f'its tip last drawn at line {tipy} (the wall: lines 56-58)')

print(f'{sum(results)}/{len(results)} checks passed')
sys.exit(0 if all(results) else 1)
