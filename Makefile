# proj-amos: AMOS, an adventure in HAZE's lava tubes, for the MC-10 with
# the 8K internal mod and the MCX32-SD, built on mc10-game-engine (the
# engine/ git submodule: `git submodule update --init` after cloning).
#
#   make                 build/amos.bin, build/amos.ovl (its overlays) and
#                        build/amos.mus (the victory's closing music):
#                        AMOS.BIN, AMOS.OVL, AMOS.MUS on the MCX32-SD's
#                        card; RUNM"AMOS" (it writes AMOS.HI: the best)
#   make run             run it in the emulator (an SD folder: build/sd)
#   make check           the world's rules and rooms (when changed), and the
#                        game run headless, its checks side by side (needs
#                        the VMC10 for Linux emulator)
#   make check ONLY="robots rshot"   those checks alone
#   make map             build/world.png, the four areas' maps
#   make DEBUG=0         release build: no debug-port writes
#   make run CPPDEFS="-DSTART_AT=126"   every game started in room 126,
#                        its gates open, its object taken (testing the end)
#   make run CPPDEFS="-DSLIT_SPD=7"   the challenges' slits faster (quarter-
#                        lines a frame; 6 normal); -DSLIT_H=n their height,
#                        -DCW_COOL=n the knock-back (frames)
#   make run CPPDEFS="-DLAUNCH_S=20"  the lair's launch countdown (seconds,
#                        30 normal); -DSD_S=n the self-destruct's (10);
#                        -DGUARD_T=n a fallen guard's return (frames, 60)
#                        (several at once: CPPDEFS="-DSTART_AT=126 -DLAUNCH_S=20")

ENGINE  ?= engine
VMC10   ?= $(HOME)/vmc10-linux
EMU     ?= $(VMC10)/vmc10
DEBUG   ?= 1
CPPDEFS ?=
CC      ?= cc
CFLAGS  ?= -O2 -Wall -Wextra -std=c11
NICE    := nice -n 19

LOAD     := 6000
SEGMENTS := 0400-1FFF 6000-ADFF
CPPFLAGS := -E -P -w -x assembler-with-cpp -I$(ENGINE)/engine -Ibuild -Isrc \
            -DDEBUG=$(DEBUG)
ENGSRC   := $(wildcard $(ENGINE)/engine/*.asm $(ENGINE)/engine/*.inc)
SD       := build/sd

all: build/amos.bin build/amos.mus $(TITLEFILES)

build:
	mkdir -p build

build/p2decb: $(ENGINE)/tools/p2decb.c | build
	$(CC) $(CFLAGS) -o $@ $<
build/spritec: $(ENGINE)/tools/spritec.c | build
	$(CC) $(CFLAGS) -o $@ $<
build/%_spr.inc: sprites/%.spr build/spritec
	build/spritec $< > $@
# Amos: pre-shifted for the game's own drawing (tools/art.py)
build/amos_art.inc: sprites/amos.spr tools/art.py | build
	python3 tools/art.py $< $@
build/shots_art.inc: sprites/shots.spr tools/art.py | build
	python3 tools/art.py shots $< $@
build/lair_art.inc: sprites/lair.spr tools/art.py | build
	python3 tools/art.py lair $< $@
build/haze_art.inc: sprites/haze.spr tools/art.py | build
	python3 tools/art.py haze $< $@
build/objects_art.inc: sprites/objects.spr sprites/amos.spr tools/art.py tools/maps.py | build
	python3 tools/art.py objects sprites/objects.spr sprites/amos.spr $@

# the world: rooms, segments, the masks a cell is drawn with, rock
build/variants.inc build/world_a.inc build/world_b.inc: build/world.inc
build/world.inc: tools/world.py tools/rooms.py tools/maps.py $(wildcard maps/*) $(wildcard rooms/*.txt) | build
	python3 tools/world.py inc $@

# cpp handles #include/#define, then ASL assembles and p2decb makes the
# DECB binary, every byte checked to lie in the low or main segment
# (build/flags-DEBUG-...: a build with other flags or CPPDEFS assembles
# again; e.g. make run CPPDEFS="-DSLIT_SPD=6 -DSLIT_H=8": the challenges'
# slits at 1.5 lines a frame)
FLAGS := build/flags-$(DEBUG)-$(shell echo '$(CPPDEFS)' | md5sum | cut -c1-8)
$(FLAGS): | build
	rm -f build/flags-*
	touch $@
build/amos.s: src/amos.asm $(wildcard src/*.asm) build/world.inc build/variants.inc build/world_a.inc build/world_b.inc build/amos_art.inc build/shots_art.inc build/objects_art.inc build/haze_art.inc build/lair_art.inc build/robots_spr.inc $(ENGSRC) $(FLAGS) | build
	$(CC) $(CPPFLAGS) $(CPPDEFS) $< -o $@
build/amos.p: build/amos.s
	cd build && asl -q -L -U amos.s
build/amos.bin: build/amos.p build/p2decb
	build/p2decb $< $@ $(LOAD) -o build/amos.ovl C000-FFFF $(SEGMENTS)

# AMOS.MUS: the victory's closing music, its own program (src/mus.asm),
# read over the game's code when it's done; the game's symbols it shares
# from its listing (tools/syms.py); the tune by the engine's sine tools
build/sdopt: $(ENGINE)/tools/sdopt.c | build
	$(CC) $(CFLAGS) -D_DEFAULT_SOURCE -o $@ $< -lm
build/%_tun.inc: tunes/%.tun $(ENGINE)/tools/sdmusic.py $(ENGINE)/engine/sdmusic.asm build/sdopt
	python3 $(ENGINE)/tools/sdmusic.py build/sdopt $< tune_$* > $@
build/mus_syms.inc: build/amos.p tools/syms.py
	python3 tools/syms.py build/amos.lst start > $@
build/mus.s: src/mus.asm build/mus_syms.inc build/close_tun.inc $(ENGSRC) | build
	$(CC) $(CPPFLAGS) $< -o $@
build/mus.p: build/mus.s
	cd build && asl -q -L -U mus.s
build/amos.mus: build/mus.p build/p2decb
	build/p2decb $< build/mus.bin 0 -o $@ 6000-AFFF
# the title (src/title.asm): AMOS.BIN on the card, its own program; the
# game, build/amos.bin, is AMOSGAME.BIN there.  Its music, each register
# two files (most of it for $5800, the rest for $0400: src/tmus.asm)
build/title_syms.inc: build/amos.p tools/syms.py
	python3 tools/syms.py build/amos.lst start cs_mag cs_on CS_MAGIC > $@
build/title_art.inc: tools/tart.py tools/art.py tools/maps.py $(wildcard sprites/*.spr) | build
	python3 tools/tart.py $@
build/title.s: src/title.asm src/tmus_areas.inc build/title_syms.inc build/title_art.inc $(ENGSRC) | build
	$(CC) $(CPPFLAGS) $< -o $@
build/title.p: build/title.s
	cd build && asl -q -L -U title.s
build/title.bin: build/title.p build/p2decb
	build/p2decb $< $@ $(shell python3 tools/syms.py build/title.lst tt_go 2>/dev/null | awk '{print substr($$3,2)}' || echo 1540) 1540-1FFF
MUS_SPLIT = $(shell echo $$((0xAF80-0x5800-4)))
build/title_%_tun.inc: tunes/title_%.tun $(ENGINE)/tools/sdmusic.py build/sdopt
	python3 $(ENGINE)/tools/sdmusic.py build/sdopt $< tune_$* --split=$(MUS_SPLIT) > $@
build/tmus_%.s: src/tmus.asm src/tmus_areas.inc build/title_%_tun.inc | build
	$(CC) $(CPPFLAGS) -DTUNE_A=tune_$* -DTUNE_B=tune_$*_b '-DTINC="title_$*_tun.inc"' $< -o $@
build/tmus_%.p: build/tmus_%.s
	cd build && asl -q -L -U tmus_$*.s
build/amos%.mus build/amos%.mu2 &: build/tmus_%.p build/p2decb
	build/p2decb $< build/tmus_$*.bin 0 -o build/amos$*.mus 5800-AF7F >/dev/null
	build/p2decb $< build/tmus_$*.bin 0 -o build/amos$*.mu2 0400-15FF >/dev/null
TITLEFILES := build/title.bin build/amoshi.mus build/amoshi.mu2 build/amoslo.mus build/amoslo.mu2
GAMEFILES := build/amos.bin build/amos.mus $(TITLEFILES)

run: $(GAMEFILES)
	mkdir -p $(SD)
	cp build/title.bin $(SD)/AMOS.BIN
	cp build/amos.bin $(SD)/AMOSGAME.BIN
	cp build/amos.ovl $(SD)/AMOS.OVL
	cp build/amos.mus $(SD)/AMOS.MUS
	for r in hi lo; do cp build/amos$$r.mus $(SD)/AMOS`echo $$r | tr a-z A-Z`.MUS; cp build/amos$$r.mu2 $(SD)/AMOS`echo $$r | tr a-z A-Z`.MU2; done
	$(EMU) --mcx32sd --8k --sd $(SD) --type 'LOADM"AMOS"\nEXEC\n'

# check: the world's proofs (only when what they prove has changed: a
# stamp each), then the game's checks side by side (AMOS_JOBS at a time,
# 8; ONLY="robots rshot" for those alone)
WORLD_IN := tools/world.py tools/rooms.py tools/maps.py $(wildcard maps/*) $(wildcard rooms/*.txt)
# soak: long random plays checked for what can't happen (tests/soak.py):
# make soak SEEDS=64 FRAMES=60000
SEEDS  ?= 8
FRAMES ?= 20000
soak: $(GAMEFILES)
	$(NICE) python3 tests/soak.py $(SEEDS) $(FRAMES)

# play: every placement's game played through, first key to the lair
# (tests/play.py: some minutes)
play: $(GAMEFILES)
	$(NICE) python3 tests/play.py --all

check: $(GAMEFILES) build/maps.ok build/rooms.ok build/world.ok
	$(NICE) python3 tests/check.py $(ONLY)

build/maps.ok: tools/maps.py $(wildcard maps/*) | build
	$(NICE) python3 tools/maps.py check
	touch $@
build/rooms.ok: tools/rooms.py tools/maps.py $(wildcard maps/*) $(wildcard rooms/*.txt) | build
	$(NICE) python3 tools/rooms.py check
	touch $@
build/world.ok: $(WORLD_IN) | build
	$(NICE) python3 tools/world.py check
	touch $@

map:
	python3 tools/maps.py png build/world.png

# docs: the one-pager (docs/onepager.html) to docs/amos.pdf with headless
# Chromium (the pictures in docs/img come from tools/shots.py: make shots)
CHROME  ?= chromium
docs: docs/amos.pdf
docs/amos.pdf: docs/onepager.html $(wildcard docs/img/*.png) | build
	$(CHROME) --headless --disable-gpu --no-pdf-header-footer \
	    --user-data-dir=$(abspath build/chrome) --print-to-pdf=$@ $<
shots: $(GAMEFILES)
	VMC10=$(VMC10) $(NICE) python3 tools/shots.py

# release: a DEBUG=0 build of every file the card needs, under its card
# name, the one-pager and the world's map (map.png), in release/ (kept in the repository); then the
# debug build back in build/
release: docs/amos.pdf
	$(MAKE) --no-print-directory DEBUG=0 all
	rm -rf release
	mkdir -p release
	cp build/title.bin release/AMOS.BIN
	cp build/amos.bin release/AMOSGAME.BIN
	cp build/amos.ovl release/AMOS.OVL
	cp build/amos.mus release/AMOS.MUS
	for r in hi lo; do cp build/amos$$r.mus release/AMOS`echo $$r | tr a-z A-Z`.MUS; cp build/amos$$r.mu2 release/AMOS`echo $$r | tr a-z A-Z`.MU2; done
	cp docs/amos.pdf release/amos.pdf
	python3 tools/maps.py png release/map.png
	$(MAKE) --no-print-directory all
run-release:
	rm -rf build/sd-release
	mkdir -p build/sd-release
	cp release/*.BIN release/*.OVL release/*.MUS release/*.MU2 build/sd-release/
	$(EMU) --mcx32sd --8k --sd build/sd-release --type 'RUNM"AMOS"\n'

clean:
	rm -rf build

.PHONY: play soak all run check map clean docs shots release run-release
.PRECIOUS: build/amos.s build/amos.p
