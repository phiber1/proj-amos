; lair.asm: the HAZE lair's finale (Mark's design): an overlay, read over
; the rooms' table by lair_go (src/amos.asm) when the lair's 2 s are out,
; its entrance sealed (no other room can be reached: the table isn't
; needed till lair_end puts it back).  Its own loop, the game's routines
; called.  So far: HAZE out of his corner to his booth (harmless), the
; lights coming up on the missile and the booth (each deadly once seen).

MISSILE_X       equ     56              ; the missile: its left pixel (bytes
MISSILE_Y       equ     40              ; ... 14-17), its top line
BOOTH_X         equ     96              ; HAZE's booth: its box's left pixel
BOOTH_Y         equ     128             ; ... (bytes 24-29), its top line,
BOOTH_W         equ     24              ; ... its size
BOOTH_H         equ     32
LIGHT_T         equ     20              ; the lights: passes a step (3 steps)

lair:
                jsr     hz_corner       ; HAZE out of his corner, as on a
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
+               jsr     control
                jsr     haze_tick
                jsr     lr_touch        ; (the missile, the booth: deadly)
                jsr     lr_step         ; (what happens next)
lr_draw:        jsr     shots_move
                jsr     amos_draw
                bra     lr_loop

; lr_back: Amos back where he came in (his room's way in), HAZE as he was
lr_back:
                clr     respawn
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                ldaa    #AF_S
                staa    frame
                jsr     pace_norm
                jsr     shots_clear
                inc     hz_on           ; (gone with his death: again)
                jmp     hz_xor_at

; lr_step: the finale's course: 0 HAZE going to his booth; 1 the lights
; coming up (3 steps); 2 ... (to come)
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
                bne     ls_r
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
                jsr     shots_flip      ; (the shots off them a moment)
                jsr     missile_draw
                jsr     booth_draw
                jsr     shots_flip
                ldaa    lr_light
                cmpa    #3
                bne     ls_r
                inc     lr_phase        ; (lit: on to the fight)
                rts
lr_masks:       fcb     $C0,$CC,$FF     ; (the lights: a pixel of 4, 2, all)

; missile_draw: the missile, through the lights' mask (lr_mask)
missile_draw:
                ldx     #rowtab+MISSILE_Y*2
                ldx     0,x
                ldab    #MISSILE_X/4
                abx
                stx     dst
                ldx     #missile
md_run:         ldaa    0,x             ; (a run: its rows)
                beq     md_r
                staa    cnt
md_row:         pshx
                ldd     3,x
                anda    lr_mask
                andb    lr_mask
                ldx     dst
                std     0,x
                pulx
                pshx
                ldd     5,x
                anda    lr_mask
                andb    lr_mask
                ldx     dst
                std     2,x
                ldab    #32
                abx
                stx     dst
                pulx
                dec     cnt
                bne     md_row
                ldab    #7
                abx
                bra     md_run
md_r:           rts

; booth_draw: HAZE's booth: its border (2 pixels: its inside, HAZE, left
; alone), white; its console under him, blue with orange lights; through
; the lights' mask
booth_draw:
                ldx     #rowtab+BOOTH_Y*2
                ldx     0,x
                ldab    #BOOTH_X/4
                abx
                ldab    #BOOTH_H
                stab    cnt
bd_row:         ldab    cnt             ; (top and bottom 2 lines: whole)
                cmpb    #BOOTH_H-1
                bcc     bd_full
                cmpb    #3
                bcs     bd_full
                cmpb    #BOOTH_H-21     ; (the console: lines 22-27)
                bcc     bd_side
                cmpb    #BOOTH_H-27
                bcs     bd_side
                ldaa    #$F5            ; (WW then blue)
                anda    lr_mask
                staa    0,x
                ldaa    #$55
                cmpb    #BOOTH_H-24     ; (its lights' line)
                bne     +
                ldaa    #$65
+               anda    lr_mask
                staa    1,x
                staa    2,x
                staa    3,x
                staa    4,x
                ldaa    #$5F
                anda    lr_mask
                staa    5,x
                bra     bd_nx
bd_full:        ldaa    #$FF
                anda    lr_mask
                staa    0,x
                staa    1,x
                staa    2,x
                staa    3,x
                staa    4,x
                staa    5,x
                bra     bd_nx
bd_side:        ldaa    0,x             ; (sides: the outer 2 pixels)
                anda    #$0F
                ldab    #$F0
                andb    lr_mask
                aba
                staa    0,x
                ldaa    5,x
                anda    #$F0
                ldab    #$0F
                andb    lr_mask
                aba
                staa    5,x
bd_nx:          ldab    #32
                abx
                dec     cnt
                bne     bd_row
                rts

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
lt_m:           ldab    #MISSILE_Y      ; the missile: run by run, its rows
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

#include "lair_art.inc"
lr_phase:       fcb     0               ; (the finale's course,
lr_t:           fcb     0               ; ... passes till its next step,
lr_light:       fcb     0               ; ... the lights' steps,
lr_mask:        fcb     0               ; ... their mask,
lt_y:           fcb     0               ; ... (lr_touch: a run's lines)
lt_y2:          fcb     0               ; ... and the next's first)
