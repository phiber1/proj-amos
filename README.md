# AMOS

A room-by-room action game for the TRS-80 MC-10, in progress. Amos works
his way through 128 rooms in four areas, past the baddies of Dr. Eggbert
Hayes (HAZE), finding the keys that open the way to the end.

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

For an MC-10 with the 8K internal mod and the MCX32-SD. `make` builds
`build/amos.bin`, `build/amos.ovl` and `build/amos.mus`: copy them to
the SD card as `AMOS.BIN`, `AMOS.OVL` and `AMOS.MUS` (the game reads
parts of itself from the second as it needs them, and the closing music
from the third), then `RUNM"AMOS"`. The game keeps its best score on the
card in `AMOS.HI` (made the first time). `make run` plays it in the
VMC10 emulator.

At power-on a color check shows a block that should be orange: an NTSC
MC-10 can start with its artifact colors either way round. If the block
is blue, press C (it turns orange), then SPACE to play.

## License

Public domain (the Unlicense): see `LICENSE`.
