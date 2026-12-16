# proj-amos: AMOS, a room-by-room action game for the MC-10.
#
#   make check      the world's rules, and random key placements solved
#   make map        build/world.png: the four areas as a player's map

MAPS := $(wildcard maps/*.map) maps/links.txt

check: tools/maps.py $(MAPS)
	nice -n 19 python3 tools/maps.py check 5000

map: build/world.png
build/world.png: tools/maps.py $(MAPS) | build
	python3 tools/maps.py png $@

build:
	mkdir -p build

clean:
	rm -rf build

.PHONY: check map clean
