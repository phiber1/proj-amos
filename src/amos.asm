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
CSTRIDE         equ     COLS+2          ; a row of cells, a border of rock round them,
CROW            equ     2*CSTRIDE       ; ... then what's drawn there (see build)
CB_SIZE         equ     CROW*(ROWS+2)
NWALLS          equ     400             ; walls a room may have (listed as built)
WALL_NEW        equ     $80             ; (a wall made, its slot to come)
AW              equ     8               ; Amos's box: pixels across,
AH              equ     12              ; ... lines down
AX_MAX          equ     128-AW          ; (his box's left at the east edge)
AY_MAX          equ     PLAY-AH         ; (its top at the south edge)
INSET           equ     2               ; entering: this far in from the edge
START_X         equ     16              ; the game's start: Amos's place across
DEAD_T          equ     60              ; frames dead before he's back
SPD_NORM        equ     $AB             ; his speed: 2/3 of a pixel a frame,
SPD_FAST        equ     $FF             ; ... fast step: a pixel (all but)
NSHOT           equ     2               ; Amos's shots in flight at most
AIM_T           equ     4               ; frames a shot waits for its way (a
                                        ; ... diagonal's second key)
SHOT_STEPS      equ     4               ; a shot's moves a frame (each a pixel
                                        ; ... across and/or 2 lines down: 4
                                        ; ... pixels, 8 lines a frame)
SHREC           equ     4               ; a shot: on, its point's x, y, direction
SH_ON           equ     0
SH_X            equ     1
SH_Y            equ     2
SH_DIR          equ     3
SH_FLYING       equ     1               ; (SH_ON: flying,
SH_ENDING       equ     2               ; ... at a wall, its last frame,
SH_NEW          equ     3               ; ... just fired: not drawn yet)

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
ax              rmb     1               ; Amos: his box's left pixel,
ay              rmb     1               ; ... top line
dx_             rmb     1               ; (a move: across,
dy_             rmb     1               ; ... down)
cp              rmb     2               ; (building, drawing, touching: a cell,
cx              rmb     1               ; ... a column,
cnt             rmb     1               ; ... a count,
code            rmb     1               ; ... a cell's code,
cl              rmb     1               ; ... a line within a cell,
tmp             rmb     1
t2              rmb     1
dst             rmb     2               ; ... a cell's screen byte,
wptr            rmb     2               ; ... a wall's slot,
rowscr          rmb     2               ; ... its row's screen line,
rockh           rmb     2               ; ... the row's half of the rock tile,
wcur            rmb     6               ; ... the row's lines' wall colors)
                DP_CHECK

                org     LOW
cells           rmb     CB_SIZE         ; the room's cells (see build)
walls           rmb     2*NWALLS        ; (building: the walls, listed)
#include "amos_art.inc"
#include "shots_art.inc"
                LOW_CHECK

; ---------------------------------------------------------------- start
                org     CODE
start:          sei
                lds     #STACK_TOP
                ldaa    #$FF
                staa    P1DDR           ; keyboard column strobes are outputs
                jsr     gfx_init
                clr     sm_band
                clr     deaths
                clr     dead
                clr     respawn
                clr     goto
                clr     steps
                clr     prevjoy
                clr     aiming
                clr     aimdir
                clr     aimrel
                ldx     #shots          ; no shots
                ldab    #NSHOT*SHREC
-               clr     0,x
                inx
                decb
                bne     -
                clr     axf
                clr     ayf
                ldaa    #SPD_NORM
                staa    speed
                ldaa    #$FF            ; (nothing drawn yet: all of the first room)
                staa    drawn_area
                ldaa    #AF_X           ; (nothing of him drawn yet)
                staa    dfr
                staa    frame
                ldaa    #START_ROOM
                staa    room
                ldaa    #START_X        ; in the west arm, the arm's middle (the
                staa    ex              ; ... start: walled off to the west)
                staa    ax
                ldaa    #10*CY+(9*CY-AH)/2
                staa    ey
                staa    ay
                jsr     enter
                jsr     frame_init
loop:           jsr     frame_wait
                if      DEBUG
                tst     goto            ; (the tests: to a room)
                beq     +
                clr     goto
                clr     dead
                clr     respawn
                jsr     enter
+
                endif
                jsr     snd_frame
                jsr     kbd_read
                tst     respawn         ; back after a death
                beq     +
                clr     respawn
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                ldaa    #AF_S
                staa    frame
                bra     lp_draw
+               ldaa    dead
                beq     +
                jsr     dying
                bra     lp_draw
+               jsr     control
lp_draw:        jsr     shots_move
                jsr     amos_draw       ; (the sprite manager: none yet)
                if      DEBUG
                inc     loops           ; (the tests: passes made)
                endif
lp_end:         bra     loop

; ---------------------------------------------------------------- Amos
; walk: the joystick's way at his speed (a fraction of a pixel a frame,
; each axis on its own: diagonals too); his frame by the way he goes;
; through an exit, the next room; a move that would put one of his pixels
; on a wall's: dead, where he stood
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
+               jsr     face            ; his frame (nframe)
                ldaa    dx_             ; out through an exit?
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
wk_move:        ldaa    ax              ; (where he was)
                staa    ox
                ldaa    ay
                staa    oy
                clr     moved
                ldaa    dx_             ; across: a pixel when the fraction
                beq     +               ; ... carries
                ldaa    axf
                adda    speed
                staa    axf
                bcc     +
                ldaa    ax
                adda    dx_
                staa    ax
                inc     moved
+               ldaa    dy_             ; down the same
                beq     +
                ldaa    ayf
                adda    speed
                staa    ayf
                bcc     +
                ldaa    ay
                adda    dy_
                staa    ay
                inc     moved
+               tst     moved
                bne     +
                jmp     try_frame       ; (no move: his frame, if it fits)
+               inc     steps           ; (his feet: a step every 4 pixels)
                jsr     face            ; (and with them his frame)
                ldaa    ax              ; on a wall?
                staa    tx
                ldaa    ay
                staa    ty
                ldaa    nframe
                staa    tf
                jsr     touch
                bcc     wk_place
                ldaa    ox              ; dead: where he stood
                staa    ax
                ldaa    oy
                staa    ay
                ldaa    #DEAD_T
                staa    dead
                inc     deaths
                ldx     #fx_die
                ldaa    #2
                jsr     snd_play
                rts
wk_place:       ldaa    nframe
                staa    frame
wk_done:        rts

; try_frame: his frame nframe, if it fits where he is (a new frame never
; kills him: if it would touch a wall, he keeps the one he has)
try_frame:
                ldaa    nframe
                cmpa    frame
                beq     +
                staa    tf
                ldaa    ax
                staa    tx
                ldaa    ay
                staa    ty
                jsr     touch
                bcs     +
                ldaa    nframe
                staa    frame
+               rts

; face: his frame: standing (facing us) still; walking, each way's two
; frames, changing every 4 pixels
face:
                ldab    steps
                lsrb
                lsrb
                andb    #1              ; (which of the two)
                ldaa    dx_
                beq     fc_ud
                bmi     +
                ldx     #fr_right
                bra     fc_set
+               ldx     #fr_left
                bra     fc_set
fc_ud:          ldaa    dy_
                beq     fc_still
                bmi     +
                ldx     #fr_down
                bra     fc_set
+               ldx     #fr_up
fc_set:         abx
                ldaa    0,x
                staa    nframe
                rts
fc_still:       ldaa    #AF_S
                staa    nframe
                rts
fr_down:        fcb     AF_D0,AF_D1
fr_up:          fcb     AF_U0,AF_U1
fr_right:       fcb     AF_R0,AF_R1
fr_left:        fcb     AF_L0,AF_L1

; dying: the moment dead; then wiped (his blank frame, where he died) and
; back where he came in
dying:
                dec     dead
                bne     +
                ldaa    #AF_X           ; (the blank: drawn this frame)
                staa    frame
                ldaa    #1
                staa    respawn
+               rts

; control: fire held: Amos planted (facing us), a shot on each new press
; of fire or of a direction while the other is down; fire up: he walks.
; A shot's way is gathered for AIM_T frames from the press that starts it
; (a diagonal's two keys, never quite pressed together, make one diagonal
; shot) and kept though the keys are let go; a new press after they were
; let go sends it at once and starts the next; letting fire go sends it
; too.  No tap is lost.
DIRS            equ     J_UP|J_DOWN|J_LEFT|J_RIGHT
control:
                ldaa    joy
                tab
                eorb    prevjoy         ; (the new presses)
                andb    joy
                staa    prevjoy
                stab    newkeys
                bita    #J_FIRE
                bne     ct_fire
                tst     aiming          ; fire let go: a shot gathering goes
                beq     +
                clr     aiming
                ldaa    aimdir
                jsr     shoot
+               jmp     walk
ct_fire:        ldaa    #AF_S
                staa    nframe
                jsr     try_frame
                ldaa    joy
                anda    #DIRS
                staa    tmp             ; (the way held now)
                tst     aiming
                beq     ct_idle
                tsta                    ; gathering: the keys let go?
                bne     +
                inc     aimrel
+               ldab    newkeys         ; a new press after they were: this
                andb    #DIRS           ; ... one goes, the next starts
                beq     +
                tst     aimrel
                beq     +
                ldaa    aimdir
                jsr     shoot
                ldaa    joy
                anda    #DIRS
                bra     ct_start
+               ldaa    aimdir          ; (more keys: the same shot)
                oraa    tmp
                staa    aimdir
                dec     aiming
                bne     ct_done
                jmp     shoot           ; (its time: it goes)
ct_idle:        ldab    newkeys         ; a new press of fire or a way, the
                andb    #J_FIRE|DIRS    ; ... other down too: a shot starts
                beq     ct_done
                ldaa    tmp
                beq     ct_done         ; (fire alone: nothing)
ct_start:       staa    aimdir
                clr     aimrel
                ldaa    #AIM_T
                staa    aiming
ct_done:        rts

; shoot: a shot the joystick's way (A: its direction bits), if one's free
; and its start (just past Amos's outline) is clear
shoot:
                ldx     #dir_of
                tab
                abx
                ldab    0,x
                cmpb    #$FF
                beq     sh_none         ; (left and right at once, say)
                stab    sdir            ; (its direction, 0-7: N, NE, E ...)
                ldx     #shots
                ldaa    #NSHOT
-               tst     SH_ON,x
                beq     +
                inx
                inx
                inx
                inx
                deca
                bne     -
sh_none:        rts                     ; (all in flight)
+               stx     shp
                ldx     #shot_ox        ; its point: from Amos's middle, out
                ldab    sdir            ; ... his way (shot_ox, shot_oy)
                abx
                ldaa    ax
                adda    #AW/2
                adda    0,x
                staa    t2              ; (x)
                ldab    ay
                addb    #AH/2
                addb    8,x             ; (shot_oy; y)
                ldaa    t2
                pshb
                psha
                ldx     shp             ; (its tip, for the test)
                ldaa    sdir
                staa    SH_DIR,x
                pula
                pulb
                pshb
                psha
                jsr     tip
                jsr     on_screen       ; out of the play area, or in a wall: none
                pula
                pulb
                bcs     sh_none
                ldx     shp
                staa    SH_X,x
                stab    SH_Y,x
                ldaa    sdir
                staa    SH_DIR,x
                ldaa    #SH_NEW         ; (first drawn a step out: it starts
                staa    SH_ON,x         ; ... over Amos)
                inc     fired           ; (the tests: shots fired)
                ldx     #fx_zap
                ldaa    #1
                jmp     snd_play

; tip: A = x, B = y, a shot's point (shp: the shot) -> its tip's
tip:
                pshb
                ldx     shp
                ldab    SH_DIR,x
                ldx     #tip_ox
                abx
                pulb
                adda    0,x
                addb    8,x
                rts

; on_screen: A = x, B = y (a shot's point): carry set if it's off the play
; area (or too near its edge for the shot's shape) or on a wall or rock
on_screen:
                cmpa    #4
                bcs     os_no
                cmpa    #128-4
                bcc     os_no
                cmpb    #4
                bcs     os_no
                cmpb    #PLAY-4
                bcc     os_no
                psha
                pshb
                jsr     point
                pulb
                pula
                rts
os_no:          sec
                rts

; point: A = x, B = y: carry set if that pixel is a wall's or rock's
point:
                staa    t2
                pshb                    ; the cell row: y * 171 / 1024
                ldaa    #171
                mul
                lsra
                lsra
                staa    tmp             ; (row)
                ldab    #6
                mul
                stab    cl
                pulb
                subb    cl
                stab    cl              ; (the line in it)
                ldab    tmp
                incb
                ldaa    #CROW
                mul
                addd    #cells+1
                std     cp
                ldab    t2
                lsrb
                lsrb
                ldx     cp
                abx
                ldab    0,x
                jsr     solid           ; (the cell's solid pixels on that line)
                ldab    t2
                andb    #3
                ldx     #pix_bits
                abx
                anda    0,x
                beq     +
                sec
                rts
+               clc
                rts
pix_bits:       fcb     $C0,$30,$0C,$03

; shots_move: each shot in flight: erased, moved (step by step, gone at a
; wall or the play area's edge), drawn
shots_move:
                ldx     #shots
                stx     shp
sv_next:        ldx     shp
                ldaa    SH_ON,x
                bne     +
                jmp     sv_skip
+               cmpa    #SH_ENDING
                bne     +
                jsr     shot_xor_at     ; (at the wall a frame: now gone)
                ldx     shp
                clr     SH_ON,x
                jmp     sv_skip
+               ldab    SH_ON,x         ; (where it was: just fired, not
                stab    sv_new          ; ... drawn there)
                ldab    #SH_FLYING
                stab    SH_ON,x
                ldaa    SH_X,x
                staa    sv_ox
                ldaa    SH_Y,x
                staa    sv_oy
                ldx     shp
                ldab    SH_DIR,x
                ldx     #dir_dx
                abx
                ldaa    0,x
                staa    sdx
                ldaa    8,x             ; (dir_dy)
                staa    sdy
                ldaa    #SHOT_STEPS
                staa    sstep
sv_step:        ldx     shp
                ldaa    SH_X,x
                adda    sdx
                staa    SH_X,x
                ldab    SH_Y,x
                addb    sdy
                stab    SH_Y,x
                jsr     tip             ; (its tip: gone when that meets a wall)
                jsr     on_screen
                bcc     +
                ldx     shp             ; its tip at a wall (or the edge): back
                ldaa    SH_X,x          ; ... a step, drawn there against it
                suba    sdx             ; ... this frame, gone the next
                staa    SH_X,x
                ldab    SH_Y,x
                subb    sdy
                stab    SH_Y,x
                ldaa    #SH_ENDING
                staa    SH_ON,x
                ldaa    sdy             ; (half a step down, the lines being
                asra                    ; ... 2 a step: flush with the wall
                beq     sv_drawj        ; ... if that's clear too)
                adda    SH_Y,x
                tab
                ldaa    SH_X,x
                pshb
                jsr     tip
                jsr     on_screen
                pulb
                bcs     sv_drawj
                ldx     shp
                stab    SH_Y,x
sv_drawj:       jmp     sv_draw
+               dec     sstep
                bne     sv_step
sv_draw:        jsr     shot_xor_at     ; drawn where it is, then erased
sv_old:         ldaa    sv_new          ; (just fired: nothing to erase)
                cmpa    #SH_NEW
                beq     sv_skip
                ldaa    sv_ox           ; ... where it was (never missing
                staa    sx_x            ; ... in between: the beam always
                ldaa    sv_oy           ; ... sees it somewhere)
                staa    sx_y
                jsr     shot_xor
sv_skip:        ldx     shp
                inx
                inx
                inx
                inx
                stx     shp
                cpx     #shots+NSHOT*SHREC
                beq     +
                jmp     sv_next
+               rts

; shots_clear: every shot in flight erased and gone (leaving a room)
shots_clear:
                ldx     #shots
                stx     shp
-               ldx     shp
                ldaa    SH_ON,x
                beq     +
                cmpa    #SH_NEW         ; (just fired: not drawn)
                beq     ++
                jsr     shot_xor_at
+               ldx     shp
                clr     SH_ON,x
+               ldx     shp
                inx
                inx
                inx
                inx
                stx     shp
                cpx     #shots+NSHOT*SHREC
                bne     -
                rts

; shot_xor: the shot at shp, XORed on (drawn) or off (erased) at (sx_x,
; sx_y): its shape for its direction (pre-shifted: tools/art.py),
; centered there; shot_xor_at: at its point
shot_xor_at:
                ldx     shp
                ldaa    SH_X,x
                staa    sx_x
                ldaa    SH_Y,x
                staa    sx_y
shot_xor:
                ldx     shp
                ldab    SH_DIR,x
                ldx     #shot_half
                abx
                ldaa    0,x             ; (half its width, height)
                ldab    8,x
                stab    t2
                nega
                adda    sx_x            ; its box's left pixel,
                ldab    sx_y
                subb    t2              ; ... top line
                pshb
                psha
                anda    #3              ; its data: (direction*4 + shift) rows
                staa    tmp
                ldx     shp
                ldaa    SH_DIR,x
                asla
                asla
                adda    tmp
                ldab    #SHOT_ROWS*3
                mul
                addd    #shot_pre
                std     wptr
                pula                    ; its screen byte
                pulb
                lsra
                lsra
                staa    tmp
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldab    tmp
                abx
                stx     dst
                ldab    #SHOT_ROWS
                stab    cnt
sx_row:         ldx     wptr
                ldd     0,x
                std     arow
                ldaa    2,x
                staa    arow+2
                inx
                inx
                inx
                stx     wptr
                ldx     dst
                ldaa    0,x
                eora    arow
                staa    0,x
                ldaa    1,x
                eora    arow+1
                staa    1,x
                ldaa    2,x
                eora    arow+2
                staa    2,x
                ldab    #32
                abx
                stx     dst
                dec     cnt
                bne     sx_row
                rts

; a direction's bits (J_UP 1, J_DOWN 2, J_LEFT 4, J_RIGHT 8) -> 0-7
; (N, NE, E, SE, S, SW, W, NW); $FF: none
dir_of:         fcb     $FF,0,4,$FF,6,7,5,$FF,2,1,3,$FF,$FF,$FF,$FF,$FF
dir_dx:         fcb     0,1,1,1,0,-1,-1,-1      ; (a step across,
dir_dy:         fcb     -2,-2,0,2,2,2,0,-2      ; ... down: lines)
tip_ox:         fcb     0,2,3,2,0,-2,-3,-2      ; a shot's tip from its point (the
tip_oy:         fcb     -3,-2,0,2,3,2,0,-2      ; ... wall test's: none of it in a wall)
shot_ox:        fcb     0,1,5,1,0,-1,-5,-1      ; a new shot's point from Amos's
shot_oy:        fcb     -2,-2,0,2,2,2,0,-2      ; ... middle (the part over him:
                                                ; ... his drawing, after the
                                                ; ... shots', covers it): its
                                                ; ... first step brings it out
                                                ; ... just clear of him

; amos_draw: Amos as he is (frame `frame` at ax, ay) where he was drawn
; (dfr at dax, day): row by row down the lines either covers, his old
; pixels erased and his new ones drawn (each frame pre-shifted: tools/art.py:
; a row's 3 bytes, the pixels kept, then his); nothing else touched
amos_draw:
                ldaa    frame           ; (no change: nothing to do)
                cmpa    dfr
                bne     +
                ldaa    ax
                cmpa    dax
                bne     +
                ldaa    ay
                cmpa    day
                bne     +
                rts
+               ldaa    dax             ; where he was: his data, screen byte
                ldab    day
                psha
                ldaa    dfr
                jsr     ad_where
                stx     op_
                ldd     wptr
                std     od_
                ldaa    ax              ; where he is
                ldab    ay
                psha
                ldaa    frame
                jsr     ad_where
                stx     np_
                ldd     wptr
                std     nd_
                ldaa    day             ; the rows: line by line from the
                suba    ay              ; ... higher top, each from its own
                bcs     +               ; ... (the lower one waits)
                staa    oskip           ; (he's moved up: the old is lower)
                clr     nskip
                bra     ++
+               nega
                staa    nskip           ; (down: the new is lower)
                clr     oskip
+               ldaa    #12
                staa    orows
                staa    nrows
                adda    oskip
                adda    nskip
                staa    cnt
ad_row:         tst     oskip           ; his old row: erased
                beq     +
                dec     oskip
                bra     ad_new
+               tst     orows
                beq     ad_new
                dec     orows
                ldx     od_
                ldd     0,x
                std     arow
                ldaa    2,x
                staa    arow+2
                ldab    #6
                abx
                stx     od_
                ldx     op_
                ldaa    0,x
                anda    arow
                staa    0,x
                ldaa    1,x
                anda    arow+1
                staa    1,x
                ldaa    2,x
                anda    arow+2
                staa    2,x
                ldab    #32
                abx
                stx     op_
ad_new:         tst     nskip           ; his new row: drawn
                beq     +
                dec     nskip
                bra     ad_next
+               tst     nrows
                beq     ad_next
                dec     nrows
                ldx     nd_
                ldd     0,x
                std     arow
                ldaa    2,x
                staa    arow+2
                ldd     3,x
                std     akeep
                ldaa    5,x
                staa    akeep+2
                ldab    #6
                abx
                stx     nd_
                ldx     np_
                ldaa    0,x
                anda    arow
                oraa    akeep
                staa    0,x
                ldaa    1,x
                anda    arow+1
                oraa    akeep+1
                staa    1,x
                ldaa    2,x
                anda    arow+2
                oraa    akeep+2
                staa    2,x
                ldab    #32
                abx
                stx     np_
ad_next:        dec     cnt
                beq     +
                jmp     ad_row
+
                ldaa    frame           ; (drawn so)
                staa    dfr
                ldaa    ax
                staa    dax
                ldaa    ay
                staa    day
                rts

; ad_where: A = a frame, B = his top line, his left pixel on the stack
; (pulled) -> X his top row's first screen byte, wptr the frame's data
; at his shift
ad_where:
                staa    tmp             ; (the frame)
                tsx
                ldaa    2,x             ; (the left pixel, under the return)
                staa    t2
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldab    t2
                lsrb
                lsrb
                abx
                stx     dst
                ldaa    tmp             ; (frame*4 + shift) * 72
                asla
                asla
                ldab    t2
                andb    #3
                aba
                ldab    #AF_SIZE/4
                mul
                addd    #amos_pre
                std     wptr
                ldx     dst
                pula                    ; (the return; the pixel off the stack)
                pulb
                ins
                pshb
                psha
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
lv_go:          jmp     enter

; enter: the room `room`, Amos at (ex, ey)
enter:
                jsr     shots_clear
                ldaa    #AF_X           ; (his blank where he is: the new room
                staa    frame           ; ... draws over it where it differs,
                jsr     amos_draw       ; ... the rest stays floor)
                jsr     build
                jsr     draw
                jsr     bar
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                ldaa    #AF_S
                staa    frame
                ldaa    room            ; (the test's log: the room)
                DBGA
                rts

; touch: carry set if Amos in frame tf at (tx, ty) would have a pixel on a
; wall's or rock's: each of his 12 rows, each of the 3 bytes it covers,
; his pixels there against the cells' solid ones
touch:
                ldab    ty              ; his top line: its cell row, its line
                clra
-               cmpb    #CY
                bcs     +
                subb    #CY
                inca
                bra     -
+               stab    cl
                tab                     ; the row's first cell
                ldaa    #CROW
                incb
                mul
                addd    #cells+1
                std     cp
                ldab    tx
                lsrb
                lsrb
                ldx     cp
                abx
                stx     cp
                ldaa    tf              ; his pixels: (frame*4 + shift) * 72
                asla
                asla
                ldab    tx
                andb    #3
                aba
                ldab    #AF_SIZE/4
                mul
                addd    #amos_pre
                std     wptr
                ldaa    #AH
                staa    cnt
tc_line:        ldx     cp
                ldab    0,x
                jsr     solid
                ldx     wptr
                tab
                andb    0,x             ; (solid & ~kept: his)
                cba
                bne     tc_hit
                ldx     cp
                ldab    1,x
                jsr     solid
                ldx     wptr
                tab
                andb    1,x
                cba
                bne     tc_hit
                ldx     cp
                ldab    2,x
                jsr     solid
                ldx     wptr
                tab
                andb    2,x
                cba
                bne     tc_hit
                ldd     wptr            ; the next row
                addd    #6
                std     wptr
                inc     cl
                ldaa    cl
                cmpa    #CY
                bne     +
                clr     cl
                ldd     cp
                addd    #CROW
                std     cp
+               dec     cnt
                bne     tc_line
                clc
                rts
tc_hit:         sec
                rts

; solid: B = a cell's code -> A = its solid pixels on line cl
solid:
                tstb
                bne     +
                clra                    ; floor
                rts
+               cmpb    #$FE
                bcs     +
                ldaa    #$FF            ; rock (and the edge)
                rts
+               ldaa    #12             ; a wall: its slot's masks on line
                mul                     ; ... cl (rock & ~wall, wall: OR'd
                addd    #wents-12       ; ... the solid pixels)
                std     sl_ptr
                ldab    cl
                ldx     sl_ptr
                abx
                ldaa    0,x
                oraa    6,x
                rts

; ---------------------------------------------------------------- a room
; The cells: row by row (a border of rock round them), each row its 34
; new codes then the 34 drawn last (CROW bytes a row), so a cell and the
; one drawn there before are 34 apart: two compared at a time.  A code:
; 0 floor, $FF rock, $FE the screen's edge (rock), else a wall (its rock
; neighbors high, its wall neighbors low: see tools/world.py); 1 while
; building.

; build: room's new codes: all rock; the floor's boxes, each with a ring
; of walls round it (the rock touching it, diagonals too); the barrier
; segments; then the walls' codes (from the list of them made meanwhile)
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
                ldx     #cells          ; all rock: the edge round it, then inside
                ldd     #$FEFE
                jsr     fill_row
                ldx     #cells+(ROWS+1)*CROW
                jsr     fill_row
                ldx     #cells+CROW
                ldaa    #ROWS
                staa    cnt
-               ldd     #$FEFF
                std     0,x
                ldd     #$FFFF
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
                ldd     #$FFFE
                std     32,x
                ldab    #CROW
                abx
                dec     cnt
                bne     -
                ldx     #walls          ; no walls listed yet
                stx     wl_end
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
                beq     bd_segs
                ldx     #box_ts
                jsr     box
                bra     bd_segs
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
                bra     bd_segs
+               ldx     #box_arme0
                jsr     box
bd_segs:        ldx     rp              ; the barrier segments
                ldd     R_SEGS,x
                std     segw
                ldx     #seg_tab
                stx     wptr            ; (the segment, as we go)
                ldaa    #12
                staa    cnt
bs_next:        lsr     segw            ; (bit 0 first: segment 0)
                ror     segw+1
                bcc     bs_skip
                ldx     wptr
                jsr     seg
bs_skip:        ldx     wptr
                inx
                inx
                inx
                inx
                stx     wptr
                dec     cnt
                bne     bs_next
                ldx     #walls          ; the walls' codes
                stx     cp
bc_next:        ldx     cp
                cpx     wl_end
                beq     bc_done
                ldx     0,x             ; (X: the wall's up neighbor)
                ldaa    CROW,x          ; (made floor by a later box: not
                cmpa    #WALL_NEW       ; ... a wall now)
                bne     bc_skip
                clrb                    ; its code: rock neighbors high,
                ldaa    CROW-1,x        ; ... wall neighbors low (left,
                beq     +               ; ... right, up, down)
                cmpa    #$FE
                bcs     bc_lw
                orab    #$80
                bra     +
bc_lw:          orab    #$08
+               ldaa    CROW+1,x
                beq     +
                cmpa    #$FE
                bcs     bc_rw
                orab    #$40
                bra     +
bc_rw:          orab    #$04
+               ldaa    0,x
                beq     +
                cmpa    #$FE
                bcs     bc_uw
                orab    #$20
                bra     +
bc_uw:          orab    #$02
+               ldaa    2*CROW,x
                beq     +
                cmpa    #$FE
                bcs     bc_dw
                orab    #$10
                bra     +
bc_dw:          orab    #$01
+               stx     tmpx            ; (its slot)
                ldx     #wslot
                abx
                ldab    0,x
                ldx     tmpx
                stab    CROW,x
bc_skip:        ldx     cp
                inx
                inx
                stx     cp
                bra     bc_next
bc_done:        rts

; fill_row: X = a row, D = a pair of bytes: its 34 cells them
fill_row:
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
                std     32,x
                rts

; wall: X = a cell: a wall if it's rock (marked WALL_NEW, listed: its up
; neighbor's address)
wall:
                ldaa    0,x
                cmpa    #$FF
                bne     +
                ldaa    #WALL_NEW
                staa    0,x
                stx     tmpx
                ldd     tmpx
                subd    #CROW
                ldx     wl_end
                std     0,x
                inx
                inx
                stx     wl_end
                ldx     tmpx
+               rts

; at: A = column, B = row -> X = their cell
at:
                incb                    ; (past the edge: -1 is the border)
                inca
                pshb
                psha
                ldaa    #CROW
                mul
                addd    #cells
                std     tmpx
                pula
                pulb
                ldx     tmpx
                pshb
                tab
                abx
                pulb
                decb
                rts

; box: X = a box (x0, y0, x1, y1 in cells): floor; then the ring round it
; walls (those of its cells still rock)
box:
                stx     bxp
                ldaa    0,x
                ldab    1,x
                jsr     at
                stx     cp
                ldx     bxp
                ldaa    2,x             ; across: x1 - x0 + 1
                suba    0,x
                inca
                staa    cx
                ldaa    3,x             ; down
                suba    1,x
                inca
                staa    tmp
bx_row:         ldx     cp
                ldab    cx              ; (an odd one first, then pairs)
                lsrb
                bcc     +
                clr     0,x
                inx
                tstb
                beq     ++
+               pshb
                ldd     #0
                pulb                    ; (B: pairs; A: 0)
-               clr     0,x
                clr     1,x
                inx
                inx
                decb
                bne     -
+               ldd     cp
                addd    #CROW
                std     cp
                dec     tmp
                bne     bx_row
                ldx     bxp             ; the ring: the rows above and below
                ldaa    0,x
                deca
                ldab    1,x
                decb
                jsr     at
                jsr     ring_row
                ldx     bxp
                ldaa    0,x
                deca
                ldab    3,x
                incb
                jsr     at
                jsr     ring_row
                ldx     bxp             ; ... the columns left and right
                ldaa    0,x
                deca
                ldab    1,x
                jsr     at
                jsr     ring_col
                ldx     bxp
                ldaa    2,x
                inca
                ldab    1,x
                jsr     at
                jmp     ring_col
ring_row:       stx     cp              ; (x1 - x0 + 3 cells across)
                ldx     bxp
                ldaa    2,x
                suba    0,x
                adda    #3
                staa    cnt
-               ldx     cp
                jsr     wall
                inx
                stx     cp
                dec     cnt
                bne     -
                rts
ring_col:       stx     cp              ; (y1 - y0 + 1 cells down)
                ldx     bxp
                ldaa    3,x
                suba    1,x
                inca
                staa    cnt
-               ldx     cp
                jsr     wall
                ldab    #CROW
                abx
                stx     cp
                dec     cnt
                bne     -
                rts

; seg: X = a barrier segment (x0, y0, x1, y1): its cells walls (floor
; till now: listed when made walls)
seg:
                stx     bxp
                ldaa    0,x
                ldab    1,x
                jsr     at
                stx     cp
                ldx     bxp
                ldaa    1,x
                cmpa    3,x
                bne     sg_down
                ldaa    2,x             ; across
                suba    0,x
                inca
                staa    cnt
-               ldx     cp
                jsr     sg_cell
                inx
                stx     cp
                dec     cnt
                bne     -
                rts
sg_down:        ldaa    3,x
                suba    1,x
                inca
                staa    cnt
-               ldx     cp
                jsr     sg_cell
                ldab    #CROW
                abx
                stx     cp
                dec     cnt
                bne     -
                rts
sg_cell:        ldaa    0,x             ; (a crossing: listed once)
                cmpa    #WALL_NEW
                beq     +
                ldaa    #$FF
                staa    0,x
                jmp     wall
+               rts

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

; draw: the cells whose code isn't what's drawn there, drawn (another
; area: all of them).  Row by row, two cells compared at a time.
draw:
                ldaa    area            ; another area: forget what's drawn
                cmpa    drawn_area
                beq     dw_same
                staa    drawn_area
                ldx     #cells+CSTRIDE
                ldab    #ROWS+2
                ldaa    #$FD            ; (no code)
-               pshb
                ldab    #CSTRIDE
-               staa    0,x
                inx
                decb
                bne     -
                ldab    #CSTRIDE
                abx
                pulb
                decb
                bne     --
dw_same:        ldab    area            ; the area's rock and wall colors
                aslb
                ldx     #rock_tab
                abx
                ldx     0,x
                stx     rock0
                ldab    area
                aslb
                ldx     #wall_col
                abx
                ldaa    0,x             ; the lines' wall colors: a row of
                ldab    1,x             ; ... cells starting an even pair
                staa    wce             ; ... of lines (even rows), and odd
                staa    wce+1
                stab    wce+2
                stab    wce+3
                staa    wce+4
                staa    wce+5
                stab    wco
                stab    wco+1
                staa    wco+2
                staa    wco+3
                stab    wco+4
                stab    wco+5
                ldx     #SCREEN
                stx     rowscr
                ldx     #cells+CROW+1
                clr     cy_
dw_row:         stx     cp
                ldab    cy_             ; this row's rock tile half, colors
                andb    #1
                beq     +
                ldd     rock0
                addd    #6*TILE_W
                std     rockh
                ldx     #wco
                bra     ++
+               ldd     rock0
                std     rockh
                ldx     #wce
+               ldd     0,x
                std     wcur
                ldd     2,x
                std     wcur+2
                ldd     4,x
                std     wcur+4
                ldx     cp
                ldd     0,x
                subd    34,x
                beq     +
                ldab    #0
                jsr     pair
+
                ldd     2,x
                subd    36,x
                beq     +
                ldab    #2
                jsr     pair
+
                ldd     4,x
                subd    38,x
                beq     +
                ldab    #4
                jsr     pair
+
                ldd     6,x
                subd    40,x
                beq     +
                ldab    #6
                jsr     pair
+
                ldd     8,x
                subd    42,x
                beq     +
                ldab    #8
                jsr     pair
+
                ldd     10,x
                subd    44,x
                beq     +
                ldab    #10
                jsr     pair
+
                ldd     12,x
                subd    46,x
                beq     +
                ldab    #12
                jsr     pair
+
                ldd     14,x
                subd    48,x
                beq     +
                ldab    #14
                jsr     pair
+
                ldd     16,x
                subd    50,x
                beq     +
                ldab    #16
                jsr     pair
+
                ldd     18,x
                subd    52,x
                beq     +
                ldab    #18
                jsr     pair
+
                ldd     20,x
                subd    54,x
                beq     +
                ldab    #20
                jsr     pair
+
                ldd     22,x
                subd    56,x
                beq     +
                ldab    #22
                jsr     pair
+
                ldd     24,x
                subd    58,x
                beq     +
                ldab    #24
                jsr     pair
+
                ldd     26,x
                subd    60,x
                beq     +
                ldab    #26
                jsr     pair
+
                ldd     28,x
                subd    62,x
                beq     +
                ldab    #28
                jsr     pair
+
                ldd     30,x
                subd    64,x
                beq     +
                ldab    #30
                jsr     pair
+
                ldd     rowscr
                addd    #CY*32
                std     rowscr
                ldx     cp
                ldab    #CROW
                abx
                inc     cy_
                ldaa    cy_
                cmpa    #ROWS
                beq     +
                jmp     dw_row
+               rts

; pair: X = a row's cells, B = a column (even): those two drawn where
; they've changed; X kept
pair:
                stx     pr_x
                abx
                stab    cx
                jsr     cell
                inc     cx
                inx
                jsr     cell
                ldx     pr_x
                rts

; cell: X = a cell, cx its column: drawn if it's changed; X kept
cell:
                ldaa    0,x
                cmpa    CSTRIDE,x
                bne     +
                rts
+               staa    CSTRIDE,x       ; (now drawn)
                stx     cl_x
                ldx     rowscr          ; its screen byte
                ldab    cx
                abx
                stx     dst
                tsta
                bne     +
                clr     0,x             ; floor
                clr     32,x
                clr     64,x
                clr     96,x
                clr     128,x
                clr     160,x
                ldx     cl_x
                rts
+               ldab    cx              ; (its rock: the tile's column)
                andb    #TILE_W-1
                ldx     rockh
                abx
                cmpa    #$FE
                bcs     cl_wall
                ldaa    0,x             ; rock
                ldab    TILE_W,x
                pshb
                psha
                ldaa    2*TILE_W,x
                ldab    3*TILE_W,x
                pshb
                psha
                ldaa    4*TILE_W,x
                ldab    5*TILE_W,x
                ldx     dst
                staa    128,x
                stab    160,x
                pula
                pulb
                staa    64,x
                stab    96,x
                pula
                pulb
                staa    0,x
                stab    32,x
                ldx     cl_x
                rts
cl_wall:        ldaa    5*TILE_W,x      ; a wall: (rock & rock mask & ~wall
                psha                    ; ... mask) | (color & wall mask),
                ldaa    4*TILE_W,x      ; ... its slot's masks (wents)
                psha
                ldaa    3*TILE_W,x
                psha
                ldaa    2*TILE_W,x
                psha
                ldaa    TILE_W,x
                psha
                ldaa    0,x
                psha
                ldx     cl_x
                ldaa    0,x             ; (its slot)
                ldab    #12
                mul
                addd    #wents-12
                std     wptr
                ldx     wptr
                pula                    ; (the colors' bits and the rock's are
                anda    0,x             ; ... apart: ABA is an OR)
                ldab    wcur
                andb    6,x
                aba
                staa    wbuf
                pula
                anda    1,x
                ldab    wcur+1
                andb    7,x
                aba
                staa    wbuf+1
                pula
                anda    2,x
                ldab    wcur+2
                andb    8,x
                aba
                staa    wbuf+2
                pula
                anda    3,x
                ldab    wcur+3
                andb    9,x
                aba
                staa    wbuf+3
                pula
                anda    4,x
                ldab    wcur+4
                andb    10,x
                aba
                staa    wbuf+4
                pula
                anda    5,x
                ldab    wcur+5
                andb    11,x
                aba
                ldx     dst
                staa    160,x
                ldaa    wbuf
                staa    0,x
                ldaa    wbuf+1
                staa    32,x
                ldaa    wbuf+2
                staa    64,x
                ldaa    wbuf+3
                staa    96,x
                ldaa    wbuf+4
                staa    128,x
                ldx     cl_x
                rts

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

fx_zap:         fcb     5,SND_TONE      ; a muon-shim: a quick rising zip (a
                fdb     900,-60         ; ... placeholder; a tone's CPU cost is
                                        ; ... about 128 / HALF: keep HALF high)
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
#include "world.inc"
                CODE_CHECK

                org     BSS             ; (here: OBJ_SIZE known by now)
ex              rmb     1               ; Amos: where he came in (and comes
ey              rmb     1               ; ... back after a death),
ox              rmb     1               ; ... where he was a move ago,
oy              rmb     1
axf             rmb     1               ; ... his place's fractions,
ayf             rmb     1
speed           rmb     1               ; ... his speed (a fraction a frame),
frame           rmb     1               ; ... his frame (AF_*),
nframe          rmb     1               ; ... the frame he'd have,
dfr             rmb     1               ; ... as drawn: frame, place,
dax             rmb     1
day             rmb     1
tx              rmb     1               ; (touch: where, which frame,
ty              rmb     1
tf              rmb     1
op_             rmb     2               ; ... drawing him: where he was,
od_             rmb     2               ; ... his data there,
np_             rmb     2               ; ... where he is,
nd_             rmb     2               ; ... his data,
oskip           rmb     1               ; ... rows to go, each,
nskip           rmb     1
orows           rmb     1
nrows           rmb     1
arow            rmb     4               ; ... a row: the pixels kept,
akeep           rmb     4               ; ... his)
moved           rmb     1               ; ... (moved this frame),
steps           rmb     1               ; ... frames he's moved (his feet),
dead            rmb     1               ; ... frames till he's back (0: alive),
respawn         rmb     1               ; ... (back next frame)
deaths          rmb     1               ; (deaths: for the tests)
goto            rmb     1               ; (the tests: non-zero, enter room at ex, ey)
loops           rmb     1               ; (the tests: the main loop's passes)
fired           rmb     1               ; (the tests: shots fired)
tc_m0           rmb     1               ; (touch: the first byte's pixels,
tc_m1           rmb     1               ; ... the last's, the bytes after
tc_n            rmb     1               ; ... the first,
tcx             rmb     2               ; ... a byte)
tmpx            rmb     2               ; (building: scratch,
bxp             rmb     2               ; ... a box,
wl_end          rmb     2               ; ... the walls' list's end,
segw            rmb     2               ; ... the barrier mask, shifted out)
cy_             rmb     1               ; (drawing: the row,
rock0           rmb     2               ; ... the area's rock tile,
wce             rmb     6               ; ... wall colors, a row's lines: even
wco             rmb     6               ; ... rows, odd,
pr_x            rmb     2               ; ... scratch)
cl_x            rmb     2
drawn_area      rmb     1               ; the area drawn ($FF: none)
numbuf          rmb     4               ; (the room's number, as text)
prevjoy         rmb     1               ; the joystick last frame
aiming          rmb     1               ; frames till a shot goes (0: none)
newkeys         rmb     1               ; (the joystick's new presses)
aimdir          rmb     1               ; a gathering shot's way (direction bits),
aimrel          rmb     1               ; ... its keys let go since (non-zero)
sl_ptr          rmb     2               ; (solid: a wall's masks)
shots           rmb     NSHOT*SHREC     ; Amos's shots
shp             rmb     2               ; (a shot,
sdx             rmb     1               ; ... its step across,
sdy             rmb     1               ; ... down,
sstep           rmb     1               ; ... steps left this frame,
sdir            rmb     1               ; ... a new one's direction,
sv_ox           rmb     1               ; ... where one was,
sv_new          rmb     1               ; ... (just fired),
sv_oy           rmb     1
sx_x            rmb     1               ; ... where one's drawn)
sx_y            rmb     1
wbuf            rmb     5               ; (drawing a wall: its lines)
                BSS_CHECK
