; lair.asm: the HAZE lair's finale (Mark's design): an overlay, read over
; the rooms' table by lair_go (src/amos.asm) when the lair's 2 s are out,
; its entrance sealed (no other room can be reached: the table isn't
; needed till lair_end puts it back).  Its own loop, the game's routines
; called.  HAZE out of his corner to his booth (harmless); the lights up
; on the missile and the booth (each deadly once seen: robots kept off
; them, shots stopped); then the fight: the launch's countdown (a beep a
; second), 2 Thugs, 2 Goons, 2 Dorks sent out beside the booth as they
; fall, the booth hit by Amos's shots (a flash, a crunch, its damage).

MISSILE_X       equ     56              ; the missile: its left pixel (bytes
MISSILE_Y       equ     40              ; ... 14-17), its top line
BOOTH_X         equ     96              ; HAZE's booth: its box's left pixel
BOOTH_Y         equ     128             ; ... (bytes 24-29), its top line,
BOOTH_W         equ     24              ; ... its size
BOOTH_H         equ     32
LIGHT_T         equ     20              ; the lights: passes a step (3 steps)
LAIR_IN         equ     8               ; Amos's way back in: clear of the seal,
BACK_X          equ     40              ; ... or, dead further in, back over the
BACK_TOP        equ     84*256+24       ; ... missile's top right (round it),
BACK_LOW        equ     60*256+130      ; ... or under it (straight on)
#ifndef GUARD_T
#define GUARD_T 60                      /* a guard fallen: the next of its kind GUARD_T frames later (60: a second) */
#endif
GUARD_P         equ     GUARD_T/UPDATE  ; ... (passes)
#ifndef LAUNCH_S
#define LAUNCH_S 30                     /* the launch's countdown (seconds, 1-98) */
#endif
LAUNCH_B        equ     ((LAUNCH_S+1)/10)*16+(LAUNCH_S+1)#10 ; ... plus one (shown at once), BCD
BOOTH_HITS      equ     3               ; hits on the booth: the self-destruct
FLASH_T         equ     3               ; a hit's flash: passes
#ifndef SD_S
#define SD_S 10                         /* the self-destruct's countdown (seconds, 1-98) */
#endif
SD_B            equ     ((SD_S+1)/10)*16+(SD_S+1)#10 ; ... plus one, BCD
END_T           equ     150/UPDATE      ; the end's show: passes before GAME OVER
LAIR_LIVES      equ     7               ; lives in it at least (Mark: lucky seven)

lair:
                tst     cs_on           ; (the colors the other way round: the
                beq     +               ; ... lair's swapped, both its parts,
                ldx     #cs_lair        ; ... read afresh from the card)
                jsr     cs_run
                ldx     #missile        ; (its picture: each run's 4 bytes,
-               ldaa    0,x             ; ... not its count and ends)
                beq     +
                stx     cs_p
                ldd     cs_p
                addd    #3
                std     cs_lr
                addd    #4
                std     cs_lr+2
                clr     cs_lr+4
                clr     cs_lr+5
                ldx     #cs_lr
                jsr     cs_run
                ldx     cs_lr+2
                bra     -
+               ldaa    lives           ; (Mark: an escape room, hard: seven
                cmpa    #LAIR_LIVES     ; ... lives, six in reserve, if he's
                bcc     +               ; ... fewer: enough to work it out)
                ldaa    #LAIR_LIVES
                staa    lives
                jsr     st_lives
+
                ldaa    #LAIR_IN        ; (his way back in: clear of the seal,
                staa    ex              ; ... and he too, if he's in its reach:
                cmpa    ax              ; ... the seal drawn again once he's
                bls     +               ; ... moved, no pixel of it lost)
                ldaa    frame           ; (moved: erased where he is first, as
                psha                    ; ... his blank there; then drawn anew
                ldaa    #AF_X           ; ... at LAIR_IN: his drawing takes a
                staa    frame           ; ... byte's move at most)
                jsr     amos_draw
                ldaa    #LAIR_IN
                staa    ax
                staa    dax
                pula
                staa    frame
                inc     lr_regate
+               jsr     hz_corner       ; HAZE out of his corner, as on a
                ldd     hz_x            ; ... room's time-out
                std     hz_lx
                clr     hz_xf
                clr     hz_yf
                clr     hz_frz
                ldaa    #BOOTH_X+(BOOTH_W-HZ_W)/2+(HZ_W-AW)/2   ; (to his booth:
                staa    hz_gx           ; ... his middle there, as Amos's
                ldaa    #BOOTH_Y+5      ; ... left)
                staa    hz_gy
                ldaa    #1
                staa    hz_goal
                ldaa    #2
                staa    hz_st
                inc     hz_on
                jsr     hz_xor_at
                clr     lr_phase
lr_loop:        jsr     frame_wait      ; a pass every UPDATE frames (as the
                jsr     klatch_rd       ; ... game's own loop)
                ldaa    frame_count
                suba    pass_t
                cmpa    #UPDATE
                bcs     lr_loop
                ldaa    frame_count
                staa    pass_t
                if      DEBUG           ; (the tests: passes made, timed)
                inc     loops
                endif
                PROF    0
                jsr     snd_steps
                tst     respawn         ; back after a death: at the way in
                beq     +
                jsr     lr_back
                bra     lr_draw
+               tst     over            ; GAME OVER: the table back, the game's
                beq     +               ; ... own loop shows it out
                jmp     lair_end
+               tst     dead
                beq     +
                jsr     dying
                bra     lr_draw
+               ldaa    lr_phase        ; (the end: everything still, its show)
                cmpa    #8
                bcs     +
                jsr     lr_ending
                jmp     lr_loop
+               PROF    2
                jsr     control
                PROF    4
                jsr     robots_move     ; (the robots: their moves, Amos caught)
                PROF    6
                jsr     robots_fire
                jsr     haze_tick
                PROF    8
                jsr     lr_touch        ; (the missile, the booth: deadly)
                jsr     lr_step         ; (what happens next)
                PROF    10
lr_draw:        jsr     shots_hide      ; (as the game's own loop)
                jsr     robots_draw
                jsr     shots_show
                PROF    12
                jsr     shots_move
                jsr     lr_shots        ; (shots on the booth, the missile)
                PROF    14
                jsr     lr_flashes
                jsr     amos_drawh      ; (HAZE off him a moment if on him)
                PROF    16
                tst     lr_regate       ; (Amos moved off the seal: it again)
                beq     +
                clr     lr_regate
                jsr     gate_draw
+               jmp     lr_loop

; lr_back: Amos back where he came in (his room's way in), HAZE as he was
lr_back:
                clr     respawn
                inc     lr_regate       ; (the seal: whole after his death)
                ldaa    ax              ; where he comes back (Mark), by where
                cmpa    #BACK_X         ; ... he died: still by the way in,
                bcs     lb_in           ; ... there; on, coming round over the
                ldaa    ay              ; ... missile (above the booth's level),
                cmpa    #BOOTH_Y-AH-8   ; ... its top right; else, straight on,
                ldd     #BACK_TOP       ; ... under the missile (ldd: the carry
                bcs     lb_at           ; ... kept)
                ldd     #BACK_LOW
                bra     lb_at
lb_in:          ldd     #LAIR_IN*256+10*CY+(9*CY-AH)/2
lb_at:          staa    ax
                stab    ay
                ldaa    #AF_S
                staa    frame
                jsr     lr_pace         ; (the self-destruct on: quick-step kept)
                jsr     shots_clear
                jsr     robots_off      ; (the guards sent out afresh)
                rts                     ; (HAZE: in his booth all along)

; lr_pace: Amos's pace in the lair: quick-step once the self-destruct's on
lr_pace:        ldaa    lr_phase
                cmpa    #3
                bne     +
                jmp     pace_quick
+               jmp     pace_norm

; lr_step: the finale's course: 0 HAZE going to his booth; 1 the lights
; coming up (3 steps); 2 the fight: the countdown, the guards; 3 the booth
; hit enough (the self-destruct: to come); 9 over
lr_step:
                ldaa    lr_phase
                bne     ls_1
                ldd     hz_x            ; (at his booth: the lights)
                subd    #(BOOTH_X+(BOOTH_W-HZ_W)/2)*256+BOOTH_Y+5
                bne     ls_r
                inc     lr_phase
                clr     lr_t
                clr     lr_light
ls_r:           rts
ls_1:           cmpa    #1
                bne     ls_2
                dec     lr_t            ; (a step every LIGHT_T passes)
                bpl     ls_r
                ldaa    #LIGHT_T
                staa    lr_t
                inc     lr_light
                ldab    lr_light
                ldx     #lr_masks-1
                abx
                ldaa    0,x
                staa    lr_mask
                jsr     lr_flip      ; (the shots off them a moment)
                jsr     missile_draw
                jsr     booth_draw
                jsr     lr_flip
                ldaa    lr_light
                cmpa    #1
                bne     +
                jsr     lr_cells        ; (seen: robots kept off them)
+               ldaa    lr_light
                cmpa    #3
                bne     ls_r
                inc     lr_phase        ; (lit: on to the fight, Amos free)
                clr     lair_hold
                ldaa    #LAUNCH_B     ; (its countdown from LAUNCH_S, shown
                staa    lr_secs         ; ... at once)
                clr     lr_sub
                rts
ls_2:           cmpa    #3              ; (the self-destruct)
                beq     ls_3
                cmpa    #2
                bne     ls_r
                jsr     lr_guards       ; (the guards kept up)
                dec     lr_sub          ; a second gone?
                bpl     ls_r
                ldaa    #60/UPDATE-1
                staa    lr_sub
                ldaa    lr_secs         ; (BCD: down one)
                adda    #$99
                daa
                staa    lr_secs
                bne     +
                jmp     lr_launch
+               jsr     lr_bar          ; (the bar: the countdown)
                ldx     #fx_beep        ; (a beep: all as HAZE planned)
                ldaa    #4
                jmp     sfx
; ls_3: the self-destruct: the guards kept up; Amos out by the east: won;
; its countdown (a pluck a second, loud) out: the lair blown up with him
ls_3:           jsr     lr_guards
                ldaa    ax              ; (out: at the east edge, in its arm)
                cmpa    #AX_MAX
                bcs     +
                jmp     lr_win
+               dec     lr_sub
                bpl     ls_r3
                ldaa    #60/UPDATE-1
                staa    lr_sub
                ldaa    lr_secs
                adda    #$99
                daa
                staa    lr_secs
                beq     lr_boom
                jsr     sd_bar
                ldx     #fx_pluck       ; (its alarm)
                ldaa    #4
                jmp     sfx
ls_r3:          rts
; lr_sd: the booth's last hit: the self-destruct; the way out east open;
; Amos quick-stepping to get out (Mark: fair in the melee)
lr_sd:          ldaa    #3
                staa    lr_phase
                jsr     pace_quick
                ldaa    #SD_B         ; (shown at once)
                staa    lr_secs
                clr     lr_sub
                jsr     lr_flip
                ldaa    #4              ; (the east seal gone, the west kept)
                staa    gate_side
                clr     gate_pat
                jsr     gate_draw
                ldaa    #1
                staa    gate_side
cl_seal:        ldaa    #$28
                staa    gate_pat
                jmp     lr_flip
; lr_win: Amos out before it blew: the room dark, won (its show: the
; explosion heard far off, the words, Amos celebrating)
lr_win:         ldx     #s_out          ; (the bar: cleared)
                bsr     lr_end
                jsr     dark
                ldaa    #OV_LAIRWIN     ; (its show: the victory, its own
                jsr     ovl_load        ; ... overlay; not there: as it is)
                bcs     +
                jmp     OVL_BASE
+               rts
; lr_boom: the countdown out, Amos inside: a flash, the blast, lost
lr_boom:        ldx     #s_boom
                bsr     lr_end
                ldab    #3              ; (its show: the blast)
                bra     lr_show
; lr_end: the end (X its message, white, centered: 30 characters at most):
; everything stopped, END_T passes, then GAME OVER (the game's own loop)
lr_end:         ldaa    #8
                staa    lr_phase
                ldaa    #END_T
                staa    lr_t
                pshx
                jsr     snd_stop
                jsr     shots_clear
                jsr     bar_clear
                ldaa    #TXT_WHITE
                staa    txt_col
                pulx                    ; (its length: to center it)
                pshx
                clrb
-               tst     0,x
                beq     +
                inx
                incb
                bra     -
+               negb
                addb    #32
                lsrb
                ldx     #TXT_AT(BAR_Y,0)
                abx
                pula
                pulb
                jmp     txt_str
lr_ending:      jsr     lr_flashes      ; (the sound: stepped at the loop's top)
                dec     lr_t
                bne     +
                clr     lives
                ldaa    #OVER_T
                staa    over
+               rts
; dark: the play area all black (the lights out)
dark:           jsr     robots_off
                jsr     haze_off
                ldaa    #AF_X           ; (Amos gone too: out of the room)
                staa    frame
                staa    dfr
                ldx     #SCREEN
-               clr     0,x
                inx
                cpx     #SCREEN+PLAY*32
                bne     -
                rts

; lr_launch: the countdown out: the missile away (its show: to come), the
; game lost
lr_launch:
                ldx     #s_won          ; (everything stopped, its message)
                jsr     lr_end
                clrb                    ; (its show: the ends' overlay's first)
                bra     lr_show
; lr_show: an end's show: the ends' overlay read into the cells (free now:
; nothing moves or touches), its show B (0 the launch, 3 the blast) run;
; it ends with GAME OVER (no card: as it was, a pause, GAME OVER)
lr_show:        pshb
                ldaa    #OV_LAIREND
                jsr     ovl_load
                pulb
                bcs     +
                ldx     #OVL_BASE
                abx
                jmp     0,x
+               rts
lr_masks:       fcb     $C0,$CC,$FF     ; (the lights: a pixel of 4, 2, all)
cs_lair:        fdb     cl_seal+1,cl_seal+2     ; (the colors swapped: the seal,
                fdb     cl_bar+1,cl_bar+2       ; ... the countdown's, the booth's
                fdb     lr_dmg,lr_dmg+6         ; ... hurt, the booth's own)
                fdb     cl_b1+1,cl_b1+2
                fdb     cl_b2+1,cl_b2+2
                fdb     cl_b3+1,cl_b3+2
                fdb     cl_b4+1,cl_b4+2
                fdb     0
cs_lr:          fdb     0,0,0           ; (a missile run's bytes: a list of one)

; lr_flip: the shots off (or on) round a redraw, HAZE not: the lair's
; redraws (the lights, the booth's damage, the seal) never cross him in his
; booth, and off a while the beam showed his rows black (Mark)
lr_flip:        ldaa    hz_on
                psha
                clr     hz_on
                jsr     shots_flip
                pula
                staa    hz_on
                rts

; lr_bar: the bar: the countdown, COUNTDOWN TO LAUNCH: nn, centered
lr_bar:
cl_bar:         ldaa    #TXT_ORANGE
                staa    txt_col
                ldaa    lr_bw           ; (written already: its digits only;
                cmpa    #1              ; ... clearing the bar is half a frame)
                beq     +
                ldaa    #1
                staa    lr_bw
                jsr     bar_clear
                ldx     #TXT_AT(BAR_Y,(32-23)/2)
                ldd     #s_launch
                jsr     txt_str
+               ldaa    #1
                staa    tx_n
                ldx     #TXT_AT(BAR_Y,(32-23)/2+21)
                ldd     #lr_secs
                jmp     txt_bcd
; sd_bar: the bar: SELF DESTRUCT: nn, centered, white
sd_bar:
                ldaa    #TXT_WHITE
                staa    txt_col
                ldaa    lr_bw           ; (as lr_bar)
                cmpa    #2
                beq     +
                ldaa    #2
                staa    lr_bw
                jsr     bar_clear
                ldx     #TXT_AT(BAR_Y,(32-17)/2)
                ldd     #s_sd
                jsr     txt_str
+               ldaa    #1
                staa    tx_n
                ldx     #TXT_AT(BAR_Y,(32-17)/2+15)
                ldd     #lr_secs
                jmp     txt_bcd
bar_clear       equ     bar_clr         ; (the bar: cleared)

; lr_guards: the guards kept up (Mark: one falls, one of its kind comes at
; once): of each kind (a Thug, a Goon, a Dork) two; one short: sent out at
; the first of the booth's spots that's clear of walls and robots, Amos 32
; or more away (none: the next pass)
lr_guards:
                if      DEBUG           ; (the tests: robots off, none here
                ldaa    norobots        ; ... either)
                cmpa    #$A5
                bne     +
                rts
+
                endif
                ldx     #lg_n           ; (how many of each kind alive: one
                clr     0,x             ; ... look at the table)
                clr     1,x
                clr     2,x
                ldx     #robs
-               ldd     O_SPR,x
                beq     +
                ldab    R_TYPE,x
                decb
                cmpb    #3
                bcc     +
                pshx
                ldx     #lg_n
                abx
                inc     0,x
                pulx
+               ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     -
                ldaa    #1              ; each kind
lg_kind:        staa    lg_k
                tab
                ldx     #lg_t-1         ; (its timer: a second, one short,
                abx                     ; ... before one comes)
                stx     lg_tp
                ldx     #lg_n-1
                abx
                ldab    0,x
                ldx     lg_tp
                cmpb    #2
                bcs     +
                clr     0,x             ; (all there: its timer off)
                bra     lg_nk
+               tst     0,x             ; (one short: its second starts,
                bne     +               ; ... then counts down)
                ldaa    #GUARD_P+1
                staa    0,x
+               dec     0,x
                bne     lg_nk
                jsr     lg_send         ; (its second out: sent; no spot
                ldx     lg_tp           ; ... clear: a few passes more)
                bcs     +
                ldab    lg_k            ; (one more of it alive)
                pshx
                ldx     #lg_n-1
                abx
                inc     0,x
                pulx
                bra     lg_nk
+               ldaa    #6
                staa    0,x
lg_nk:          ldaa    lg_k
                inca
                cmpa    #4
                bne     lg_kind
                rts
lg_send:        ldx     #robs           ; a free slot (carry set: none, or no
-               ldd     O_SPR,x         ; ... spot)
                beq     +
                ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     -
                sec
                rts
+               stx     rp_
                ldx     #lg_spots       ; a spot: Amos's side of the booth (Mark:
                ldaa    ay              ; ... above it, past the missile, come
                cmpa    #BOOTH_Y-AH-8   ; ... over its top: the booth's top;
                bcc     lg_spot         ; ... else its left)
                ldaa    ax
                cmpa    #MISSILE_X+16
                bcs     lg_spot
                ldx     #lg_tops
lg_spot:        ldaa    0,x
                bne     +
                sec                     ; (none clear)
                rts
+               stx     lg_sp
                ldab    1,x
                staa    rx
                stab    ry
                suba    ax              ; (Amos away)
                bcc     +
                nega
+               staa    tmp
                ldaa    ry
                suba    ay
                bcc     +
                nega
+               adda    tmp
                bcs     +
                cmpa    #32
                bcs     lg_nsp
+               ldaa    rx              ; (clear)
                ldab    ry
                jsr     rclear
                bcs     lg_nsp
                ldaa    rx
                ldab    ry
                jsr     rovl
                bcc     lg_out
lg_nsp:         ldx     lg_sp
                inx
                inx
                bra     lg_spot
lg_out:         ldx     rp_             ; out it comes (as robots_on places one)
                ldaa    rx
                suba    #thug0_PADX
                staa    O_X,x
                ldaa    ry
                suba    #thug0_PADY
                staa    O_Y,x
                clr     O_XF,x
                clr     O_YF,x
                ldd     #0
                std     O_DX,x
                std     O_DY,x
                ldaa    lg_k
                staa    R_TYPE,x
                ldab    #1
                stab    R_TMR,x
                ldx     #rkind_spr-2
                asla
                tab
                abx
                ldd     0,x
                ldx     rp_
                std     O_SPR,x
                ldaa    #THUG_SPD       ; (its speed: its kind's; a Dork's none)
                ldab    lg_k
                cmpb    #RT_DORK
                bne     +
                clra
+               cmpb    #RT_GOON
                bne     +
                ldaa    #GOON_SPD
+               staa    R_SPD,x
                clr     R_AIM,x
                jsr     rd_dirty        ; (drawn)
                clc
                rts
lg_spots:       fcb     BOOTH_X-14,BOOTH_Y+2    ; (the booth's spots: all to its
                fcb     BOOTH_X-14,BOOTH_Y+18   ; ... left, level with it or below
                fcb     BOOTH_X-28,BOOTH_Y+2    ; ... its top, never above it: the
                fcb     BOOTH_X-28,BOOTH_Y+18   ; ... way out (the east arm, over
                fcb     BOOTH_X-14,BOOTH_Y+24   ; ... the booth) kept clear: Mark;
                fcb     BOOTH_X-28,BOOTH_Y+24   ; ... a box's left, top)
                fcb     0
lg_tops:        fcb     BOOTH_X+2,BOOTH_Y-16    ; (and over it: Amos above)
                fcb     BOOTH_X+14,BOOTH_Y-16
                fcb     BOOTH_X-12,BOOTH_Y-16
                fcb     BOOTH_X-12,BOOTH_Y-2
                fcb     0

; lr_shots: each shot stopped this pass (at an edge: the missile's, the
; booth's, as at a wall: point): Amos's, against the booth (its box and a
; little round it): a hit
lr_shots:
                ldx     #shots
lh_next:        ldaa    SH_ON,x
                cmpa    #SH_ENDING
                bne     lh_nx
                ldaa    SH_X,x          ; (by the booth?)
                suba    #BOOTH_X-6
                cmpa    #BOOTH_W+12
                bcc     lh_nx
                ldaa    SH_Y,x
                suba    #BOOTH_Y-6
                cmpa    #BOOTH_H+12
                bcc     lh_nx
                cpx     #shots+NSHOT*SHREC      ; (a robot's: nothing)
                bcc     lh_nx
                pshx
                jsr     lr_hit
                pulx
lh_nx:          ldab    #SHREC
                abx
                cpx     #shots+NSHOTS*SHREC
                bne     lh_next
                rts

; lr_hit: the booth hit: a flash (the colors swapped a moment: CSS), a
; crunch, its border's damage (speckled white, blue, red); BOOTH_HITS:
; the self-destruct (to come)
lr_hit:
                ldaa    lr_phase        ; (the fight on: else nothing)
                cmpa    #2
                bne     lht_r
                inc     lr_hits
                jsr     lr_flash
                ldx     #fx_crunch
                ldaa    #5
                jsr     sfx
                ldab    lr_hits         ; (its damage: its border's pattern)
                aslb
                ldx     #lr_dmg-2
                abx
                ldd     0,x
                std     lr_pat
                ldaa    #$FF
                staa    lr_mask
                jsr     lr_flip
                jsr     booth_draw
                jsr     lr_flip
                ldaa    lr_hits
                cmpa    #BOOTH_HITS
                bcs     lht_r
                jmp     lr_sd
lht_r:          rts
lr_flash:       ldaa    #FLASH_T*2      ; (on, then back: lr_flashes)
                staa    lr_fl
lr_css:         sei                     ; (the color set flipped: the speaker's
                ldaa    vdg_shadow      ; ... bit kept: no interrupt between)
                eora    #VDG_CSS
                staa    vdg_shadow
                staa    VDG
                cli
                rts
lr_flashes:     tst     lr_fl           ; (a flash on: back after FLASH_T)
                beq     lht_r
                dec     lr_fl
                ldaa    lr_fl
                cmpa    #FLASH_T
                beq     lr_css
                rts
lr_dmg:         fdb     $CC33,$4411,$8822       ; (speckled: white, blue, red)

; lr_touch: Amos on the missile or the booth (once lit, from its first
; step): dead
lr_touch:
                tst     lr_phase
                beq     lt_r
                tst     lr_light
                beq     lt_r
                ldaa    ax              ; the booth: its box
                suba    #BOOTH_X-AW+1
                cmpa    #BOOTH_W+AW-1
                bcc     lt_m
                ldaa    ay
                suba    #BOOTH_Y-AH+1
                cmpa    #BOOTH_H+AH-1
                bcs     lt_die
lt_m:           ldaa    ax              ; the missile (quick: nowhere near its
                suba    #MISSILE_X-AW+1 ; ... 16 pixels across: no)
                cmpa    #16+AW-1
                bcc     lt_r
                ldab    #MISSILE_Y      ; the missile: run by run, its rows
                ldx     #missile        ; ... on his, its pixels across his
lt_run:         ldaa    0,x
                beq     lt_r
                stab    lt_y            ; (this run: lines lt_y .. +rows-1)
                addb    0,x
                stab    lt_y2
                ldaa    ay              ; (his lines: ay .. ay+AH-1)
                cmpa    lt_y2
                bcc     lt_nx
                adda    #AH
                cmpa    lt_y
                bls     lt_nx
                ldaa    ax              ; (his pixels: ax .. ax+AW-1)
                suba    #MISSILE_X
                adda    #AW-1           ; (ax+AW-1 - MISSILE_X >= left: signed,
                cmpa    1,x             ; ... he may be well left of it)
                blt     lt_nx
                suba    #AW-1           ; (ax - MISSILE_X <= right)
                cmpa    2,x
                ble     lt_die
lt_nx:          ldab    lt_y2
                pshb
                ldab    #7
                abx
                pulb
                bra     lt_run
lt_die:         jmp     amos_dies
lt_r:           rts

; (the end's messages and sounds)
s_sd:           fcc     "SELF DESTRUCT:"
                fcb     0
s_out:          fcb     0               ; (the victory: nothing on the bar)
s_boom:         fcc     "DETONATION! AMOS IS A GONER!!!"
                fcb     0
fx_pluck:       fcb     14,SND_TONE|SND_PWM     ; the self-destruct's alarm: a
                fdb     1000,0                  ; ... loud pluck a second
                fcb     128,-8
                fcb     0
fx_boom:        fcb     20,SND_NOISE            ; the blast: a long roar,
                fdb     300,0                   ; ... falling away
                fcb     70,SND_NOISE
                fdb     300,4
                fcb     0
fx_laugh:       ; (HAZE's gloating laugh: nasal plucked syllables, falling)
                irp     h,2400,2600,2800,3000
                fcb     5,SND_TONE|SND_PWM
                fdb     h,0
                fcb     40,-6
                fcb     4,SND_REST
                fdb     0,0
                endm
                fcb     34,SND_TONE|SND_PWM
                fdb     3200,30
                fcb     72,-2
                fcb     0
