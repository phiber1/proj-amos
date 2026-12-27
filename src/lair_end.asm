; lair_end.asm: the HAZE lair's ends, shown (an overlay, read into the
; room's cells by lair A once an end has come: everything's stopped then,
; nothing moves or touches: the cells are free; the next game builds them
; afresh).  A table of jumps at its start: the launch (HAZE won), the
; detonation (Amos caught in it).  Each its show, then GAME OVER: the
; tables lent put back (lair_end), the game's own loop on.

                jmp     en_launch       ; (OVL_BASE+0: HAZE won: the launch)
                jmp     en_boom         ; (OVL_BASE+3: Amos caught in the blast)

EN_FLAME_Y      equ     MISSILE_Y+MISSILE_H     ; (its flame: under it)
IGNITE_T        equ     60/UPDATE       ; the launch: its ignition's passes,
LIFT_ACC1       equ     7               ; ... its climb: first slow (gain a pass:
LIFT_D1         equ     32              ; ... 1/128 line) for its first lines,
LIFT_ACC        equ     20              ; ... then shooting off (1/16 line),
FL_FLY          equ     20              ; ... its flame's rows climbing (2 more
FL_MAX          equ     24              ; ... flickering); at most (lit, grown)
EYES_T          equ     8               ; ... HAZE's eyes: passes a flash,
LAUGH_T         equ     120/UPDATE      ; ... his laugh's passes,
QUIET_T         equ     60/UPDATE       ; ... the quiet after it
HOLD_T          equ     120/UPDATE      ; either: the pause before GAME OVER
BOOM_F          equ     300             ; the detonation: its frames (5 s),
DEBRIS_N        equ     72              ; ... bytes thrown a pass,
FLARES          equ     5               ; ... flares bursting at once,
FL_AGE          equ     8               ; ... a flare's passes growing,
FL_BLOBS        equ     12              ; ... its blobs a pass

; en_pass: a pass's wait (as the game's loop: no catching up), the sound
; stepped
en_pass:        jsr     frame_wait
                ldaa    frame_count
                suba    pass_t
                cmpa    #UPDATE
                bcs     en_pass
                ldaa    frame_count
                staa    pass_t
                jmp     snd_steps
; en_over: the show done: a pause (the screen as it was left, quiet),
; then GAME OVER (the tables put back, the game's loop: a new game after)
en_over:        jsr     snd_stop
                clr     en_t
-               jsr     en_pass
                inc     en_t
                ldaa    en_t
                cmpa    #HOLD_T
                bne     -
                clr     lives
                jsr     dy_over         ; (the bar: GAME OVER, its while)
                jmp     lair_end

; en_launch: HAZE won: everything still, the missile's flame grows (its
; rumble), it climbs, faster and faster, its flame trailing, through the
; ceiling and away (its roar); then HAZE laughs, his eyes flashing; quiet;
; GAME OVER
en_launch:
                jsr     en_cs           ; (the colors the other way: swapped)
                jsr     pl_save         ; (what's under it kept: its flame's)
                ldx     #fx_ignite
                ldaa    #5
                jsr     snd_play
                clr     en_t
el_ign:         jsr     en_pass         ; ignition: the flame, growing, flickering
                ldaa    en_t
                lsra                    ; (its rows: 2 .. 23, as it goes:
                lsra                    ; ... t * 3/8)
                tab
                lsrb
                aba
                adda    #2
                ldab    #EN_FLAME_Y
                jsr     en_flame
                inc     en_t
                ldaa    en_t
                cmpa    #IGNITE_T
                bne     el_ign
                ldx     #fx_lift
                ldaa    #5
                jsr     snd_play
                ldaa    #MISSILE_Y      ; (where it stands: its fins' rows, what's
                staa    en_oy           ; ... under them kept)
                staa    en_y
                jsr     fn_init
                ldd     #MISSILE_Y*256  ; lift-off: its top line (and a fraction),
                std     en_y            ; ... its speed, slow at first
                clr     en_v
                clr     en_ph
el_up:          jsr     en_pass
                ldab    en_v
                tst     en_ph
                bne     el_fast
                addb    #LIFT_ACC1      ; (slow: the speed in 1/128 lines)
                bcc     +
                ldab    #255
+               stab    en_v
                clra
                asld
                bra     el_mv
el_fast:        addb    #LIFT_ACC       ; (shooting off: in 1/16 lines)
                bcs     +
                stab    en_v
+               ldab    en_v
                clra
                asld                    ; (v * 16)
                asld
                asld
                asld
el_mv:          std     tmpx
                ldd     en_y
                subd    tmpx
                std     en_y
                tst     en_ph           ; (a third of the way up: the boost,
                bne     +               ; ... its speed kept, in 1/16 lines;
                cmpa    #MISSILE_Y-LIFT_D1      ; ... its roar)
                bgt     +
                inc     en_ph
                ldaa    en_v            ; (1/128 to 1/16)
                lsra
                lsra
                lsra
                staa    en_v
                ldx     #fx_boost
                ldaa    #5
                jsr     snd_play
+               ldaa    en_y            ; (gone off the top: its bottom and
                cmpa    #-(MISSILE_H+FL_MAX+2)  ; ... flame above line 0: its
                blt     el_gone         ; ... top a signed line)
                jsr     en_missile      ; drawn there, its flame under it, the
                bra     el_up           ; ... lines it left cleared
el_gone:        jsr     en_clrtrail     ; (the last of its trail)
                ldx     #fx_laugh       ; HAZE laughs, his eyes flashing
                ldaa    #5
                jsr     snd_play
                clr     en_t
el_laugh:       jsr     en_pass
                inc     en_t
                ldaa    en_t
                anda    #EYES_T-1
                bne     +
                jsr     en_eyes
+               ldaa    en_t
                cmpa    #LAUGH_T
                bne     el_laugh
                ldaa    en_t            ; (his eyes left as they were: an even
                anda    #EYES_T         ; ... count of flashes)
                beq     +
                jsr     en_eyes
+               clr     en_t
-               jsr     en_pass         ; quiet
                inc     en_t
                ldaa    en_t
                cmpa    #QUIET_T
                bne     -
                jmp     en_over

; en_flame: A rows of flame from line B down, its colors by the pass
; (orange, blue, flickering), in bytes 15-16 (the missile's middle): out
; of the nozzle 4 pixels wide, flaring to 6, then 8, its end rounded to a
; point (its width: the narrower of the two, by its row from the top and
; the rows left)
en_flame:
                staa    cnt
                clr     ef_i
ef_up:          cmpb    #$C0            ; (rows above the screen: a signed
                bcs     ef_row          ; ... line, -64 .. -1: skipped)
                incb
                inc     ef_i
                dec     cnt
                bne     ef_up
                rts
ef_row:         cmpb    #PLAY
                bcc     ef_r
                pshb
                ldx     #rowtab
                abx
                abx
                ldx     0,x
ce_f1:          ldaa    #$AA            ; (orange: and blue every other row,
                eorb    frame_count     ; ... the rows swapping each frame)
                bitb    #1
                beq     +
ce_f2:          ldaa    #$55
+               staa    tmp
                pshx
                ldab    ef_i            ; (its width from the top,
                cmpb    #10
                bls     +
                ldab    #10
+               ldx     #ef_top
                abx
                ldaa    0,x
                ldab    cnt             ; ... from the end: the narrower)
                cmpb    #7
                bls     +
                ldab    #7
+               ldx     #ef_bot-1
                abx
                cmpa    0,x
                bls     +
                ldaa    0,x
+               asla
                tab
                ldx     #ef_w
                abx
                ldd     0,x
                anda    tmp
                andb    tmp
                pulx
                staa    MISSILE_X/4+1,x
                stab    MISSILE_X/4+2,x
                pulb
                incb
                inc     ef_i
                dec     cnt
                bne     ef_row
ef_r:           rts
ef_top:         fcb     1,1,1,1,1,2,2,2,2,2,3   ; (by its row from the top: 4, 6, 8 pixels)
ef_bot:         fcb     0,0,1,1,2,2,3   ; (by the rows left: 2, 2, 4, 4, 6, 6, 8)
ef_w:           fdb     $03C0,$0FF0,$3FFC,$FFFF ; (2, 4, 6, 8 pixels, centered)
ef_i:           fcb     0               ; (its row from the top)

; en_missile: the missile at line en_y (its top: rows above the screen
; skipped), its flame under it, the lines between its new bottom (and
; flame) and its old cleared
en_missile:
                jsr     fn_move         ; (its fins: what they pass over kept)
                ldab    en_y
                stab    en_oy
                ldx     #missile
em_run:         ldaa    0,x
                beq     em_done
                staa    cnt
em_row:         tstb                    ; (on the screen?)
                bmi     em_skip
                cmpb    #PLAY
                bcc     em_skip
                pshb
                pshx
                ldd     3,x             ; (its 4 bytes)
                std     arow
                ldd     5,x
                std     arow+2
                pulx
                pulb
                pshb
                pshx
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldd     arow+1          ; (its middle: its own cells, where
                std     MISSILE_X/4+1,x ; ... nothing else stands: whole; its
                pulx                    ; ... fins' bytes: fn_move)
                pulb
em_skip:        incb
                dec     cnt
                bne     em_row
                pshb
                ldab    #7
                abx
                pulb
                bra     em_run
em_done:        ldaa    frame_count     ; (its flame under it: its rows
                anda    #2              ; ... flickering)
                adda    #FL_FLY
                staa    en_fl
                jsr     en_flame
                ldaa    en_y            ; (cleared: from under its flame down
                bpl     +               ; ... to where the ignition's ended;
                adda    #MISSILE_H      ; ... its first line: 0 at least)
                adda    en_fl
                bpl     ++
                clra
                bra     ++
+               adda    #MISSILE_H
                adda    en_fl
+               tab
-               cmpb    #EN_FLAME_Y+FL_MAX+2
                bcc     em_r
                jsr     en_clrline
                incb
                bra     -
em_r:           rts
en_clrtrail:    jsr     fn_back         ; (what its fins were over put back; its
                ldab    #0              ; ... middle column cleared, top to the
                                        ; ... bottom of where its flame was)
-               jsr     en_clrline
                incb
                cmpb    #EN_FLAME_Y+FL_MAX+2
                bne     -
                rts
; The fins' save-under (Mark: a guard or Amos by the fins was cut in
; half: robots stand by a few points of their box, so a fin can be drawn
; over part of one).  The fins' rows (the missile's lines with pixels in
; its outer two bytes: its bottom) are kept with what's under them: each
; move, line by line over the old rows and the new, what was under the
; old put back, what's under the new kept, the new drawn on it: one write
; a line, no flicker, nothing they pass over lost.
; fn_init: the fins' rows found (from its picture), what's under them
; where it stands kept (the fins taken out: black under them)
fn_init:        clr     fn_n
                clrb                    ; (the picture's line)
                ldx     #missile
fni_run:        ldaa    0,x
                beq     fni_r
                staa    cnt
fni_row:        ldaa    3,x
                oraa    6,x
                beq     fni_nx
                pshx
                pshb
                ldaa    fn_n
                bne     +
                stab    fn_r0
+               ldaa    3,x
                staa    arow
                ldaa    6,x
                staa    arow+3
                ldab    fn_n
                aslb
                aslb
                ldx     #fn_t
                abx
                ldaa    arow            ; (its bytes, their masks)
                staa    0,x
                jsr     em_mask
                staa    2,x
                ldaa    arow+3
                staa    1,x
                jsr     em_mask
                staa    3,x
                inc     fn_n
                pulb
                pulx
fni_nx:         incb
                dec     cnt
                bne     fni_row
                pshb
                ldab    #7
                abx
                pulb
                bra     fni_run
fni_r:          ldd     #fn_sa          ; (what's under them: the fins out)
                std     fn_old
                ldd     #fn_sb
                std     fn_new
                clr     fn_k
fnk_lp:         ldaa    fn_k
                cmpa    fn_n
                bcc     fnk_r
                adda    fn_r0
                adda    #MISSILE_Y
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                stx     fn_scr
                ldab    fn_k
                aslb
                aslb
                ldx     #fn_t
                abx
                ldaa    2,x
                ldab    3,x
                coma
                comb
                ldx     fn_scr
                anda    MISSILE_X/4,x
                andb    MISSILE_X/4+3,x
                pshb
                psha
                ldab    fn_k
                aslb
                ldx     fn_old
                abx
                pula
                pulb
                std     0,x
                inc     fn_k
                bra     fnk_lp
fnk_r:          rts
; fn_move: the fins from line en_oy to en_y (the missile's tops: up)
fn_move:        ldaa    en_y            ; (the new rows' first line,
                adda    fn_r0
                staa    fn_ln
                ldaa    en_oy           ; ... the old rows' last, past it)
                adda    fn_r0
                staa    fn_ob
                adda    fn_n
                staa    fn_end
                ldaa    en_y
                adda    fn_r0
                staa    fn_nb
fnm_lp:         ldaa    fn_ln
                cmpa    fn_end
                blt     +
                jmp     fnm_sw
+               ldaa    fn_ln
                tsta                    ; (off the screen: nothing drawn, none
                bmi     fnm_off         ; ... kept)
                cmpa    #PLAY
                bcc     fnm_off
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                stx     fn_scr
                ldaa    MISSILE_X/4,x   ; (under: the screen's,
                ldab    MISSILE_X/4+3,x
                std     fn_bg
                ldaa    fn_ln           ; ... or what the old rows kept)
                suba    fn_ob
                bmi     +
                cmpa    fn_n
                bcc     +
                tab
                aslb
                ldx     fn_old
                abx
                ldd     0,x
                std     fn_bg
+               ldaa    fn_ln           ; (a new row: what's under kept, the
                suba    fn_nb           ; ... fin drawn on it)
                bmi     fnm_bg
                cmpa    fn_n
                bcc     fnm_bg
                staa    fn_k
                tab
                aslb
                ldx     fn_new
                abx
                ldd     fn_bg
                std     0,x
                ldab    fn_k
                aslb
                aslb
                ldx     #fn_t
                abx
                ldaa    2,x
                coma
                anda    fn_bg
                oraa    0,x
                staa    fn_bg
                ldaa    3,x
                coma
                anda    fn_bg+1
                oraa    1,x
                staa    fn_bg+1
fnm_bg:         ldx     fn_scr
                ldd     fn_bg
                staa    MISSILE_X/4,x
                stab    MISSILE_X/4+3,x
fnm_nx:         inc     fn_ln
                jmp     fnm_lp
fnm_off:        ldaa    fn_ln           ; (a new row off the screen: nothing
                suba    fn_nb           ; ... under it)
                bmi     fnm_nx
                cmpa    fn_n
                bcc     fnm_nx
                tab
                aslb
                ldx     fn_new
                abx
                clr     0,x
                clr     1,x
                bra     fnm_nx
fnm_sw:         ldd     fn_old          ; (the new rows' keep: the old next)
                ldx     fn_new
                std     fn_new
                stx     fn_old
                rts
; fn_back: the missile gone: what its fins were over put back
fn_back:        clr     fn_k
fnb_lp:         ldaa    fn_k
                cmpa    fn_n
                bcc     fnb_r
                adda    fn_r0
                adda    en_oy
                bmi     fnb_nx
                cmpa    #PLAY
                bcc     fnb_nx
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                stx     fn_scr
                ldab    fn_k
                aslb
                ldx     fn_old
                abx
                ldd     0,x
                ldx     fn_scr
                staa    MISSILE_X/4,x
                stab    MISSILE_X/4+3,x
fnb_nx:         inc     fn_k
                bra     fnb_lp
fnb_r:          rts
FN_MAX          equ     20              ; (the fins' rows at most)
fn_n:           fcb     0               ; (the fins: their rows,
fn_r0:          fcb     0               ; ... the first's line in the picture,
fn_k:           fcb     0
fn_ln:          fcb     0               ; ... fn_move's line,
fn_ob:          fcb     0               ; ... the old rows' first line,
fn_nb:          fcb     0               ; ... the new's,
fn_end:         fcb     0               ; ... past the old's last,
fn_bg:          fdb     0               ; ... what's under, a line's,
fn_scr:         fdb     0
fn_old:         fdb     0               ; ... the keeps: the old rows',
fn_new:         fdb     0               ; ... the new's)
fn_t            equ     LAIR_A          ; (each row: its 2 bytes, their masks;
fn_sa           equ     fn_t+4*FN_MAX   ; ... the keeps, in turn: over lair A,
fn_sb           equ     fn_sa+2*FN_MAX  ; ... unused through the launch, put
                                        ; ... back after by lair_end)
; em_mask: A = a byte of the picture: A = its pixels' bits (not black)
em_mask:        tab
                lsrb
                andb    #$55
                stab    em_mt
                tab
                aslb
                andb    #$AA
                orab    em_mt
                stab    em_mt
                oraa    em_mt
                rts
em_mt:          fcb     0
en_clrline:     cmpb    #PLAY           ; line B, the missile's middle: black;
                bcc     ecl_r           ; ... under it, where its flame reached:
                pshb                    ; ... what was there before put back
                ldx     #rowtab         ; ... (Mark: anyone under it engulfed,
                abx                     ; ... then whole again)
                abx
                ldx     0,x
                stx     pl_scr
                clra
                subb    #EN_FLAME_Y
                bcs     +
                cmpb    #PL_N
                bcc     +
                aslb
                ldx     #pl_sv
                abx
                ldd     0,x
                ldx     pl_scr
                staa    MISSILE_X/4+1,x
                stab    MISSILE_X/4+2,x
                pulb
                rts
+               ldx     pl_scr
                clr     MISSILE_X/4+1,x ; (its fins' bytes: fn_back)
                clr     MISSILE_X/4+2,x
                pulb
ecl_r:          rts
; pl_save: what's under the missile, where its flame will reach, kept
pl_save:        ldab    #EN_FLAME_Y
                ldx     #pl_sv
                stx     pl_p
-               pshb
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldaa    MISSILE_X/4+1,x
                ldab    MISSILE_X/4+2,x
                ldx     pl_p
                std     0,x
                inx
                inx
                stx     pl_p
                pulb
                incb
                cmpb    #EN_FLAME_Y+PL_N
                bne     -
                rts
PL_N            equ     FL_MAX+2        ; (its flame's reach under it: lines)
pl_scr:         fdb     0
pl_p:           fdb     0
pl_sv           equ     fn_sb+2*FN_MAX  ; (what was there: 2 bytes a line; over
                                        ; ... lair A, as fn_t)

; en_eyes: HAZE's eyes flashed (in his booth: their orange pixels made
; white, or back)
en_eyes:        ldx     #SCREEN+(BOOTH_Y+5+4)*32+26
                ldd     0,x
ce_e1:          eora    #$50
ce_e2:          eorb    #$05
                std     0,x
                ldd     32,x
ce_e3:          eora    #$14
ce_e4:          eorb    #$14
                std     32,x
                rts

; en_boom: Amos caught in the blast: flashes, the roar, the room torn to
; debris (bytes of it scrambled, more and more); GAME OVER
en_boom:
                jsr     en_cs
                ldx     #fx_blast
                ldaa    #5
                jsr     snd_play
                clr     en_t
                ldaa    frame_count     ; (its length by the clock: the blast's
                staa    en_f0           ; ... noise makes the passes long)
                ldd     #0
                std     en_el
                ldaa    vdg_shadow      ; (the colors as they were: kept)
                staa    en_css
                ldx     #fl_r           ; (the flares: staggered)
                ldaa    #-1
-               staa    0,x
                suba    #3
                inx
                cpx     #fl_r+FLARES
                bne     -
eb_pass:        jsr     en_pass
                ldaa    en_t            ; (a flash every other pass, the first 12)
                cmpa    #12
                bcc     +
                jsr     lr_css
+               ldaa    #DEBRIS_N       ; debris: bytes of the room scrambled
                staa    cnt
eb_bit:         ldaa    cnt             ; (a byte in 4 on the missile, one on
                anda    #3              ; ... the booth, the rest the room)
                beq     eb_mis
                deca
                beq     eb_bth
                jsr     en_rnd             ; (the room: a line, 0 .. PLAY-1,
                ldab    #PLAY
                mul
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                jsr     en_rnd             ; ... a byte across)
                anda    #31
                bra     eb_at
eb_mis:         jsr     en_rnd             ; (the missile: its lines, its 4 bytes)
                ldab    #MISSILE_H
                mul
                adda    #MISSILE_Y
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                jsr     en_rnd
                anda    #3
                adda    #MISSILE_X/4
                bra     eb_at
eb_bth:         jsr     en_rnd             ; (the booth: its lines, its 6 bytes)
                ldab    #BOOTH_H
                mul
                adda    #BOOTH_Y
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                jsr     en_rnd
                anda    #7
                cmpa    #6
                bcs     +
                suba    #4
+               adda    #BOOTH_X/4
eb_at:          tab
                abx
                jsr     en_rnd             ; (its pixels: at random, a few kept)
                staa    tmp
                jsr     en_rnd
                anda    tmp
                anda    0,x
                staa    tmp
                jsr     en_rnd
ce_d1:          anda    #$AA            ; (orange specks, white where they meet)
                oraa    tmp
                staa    0,x
                dec     cnt
                bne     eb_bit
                jsr     en_flares       ; (the flares over it)
                inc     en_t
                ldaa    frame_count     ; (the frames since it began: 16 bits)
                tab
                suba    en_f0
                stab    en_f0
                adda    en_el+1
                staa    en_el+1
                bcc     +
                inc     en_el
+               ldd     en_el
                subd    #BOOM_F
                bcc     eb_done
                jmp     eb_pass
eb_done:        ldaa    vdg_shadow      ; (the colors back as they were)
                eora    en_css
                bita    #VDG_CSS
                beq     +
                jsr     lr_css
+               jmp     en_over

; en_rnd: A = a quick random byte (the debris: an 8-bit shift register,
; cheap: the game's rnd is thorough, too slow for hundreds a pass)
en_rnd:         ldaa    en_r
                asla
                bcc     +
                eora    #$1D
+               staa    en_r
                eora    frame_count     ; (and the frame: no two shows alike)
                rts
en_r:           fcb     $5A             ; (its state)

; en_flares: the blast's flares, each a pass on: one starting (somewhere
; in the room, at random), growing (a ragged ball of blobs, white-hot
; young, cooling orange), done (left: the debris eats it), a pause, again
en_flares:      clr     fl_k
ef_next:        ldx     #fl_r
                ldab    fl_k
                abx
                inc     0,x
                ldaa    0,x
                bmi     ef_skip         ; (pausing)
                bne     ef_grow
                pshx                    ; (starting: its middle, at random)
                jsr     en_rnd
                ldab    #128-26
                mul
                adda    #13
                pulx
                staa    FLARES,x        ; (fl_x)
                pshx
                jsr     en_rnd
                ldab    #PLAY-51        ; (its reach: 24 lines up, 26 down,
                mul                     ; ... on the screen, above the bar)
                adda    #24
                pulx
                staa    2*FLARES,x      ; (fl_y)
                clra
ef_grow:        ldab    FLARES,x
                stab    fl_cx
                ldab    2*FLARES,x
                stab    fl_cy
                cmpa    #FL_AGE
                bcs     +
                jsr     en_rnd          ; (done: a pause, 1 .. 4 passes)
                anda    #3
                coma
                ldx     #fl_r
                ldab    fl_k
                abx
                staa    0,x
                bra     ef_skip
+               jsr     fl_blob         ; (growing: a burst of blobs)
ef_skip:        inc     fl_k
                ldaa    fl_k
                cmpa    #FLARES
                bne     ef_next
                rts
; fl_blob: a flare at radius A (0 .. FL_AGE-1) grown: FL_BLOBS blobs at
; random within it (a ragged ball), white-hot while it's young, cooling
; to orange
fl_blob:        ldx     #fl_dx
                tab
                abx
                ldab    0,x             ; (its reach: across, down, both ways)
                aslb
                incb
                stab    fl_x1
                ldab    FL_AGE,x
                aslb
                incb
                stab    fl_y1
                ldab    2*FL_AGE,x      ; (its heat)
                stab    fl_x2
                ldaa    #FL_BLOBS
                staa    fl_y2
fb_one:
ce_b1:          ldab    #$AA            ; (orange, or white: hot)
                jsr     en_rnd
                anda    #7
                cmpa    fl_x2
                bcc     +
                ldab    #$FF
+               stab    fl_c
                jsr     en_rnd          ; (where: across, 0 .. its reach,
                ldab    fl_x1
                mul
                ldab    fl_x1           ; ... less half of it,
                lsrb
                sba
                adda    fl_cx
                psha
                jsr     en_rnd          ; ... down)
                ldab    fl_y1
                mul
                ldab    fl_y1
                lsrb
                sba
                adda    fl_cy
                tab
                pula
                bsr     fl_plot
                dec     fl_y2
                bne     fb_one
                rts
; fl_plot: a point of color fl_c at pixel A (of 128 across), line B: 2
; pixels wide, 3 lines tall (the rays solid)
fl_plot:        psha
                pshb
                bsr     fl_pt
                pulb
                pula
                inca
fl_pt:          psha
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                pula
                psha
                lsra
                lsra
                tab
                abx
                pula
                anda    #3
                pshx
                ldx     #fl_m
                tab
                abx
                ldaa    0,x
                pulx
                staa    tmp
                tab
                andb    fl_c
                coma
                anda    0,x
                aba
                staa    0,x
                ldaa    tmp
                coma
                anda    32,x
                aba
                staa    32,x
                ldaa    tmp
                coma
                anda    64,x
                aba
                staa    64,x
                rts
fl_m:           fcb     $C0,$30,$0C,$03 ; (a pixel's bits in its byte)
fl_dx:          fcb     2,3,5,6,8,9,11,12       ; (its reach at each radius: across,
fl_dy:          fcb     3,6,9,12,15,18,21,24    ; ... down,
fl_hot:         fcb     7,6,5,3,2,1,1,0         ; ... its heat: white in 8)
fl_r:           fcb     0,0,0,0,0         ; (each flare's radius: below 0 pausing,
fl_x:           fcb     0,0,0,0,0         ; ... its middle: across,
fl_y:           fcb     0,0,0,0,0         ; ... down)
fl_k:           fcb     0               ; (the flare at hand,
fl_cx:          fcb     0               ; ... its middle,
fl_cy:          fcb     0
fl_c:           fcb     0               ; ... the color drawn,
fl_x1:          fcb     0               ; ... its points' offsets)
fl_y1:          fcb     0
fl_x2:          fcb     0
fl_y2:          fcb     0

en_t:           fcb     0               ; (a show's passes,
en_f0:          fcb     0               ; ... its last frame,
en_el:          fdb     0               ; ... its frames so far,
en_css:         fcb     0               ; ... the colors' set as it began,
en_y:           fdb     0               ; ... the missile's top line, fraction,
en_v:           fcb     0               ; ... its climb's speed,
en_oy:          fcb     0               ; ... its top line drawn last,
en_ph:          fcb     0               ; ... its climb shooting off,
en_fl:          fcb     0               ; ... its flame's rows)
fx_ignite:      fcb     60,SND_NOISE    ; the ignition: a rumble swelling up
                fdb     700,-6
                fcb     0
fx_lift:        fcb     80,SND_NOISE    ; lift-off: a low rumble, rising slowly
                fdb     420,-1
                fcb     40,SND_NOISE
                fdb     340,0
                fcb     0
fx_boost:       fcb     16,SND_NOISE    ; ... shooting off: a roar climbing,
                fdb     280,-6
                fcb     34,SND_NOISE    ; ... then gone
                fdb     184,7
                fcb     0
fx_blast:       fcb     24,SND_NOISE    ; the self-destruct: explosions, all low, deep to sharper: a big boom
                fdb     520,0
                fcb     26,SND_NOISE
                fdb     520,6
                fcb     10,SND_NOISE    ; ... a sharper one
                fdb     320,0
                fcb     12,SND_NOISE
                fdb     320,6
                fcb     14,SND_NOISE    ; ... deep
                fdb     700,0
                fcb     20,SND_NOISE
                fdb     700,6
                fcb     10,SND_NOISE    ; ... middle
                fdb     400,0
                fcb     14,SND_NOISE
                fdb     400,6
                fcb     18,SND_NOISE    ; ... big, deep
                fdb     600,0
                fcb     24,SND_NOISE
                fdb     600,6
                fcb     8,SND_NOISE     ; ... sharper
                fdb     300,0
                fcb     12,SND_NOISE
                fdb     300,6
                fcb     12,SND_NOISE    ; ... deeper still
                fdb     800,0
                fcb     18,SND_NOISE
                fdb     800,6
                fcb     10,SND_NOISE    ; ... middle
                fdb     420,0
                fcb     14,SND_NOISE
                fdb     420,6
                fcb     16,SND_NOISE    ; ... a last big one
                fdb     540,0
                fcb     24,SND_NOISE
                fdb     540,6
                fcb     20,SND_NOISE    ; ... the rumble dying
                fdb     760,4
                fcb     0

; en_cs: the colors the other way round (the power-on's check): this
; overlay's swapped, once (read afresh for each end)
en_cs:          ldx     #cs_end
                jmp     cs_if
cs_end:         fdb     ce_f1+1,ce_f1+2         ; (the flame,
                fdb     ce_f2+1,ce_f2+2
                fdb     ce_e1+1,ce_e1+2         ; ... HAZE's eyes,
                fdb     ce_e2+1,ce_e2+2
                fdb     ce_e3+1,ce_e3+2
                fdb     ce_e4+1,ce_e4+2
                fdb     ce_d1+1,ce_d1+2         ; ... the debris, the bursts)
                fdb     ce_b1+1,ce_b1+2
                fdb     0
