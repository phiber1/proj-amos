; tmus.asm: a register of the title's music (assembled once for each:
; -DTUNE_A, -DTUNE_B its two lists' labels, -DTINC its data), placed where
; the title (src/title.asm) reads it: most at $5800, the rest at $0400.
; At the start two pointers: its lists, A (bars 1-16) and B (17-24 and A
; from bar 9: the screens flip between them, in bar 16's rest).

#include "layout.inc"
#include "tmus_areas.inc"

SDM_SPLIT       macro                   ; (sdmusic.py --split: the records past
                if      * > MUS_BIG_END ; ... here in the other area)
                error   "the title's music: its big area overflows (lower --split)"
                endif
                org     MUS_LOW
                endm

                org     MUS_BIG
                fdb     TUNE_A, TUNE_B
#include TINC
                if      (* > MUS_LOW_END) && (* < MUS_BIG)
                error   "the title's music: its small area overflows (raise --split)"
                endif
                if      (* > MUS_BIG_END)
                error   "the title's music: its big area overflows, never split"
                endif
