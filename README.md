# AMOS: The Case of Dr. Hayes

A room-by-room action game for the TRS-80 MC-10. Amos works his way
through 128 rooms in four areas, past the baddies of Dr. Eggbert Hayes
(HAZE), finding the keys that open the way to the end.

Version 1.0, released December 27, 2026. Built on the
[MC-10 game engine](https://github.com/phiber1/mc10-game-engine)
(its `engine/` submodule).

## The world

`maps/a.map` .. `maps/d.map` are the four areas (32 rooms each) and
`maps/links.txt` the links between them; `tools/maps.py` reads them,
checks the rules, proves that random key placements can always be
finished, and draws a player's map of them.

```
make check      # the rules, and 5000 random games solved
make map        # build/world.png: the four areas drawn
```

## Running it

For an MC-10 with the 8K internal mod and the MCX32-SD. The ready-made
files are in `release/`, with the one-pager (`amos.pdf`) and the world's
map (`map.png`, for a player who is truly stuck): copy the `.BIN`, `.OVL`,
`.MUS` and `.MU2` files to the SD card and type `RUNM"AMOS"`.

To build them yourself: `make` builds everything in `build/`; copy these to the SD card under these names:

| Build | On the card | What it is |
|---|---|---|
| `title.bin` | `AMOS.BIN` | the title (run it: `RUNM"AMOS"`) |
| `amos.bin` | `AMOSGAME.BIN` | the game, loaded from the title |
| `amos.ovl` | `AMOS.OVL` | parts of the game it reads as it needs them |
| `amos.mus` | `AMOS.MUS` | the victory's closing music |
| `amoshi.mus`, `amoshi.mu2` | `AMOSHI.MUS`, `AMOSHI.MU2` | the title's music, high |
| `amoslo.mus`, `amoslo.mu2` | `AMOSLO.MUS`, `AMOSLO.MU2` | the title's music, low |

The game keeps its best score on the card in `AMOS.HI` (made the first
time). `make run` plays it all in the VMC10 emulator.

At power-on a color check shows a block that should be orange: an NTSC
MC-10 can start with its artifact colors either way round. If the block
is blue, press C (it turns orange), then any other key. Any key on the
title starts the game.

## License

Public domain (the Unlicense): see `LICENSE`.
