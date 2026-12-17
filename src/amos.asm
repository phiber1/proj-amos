; amos.asm: AMOS, an adventure in HAZE's lava tubes, for the MC-10 (8K
; mod + MCX32-SD), built on mc10-game-engine (the engine/ submodule).
;
; So far: the world to walk.  Every room is built from its record in
; build/world.inc (made by tools/world.py, which proves this way of
; building and drawing gives the rooms tool's pictures): all rock, the
; floor's boxes from its exits (a hall's tube or the plus), every rock
; cell touching the floor a wall, the barrier segments walls; then each
; cell's code (its rock and wall neighbors) and the screen drawn from
; the codes, 6 lines a cell.
;
; Amos walks (W A S Z or a joystick, diagonals too) a pixel a frame.  The
; walls (and the rock behind them) are deadly: any pixel of his box on
; one and he's dead; back at the room's way in after a moment.  Through
; an exit: the room it leads to, entered by the side the link names (the
; links needn't be Euclidean), his place across the opening kept.
;
;   make run

#define GFX_MODE GFX_ARTIFACT
#include "layout.inc"

COLS            equ     32              ; a room: cells across,
ROWS            equ     29              ; ... down,
CY              equ     6               ; ... a cell's lines
PLAY            equ     ROWS*CY         ; 174 lines of play; the bar under them
BAR_Y           equ     180             ; the bar's text line
CSTRIDE         equ     COLS+2          ; the cells, with a border of rock round them
CB_SIZE         equ     CSTRIDE*(ROWS+2)
AW              equ     8               ; Amos's box: pixels across,
AH              equ     12              ; ... lines down
AX_MAX          equ     128-AW          ; (his box's left at the east edge)
AY_MAX          equ     PLAY-AH         ; (its top at the south edge)
INSET           equ     2               ; entering: this far in from the edge
DEAD_T          equ     60              ; frames dead before he's back

; a room's record (see tools/world.py)
R_DEST          equ     0               ; N, E, S, W: the rooms the exits lead to
R_ENTRY         equ     4               ; the sides they enter by
R_FLAGS         equ     5               ; area, hall, kind
R_SEGS          equ     6               ; barrier segments (2 bytes)
F_HALL          equ     4

                org     PROG_DP
room            rmb     1               ; the room we're in
area            rmb     1               ; ... its area (0-3)
rp              rmb     2               ; ... its record
cp              rmb     2               ; (building and drawing: a cell,
sp_             rmb     2               ; ... a screen byte,
cx              rmb     1               ; ... a column,
cnt             rmb     1               ; ... a count,
code            rmb     1               ; ... a cell's code,
wm              rmb     1               ; ... its wall mask,
wcol            rmb     1               ; ... the line's wall color,
tmp             rmb     1
wline           rmb     2               ; ... the line's masks: wall,
rline           rmb     2               ; ... rock,
rrow            rmb     2               ; ... the rock tile's row
line            rmb     1               ; ... the screen line,
cl              rmb     1               ; ... the line within the cell)
ax              rmb     1               ; Amos: his box's left pixel,
ay              rmb     1               ; ... top line,
ex              rmb     1               ; ... where he came in (and comes
ey              rmb     1               ; ... back after a death),
dead            rmb     1               ; ... frames till he's back (0: alive)
deaths          rmb     1               ; (deaths: for the tests)
goto            rmb     1               ; (the tests: non-zero, enter room at ex, ey)
                DP_CHECK


                org     LOW
cells           rmb     CB_SIZE         ; the room's cells (a border of rock round them)
                LOW_CHECK

; ---------------------------------------------------------------- start
                org     CODE
start:          sei
                lds     #STACK_TOP
                ldaa    #$FF
                staa    P1DDR           ; keyboard column strobes are outputs
                jsr     gfx_init
                clr     sm_band
                ldx     #objs
                stx     obj_first
                ldx     #objs_end
                stx     obj_end
                clr     deaths
                clr     dead
                clr     goto
                ldd     #0
                std     amos+O_SPR
                ldaa    #START_ROOM
                staa    room
                ldaa    #INSET          ; in from the west, the arm's middle
                staa    ex
                ldaa    #10*CY+(9*CY-AH)/2
                staa    ey
                jsr     enter
                jsr     frame_init
loop:           jsr     frame_wait
                if      DEBUG
                tst     goto            ; (the tests: to a room)
                beq     +
                clr     goto
                clr     dead
                jsr     enter
+
                endif
                jsr     snd_frame
                jsr     kbd_read
                ldaa    dead
                beq     +
                jsr     dying
                bra     lp_draw
+               jsr     walk
lp_draw:        jsr     spr_update_all
lp_end:         bra     loop

; ---------------------------------------------------------------- Amos
; walk: a pixel a frame the joystick's way; through an exit, the next
; room; any pixel of his box on a wall or rock: dead
walk:
                clr     dx_
                clr     dy_
                ldaa    joy
                bita    #J_LEFT
                beq     +
                dec     dx_
+               bita    #J_RIGHT
                beq     +
                inc     dx_
+               bita    #J_UP
                beq     +
                dec     dy_
+               bita    #J_DOWN
                beq     +
                inc     dy_
+               ldaa    dx_             ; out through an exit?
                beq     wk_y
                bmi     wk_w
                ldab    ax
                cmpb    #AX_MAX
                bne     wk_y
                ldab    #1              ; (east)
                jmp     leave
wk_w:           ldab    ax
                bne     wk_y
                ldab    #3              ; (west)
                jmp     leave
wk_y:           ldaa    dy_
                beq     wk_move
                bmi     wk_n
                ldab    ay
                cmpb    #AY_MAX
                bne     wk_move
                ldab    #2              ; (south)
                jmp     leave
wk_n:           ldab    ay
                bne     wk_move
                clrb                    ; (north)
                jmp     leave
wk_move:        ldaa    ax              ; move
                adda    dx_
                staa    ax
                ldaa    ay
                adda    dy_
                staa    ay
                jsr     place
                jsr     touch           ; on a wall?
                bcc     +
                ldaa    #DEAD_T         ; dead
                staa    dead
                inc     deaths
                ldx     #fx_die
                ldaa    #2
                jsr     snd_play
+               rts

; dying: the moment dead; then back where he came in
dying:
                dec     dead
                bne     +
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                ldx     #amos
                jsr     obj_erase
                jsr     place
+               rts

; place: Amos's object where his box is (the sprite's padding round it)
place:
                ldaa    ax
                suba    #amos_PADX
                staa    amos+O_X
                ldaa    ay
                suba    #amos_PADY
                staa    amos+O_Y
                rts

; leave: B = the side he goes out by: the room that exit leads to, in by
; the side the link names, his place across the opening kept
leave:
                ldx     rp
                abx
                ldaa    R_DEST,x
                cmpa    #$FF
                bne     +
                rts                     ; (no exit there: can't be, walls)
+               staa    room
                ldx     rp              ; the side he comes in by:
                ldaa    R_ENTRY,x       ; ... bits 7-6 for N, then E, S, W
                aslb
                beq     +
-               asla
                decb
                bne     -
+               rola                    ; (the two bits to the bottom)
                rola
                rola
                anda    #3
                ldab    ax              ; (across the opening: kept)
                stab    ex
                ldab    ay
                stab    ey
                tsta
                bne     +
                ldab    #INSET          ; north
                stab    ey
                bra     lv_go
+               deca
                bne     +
                ldab    #AX_MAX-INSET   ; east
                stab    ex
                bra     lv_go
+               deca
                bne     +
                ldab    #AY_MAX-INSET   ; south
                stab    ey
                bra     lv_go
+               ldab    #INSET          ; west
                stab    ex
lv_go:          jsr     enter
                rts

; enter: the room `room`, Amos at (ex, ey)
enter:
                ldd     #0              ; (no sprite while it's drawn)
                std     amos+O_SPR
                jsr     build
                jsr     draw
                jsr     bar
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                jsr     place
                ldd     #amos_dsc
                std     amos+O_SPR
                ldd     #0
                std     amos+O_DX
                std     amos+O_DY
                ldaa    room            ; (the test's log: the room)
                DBGA
                rts

; touch: carry set if any pixel of Amos's box (ax, ay; AW x AH) is on a
; wall or rock: each of its lines, each byte it covers, against the
; cells' solid masks
touch:
                ldab    ay              ; the cell row and line within it
                clra
                ldx     #0
-               cmpb    #CY
                bcs     +
                subb    #CY
                inx
                bra     -
+               stab    cl
                stx     cp              ; (the row, for now)
                ldab    cp+1            ; cells + (row+1)*CSTRIDE + 1 + ax/4
                incb
                ldaa    #CSTRIDE
                mul
                addd    #cells+1
                std     cp
                ldab    ax
                lsrb
                lsrb
                ldx     cp
                abx
                stx     cp
                ldab    ax              ; the masks: the first byte's, the last's
                andb    #3
                ldx     #tc_first
                abx
                ldaa    0,x
                staa    wm              ; (first)
                ldaa    4,x
                staa    tmp             ; (third; 0: two bytes)
                ldaa    #AH
                staa    cnt
tc_line:        ldx     cp
                ldab    0,x             ; first byte
                jsr     solid
                anda    wm
                bne     tc_hit
                ldx     cp
                ldab    1,x             ; second: all of it
                jsr     solid
                tsta
                bne     tc_hit
                ldaa    tmp
                beq     +
                ldx     cp
                ldab    2,x             ; third
                jsr     solid
                anda    tmp
                bne     tc_hit
+               inc     cl              ; the next line
                ldaa    cl
                cmpa    #CY
                bne     +
                clr     cl
                ldd     cp
                addd    #CSTRIDE
                std     cp
+               dec     cnt
                bne     tc_line
                clc
                rts
tc_hit:         sec
                rts
tc_first:       fcb     $FF,$3F,$0F,$03 ; (a box's first byte by its shift,
                fcb     $00,$C0,$F0,$FC ; ... its third)

; solid: B = a cell's code -> A = its solid pixels on line cl
solid:
                tstb
                bne     +
                clra                    ; floor
                rts
+               cmpb    #$FF
                bne     +
                tba                     ; rock
                rts
+               stab    code
                ldaa    cl              ; wall: its mask | its rock's
                ldab    #16
                mul
                addd    #wmask
                std     wline
                ldab    code
                andb    #15
                ldx     wline
                abx
                ldaa    0,x
                staa    wcol            ; (scratch)
                ldab    code
                lsrb
                lsrb
                lsrb
                lsrb
                ldx     wline
                abx
                ldaa    rmask-wmask,x
                oraa    wcol
                rts

; ---------------------------------------------------------------- a room
; build: room's cells: all rock; the floor's boxes; walls round them; the
; barrier segments; then every wall's code
build:
                ldab    room            ; its record
                ldaa    #16
                mul
                addd    #rooms
                std     rp
                ldx     rp
                ldaa    R_FLAGS,x
                anda    #3
                staa    area
                ldx     #cells          ; all rock
                ldaa    #$FF
-               staa    0,x
                inx
                cpx     #cells+CB_SIZE
                bne     -
                ldx     rp              ; the floor's boxes
                ldaa    R_FLAGS,x
                bita    #F_HALL
                beq     bd_plus
                ldx     #box_tube       ; a hall: the middle, then an arm each exit
                jsr     box
                ldx     rp
                ldaa    R_DEST+3,x
                inca
                beq     +
                ldx     #box_tw
                jsr     box
+               ldx     rp
                ldaa    R_DEST+1,x
                inca
                beq     +
                ldx     #box_te
                jsr     box
+               ldx     rp
                ldaa    R_DEST+0,x
                inca
                beq     +
                ldx     #box_tn
                jsr     box
+               ldx     rp
                ldaa    R_DEST+2,x
                inca
                beq     bd_walls
                ldx     #box_ts
                jsr     box
                bra     bd_walls
bd_plus:        ldx     #box_up         ; the plus: its upright part (no north
                jsr     box             ; ... or south exits in these rooms),
                ldx     rp              ; ... its arms to the edge at an exit
                ldaa    R_DEST+3,x
                inca
                bne     +
                ldx     #box_arm1       ; (no west exit)
                jsr     box
                bra     ++
+               ldx     #box_arm0
                jsr     box
+               ldx     rp
                ldaa    R_DEST+1,x
                inca
                bne     +
                ldx     #box_arme1      ; (no east exit)
                jsr     box
                bra     bd_walls
+               ldx     #box_arme0
                jsr     box
bd_walls:       ldx     #cells          ; every rock cell touching the floor: a wall
                stx     cp              ; (X: the cell's up-left neighbor)
                ldaa    #ROWS
                staa    cnt
bw_row:         ldab    #COLS
                stab    cx
bw_cell:        ldx     cp
                ldaa    CSTRIDE+1,x
                inca
                bne     bw_next         ; (not rock)
                tst     0,x
                beq     bw_wall
                tst     1,x
                beq     bw_wall
                tst     2,x
                beq     bw_wall
                tst     CSTRIDE,x
                beq     bw_wall
                tst     CSTRIDE+2,x
                beq     bw_wall
                tst     2*CSTRIDE,x
                beq     bw_wall
                tst     2*CSTRIDE+1,x
                beq     bw_wall
                tst     2*CSTRIDE+2,x
                bne     bw_next
bw_wall:        ldaa    #1
                staa    CSTRIDE+1,x
bw_next:        inx
                stx     cp
                dec     cx
                bne     bw_cell
                inx                     ; (over the border)
                inx
                stx     cp
                dec     cnt
                bne     bw_row
                ldx     rp              ; the barrier segments
                ldd     R_SEGS,x
                std     segw
                ldx     #seg_tab
                stx     wline           ; (the segment, as we go)
                ldaa    #12
                staa    cnt
bs_next:        lsr     segw            ; (bit 0 first: segment 0)
                ror     segw+1
                bcc     bs_skip
                ldx     wline
                jsr     seg
bs_skip:        ldx     wline
                inx
                inx
                inx
                inx
                stx     wline
                dec     cnt
                bne     bs_next
                ldx     #cells+1        ; every wall's code (X: the cell's
                ldaa    #ROWS           ; ... up neighbor)
                staa    cnt
bc_row:         ldab    #COLS
                stab    cx
bc_cell:        ldaa    CSTRIDE,x
                beq     bc_next         ; (floor)
                inca
                beq     bc_next         ; (rock)
                clrb                    ; its code: rock neighbors high,
                ldaa    CSTRIDE-1,x     ; ... wall neighbors low (left,
                beq     +               ; ... right, up, down)
                inca
                bne     bc_lw
                orab    #$80
                bra     +
bc_lw:          orab    #$08
+               ldaa    CSTRIDE+1,x
                beq     +
                inca
                bne     bc_rw
                orab    #$40
                bra     +
bc_rw:          orab    #$04
+               ldaa    0,x
                beq     +
                inca
                bne     bc_uw
                orab    #$20
                bra     +
bc_uw:          orab    #$02
+               ldaa    2*CSTRIDE,x
                beq     +
                inca
                bne     bc_dw
                orab    #$10
                bra     +
bc_dw:          orab    #$01
+               stab    CSTRIDE,x
bc_next:        inx
                dec     cx
                bne     bc_cell
                inx
                inx
                dec     cnt
                bne     bc_row
                rts

; box: X = a box (x0, y0, x1, y1 in cells): floor
box:
                ldab    1,x             ; its first row's first cell
                incb
                ldaa    #CSTRIDE
                mul
                addb    0,x
                adca    #0
                addd    #cells+1
                std     cp
                ldaa    2,x             ; across: x1 - x0 + 1
                suba    0,x
                inca
                staa    cx
                ldaa    3,x             ; down
                suba    1,x
                inca
                staa    tmp
bx_row:         ldx     cp
                ldab    cx
-               clr     0,x
                inx
                decb
                bne     -
                ldd     cp
                addd    #CSTRIDE
                std     cp
                dec     tmp
                bne     bx_row
                rts

; seg: X = a barrier segment (x0, y0, x1, y1): its cells walls
seg:
                ldab    1,x
                incb
                ldaa    #CSTRIDE
                mul
                addb    0,x
                adca    #0
                addd    #cells+1
                std     cp
                ldaa    1,x
                cmpa    3,x
                bne     sg_down
                ldaa    2,x             ; across
                suba    0,x
                inca
                ldx     cp
-               ldab    #1
                stab    0,x
                inx
                deca
                bne     -
                rts
sg_down:        ldaa    3,x
                suba    1,x
                inca
                staa    tmp
-               ldx     cp
                ldab    #1
                stab    0,x
                ldd     cp
                addd    #CSTRIDE
                std     cp
                dec     tmp
                bne     -
                rts

; the floor's boxes (see floor_boxes in tools/world.py)
box_tube:       fcb     13,10,19,18     ; a hall: the middle,
box_tw:         fcb     0,10,19,18      ; ... its arms
box_te:         fcb     13,10,31,18
box_tn:         fcb     13,0,19,18
box_ts:         fcb     13,10,19,28
box_up:         fcb     8,1,23,27       ; the plus: its upright part,
box_arm0:       fcb     0,10,23,18      ; ... its west arm (an exit; none),
box_arm1:       fcb     1,10,23,18
box_arme0:      fcb     8,10,31,18      ; ... its east arm
box_arme1:      fcb     8,10,30,18

; draw: the play area from the cells, line by line
draw:
                ldx     #SCREEN
                stx     sp_
                ldx     #cells+CSTRIDE+1
                stx     cp
                clr     line
                clr     cl
                ldab    area            ; the area's rock tile
                aslb
                ldx     #rock_tab
                abx
                ldx     0,x
                stx     rrow
dr_line:        ldaa    cl              ; this line's masks
                ldab    #16
                mul
                addd    #wmask
                std     wline
                addd    #rmask-wmask
                std     rline
                ldab    area            ; ... its wall color
                aslb
                ldaa    line
                lsra
                anda    #1
                aba
                tab
                ldx     #wall_col
                abx
                ldaa    0,x
                staa    wcol
                clr     cx
dr_cell:        ldx     cp
                ldab    0,x
                inx
                stx     cp
                tstb
                beq     dr_floor
                cmpb    #$FF
                beq     dr_rock
                stab    code            ; a wall: (rock & its rock mask & ~its
                andb    #15             ; ... wall mask) | (color & wall mask)
                ldx     wline
                abx
                ldaa    0,x
                staa    wm
                ldab    code
                lsrb
                lsrb
                lsrb
                lsrb
                ldx     rline
                abx
                ldaa    0,x
                staa    tmp
                ldab    cx
                andb    #TILE_W-1
                ldx     rrow
                abx
                ldaa    0,x
                anda    tmp
                ldab    wm
                comb
                stab    tmp
                anda    tmp
                ldab    wm
                andb    wcol
                stab    tmp
                oraa    tmp
                bra     dr_put
dr_rock:        ldab    cx
                andb    #TILE_W-1
                ldx     rrow
                abx
                ldaa    0,x
                bra     dr_put
dr_floor:       clra
dr_put:         ldx     sp_
                staa    0,x
                inx
                stx     sp_
                inc     cx
                ldab    cx
                cmpb    #COLS
                bne     dr_cell
                inc     line            ; the line's end
                ldab    line
                cmpb    #PLAY
                beq     dr_done
                ldd     rrow            ; the rock tile's next row
                addd    #TILE_W
                std     rrow
                ldaa    line            ; (round every TILE_H lines)
-               cmpa    #TILE_H
                bcs     +
                suba    #TILE_H
                bra     -
+               tsta
                bne     +
                ldd     rrow
                subd    #TILE_W*TILE_H
                std     rrow
+               inc     cl
                ldaa    cl
                cmpa    #CY
                beq     +
                ldd     cp              ; (the same row of cells again)
                subd    #COLS
                std     cp
                jmp     dr_line
+               clr     cl              ; (the next row: over the border)
                ldd     cp
                addd    #2
                std     cp
                jmp     dr_line
dr_done:        rts

; bar: the line under the play: the room and the area
bar:
                ldx     #SCREEN+PLAY*32 ; clear it
-               clr     0,x
                inx
                cpx     #SCREEN_END+1
                bne     -
                ldaa    #TXT_ORANGE
                staa    txt_col
                ldx     #TXT_AT(BAR_Y,0)
                ldd     #s_room
                jsr     txt_str
                ldab    room            ; three digits
                ldx     #numbuf
                ldaa    #'0'-1
-               inca
                subb    #100
                bcc     -
                addb    #100
                staa    0,x
                ldaa    #'0'-1
-               inca
                subb    #10
                bcc     -
                addb    #10+'0'
                staa    1,x
                stab    2,x
                clr     3,x
                ldx     #TXT_AT(BAR_Y,5)
                ldd     #numbuf
                jsr     txt_str
                ldx     #TXT_AT(BAR_Y,25)
                ldd     #s_area
                jsr     txt_str
                ldaa    area
                adda    #'A'
                jsr     txt_char
                rts
s_room:         fcc     "ROOM "
                fcb     0
s_area:         fcc     "AREA "
                fcb     0

fx_die:         fcb     30,SND_NOISE    ; a crackle falling away
                fdb     200,20
                fcb     0

#include "gfx.asm"
#include "frame.asm"
#include "sound.asm"
#include "input.asm"
#include "text.asm"
#include "sprite.asm"
#include "sprman.asm"
#include "amos_spr.inc"
#include "world.inc"
                CODE_CHECK

                org     BSS             ; (here: OBJ_SIZE known by now)
objs            rmb     OBJ_SIZE        ; the sprite manager's table: Amos
objs_end:
amos            equ     objs
segw            rmb     2               ; (the barrier mask, shifted out)
dx_             rmb     1               ; (a move: across,
dy_             rmb     1               ; ... down)
numbuf          rmb     4               ; (the room's number, as text)
                BSS_CHECK
