#!/usr/bin/env python3
"""shots.py: the one-pager's pictures (docs/img/*.png), taken from the
game itself in the VMC10 headless emulator (make shots).

    VMC10=~/vmc10-linux python3 tools/shots.py

It uses the test build (build/*.bin) and tests/check.py's way of
running it (each run a fresh SD card of its own).

Public domain (Unlicense)."""
import os
import sys

from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
sys.path.insert(0, os.path.join(ROOT, "tests"))
import check                                        # noqa: E402

IMG = os.path.join(ROOT, "docs", "img")
TMP = os.path.join(ROOT, "build", "shots")
FRAME = (32, 24, 288, 216)      # (the 256x192 picture in the 320x240 frame)
at = check.at


def go(room, ex):
    """straight into a room (a fixed seed: the same robots each time)"""
    return ["frames:30", f"until:{at('lp_end')}", f"poke:{at('seed')},1235", f"poke:{at('room')},{room:02X}",
            f"poke:{at('ex')},{ex}", f"poke:{at('goto')},01", "frames:3", f"until:{at('lp_end')}"]


def shot(name, cmds, robots=True, title=False):
    ppm = os.path.join(TMP, name + ".ppm")
    check.run(cmds + ["ppm:" + ppm], robots=robots, title=title)
    im = Image.open(ppm).crop(FRAME)
    im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    im.save(os.path.join(IMG, name + ".png"))
    print(name)


def main():
    os.makedirs(IMG, exist_ok=True)
    os.makedirs(TMP, exist_ok=True)
    nodie = f"poke:{at('nodie')},A5"
    only = sys.argv[1:]
    if only:
        global shot
        real = shot
        shot = lambda n, *a, **k: n in only and real(n, *a, **k)
    shot("title", ["frames:240"], robots=False, title=True)
    shot("cast", ["frames:1700"], robots=False, title=True)
    fire = sum([["mpjoy:0,10", "frames:2", f"mpjoy:0,{d}", "frames:6", "mpjoy:0,10", "frames:4"]
                for d in ("18", "1A", "12")], [])
    shot("fight", go(1, "3C4E") + [nodie, "frames:90"] + fire + ["mpjoy:0,10", "frames:2", "mpjoy:0,1A", "frames:5"])
    shot("challenge", go(0x11, "1051") + ["frames:90"])
    shot("haze", go(100, "0251") + [nodie, f"poke:{at('hz_st')},010001", "frames:100", f"until:{at('lp_end')}"])
    print("pictures in docs/img")


if __name__ == "__main__":
    main()
