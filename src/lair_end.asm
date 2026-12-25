; lair_end.asm: the HAZE lair's ends, shown (an overlay, read into the
; room's cells by lair A once an end has come: everything's stopped then,
; nothing moves or touches: the cells are free; the next game builds them
; afresh).  A table of jumps at its start: the launch (HAZE won), the
; detonation (Amos caught in it).  Each its show, then GAME OVER: the
; tables lent put back (lair_end), the game's own loop on.

                jmp     en_launch       ; (OVL_BASE+0: HAZE won: the launch)
                jmp     en_boom         ; (OVL_BASE+3: Amos caught in the blast)
                jmp     en_win          ; (OVL_BASE+6: Amos out: won)

EN_FLAME_Y      equ     MISSILE_Y+MISSILE_H     ; (its flame: under it)
IGNITE_T        equ     60/UPDATE       ; the launch: its ignition's passes,
LIFT_ACC1       equ     6               ; ... its climb: first slow (gain a pass:
LIFT_D1         equ     32              ; ... 1/128 line) for its first lines,
LIFT_ACC        equ     20              ; ... then shooting off (1/16 line),
FL_FLY          equ     20              ; ... its flame's rows climbing (2 more
FL_MAX          equ     24              ; ... flickering); at most (lit, grown)
EYES_T          equ     8               ; ... HAZE's eyes: passes a flash,
LAUGH_T         equ     120/UPDATE      ; ... his laugh's passes,
QUIET_T         equ     60/UPDATE       ; ... the quiet after it
HOLD_T          equ     120/UPDATE      ; either: the pause before GAME OVER
FAR_T           equ     180/UPDATE      ; the victory: the blast heard, then quiet
                                        ; ... (twice: 6 s),
CH_T            equ     5               ; ... a letter's passes, typed,
LINE_T          equ     50              ; ... the pause after a line,
LAST_T          equ     100             ; ... before the last,
WON_T           equ     210/UPDATE      ; ... the end held (twice: Amos hopping)
BIG_X           equ     13              ; ... Amos, three times his size: his
BIG_Y           equ     124             ; ... left byte, his top line (on the
BIG_ROWS        equ     3+36+3          ; ... ground), 3 black lines round him;
RUN_AT          equ     40              ; ... Amos getting out: running from the
RUN_Y           equ     100             ; ... left edge, out of sight, to the
                                        ; ... right, in the dark (from the
                                        ; ... blast's pass RUN_AT, his top line)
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
                ldaa    #$AA            ; (orange: and blue every other row,
                eorb    frame_count     ; ... the rows swapping each frame)
                bitb    #1
                beq     +
                ldaa    #$55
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
                clr     MISSILE_X/4,x   ; (beside it: black, the fins it
                clr     MISSILE_X/4+3,x ; ... climbed from not left behind)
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
                ldab    en_y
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
                ldd     arow
                std     MISSILE_X/4,x
                ldd     arow+2
                std     MISSILE_X/4+2,x
                pulx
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
en_clrtrail:    ldab    #0              ; (all of its column, top to the bottom
-               jsr     en_clrline      ; ... of where its flame was)
                incb
                cmpb    #EN_FLAME_Y+FL_MAX+2
                bne     -
                rts
en_clrline:     cmpb    #PLAY           ; line B, the missile's 4 bytes: black
                bcc     ecl_r
                pshb
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                clr     MISSILE_X/4,x
                clr     MISSILE_X/4+1,x
                clr     MISSILE_X/4+2,x
                clr     MISSILE_X/4+3,x
                pulb
ecl_r:          rts

; en_eyes: HAZE's eyes flashed (in his booth: their orange pixels made
; white, or back)
en_eyes:        ldx     #SCREEN+(BOOTH_Y+5+4)*32+26
                ldd     0,x
                eora    #$50
                eorb    #$05
                std     0,x
                ldd     32,x
                eora    #$14
                eorb    #$14
                std     32,x
                rts

; en_boom: Amos caught in the blast: flashes, the roar, the room torn to
; debris (bytes of it scrambled, more and more); GAME OVER
en_boom:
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
                anda    #$AA            ; (orange specks, white where they meet)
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
fb_one:         ldab    #$AA            ; (orange, or white: hot)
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

; en_win: Amos out, the missile destroyed: dark, the whole blast heard;
; quiet; the words typed, a line at a time, one under another; Amos, big,
; hopping for joy under them; a while; a new game (no GAME OVER: he won)
en_win:
                ldx     #fx_blast       ; (the same blast as caught in it:
                ldaa    #5              ; ... he only made it out)
                jsr     snd_play
                jsr     ew_build        ; (big Amos: made while it's dark)
                clr     ew_on
                ldd     #0              ; (Amos getting out: off the left,
                std     er_x            ; ... running soon)
                ldaa    #RUN_AT
                staa    er_w
                clr     er_t
                inc     er_on
                ldaa    #FAR_T
                bsr     ew_wait
                ldaa    #FAR_T
                bsr     ew_wait
                ldaa    #TXT_WHITE      ; THE MISSILE IS DESTROYED!!! (tall)
                staa    txt_col
                inc     ew_dbl
                ldx     #TXT_AT(28,2)
                ldd     #s_w1
                bsr     ew_type
                clr     ew_dbl
                inc     ew_on           ; (Amos: up, hopping)
                ldaa    #LINE_T
                bsr     ew_wait
                ldaa    #TXT_ORANGE     ; BUT DID HAZE PERISH
                staa    txt_col
                ldx     #TXT_AT(56,6)
                ldd     #s_w2
                bsr     ew_type
                ldaa    #LINE_T
                bsr     ew_wait
                ldx     #TXT_AT(66,9)   ; IN THE BLAST?
                ldd     #s_w3
                bsr     ew_type
                ldaa    #LAST_T
                bsr     ew_wait
                ldaa    #TXT_WHITE      ; NO ONE KNOWS...
                staa    txt_col
                ldx     #TXT_AT(86,8)
                ldd     #s_w4
                bsr     ew_type
                ldaa    #WON_T
                bsr     ew_wait
                ldaa    #WON_T
                bsr     ew_wait
                clr     lives           ; (a new game: next pass)
                ldaa    #1
                staa    over
                jmp     lair_end
; ew_wait: A passes, Amos hopping
ew_wait:        staa    ew_n
-               jsr     en_pass
                jsr     er_tick
                bsr     ew_tick
                dec     ew_n
                bne     -
                rts
; ew_type: X = where, D = the line: typed, a letter each CH_T passes (a
; tick each)
ew_type:        stx     ew_at
                std     ew_str
et_ch:          ldx     ew_str
                ldaa    0,x
                beq     et_r
                inx
                stx     ew_str
                ldx     ew_at
                tst     ew_dbl
                beq     +
                jsr     txt_char2
                bra     ++
+               jsr     txt_char
+               stx     ew_at
                ldx     #fx_tick
                ldaa    #3
                jsr     snd_play
                ldaa    #CH_T
                bsr     ew_wait
                bra     et_ch
et_r:           rts
; ew_tick: Amos's hop, a pass on (drawn when he's moved)
ew_tick:        tst     ew_on
                beq     et_r
                ldab    ew_h
                incb
                cmpb    #ew_hop_n
                bcs     +
                clrb
+               stab    ew_h
                ldx     #ew_hop
                abx
                ldaa    0,x
                cmpa    ew_up
                bne     +
                tst     ew_drawn
                bne     et_r
+               staa    ew_up
                inc     ew_drawn
                nega                    ; (his top: up by the hop)
                adda    #BIG_Y-3
; ew_blit: big Amos (his buffer, black round him) at line A
ew_blit:        ldab    #32
                mul
                addd    #SCREEN+BIG_X
                std     ew_scr
                ldx     #ew_buf
                stx     ew_s
                ldaa    #BIG_ROWS
                staa    ew_k
-               ldx     ew_s
                ldd     0,x
                std     ew_t
                ldd     2,x
                std     ew_t+2
                ldd     4,x
                std     ew_t+4
                ldab    #6
                abx
                stx     ew_s
                ldx     ew_scr
                ldd     ew_t
                std     0,x
                ldd     ew_t+2
                std     2,x
                ldd     ew_t+4
                std     4,x
                ldab    #32
                abx
                stx     ew_scr
                dec     ew_k
                bne     -
                rts
; ew_build: big Amos made: his standing picture, each pixel 3 across and
; 3 down, in ew_buf (6 bytes a line, 3 black lines above and below)
ew_build:       ldx     #ew_buf         ; (all black first)
-               clr     0,x
                inx
                cpx     #ew_buf+BIG_ROWS*6
                bne     -
                ldx     #amos_pre+AF_S*AF_SIZE  ; (his rows: 3 mask bytes, 3
                stx     ew_s            ; ... picture bytes; unshifted: 2)
                ldx     #ew_buf+3*6
                stx     ew_scr
                ldaa    #12
                staa    ew_k
eb_row:         ldx     ew_s
                ldd     3,x
                std     ew_in
                ldaa    #8              ; (its 8 pixels,
                staa    ew_p
eb_px:          ldaa    ew_in           ; ... each 3 times into ew_t)
                anda    #$C0
                staa    ew_b
                ldd     ew_in
                asld
                asld
                std     ew_in
                ldab    #3
                stab    ew_n
eb_k:           ldaa    ew_b
                asla
                rol     ew_t+5
                rol     ew_t+4
                rol     ew_t+3
                rol     ew_t+2
                rol     ew_t+1
                rol     ew_t
                asla
                rol     ew_t+5
                rol     ew_t+4
                rol     ew_t+3
                rol     ew_t+2
                rol     ew_t+1
                rol     ew_t
                dec     ew_n
                bne     eb_k
                dec     ew_p
                bne     eb_px
                ldx     ew_scr          ; (the line, 3 times)
                ldd     ew_t
                std     0,x
                std     6,x
                std     12,x
                ldd     ew_t+2
                std     2,x
                std     8,x
                std     14,x
                ldd     ew_t+4
                std     4,x
                std     10,x
                std     16,x
                ldab    #18
                abx
                stx     ew_scr
                ldx     ew_s
                ldab    #6
                abx
                stx     ew_s
                dec     ew_k
                beq     +
                jmp     eb_row
+               rts
; er_tick: Amos getting out, a pass on: quick-stepping right across the
; dark, his legs changing (no clicks: the blast has the speaker)
er_tick:        tst     er_on
                beq     er_r
                tst     er_w
                beq     +
                dec     er_w
er_r:           rts
+               ldd     er_x            ; (on: quick-step's speed)
                addd    #SPD_FASTX
                std     er_x
                inc     er_t
                ldaa    er_t
                cmpa    #STEP_TQ
                bcs     +
                clr     er_t
                com     er_leg
+               ldaa    er_x            ; (his place: 16 pixels off the left
                lsra                    ; ... at 0; his bytes from col - 1,
                lsra                    ; ... the one behind him cleared)
                suba    #5
                staa    er_c
                cmpa    #32             ; (past the right edge: gone)
                blt     +
                clr     er_on
                rts
+               ldab    #AF_R0          ; (his picture: running right, this
                tst     er_leg          ; ... leg, this shift)
                beq     +
                ldab    #AF_R1
+               ldaa    #AF_SIZE/2
                mul
                asld
                addd    #amos_pre
                std     ew_s
                ldaa    er_x
                anda    #3
                ldab    #12*6
                mul
                addd    ew_s
                std     ew_s
                ldd     #SCREEN+RUN_Y*32
                std     ew_scr
                ldaa    #12
                staa    ew_k
er_row:         ldx     ew_s            ; (a line: black, his 3 bytes)
                clr     ew_t
                ldd     3,x
                std     ew_t+1
                ldaa    5,x
                staa    ew_t+3
                ldab    #6
                abx
                stx     ew_s
                clrb                    ; (each byte where it's on the screen)
er_byte:        pshb
                tba
                adda    er_c
                cmpa    #32
                bcc     +
                ldx     ew_scr
                psha
                tba
                ldx     #ew_t
                abx
                ldaa    0,x
                ldx     ew_scr
                pulb
                abx
                staa    0,x
+               pulb
                incb
                cmpb    #4
                bne     er_byte
                ldx     ew_scr
                ldab    #32
                abx
                stx     ew_scr
                dec     ew_k
                bne     er_row
                rts
ew_hop:         fcb     0,3,6,8,10,11,12,12,11,10,8,6,3,0       ; (his hop: lines up,
                fcb     0,0,0,0,0,0,0,0,0,0                     ; ... then a rest)
ew_hop_n        equ     *-ew_hop
s_w1:           fcc     "THE MISSILE IS DESTROYED!!!"
                fcb     0
s_w2:           fcc     "BUT DID HAZE PERISH"
                fcb     0
s_w3:           fcc     "IN THE BLAST?"
                fcb     0
s_w4:           fcc     "NO ONE KNOWS..."
                fcb     0
er_on:          fcb     0               ; (Amos getting out: running,
er_w:           fcb     0               ; ... passes till he starts,
er_x:           fdb     0               ; ... his place (pixels+16, fraction),
er_c:           fcb     0               ; ... his first byte (col - 1, signed),
er_t:           fcb     0               ; ... his step's passes,
er_leg:         fcb     0               ; ... his leg)
ew_on:          fcb     0               ; (Amos up,
ew_drawn:       fcb     0               ; ... drawn,
ew_h:           fcb     0               ; ... his hop's pass,
ew_up:          fcb     0               ; ... how high,
ew_dbl:         fcb     0               ; (the line tall,
ew_at:          fdb     0               ; ... where its next letter goes,
ew_str:         fdb     0               ; ... that letter,
ew_n:           fcb     0               ; (counts,
ew_k:           fcb     0
ew_p:           fcb     0
ew_b:           fcb     0               ; (a pixel's bits,
ew_in:          fdb     0               ; ... a line's pixels,
ew_s:           fdb     0               ; ... pointers,
ew_scr:         fdb     0
ew_t:           rmb     6               ; ... a line made, 6 bytes)
fx_tick:        fcb     1,SND_TONE      ; a letter typed: a tick
                fdb     280,0
                fcb     0
ew_buf          equ     LAIR_B          ; (big Amos: over lair B, unused now,
                                        ; ... put back by lair_end)
