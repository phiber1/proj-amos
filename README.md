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
`build/amos.bin` and `build/amos.ovl`: copy both to the SD card as
`AMOS.BIN` and `AMOS.OVL` (the game reads parts of itself from the
second as it needs them), then `RUNM"AMOS"`. `make run` plays it in the
VMC10 emulator.

## License

Public domain (the Unlicense): see `LICENSE`.
