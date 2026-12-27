; title.asm: AMOS.BIN, the title (RUNM"AMOS"): its own program, the game
; (AMOSGAME.BIN) loaded from it when a key's pressed, and it loaded again
; by the game after GAME OVER or the victory.
;
; The color check first (once a power-on: the game keeps the answer in
; its variables, cs_mag, cs_on, read here before the music is read over
; them); the best score from AMOS.HI; then the music, Gounod's Funeral
; March of a Marionette, its high register and its low in turn, each read
; whole from the card (most at $5800, the rest at $0400: tmus.asm) and
; played A (bars 1-16), then, the screens flipped in bar 16's rest, B and
; A from bar 9.  A key stops the music: the game.
;
; Its code at TT_BASE ($1600-$1FFF): the game's loader can read it there
; (the game's overlays, in the cells at $0400-$0BFF, do the reading).
; Its stack above the music.  Public domain (Unlicense).

#include "layout.inc"
#include "tmus_areas.inc"
#include "title_syms.inc"               /* the game's: start, cs_mag, cs_on, CS_MAGIC */

TT_STACK        equ     $AFFF
TT_FILE         equ     1               ; (the card's data file number)
MUS_BIG_LEN     equ     MUS_BIG_END-MUS_BIG
MUS_LOW_LEN     equ     MUS_LOW_END-MUS_LOW

                org     TT_BASE
tt_go:          sei
                lds     #TT_STACK
                ldaa    #$FF
                staa    P1DDR
                ldaa    #GFX_VDG
                staa    vdg_shadow
                staa    VDG
                ldd     cs_mag          ; the colors: asked already this power-on
                subd    #CS_MAGIC       ; ... (the game's answer, kept)?
                bne     +
                ldaa    cs_on
                staa    tt_sw
                bra     ++
+               jsr     cc_ask          ; (else asked)
+               jsr     hi_read         ; the best score
tt_loop:        ldx     #f_hi           ; the music: the high register,
                bsr     tt_reg
                ldx     #f_lo           ; ... the low, again and again
                bsr     tt_reg
                bra     tt_loop

; tt_reg: X = a register's two files: read, then played (the screens
; flipped between its two lists); a key: the game.  Not on the card: the
; title in silence till a key
tt_reg:         stx     tt_f
                ldx     0,x
                ldd     #MUS_BIG
                std     tt_to
                ldd     #MUS_BIG_LEN
                jsr     tt_read
                bcs     tt_quiet
                ldx     tt_f
                ldx     2,x
                ldd     #MUS_LOW
                std     tt_to
                ldd     #MUS_LOW_LEN
                jsr     tt_read
                bcs     tt_quiet
                jsr     scr_one
                ldx     MUS_BIG         ; (A)
                jsr     sdm_play
                bcs     tt_start
                jsr     scr_two
                ldx     MUS_BIG+2       ; (B, A from bar 9)
                jsr     sdm_play
                bcs     tt_start
                rts
tt_quiet:       jsr     scr_one
-               clr     P1DAT           ; (every column: any key)
                ldaa    KBD
                coma
                anda    #$3F
                beq     -
; tt_start: the game: its loader put where nothing of the game goes (the
; music's small area, done with) and run there
tt_start:       ldx     #st_src
                stx     tt_f
                ldx     #MUS_LOW
                stx     tt_to
-               ldx     tt_f
                ldaa    0,x
                inx
                stx     tt_f
                ldx     tt_to
                staa    0,x
                inx
                stx     tt_to
                cpx     #MUS_LOW+ST_LEN
                bne     -
                ldaa    tt_sw
                staa    st_sw
                jmp     st_go

; tt_read: X = a file's name (its length first), D = most bytes, tt_to
; where: read; carry set if it isn't there
tt_read:        std     tt_len
                stx     tt_nm
                ldaa    #TT_FILE        ; (closed first, as BASIC does)
                bsr     tt_pb
                ldab    #BIOS_CLOSE
                bsr     tt_bios
                ldaa    #PB_IN|TT_FILE
                bsr     tt_pb
                ldab    #BIOS_OPEN
                bsr     tt_bios
                bcs     tr_r
                ldd     tt_to
                std     tt_blk+PB_BUF
                ldd     tt_len
                std     tt_blk+PB_LEN
                ldab    #BIOS_READ      ; (its end before: a short read, fine)
                bsr     tt_bios
                ldd     tt_blk+PB_LEN
                pshb
                psha
                ldaa    #TT_FILE
                staa    tt_blk+PB_MODE
                ldab    #BIOS_CLOSE
                bsr     tt_bios
                pula
                pulb
                subd    #0              ; (none read: not there)
                bne     +
                sec
                rts
+               clc
tr_r:           rts
tt_bios:        clra                    ; (B = the BIOS's function)
                ldx     #tt_blk
                jmp     MCX_BIOS
tt_pb:          ldx     #tt_blk         ; (the block: zeros, A its mode, the
                ldab    #PB_SIZE        ; ... name)
-               clr     0,x
                inx
                decb
                bne     -
                staa    tt_blk+PB_MODE
                ldx     tt_nm
                ldab    0,x
                stab    tt_blk+PB_NLEN
                inx
                stx     tt_blk+PB_NAME
                rts

; hi_read: AMOS.HI ("HS", the score in 3 BCD bytes, the five summed): the
; best score, else none
hi_read:        ldx     #f_hiscore
                ldd     #hs_buf
                std     tt_to
                ldd     #6
                bsr     tt_read
                bcs     hr_none
                ldd     hs_buf
                subd    #'H'*256+'S'
                bne     hr_none
                ldx     #hs_buf
                clra
                ldab    #5
-               adda    0,x
                inx
                decb
                bne     -
                cmpa    hs_buf+5
                beq     hr_r
hr_none:        clr     hs_buf+2
                clr     hs_buf+3
                clr     hs_buf+4
hr_r:           rts

; the screens (for now: the words; the pictures to come)
scr_one:        jsr     cls
                ldaa    #TXT_WHITE
                staa    txt_col
                ldx     #TXT_AT(1,1)    ; (the best score, top left)
                ldd     #hs_buf+2
                ldab    #3
                stab    tx_n
                ldd     #hs_buf+2
                jsr     txt_bcd
                ldaa    #TXT_ORANGE
                bsr     col
                ldx     #TXT_AT(60,14)
                ldd     #s_amos
                jsr     txt_str2
                ldaa    #TXT_WHITE
                staa    txt_col
                ldx     #TXT_AT(84,9)
                ldd     #s_abene
                jsr     txt_str
                ldaa    #TXT_BLUE
                bsr     col
                ldx     #TXT_AT(150,9)
                ldd     #s_key
                jmp     txt_str
scr_two:        jsr     cls
                ldaa    #TXT_WHITE
                staa    txt_col
                ldx     #TXT_AT(30,6)
                ldd     #s_two1
                jsr     txt_str
                ldaa    #TXT_ORANGE
                bsr     col
                ldx     #TXT_AT(60,6)
                ldd     #s_two2
                jsr     txt_str
                ldaa    #TXT_BLUE
                bsr     col
                ldx     #TXT_AT(90,6)
                ldd     #s_two3
                jmp     txt_str
; col: A = orange's or blue's bits: the text color, swapped if this
; machine's colors are the other way round
col:            tst     tt_sw
                beq     +
                eora    #$FF            ; (orange 10 <-> blue 01; white, black as they are)
+               staa    txt_col
                rts
cls:            ldx     #SCREEN         ; (the screen black: a line at a time,
-               ldd     #0              ; ... quick, the flip inside its rest)
                std     0,x
                std     2,x
                std     4,x
                std     6,x
                std     8,x
                std     10,x
                std     12,x
                std     14,x
                std     16,x
                std     18,x
                std     20,x
                std     22,x
                std     24,x
                std     26,x
                std     28,x
                std     30,x
                ldab    #32
                abx
                cpx     #SCREEN_END
                bne     -
                rts

; cc_ask: the color check (an NTSC machine can start with its artifact
; colors either way round): a block that should be orange, C swaps it,
; another key goes on.  tt_sw: swapped
cc_ask:         clr     tt_sw
                clr     cc_prev
                bsr     cc_draw
cc_lp:          bsr     cc_keyc
                cmpa    cc_prev
                beq     +
                staa    cc_prev
                tsta
                beq     +
                ldaa    tt_sw
                eora    #1
                staa    tt_sw
                bsr     cc_draw
                bra     cc_lp
+               clr     P1DAT           ; (another key, C up: on; C itself,
                ldaa    KBD             ; ... down since it was looked at: C)
                coma
                anda    #$3F
                beq     cc_lp
                bsr     cc_keyc
                tsta
                bne     cc_lp
-               clr     P1DAT           ; (let go first)
                ldaa    KBD
                coma
                anda    #$3F
                bne     -
                rts
cc_keyc:        ldaa    #$FF-$08        ; (A = 1 while C is held: column 3,
                staa    P1DAT           ; ... row 0)
                ldaa    KBD
                ldab    #$FF
                stab    P1DAT
                anda    #1
                eora    #1
                rts
cc_draw:        bsr     cls
                ldaa    #TXT_ORANGE     ; (the block: orange's bits, or blue's
                tst     tt_sw           ; ... swapped: orange then here)
                beq     +
                ldaa    #TXT_BLUE
+               staa    cc_c
                ldx     #TXT_AT(70,14)
                ldab    #24
-               ldaa    cc_c
                staa    0,x
                staa    1,x
                staa    2,x
                staa    3,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                ldaa    #TXT_WHITE
                staa    txt_col
                ldx     #TXT_AT(104,2)
                ldd     #s_cc1
                jsr     txt_str
                ldx     #TXT_AT(114,1)
                ldd     #s_cc2
                jsr     txt_str
                ldaa    cc_c            ; (the other color)
                eora    #$FF
                staa    txt_col
                ldx     #TXT_AT(142,6)
                ldd     #s_cc3
                jmp     txt_str

; the game's loader: copied to MUS_LOW and run there (the game read over
; the title): the colors' answer left for the game, AMOSGAME.BIN loaded
; (LOADM), started; not there: the title again (nothing read over it)
st_src:
                phase   MUS_LOW
st_go:          ldd     #CS_MAGIC
                std     cs_mag
                ldaa    st_sw
                staa    cs_on
                ldx     #st_pb
                ldab    #PB_SIZE
-               clr     0,x
                inx
                decb
                bne     -
                ldd     #st_name
                std     st_pb+PB_NAME
                ldaa    #8
                staa    st_pb+PB_NLEN
                ldaa    #PB_LOADM
                staa    st_pb+PB_MODE
                clra
                ldab    #BIOS_LOAD
                ldx     #st_pb
                jsr     MCX_BIOS
                bcs     +
                jmp     start
+               jmp     tt_go
st_name:        fcc     "AMOSGAME"
st_sw:          fcb     0
st_pb:          fcb     0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0
ST_LEN          equ     *-MUS_LOW
                dephase

snd_stop:       rts                     ; (the sine player's calls: no sound
frame_init:     rts                     ; ... effects here, no tick)
#include "sdmusic.asm"
#include "text.asm"

f_hi:           fdb     f_hi1,f_hi2     ; (the music's files: a register's two,
f_lo:           fdb     f_lo1,f_lo2     ; ... its name's length first)
f_hi1:          fcb     10
                fcc     "AMOSHI.MUS"
f_hi2:          fcb     10
                fcc     "AMOSHI.MU2"
f_lo1:          fcb     10
                fcc     "AMOSLO.MUS"
f_lo2:          fcb     10
                fcc     "AMOSLO.MU2"
f_hiscore:      fcb     7
                fcc     "AMOS.HI"
s_amos:         fcc     "AMOS"
                fcb     0
s_abene:        fcc     "AN ABENE GAME"
                fcb     0
s_key:          fcc     "PRESS ANY KEY"
                fcb     0
s_two1:         fcc     "HAZE AND HIS GUARD ROBOTS"
                fcb     0
s_two2:         fcc     "THUGS, GOONS AND DORKS"
                fcb     0
s_two3:         fcc     "KEYS OPEN KEYHOLES"
                fcb     0
s_cc1:          fcc     "THIS BLOCK SHOULD BE ORANGE"
                fcb     0
s_cc2:          fcc     "IF IT IS BLUE, PRESS C TO SWAP"
                fcb     0
s_cc3:          fcc     "ANOTHER KEY CONTINUES"
                fcb     0
tt_sw:          fcb     0               ; (the colors swapped,
cc_prev:        fcb     0               ; ... C as last seen, the block's)
cc_c:           fcb     0
tt_f:           fdb     0               ; (a register's files; copying: from,
tt_to:          fdb     0               ; ... where to,
tt_len:         fdb     0               ; ... how much,
tt_nm:          fdb     0               ; ... its name)
hs_buf:         fcb     0,0,0,0,0,0     ; (AMOS.HI as read)
tt_blk:         rmb     PB_SIZE         ; (the BIOS's block)
                if      * > TT_END
                error   "the title's past its room (TT_END)"
                endif
                if      ST_LEN > MUS_LOW_LEN
                error   "the game's loader's past the music's small area"
                endif
