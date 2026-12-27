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
  haze     the room's clock run out standing in the start: the alarm, then
           HAZE in the top-left corner, after Amos, kills him (the room
           back, the clock afresh, nothing he passed over disturbed); his
           corners in an L hall and a vertical one; a shot stuns him
  qalarm   a question mark with HAZE's alarm: its jingle, the room's
           clock cut to 2 s, then the alarm
  exits    every exit of every room walked out of (gates open): into the
           room the map says, alive, just inside its far side
  entries  every exit walked out of at its opening's two edges and middle
           (where Amos fits, both sides): in alive, and alive standing (no
           way in, so no place he's put back after a death, that kills)
  soak     two short random plays (tests/soak.py; make soak for long ones)
  reach    every room from every way in (gates shut, keyholes solid), by
           Amos's whole box on the model's floor: every exit, every grid
           spot an object may be rolled into, every keyhole and challenge
           object in reach; opened, every exit (no unreachable key, ever)
  nolock   every state a player can come to in each placement, by any
           order of choices: the lair still reachable from each (no bad
           choice locks anyone out); keys held within the bar
  alarmcut HAZE's alarm sounding as Amos leaves: cut off (a jingle isn't)
  lair     room 127 entered through 126's gate: its escape sealed east;
           walking into the seal kills (electrified, as its walls)
  lairopen the lair's 2 s out: its overlay over the rooms' table, HAZE to
           his booth, the lights up; the missile deadly; GAME OVER there:
           the table put back as it was, a new game in 000
  lairfight the lair's fight: three shots into the booth, each a hit (its
           border speckled white, blue, red), the third the self-destruct's
           start; the launch's countdown run out: GAME OVER, its message
  lairend  the booth's third hit: the self-destruct, the east open; out by
           the east: won (dark; the words, big Amos; then AMOS.MUS's music
           and AMOS.BIN afresh: a new game, the tables as they were);
           caught inside: the detonation, GAME OVER
  lairhold the lair before its lights are up: Amos no further in than the
           first inner corner's wall; sealed in behind him and walking away
           from the seal: alive; lit: free
  lairguards the lair's fight: six guards, two of each kind; all gone at
           once: none at once (a second's wait each), all six by 2.5 s
  lairseal in the lair, Amos moved clear of the seal (and back there after a
           death, at x 8); the seal's pixels whole
  lairghost Amos in the doorway as the lair starts: moved clear of the
           seal; walking off later, nothing of him left where he stood
  lairmore HAZE stays in his booth while Amos dies there; Amos above the
           booth past the missile: guards over its top; fire held through
           GAME OVER: no shot in the new game
  clockafter a game lost in the lair: the new game's clock full (15 s),
           not the lair's 2 s carried over
  lairback dead in the lair, Amos back by where he died: by the way in,
           there; round over the missile, its top right; straight on,
           under it
  overbar  the last life lost in the lair: GAME OVER alone in the bar
  hazestays HAZE kills Amos in an ordinary room: HAZE stays, still, while he
           dies; Amos back: the room afresh, nothing left where they met
  lairends the lair's ends shown (their overlay, in the cells): the launch
           (the missile gone up, HAZE laughing), the blast (the missile,
           booth torn up), each then a new game, the tables put back
  contact  a shot at a wall: its last frame drawn touching it (its tip
           on the line next to the wall's)
  lairquick the self-destruct on: Amos quick-stepping out; killed then,
           back quick-stepping still
  lairlives into the lair with fewer than seven lives: seven (six in
           reserve, shown); with more: as many as he had
  lairsolve Mark's solution played with the guards on: round to the spot
           over the missile's tip, the booth hit three times from there,
           quick-step out by the east fighting through; the victory
  colorcheck the power-on's color check: the block orange's, C swaps it,
           SPACE starts the game, its colors swapped
  colorswap the colors swapped on a machine whose colors are the other
           way round: every scene as the game is on one that isn't
  title    the title program: the music, its screens flipped at bar 16's
           rest, a key: the game from the card
  titlecheck the title's color check: C swaps, the game swapped, not asked
           again
  totitle  a game over: 20 s quiet, then the title; the victory: the title
  hifile   the best score in AMOS.HI on the card: read at the start (a
           bad one ignored), a new best written when a game ends, a lower
           score leaving it as it was
"""
import tempfile, shutil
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

_segs = []
def segments():
    """the DECB binary's segments, each to a raw file loaded at its address
    (written once, before the checks run side by side)"""
    if _segs:
        return _segs
    b = open(os.path.join(BUILD, 'amos.bin'), 'rb').read()
    i, out = 0, []
    while b[i] == 0:
        n, a = b[i+1]*256 + b[i+2], b[i+3]*256 + b[i+4]
        f = os.path.join(BUILD, f'seg_{a:04X}.raw')
        open(f, 'wb').write(b[i+5:i+5+n])
        out.append(f'load:{f},{a:04X}')
        i += 5 + n
    _segs.extend(out)
    return out
segments()
CARD = {'AMOS.OVL': 'amos.ovl', 'AMOS.MUS': 'amos.mus', 'AMOS.BIN': 'title.bin', 'AMOSGAME.BIN': 'amos.bin',
        'AMOSHI.MUS': 'amoshi.mus', 'AMOSHI.MU2': 'amoshi.mu2', 'AMOSLO.MUS': 'amoslo.mus', 'AMOSLO.MU2': 'amoslo.mu2'}

def sd_card(hi=None):
    """a fresh SD card (a folder of its own: the game writes AMOS.HI, and
    the checks run side by side): the game's files, AMOS.HI if given"""
    d = tempfile.mkdtemp(prefix='sd_', dir=BUILD)
    for name, f in CARD.items():
        os.symlink(os.path.abspath(os.path.join(BUILD, f)), os.path.join(d, name))
    if hi is not None:
        open(os.path.join(d, 'AMOS.HI'), 'wb').write(hi)
    return d

_tsegs = []
def title_segments():
    """the title's segments (build/title.bin), to load"""
    if not _tsegs:
        b = open(os.path.join(BUILD, 'title.bin'), 'rb').read()
        i = 0
        while b[i] == 0:
            n, a = b[i+1]*256 + b[i+2], b[i+3]*256 + b[i+4]
            f = os.path.join(BUILD, f'tseg_{a:04X}.raw')
            open(f, 'wb').write(b[i+5:i+5+n])
            _tsegs.append(f'load:{f},{a:04X}')
            i += 5 + n
    return _tsegs

def run(cmds, robots=False, sd=None, swap=None, ask=False, title=False, notitle=True):
    """the game from its start, then cmds (robots off unless asked for: the
    room checks see the rooms alone); sd: a card from sd_card (kept, to be
    read after), else a fresh one, thrown away.  The power-on's color check
    answered already (as after a victory's reload): swap=1 the colors the
    other way round (swap='phase': the machine's colors the other way too);
    ask=True: the check shown"""
    card = sd or sd_card()
    colors = [] if ask else [f'poke:{SYM["cs_mag"]:04X},A55A{1 if swap else 0:02X}']
    if notitle:                                     # (no title: a game over, the victory, a new game at once)
        colors.append(f'poke:{SYM["notitle"]:04X},A5')
    phase = ['artphase:1'] if swap == 'phase' else []
    pre = [HEADLESS, os.path.join(ROMS, 'MC10.BIN'), 'mcx32sd:' + os.path.join(ROMS, 'mcx32sd_flash.bin'),
           '8k', 'sd:' + card, 'frames:200'] + (title_segments() + colors + phase + [f'pc:{SYM["TT_BASE"]:04X}'] if title else
          segments() + colors + phase + [f'pc:{SYM["start"]:04X}']) + \
          ([] if robots else [f'poke:{SYM["norobots"]:04X},A5'])
    try:
        return subprocess.run(pre + cmds, capture_output=True, text=True, timeout=3000).stdout
    finally:
        if sd is None:
            shutil.rmtree(card, ignore_errors=True)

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
# ---------------------------------------------------------------- shared
# (the helpers and room ways more than one check uses)
def unfig(scr, ax, ay):
    """the screen without Amos: his box and its halo (2 pixels) cleared"""
    b = bytearray(scr)
    for y in range(max(0, ay - 2), min(PLAY, ay + 14)):
        for x in range(max(0, ax - 2) // 4, min(127, ax + 9) // 4 + 1):
            b[y*32 + x] = 0
    return bytes(b)
start = W.find('S')
SH = f'mem:{at("shots")},10'                # (Amos's two: 5 bytes each)
def chal_try(sl):
    o = mems(run(['frames:60', f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40',
                  f'until:{at("lp_end")}', f'poke:{at("slit_y")},{sl:02X}', 'mpjoy:0,10', 'frames:2', 'mpjoy:0,18',
                  'frames:20', f'mem:{at("chal_on")},1']))
    return o[0][0] == 0
CH = f'mem:{at("chal_on")},2'
go = ['frames:60', f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40',
      f'until:{at("lp_end")}']
OSG = 14
def live(m): return [(m[k*OSG], m[k*OSG + 2]) for k in range(8) if (m[k*OSG + 8] or m[k*OSG + 9]) and m[k*OSG + 10] != 0xFF]
RBG = f'mem:{at("robs")},{8*OSG}'
thug = SYM["thug0_dsc"]
GO17 = ['frames:60', f'poke:{at("room")},11', f'poke:{at("ex")},1051', f'poke:{at("goto")},01', 'frames:40',
        f'until:{at("lp_end")}']
OS = 14
RB = f'mem:{at("robs")},{8*OS}'
GO1 = ['frames:30', f'poke:{at("room")},01', f'poke:{at("ex")},3C4E', f'poke:{at("goto")},01', 'frames:40',
       f'until:{at("lp_end")}']
def robots_of(m):
    return [(m[i*OS], m[i*OS + 2], m[i*OS + 8]*256 + m[i*OS + 9]) for i in range(8)
            if (m[i*OS + 8] or m[i*OS + 9]) and m[i*OS + 10] != 0xFF]      # (not one shot, scrambled)
a0 = at("robs")
a43 = f'{SYM["objs"] + 43:04X}'
_slit = []
def slit_ok():
    """the slit's place when fired that lets a shot through room 017's
    walls: found by trying them (once: several runs)"""
    if not _slit:
        _slit.append(next((sl for sl in range(60, 100) if chal_try(sl)), 0))
    return _slit[0]


# (Amos's reach on a room's model: the reach check, the play-through)
from collections import deque
AXM, AYM = 128 - 8, PLAY - 12
def fits(p, blocks):
    """fit[y][x]: Amos's box at (x, y) all floor, none of it on a block
    (x0, y0, x1, y1: pixels, inclusive)"""
    free = [[((p[y*32 + x//4] >> (6 - 2*(x % 4))) & 3) == 0 for x in range(128)] for y in range(PLAY)]
    for x0, y0, x1, y1 in blocks:
        for y in range(max(0, y0), min(PLAY, y1 + 1)):
            for x in range(max(0, x0), min(128, x1 + 1)):
                free[y][x] = False
    run = [[0]*129 for _ in range(PLAY)]          # (free pixels from x rightward)
    for y in range(PLAY):
        for x in range(127, -1, -1):
            run[y][x] = run[y][x + 1] + 1 if free[y][x] else 0
    h = [[run[y][x] >= 8 for x in range(AXM + 1)] for y in range(PLAY)]
    return [[all(h[y + j][x] for j in range(12)) for x in range(AXM + 1)] for y in range(AYM + 1)]
def flood(fit, starts):
    seen = [[False]*(AXM + 1) for _ in range(AYM + 1)]
    q = deque()
    for x, y in starts:
        if fit[y][x] and not seen[y][x]:
            seen[y][x] = True
            q.append((x, y))
    while q:
        x, y = q.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx <= AXM and 0 <= ny <= AYM and fit[ny][nx] and not seen[ny][nx]:
                seen[ny][nx] = True
                q.append((nx, ny))
    return seen
def edge(side):
    return {'W': [(0, y) for y in range(AYM + 1)], 'E': [(AXM, y) for y in range(AYM + 1)],
            'N': [(x, 0) for x in range(AXM + 1)], 'S': [(x, AYM) for x in range(AXM + 1)]}[side]
def obox(c, r):
    return ((c - 1)*4, r*6 - 3, (c - 1)*4 + 7, r*6 - 3 + 11)
def touches(seen, b):
    x0, y0, x1, y1 = b
    return any(seen[y][x] for y in range(max(0, y0 - 11), min(AYM, y1) + 1) for x in range(max(0, x0 - 7), min(AXM, x1) + 1))


# ---------------------------------------------------------------- the runner
def sections():
    """the checks: sections.py split at its "# name:" lines (a part with no
    check of its own joins the next: its comment's second line, say)"""
    text = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'sections.py')).read()
    text = text[text.index('\n# ') + 1:]
    out, held = [], ''
    for part in re.split(r'(?m)^(?=# [a-z0-9]+: )', text):
        if not part.strip():
            continue
        held += part
        if 'check(' in part:
            out.append((re.match(r'# ([a-z0-9]+):', held).group(1), held))
            held = ''
    return out


def run_section(sec):
    name, code = sec
    import contextlib, io
    results.clear()                     # (check()'s list: this section's)
    ns = dict(globals())
    buf = io.StringIO()
    with contextlib.redirect_stdout(buf):
        try:
            exec(compile(code, f'sections.py:{name}', 'exec'), ns)
        except Exception:
            import traceback
            print(f'FAIL {name}: ' + traceback.format_exc().strip().replace('\n', '\n     '))
            results.append(False)
    return buf.getvalue(), list(results)


if __name__ == '__main__':
    import multiprocessing
    secs = sections()
    want = [a for a in sys.argv[1:] if not a.startswith('-')]
    unknown = [w for w in want if w not in [n for n, _ in secs]]
    if unknown:
        sys.exit(f'check: no such check: {" ".join(unknown)} (checks: {" ".join(n for n, _ in secs)})')
    if want:
        secs = [s for s in secs if s[0] in want]
    jobs = int(os.environ.get('AMOS_JOBS', '8'))
    with multiprocessing.get_context('fork').Pool(jobs) as pool:
        outs = pool.map(run_section, secs, chunksize=1)
    allres = []
    for text, res in outs:
        sys.stdout.write(text)
        allres += res
    print(f'{sum(allres)}/{len(allres)} checks passed')
    sys.exit(0 if allres and all(allres) else 1)
