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

#define TXT_NO_TALL 1                   /* (no tall words: the logo's blocks) */
#include "layout.inc"
#include "tmus_areas.inc"
#include "title_syms.inc"               /* the game's: start, cs_mag, cs_on, CS_MAGIC */

TT_STACK        equ     $AFFF
GAME_STACK      equ     STACK_TOP       ; (the game's, below its variables)
TT_FILE         equ     1               ; (the card's data file number)
MUS_BIG_LEN     equ     MUS_BIG_END-MUS_BIG
MUS_LOW_LEN     equ     MUS_LOW_END-MUS_LOW

                org     TT_BASE
tt_go:          sei
                lds     #TT_STACK
                ldaa    TCSR            ; (the game's tick off: its handler's
                anda    #~TCSR_EOCI     ; ... about to be read over: after GAME
                staa    TCSR            ; ... OVER, a click, Mark)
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

; The screens.  The first: the best score (top left), AMOS in blocks,
; AN ABENE GAME, Amos three times his size; the second: the cast, each
; as in the game, its name by it
LOGO_X          equ     4               ; (the logo: its first byte across,
TT_DOWN         equ     32              ; (the screen's pictures and words lowered:
LOGO_Y          equ     20+TT_DOWN      ; ... Mark; the logo's top line)
BIG_X           equ     13              ; (Amos, big: his first byte, top line)
BIG_Y           equ     94+TT_DOWN
scr_one:        jsr     cls
                ldaa    #TXT_WHITE
                staa    txt_col
                ldx     #TXT_AT(185,8)  ; (the best score: centered, at the
                ldd     #s_hi           ; ... bottom, 2 lines up: Mark)
                jsr     txt_str
                ldab    #3
                stab    tx_n
                ldd     #hs_buf+2
                jsr     txt_bcd
                ldx     #TXT_AT(70+TT_DOWN,9)
                ldd     #s_abene
                jsr     txt_str
                ldaa    #TXT_ORANGE     ; AMOS, in blocks
                jsr     col
                clr     lg_l
lg_let:         ldaa    lg_l            ; (a letter: its 7 rows of 5 blocks,
                ldab    #6              ; ... each a byte, 5 lines)
                mul
                addb    #LOGO_X
                stab    lg_c
                ldaa    lg_l
                ldab    #7
                mul
                addd    #lt_amos
                std     lg_p
                ldd     #SCREEN+LOGO_Y*32
                std     lg_s
                ldaa    #7
                staa    lg_r
lg_row:         ldx     lg_p
                ldaa    0,x
                inx
                stx     lg_p
                asla
                asla
                asla
                staa    lg_b
                ldx     lg_s
                ldab    lg_c
                abx
                ldab    #5
lg_bit:         asl     lg_b
                bcc     +
                ldaa    txt_col
                staa    0,x
                staa    32,x
                staa    64,x
                staa    96,x
                staa    128,x
+               inx
                decb
                bne     lg_bit
                ldd     lg_s
                addd    #6*32
                std     lg_s
                dec     lg_r
                bne     lg_row
                inc     lg_l
                ldaa    lg_l
                cmpa    #4
                bne     lg_let
                ldx     #ta_amos        ; Amos, big: each pixel 3 across, 3
                stx     bl_p            ; ... down
                ldd     #SCREEN+BIG_Y*32+BIG_X
                std     bl_s
                ldaa    #TA_AMOS_R
                staa    lg_r
bg_row:         ldx     bl_p
                ldaa    0,x
                jsr     sw
                staa    lg_b
                ldaa    1,x
                jsr     sw
                staa    lg_c
                inx
                inx
                stx     bl_p
                ldaa    #8              ; (its 8 pixels, each 3 times, into
                staa    lg_l            ; ... bg_t: 6 bytes)
bg_px:          ldaa    lg_b
                anda    #$C0
                staa    lg_p
                asl     lg_c
                rol     lg_b
                asl     lg_c
                rol     lg_b
                ldab    #3
bg_k:           ldaa    lg_p
                asla
                rol     bg_t+5
                rol     bg_t+4
                rol     bg_t+3
                rol     bg_t+2
                rol     bg_t+1
                rol     bg_t
                asla
                rol     bg_t+5
                rol     bg_t+4
                rol     bg_t+3
                rol     bg_t+2
                rol     bg_t+1
                rol     bg_t
                decb
                bne     bg_k
                dec     lg_l
                bne     bg_px
                ldx     bl_s            ; (the line, 3 times)
                ldab    #3
-               ldaa    bg_t
                staa    0,x
                ldaa    bg_t+1
                staa    1,x
                ldaa    bg_t+2
                staa    2,x
                ldaa    bg_t+3
                staa    3,x
                ldaa    bg_t+4
                staa    4,x
                ldaa    bg_t+5
                staa    5,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                stx     bl_s
                dec     lg_r
                beq     +
                jmp     bg_row
+               rts
scr_two:        jsr     cls
                ldaa    #TXT_WHITE
                staa    txt_col
                ldx     #TXT_AT(6+CAST_DOWN,12)
                ldd     #s_cast
                jsr     txt_str
                ldx     #cast
                stx     ct_t
                ldd     #s_names        ; (the names, one after another)
                std     ct_nm
st_pic:         ldx     ct_t            ; each: its picture, its name by it
                ldd     0,x
                beq     st_r
                std     bl_p
                ldd     4,x
                staa    bl_w
                stab    lg_r
                ldd     2,x
                std     bl_s
                addd    #3*32+1         ; (its name: 3 lines down, a byte past
                addb    bl_w            ; ... it: the pictures in a column all
                adca    #0              ; ... as wide, its names in line, Mark)
                std     ct_at
                inx
                inx
                inx
                inx
                inx
                inx
                stx     ct_t
                bsr     blit
                ldx     ct_at
                ldd     ct_nm
                jsr     txt_str
                ldx     tx_s            ; (the next name: past this one's 0)
                inx
                stx     ct_nm
                bra     st_pic
st_r:           rts
; blit: a picture (bl_p, bl_w bytes across, lg_r rows) at bl_s, its colors
; swapped if this machine's are the other way round
blit:           ldx     bl_s
                stx     bl_d
                ldab    bl_w
-               ldx     bl_p
                ldaa    0,x
                inx
                stx     bl_p
                bsr     sw
                ldx     bl_d
                staa    0,x
                inx
                stx     bl_d
                decb
                bne     -
                ldd     bl_s
                addd    #32
                std     bl_s
                dec     lg_r
                bne     blit
                rts
; sw: A = a picture's byte: its pixels' colors swapped if this machine's
; are the other way round (orange 10 <-> blue 01)
sw:             tst     tt_sw
                beq     +
                pshb
                tab
                anda    #$AA
                lsra
                andb    #$55
                aslb
                aba
                pulb
+               rts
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
                ldx     #TXT_AT(142,9)
                ldd     #s_cc3
                jmp     txt_str

; the game's loader: copied to MUS_LOW and run there (the game read over
; the title): the colors' answer left for the game, AMOSGAME.BIN loaded
; (LOADM), started; not there: the title again (nothing read over it)
st_src:
                phase   MUS_LOW
st_go:          lds     #GAME_STACK     ; (the game's own stack: LOADM works
                ldd     #CS_MAGIC       ; ... near the title's, $AF00 up)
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
s_abene:        fcc     "AN ABENE GAME"
                fcb     0
s_hi:           fcc     "HI SCORE: "
                fcb     0
s_cast:         fcc     "THE CAST"
                fcb     0
s_names:        fcc     "HAZE"          ; (as cast lists them, in order)
                fcb     0
                fcc     "THUG"
                fcb     0
                fcc     "GOON"
                fcb     0
                fcc     "DORK"
                fcb     0
                fcc     "KEY"
                fcb     0
                fcc     "KEYHOLE"
                fcb     0
                fcc     "POTION"
                fcb     0
                fcc     "MYSTERY"
                fcb     0
                fcc     "EXTRA LIFE"
                fcb     0
CAST_DOWN       equ     16              ; (the cast lowered: Mark)
CAST            function c,r,SCREEN+(r+CAST_DOWN)*32+(c)
cast:           fdb     ta_haze,CAST(4,26)      ; (each: its picture, where, its
                fcb     TA_HAZE_W,TA_HAZE_R     ; ... bytes across, its rows)
                fdb     ta_thug,CAST(4,58)
                fcb     TA_THUG_W,TA_THUG_R
                fdb     ta_goon,CAST(4,90)
                fcb     TA_GOON_W,TA_GOON_R
                fdb     ta_dork,CAST(4,122)
                fcb     TA_DORK_W,TA_DORK_R
                fdb     ta_key,CAST(18,26)
                fcb     TA_KEY_W,TA_KEY_R
                fdb     ta_hole,CAST(18,52)
                fcb     TA_HOLE_W,TA_HOLE_R
                fdb     ta_potion,CAST(18,78)
                fcb     TA_POTION_W,TA_POTION_R
                fdb     ta_qmark,CAST(18,102)
                fcb     TA_QMARK_W,TA_QMARK_R
                fdb     ta_amos,CAST(18,128)
                fcb     TA_AMOS_W,TA_AMOS_R
                fdb     0
lt_amos:        fcb     %01110,%10001,%10001,%11111,%10001,%10001,%10001       ; (the logo's letters: A,
                fcb     %10001,%11011,%10101,%10101,%10001,%10001,%10001       ; ... M,
                fcb     %01110,%10001,%10001,%10001,%10001,%10001,%01110       ; ... O,
                fcb     %01111,%10000,%10000,%01110,%00001,%00001,%11110       ; ... S)
#include "title_art.inc"
s_cc1:          fcc     "THIS BLOCK SHOULD BE ORANGE"
                fcb     0
s_cc2:          fcc     "IF IT IS BLUE, PRESS C TO SWAP"
                fcb     0
s_cc3:          fcc     "PRESS ANY KEY"
                fcb     0
tt_sw:          fcb     0               ; (the colors swapped,
cc_prev:        fcb     0               ; ... C as last seen, the block's)
cc_c:           fcb     0
tt_f:           fdb     0               ; (a register's files; copying: from,
tt_to:          fdb     0               ; ... where to,
tt_len:         fdb     0               ; ... how much,
tt_nm:          fdb     0               ; ... its name)
hs_buf:         fcb     0,0,0,0,0,0     ; (AMOS.HI as read)
lg_l:           fcb     0               ; (the screens: a letter, a row, a
lg_r:           fcb     0               ; ... count; bits; across; where,
lg_b:           fcb     0
lg_c:           fcb     0
lg_p:           fdb     0
lg_s:           fdb     0
bg_t:           fcb     0,0,0,0,0,0     ; ... big Amos's line,
bl_p:           fdb     0               ; ... a picture: from, to (a line's
bl_s:           fdb     0               ; ... first, a byte), bytes across)
bl_d:           fdb     0
bl_w:           fcb     0
ct_t:           fdb     0               ; (the cast: its list, a name's place,
ct_at:          fdb     0               ; ... the next name)
ct_nm:          fdb     0
tt_blk:         rmb     PB_SIZE         ; (the BIOS's block)
                if      * > TT_END
                error   "the title's past its room (TT_END)"
                endif
                if      ST_LEN > MUS_LOW_LEN
                error   "the game's loader's past the music's small area"
                endif
