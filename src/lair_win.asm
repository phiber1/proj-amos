; lair_win.asm: the HAZE lair's victory (an overlay, read into the room's
; cells by lair A when Amos gets out before the blast): the blast heard
; in the dark as Amos runs out across it, the words, big Amos hopping for
; joy; then the end (ew_out): the best score saved (AMOS.HI), the closing
; music (AMOS.MUS, its own program, read over the game's code: the game's
; done), a quiet, and AMOS.BIN loaded afresh (its start: the title, to
; come).

FAR_T           equ     180/UPDATE      ; the victory: the blast heard, then quiet
                                        ; ... (twice: 6 s),
CH_T            equ     5               ; ... a letter's passes, typed,
LINE_T          equ     50              ; ... the pause after a line,
WON_T           equ     210/UPDATE      ; ... Amos hopping on (Mark: not long), then
END_T1          equ     60/UPDATE       ; ... stopped, the last line, a pause
BIG_X           equ     13              ; ... Amos, three times his size: his
BIG_Y           equ     124             ; ... left byte, his top line (on the
BIG_ROWS        equ     3+36+3          ; ... ground), 3 black lines round him;
RUN_AT          equ     40              ; ... Amos getting out: running from the
RUN_Y           equ     100             ; ... left edge, out of sight, to the
                                        ; ... right, in the dark (from the
                                        ; ... blast's pass RUN_AT, his top line)

                jmp     en_win          ; (OVL_BASE: the victory)

; ew_pass: a pass's wait (as the game's loop: no catching up), the sound
; stepped
ew_pass:        jsr     frame_wait
                ldaa    frame_count
                suba    pass_t
                cmpa    #UPDATE
                bcs     ew_pass
                ldaa    frame_count
                staa    pass_t
                jmp     snd_steps

; en_win: Amos out, the missile destroyed: dark, the whole blast heard;
; quiet; the final score in the corner, the words typed, a line at a
; time, one under another; Amos, big,
; hopping for joy under them a while, stopped; the last line, a pause;
; then the end (ew_out)
en_win:
                ldx     #cs_win         ; (the colors the other way: swapped)
                jsr     cs_if
                ldx     #fx_wblast      ; (the same blast as caught in it:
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
cw_1:           ldaa    #TXT_ORANGE     ; (the final score: the top left, in
                staa    txt_col         ; ... its orange as in play: Mark)
                ldaa    #3
                staa    tx_n
                ldx     #TXT_AT(4,1)
                ldd     #score
                jsr     txt_bcd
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
cw_2:           ldaa    #TXT_ORANGE     ; BUT DID HAZE PERISH
                staa    txt_col
                ldx     #TXT_AT(56,6)
                ldd     #s_w2
                bsr     ew_type         ; (one sentence: on with no pause)
                ldx     #TXT_AT(66,9)   ; IN THE BLAST?
                ldd     #s_w3
                bsr     ew_type
                ldaa    #WON_T          ; (Amos hopping a while,
                bsr     ew_wait
-               ldaa    #1              ; ... then stopped, on the ground)
                bsr     ew_wait
                tst     ew_up
                bne     -
                clr     ew_on
                ldaa    #TXT_WHITE      ; NO ONE KNOWS...
                staa    txt_col
                ldx     #TXT_AT(86,8)
                ldd     #s_w4
                bsr     ew_type
                ldaa    #END_T1         ; (a second's pause: the music)
                bsr     ew_wait
                jmp     ew_out
; ew_wait: A passes, Amos hopping
ew_wait:        staa    ew_n
-               jsr     ew_pass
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
fx_wblast:      fcb     24,SND_NOISE    ; the blast (as lair_end.asm's fx_blast: keep them alike)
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

; ew_out: the end: the best score saved (the game still whole: its BIOS
; block); then the game's code given up: its tick off, AMOS.MUS read over
; it (its own block, here) and run (the closing music, the quiet); then
; AMOS.BIN loaded afresh and started.  AMOS.MUS not on the card: as
; before, a new game; a card failing mid-read: the machine restarted
ew_out:         jsr     wh_new
                sei                     ; (the tick's code: about to go)
                ldaa    #MUS_FILE       ; (closed first, as BASIC does)
                jsr     wl_pb
                ldab    #BIOS_CLOSE
                jsr     wl_bios
                ldaa    #PB_IN|MUS_FILE
                jsr     wl_pb
                ldab    #BIOS_OPEN
                jsr     wl_bios
                bcc     +
                cli                     ; (none: the game's on, a new game)
                clr     lives
                ldaa    #1
                staa    over
                jmp     lair_end
+               ldd     #start          ; (all of it, over the game's code)
                std     wl_blk+PB_BUF
                ldd     #MUS_MAX
                std     wl_blk+PB_LEN
                ldab    #BIOS_READ      ; (the file's end: a short read, fine)
                jsr     wl_bios
                ldd     wl_blk+PB_LEN
                beq     wo_cold
                ldaa    #MUS_FILE
                staa    wl_blk+PB_MODE
                ldab    #BIOS_CLOSE
                jsr     wl_bios
                jsr     start           ; (AMOS.MUS: the music, the quiet)
                ldx     #wl_blk         ; the title (or the game) afresh (LOADM)
                ldab    #PB_SIZE
-               clr     0,x
                inx
                decb
                bne     -
                ldd     #s_wbin         ; (the title, AMOS.BIN: its own program;
                std     wl_blk+PB_NAME  ; ... the tests' (notitle): the game,
                ldaa    #S_WBIN_LEN     ; ... afresh)
                ldx     #TT_BASE
                if      DEBUG
                ldab    notitle
                cmpb    #$A5
                bne     +
                ldd     #s_wgame
                std     wl_blk+PB_NAME
                ldaa    #8
                ldx     #start
+
                endif
                staa    wl_blk+PB_NLEN
                stx     wl_go
                ldaa    #PB_LOADM
                staa    wl_blk+PB_MODE
                ldab    #BIOS_LOAD
                jsr     wl_bios
                bcs     wo_cold
                ldx     wl_go
                jmp     0,x
wo_cold:        ldx     $FFFE           ; (the machine restarted)
                jmp     0,x
wl_bios:        clra                    ; (B = the BIOS's function)
                ldx     #wl_blk
                jmp     MCX_BIOS
wl_pb:          ldx     #wl_blk         ; (the block: zeros, A its mode,
                ldab    #PB_SIZE        ; ... AMOS.MUS)
-               clr     0,x
                inx
                decb
                bne     -
                staa    wl_blk+PB_MODE
                ldd     #s_wmus
                std     wl_blk+PB_NAME
                ldaa    #S_WMUS_LEN
                staa    wl_blk+PB_NLEN
                rts
s_wmus:         fcc     "AMOS.MUS"
S_WMUS_LEN      equ     *-s_wmus
s_wbin:         fcc     "AMOS"
S_WBIN_LEN      equ     *-s_wbin
s_wgame:        fcc     "AMOSGAME"
wl_go:          fdb     0               ; (where the program read starts)
wl_blk:         rmb     PB_SIZE         ; (the BIOS's block: here, not the
                                        ; ... game's: its code is read over)

; wh_new: the best score saved if this game made it (as the new game's
; overlay does: AMOS.HI, "HS", the score, a checksum)
wh_new:         ldd     score
                subd    hiscore
                bne     wh_r
                ldaa    score+2
                cmpa    hiscore+2
                bne     wh_r
                ldd     score
                bne     +
                tst     score+2
                beq     wh_r
+               ldd     #'H'*256+'S'
                std     wh_buf
                ldd     hiscore
                std     wh_buf+2
                ldaa    hiscore+2
                staa    wh_buf+4
                ldx     #wh_buf         ; (the checksum: the five summed)
                clra
                ldab    #5
-               adda    0,x
                inx
                decb
                bne     -
                staa    wh_buf+5
                ldaa    #HI_FILE
                bsr     wh_pb
                ldab    #BIOS_CLOSE
                bsr     wh_bios
                ldaa    #PB_OUT|HI_FILE ; (made if it's new)
                bsr     wh_pb
                ldab    #BIOS_OPEN
                bsr     wh_bios
                bcs     wh_r
                ldab    #BIOS_WRITE
                bsr     wh_bios
                ldaa    #PB_OUT|HI_FILE
                staa    ovl_pb+PB_MODE
                ldab    #BIOS_CLOSE
                jmp     wh_bios
wh_r:           rts
wh_bios:        clra
                ldx     #ovl_pb
                jmp     MCX_BIOS
wh_pb:          ldx     #ovl_pb         ; (the block: zeros, A its mode,
                ldab    #PB_SIZE        ; ... AMOS.HI, its 6 bytes)
-               clr     0,x
                inx
                decb
                bne     -
                staa    ovl_pb+PB_MODE
                ldd     #s_whi
                std     ovl_pb+PB_NAME
                ldaa    #S_WHI_LEN
                staa    ovl_pb+PB_NLEN
                ldd     #wh_buf
                std     ovl_pb+PB_BUF
                ldd     #HI_SIZE
                std     ovl_pb+PB_LEN
                rts
s_whi:          fcc     "AMOS.HI"
S_WHI_LEN       equ     *-s_whi
wh_buf:         fcb     0,0,0,0,0,0
cs_win:         fdb     cw_1+1,cw_1+2           ; (the colors swapped: the score's,
                fdb     cw_2+1,cw_2+2           ; ... the second line's)
                fdb     0
