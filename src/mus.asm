; mus.asm: AMOS.MUS, the victory's closing music.  Its own program, read
; over the game's code by the victory's overlay once the game is done
; (AMOS.BIN is loaded afresh after it): the sine player and the last 16
; notes of the title's first piece, then the quiet.  Entered with the
; interrupts off (the game's tick went with its code); left so.

#include "layout.inc"
#include "mus_syms.inc"                 /* the game's start (vdg_shadow: layout.inc's, the same) */
MUS_AT          equ     start           ; (over the game's code, from its start)

MUS_QUIET       equ     76              ; the quiet after it: FRC's turns (5.6 s)

                org     MUS_AT
mus:            ldaa    TCSR            ; (no tick: its interrupt off)
                anda    #~TCSR_EOCI
                staa    TCSR
                ldx     #tune_close
                jsr     sdm_play
                sei                     ; (frame_init's here a no-op: still off)
                ldaa    #MUS_QUIET      ; quiet: FRC's turns counted
                staa    mus_n
                ldaa    FRC
-               ldab    FRC             ; (a turn: its top bit back to 0)
                bmi     +
                tsta
                bpl     +
                dec     mus_n
                beq     ++
+               tba
                bra     -
+               rts
mus_n:          fcb     0
snd_stop:       rts                     ; (sdm_play's calls: no sound effects
frame_init:     rts                     ; ... here, no tick)
#include "sdmusic.asm"
#include "close_tun.inc"
mus_end:
