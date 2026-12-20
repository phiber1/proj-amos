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
  taps     fast taps changing way (12 a second), fire held, each let go
           within the gathering time: every one a shot (none lost)
  objects  a new game's objects: one in every open room and challenge, the
           keyholes theirs, 9 keys, 22 potions, 21 question marks (the
           start's one), an open room's in one of the 3x3 grid's 9 boxes
           (the middle); each drawn
           as its picture where it is
  pickup   the start's question mark walked into: 500 points, gone, the
           corner's score 000500
  keyhole  keyhole a walked into without its key: Amos stops (alive);
           with it: open, the key used, the gate gone
  challenge  room 017 (A's): walls up; Amos into one: dead; a shot at a
           wall (the slit elsewhere): stopped; a shot through the slit onto
           the object: cleared (walls gone, 100 points); left and come
           back (the object not taken): walls up again
  guards   room 017: no robots while its walls are up; cleared, its guards
           at once (1-6, away from Amos); back again (walls up): none
  beaten   room 017 cleared and its guards all shot: an open room for good
           (no walls coming back, robots each time it's entered)
  clean    a shot fired at each place of the slit: after, the walls whole
           but for the slit (no hole), or (cleared) the room as the model
           (no stray pixel)
  knockback a shot at a challenge's wall: no firing for CW_COOL frames,
           then firing again; at a plain wall: no knock-back
  robots   room 001 entered: its Thugs placed (1-6, clear of the walls,
           48+ from Amos); standing still, they close in; one put east of
           him in his line: shot (gone, 10 points); one put on him: dead
  pathing  room 049 (a barrier from the top wall down to row 19, open only
           below it): a Thug top left, Amos top middle beyond the barrier:
           it goes down, under and up, and gets him within 15 s
  kills    a Thug put each of 8 ways from Amos (room 043, its challenge
           done: an empty floor) and shot dead: the screen after as the
           room's model (no stray pixel of the shot or the Thug)
  spray    a Thug and then its debris fired at again and again (taps NE or
           SE and E): the room after as its model (no stray pixel)
  graze    shots fired past a Thug walking just off their line, by a
           question mark: the room after as its model (no stray pixel)
  rwalls   robots chasing Amos about four rooms, read every 10 frames:
           never on a wall
  far      a Thug far below Amos in a vertical hall: comes up toward him
  objhop   a Dork hops off the room's question mark, each way: it's whole
  rshot    a Thug alone in Amos's line shoots him dead; a Goon's shots go
           only diagonally
  newgame  GAME OVER, then the new game's Room 000: nothing of the last
           game left on the screen
  quick    a room's last Thug shot: Amos quick-steps (faster, quicker
           steps); the next room: his walking pace again
  reroll   room 001 entered again and again: its robots' count and its
           object's spot drawn afresh; the start's object's spot after
           each death too
  debris   a Thug shot: its box scrambled (orange pixels only) a moment,
           no longer a robot; then floor
  flash    Amos dead: seen and not in time with the death's bursts (AAA...
           eight times, by the frame), then gone till he's back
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

def run(cmds, robots=False):
    """the game from its start, then cmds (robots off unless asked for: the
    room checks see the rooms alone)"""
    pre = [HEADLESS, os.path.join(ROMS, 'MC10.BIN'), 'mcx32sd:' + os.path.join(ROMS, 'mcx32sd_flash.bin'),
           '8k', 'frames:200'] + segments() + [f'pc:{SYM["start"]:04X}'] + \
          ([] if robots else [f'poke:{SYM["norobots"]:04X},A5'])
    return subprocess.run(pre + cmds, capture_output=True, text=True, timeout=3000).stdout

# (reading the game: after "until:lp_end", a pass done: the emulator's
# frames and the game's tick aren't in step, so a read after "frames:N"
# alone may land mid-pass)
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
OBI = f'mem:{at("ob_on")},7'            # (the room's object: shown, kind, byte, x, y, screen)
GTI = f'mem:{at("gate_on")},4'          # (its gate: shut, sides, key, bars)
CHI = f'mem:{at("chal_on")},1'          # (a challenge's walls up)
def masked(scr, ob, gt, ch=b'\x00'):
    """the play area without what's laid over the room: the corners' panels,
    the object shown, the gate shut"""
    b = bytearray(scr)
    def clear(x0, x1, y0, y1):
        for y in range(y0, y1):
            for x in range(x0, x1):
                b[y*32 + x] = 0
    clear(0, 7, 1, 21); clear(25, 32, 1, 45); clear(25, 32, 128, 172)
    if ob[0]:
        a = ob[5]*256 + ob[6] - 0x4000
        clear(a % 32, a % 32 + 2, a // 32, a // 32 + 12)
    if ch[0]:                           # (a challenge's walls: bytes 10-12, 19-21)
        clear(10, 13, 11, 170); clear(19, 22, 11, 170)
    if gt[0]:
        if gt[1] & 1: clear(0, 1, 60, 114)
        if gt[1] & 4: clear(31, 32, 60, 114)
        if gt[1] & 8: clear(13, 20, 0, 6)
        if gt[1] & 2: clear(13, 20, PLAY - 6, PLAY)
    return bytes(b)
# rooms: each entered (the test hook; Amos in its middle, floor in every
# room), drawn, its screen read
cmds = ['frames:60']
for n in sorted(W.at):
    cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:50',
             f'until:{at("lp_end")}', 'mem:4000,' + str(PLAY * 32),
             f'mem:{0x4000 + 180*32:04X},96', f'mem:{at("ax")},2', OBI, GTI, CHI]
out = mems(run(cmds))
def unfig(scr, ax, ay):
    """the screen without Amos: his box and its halo (2 pixels) cleared"""
    b = bytearray(scr)
    for y in range(max(0, ay - 2), min(PLAY, ay + 14)):
        for x in range(max(0, ax - 2) // 4, min(127, ax + 9) // 4 + 1):
            b[y*32 + x] = 0
    return bytes(b)
R = 6
bad = [n for n in sorted(W.at) if masked(unfig(out[R*n], *out[R*n + 2]), out[R*n + 3], out[R*n + 4], out[R*n + 5])
       != masked(unfig(model(n), *out[R*n + 2]), out[R*n + 3], out[R*n + 4], out[R*n + 5])]
bars = [n for n in sorted(W.at) if not any(out[R*n + 1])]
check('rooms', not bad and not bars, f'{len(W.at)} rooms drawn as the model' if not bad and not bars
      else f'differ: {" ".join(f"{n:03d}" for n in bad[:12])}; no bar: {" ".join(f"{n:03d}" for n in bars[:12])}')

# walk: east out of the start (the arm's middle), to the room the map says
start = W.find('S')
east = W.exits[start]['E'][0]
o = mems(run(['mpjoy:0,08', 'frames:400', f'mem:{at("room")},1', f'mem:{at("deaths")},1']))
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
def figure(scr, room, ax, ay, f, ob, gt):
    """the screen as it should be: the room's model, Amos drawn in it"""
    b = bytearray(masked(model(room), ob, gt))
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
                      'frames:40', f'mpjoy:0,{d:02X}', f'frames:{n}', f'until:{at("lp_end")}',
                      'mem:4000,' + str(PLAY * 32),
                      f'mem:{at("ax")},2', f'mem:{at("frame")},1', f'mem:{at("dead")},1', OBI, GTI]))
        if o[3][0] == 0 and not figure(masked(o[0], o[4], o[5]), room, *o[1], o[2][0], o[4], o[5]):
            bad.append(f'{d:02X}/{n}')
check('figure', not bad, 'drawn exactly, every way' if not bad else 'wrong: ' + ' '.join(bad))

# touch: north, then west, from the start's way in (16, 81)
o = mems(run(['frames:60', 'mpjoy:0,01', 'frames:60', f'mem:{at("ax")},2', f'mem:{at("dead")},1']))
o2 = mems(run(['frames:60', 'mpjoy:0,04', 'frames:60', f'mem:{at("ax")},2', f'mem:{at("dead")},1']))
check('touch', o[1][0] > 0 and o[0][1] == 59 and o2[1][0] > 0 and o2[0][0] == 2,
      f'north: dead with his top at line {o[0][1]} (59 wanted); west: dead with his box at pixel {o2[0][0]} '
      f'(his brim at {o2[0][0] + 1}; 2 wanted)')

# shoot: from the start's way in
SH = f'mem:{at("shots")},10'                # (Amos's two: 5 bytes each)
o = mems(run(['frames:60', 'mpjoy:0,10', 'frames:3', 'mpjoy:0,18', 'frames:6', SH, 'frames:40', SH,
              'mpjoy:0,10', 'frames:2', 'mpjoy:0,11', 'frames:6', SH, 'frames:30', SH,
              'mpjoy:0,00', 'frames:2', f'until:{at("lp_end")}', 'mem:4000,' + str(PLAY * 32), f'mem:{at("ax")},2', OBI, GTI,
              'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:5', 'mpjoy:0,10', 'frames:1', 'mpjoy:0,18', 'frames:5',
              'mpjoy:0,10', 'frames:1', 'mpjoy:0,18', 'frames:5', SH]))
on = lambda m: sum(1 for i in (0, 5) if m[i])
clean = masked(unfig(o[4], *o[5]), o[6], o[7]) == masked(unfig(model(start), *o[5]), o[6], o[7])
check('shoot', on(o[0]) == 1 and o[0][3] == 2 and on(o[1]) == 0 and on(o[2]) == 1 and on(o[3]) == 0
      and clean and on(o[8]) == 2,
      f'east: {on(o[0])} in flight, then {on(o[1])}; north: {on(o[2])}, then {on(o[3])}; '
      f'screen {"as it was" if clean else "NOT as it was"}; quick taps: {on(o[8])} in flight')

# diagonal: up, then right a frame later (fire held), in an open room's middle
o = mems(run(['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:40',
              'mpjoy:0,10', 'frames:2', 'mpjoy:0,11', 'frames:1', 'mpjoy:0,19', 'frames:6', SH]))
on = [o[0][i*5:i*5+5] for i in range(2) if o[0][i*5]]
check('diagonal', len(on) == 1 and on[0][3] == 1,
      f'{len(on)} shot(s), going {["N","NE","E","SE","S","SW","W","NW"][on[0][3]] if on else "-"}')

# taps: in the start's arm (walls close above and below: each shot soon
# gone, a slot free), fire held: N, S, N, S, N tapped three frames each,
# two apart (12 a second: quicker than a hand); then fire let go a frame
# into a gathering (its shot goes)
F = f'mem:{at("fired")},1'
seq = ['frames:60', 'mpjoy:0,10', 'frames:2', F]
for d in (0x11, 0x12, 0x11, 0x12, 0x11):
    seq += [f'mpjoy:0,{d:02X}', 'frames:3', 'mpjoy:0,10', 'frames:2']
seq += ['frames:8', F, 'mpjoy:0,18', 'frames:1', 'mpjoy:0,00', 'frames:8', F]
o = mems(run(seq))
n1, n2 = (o[1][0] - o[0][0]) % 256, (o[2][0] - o[1][0]) % 256
check('taps', n1 == 5 and n2 == 1, f'{n1} shots from 5 quick taps, the way changing each time; '
      f'fire let go mid-gather: {n2} shot')

# contact: north from the start's arm into the wall above (row 9: lines
# 56-58 its middle): the shot's last place drawn, tip just under it
o = mems(run(['frames:60', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,11'] +
             sum([[f'until:{at("lp_draw")}', f'until:{at("lp_end")}', SH] for _ in range(12)], [])))   # (every pass)
last = [m for m in o if m[0] == 2]
tipy = last[0][2] - 3 if last else None
check('contact', bool(last) and 57 <= tipy <= 59, f'its tip last drawn at line {tipy} (the wall: lines 56-58)')

# objects: the table after the start
OBJS = f'mem:{at("objs")},128'
o = mems(run(['frames:60', OBJS]))[0]
kinds = [b & 0x1F for b in o]
need = [n for n in W.at if W.kind(n) in "OSCK"]
errs = []
if any(kinds[n] == 0 for n in need): errs.append('a room without one')
if any(kinds[n] for n in W.at if W.kind(n) not in "OSCK"): errs.append('one in a hall or the lair')
for k in range(9):
    if kinds[maps.keyhole_room(W, maps.KEYS[k])] != 10 + k: errs.append(f'keyhole {maps.KEYS[k]} misplaced')
cnt = lambda v: sum(1 for x in kinds if x == v)
if sum(1 for x in kinds if 1 <= x <= 9) != 9: errs.append('not 9 keys')
if cnt(19) != 22 or cnt(20) != 21: errs.append(f'{cnt(19)} potions, {cnt(20)} question marks')
if kinds[W.find("S")] != 20: errs.append("the start's not a question mark")
if any(b & 0x60 for b in o): errs.append('a spot in the table (cur_spot holds it)')
# drawn: each room with one, entered, its picture at its place
ART_O = [int(v, 16) for v in re.findall(r'\$([0-9A-F]{2})', open(os.path.join(BUILD, 'objects_art.inc')).read().split('obj_art:')[1])]
cmds = ['frames:60']
rooms_o = [n for n in need][:24]
for n in rooms_o:
    cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:50',
             f'until:{at("lp_end")}', OBI, 'mem:4000,' + str(PLAY * 32), f'mem:{at("ax")},2']
r = mems(run(cmds))
BOXES = {(c, r) for r in (5, 14, 23) for c in (11, 16, 21)}
for n, ob, scr, (ax, ay) in zip(rooms_o, r[0::3], r[1::3], r[2::3]):
    if not ob[0]: errs.append(f'{n:03d}: none shown'); continue
    at_ = (ob[2] + 1, (ob[4] + 3) // 6)
    if W.kind(n) in "OS" and kinds[n] < 10 and at_ not in BOXES: errs.append(f'{n:03d}: not in a box {at_}')
    a = ob[5]*256 + ob[6] - 0x4000
    pic = ART_O[ob[1]*24:ob[1]*24 + 24]
    amos = lambda x, y: ax // 4 <= (a % 32) + x <= (ax + 7) // 4 and ay <= a // 32 + y < ay + 12   # (under Amos)
    if any(scr[a + y*32 + x] != pic[y*2 + x] for y in range(12) for x in range(2) if not amos(x, y)):
        errs.append(f'{n:03d}: its picture wrong')
check('objects', not errs, 'all as they should be' if not errs else '; '.join(errs[:6]))

# pickup: Amos put just left of the start's question mark, walked into it
o = mems(run(['frames:60', f'poke:{at("room")},00', f'poke:{at("ex")},1051', f'poke:{at("goto")},01',
              'frames:20', f'until:{at("lp_end")}', OBI]))[0]   # (entered the same way: its spot drawn the same)
obx, oby = o[3], o[4]
o = mems(run(['frames:60', f'poke:{at("room")},00', f'poke:{at("ex")},{obx - 10:02X}{oby:02X}', f'poke:{at("goto")},01',
              'frames:20', 'mpjoy:0,08', 'frames:30', f'until:{at("lp_end")}', f'mem:{at("score")},3', OBI,
              f'mem:{at("objs")},1', f'mem:{0x4000 + 4*32:04X},7']))
check('pickup', o[0].hex() == '000500' and o[1][0] == 0 and o[2][0] & 0x80 and any(o[3]),
      f'score {o[0].hex()}, shown {o[1][0]}, taken {bool(o[2][0] & 0x80)}')

# keyhole: room 017 (keyhole a): walked into without, then with its key
kr = maps.keyhole_room(W, 'a')
def kh(held):
    pre = ['frames:60', f'poke:{at("held")},{held}', f'poke:{at("room")},{kr:02X}', f'poke:{at("ex")},3C4E',
           f'poke:{at("goto")},01', 'frames:20', f'until:{at("lp_end")}', OBI]
    ob = mems(run(pre))[0]
    obx, oby = ob[3], ob[4]
    return mems(run(pre[:3] + [f'poke:{at("ex")},{obx - 10:02X}{oby:02X}', f'poke:{at("goto")},01', 'frames:20',
                               'mpjoy:0,08', 'frames:30', f'until:{at("lp_end")}', f'mem:{at("dead")},1',
                               f'mem:{at("ax")},1', OBI, GTI, f'mem:{at("held")},4']))
o1, o2 = kh('0000'), kh('0001')
check('keyhole', o1[0][0] == 0 and o1[2][0] == 1 and o2[2][0] == 0 and o2[3][0] == 0 and o2[4].hex() == '00000001',
      f'without: alive {o1[0][0] == 0}, stopped at {o1[1][0]}, still there {o1[2][0] == 1}; with: '
      f'open {o2[2][0] == 0}, gate {"gone" if o2[3][0] == 0 else "shut"}, keys/opened {o2[4].hex()}')

# challenge: room 017, Amos in its west arm, the arm's middle; the slit's
# place when fired that lets the shot through: found by trying them
def chal_try(sl):
    o = mems(run(['frames:60', f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40',
                  f'until:{at("lp_end")}', f'poke:{at("slit_y")},{sl:02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18',
                  'frames:20', f'mem:{at("chal_on")},1']))
    return o[0][0] == 0
SLIT_OK = next((sl for sl in range(60, 100) if chal_try(sl)), 0)
CH = f'mem:{at("chal_on")},2'
SC = f'mem:{at("score")},3'
go = ['frames:60', f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40',
      f'until:{at("lp_end")}']
o1 = mems(run(go + [CH, 'mpjoy:0,08', 'frames:60', f'mem:{at("deaths")},1']))
o2 = mems(run(go + [f'poke:{at("slit_y")},10', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20', CH, SC]))
o3 = mems(run(go + [f'poke:{at("slit_y")},{SLIT_OK:02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20', CH, SC,
                    f'mem:{at("fired")},1',
                    'mpjoy:0,04', 'frames:40', 'mpjoy:0,00', 'frames:5', f'poke:{at("room")},11',
                    f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40', CH]))
check('challenge', o1[0][0] == 1 and o1[1][0] >= 1 and o2[0][0] == 1 and o2[1].hex() == '000000'
      and o3[0][0] == 0 and o3[1].hex() == '000100' and o3[3][0] == 1,
      f'walls {"up" if o1[0][0] else "DOWN"}; into one: {o1[1][0]} deaths; a shot at the wall: walls '
      f'{"up" if o2[0][0] else "DOWN"}, score {o2[1].hex()}; through the slit: walls '
      f'{"up" if o3[0][0] else "gone"}, score {o3[1].hex()}; back again: walls {"up" if o3[3][0] else "DOWN"}')

# guards: room 017 with its robots on: none while its walls are up; the
# slit shot through, the walls gone: its guards at once (1-6, 48+ from
# Amos); left and come back (the object not taken): walls up, none
OSG = 14
def live(m): return [(m[k*OSG], m[k*OSG + 2]) for k in range(8) if (m[k*OSG + 8] or m[k*OSG + 9]) and m[k*OSG + 10] != 0xFF]
RBG = f'mem:{at("robs")},{8*OSG}'
o = mems(run(go + [RBG, f'poke:{at("slit_y")},{SLIT_OK:02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20',
                   'mpjoy:0,00', f'until:{at("lp_end")}', CH, RBG, f'mem:{at("ax")},2',
                   'mpjoy:0,04', 'frames:40', 'mpjoy:0,00', 'frames:5', f'poke:{at("room")},11',
                   f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40', f'until:{at("lp_end")}', CH, RBG],
             robots=True))
before, after, back = live(o[0]), live(o[2]), live(o[5])
far = all(abs(x + 1 - o[3][0]) + abs(y + 1 - o[3][1]) >= 40 for x, y in after)
check('guards', not before and o[1][0] == 0 and 1 <= len(after) <= 6 and far and o[4][0] == 1 and not back,
      f'walls up: {len(before)} robots; cleared: {len(after)} guards{"" if far else " TOO CLOSE"}; '
      f'back again: walls {"up" if o[4][0] else "DOWN"}, {len(back)} robots')

# beaten: room 017 cleared, its guards (but one, put in Amos's line) all
# shot: beaten for good: left and come back, no walls, robots as an open
# room's (and again after that)
zeros = "00" * (7 * OSG)
thug = SYM["thug0_dsc"]
o = mems(run(go + [f'poke:{at("slit_y")},{SLIT_OK:02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20',
                   'mpjoy:0,00', f'until:{at("lp_end")}', f'poke:{at("rfreeze")},A5',
                   f'poke:{at("robs")},3000{0x51 - 2:02X}0000000000{thug:04X}0100', f'poke:{SYM["robs"] + OSG:04X},{zeros}',
                   'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:12', 'mpjoy:0,00', 'frames:20', f'until:{at("lp_end")}',
                   f'mem:{SYM["objs"] + 0x11:04X},1', f'poke:{at("rfreeze")},00',
                   f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}',
                   CH, RBG,
                   f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}',
                   CH, RBG], robots=True))
done = bool(o[0][0] & 0x40)
check('beaten', bool(done and o[1][0] == 0 and live(o[2]) and o[3][0] == 0 and live(o[4])),
      f'guards shot: {"beaten" if done else "NOT BEATEN"}; back: walls {"up" if o[1][0] else "gone"}, '
      f'{len(live(o[2]))} robots; again: walls {"up" if o[3][0] else "gone"}, {len(live(o[4]))} robots')

# clean: fired at every slit place from 60 to 100 (the slit let move on its
# own to it: the walls on the screen as drawn)
GO17 = ['frames:60', f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40',
        f'until:{at("lp_end")}']
cur = mems(run(GO17 + [f'mem:{at("slit_y")},1']))[0][0]
PERIOD = 170 - 8 - 11 + 1
bad = []
for sl in range(60, 101, 2):
    wait = (sl - cur) % PERIOD
    o = mems(run(GO17 + [f'frames:{wait}' if wait else 'frames:0', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18',
                         'frames:2', 'mpjoy:0,10', 'frames:24', f'until:{at("lp_end")}', 'mem:4000,' + str(PLAY * 32),
                         CHI, f'mem:{at("slit_y")},1', f'mem:{at("ax")},2', OBI, GTI]))
    scr, ch, (sy,), axy, ob, gt = o
    if ch[0]:
        for y in range(11, 170):
            want = 0 if sy <= y < sy + 8 else 0xFF
            if any(scr[y*32 + b] != want for b in (10, 11, 12, 19, 20, 21)):
                bad.append(f'{sl}: wall line {y}'); break
    elif masked(unfig(scr, *axy), ob, gt) != masked(unfig(model(17), *axy), ob, gt):
        bad.append(f'{sl}: stray pixels')
check('clean', not bad, 'walls whole, no stray pixels, at every slit place' if not bad else '; '.join(bad[:5]))

# knockback: in 017's arm (the slit elsewhere), a shot at the wall, then
# another press at once (none), another after the knock-back (one)
FC, FD = f'mem:{at("fire_cool")},1', f'mem:{at("fired")},1'
o = mems(run(GO17 + [f'poke:{at("slit_y")},10', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:12', FC, FD,
                     'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8', FD, 'mpjoy:0,10', 'frames:30',
                     'mpjoy:0,18', 'frames:8', FD]))
p = mems(run(['frames:60', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,11', 'frames:12', FC]))   # (a plain wall: the start's)
check('knockback', o[0][0] > 0 and o[2][0] == o[1][0] and o[3][0] == o[1][0] + 1 and p[0][0] == 0,
      f'after a shot at the wall: {o[0][0]} frames knocked back, a press then: '
      f'{o[2][0] - o[1][0]} shots, after: {o[3][0] - o[2][0]}; at a plain wall: {p[0][0]}')

# robots: room 001, Amos in its middle
OS = 14
RB = f'mem:{at("robs")},{8*OS}'
GO1 = ['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:40',
       f'until:{at("lp_end")}']
def robots_of(m):
    return [(m[i*OS], m[i*OS + 2], m[i*OS + 8]*256 + m[i*OS + 9]) for i in range(8)
            if (m[i*OS + 8] or m[i*OS + 9]) and m[i*OS + 10] != 0xFF]      # (not one shot, scrambled)
o = mems(run(['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01',
              'frames:2', f'until:{at("lp_end")}', RB, 'frames:120', f'until:{at("lp_end")}', RB, f'mem:{at("dead")},1'],
             robots=True))      # (read as placed: a pass or two after entering the room)
r0, r1 = robots_of(o[0]), robots_of(o[1])
dist = lambda r: abs(r[0] + 1 - 60) + abs(r[1] + 1 - 78)
placed = 1 <= len(r0) <= 6 and all(dist(r) >= 48 for r in r0)
closer = len(r1) == len(r0) and sum(map(dist, r1)) < sum(map(dist, r0)) or o[2][0] > 0
a0 = at("robs")
o = mems(run(GO1 + [f'poke:{a0},5F004D00', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:12',
                    f'until:{at("lp_end")}', f'mem:{a0}+8', RB, f'mem:{at("score")},3'], robots=True)) \
    if False else mems(run(GO1 + [f'poke:{a0},4F004D0000000000{SYM["thug0_dsc"]:04X}0100', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:12',
                                  f'until:{at("lp_end")}', RB, f'mem:{at("score")},3'], robots=True))
shot = len(robots_of(o[0])) == len(r0) - 1 and o[1].hex() == '000010'
o = mems(run(GO1 + [f'poke:{a0},3F004D00', 'frames:3', f'mem:{at("dead")},1'], robots=True))
check('robots', placed and closer and shot and o[0][0] > 0,
      f'{len(r0)} placed {"well" if placed else "BADLY"} ({", ".join(str(dist(r)) for r in r0)} from Amos); '
      f'{"closing in" if closer else "NOT closing in"}; one in his line: {"shot" if shot else "NOT shot"}; '
      f'one on him: {"dead" if o[0][0] else "ALIVE"}')

# pathing: room 049, the Thug top left of the barrier, Amos top middle
o = mems(run(['frames:30', f'poke:{at("room")},31', f'poke:{at("ex")},3C18', f'poke:{at("goto")},01', 'frames:20',
              f'poke:{at("robs")},2300170000000000{SYM["thug0_dsc"]:04X}0100', 'frames:400',
              f'mem:{at("robs")},4', f'mem:{at("deaths")},1', 'frames:500', f'mem:{at("deaths")},1']))
check('pathing', o[1][0] == 0 and o[0][0] + 1 >= 56 and o[2][0] >= 1,
      f'after 6.7 s at ({o[0][0] + 1},{o[0][2] + 1}) (past the barrier, round its foot: {"yes" if o[0][0] + 1 >= 56 else "NO"}); '
      f'Amos caught by 15 s: {"yes" if o[2][0] else "NO"}')

# kills: room 043 cleared (its object taken), a Thug put 8 ways from Amos
a43 = f'{SYM["objs"] + 43:04X}'
thug = SYM["thug0_dsc"]
bad = []
for k, (sx, sy, d) in enumerate([(0, -1, 0x11), (1, -1, 0x19), (1, 0, 0x18), (1, 1, 0x1A),
                                 (0, 1, 0x12), (-1, 1, 0x16), (-1, 0, 0x14), (-1, -1, 0x15)]):
    cx, cy = 64 + sx * 20, 84 + sy * 30
    o = mems(run(['frames:30', f'poke:{a43},80', f'poke:{at("rfreeze")},A5', f'poke:{at("room")},2B', f'poke:{at("ex")},3C4E',
                  f'poke:{at("goto")},01', 'frames:30', f'poke:{at("robs")},{cx - 5:02X}00{cy - 7:02X}0000000000{thug:04X}0100',
                  'frames:2', 'mpjoy:0,10', 'frames:2', f'mpjoy:0,{d:02X}', 'frames:30', 'mpjoy:0,00', 'frames:4',
                  f'until:{at("lp_end")}', 'mem:4000,' + str(PLAY * 32), f'mem:{at("ax")},2',
                  f'mem:{at("robs")},12', f'mem:{at("score")},3', OBI, GTI, CHI]))
    scr, axy, rb, sc, ob, gt, ch = o
    dead_ = not (rb[8] or rb[9]) and sc.hex() == '000010'
    clean = masked(unfig(scr, *axy), ob, gt, ch) == masked(unfig(model(43), *axy), ob, gt, ch)
    if not (dead_ and clean):
        bad.append(f'{["N","NE","E","SE","S","SW","W","NW"][k]}: {"shot" if dead_ else "NOT shot"}, '
                   f'{"clean" if clean else "STRAY PIXELS"}')
check('kills', not bad, 'shot dead every way, nothing left behind' if not bad else '; '.join(bad))

# spray: a Thug east of Amos shot, and its debris fired at again and again
# (taps, diagonals among them: shots passing its box's edges while it's
# scrambled and cleared): after, the room as its model (no stray pixel)
bad = []
for pat in ([0x19, 0x10, 0x18, 0x10], [0x1A, 0x10, 0x18, 0x10]):
    for gap in (1, 2, 3):
        taps = sum([[f'mpjoy:0,{pat[i % len(pat)]:02X}', f'frames:{gap}'] for i in range(14)], [])
        o = mems(run(['frames:30', f'poke:{a43},80', f'poke:{at("rfreeze")},A5', f'poke:{at("room")},2B',
                      f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:30',
                      f'poke:{at("robs")},{84 - 5:02X}00{84 - 7:02X}0000000000{thug:04X}0100',
                      'frames:2', 'mpjoy:0,10', 'frames:1'] + taps + ['mpjoy:0,00', 'frames:40',
                      f'until:{at("lp_end")}', 'mem:4000,' + str(PLAY * 32), f'mem:{at("ax")},2', OBI, GTI, CHI]))
        scr, axy, ob, gt, ch = o
        if masked(unfig(scr, *axy), ob, gt, ch) != masked(unfig(model(43), *axy), ob, gt, ch):
            bad.append(f'{"NE" if pat[0] == 0x19 else "SE"}/E every {gap}')
check('spray', not bad, 'fired at again and again: nothing left behind' if not bad else 'STRAY PIXELS: ' + ', '.join(bad))

# graze: room 004, a question mark in a box by Amos's line, a Thug walking
# just off it (12-16 lines up or down), shots fired past it, grazing it:
# after, the room as its model with the object and any Thug left masked
# (the old build: a robot's halo, drawn over a grazing shot, left pixels)
bad = []
ART_O2 = [int(v, 16) for v in re.findall(r'\$([0-9A-F]{2})', open(os.path.join(BUILD, 'objects_art.inc')).read().split('obj_art:')[1])]
for rx, dy, pat in ((64, -12, [0x18, 0x10]), (64, 12, [0x18, 0x10]), (84, -16, [0x1A, 0x10, 0x18, 0x10]),
                    (84, 16, [0x1A, 0x10, 0x18, 0x10])):
    taps = sum([[f'mpjoy:0,{pat[i % len(pat)]:02X}', 'frames:2'] for i in range(16)], [])
    o = mems(run(['frames:30', f'poke:{SYM["objs"] + 4:04X},14', f'poke:{at("room")},04', f'poke:{at("ex")},1C4E',
                  f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}',
                  f'poke:{at("robs")},{rx - 5:02X}00{84 + dy - 7:02X}0000000000{thug:04X}0100', 'frames:2',
                  'mpjoy:0,10', 'frames:1'] + taps + ['mpjoy:0,00', 'frames:40', f'until:{at("lp_end")}',
                  'mem:4000,' + str(PLAY * 32), f'mem:{at("ax")},2', OBI, GTI, f'mem:{at("robs")},14', f'mem:{at("deaths")},1']))
    scr, axy, ob, gt, rb, ds = o
    if ds[0]: bad.append(f'{rx},{dy}: Amos caught (no test)'); continue
    m, s_ = bytearray(unfig(model(4), *axy)), bytearray(unfig(scr, *axy))
    if ob[0]:
        a = ob[5]*256 + ob[6] - 0x4000
        for y in range(12):
            for x in range(2): m[a + y*32 + x] = ART_O2[ob[1]*24 + y*2 + x]
    if rb[8] or rb[9]:
        for y in range(max(0, rb[2] - 1), min(PLAY, rb[2] + 15)):
            for x in range(max(0, rb[0] - 1) // 4, min(127, rb[0] + 11) // 4 + 1): m[y*32 + x] = s_[y*32 + x] = 0
    if masked(bytes(s_), b'\x00', gt) != masked(bytes(m), b'\x00', gt): bad.append(f'{rx},{dy}: STRAY PIXELS')
check('graze', not bad, 'shots past a Thug: nothing left behind' if not bad else '; '.join(bad))

# rwalls: robots chasing Amos about four rooms (barriers among them),
# their places read every 10 frames: never a box (and a pixel round it)
# on a wall or rock (their moves check only the cells newly taken in)
import random as _r
_r.seed(1)
bad, samples = [], 0
for room in (49, 64, 22, 97):
    grid, _ = world.build(W, room)
    cmds = ['frames:30', f'poke:{at("room")},{room:02X}', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:5']
    for _k in range(30):
        cmds += [f'mpjoy:0,{_r.choice([0, 1, 2, 4, 8, 5, 10]):02X}', 'frames:10', RB, f'mem:{at("room")},1']
    o = mems(run(cmds, robots=True))
    for k in range(0, len(o), 2):
        if o[k + 1][0] != room: break
        for x, y, spr in robots_of(o[k]):
            x, y, samples = x + 1, y + 1, samples + 1
            if any(not (0 <= c < 32 and 0 <= r < 29) or grid[r][c] not in ' *?'
                   for r in range((y - 1) // 6, (y + 12) // 6 + 1) for c in range((x - 1) // 4, (x + 8) // 4 + 1)):
                bad.append(f'{room:03d} ({x},{y})')
check('rwalls', samples > 100 and not bad, f'{samples} robots read: {"none on a wall" if not bad else "ON A WALL: " + " ".join(bad[:5])}')

# far: a vertical hall (007), Amos at its top, a Thug 148 lines below
# (more than a signed byte: it once walked away, down): 2 s on, it's
# nearer him
o = mems(run(['frames:25', f'poke:{at("room")},07', f'poke:{at("ex")},3C02', f'poke:{at("goto")},01', 'frames:20',
              f'until:{at("lp_end")}', f'poke:{at("nodie")},A5',
              f'poke:{at("robs")},{59:02X}00{149:02X}0000000000{SYM["thug0_dsc"]:04X}0100A000',
              f'poke:{SYM["robs"] + 14:04X},' + '00' * (7 * 14), 'frames:120', f'mem:{SYM["robs"] + 2:04X},1']))
check('far', o[0][0] + 1 < 140, f'a Thug 148 lines below Amos, 2 s on: at line {o[0][0] + 1} (from 150)')

# objhop: a Dork on the room's question mark hops off it, each way: the
# question mark whole after (its box's clearing wiped it, once)
for st in range(1, 200):                        # (a seed that puts it in the middle box:
    ENTER4 = ['frames:30', f'poke:{at("seed")},{st * 97 % 65000 + 1:04X}', f'poke:{SYM["objs"] + 4:04X},14',
              f'poke:{at("room")},04', f'poke:{at("ex")},0C4E', f'poke:{at("goto")},01', 'frames:20',
              f'until:{at("lp_end")}']                         # ... room to hop off it every way)
    ob = mems(run(ENTER4 + [OBI, f'mem:{at("cur_spot")},1']))
    if ob[1][0] == 4: break
ob = ob[0]
oa = ob[5] * 256 + ob[6]
ARTQ = [int(v, 16) for v in re.findall(r'\$([0-9A-F]{2})', open(os.path.join(BUILD, 'objects_art.inc')).read().split('obj_art:')[1])]
bad = []
for way in range(4):
    o = mems(run(ENTER4 + [f'poke:{at("nodie")},A5',
                           f'poke:{at("robs")},{ob[3] - 1:02X}00{ob[4] - 1:02X}0000000000{SYM["dork0_dsc"]:04X}030203{way:02X}',
                           f'poke:{SYM["robs"] + 14:04X},' + '00' * (7 * 14), 'frames:20', f'until:{at("lp_end")}',
                           f'mem:{oa:04X},{12 * 32}']))    # (its hops done, before it darts again)
    if any(o[0][y * 32 + x] != ARTQ[ob[1] * 24 + y * 2 + x] for y in range(12) for x in range(2)):
        bad.append('NESW'[[1, 3, 2, 0][way]])
check('objhop', not bad, 'a Dork hopped off the question mark each way: it whole' if not bad else 'WIPED: ' + ' '.join(bad))

# rshot: a Thug (held still) in Amos's line, east of him, alone: within 4
# s it fires west and its shot kills him (no robot touching him); a Goon
# alone, off his diagonal: its shots go diagonally
o = mems(run(GO1 + [f'poke:{at("rfreeze")},A5',
                    f'poke:{at("robs")},5F004D0000000000{SYM["thug0_dsc"]:04X}0100A000',
                    f'poke:{SYM["robs"] + 14:04X},' + '00' * (7 * 14), 'frames:240', f'mem:{at("deaths")},1'], robots=True))
thug_kills = o[0][0] >= 1
cmds = GO1 + [f'poke:{at("rfreeze")},A5', f'poke:{at("nodie")},A5',
              f'poke:{at("robs")},4F001D0000000000{SYM["goon0_dsc"]:04X}0201C000',
              f'poke:{SYM["robs"] + 14:04X},' + '00' * (7 * 14)]
for _ in range(60): cmds += ['frames:5', f'mem:{SYM["shots"] + 3 * 5:04X},5']
o = mems(run(cmds, robots=True))
ways = {m[3] for m in o if m[0]}
check('rshot', bool(thug_kills and ways and ways <= {1, 3, 5, 7} and all(m[4] == 9 for m in o if m[0])),
      f'a Thug in his line: {"shot him" if thug_kills else "DIDN'T SHOOT HIM"}; a Goon\'s shots: ways {sorted(ways)} (diagonals 1 3 5 7)')

# newgame: GAME OVER in a room with its object shown (one life, a Thug on
# him), the new game's Room 000: as its model but its own object (the
# last game's object once left on the screen)
o = mems(run(GO1 + [f'poke:{at("lives")},01', f'poke:{at("robs")},3B004B0000000000{SYM["thug0_dsc"]:04X}0100A000',
                    'frames:330', f'until:{at("lp_end")}', f'mem:{at("room")},1', 'mem:4000,' + str(PLAY * 32),
                    f'mem:{at("ax")},2', OBI, GTI]))
fresh = o[0][0] == 0 and masked(unfig(o[1], *o[2]), o[3], o[4]) == masked(unfig(model(0), *o[2]), o[3], o[4])
check('newgame', fresh, 'after GAME OVER, Room 000 as it should be' if fresh else f'room {o[0][0]}: LEFT OVER on the screen')

# quick: room 001 with one Thug (put east of Amos, in his line), shot:
# the room cleared, Amos quick-steps (speeds, steps); a room entered: his
# walking pace again
o = mems(run(GO1 + [f'poke:{at("robs")},4F004D0000000000{thug:04X}0100', f'mem:{at("speed")},4', f'mem:{at("step_len")},1',
                    'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:12', 'mpjoy:0,00', 'frames:4', f'until:{at("lp_end")}',
                    f'mem:{at("speed")},4', f'mem:{at("step_len")},1',
                    f'poke:{at("room")},04', f'poke:{at("ex")},1C4E', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}',
                    f'mem:{at("speed")},4', f'mem:{at("step_len")},1']))
quick = o[2][0] > o[0][0] and o[2][1] > o[0][1] and o[3][0] < o[1][0]
back = o[4] == o[0] and o[5] == o[1]
check('quick', quick and back, f'walking {o[0].hex()} every {o[1][0]}; the room cleared: {o[2].hex()} every {o[3][0]}'
      f'{"" if quick else " (NOT QUICK)"}; the next room: {o[4].hex()} every {o[5][0]}{"" if back else " (NOT BACK)"}')

# reroll: room 001 entered 8 times (and the start's object after deaths):
# its robots' count and its object's spot drawn afresh each time
cmds = ['frames:30']
for _ in range(8):
    cmds += [f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:3',
             f'until:{at("lp_end")}', RB, f'mem:{at("cur_spot")},1', f'mem:{at("dead")},1']
o = mems(run(cmds, robots=True))
counts = [len(robots_of(o[k])) for k in range(0, len(o), 3)]
spots = [o[k][0] for k in range(1, len(o), 3)]
cmds = ['frames:30']
for _ in range(8): cmds += ['mpjoy:0,01', 'frames:100', 'mpjoy:0,00', 'frames:20', f'mem:{at("cur_spot")},1']
s0 = [m[0] for m in mems(run(cmds))]
check('reroll', min(counts) >= 1 and len(set(counts)) > 1 and len(set(spots)) > 1 and len(set(s0)) > 1 and max(spots + s0) <= 8,
      f"room 001: robots {counts}, its object's spot {spots}; the start's after deaths: {s0}")

# debris: a Thug shot: its box scrambled (orange pixels, no other color)
# a moment, then floor; the robot no longer a robot (not counted, no harm)
# (room 001 without its object: a box's middle is where it dies)
GO1X = ['frames:30', f'poke:{SYM["objs"] + 1:04X},00'] + GO1[1:]
o = mems(run(GO1X + [f'poke:{a0},4F004D0000000000{SYM["thug0_dsc"]:04X}0100', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8',
                    f'until:{at("lp_end")}', RB, f'mem:{at("rowtab")},2'], robots=True))
row = o[1][0]*256 + o[1][1]
box = mems(run(GO1X + [f'poke:{a0},4F004D0000000000{SYM["thug0_dsc"]:04X}0100', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8',
                      f'until:{at("lp_end")}', f'mem:{row + 0x4D*32 + 0x4F//4:04X},3'] +
               [f'mem:{row + (0x4D + y)*32 + 0x4F//4:04X},3' for y in range(1, 14)], robots=True))
px = [(b >> s_) & 3 for r in box for b in r for s_ in (6, 4, 2, 0)]
messy = any(px) and all(p in (0, 2) for p in px)
gone = mems(run(GO1X + [f'poke:{a0},4F004D0000000000{SYM["thug0_dsc"]:04X}0100', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:30',
                       f'until:{at("lp_end")}', RB] +
                [f'mem:{row + (0x4D + y)*32 + 0x4F//4:04X},3' for y in range(14)], robots=True))
dying = [o[0][i*OS + 10] for i in range(8) if o[0][i*OS + 8] or o[0][i*OS + 9]]
clear = not any(b for r in gone[1:] for b in r)
check('debris', messy and 0xFF in dying and clear,
      f'scrambled: {"yes" if messy else "NO"} ({sum(1 for p in px if p)} orange pixels), '
      f'{"not a robot" if 0xFF in dying else "STILL A ROBOT"}; after: {"floor" if clear else "LEFT BEHIND"}')

# flash: Amos into a wall (north from the start): he flashes, seen and not,
# in time with the death's sound (die_flash), then gone till he's back
AF_X = int(re.search(r'AF_X\s+equ\s+(\d+)', open(os.path.join(BUILD, 'amos_art.inc')).read())[1])
cmds = ['frames:30', 'mpjoy:0,01']
for i in range(150): cmds += [f'until:{at("lp_draw")}', f'until:{at("lp_end")}',   # (every pass)
                             f'mem:{at("frame")},1', f'mem:{at("dead")},1']
o = mems(run(cmds))
by = {o[i+1][0]: o[i][0] for i in range(0, len(o), 2) if 0 < o[i+1][0] < 60}   # (each frame dead once:
seq = ''.join('?' if d not in by else '.' if by[d] == AF_X else 'A' for d in range(59, 0, -1))  # ... by its count)
want = ('AAA...' * 8).ljust(59, '.')            # (by the frames since he died: 1 on)
seen = [k for k in range(59) if seq[k] != '?']   # (a pass every UPDATE frames: those read)
ok = len(seen) >= 25 and all(seq[k] == want[k] for k in seen)
check('flash', ok, f'seen/not, the frames read ({len(seen)} of 59) as the bursts: '
      f'{"yes" if ok else "NO: " + seq}')

print(f'{sum(results)}/{len(results)} checks passed')
sys.exit(0 if all(results) else 1)
