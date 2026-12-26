; lair_b.asm: the HAZE lair's finale, its second part (an overlay read
; by lair_go over the walls' colors and the rock's tiles, which only
; drawing a room uses): its pictures and their drawing, its data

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
bd_full:        ldaa    lr_pat          ; (its pattern: line by line, two)
                bitb    #1
                beq     +
                ldaa    lr_pat+1
+               anda    lr_mask
                staa    0,x
                staa    1,x
                staa    2,x
                staa    3,x
                staa    4,x
                staa    5,x
                bra     bd_nx
bd_side:        ldaa    lr_pat          ; (sides: the outer 2 pixels)
                bitb    #1
                beq     +
                ldaa    lr_pat+1
+               anda    lr_mask
                psha
                anda    #$F0
                staa    tmp
                ldaa    0,x
                anda    #$0F
                oraa    tmp
                staa    0,x
                pula
                anda    #$0F
                staa    tmp
                ldaa    5,x
                anda    #$F0
                oraa    tmp
                staa    5,x
bd_nx:          ldab    #32
                abx
                dec     cnt
                bne     bd_row
                rts

; lr_cells: the missile's and the booth's cells marked (CELL_LAIR): the
; robots kept off them (Amos's touch, shots: lr_touch, lr_shots)
lr_cells:
                ldab    #MISSILE_Y      ; the missile: run by run
                ldx     #missile
lc_run:         ldaa    0,x
                beq     lc_booth
                staa    cnt
lc_row:         pshb
                pshx
                ldaa    1,x             ; (its pixels across: MISSILE_X+left
                adda    #MISSILE_X      ; ... .. MISSILE_X+right)
                staa    lc_x0
                ldaa    2,x
                adda    #MISSILE_X
                staa    lc_x1
                bsr     lc_mark
                pulx
                pulb
                incb
                dec     cnt
                bne     lc_row
                pshb
                ldab    #7
                abx
                pulb
                bra     lc_run
lc_booth:       ldab    #BOOTH_Y        ; the booth: its box
                ldaa    #BOOTH_X
                staa    lc_x0
                ldaa    #BOOTH_X+BOOTH_W-1
                staa    lc_x1
-               pshb
                bsr     lc_mark
                pulb
                incb
                cmpb    #BOOTH_Y+BOOTH_H
                bne     -
                rts
lc_mark:                                ; line B, pixels lc_x0 .. lc_x1: their cells
                ldaa    #171            ; (the row: y * 171 / 1024)
                mul
                lsra
                lsra
                inca                    ; (the cells' border row)
                ldab    #CROW
                mul
                addd    #cells+1
                std     tmpx
                ldab    lc_x0
                lsrb
                lsrb
                stab    tmp
                ldab    lc_x1
                lsrb
                lsrb
                subb    tmp
                incb
                ldx     tmpx
                pshb
                ldab    tmp
                abx
                pulb
                ldaa    #CELL_LAIR
-               staa    0,x
                inx
                decb
                bne     -
                rts

#include "lair_art.inc"
lr_phase:       fcb     0               ; (the finale's course,
lr_t:           fcb     0               ; ... passes till its next step,
lr_light:       fcb     0               ; ... the lights' steps,
lr_mask:        fcb     0               ; ... their mask,
lt_y:           fcb     0               ; ... (lr_touch: a run's lines)
lt_y2:          fcb     0               ; ... and the next's first,
lr_bw:          fcb     0               ; (the bar: 1 the launch's written, 2 the self-destruct's)
lr_secs:        fcb     0               ; ... the countdown (BCD), a second's
lr_sub:         fcb     0               ; ... passes left,
lg_k:           fcb     0               ; ... (a guard's kind, its spot),
lg_sp:          fdb     0
lg_tp:          fdb     0               ; ... (a kind's timer,
lg_t:           fcb     0,0,0           ; ... each kind's: passes till one comes)
lg_n:           fcb     0,0,0           ; ... (each kind's alive)
lr_regate:      fcb     0               ; ... (the seal to draw again)
lr_hits:        fcb     0               ; ... the booth's hits,
lr_pat:         fdb     $FFFF           ; ... its border's pattern (lines by twos),
lr_fl:          fcb     0               ; ... a flash's passes,
lc_x0:          fcb     0               ; ... (lr_cells: pixels across)
lc_x1:          fcb     0
s_launch:       fcc     "COUNTDOWN TO LAUNCH:"
                fcb     0
s_won:          fcc     "OH NO! HAZE HAS WON!!!"
                fcb     0

fx_beep:        fcb     3,SND_TONE      ; the countdown's beep: calm, routine
                fdb     900,0
                fcb     0
fx_crunch:      fcb     10,SND_NOISE|SND_MIXT   ; the booth hit: a crunch
                fdb     300,0
                fcb     20,0
                fcb     0
