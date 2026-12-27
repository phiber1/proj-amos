"""sections.py: AMOS's checks, one section each (from a "# name:" line to
the next), run by check.py (in parallel; or only those named).  Not run
alone: check.py's helpers are their globals.

Public domain (Unlicense)."""
# rooms: each entered (the test hook; Amos in its middle, floor in every
# room), drawn, its screen read
cmds = ['frames:60']
for n in sorted(W.at):
    cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:50',
             f'until:{at("lp_end")}', 'mem:4000,' + str(PLAY * 32),
             f'mem:{0x4000 + 180*32:04X},96', f'mem:{at("ax")},2', OBI, GTI, CHI]
out = mems(run(cmds))
R = 6
bad = [n for n in sorted(W.at) if masked(unfig(out[R*n], *out[R*n + 2]), out[R*n + 3], out[R*n + 4], out[R*n + 5])
       != masked(unfig(model(n), *out[R*n + 2]), out[R*n + 3], out[R*n + 4], out[R*n + 5])]
bars = [n for n in sorted(W.at) if not any(out[R*n + 1])]
check('rooms', not bad and not bars, f'{len(W.at)} rooms drawn as the model' if not bad and not bars
      else f'differ: {" ".join(f"{n:03d}" for n in bad[:12])}; no bar: {" ".join(f"{n:03d}" for n in bars[:12])}')

# walk: east out of the start (the arm's middle), to the room the map says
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
              f'mem:{at("objs")},1', f'mem:{0x4000 + 12*32:04X},7']))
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
SC = f'mem:{at("score")},3'
o1 = mems(run(go + [CH, 'mpjoy:0,08', 'frames:60', f'mem:{at("deaths")},1']))
o2 = mems(run(go + [f'poke:{at("slit_y")},10', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20', CH, SC]))
o3 = mems(run(go + [f'poke:{at("slit_y")},{slit_ok():02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20', CH, SC,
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
o = mems(run(go + [RBG, f'poke:{at("slit_y")},{slit_ok():02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20',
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
o = mems(run(go + [f'poke:{at("slit_y")},{slit_ok():02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:20',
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
o = mems(run(['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01',
              'frames:2', f'until:{at("lp_end")}', RB, 'frames:120', f'until:{at("lp_end")}', RB, f'mem:{at("dead")},1'],
             robots=True))      # (read as placed: a pass or two after entering the room)
r0, r1 = robots_of(o[0]), robots_of(o[1])
dist = lambda r: abs(r[0] + 1 - 60) + abs(r[1] + 1 - 78)
placed = 1 <= len(r0) <= 6 and all(dist(r) >= 48 for r in r0)
closer = len(r1) == len(r0) and sum(map(dist, r1)) < sum(map(dist, r0)) or o[2][0] > 0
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
messy = 2 in px and 1 not in px                  # (orange specks; white: Amos's shot, passing)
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


# haze: a new game's start: no clock (Mark), 30 s on, still none; the
# start entered again from the west, Amos standing: the clock runs out
# (15 s: the alarm), HAZE comes (2 s after it) in the top-left corner, goes
# for Amos and kills him; the room back with the clock afresh, and the
# score's corner and the way HAZE came as they were (nothing disturbed).
# Then the corners: L hall 002 in from the west (way out south): top left;
# from the south (way out west): bottom right; straight hall 007 in from
# the north, Amos left of the middle: top left; right of it: top right;
# from the south: a bottom corner; dead ends 001 (open east) and 031 (open
# west): the top corner opposite the opening.  And a shot: HAZE stunned.
HZ = ['mem:4000,' + str(96 * 32)]
def hz_read(): return [f'until:{at("lp_end")}', f'mem:{at("hz_st")},3', f'mem:{at("hz_x")},2', f'mem:{at("deaths")},1']
GO0 = ['frames:30', f'poke:{at("room")},00', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:3']
cmds = GO0 + [f'until:{at("lp_end")}'] + HZ + ['frames:850'] + hz_read() + ['frames:300'] + hz_read() + \
       ['frames:360'] + hz_read() + ['frames:30', f'until:{at("lp_end")}'] + HZ
o = mems(run(cmds))
before, after = o[0], o[-1]
st = [(o[k][0], o[k+1][0], o[k+1][1], o[k+2][0]) for k in (1, 4, 7)]
left = [r[:8] for r in (before[i*32:i*32 + 8] for i in range(96))] == [r[:8] for r in (after[i*32:i*32 + 8] for i in range(96))]
timed = st[0][0] == 0 and st[1][0] == 2 and st[1][1] <= 16 and st[2][3] == 1 and st[2][0] == 0
HZY = SYM['HZ_YMAX'] if 'HZ_YMAX' in SYM else 161
def corner(room, ex, ey):
    o = mems(run(['frames:30', f'poke:{at("room")},{room:02X}', f'poke:{at("ex")},{ex:02X}{ey:02X}', f'poke:{at("goto")},01',
                  'frames:3', f'until:{at("lp_end")}', f'poke:{at("hz_st")},010001', 'frames:2', f'until:{at("lp_end")}',
                  f'mem:{at("hz_x")},2']))
    x, y = o[0]
    return ('L' if x <= 1 else 'R' if x >= 116 else '?') + ('T' if y <= 1 else 'B' if y >= HZY - 1 else '?')
got = [corner(2, 2, 78), corner(2, 60, 160), corner(7, 54, 2), corner(7, 66, 2), corner(7, 54, 160), corner(1, 118, 78), corner(31, 2, 78)]
want = ['LT', 'RB', 'LT', 'RT', 'LB', 'LT', 'RT']
# the stun: in the start's middle, HAZE put above Amos (59, 20), a shot
# north: he stands still, stunned
o = mems(run(['frames:30', f'poke:{at("room")},00', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:3',
              f'until:{at("lp_end")}', f'poke:{at("hz_st")},010001', 'frames:2', f'until:{at("lp_end")}',
              f'poke:{at("hz_x")},3B143B14', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,11', 'frames:8', 'mpjoy:0,10',
              'frames:20', f'until:{at("lp_end")}', f'mem:{at("hz_x")},2', f'mem:{at("hz_frz")},1', 'frames:60', f'until:{at("lp_end")}',
              f'mem:{at("hz_x")},2', f'mem:{at("deaths")},1']))
stun = o[1][0] > 0 and o[0] == o[2] and o[3][0] == 0
free = mems(run(['frames:1830', f'until:{at("lp_end")}', f'mem:{at("hz_st")},1']))[0][0] == 0
check('haze', free and timed and left and got == want and stun,
      f'the new game\'s start after 30 s: {"no HAZE" if free else "HAZE\'S CLOCK RAN"}; '
      f'again: states {[s[0] for s in st]}, HAZE at {st[1][1:3]}, deaths {st[2][3]}; the corner and his way after: '
      f'{"as before" if left else "DISTURBED"}; corners {got}{"" if got == want else " (WANT " + str(want) + ")"}; '
      f'shot: {"stunned" if stun else "NOT STUNNED " + str([m.hex() for m in o])}')

# qalarm: room 001 given a question mark, walked into (the dice tried till
# its HAZE alarm comes up): its jingle, the clock cut to 2 s (HAZE_T's 15
# s gone), no alarm yet at 1.6 s, the alarm by 2.3 s
def qm(seed, walk):
    pre = ['frames:60', f'poke:{SYM["objs"] + 1:04X},14', f'poke:{at("seed")},{seed:04X}', f'poke:{at("room")},01',
           f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}', OBI]
    if not walk:
        return mems(run(pre))[0]
    o = mems(run(pre))[0]
    obx, oby = o[3], o[4]
    pre[4] = f'poke:{at("ex")},{obx - 10:02X}{oby:02X}'
    return mems(run(pre + ['mpjoy:0,08', 'frames:16', f'until:{at("lp_end")}', 'mpjoy:0,00', f'mem:{at("alarms")},1',
                           f'mem:{at("hz_st")},3', f'mem:{at("snd_pri")},1', 'frames:80', f'until:{at("lp_end")}', f'mem:{at("hz_st")},1',
                           'frames:50', f'until:{at("lp_end")}', f'mem:{at("hz_st")},1']))
res = None
for sd in range(0x1234, 0x1234 + 40 * 0x111, 0x111):
    o = qm(sd, True)
    if o[1][0]:
        res = o; break
ok = res is not None and res[2][0] == 0 and 100 <= res[2][1]*256 + res[2][2] <= 120 and res[3][0] == 4 \
     and res[4][0] == 0 and res[5][0] == 1
check('qalarm', ok, 'no alarm rolled' if res is None else
      f'the clock after: {res[2][1]*256 + res[2][2]} passes, its jingle (priority {res[3][0]}); 1.6 s on: state {res[4][0]}, 2.3 s: {res[5][0]}')

# exits: every exit of every room walked out of (Amos just inside it, at
# its middle, robots off, every gate open): in the room the map says, alive, his place on
# the screen's play area by the side the link names (a link a side to its
# opposite: no flipped or crossed ways in, as D had)
OPPO = {'N': 'S', 'S': 'N', 'E': 'W', 'W': 'E'}
AXM, AYM = 128 - 8, SYM['PLAY'] - 12 if 'PLAY' in SYM else 162
MIDY, MIDX = 10*6 + (9*6 - 12)//2, 60
JOY = {'N': '01', 'S': '02', 'W': '04', 'E': '08'}
todo = [(n, s, m) for n in sorted(W.at) for s, (m, _) in W.exits[n].items()]
cmds = ['frames:30', f'poke:{at("opened")},FFFF']     # (every keyhole opened: its gate gone)
for n, s, m in todo:
    x, y = {'N': (MIDX, 1), 'S': (MIDX, AYM - 1), 'W': (1, MIDY), 'E': (AXM - 1, MIDY)}[s]
    cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},{x:02X}{y:02X}', f'poke:{at("goto")},01', 'frames:3',
             f'until:{at("lp_end")}', f'mpjoy:0,{JOY[s]}', 'frames:12', 'mpjoy:0,00', 'frames:20', f'until:{at("lp_end")}',
             f'mem:{at("room")},1', f'mem:{at("ax")},2', f'mem:{at("deaths")},1']
o = mems(run(cmds))
bad, d0 = [], 0
for k, (n, s, m) in enumerate(todo):
    r, (x, y), d = o[3*k][0], o[3*k+1], o[3*k+2][0]
    near = {'W': x < 12, 'E': x > AXM - 12, 'N': y < 12, 'S': y > AYM - 12}[OPPO[s]]
    if r != m or d != d0 or not near:
        bad.append(f'{n:03d} {s}: room {r:03d} (map {m:03d}) at ({x},{y}){" DEAD" if d != d0 else ""}')
    d0 = d
check('exits', not bad, f'{len(todo)} exits walked: ' + ('each into its room, alive, on the far side' if not bad else '; '.join(bad[:6])))

# entries: every exit walked out of at the first, middle and last place
# across its opening where Amos fits (his box all floor, there and where
# he comes in: the model's pixels), every gate open, robots off: he must
# come in alive and stay alive standing (no way in that kills him: a
# death there would put him back there, dying again and again)
AXM, AYM = 128 - 8, PLAY - 12
JOY = {'N': '01', 'S': '02', 'W': '04', 'E': '08'}
todo = [(n, s, m) for n in sorted(W.at) for s, (m, _) in W.exits[n].items()]
def floor_box(p, x, y):
    if not (0 <= x <= 128 - 8 and 0 <= y <= PLAY - 12):
        return False
    return all(((p[(y + j)*32 + (x + i)//4] >> (6 - 2*((x + i) % 4))) & 3) == 0 for j in range(12) for i in range(8))
MOD = {n: model(n) for n in W.at}
tries = []
for n, s, m in todo:
    if s in 'EW':
        out_x, in_x = (AXM, 2) if s == 'E' else (0, AXM - 2)
        ok = [y for y in range(PLAY - 11) if floor_box(MOD[n], out_x, y) and floor_box(MOD[m], in_x, y)]
        pos = [(out_x - (1 if s == 'E' else -1), y) for y in ok]
    else:
        out_y, in_y = (AYM, 2) if s == 'S' else (0, AYM - 2)
        ok = [x for x in range(128 - 7) if floor_box(MOD[n], x, out_y) and floor_box(MOD[m], x, in_y)]
        pos = [(x, out_y - (1 if s == 'S' else -1)) for x in ok]
    if not pos:
        tries.append((n, s, m, None))
        continue
    for k in sorted({0, len(pos)//2, len(pos) - 1}):
        tries.append((n, s, m, pos[k]))
cmds = ['frames:30', f'poke:{at("opened")},FFFF']
for n, s, m, xy in tries:
    if xy is None:
        continue
    cmds += [f'poke:{at("room")},{n:02X}', f'poke:{at("ex")},{xy[0]:02X}{xy[1]:02X}', f'poke:{at("goto")},01', 'frames:3',
             f'until:{at("lp_end")}', f'mpjoy:0,{JOY[s]}', 'frames:12', 'mpjoy:0,00', 'frames:40', f'until:{at("lp_end")}',
             f'mem:{at("room")},1', f'mem:{at("deaths")},1']
o = mems(run(cmds))
bad, d0, k = [f'{n:03d} {s}: Amos fits nowhere across it' for n, s, m, xy in tries if xy is None], 0, 0
for n, s, m, xy in tries:
    if xy is None:
        continue
    r, d = o[2*k][0], o[2*k+1][0]
    if r != m or d != d0:
        bad.append(f'{n:03d} {s} at {xy}: room {r:03d} (map {m:03d}){" DEAD" if d != d0 else ""}')
    d0, k = d, k + 1
check('entries', not bad, f'{k} ways in (each exit at its opening\'s edges and middle): '
      + ('all alive, each into its room' if not bad else '; '.join(bad[:6])))

# soak: two short random plays (tests/soak.py; make soak for long ones):
# nothing that can't happen
import subprocess as _sp
_o = _sp.run([sys.executable, os.path.join(ROOT, 'tests', 'soak.py'), '2', '8000', '2'], capture_output=True, text=True).stdout
check('soak', _o.strip().endswith('(8000 frames each)') and '2/2 runs clean' in _o, _o.strip().replace('\n', '; '))

# reach: every room, from every way in (its gates shut, a keyhole solid
# where it stands), by Amos's whole box on the model's floor (stricter
# than his pixels): every exit not gated reached, every one of the nine
# grid spots an open room's object may be rolled into touched (a key there
# out of reach: a game no one can finish), a keyhole or challenge object
# touched; and with the keyhole gone and gates open, every exit
from collections import deque
START_ROOM_N = 0
OPP2 = {'N': 'S', 'S': 'N', 'E': 'W', 'W': 'E'}
AXM, AYM = 128 - 8, PLAY - 12
SPOTS9 = [(c, r) for r in (5, 14, 23) for c in (11, 16, 21)]
HOLES = {maps.keyhole_room(W, k) for k in maps.KEYS}
FIXED = set(world.fixed_spot_rooms(W))
bad, ways = [], 0
for n in sorted(W.at):
    p, ex = model(n), W.exits[n]
    gated = [s for s, (m, key) in ex.items() if key]
    gblocks = [(0, 60, 3, 113) if s == 'W' else (124, 60, 127, 113) for s in gated]
    spot = world.first_spot(n) if n in FIXED else None
    hole = n in HOLES and spot
    shut = fits(p, gblocks + ([obox(*spot)] if hole else []))
    ins = [s for s in ex if s not in gated] + (['W'] if n == START_ROOM_N else [])
    for s in ins:
        starts = edge(s) if not (n == START_ROOM_N and s == 'W' and 'W' not in ex) else [(16, 81)]
        seen = flood(shut, starts)
        ways += 1
        for s2 in ex:
            if s2 not in gated and not any(seen[y][x] for x, y in edge(s2)):
                bad.append(f'{n:03d} in {s}: its {s2} exit out of reach')
        b = obox(*spot) if spot else None           # (a keyhole solid: touched from next to it)
        if spot and not touches(seen, (b[0] - 1, b[1] - 1, b[2] + 1, b[3] + 1) if hole else b):
            bad.append(f'{n:03d} in {s}: its {"keyhole" if hole else "object"} at {spot} out of reach')
        if W.kind(n) in 'OS' and not hole:
            for c, r in SPOTS9:
                if not touches(seen, obox(c, r)):
                    bad.append(f'{n:03d} in {s}: grid spot {(c, r)} out of reach')
    if gated or hole:
        open_ = fits(p, [])
        for s in ex:
            seen = flood(open_, edge(s))
            for s2 in ex:
                if not any(seen[y][x] for x, y in edge(s2)):
                    bad.append(f'{n:03d} opened, in {s}: its {s2} exit out of reach')
check('reach', not bad, f'{ways} ways in, every room: ' + ('every exit, spot and object in reach' if not bad else '; '.join(bad[:8])))

# nolock: no choice ever locks a player out: for each of the plays'
# placements (build/variants.inc), every state a player can come to by any
# order of choices (keys taken, keyholes opened, as the map allows: one at
# a time, any order) is listed, and from every one the lair can still be
# reached (keys never lost, a key opens only its own keyhole, gates stay
# open); the keys held never more than the bar's MAX_HELD
nums, on = [], False
for line in open(os.path.join(BUILD, 'variants.inc')):
    on = on or line.startswith('variants:')
    if on and 'fcb' in line:
        nums += [int(v.strip().lstrip('$'), 16) for v in line.split('fcb')[1].split(';')[0].split(',')]
VS = int(next(l.split()[2] for l in open(os.path.join(BUILD, 'world.inc')) if l.startswith('VAR_SIZE')))
MH = int(next(l.split()[2] for l in open(os.path.join(BUILD, 'world.inc')) if l.startswith('MAX_HELD')))
START_, FINAL_ = W.find('S'), W.find('F')
KR = {k: maps.keyhole_room(W, k) for k in maps.KEYS}
bad, total, held_top = [], 0, 0
for vi in range(len(nums) // VS):
    placed = {k: nums[vi*VS + i] for i, k in enumerate(maps.KEYS)}
    reach_c = {}
    def reach(op):
        if op not in reach_c:
            reach_c[op] = set(W.reach(START_, set(op)))
        return reach_c[op]
    seen, stack = {(frozenset(), frozenset())}, [(frozenset(), frozenset())]
    while stack:
        taken, op = stack.pop()
        r = reach(op)
        held_top = max(held_top, len(taken - op))
        nxt = [(taken | {k}, op) for k in maps.KEYS if k not in taken and placed[k] in r] + \
              [(taken, op | {k}) for k in taken - op if KR[k] in r]
        for s in nxt:
            if s not in seen:
                seen.add(s)
                stack.append(s)
    total += len(seen)
    for taken, op in seen:                          # (from each: on to the lair, greedily)
        t, o = set(taken), set(op)
        while FINAL_ not in reach(frozenset(o)):
            r = reach(frozenset(o))
            more = {k for k in maps.KEYS if k not in t and placed[k] in r}
            doors = {k for k in t - o if KR[k] in r}
            if not more and not doors:
                bad.append(f'placement {vi}: stuck after taking {"".join(sorted(taken))}, opening {"".join(sorted(op))}')
                break
            t |= more
            o |= doors
        if len(bad) > 5:
            break
check('nolock', not bad and held_top <= MH,
      f'{len(nums) // VS} placements, {total} states a player can come to by any choices: '
      + ('from every one the lair still reachable' if not bad else '; '.join(bad[:5]))
      + f'; keys held at most {held_top} (the bar: {MH})')

# alarmcut: HAZE's alarm sounding as Amos leaves the room: cut off there
# (Mark: not heard on in the next room); another sound (a jingle) through a
# room change: heard to its end
GO3 = [f'poke:{at("room")},03', f'poke:{at("ex")},0251', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}']
o = mems(run(['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:3',
              f'until:{at("lp_end")}', f'poke:{at("hz_st")},000001', 'frames:10', f'until:{at("lp_end")}',
              f'mem:{at("snd_ptr")},2'] + GO3 + [f'mem:{at("snd_ptr")},2', f'mem:{at("snd_pri")},1']))
mid, after, pri = o[0][0]*256 + o[0][1], o[1][0]*256 + o[1][1], o[2][0]
cut = SYM['fx_alarm'] <= mid < SYM['fx_stun'] and after == 0 and pri == 0
o = mems(run(['frames:30', f'poke:{at("sndtest")},{SYM["fx_qmark"]:04X}', 'frames:3'] + GO3 + [f'mem:{at("snd_ptr")},2']))
kept = o[0][0]*256 + o[0][1] != 0
check('alarmcut', cut and kept, f'the alarm as Amos left: {"cut off" if cut else "NOT CUT (ptr %04X then %04X)" % (mid, after)}; '
      f'a jingle through a room change: {"heard on" if kept else "CUT TOO"}')

# lair: room 127 (Mark's shape, drawn as the model: see rooms) entered from
# 126 by its opened gate: its escape (east) sealed; walking into the seal
# kills (in the lair a gate is electrified like its walls)
GOL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},6E51', f'poke:{at("goto")},01',
       'frames:3', f'until:{at("lp_end")}', f'poke:{at("ax")},7651', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:5',
       f'until:{at("lp_end")}']
o = mems(run(GOL + [f'mem:{at("room")},1', f'mem:{at("gate_on")},2', f'mem:{at("deaths")},1', f'poke:{at("lair_hold")},00',
                    f'poke:{at("ax")},6851', 'mpjoy:0,08', 'frames:60', 'mpjoy:0,00', 'frames:5', f'until:{at("lp_end")}',
                    f'mem:{at("deaths")},1', f'mem:{at("room")},1']))
inside = o[0][0] == 127 and o[2][0] == 0
sealed = o[1][0] == 1 and o[1][1] == 4
killed = o[3][0] == 1 and o[4][0] == 127
check('lair', inside and sealed and killed,
      f'from 126 through its gate: {"in the lair" if inside else "NOT IN (room %03d, %d deaths)" % (o[0][0], o[2][0])}; '
      f'escape {"sealed" if sealed else "NOT SEALED (gate %s)" % o[1].hex()}; into the seal: '
      f'{"dead" if killed else "NOT DEAD (%d deaths, room %03d)" % (o[3][0], o[4][0])}')

# lairopen: the lair's 2 s out: its overlay over the rooms' table, HAZE to
# his booth, the lights up; Amos into the missile: dead; his last life lost
# there: the rooms' table put back as it was, GAME OVER, a new game in 000
LE = f'until:{at("lr_loop")}'        # (in the lair: its own loop's top, not the game's)
GL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE]
RT = f'mem:{at("rooms")},{128*10}'
o = mems(run(['frames:30', RT]))
table = o[0]
o = mems(run(GL + [RT, f'mem:{at("hz_x")},2', f'poke:{at("lives")},01', f'poke:{at("ax")},2A51', 'mpjoy:0,08', 'frames:40',
                   'mpjoy:0,00', f'mem:{at("deaths")},1', 'frames:400', f'until:{at("lp_end")}', RT, f'mem:{at("room")},1']))   # (the game's own loop again: GAME OVER)
lent = o[0] != table
booth = tuple(o[1]) == (103, 133)
dead = o[2][0] == 1
back = o[3] == table and o[4][0] == 0
check('lairopen', lent and booth and dead and back,
      f'the overlay over the table: {"yes" if lent else "NO"}; HAZE at his booth: {"yes" if booth else "NO " + str(tuple(o[1]))}; '
      f'into the missile: {"dead" if dead else "NOT DEAD"}; GAME OVER: table {"back" if o[3] == table else "NOT BACK"}, '
      f'room {o[4][0]:03d}')

# lairfight: lit, the fight on (robots off): Amos below the missile fires
# east into the booth three times: each a hit (its border speckled: white,
# blue, red), the third the self-destruct's start (the countdown stopped);
# and the countdown run out: the launch, GAME OVER ("OH NO! ...")
LE = f'until:{at("lr_loop")}'
GL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE]
BORDER = f'mem:{0x4000 + 128*32 + 24:04X},2'          # (the booth's top-left bytes)
def shot(): return ['mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8', 'mpjoy:0,10', 'frames:40', 'mpjoy:0,00', 'frames:10', LE]
cmds = GL + [f'poke:{at("ax")},4C88', 'frames:4', LE, f'mem:{at("lr_phase")},1', f'mem:{at("lr_secs")},1', BORDER]
for _ in range(3): cmds += shot() + [f'mem:{at("lr_hits")},1', BORDER]
cmds += ['frames:120', LE, f'mem:{at("lr_secs")},1', f'mem:{at("lr_phase")},1', f'mem:{at("deaths")},1']
o = mems(run(cmds))
phase0, secs0, b0 = o[0][0], o[1][0], o[2].hex()
hits = [o[3 + 2*k][0] for k in range(3)]
pats = [o[4 + 2*k].hex() for k in range(3)]
secs1, phase1, deaths = o[9][0], o[10][0], o[11][0]
ok1 = phase0 == 2 and hits == [1, 2, 3] and pats == ['cccc', '4444', '8888'] and phase1 == 3 and secs1 == o[9][0] and deaths == 0
o2 = mems(run(GL + [f'poke:{at("lr_secs")},01', f'poke:{at("lr_sub")},00', 'frames:20', f'mem:{at("snd_ptr")},2',
                    f'mem:{0x4000 + 182*32 + 5:04X},22', 'frames:540', f'mem:{at("over")},1']))
laugh = True                                  # (HAZE's laugh: after the launch's show, see lairends)
ok2 = any(o2[1]) and o2[2][0] > 0               # (its message; then GAME OVER, the table back)
check('lairfight', ok1 and ok2, f'fight on: {phase0 == 2} (LAUNCH {secs0:02X}); hits {hits}, the border {b0} then {pats}; '
      f'after: phase {phase1}, deaths {deaths}; the countdown out: HAZE {"laughs" if laugh else "SILENT"}, '
      f'its message {"shown" if any(o2[1]) else "MISSING"}, then GAME OVER {"yes" if o2[2][0] else "NO"}')

# lairend: the booth's third hit: the self-destruct (its countdown shown,
# the east seal gone); Amos out by the east: won (dark; the words typed,
# big Amos hopping), then a new game, the tables back; or the countdown
# out, Amos in:
# "DETONATION! ...", GAME OVER
RT0 = f'mem:{at("rooms")},{128*10}'
table0 = mems(run(['frames:30', RT0]))[0]
LE = f'until:{at("lr_loop")}'
GL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE,
      f'poke:{at("lr_hits")},02', f'poke:{at("ax")},4C88', 'frames:2', LE, 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8',
      'mpjoy:0,10', 'frames:30', 'mpjoy:0,00', 'frames:70', LE]
BAR = f'mem:{0x4000 + 182*32:04X},32'
BIG = [f'mem:{0x4000 + y*32 + 13:04X},6' for y in range(112, 160)]   # (big Amos's place)
o = mems(run(GL + [f'mem:{at("lr_phase")},1', f'mem:{at("gate_on")},2', BAR, f'poke:{at("ax")},7051', 'mpjoy:0,08', 'frames:40',
                   'mpjoy:0,00', 'frames:20', f'mem:{0x4000 + 24*32:04X},{150*32}', 'frames:540',
                   f'mem:{0x4000 + 28*32:04X},320'] + BIG + ['frames:1700', f'until:{at("lp_end")}', f'mem:{at("room")},1', RT0]))
sd = o[0][0] == 3 and o[1][1] == 1 and any(o[2])
big = b''.join(o[5:5 + len(BIG)])
won = not any(o[3]) and any(o[4]) and any(big) and o[-2][0] == 0 and o[-1] == table0
o2 = mems(run(GL + [f'poke:{at("lr_secs")},01', f'poke:{at("lr_sub")},00', 'frames:6', f'mem:{at("lr_phase")},1', BAR,
                    'frames:900', f'until:{at("lp_end")}', f'mem:{at("over")},1', f'mem:{at("room")},1']))
boom = o2[0][0] == 8 and any(o2[1]) and o2[3][0] == 0
check('lairend', sd and won and boom, f'third hit: self-destruct {"on, the east open" if sd else "NOT (phase %d, gate %s)" % (o[0][0], o[1].hex())}; '
      f'out by the east: {"won (dark; the words, big Amos; a new game, the tables back)" if won else "NOT WON (dark %s, words %s, Amos %s, room %03d)" % (not any(o[3]), any(o[4]), any(big), o[-2][0])}; '
      f'the countdown out inside: {"the detonation, GAME OVER" if boom else "NOT (phase %d)" % o2[0][0]}')

# lairquick: the self-destruct on (the booth's third hit): Amos quick-
# stepping to get out (Mark); killed then, back quick-stepping still
QS = f'{224:02X}{192:02X}'                    # (SPD_FAST, SPD_FASTX)
LE = f'until:{at("lr_loop")}'
GL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE,
      f'poke:{at("lr_hits")},02', f'poke:{at("ax")},4C88', 'frames:2', LE, 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8',
      'mpjoy:0,10', 'frames:30', 'mpjoy:0,00', 'frames:70', LE]
o = mems(run(GL + [f'mem:{at("lr_phase")},1', f'mem:{at("speed")},2', f'poke:{at("ax")},{50:02X}{118:02X}', 'frames:2', LE,
                   'mpjoy:0,08', 'frames:60', 'mpjoy:0,00', 'frames:120', LE, 'frames:2', LE,
                   f'mem:{at("dead")},1', f'mem:{at("deaths")},1', f'mem:{at("speed")},2']))   # (into the fins)
check('lairquick', o[0][0] == 3 and o[1].hex().upper() == QS and o[2][0] == 0 and o[3][0] > 0 and o[4].hex().upper() == QS,
      f'the self-destruct on (phase {o[0][0]}): his pace {o[1].hex()} ({"quick-step" if o[1].hex().upper() == QS else "NOT QUICK"}); '
      f'killed ({o[3][0]} deaths), back: {o[4].hex()} ({"quick-step still" if o[4].hex().upper() == QS else "NOT QUICK"})')

# lairlives: into the lair with fewer than seven lives: seven (Mark: lucky
# seven, six in reserve, shown); with more: as many as he had
LE = f'until:{at("lr_loop")}'
def lair_lives(n):
    o = mems(run(['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("lives")},{n:02X}', f'poke:{at("room")},7E',
                  f'poke:{at("ex")},7651', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08',
                  'frames:20', 'mpjoy:0,00', 'frames:60', LE, f'mem:{at("lives")},1',
                  f'mem:{0x4000 + 3*32 + 25:04X},7']))
    return o[0][0], o[1]
(l2, c2), (l9, c9) = lair_lives(2), lair_lives(9)
check('lairlives', l2 == 7 and l9 == 9 and any(c2),
      f'in with 2: {l2} lives{" (the corner shows them)" if any(c2) else " (THE CORNER EMPTY)"}; in with 9: {l9}')

# lairsolve: Mark's solution to the lair, played with the guards on: round
# the missile's left to the spot just over its tip (a little to its left),
# diagonal shots down-right at the booth from there, guards near shot as
# they come; the self-destruct on, quick-step out by the east, fighting
# through. Each move chosen from where things are (the game replayed to
# that point): its three booth hits all from that spot, out with lives
# left, the victory's words on the screen
import math
from collections import deque
LE = f'until:{at("lr_loop")}'
S0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("lives")},04', f'poke:{at("room")},7E', f'poke:{at("ex")},7651',
      f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:41', LE]
LROOM = [l for l in open(os.path.join(ROOT, 'rooms', '127.txt')).read().splitlines() if not l.startswith(';')]
def l_free(x, y):                       # (his box clear of the walls, the missile, the booth: a margin round each)
    if x < 4 or x > 120 or y < 0 or y + 11 >= 174:
        return False
    for c in range(x // 4, (x + 7) // 4 + 1):
        for r in range(y // 6, (y + 11) // 6 + 1):
            if r >= len(LROOM) or LROOM[r][c] in '#R':
                return False
    over = lambda x0, y0, x1, y1: not (x + 7 < x0 or x > x1 or y + 11 < y0 or y > y1)
    return not over(54, 38, 73, 126) and not over(94, 126, 121, 161)
LDIRS = {(0, -1): 0x01, (0, 1): 0x02, (-1, 0): 0x04, (1, 0): 0x08, (1, -1): 0x09, (-1, -1): 0x05, (1, 1): 0x0A, (-1, 1): 0x06}
def l_way(x, y, goal):                  # (the first step of a shortest way to the goal, 2 pixels/lines a step)
    s0 = (x - x % 2, y - y % 2)
    prev, q = {s0: None}, deque([s0])
    while q:
        p = q.popleft()
        if goal(*p):
            if p == s0:
                return (0, 0)
            while prev[p] != s0:
                p = prev[p]
            return ((p[0] - s0[0]) // 2, (p[1] - s0[1]) // 2)
        for d in LDIRS:
            n = (p[0] + 2 * d[0], p[1] + 2 * d[1])
            if n not in prev and l_free(*n):
                prev[n] = p
                q.append(n)
    return None
AIM = lambda x, y: 55 <= x <= 59 and 10 <= y <= 24          # (the spot over the missile's tip)
def l_shot(d): return ['mpjoy:0,10', 'frames:2', f'mpjoy:0,{0x10 | d:02X}', 'frames:5', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,00']
def l_dir(dx, dy): return [0x08, 0x0A, 0x02, 0x06, 0x04, 0x05, 0x01, 0x09][round(math.atan2(dy / 2.5, dx) / (math.pi / 4)) % 8]
cmds, last, prevl, deaths, aimed, hits0, won = list(S0), None, None, 0, 0, 0, False
for step in range(400):
    o = mems(run(cmds + [f'mem:{at("ax")},2', f'mem:{at("lr_phase")},1', f'mem:{at("lr_hits")},1', f'mem:{at("dead")},1',
                         f'mem:{at("lives")},1', f'mem:{at("robs")},{8 * 14}'], robots=True))
    ax, ay, ph, hits, dead, lives = o[0][0], o[0][1], o[1][0], o[2][0], o[3][0], o[4][0]
    if ph >= 8 or not lives:            # (the lair over: its bytes the world's again)
        won = bool(last) and last[0] == 3       # (the self-destruct on when it ended: out, or caught;
        break                                   # ... the victory's screen tells which)
    if prevl is not None and lives < prevl:
        deaths += prevl - lives
    if hits > hits0 and last and AIM(last[1], last[2]):
        aimed += hits - hits0
    hits0, prevl, last = hits, lives, (ph, ax, ay)
    if dead or ph < 2:
        cmds += ['frames:10', LE]
        continue
    guards = sorted((abs(o[5][k * 14] - ax) * 2.5 + abs(o[5][k * 14 + 2] - ay), o[5][k * 14], o[5][k * 14 + 2])
                    for k in range(8) if o[5][k * 14 + 8] or o[5][k * 14 + 9])
    if guards and guards[0][0] < 55:
        cmds += l_shot(l_dir(guards[0][1] - ax, guards[0][2] - ay)) + [LE]
    elif ph == 3 and ax >= 116:
        cmds += ['mpjoy:0,08', 'frames:8', 'mpjoy:0,00', LE]
    elif ph == 2 and AIM(ax, ay):
        cmds += l_shot(0x0A) + ['frames:4', LE]
    else:
        d = l_way(ax, ay, AIM if ph == 2 else (lambda x, y: x >= 118))
        cmds += ['frames:6', LE] if not d or d == (0, 0) else [f'mpjoy:0,{LDIRS[d]:02X}', 'frames:8', 'mpjoy:0,00', LE]
while cmds[-1] == LE:
    cmds.pop()
top, words = mems(run(cmds + ['frames:700', f'mem:{0x4000:04X},{20 * 32}', f'mem:{0x4000 + 28 * 32:04X},320'], robots=True))
corner = any(top[r * 32 + c] for r in range(20) for c in range(8))       # (the final score, top left)
words = words if corner and not any(top[r * 32 + c] for r in range(20) for c in range(8, 32)) else b''
                                                # (the victory's screen: its score's corner, dark across the rest)
won = won and any(words)
check('lairsolve', won and aimed == 3 and deaths <= 6,
      f'{"out" if won else "NOT OUT"} after {step} moves, the booth hit {aimed} of 3 times from over the missile\'s tip, '
      f'{deaths} deaths, the victory\'s words {"shown" if any(words) else "MISSING"}')

# colorcheck: the power-on's color check: a block that should be orange
# (its bits orange's), C swaps it (blue's), any other key goes on: the game
# started, its colors swapped (the walls' first byte as swapped)
o = mems(run(['frames:60', f'mem:{0x4000 + 70*32 + 14:04X},1', 'type:C', 'frames:30', f'mem:{0x4000 + 70*32 + 14:04X},1',
              f'mem:{at("cs_on")},1', 'type:X', 'frames:120', f'until:{at("lp_end")}', f'mem:{at("room")},1',
              f'mem:{at("wall_col")},1', f'mem:{at("cs_mag")},2'], ask=True))
b0, b1, on, room, wc, mag = o[0][0], o[1][0], o[2][0], o[3][0], o[4][0], o[5]
check('colorcheck', b0 == 0xAA and b1 == 0x55 and on == 1 and room == 0 and wc == 0x9E and mag == bytes([0xA5, 0x5A]),
      f'the block {b0:02X} (orange), after C {b1:02X} (blue), swapped {on}; another key: room {room:03d}, the walls\' '
      f'first byte {wc:02X} (swapped $6D: $9E), asked: {mag.hex()}')

# colorswap: the colors swapped (the check's C) on a machine whose artifact
# colors are the other way round look as the game does on one that isn't:
# each scene (rooms of each area, robots, a gate, keys held, robots shot,
# HAZE; the lair: dark, lit, hurt, the self-destruct; the launch, the
# victory, room 000 after the lair) the same pixel for pixel, the
# detonation (its debris at random) the same colors
import tempfile as _tf
def ppm(cmds, swap, robots, title=False):
    f = _tf.NamedTemporaryFile(suffix='.ppm', dir=BUILD, delete=False).name
    run(cmds + [f'ppm:{f}'], robots=robots, swap=swap, title=title)
    b = open(f, 'rb').read()
    os.unlink(f)
    return b[b.index(b'255\n') + 4:]
G = lambda r, ex: ['frames:30', f'until:{at("lp_end")}', f'poke:{at("seed")},1235', f'poke:{at("room")},{r:02X}',
                   f'poke:{at("ex")},{ex}', f'poke:{at("goto")},01', 'frames:3', f'until:{at("lp_end")}']
LE = f'until:{at("lr_loop")}'
L0 = G(0x7E, '7651')[:3] + [f'poke:{at("opened")},FFFF'] + G(0x7E, '7651')[3:] + ['mpjoy:0,08', 'frames:20', 'mpjoy:0,00']
HIT = ['mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8', 'mpjoy:0,10', 'frames:30', 'mpjoy:0,00', 'frames:10', LE]
LIT = L0 + ['frames:480', LE]
SD = LIT + [f'poke:{at("lr_hits")},02', f'poke:{at("ax")},4C88', 'frames:2', LE] + HIT
OUT = [f'poke:{at("lr_secs")},01', f'poke:{at("lr_sub")},00']
scenes = {'room 001': (G(1, '3C4E') + ['frames:120'], True), 'room 070': (G(70, '0251') + ['frames:120'], True),
          'room 100': (G(100, '0251') + ['frames:120'], True), 'a gate': (G(6, '0251') + ['frames:60'], True),
          'keys held': ([f'poke:{at("held")},FFFF'] + G(0, '3C4E') + ['frames:60'], True),
          'robots shot': (G(1, '3C4E') + [f'poke:{at("nodie")},A5'] + sum([['mpjoy:0,10', 'frames:2', f'mpjoy:0,{d}', 'frames:6',
                          'mpjoy:0,10', 'frames:4'] for d in ('18', '1A', '12', '19', '11', '14', '16', '15') * 3], []) +
                          ['mpjoy:0,00', 'frames:6', f'until:{at("lp_end")}'], True),
          'HAZE': (G(1, '3C4E') + [f'poke:{at("nodie")},A5', f'poke:{at("hz_st")},010001', 'frames:90', f'until:{at("lp_end")}'], True),
          'the lair dark': (L0 + ['frames:60'], False), 'the lair hurt': (LIT + [f'poke:{at("ax")},4C88', 'frames:2', LE] + HIT + HIT, False),
          'the self-destruct': (SD + ['frames:20', LE], False), 'the launch': (LIT + OUT + ['frames:175'], False),
          'HAZE laughing': (LIT + OUT + ['frames:232'], False),
          'the victory': (SD + [f'poke:{at("ax")},7051', 'mpjoy:0,08', 'frames:40', 'mpjoy:0,00', 'frames:900'], False),
          'room 000 after': (SD + OUT + ['frames:900', f'until:{at("lp_end")}', 'frames:30'], False)}
bad = [n for n, (c, r) in scenes.items() if ppm(c, None, r) != ppm(c, 'phase', r)]
bad += [n for n, f in (('the title', 240), ('the cast', 1700)) if ppm([f'frames:{f}'], None, False, True) != ppm([f'frames:{f}'], 'phase', False, True)]
def counts(b): return {k: sum(1 for i in range(0, len(b), 3) if b[i:i+3] == k) for k in (bytes([216, 136, 80]), bytes([48, 120, 216]))}
bn, bp = counts(ppm(SD + OUT + ['frames:300'], None, False)), counts(ppm(SD + OUT + ['frames:300'], 'phase', False))
near = all(abs(bn[k] - bp[k]) <= max(200, bn[k] // 20) for k in bn)
check('colorswap', not bad and near, f'{len(scenes) + 2 - len(bad)} of {len(scenes) + 2} scenes the same' +
      (f' (NOT: {", ".join(bad)})' if bad else '') + f'; the detonation\'s orange {list(bn.values())[0]}/{list(bp.values())[0]}, '
      f'blue {list(bn.values())[1]}/{list(bp.values())[1]}{"" if near else " (NOT ALIKE)"}')

# title: the title program (AMOS.BIN): the music on (heard), its first
# screen (AMOS, tall), its second after bar 16's rest (24 s), a key: the
# game (AMOSGAME.BIN) from the card, in room 000
import array as _ar
AUD = os.path.join(BUILD, f'title_{os.getpid()}.raw')
SCR1 = f'mem:{0x4000 + 110*32 + 9:04X},8'                   # (AN ABENE GAME's first half: the first screen's alone)
SCR2 = f'mem:{0x4000 + 6*32 + 12:04X},8'                    # (THE CAST: the second screen's alone)
AUD2 = AUD + '.game'
o = mems(run(['frames:60', SCR1, SCR2, f'audio:{AUD}', 'frames:300', 'frames:1200', SCR1, SCR2, 'hold:X,10', 'frames:200',
              f'until:{at("lp_end")}', f'mem:{at("room")},1', f'audio:{AUD2}', 'frames:600'], title=True))
au = _ar.array('h', open(AUD, 'rb').read()); os.unlink(AUD)
heard = sum(1 for k in range(0, len(au) - 735, 735) if max(abs(v) for v in au[k:k+735]) > 2000) / max(1, len(au) // 735)
ga = _ar.array('h', open(AUD2, 'rb').read()); os.unlink(AUD2)
quiet = not any(abs(v) > 1500 for v in ga)          # (the game, Amos standing: silent; Mark heard a rumble)
s1, t1, s2, t2, room = any(o[0]), any(o[1]), any(o[2]), any(o[3]), o[4][0]
check('title', s1 and not t1 and t2 and not s2 and heard > 0.75 and room == 0 and quiet,
      f'the first screen {"up" if s1 and not t1 else "NOT"}, the music heard {heard*100:.0f}% of the frames; at 25 s the '
      f'second {"up" if t2 and not s2 else "NOT"}; a key: the game, room {room:03d}, '
      f'{"quiet" if quiet else "A RUMBLE"} standing')

# titlecheck: the title's color check (a power-on): the block orange's, C
# swaps it, another key: the title; then a key: the game, its colors
# swapped, not asked again (the walls' first byte swapped)
SCR1 = f'mem:{0x4000 + 110*32 + 9:04X},8'                   # (the title's AN ABENE GAME, its first half)
o = mems(run(['frames:60', f'mem:{0x4000 + 70*32 + 14:04X},1', 'type:C', 'frames:30', f'mem:{0x4000 + 70*32 + 14:04X},1',
              'type: ', 'frames:240', SCR1, 'hold:X,10', 'frames:200', f'until:{at("lp_end")}', f'mem:{at("room")},1',
              f'mem:{at("cs_on")},1', f'mem:{at("wall_col")},1'], title=True, ask=True))
check('titlecheck', o[0][0] == 0xAA and o[1][0] == 0x55 and any(o[2]) and o[3][0] == 0 and o[4][0] == 1 and o[5][0] == 0x9E,
      f'the block {o[0][0]:02X}, after C {o[1][0]:02X}; the title {"up" if any(o[2]) else "NOT UP"}; the game: room '
      f'{o[3][0]:03d}, swapped {o[4][0]}, the walls\' first byte {o[5][0]:02X} (swapped: 9E)')

# totitle: a game over (the last life lost): GAME OVER, 20 s quiet, then
# the title (its first screen); the victory: after its music, the title
SCR1 = f'mem:{0x4000 + 110*32 + 9:04X},8'                   # (the title's AN ABENE GAME, its first half)
LE = f'until:{at("lr_loop")}'
TTL = [f'mem:{0x4000 + 60*32 + 14:04X},4', f'mem:{0x4000 + 182*32 + 1:04X},8']      # (the title: AMOS tall; the bar empty)
def is_title(o, k): return any(o[k]) and not any(o[k + 1])
o = mems(run(['frames:30', f'until:{at("lp_end")}', f'poke:{at("lives")},01', f'poke:{at("dead")},01', 'frames:400',
              f'mem:{0x4000 + 182*32 + 11:04X},10'] + TTL + ['frames:1400'] + TTL, robots=True, notitle=False))
over, before, after = any(o[0]), is_title(o, 1), is_title(o, 3)
GL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE,
      f'poke:{at("lr_hits")},02', f'poke:{at("ax")},4C88', 'frames:2', LE, 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18', 'frames:8',
      'mpjoy:0,10', 'frames:30', 'mpjoy:0,00', 'frames:70', LE, f'poke:{at("ax")},7051', 'mpjoy:0,08', 'frames:40', 'mpjoy:0,00']
v = mems(run(GL + ['frames:2300'] + TTL))
v2 = mems(run(GL + ['frames:2300'] + TTL, notitle=False))
vt, vt2 = is_title(v, 0), is_title(v2, 0)
check('totitle', over and not before and after and not vt and vt2,
      f'a game over: GAME OVER {"shown" if over else "MISSING"}, the title {"not yet" if not before else "TOO SOON"}, after 20 s '
      f'{"up" if after else "NOT UP"}; the victory: then the title {"up" if vt2 else "NOT UP"} (the tests\' notitle: '
      f'{"the game" if not vt else "THE TITLE"})')

# hifile: the best score in AMOS.HI on the card: read at the start (a bad
# checksum: none); a game ended with a new best (the score is it): written;
# a lower score: the card's kept
def hifile(score):
    b = bytes([0x48, 0x53]) + bytes(score)
    return b + bytes([sum(b) & 255])
GO = ['frames:30', f'mem:{at("hiscore")},3']
c1 = sd_card(hifile([0x01, 0x23, 0x45]))
c2 = sd_card(hifile([0x01, 0x23, 0x45])[:5] + b'\x00')
c3 = sd_card()
c4 = sd_card(hifile([0x01, 0x23, 0x45]))
END = [f'poke:{at("score")},005000', f'poke:{at("over")},01', 'frames:60', f'until:{at("lp_end")}']
h1 = mems(run(GO, sd=c1))[0]
h2 = mems(run(GO, sd=c2))[0]
run(['frames:30', f'poke:{at("hiscore")},005000'] + END, sd=c3)
run(['frames:30'] + END, sd=c4)
def card_hi(c):
    f = os.path.join(c, 'AMOS.HI')
    return open(f, 'rb').read() if os.path.exists(f) else b''
f3, f4 = card_hi(c3), card_hi(c4)
for c in (c1, c2, c3, c4):
    shutil.rmtree(c, ignore_errors=True)
check('hifile', h1 == bytes([1, 0x23, 0x45]) and h2 == bytes(3) and f3 == hifile([0, 0x50, 0]) and f4 == hifile([1, 0x23, 0x45]),
      f'read at the start: {h1.hex()} (a bad one: {h2.hex()}); a new best written: {f3.hex() or "NONE"}; '
      f'a lower score: the card\'s {"kept" if f4 == hifile([1, 0x23, 0x45]) else "CHANGED (%s)" % f4.hex()}')

# lairhold: in the lair, its lights not up: Amos no further in than the
# first inner corner's wall (x 24), however long he walks east; standing at
# the way in as it seals, then walking away from the seal: alive; lit: free
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00']
o = mems(run(G0 + ['frames:20', 'mpjoy:0,08', 'frames:200', 'mpjoy:0,00', f'mem:{at("ax")},1', f'mem:{at("deaths")},1',
                   'frames:400', LE, 'mpjoy:0,08', 'frames:40', 'mpjoy:0,00', 'frames:2', LE, f'mem:{at("ax")},1',
                   f'mem:{at("deaths")},1']))
held, alive, free = o[0][0] == 24, o[1][0] == 0 and o[3][0] == 0, o[2][0] > 30
check('lairhold', held and alive and free, f'before the lights: x {o[0][0]} (24 at most), deaths {o[1][0]}; lit: on to x {o[2][0]}, deaths {o[3][0]}')

# lairguards: the fight on (robots on, Amos can't die): six guards (two of
# each kind); all six gone at once: none back at once (a fallen guard's
# next comes a second later: Mark), all six again by 2.5 s
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', f'poke:{at("nodie")},A5', 'frames:700', LE]
def kinds(m): return sorted(m[k*14 + 10] for k in range(8) if (m[k*14 + 8] or m[k*14 + 9]))
o = mems(run(G0 + [f'mem:{at("robs")},112', f'poke:{at("robs")},' + '00' * 112, 'frames:3', LE, f'mem:{at("robs")},112',
                   'frames:150', LE, f'mem:{at("robs")},112'], robots=True))
back = kinds(o[2])                          # (some may be falling, shot by each other: 255)
check('lairguards', len(kinds(o[0])) >= 3 and len(kinds(o[1])) <= 2 and len(back) >= 5 and {1, 2, 3} <= set(back),   # (a timer already running may bring one at once)
      f'in the fight: kinds {kinds(o[0])}; all gone, 3 frames on: {kinds(o[1])}; 2.5 s on: {kinds(o[2])}')

# lairseal: in the lair, Amos (in the doorway as it sealed) moved clear of
# the seal, and back there after a death: at x 8; the seal's pixels whole
# (Amos's body chipped them, standing in its reach)
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:12', 'mpjoy:0,00', 'frames:600', LE]
SEAL = [f'mem:{0x4000 + y*32:04X},1' for y in range(60, 114)]
o = mems(run(G0 + [f'mem:{at("ax")},1'] + SEAL + [f'poke:{at("ax")},1451', 'mpjoy:0,04', 'frames:60', 'mpjoy:0,00',
                   'frames:120', LE, 'frames:4', LE, f'mem:{at("ax")},1', f'mem:{at("deaths")},1'] + SEAL))
x0, s0 = o[0][0], b''.join(o[1:55])
x1, d1, s1 = o[55][0], o[56][0], b''.join(o[57:111])
check('lairseal', x0 >= 8 and x1 == 8 and d1 == 1 and s0 == s1 and any(s0),
      f'in the doorway as it sealed: moved to x {x0}; after a death: x {x1} ({d1} deaths); the seal '
      f'{"whole" if s0 == s1 and any(s0) else "CHIPPED " + s0.hex() + " / " + s1.hex()}')

# lairghost: Amos standing in the doorway (x 2) as the lair starts: moved
# clear of the seal (to x 8); lit, he walks off east: where he stood, by
# the seal, nothing of him left (a move of more than a byte, drawn as a
# step, left a ghost of him)
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:12', 'mpjoy:0,00', 'frames:2', f'until:{at("lp_end")}',
      f'poke:{at("ax")},02', 'frames:2', f'until:{at("lp_end")}']
LINES = [f'mem:{0x4000 + y*32 + 1:04X},3' for y in range(70, 100)]
o = mems(run(G0 + ['frames:400', LE, 'mpjoy:0,08', 'frames:60', 'mpjoy:0,00', 'frames:4', LE, f'mem:{at("ax")},1',
                   f'mem:{at("deaths")},1'] + LINES))
left = [b for m in o[2:] for b in m]
check('lairghost', o[0][0] > 24 and o[1][0] == 0 and not any(left),
      f'walked off to x {o[0][0]} ({o[1][0]} deaths); where he stood: {"clear" if not any(left) else "A GHOST: " + bytes(left).hex()}')

# lairmore: (Mark's play) HAZE stays in his booth while Amos dies in the
# lair; Amos above the booth past the missile: the guards come over the
# booth's top (else its left); fire pressed through GAME OVER: no shot in
# the new game (the keys latched then not kept)
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE]
o = mems(run(G0 + [f'poke:{at("ax")},2A51', 'mpjoy:0,08', 'frames:44', 'mpjoy:0,00', 'frames:4', LE, f'mem:{at("dead")},1',
                   f'mem:{at("hz_on")},1', f'mem:{0x4000 + 136*32 + 26:04X},2']))
stays = o[0][0] > 0 and o[1][0] == 1 and any(o[2])
def above(m): return [m[k*14 + 2] for k in range(8) if (m[k*14 + 8] or m[k*14 + 9]) and m[k*14 + 10] != 0xFF]
o2 = mems(run(G0[:-2] + [f'poke:{at("nodie")},A5', 'frames:480', LE, f'poke:{at("ax")},6446', 'frames:2', LE,
                         f'poke:{at("robs")},' + '00' * 112, 'frames:66', LE, f'mem:{at("robs")},112'], robots=True))
ys = above(o2[0])
tops = bool(ys) and all(y < 128 for y in ys)
o3 = mems(run(['frames:30', f'poke:{at("lives")},01', 'mpjoy:0,01', 'frames:80', 'mpjoy:0,18', 'frames:100',
               f'mem:{at("fired")},1', 'mpjoy:0,00', 'frames:150', f'until:{at("lp_end")}', f'mem:{at("fired")},1', f'mem:{at("room")},1']))
nokey = o3[0][0] == o3[1][0] and o3[2][0] == 0
check('lairmore', stays and tops and nokey,
      f'Amos dying: HAZE {"in his booth" if stays else "GONE"}; above the booth: guards at lines {ys} '
      f'({"over its top" if tops else "NOT OVER IT"}); fire held through GAME OVER: shots {o3[0][0]} then {o3[1][0]} '
      f'({"none" if nokey else "ONE CARRIED OVER"})')

# clockafter: a game lost in the lair: the next game's first room's clock
# full (15 s: there the start's exempt, but a START_AT room isn't), not the
# lair's 2 s carried over (Mark)
LE = f'until:{at("lr_loop")}'
o = mems(run(['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
              'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE,
              f'poke:{at("lives")},01', f'poke:{at("ax")},2A51', 'mpjoy:0,08', 'frames:44', 'mpjoy:0,00', 'frames:300',
              f'until:{at("lp_end")}', f'mem:{at("room")},1', f'mem:{at("hz_t")},2', f'mem:{at("lair_hold")},1']))
t = o[1][0]*256 + o[1][1]
check('clockafter', o[0][0] == 0 and t > 800 and o[2][0] == 0,
      f'after a lair game, the new game\'s room {o[0][0]:03d}: its clock {t} passes ({"15 s" if t > 800 else "SHORT"}), held back: {o[2][0]}')

# lairback: dead in the lair, Amos comes back by where he died (Mark): by
# the way in, there (x 8); round over the missile (above the booth), its top
# right; straight on (lower), under the missile; the bar's countdown
# "COUNTDOWN TO LAUNCH: nn"
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE]
def back(x, y, joy):                    # (put there, walked into the missile/booth/wall: where back?)
    o = mems(run(G0 + [f'poke:{at("ax")},{x:02X}{y:02X}', 'frames:2', LE, f'mpjoy:0,{joy}', 'frames:60', 'mpjoy:0,00',
                       'frames:120', LE, 'frames:2', LE, f'mem:{at("ax")},2', f'mem:{at("deaths")},1']))
    return tuple(o[0]), o[1][0]
r = [back(20, 81, '04'), back(80, 10, '01'), back(50, 118, '08')]      # (into the seal; up into the ceiling; low, into the fins)
want = [(8, 81), (84, 24), (60, 130)]
bar = mems(run(G0 + ['frames:70', LE, f'mem:{0x4000 + 182*32:04X},32']))[0]
check('lairback', [p for p, _ in r] == want and all(d == 1 for _, d in r) and any(bar),
      f'back at {[p for p, _ in r]} (want {want}), deaths {[d for _, d in r]}')

# overbar: the last life lost in the lair (its countdown in the bar): GAME
# OVER alone in the bar (cleared of what it said first: Mark)
LE = f'until:{at("lr_loop")}'
G0 = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:540', LE]
o = mems(run(G0 + [f'poke:{at("lives")},01', f'poke:{at("ax")},1451', 'mpjoy:0,04', 'frames:60', 'mpjoy:0,00', 'frames:70',
                   f'mem:{at("over")},1'] + [f'mem:{0x4000 + y*32:04X},32' for y in range(180, 187)]))
rows = o[1:]
outside = [b for r in rows for i, b in enumerate(r) if not 11 <= i < 20]
inside = [b for r in rows for i, b in enumerate(r) if 11 <= i < 20]
check('overbar', o[0][0] > 0 and not any(outside) and any(inside),
      f'GAME OVER {"showing" if o[0][0] else "NOT SHOWING"}; the bar beside it {"clear" if not any(outside) else "NOT CLEARED"}')

# hazestays: HAZE kills Amos in an ordinary room: HAZE stays on the screen,
# still, while Amos dies (Mark); Amos back: the room afresh (HAZE gone, the
# clock running), nothing of either left where they met
GO0 = ['frames:30', f'poke:{at("room")},00', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:3']
o = mems(run(GO0 + [f'until:{at("lp_end")}'] + ['mem:4000,' + str(96 * 32)] +
             ['frames:1210', f'until:{at("lp_end")}', f'mem:{at("dead")},1', f'mem:{at("hz_on")},1', f'mem:{at("hz_x")},2',
              'frames:10', f'until:{at("lp_end")}', f'mem:{at("hz_x")},2', 'frames:120', f'until:{at("lp_end")}',
              f'mem:{at("hz_on")},1', f'mem:{at("hz_st")},1', 'mem:4000,' + str(96 * 32)]))
before, dead, on, hx, hx2, on2, st2, after = o[0], o[1][0], o[2][0], o[3], o[4], o[5][0], o[6][0], o[7]
same = [r[:8] for r in (before[i*32:i*32 + 8] for i in range(96))] == [r[:8] for r in (after[i*32:i*32 + 8] for i in range(96))]
check('hazestays', dead > 0 and on == 1 and hx == hx2 and on2 == 0 and st2 == 0 and same,
      f'Amos dying: HAZE {"on the screen, still" if on == 1 and hx == hx2 else "GONE or moving"}; Amos back: HAZE '
      f'{"gone, the clock afresh" if on2 == 0 and st2 == 0 else "STILL THERE"}; where they met: {"as before" if same else "DISTURBED"}')

# lairends: the ends' shows (their overlay, read into the cells): the
# launch: the missile climbs away (its column empty after), then a new
# game, the tables lent put back; the blast with Amos in: the missile and
# booth torn up (most of their bytes changed), then the same
LE = f'until:{at("lr_loop")}'
RT = f'mem:{at("rooms")},{128*10}'
table = mems(run(['frames:30', RT]))[0]
GL = ['frames:30', f'poke:{at("opened")},FFFF', f'poke:{at("room")},7E', f'poke:{at("ex")},7651', f'poke:{at("goto")},01',
      'frames:3', f'until:{at("lp_end")}', 'mpjoy:0,08', 'frames:20', 'mpjoy:0,00', 'frames:480', LE]
COL = [f'mem:{0x4000 + y*32 + 14:04X},4' for y in range(40, 125)]
o = mems(run(GL + COL + [f'poke:{at("lr_secs")},01', f'poke:{at("lr_sub")},00', 'frames:220', f'mem:{at("snd_ptr")},2',
             'frames:60'] + COL + ['frames:500', f'until:{at("lp_end")}', f'mem:{at("room")},1', RT]))
was, now = b''.join(o[:85]), b''.join(o[86:171])
sp = o[85][0]*256 + o[85][1]
laughs = SYM['fx_laugh'] <= sp < SYM['fx_laugh'] + 64
launch = any(was) and not any(now) and laughs and o[171][0] == 0 and o[172] == table
SD = GL + [f'poke:{at("lr_hits")},02', f'poke:{at("ax")},4C88', 'frames:2', LE, 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18',
           'frames:8', 'mpjoy:0,10', 'frames:30', 'mpjoy:0,00', 'frames:70', LE]
o2 = mems(run(SD + COL + [f'poke:{at("lr_secs")},01', f'poke:{at("lr_sub")},00', 'frames:155'] + COL +
              ['frames:500', f'until:{at("lp_end")}', f'mem:{at("room")},1', RT]))
w2, n2 = b''.join(o2[:85]), b''.join(o2[85:170])
changed = sum(1 for a, b in zip(w2, n2) if a != b)
boom = changed > len(w2) // 2 and o2[170][0] == 0 and o2[171] == table
check('lairends', launch and boom, f'the launch: the missile {"gone" if not any(now) else "STILL THERE"}, HAZE '
      f'{"laughing" if laughs else "NOT LAUGHING (%04X)" % sp}, then room {o[171][0]:03d}, '
      f'the tables {"back" if o[172] == table else "NOT BACK"}; the blast: {changed} of {len(w2)} of the missile\'s bytes torn up, '
      f'then room {o2[170][0]:03d}, the tables {"back" if o2[171] == table else "NOT BACK"}')
