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
#ifndef RATE
#define RATE 60                         /* updates a second: 60 (normal); 30 tried, set aside:
                                           its sounds ran slow (SND_CLOCK), its shots started far */
#endif
#define UPDATE (60/RATE)                /* (frames a pass: 2 or 1) */
#if UPDATE > 1
#define SND_CLOCK 1                     /* (30 a second: the sounds stepped by the frame clock;
                                           at 60 a step a pass, no catching up: Mark's rule;
                                           by the clock a long pass skipped a slide's steps) */
#endif
#define SND_PW 1                        /* pulse-width tones: plucks (the jingles) */
#define SND_MIX 1                       /* noise with a tone in it: the death */
#define OBJ_EXTRA 4                     /* a robot's own bytes: see R_TYPE */
#define SPR_ART_ONLY 1                  /* (the engine's mono entries, txt_str2: */
#define TXT_NO_STR2 1                   /* ... never called here, left out) */
#include "layout.inc"

; (the tests' profile: each stage of a pass timed, the longest pass's
; kept; a pass that enters a room, respawns or dies not counted)
                ifndef  PROFILE
PROFILE         equ     0               ; (the profiler: make run CPPDEFS="-DPROFILE=1")
                endif
PROF            macro   N
                if      PROFILE
                ldd     FRC
                std     prof+N
                endif
                endm
PSKIP           macro
                if      PROFILE
                inc     pskip
                endif
                endm

COLS            equ     32              ; a room: cells across,
ROWS            equ     29              ; ... down,
CY              equ     6               ; ... a cell's lines
PLAY            equ     ROWS*CY         ; 174 lines of play; the bar under them
BAR_Y           equ     180             ; the bar's text line
CSTRIDE         equ     COLS+2          ; a row of cells, a border of rock round them,
CROW            equ     2*CSTRIDE       ; ... then what's drawn there (see build)
CB_SIZE         equ     CROW*(ROWS+2)
NWALLS          equ     160             ; walls a room may list as it's built (the
                                        ; ... world's most: MAX_WALLS, checked)
WALL_NEW        equ     $80             ; (a wall made, its slot to come)
AW              equ     8               ; Amos's box: pixels across,
AW_LINES        equ     13              ; (drawing him: lines a move covers)
AH              equ     12              ; ... lines down
AX_MAX          equ     128-AW          ; (his box's left at the east edge)
AY_MAX          equ     PLAY-AH         ; (its top at the south edge)
INSET           equ     2               ; entering: this far in from the edge
START_X         equ     16              ; the game's start: Amos's place across
HAZE_T          equ     900             ; HAZE: frames in a room before his alarm (15 s),
HAZE_WARN       equ     5*A_Q+120       ; ... from it till he comes (the alarm, 2 s),
QM_WAIT         equ     120             ; ... a question mark's alarm: 2 s after it,
HAZE_FRZ        equ     120             ; ... stunned by a shot (2 s)
                ifndef  HAZE_SPDX
HAZE_SPDX       equ     144             ; ... his speed across, down (half again
                                        ; ... Amos's walk, diagonals not slowed:
                                        ; ... Mark, shot-and-escape too easy)
                endif
                ifndef  HAZE_SPDY
HAZE_SPDY       equ     168
                endif
                ifndef  A_Q
A_Q             equ     12              ; (his alarm: a quarter note's frames,
                endif
A_DECAY         equ     -6              ; ... its first note's ring)
CELL_LAIR       equ     $FD             ; a cell's code: the lair's missile, booth
OVL_SIZE        equ     2048            ; the overlays (overlay.asm): each's record,
OVL_PHYS        equ     $C000           ; ... where they're assembled (ROM: no
                                        ; ... program loads there),
OVL_FILE        equ     1               ; ... AMOS.OVL's BIOS file number;
OV_NEWGAME      equ     0               ; ... the new game's (its area: cells),
OV_WORLDA       equ     1               ; ... the tables the lair borrows (put
OV_LAIRA        equ     2               ; ... back after it), the lair's finale:
OV_WORLDB       equ     3               ; ... two parts each (LAIR_A: the rooms'
OV_LAIRB        equ     4               ; ... table on; LAIR_B: the walls' colors on)
OV_LAIREND      equ     5               ; (the lair's ends' shows: in the cells)
OV_LAIRWIN      equ     6               ; (the lair's victory: in the cells)
CS_MAGIC        equ     $A55A           ; (cs_mag: the colors asked already)
OVER_QUIET      equ     20              ; GAME OVER: the seconds of quiet before the title
#include "tmus_areas.inc"               /* (the title's: its entry, TT_BASE) */
HI_FILE         equ     2               ; AMOS.HI, the best score: its BIOS file
HI_SIZE         equ     6               ; ... number, its bytes ("HS", 3, a sum)
MUS_FILE        equ     2               ; AMOS.MUS (the victory's closing music):
MUS_MAX         equ     $AFFF+1-start   ; ... its file number, its most bytes
LAIR_T          equ     120             ; the lair: 2 s, then its finale,
LAIR_STOP       equ     8*4-AW          ; ... Amos no further in till it's lit (the
                                        ; ... first inner corner's wall: pixel 32)
DEAD_T          equ     60              ; frames dead before he's back
#ifndef J_OCT
#define J_OCT 3                         /* the jingles' octave (3: C3 up; 2: C2 up) */
#endif
#if J_OCT == 2                          /* (C2 up: not in notes.inc) */
J_C equ 6841
J_D equ 6095
J_DS equ 5753
J_E equ 5430
J_F equ 5125
J_G equ 4566
J_GS equ 4310
J_A equ 4068
J_B equ 3624
J_C2 equ 3420
#elif J_OCT == 3
J_C equ N_C3
J_D equ N_D3
J_DS equ N_DS3
J_E equ N_E3
J_F equ N_F3
J_G equ N_G3
J_GS equ N_GS3
J_A equ N_A3
J_B equ N_B3
J_C2 equ N_C4
#elif J_OCT == 4
J_C equ N_C4
J_D equ N_D4
J_DS equ N_DS4
J_E equ N_E4
J_F equ N_F4
J_G equ N_G4
J_GS equ N_GS4
J_A equ N_A4
J_B equ N_B4
J_C2 equ N_C5
#else
J_C equ N_C5
J_D equ N_D5
J_DS equ N_DS5
J_E equ N_E5
J_F equ N_F5
J_G equ N_G5
J_GS equ N_GS5
J_A equ N_A5
J_B equ N_B5
J_C2 equ N_C6
#endif
#ifndef J_DECAY
#define J_DECAY -12                     /* a pluck's width a frame (of 128): never to the floor, no gap between notes */
#endif
#ifndef J_DECAY2
#define J_DECAY2 -12                    /* ... the last note's (rings longer) */
#endif
#ifndef J_LEN
#define J_LEN 7                         /* a note's frames (sounding one more) */
#endif
#ifndef J_LAST
#define J_LAST 14                       /* ... the last note's */
#endif
#ifndef ZAP_HALF
#define ZAP_HALF 750                    /* the shot: from 597 Hz, */
#endif
#ifndef ZAP_SW
#define ZAP_SW 75                       /* ... falling (to 397 Hz) */
#endif
#ifndef ROBOT_HALF
#define ROBOT_HALF 1800                 /* "ew": from 249 Hz (an octave under the shot), */
#endif
#ifndef ROBOT_SW
#define ROBOT_SW 240                    /* ... falling (to 156 Hz) */
#endif
#ifndef DIE_HALF
#define DIE_HALF 250                    /* the death's bursts: noise */
#endif
#ifndef DIE_N
#define DIE_N 8                         /* ... how many (6 frames each: 48) */
#endif
#ifndef DIE_GAP
#define DIE_GAP 2                       /* ... the silence after each (frames, sounding one more) */
#endif
#ifndef DIE_K
#define DIE_K 4                         /* ... their tone: 447443 / (HALF * K): 447 Hz */
#endif
#ifndef SPD_NORM
#define SPD_NORM $70                    /* his speed down: 7/16 of a line a frame (256ths), */
#endif
#ifndef SPD_NORMX
#define SPD_NORMX $60                   /* ... across: 3/8 (a pixel's wider than a line) */
#endif
#ifndef SPD_FAST
#define SPD_FAST 224                    /* ... quick-step (a room cleared): down, twice as fast, */
#endif
#ifndef SPD_FASTX
#define SPD_FASTX 192                   /* ... across */
#endif
#ifndef STEP_TQ
#define STEP_TQ 7                       /* ... his steps' frames quick-stepping */
#endif
#ifndef STEP_T
#define STEP_T 15                       /* his legs change every STEP_T frames walking, a click each */
#endif
#ifndef CLICK_W
#define CLICK_W 60                      /* a footstep's click: the speaker's pulse (loops of 4 cycles: 60, 0.27 ms) */
#endif
NSHOT           equ     2               ; Amos's shots in flight at most
AIM_T           equ     (4+UPDATE-1)/UPDATE ; passes a shot waits for its way (4 frames: a
                                        ; ... diagonal's second key)
SHOT_STEPS      equ     4*UPDATE        ; a shot's moves a pass (4 a frame: each a pixel
                                        ; ... across and/or 2 lines down: 4
                                        ; ... pixels, 8 lines a frame)
SHREC           equ     5               ; a shot: on, its point's x, y, direction, shape
NSHOTS          equ     NSHOT+2         ; ... the table: Amos's, a Thug's, a Goon's
RSHOT_STEPS     equ     1               ; a robot's shot's moves a frame (a quarter of Amos's: Mark, dodgeable)
THUG_FIRE       equ     90              ; frames a Thug waits to fire (+0-63), its last
GOON_FIRE       equ     120             ; ... shot gone; a Goon (+0-63)
SH_ON           equ     0
SH_X            equ     1
SH_Y            equ     2
SH_DIR          equ     3
SH_SHAPE        equ     4               ; (0-7 Amos's, a way each; 8 a Thug's, 9 a Goon's)
SH_FLYING       equ     1               ; (SH_ON: flying,
SH_ENDING       equ     2               ; ... at a wall, its last frame,
SH_NEW          equ     3               ; ... just fired: not drawn yet)

ROOMS_N         equ     128             ; rooms (NROOMS, from world.inc: checked)
LIVES0          equ     4               ; lives at the start (Amos and 3 in reserve),
LIVES_MAX       equ     10              ; ... at most (Amos and the 9 the corner shows)
OVER_T          equ     180/UPDATE      ; GAME OVER: passes shown (3 seconds)
OB_TAKEN        equ     $80             ; (an object's byte: taken; its spot,
OB_SPOT         equ     $60             ; ... bits 5-6 (its spot: cur_spot); its kind, bits 0-4)
OB_DONE         equ     $40             ; (a challenge's: beaten, its guards all shot: an open room for good)
OB_KIND         equ     $1F
OBJ_W           equ     8               ; an object: pixels across (2 bytes),
OBJ_H           equ     12              ; ... lines
CW_TOP          equ     11              ; a challenge's walls: their top line,
CW_BOT          equ     170             ; ... the line after their bottom (the
                                        ; ... room's bottom wall's from there),
#ifndef SLIT_H
#define SLIT_H 8                        /* their slits' height (lines: a shot's through, never Amos: 12) */
#endif
#ifndef CW_COOL
#define CW_COOL 30                      /* frames Amos can't fire after a shot hits a challenge's wall */
#endif
#ifndef SLIT_SPD
#define SLIT_SPD 6                      /* their slits' speed: quarter-lines a frame (6: 1.5 lines; Mark's choice) */
#endif
CW_B1           equ     10              ; ... their bytes: 3 each, pixels 40-51
CW_B2           equ     19              ; ... and 76-87 (12 pixels thick: a shot
                                        ; ... is a while in a slit, which moves:
                                        ; ... timing matters)
KEYS_Y          equ     PLAY+3          ; the keys held: the bar's line for them,
KEYS_B          equ     10              ; ... their first byte across (pixel 40)

O_X             equ     0               ; (a robot's bytes: the engine's sprite
O_XF            equ     1               ; ... manager's object, no longer used:
O_Y             equ     2               ; ... robots_draw draws them)
O_YF            equ     3
O_DX            equ     4
O_DY            equ     6
O_SPR           equ     8               ; (its picture's descriptor; 0 free)
O_USER          equ     10
OBJ_SIZE        equ     10+OBJ_EXTRA
D_DRAW          equ     0               ; (a descriptor: its draw table,
D_CALL          equ     4               ; ... its routine)
MAXR            equ     8               ; robots in a room at most
R_TYPE          equ     O_USER          ; a robot's own bytes: its type,
R_TMR           equ     O_USER+1        ; ... frames left stepping aside,
R_SPD           equ     O_USER+2        ; ... its own speed (0: THUG_SPD),
R_AIM           equ     O_USER+3        ; ... its own aim (pixels off: signed)
RT_THUG         equ     1               ; (types: a Thug,
RT_GOON         equ     2               ; ... a Goon (diagonals only, wanders),
RT_DORK         equ     3               ; ... a Dork (hops at right angles))
GOON_SPD        equ     $C0             ; a Goon's speed down (across half: a true diagonal)
DORK_HOP        equ     2               ; a Dork's thinks between hops,
DORK_SQUAT      equ     6               ; ... squatting (thinks, at least: +0-15)
RT_DIE          equ     $FF             ; (shot: scrambled, R_TMR frames left)
RDIE_T          equ     12/UPDATE       ; passes a robot shot is scrambled (12 frames)
THUG_SPD        equ     $A0             ; a Thug's step (5/8 of a pixel a move: a
                                        ; ... move every other frame, 5/16 a frame)
RMARGIN         equ     6               ; robots keep this far from the screen's edges
NPLACES         equ     11              ; a plus room's places (see nav_init)
NEDGES          equ     14              ; ... their edges

; a room's record (see tools/world.py)
R_DEST          equ     0               ; N, E, S, W: the rooms the exits lead to
R_ENTRY         equ     4               ; the sides they enter by
R_FLAGS         equ     5               ; area, hall, kind
R_SEGS          equ     6               ; barrier segments (2 bytes)
R_GATE          equ     8               ; the exits a gate shuts
R_GKEY          equ     9               ; the key that opens its gate (1-9)
F_HALL          equ     4

                org     PROG_DP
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
wcur            rmb     6               ; ... a wall cell's lines' colors)
                DP_CHECK

                org     LOW
cells           rmb     CB_SIZE         ; the room's cells (see build)
walls           rmb     2*NWALLS        ; (building: the walls, listed)
objs            rmb     ROOMS_N         ; each room's object (OB_*: kind, spot, taken)
#include "amos_art.inc"
#include "shots_art.inc"
#include "objects_art.inc"
#include "haze_art.inc"
haze_end:                               ; (the art's end: the colors' swap)

; ---------------------------------------------------------------- the
; robots' shots (here, in the low segment: the main one is full)

; robots_fire: a Thug's shot and a Goon's (one each in flight at most:
; the shots table's last two): when its wait's run out (THUG_FIRE,
; GOON_FIRE frames, +0-63, from the last's going), a robot of that kind
; at random fires at Amos: a Thug the nearest of the 8 ways, a Goon the
; nearest diagonal; its shot starts at its middle (rh_who: never it)
robots_fire:
                clr     rf_k            ; (0 a Thug, 1 a Goon)
rf_kind:        ldab    rf_k            ; (its shot's slot: free?)
                addb    #NSHOT
                ldaa    #SHREC
                mul
                addd    #shots
                std     shp
                ldx     shp
                tst     SH_ON,x
                bne     rf_next
                ldx     #rf_t           ; (its wait)
                ldab    rf_k
                abx
                dec     0,x
                bne     rf_next
                jsr     rnd             ; (the next wait)
                anda    #63
                ldx     #rf_t
                ldab    rf_k
                abx
                adda    #THUG_FIRE
                tstb
                beq     +
                adda    #GOON_FIRE-THUG_FIRE
+               staa    0,x
                jsr     rf_pick         ; (a robot of the kind: X, or none)
                beq     rf_next
                jsr     rf_aim          ; (its way: A)
                ldx     shp
                staa    SH_DIR,x
                ldaa    rf_cx
                staa    SH_X,x
                ldaa    rf_cy
                staa    SH_Y,x
                ldaa    rf_k
                adda    #8
                staa    SH_SHAPE,x
                ldaa    #SH_NEW
                staa    SH_ON,x
rf_next:        inc     rf_k
                ldaa    rf_k
                cmpa    #2
                bne     rf_kind
                rts

; rf_pick: a live robot of kind rf_k (a Thug, a Goon) at random: X it
; (Z clear), its middle in rf_cx, rf_cy, kept (rs_who); Z set if none
rf_pick:
                clr     rf_n            ; (how many)
                ldx     #robs
rfp_cnt:        bsr     rfp_is
                bne     +
                inc     rf_n
+               ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     rfp_cnt
                ldaa    rf_n
                beq     rfp_r
                jsr     rnd             ; (which)
                ldab    rf_n
                mul
                staa    rf_n
                ldx     #robs
rfp_find:       bsr     rfp_is
                bne     rfp_fn
                tst     rf_n
                beq     rfp_got
                dec     rf_n
rfp_fn:         ldab    #OBJ_SIZE
                abx
                bra     rfp_find
rfp_got:        ldaa    O_X,x
                adda    #thug0_PADX+AW/2
                staa    rf_cx
                ldaa    O_Y,x
                adda    #thug0_PADY+AH/2
                staa    rf_cy
                pshx
                ldx     #rs_who         ; (its shot's shooter)
                ldab    rf_k
                aslb
                abx
                pula
                pulb
                std     0,x
                ldaa    #1              ; (Z clear: one)
rfp_r:          rts
rfp_is:         ldd     O_SPR,x         ; (X a live robot of the kind? Z set)
                beq     rfp_no
                ldaa    R_TYPE,x
                deca
                cmpa    rf_k
                rts
rfp_no:         ldaa    #1
                rts

; rf_aim: the way from (rf_cx, rf_cy) to Amos's middle: A (0 N, 1 NE, 2 E,
; 3 SE, 4 S, 5 SW, 6 W, 7 NW): a Thug's the nearest of the 8 (across
; counted twice: wide pixels), a Goon's the nearest diagonal
rf_aim:
                clr     t2              ; (bit 0: left, bit 1: up)
                ldaa    ax
                adda    #AW/2
                suba    rf_cx
                bcc     +
                nega
                inc     t2
+               asla                    ; (across, twice; 255 at most)
                bcc     +
                ldaa    #$FF
+               staa    rf_n
                ldaa    ay
                adda    #AH/2
                suba    rf_cy
                bcc     +
                nega
                psha
                ldaa    t2
                oraa    #2
                staa    t2
                pula
+               tab                     ; (B: down)
                tst     rf_k            ; (a Goon: a diagonal)
                bne     rfa_diag
                ldaa    rf_n            ; (down under half across: across)
                lsra
                staa    tmp
                cmpb    tmp
                bcc     +
                ldaa    t2
                anda    #1
                beq     rfa_e
                ldaa    #6              ; (W)
                rts
rfa_e:          ldaa    #2              ; (E)
                rts
+               tba                     ; (across under half down: down)
                lsra
                cmpa    rf_n
                bls     rfa_diag
                ldaa    t2
                anda    #2
                beq     rfa_s
                clra                    ; (N)
                rts
rfa_s:          ldaa    #4              ; (S)
                rts
rfa_diag:       ldab    t2              ; (NE 1, SE 3, SW 5, NW 7)
                ldx     #rfa_tab
                abx
                ldaa    0,x
                rts
rfa_tab:        fcb     3,5,1,7         ; (right down, left down, right up, left up)

; rshot_hit: A = x, B = y, a robot's shot's tip: carry set if it's spent:
; on Amos (he dies), on one of his shots (both gone), on a robot (not its
; shooter: gone, no points)
rshot_hit:
                staa    hx
                stab    hy
                tst     dead            ; (Amos: his box)
                bne     rsh_shots
                suba    ax
                cmpa    #AW
                bcc     rsh_shots
                ldab    hy
                subb    ay
                cmpb    #AH
                bcc     rsh_shots
                jsr     amos_dies
                sec
                rts
rsh_shots:      ldx     #shots          ; (his shots: drawn ones near it)
rsh_s:          ldaa    SH_ON,x
                beq     rsh_sn
                cmpa    #SH_NEW
                beq     rsh_sn
                ldaa    SH_X,x
                suba    hx
                adda    #4
                cmpa    #9
                bcc     rsh_sn
                ldaa    SH_Y,x
                suba    hy
                adda    #8
                cmpa    #17
                bcc     rsh_sn
                ldaa    #SH_ENDING      ; (both gone: his drawn a frame more)
                staa    SH_ON,x
                sec
                rts
rsh_sn:         ldab    #SHREC
                abx
                cpx     #shots+NSHOT*SHREC
                bne     rsh_s
                ldx     shp             ; (a robot: not its shooter, no points)
                ldab    SH_SHAPE,x
                subb    #8
                aslb
                ldx     #rs_who
                abx
                ldx     0,x
                stx     rh_who
                inc     rh_nopts
                ldaa    hx
                ldab    hy
                jsr     robot_hit
                tpa                     ; (its carry kept: clr clears it)
                ldx     #0
                stx     rh_who
                clr     rh_nopts
                tap
                rts
rd_live         rmb     4*MAXR          ; (robots_draw: the live ones: slot, x,
rd_lend         rmb     2               ; ... y, picture; the list's end: here,
                                        ; ... the variables' area full)
                LOW_CHECK

; ---------------------------------------------------------------- start
                org     CODE
start:          sei
                lds     #STACK_TOP
                ldx     #$0080          ; (the variables all 0, whatever was left
-               clr     0,x             ; ... there (the title's, a real power-on's
                inx                     ; ... random memory: a rumble, Mark): the
                cpx     #$00F8          ; ... direct page's (from the engine's),
                bne     -               ; ... then the rest, all but the colors'
                ldx     #BSS            ; ... answer and the tests' flags)
-               clr     0,x
                inx
                cpx     #cs_mag
                bne     -
                ldaa    #$FF
                staa    P1DDR           ; keyboard column strobes are outputs
                jsr     gfx_init
                jsr     snd_stop        ; (the sound's state: none)
                ldaa    #1              ; (the power-on's settings: the new
                staa    ng_cold         ; ... game's overlay makes them, once)
                jsr     new_game
                jsr     frame_init
loop:           jsr     frame_wait      ; a pass every UPDATE frames (from
                jsr     klatch_rd       ; ... (the keys read every frame)
                ldaa    frame_count     ; ... this one's start: no catching up,
                suba    pass_t          ; ... a long pass's next at the next
                cmpa    #UPDATE         ; ... tick)
                bcs     loop
                ldaa    frame_count
                staa    pass_t
                if      PROFILE
                ldd     FRC             ; (the profiler: the pass's cycles)
                std     cyc0
                clr     pskip
                PROF    0
                endif
                if      DEBUG
                tst     goto            ; (the tests: to a room)
                beq     +
                clr     goto
                PSKIP
                clr     dead
                clr     respawn
                jsr     enter
+
                endif
                jsr     snd_steps
                PROF    2
                PROF    4
                if      DEBUG
                ldx     sndtest         ; (the tests: a sound played, for WAVs)
                beq     +
                ldaa    #9
                jsr     snd_play
                ldx     #0
                stx     sndtest
+
                endif
                tst     respawn         ; back after a death
                beq     +
                PSKIP
                clr     respawn
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                ldaa    #AF_S
                staa    frame
                jsr     pace_norm       ; (quick-step gone with him)
                jsr     haze_reset      ; (HAZE gone, the clock afresh)
                jsr     shots_clear     ; (the room afresh: its robots placed
                jsr     robots_off      ; ... again, away from him, as many
                jsr     obj_erase_cur   ; ... as chance has it; its object
                ldab    room            ; ... on a spot afresh)
                jsr     spot_roll
                jsr     obj_show
                jsr     robots_on
                jmp     lp_draw
+               tst     over            ; GAME OVER showing: then a new game
                beq     +
                dec     over
                beq     lp_newg
                jmp     lp_end
lp_newg:        jsr     new_game
                jmp     lp_end
+               ldaa    dead
                beq     +
                PSKIP
                jsr     dying
                bra     lp_draw
+               jsr     control
                PROF    6
                jsr     robots_move     ; (the robots: their moves, Amos caught)
                jsr     robots_fire     ; (a Thug's shot, a Goon's)
                jsr     haze_tick       ; (the room's clock; HAZE)
                PROF    8
lp_draw:        jsr     chal_step       ; (the slits down a line)
                PROF    10
                jsr     shots_hide      ; (shots by a robot off a moment: its
                PROF    12
                jsr     robots_draw     ; ... halo would clear their pixels:
                PROF    14
                jsr     shots_show      ; ... see shots_hide) (the robots drawn)
                PROF    16
                tst     ob_redraw       ; (a robot on the object: it again,
                beq     +               ; ... the shots off it a moment: see
                tst     ob_on           ; ... shots_flip)
                beq     +
                jsr     shots_flip
                ldaa    ob_kind
                ldx     ob_scr
                jsr     pic_over        ; (over the robot: its pixels only)
                jsr     shots_flip
+
                jsr     shots_move
                PROF    18
                jsr     chal_after      ; (a challenge cleared: its walls gone)
                PROF    20
                jsr     amos_drawh
                PROF    22
                if      DEBUG
                inc     loops           ; (the tests: passes made)
                endif
                if      PROFILE
                ldd     FRC             ; (the profiler: the longest's cycles)
                subd    cyc0
                tst     pskip
                bne     +
                cmpa    cycmax
                bcs     +
                std     cycmax
                ldx     #prof           ; (its stages' times kept: a loop, not
-               ldaa    0,x             ; ... 24 copies: main's room)
                staa    profmax-prof,x
                inx
                cpx     #prof+24
                bne     -
+
                endif
lp_end:         jmp     loop

; ---------------------------------------------------------------- Amos
; klatch_rd: the keys read (each frame, waiting for the pass): each new
; press kept (klatch) till the pass's control sees it: none lost, however
; short, at any pass rate
klatch_rd:
                jsr     kbd_read
                ldaa    joy
                bita    #J_UP|J_DOWN|J_LEFT|J_RIGHT     ; (no way held this frame)
                bne     +
                inc     krel
+               oraa    kheld
                staa    kheld
                ldaa    joy
                ldab    prevjoy
                comb
                andb    joy
                orab    klatch
                stab    klatch
                staa    prevjoy
                rts

; walks: walk once a frame of the pass (UPDATE times: each a frame's
; move, its touch, its object, as at 60 a second), till he's left the
; room or died
walks:
                ldaa    #UPDATE
                staa    wks_n
wks_next:       ldaa    room
                staa    wk_room
                jsr     walk
                tst     dead
                bne     wks_r
                ldaa    room
                cmpa    wk_room
                bne     wks_r
                dec     wks_n
                bne     wks_next
wks_r:          rts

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
wk_move:        ldaa    dx_             ; his feet: walking, a step every
                oraa    dy_             ; ... STEP_T frames, any way (a
                bne     wk_feet         ; ... diagonal's no quicker), each a
                ldaa    #1              ; ... click; standing: the next step
                staa    step_t          ; ... at once
                bra     wk_pos
wk_feet:        dec     step_t
                bne     wk_pos
                ldaa    step_len
                staa    step_t
                inc     steps
                jsr     click
wk_pos:         ldaa    ax              ; (where he was)
                staa    ox
                ldaa    ay
                staa    oy
                clr     moved
                ldd     speed           ; (straight: the speeds down, across;
                tst     dx_             ; ... a diagonal: theirs)
                beq     wk_sp
                tst     dy_
                beq     wk_sp
                ldd     speedd
wk_sp:          std     spd_y           ; (A down, B across)
                ldaa    dx_             ; across: a pixel when the fraction
                beq     +               ; ... carries
                ldaa    axf
                adda    spd_x           ; (across: its own speed)
                staa    axf
                bcc     +
                ldaa    ax
                adda    dx_
                staa    ax
                inc     moved
+               ldaa    dy_             ; down the same
                beq     +
                ldaa    ayf
                adda    spd_y
                staa    ayf
                bcc     +
                ldaa    ay
                adda    dy_
                staa    ay
                inc     moved
+               tst     lair_hold       ; (the lair, its lights not up yet: no
                beq     +               ; ... further in than its first inner
                ldaa    ax              ; ... corner's wall (Mark): the missile,
                cmpa    #LAIR_STOP      ; ... the booth can't light up on him)
                bls     +
                ldaa    #LAIR_STOP
                staa    ax
+               tst     moved
                bne     +
                jmp     try_frame       ; (no move: his frame, if it fits)
+
                jsr     face            ; (and with them his frame)
                ldaa    ax              ; on a wall?
                staa    tx
                ldaa    ay
                staa    ty
                ldaa    nframe
                staa    tf
                jsr     touch
                bcs     wk_dead
                jsr     things          ; an object, a gate?
                bcc     wk_place
                ldaa    ox              ; (stopped: a keyhole, a gate)
                staa    ax
                ldaa    oy
                staa    ay
                rts
wk_dead:        ldaa    ox              ; dead: where he stood
                staa    ax
                ldaa    oy
                staa    ay
amos_dies:
                if      DEBUG
                ldaa    nodie           ; (the tests: $A5, he can't die)
                cmpa    #$A5
                bne     +
                rts
+
                endif
                ldaa    #DEAD_T
                staa    dead
                ldaa    frame_count
                staa    dt0
                ldaa    frame           ; (his frame as he died: he flashes)
                staa    dframe
                inc     deaths
                                        ; (HAZE stays, still: Mark; the room's
                                        ; ... afresh when he's back)
                jsr     snd_stop        ; (all else silenced: the death alone)
                ldx     #fx_die
                ldaa    #5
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

; snd_steps: the sound a step a pass (no catching up: a slow pass's
; sound a little long); but Amos dead, a step for each frame since the
; last (his death's bursts in time with his flashes, by the frame clock,
; though its own noise and his flashing make the passes long)
snd_steps:
                tst     dead
                bne     sst_dead
                ldaa    frame_count
                staa    sst_last
                jmp     snd_frame
sst_dead:       ldaa    frame_count
                suba    sst_last
                beq     sst_r
                cmpa    #4              ; (4 at most)
                bls     +
                ldaa    #4
+               staa    sst_n
                ldaa    frame_count
                staa    sst_last
sst_more:       jsr     snd_frame
                dec     sst_n
                bne     sst_more
sst_r:          rts

; sfx: X = an effect, A = its priority: played (snd_play) unless Amos is
; dead (his death the only sound till he's back)
sfx:
                tst     dead
                bne     +
                jmp     snd_play
+               rts

; click: a footstep: one short pulse of the speaker (a click, not a
; tone), unless a sound is playing (the interrupt has the speaker then)
click:
                tst     snd_pri
                bne     ck_r
                ldaa    vdg_shadow      ; (flipped, a moment, flipped back)
                eora    #VDG_SND
                staa    vdg_shadow
                staa    VDG
                ldab    #CLICK_W
ck_wait:        decb
                bne     ck_wait
                eora    #VDG_SND
                staa    vdg_shadow
                staa    VDG
ck_r:           rts

; pace_norm: Amos's walking pace; pace_quick: his quick-step (a room's
; robots all shot: till he leaves it or dies).  Each: his speeds down,
; across, and on a diagonal (each way 1/sqrt 2 of its own: as fast as a
; straight line, no faster), his steps' frames.  Uses A, B.
pace_norm:
                ldd     #SPD_NORM*256+SPD_NORMX
                std     speed
                ldd     #(SPD_NORM*181/256)*256+SPD_NORMX*181/256
                std     speedd
                ldaa    #STEP_T
                staa    step_len
                rts
pace_quick:
                ldd     #SPD_FAST*256+SPD_FASTX
                std     speed
                ldd     #(SPD_FAST*181/256)*256+SPD_FASTX*181/256
                std     speedd
                ldaa    #STEP_TQ
                staa    step_len
                rts

; face: his frame: standing (facing us) still; walking, each way's two
; frames, changing each step (STEP_T frames)
face:
                ldab    steps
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
                clr     klatch          ; (the keys pressed while dead: none
                clr     kheld           ; ... kept for his coming back, nor
                clr     krel            ; ... a shot gathering)
                clr     aiming
                ldaa    frame_count     ; (the frames since he died: the
                suba    dt0             ; ... flashes, the sound's, by the
                cmpa    #DEAD_T         ; ... frame clock, any pass rate)
                bcs     dy_on
                clr     dead
                ldaa    #AF_X           ; (the blank: drawn this frame)
                staa    frame
                clr     fire_cool
                dec     lives           ; a life gone
                jsr     st_lives
                tst     lives
                beq     dy_over
                ldaa    #1
                staa    respawn
                rts
dy_on:          tab                     ; (frames to go: dead)
                ldaa    #DEAD_T
                sba
                staa    dead
dy_flash:                               ; electrocuted: he flashes, seen and
                                        ; ... not, in time with the sound's
                cmpb    #49             ; ... bursts (die_flash), then gone
                bcc     dy_gone
                pshb
                lsrb
                lsrb
                lsrb
                ldx     #die_flash
                abx
                ldaa    0,x             ; (this frame's bit: from the top)
                pulb
                andb    #7
                beq     dy_bit
dy_shift:       asla
                decb
                bne     dy_shift
dy_bit:         tsta
                bpl     dy_gone
                ldaa    dframe          ; (seen: as he died)
                staa    frame
                rts
dy_gone:        ldaa    #AF_X
                staa    frame
                rts
dy_over:        jsr     bar_clr         ; none left: GAME OVER a while (the bar
                ldx     #TXT_AT(BAR_Y,11)  ; ... cleared of what it said: Mark)
                ldaa    #TXT_WHITE
                staa    txt_col
                ldd     #s_over
                jsr     txt_str
                ldaa    #OVER_T
                staa    over
                rts

; control: fire held: Amos planted (facing us), a shot on each new press
; of fire or of a direction while the other is down; fire up: he walks.
; A shot's way is gathered for AIM_T frames from the press that starts it
; (a diagonal's two keys, never quite pressed together, make one diagonal
; shot) and kept though the keys are let go; a new press after they were
; let go sends it at once and starts the next; letting fire go sends it
; too.  No tap is lost.
DIRS            equ     J_UP|J_DOWN|J_LEFT|J_RIGHT
control:
                ldaa    kheld           ; (this pass's keys: held at any frame
                staa    joyp            ; ... since the last, though let go: a
                ldab    klatch          ; ... tap between passes; its new
                stab    newkeys         ; ... presses; the ways all let go
                clr     klatch          ; ... at a frame: krel)
                clr     kheld
                ldab    krel            ; (krel: kept for ct_fire, then clear)
                stab    krelp
                clr     krel
                bita    #J_FIRE
                bne     ct_fire
                tst     aiming          ; fire let go: a shot gathering goes
                beq     +
                clr     aiming
                ldaa    aimdir
                jsr     shoot
+               jmp     walks
ct_fire:        ldaa    #AF_S
                staa    nframe
                jsr     try_frame
                ldaa    joyp
                anda    #DIRS
                staa    tmp             ; (the way held now)
                tst     aiming
                beq     ct_idle
                tst     krelp           ; gathering: the keys let go (at any
                beq     +               ; ... frame since the last pass)?
                inc     aimrel
+               ldab    newkeys         ; a new press after they were: this
                andb    #DIRS           ; ... one goes, the next starts (its
                beq     +               ; ... way the new press's)
                tst     aimrel
                beq     +
                ldaa    aimdir
                jsr     shoot
                ldaa    newkeys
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
                tst     fire_cool       ; (knocked back: no shot)
                beq     +
                rts
+               ldx     #dir_of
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
                ldab    #SHREC
                abx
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
                ldx     shp             ; (its direction: for its tip)
                ldaa    sdir
                staa    SH_DIR,x
                jsr     sh_path         ; its way out of Amos, as in flight (out
                bcs     sh_none         ; ... of the play area, a wall: none)
                ldx     shp
                staa    SH_X,x
                stab    SH_Y,x
                ldaa    sdir
                staa    SH_DIR,x
                staa    SH_SHAPE,x      ; (his: a shape a way)
                ldaa    #SH_NEW         ; (first drawn a step out: it starts
                staa    SH_ON,x         ; ... over Amos)
                inc     fired           ; (the tests: shots fired)
                ldx     #fx_zap
                ldaa    #2
                jmp     sfx

; sh_path: a new shot's way out of Amos, stepped from his middle as it
; would be in flight (its tip, its whole height): carry set if it meets a
; wall (fired up against one: no shot); else A, B its point: the full way
; out, or (a challenge's wall in the way, slit or not) the last step short
; of it: it starts at the wall's face, and must cross all of the wall
; at its speed, wherever it's fired from
sh_path:
                ldaa    ax              ; (from his middle)
                adda    #AW/2
                staa    sp_x
                ldaa    ay
                adda    #AH/2
                staa    sp_y
                ldx     #dir_dx         ; (its steps)
                ldab    sdir
                abx
                ldaa    0,x
                staa    sdx
                ldaa    8,x
                staa    sdy
                ldx     #spawn_steps
                abx
                ldaa    0,x
                staa    sstep
-               ldaa    sp_x            ; (the next step)
                adda    sdx
                ldab    sp_y
                addb    sdy
                pshb
                psha
                jsr     tip
                jsr     cw_column       ; (a challenge's wall here: start short)
                bcs     sp_short
                jsr     on_screen
                bcs     sp_block
                jsr     cw_body
                bcs     sp_block
                pula
                pulb
                staa    sp_x
                stab    sp_y
                dec     sstep
                bne     -
                bra     +
sp_short:       pula
                pulb
+               ldaa    sp_x
                ldab    sp_y
                clc
                rts
sp_block:       pula
                pulb
                sec
                rts

; cw_column: A = x (B kept): carry set if a challenge's walls are up and x
; is in their columns (slit or not)
cw_column:
                tst     chal_on
                beq     +
                psha
                lsra
                lsra
                suba    #CW_B1
                cmpa    #3
                bcs     ++
                suba    #CW_B2-CW_B1
                cmpa    #3
                bcs     ++
                pula
+               clc
                rts
+               pula
                sec
                rts
spawn_steps:    fcb     1,1,5,1,1,1,5,1         ; (Amos's middle to a new shot's point)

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
                stab    py_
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
                cmpb    #CELL_LAIR      ; (the lair's missile, booth: their own
                bne     pt_s            ; ... pixels on the screen: a shot stops
                ldab    py_             ; ... at their edge: Mark)
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldab    t2
                lsrb
                lsrb
                abx
                ldaa    0,x
                bra     pt_m
pt_s:           jsr     solid           ; (the cell's solid pixels on that line,
pt_m:           psha                    ; ... a challenge's walls' too)
                ldab    t2
                lsrb
                lsrb
                ldaa    py_
                jsr     cw_mask
                tsx
                oraa    0,x
                ins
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
                ldaa    #SHOT_STEPS     ; (a robot's: half as many)
                ldx     shp
                ldab    SH_SHAPE,x
                cmpb    #8
                bcs     +
                ldaa    #RSHOT_STEPS
+               staa    sstep
sv_step:        ldx     shp
                ldaa    SH_X,x
                adda    sdx
                staa    SH_X,x
                ldab    SH_Y,x
                addb    sdy
                stab    SH_Y,x
                jsr     tip             ; (its tip: gone when that meets a wall)
                jsr     on_screen
                bcs     sv_wall
                jsr     cw_body         ; (a challenge's walls: its whole height)
                bcs     sv_wall
                psha                    ; (a robot's shot: its own ways)
                ldx     shp
                ldaa    SH_SHAPE,x
                cmpa    #8
                pula
                bcs     sv_amos
                jsr     rshot_hit       ; (Amos, his shots, another robot)
                bcs     sv_absorb
                bra     +
sv_amos:        jsr     haze_hit        ; (HAZE: stunned)
                bcs     sv_absorb
                jsr     chal_hit        ; (a challenge's object: hit, cleared)
                bcs     sv_absorb
                jsr     robot_hit       ; (a robot: hit, gone)
                bcc     +
sv_absorb:      ldx     shp             ; (absorbed: gone)
                ldaa    #SH_ENDING
                staa    SH_ON,x
                jmp     sv_draw
sv_wall:        ldx     shp             ; (a robot's shot: no knock-back)
                ldab    SH_SHAPE,x
                cmpb    #8
                bcc     sv_back
                jsr     cw_column       ; (a challenge's wall: the knock-back,
                bcc     sv_back         ; ... no shot for a moment: no firing
                ldaa    #(CW_COOL+UPDATE-1)/UPDATE      ; ... blindly till one gets through:
                                        ; ... CW_COOL frames, in passes)
                staa    fire_cool
sv_back:        ldx     shp             ; its tip at a wall (or the edge): back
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
                beq     sv_draw
                jmp     sv_step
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
                ldab    #SHREC
                abx
                stx     shp
                cpx     #shots+NSHOTS*SHREC
                beq     +
                jmp     sv_next
+               rts

; shots_flip: every shot on the screen (but sfl_skip's) XORed: off, then
; on again by a second call.  Around anything that writes whole bytes
; where a shot may be (a robot's box cleared or scrambled, the object
; drawn again): a shot drawn over by it would come back on erasing (XOR)
; as stray pixels.  Keeps shp.
shots_flip:
                ldx     shp
                stx     sfl_save
                ldx     #shots
sfl_next:       stx     shp
                cpx     sfl_skip        ; (the one hitting: already off)
                beq     sfl_skp
                ldaa    SH_ON,x
                beq     sfl_skp
                cmpa    #SH_NEW         ; (just fired: not drawn)
                beq     sfl_skp
                jsr     shot_xor_at
sfl_skp:        ldx     shp
                ldab    #SHREC
                abx
                cpx     #shots+NSHOTS*SHREC
                bne     sfl_next
                jsr     haze_flipg      ; (HAZE the same)
                ldx     sfl_save
                stx     shp
                rts

; shots_hide: each shot on the screen within reach of a live robot's
; drawing (its bytes: its art and halo, the halo clearing) XORed off, and
; marked; shots_show: those XORed back on.  Around the robots' drawing: a
; robot drawn over a shot's pixels (one grazing it, its halo) cleared them,
; and the shot's erasing (XOR) then left them white.  Shots away from the
; robots untouched (no flicker, no cost).
shots_hide:
                ldx     #shots
                stx     shp
                ldx     #sh_near
                stx     snp
sn_loop:        ldx     snp
                clr     0,x
                ldx     shp
                ldaa    SH_ON,x
                beq     sn_nx
                cmpa    #SH_NEW         ; (just fired: not drawn)
                beq     sn_nx
                ldaa    SH_X,x
                staa    sn_x
                ldaa    SH_Y,x
                staa    sn_y
                ldx     #robs
sn_rlp:         ldd     O_SPR,x         ; (a live robot: drawn by the manager)
                beq     sn_rnx
                subd    #rnone_dsc
                beq     sn_rnx
                ldaa    sn_x            ; (the shot's pixels, 3 round its point;
                suba    O_X,x           ; ... the robot's bytes: its box, 10 x
                adda    #6              ; ... 14, to whole bytes)
                cmpa    #22
                bcc     sn_rnx
                ldaa    sn_y
                suba    O_Y,x
                adda    #3
                cmpa    #20
                bcc     sn_rnx
                ldx     snp             ; near: off
                inc     0,x
                jsr     shot_xor_at
                bra     sn_nx
sn_rnx:         ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     sn_rlp
sn_nx:          ldx     shp
                ldab    #SHREC
                abx
                stx     shp
                ldx     snp
                inx
                stx     snp
                cpx     #sh_near+NSHOTS
                bne     sn_loop
                clr     hz_hid          ; HAZE the same (but in the lair's
                tst     hz_on           ; ... booth: no robot reaches him)
                beq     sn_r
                tst     hz_goal
                bne     sn_r
                ldx     #robs
sn_hlp:         ldd     O_SPR,x
                beq     sn_hnx
                subd    #rnone_dsc
                beq     sn_hnx
                ldaa    hz_x
                suba    O_X,x
                adda    #HZ_W+3
                cmpa    #HZ_W+17
                bcc     sn_hnx
                ldaa    hz_y
                suba    O_Y,x
                adda    #HZ_ROWS+1
                cmpa    #HZ_ROWS+16
                bcc     sn_hnx
                inc     hz_hid
                jmp     hz_xor_at
sn_hnx:         ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     sn_hlp
sn_r:           rts
shots_show:
                ldx     #shots
                stx     shp
                ldx     #sh_near
                stx     snp
sw_loop:        ldx     snp
                tst     0,x
                beq     sw_nx
                jsr     shot_xor_at
sw_nx:          ldx     shp
                ldab    #SHREC
                abx
                stx     shp
                ldx     snp
                inx
                stx     snp
                cpx     #sh_near+NSHOTS
                bne     sw_loop
                tst     hz_hid          ; (HAZE)
                beq     +
                jmp     hz_xor_at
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
                ldab    #SHREC
                abx
                stx     shp
                cpx     #shots+NSHOTS*SHREC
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
                ldab    SH_SHAPE,x
                ldx     #shot_half
                abx
                ldaa    0,x             ; (half its width, height)
                ldab    NSHAPES,x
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
                ldaa    SH_SHAPE,x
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
; (dfr at dax, day): line by line down the lines either covers, 4 bytes
; across from the leftmost byte either covers, each byte written once
; with its final value: (screen & his old pixels cleared & his new ones'
; place cleared) | his new pixels.  No byte is ever seen half done (the
; beam never catches him missing).  His frames pre-shifted (tools/art.py):
; a row's 3 bytes kept, then his 3.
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
+               ldaa    dfr             ; (nothing of him drawn: as if he'd
                cmpa    #AF_X           ; ... been drawn blank where he is now,
                bne     +               ; ... so the window's his alone)
                ldaa    ax
                staa    dax
                ldaa    ay
                staa    day
+               ldaa    dax             ; where he was: his data
                ldab    day
                psha
                ldaa    dfr
                jsr     ad_where
                ldd     wptr
                std     od_
                ldaa    ax              ; where he is
                ldab    ay
                psha
                ldaa    frame
                jsr     ad_where
                ldd     wptr
                std     nd_
                ldaa    dax             ; the window's first byte: the lower
                lsra                    ; ... of the two; each's offset in it
                lsra
                ldab    ax
                lsrb
                lsrb
                clr     ooff
                clr     noff
                cba
                bcs     +               ; (old < new: the new one's a byte in)
                beq     ++
                inc     ooff            ; (new < old: the old one's)
                tba
                bra     ++
+               inc     noff
+               staa    wbx
                ldaa    day             ; the lines: from the higher top, each
                suba    ay              ; ... figure from its own (the lower
                bcs     +               ; ... one waits)
                staa    oskip           ; (old lower or level: up)
                clr     nskip
                ldaa    ay
                bra     ++
+               nega
                staa    nskip           ; (new lower: down)
                clr     oskip
                ldaa    day
+               staa    aline           ; (the top line)
                ldaa    #12
                staa    orows
                staa    nrows
                ldaa    #AW_LINES       ; (always 13 lines: a still one's last
                staa    cnt             ; ... line written back as it was)
                ldx     #abuf
                stx     abp
                ldab    aline           ; the screen: the top line's window
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldab    wbx
                abx
                stx     ascr
ad_line:        ldd     #$FFFF          ; this line's masks: all kept, nothing
                std     akeep           ; ... new
                std     akeep+2
                ldd     #0
                std     arow
                std     arow+2
                tst     oskip           ; his old row here: its kept pixels
                beq     +
                dec     oskip
                bra     ad_n
+               tst     orows
                beq     ad_n
                dec     orows
                ldx     od_
                tst     ooff
                bne     +
                ldd     0,x
                std     akeep
                ldaa    2,x
                staa    akeep+2
                bra     ++
+               ldd     0,x
                std     akeep+1
                ldaa    2,x
                staa    akeep+3
+               ldab    #6
                abx
                stx     od_
ad_n:           tst     nskip           ; his new row here: its place cleared,
                beq     +               ; ... his pixels
                dec     nskip
                bra     ad_put
+               tst     nrows
                beq     ad_put
                dec     nrows
                ldx     nd_
                tst     noff
                bne     +
                ldaa    0,x
                anda    akeep
                staa    akeep
                ldaa    1,x
                anda    akeep+1
                staa    akeep+1
                ldaa    2,x
                anda    akeep+2
                staa    akeep+2
                ldd     3,x
                std     arow
                ldaa    5,x
                staa    arow+2
                bra     ++
+               ldaa    0,x
                anda    akeep+1
                staa    akeep+1
                ldaa    1,x
                anda    akeep+2
                staa    akeep+2
                ldaa    2,x
                anda    akeep+3
                staa    akeep+3
                ldaa    3,x
                staa    arow+1
                ldd     4,x
                std     arow+2
+               ldab    #6
                abx
                stx     nd_
ad_put:         ldx     ascr            ; the line's 4 bytes as they'll be
                ldaa    0,x
                anda    akeep
                oraa    arow
                ldab    1,x
                andb    akeep+1
                orab    arow+1
                std     arow
                ldaa    2,x
                anda    akeep+2
                oraa    arow+2
                ldab    3,x
                andb    akeep+3
                orab    arow+3
                std     arow+2
                ldab    #32
                abx
                stx     ascr
                ldx     abp             ; (kept, written below at once)
                ldd     arow
                std     0,x
                ldd     arow+2
                std     2,x
                ldab    #4
                abx
                stx     abp
                dec     cnt
                beq     +
                jmp     ad_line
+               ldab    aline           ; then all 13 lines written in a burst,
                ldx     #rowtab         ; ... faster than the beam (25 cycles a
                                        ; ... line to its 57): the beam can
                abx                     ; ... catch only one line of him half
                abx                     ; ... way between two places
                ldx     0,x
                ldab    wbx
                abx
                ldd     abuf+0
                std     0,x
                ldd     abuf+2
                std     2,x
                ldab    #32
                abx
                ldd     abuf+4
                std     0,x
                ldd     abuf+6
                std     2,x
                ldab    #32
                abx
                ldd     abuf+8
                std     0,x
                ldd     abuf+10
                std     2,x
                ldab    #32
                abx
                ldd     abuf+12
                std     0,x
                ldd     abuf+14
                std     2,x
                ldab    #32
                abx
                ldd     abuf+16
                std     0,x
                ldd     abuf+18
                std     2,x
                ldab    #32
                abx
                ldd     abuf+20
                std     0,x
                ldd     abuf+22
                std     2,x
                ldab    #32
                abx
                ldd     abuf+24
                std     0,x
                ldd     abuf+26
                std     2,x
                ldab    #32
                abx
                ldd     abuf+28
                std     0,x
                ldd     abuf+30
                std     2,x
                ldab    #32
                abx
                ldd     abuf+32
                std     0,x
                ldd     abuf+34
                std     2,x
                ldab    #32
                abx
                ldd     abuf+36
                std     0,x
                ldd     abuf+38
                std     2,x
                ldab    #32
                abx
                ldd     abuf+40
                std     0,x
                ldd     abuf+42
                std     2,x
                ldab    #32
                abx
                ldd     abuf+44
                std     0,x
                ldd     abuf+46
                std     2,x
                ldab    #32
                abx
                ldd     abuf+48
                std     0,x
                ldd     abuf+50
                std     2,x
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
                ldab    t2              ; (frame*4 + shift) * 72 (his blank: at
                andb    #3              ; ... one shift only, the last)
                ldaa    tmp
                cmpa    #AF_X
                bne     +
                clrb
+               asla
                asla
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
                PSKIP
                clr     fire_cool
                jsr     pace_norm       ; (quick-step: in the room cleared only)
                jsr     robots_off      ; (the last room's robots gone)
                jsr     shots_clear
                jsr     haze_reset      ; (HAZE gone, the room's clock afresh,
                clr     hz_free         ; ... running: see new_game)
                jsr     obj_erase_cur   ; (the room's object and gate off: they're
                jsr     gate_erase      ; ... over floor the new room may keep)
                jsr     chal_erase
                ldaa    #AF_X           ; (his blank where he is: the new room
                staa    frame           ; ... draws over it where it differs,
                jsr     amos_draw       ; ... the rest stays floor)
                jsr     build
                jsr     haze_lair       ; (the lair: its clock, now it's known)
                jsr     draw
                jsr     bar
                ldab    room            ; (its object: a spot afresh)
                jsr     spot_roll
                jsr     obj_show        ; its object, its gate, the corners
                jsr     gate_show
                jsr     chal_show       ; (a challenge: its walls)
                jsr     nav_init        ; (its ways round the barriers)
                ldaa    ex              ; (Amos where he comes in: the robots
                staa    ax              ; ... placed away from him)
                ldaa    ey
                staa    ay
                jsr     robots_on       ; (its robots)
                jsr     status
                ldaa    ex
                staa    ax
                ldaa    ey
                staa    ay
                ldaa    #AF_S
                staa    frame
                ldaa    room            ; (the test's log: the room)
                DBGA
                rts

; ---------------------------------------------------------------- a play
; new_game: the new game's overlay (score, lives, keys, this play's
; objects); the start
new_game:
                ldaa    #OV_NEWGAME     ; this play's objects: the overlay
                jsr     ovl_load        ; ... (from the SD: AMOS.OVL)
                bcs     ng_nofile
                jsr     OVL_BASE
                jsr     ovl_drop        ; (its area the room's cells again:
                ldaa    #$FF            ; ... the first room drawn whole)
                staa    drawn_area
#ifdef START_AT
                if      DEBUG           ; (a test's start: the overlay set it up)
                bra     ng_at
                endif
#endif
                ldaa    #START_ROOM     ; Amos at the start
                staa    room
                ldaa    #START_X        ; ... in the west arm, its middle (the
                staa    ex              ; ... start: walled off to the west)
                ldaa    #10*CY+(9*CY-AH)/2
                staa    ey
ng_at:          ldaa    #AF_X
                staa    frame
                clr     chal_clr
                clr     fire_cool
                jsr     enter           ; (the last game's object, gate, walls
                                        ; ... erased by it: nothing left over)
#ifdef START_AT
                ldaa    room            ; (a test's other start: the clock runs)
                cmpa    #START_ROOM
                bne     ng_nf
#endif
                inc     hz_free         ; (Mark: the start, a new game's first
ng_nf:          rts                     ; ... time in it, no HAZE till he leaves)

ng_nofile:      ldx     #TXT_AT(BAR_Y,7)   ; (no AMOS.OVL on the SD: said, and
                ldaa    #TXT_WHITE      ; ... stopped)
                staa    txt_col
                ldd     #s_nofile
                jsr     txt_str
-               bra     -

; kind_of: B = a room -> A its kind (0 open, 1 start, 2 lair, 3 challenge,
; 4 key challenge, 5 hall)
kind_of:
                ldaa    #ROOM_SIZE
                mul
                addd    #rooms+R_FLAGS
                std     tmpx
                ldx     tmpx
                ldaa    0,x
                lsra
                lsra
                lsra
                anda    #7
                rts

; rnd: A = a random byte (a 16-bit Galois shift register, stepped 8
; times: a bit a call made each call's byte nearly the last one's, shifted
; (robots placed along a line, too few)).  Uses A, B.
rnd:
                ldaa    #8
                staa    rnd_n
rnd_bit:        ldd     seed
                lsrd
                bcc     +
                eora    #$B4
+               std     seed
                dec     rnd_n
                bne     rnd_bit
                rts

; obj_where: the room's object -> its kind (ob_kind), its screen byte
; (ob_scr), its left pixel and top line (ob_x, ob_y); carry set if none
; (or taken)
obj_where:
                ldab    room
                ldx     #objs
                abx
                ldaa    0,x
                beq     ow_none
                bmi     ow_none         ; (taken)
                anda    #OB_KIND
                staa    ob_kind
                ldx     rp              ; its spot: the cell's column, row (a
                ldab    cur_spot        ; ... keyhole's, a challenge's: the
                bmi     ow_rec          ; ... room's first; else one of the 3x3
                aslb                    ; ... grid's boxes, drawn on entering)
                ldx     #box_spots
                abx
                bra     ow_at
ow_rec:         ldx     #rspots         ; (its own spot: rspots, by room)
                ldab    room
ow_find:        ldaa    0,x
                cmpa    #$FF
                beq     ow_rnone
                cba
                beq     ow_rfound
                inx
                inx
                inx
                bra     ow_find
ow_rnone:       ldx     #ow_zero        ; (none listed: the corner, never)
                bra     ow_at
ow_rfound:      inx
ow_at:          ldaa    0,x             ; (column: its bytes from the one left)
                deca
                staa    ob_bx
                asla
                asla
                staa    ob_x
                ldaa    1,x             ; (row: its lines from 3 over its middle)
                ldab    #CY
                mul
                subb    #3
                stab    ob_y
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldab    ob_bx
                abx
                stx     ob_scr
                clc
                rts
ow_none:        sec
                rts

; obj_show: the room's object drawn (if it has one, not taken)
obj_show:
                clr     ob_on
                jsr     obj_where
                bcs     +
                ldaa    #1
                staa    ob_on
                ldaa    ob_kind
                ldx     ob_scr
                jmp     pic
+               rts

; spot_roll: B = the room entered: where its object is this time
; (cur_spot): an open room's, the start's (not a keyhole), one of the 9
; boxes of the barriers' 3x3 grid at random (box_spots: their middles);
; else $FF, the room's own first spot.  On entering, after a death.
spot_roll:
                stab    sr_room
                ldaa    #$FF
                staa    cur_spot
                ldx     #objs
                abx
                ldaa    0,x
                beq     sr_r            ; (none,
                bmi     sr_r            ; ... taken,
                anda    #OB_KIND
                cmpa    #OB_HOLE
                bcs     +
                cmpa    #OB_HOLE+9
                bcs     sr_r            ; ... a keyhole: its own)
+               ldab    sr_room
                jsr     kind_of
                cmpa    #1              ; (open, or the start: 0, 1; a
                bhi     sr_r            ; ... challenge: its own)
                jsr     rnd             ; (0-8)
                ldab    #9
                mul
                staa    cur_spot
sr_r:           rts

; box_spots: the 3x3 grid's boxes' middles (cell column, row: an object's
; picture the cell and the one left, 12 lines from 3 above the row): all
; floor in every open room (barriers lie only on the grid's lines)
ow_zero:        fcb     0,0
box_spots:      fcb     11,5, 16,5, 21,5
                fcb     11,14, 16,14, 21,14
                fcb     11,23, 16,23, 21,23

; obj_erase_cur: the object shown, gone from the screen
obj_erase_cur:
                tst     ob_on
                beq     +
                clr     ob_on
                ldx     ob_scr
                jmp     pic_clear
+               rts

; pic: A = a picture (obj_art), X = its top-left screen byte: drawn
; (2 bytes a row, 12 rows, as they are)
pic:
                stx     dst
                ldab    #OBJ_H*2
                mul
                addd    #obj_art
                std     wptr
                ldaa    #OBJ_H
                staa    cnt
-               ldx     wptr
                ldd     0,x
                inx
                inx
                stx     wptr
                ldx     dst
                std     0,x
                ldab    #32
                abx
                stx     dst
                dec     cnt
                bne     -
                rts
; pic_over: pic, but only the picture's own pixels (its black ones
; leave what's there: a robot passing over it shows round it, not behind
; a black box)
pic_over:
                stx     dst
                ldab    #OBJ_H*2
                mul
                addd    #obj_art
                std     wptr
                ldaa    #OBJ_H
                staa    cnt
po_line:        ldx     wptr
                ldaa    0,x
                ldx     dst
                bsr     po_byte
                ldx     wptr
                ldaa    1,x
                inx
                inx
                stx     wptr
                ldx     dst
                inx
                bsr     po_byte
                ldx     dst
                ldab    #32
                abx
                stx     dst
                dec     cnt
                bne     po_line
                rts
po_byte:        staa    po_a            ; (A over X's byte: its mask, a pixel
                lsra                    ; ... on if either of its 2 bits is)
                oraa    po_a
                anda    #$55
                staa    po_m
                asla
                oraa    po_m
                coma
                anda    0,x
                oraa    po_a
                staa    0,x
                rts

; pic_clear: X = a picture's top-left screen byte: black
pic_clear:
                ldaa    #OBJ_H
                staa    cnt
-               clr     0,x
                clr     1,x
                ldab    #32
                abx
                dec     cnt
                bne     -
                rts

; things: Amos moved to (ax, ay): his box on the room's object? A key, a
; potion, a question mark: taken.  A keyhole: opened with its key (its
; gate gone); without it, solid: carry set (he stops).  On a shut gate:
; carry set too.
things:
                tst     gate_on         ; a gate shut: his box in it?
                beq     th_obj
                ldaa    gate_side
                bita    #8              ; (N: lines 0-5)
                beq     +
                ldab    ay
                cmpb    #CY
                bcs     th_gate
+               bita    #4              ; (E: the last byte)
                beq     +
                ldab    ax
                cmpb    #128-4-AW
                bhi     th_gate
+               bita    #2              ; (S)
                beq     +
                ldab    ay
                cmpb    #PLAY-CY-AH
                bhi     th_gate
+               bita    #1              ; (W: the first byte)
                beq     th_obj
                ldab    ax
                cmpb    #4
                bcs     th_gate
th_obj:         tst     ob_on           ; his box on the object's?
                beq     th_ok
                ldaa    ax
                suba    ob_x
                adda    #OBJ_W-1        ; (-7 .. 7: across, overlapping)
                cmpa    #2*OBJ_W-1
                bcc     th_ok
                ldaa    ay
                suba    ob_y
                adda    #OBJ_H-1
                cmpa    #OBJ_H+AH-1
                bcc     th_ok
                ldaa    ob_kind         ; touching it
                cmpa    #OB_HOLE
                bcs     th_key
                cmpa    #OB_HOLE+9
                bcs     th_hole
                cmpa    #OB_POTION
                beq     th_potion
                jmp     th_qmark
th_gate:        jsr     in_lair         ; a shut gate: he stops (in the lair,
                bne     th_stop         ; ... electrified like its walls: dead
                ldab    dx_             ; ... going into it; going away, free:
                ldaa    ax              ; ... sealed behind him as he stood)
                cmpa    #64
                bcs     +
                negb                    ; (the east's: into it is east)
+               tstb
                bpl     th_ok
                jsr     amos_dies
th_stop:        sec
                rts
; in_lair: Z set if the room is the lair (its kind, 2).  Uses A, X.
in_lair:        ldx     rp
                ldaa    R_FLAGS,x
                anda    #7<<3
                cmpa    #2<<3
                rts
th_ok:          clc
                rts
th_key:         suba    #OB_KEY         ; a key: held (at the end of the bar's line)
                ldab    hcount
                cmpb    #MAX_HELD
                bcc     +
                ldx     #hlist
                abx
                staa    0,x
                inc     hcount
+               jsr     key_bit
                oraa    held
                staa    held
                orab    held+1
                stab    held+1
                jsr     taken
                jsr     st_keys
                ldx     #fx_key
                jmp     th_sound
th_potion:      jsr     a_life          ; a potion: a life
                jsr     taken
                jsr     st_lives
                ldx     #fx_potion
                jmp     th_sound
th_hole:        suba    #OB_HOLE        ; a keyhole: its key held?
                staa    tmp
                jsr     key_bit
                anda    held
                bne     +
                andb    held+1
                beq     th_stop         ; (no: it's solid)
+               ldaa    tmp             ; yes: the key used up (out of the bar's
                jsr     unhold          ; ... line, the rest closed up), the
                ldaa    tmp             ; ... keyhole gone, its gate open
                jsr     key_bit
                coma
                comb
                anda    held
                andb    held+1
                staa    held
                stab    held+1
                ldaa    tmp
                jsr     key_bit
                oraa    opened
                staa    opened
                orab    opened+1
                stab    opened+1
                jsr     taken
                jsr     haze_flip
                jsr     gate_erase
                jsr     haze_flip
                jsr     st_keys
                ldx     #fx_open
                jmp     th_sound
th_qmark:       ldab    room            ; a question mark: points (the start's:
                cmpb    #START_ROOM     ; ... 500 and nothing more), maybe a
                bne     +               ; ... life, maybe HAZE's alarm
                ldaa    #5
                bra     th_pts
+
th_roll:        jsr     rnd             ; (400-1500: 4-15 hundreds)
                anda    #15
                cmpa    #12
                bcc     th_roll
                adda    #4
                jsr     to_bcd
                staa    tmp
                jsr     rnd             ; (a life: 1 in 4)
                anda    #3
                bne     +
                jsr     a_life
                jsr     st_lives
+               jsr     rnd             ; (HAZE's alarm: 1 in 4; HAZE's to come)
                anda    #3
                bne     +
                inc     alarms
                jsr     haze_alarm
+               ldaa    tmp
th_pts:         jsr     add_hundreds
                jsr     taken
                jsr     st_score
                ldx     #fx_qmark
th_sound:       ldaa    #4
                jsr     sfx
                clc
                rts

; taken: the room's object taken (gone for good this play) and off the screen
taken:
                ldab    room
                ldx     #objs
                abx
                ldaa    0,x
                oraa    #OB_TAKEN
                staa    0,x
                jsr     haze_flip       ; (HAZE off it a moment: see shots_flip)
                jsr     obj_erase_cur
                jmp     haze_flip

; unhold: A = a key: out of the held list, the ones after it moved up
unhold:
                ldx     #hlist
                ldab    hcount
                beq     uh_done
-               cmpa    0,x
                beq     +
                inx
                decb
                bne     -
                rts                     ; (not in it)
+               decb                    ; (B: the ones after it)
                beq     +
-               ldaa    1,x
                staa    0,x
                inx
                decb
                bne     -
+               dec     hcount
uh_done:        rts

; a_life: a life more (at most LIVES_MAX)
a_life:
                ldaa    lives
                cmpa    #LIVES_MAX
                bcc     +
                inc     lives
+               rts

; key_bit: A = a key (0-8) -> D its bit (A: keys 8-15's byte, B: 0-7's)
key_bit:
                tab
                cmpb    #8
                bcs     +
                ldaa    #1              ; (key 8: the high byte's bit 0)
                clrb
                rts
+               ldaa    #1
                tstb
                beq     +
-               asla
                decb
                bne     -
+               tab
                clra
                rts

; to_bcd: A = 0-99 -> A in BCD
to_bcd:
                clrb
-               cmpa    #10
                bcs     +
                suba    #10
                addb    #$10
                bra     -
+               aba
                rts

; add_hundreds: A = hundreds in BCD (two digits): added to the score; the
; high score kept
add_hundreds:
                clc
add_hcarry:     adca    score+1         ; (score: 3 BCD bytes, the hundreds
                daa                     ; ... and thousands the middle one)
                staa    score+1
                ldaa    score
                adca    #0
                daa
                staa    score
                ldd     score           ; a new high?
                subd    hiscore
                bhi     +
                bne     ++
                ldaa    score+2
                cmpa    hiscore+2
                bls     ++
+               ldd     score
                std     hiscore
                ldaa    score+2
                staa    hiscore+2
+               rts

; gate_show: the room's shut gate (a locked link's exit, its keyhole not
; opened yet) drawn: bars of its key's colors across the opening
gate_show:
                clr     gate_on
                jsr     in_lair         ; (the lair: its escape sealed, east,
                bne     +               ; ... till the missile's self-destruct)
                ldaa    #4
                staa    gate_side
cp_gate:        ldaa    #$28            ; (orange bars: its walls' color)
                staa    gate_pat
                inc     gate_on
                jmp     gate_draw
+               ldx     rp
                ldaa    R_GATE,x
                beq     gs_none
                staa    gate_side
                ldab    R_GKEY,x
                decb
                stab    gate_key
                tba
                jsr     key_bit
                anda    opened
                bne     gs_none
                andb    opened+1
                bne     gs_none
                ldaa    #1
                staa    gate_on
                ldab    gate_key        ; its colors: the keyhole's picture's
                addb    #OB_HOLE        ; ... first row (the top's color)
                ldaa    #OBJ_H*2
                mul
                addd    #obj_art+2
                std     tmpx
                ldx     tmpx
                ldaa    0,x             ; (a byte of it: 4 pixels of the color)
                anda    #$3C            ; (its middle two: a bar)
                staa    gate_pat
                jmp     gate_draw
gs_none:        rts

; gate_erase: the gate drawn, gone (floor)
gate_erase:
                tst     gate_on
                beq     +
                clr     gate_on
                clr     gate_pat
                jmp     gate_draw
+               rts

; gate_draw: the gate's bytes, gate_pat on every other pair of lines (or
; all black, gate_pat 0)
gate_draw:
                ldaa    gate_side
                bita    #1              ; W: byte 0, the arm's lines
                beq     +
                ldx     #SCREEN+10*CY*32
                jsr     gd_col
+               ldaa    gate_side
                bita    #4              ; E: byte 31
                beq     +
                ldx     #SCREEN+10*CY*32+31
                jsr     gd_col
+               ldaa    gate_side
                bita    #8              ; N: bytes 13-19, lines 0-5
                beq     +
                ldx     #SCREEN+13
                jsr     gd_row
+               ldaa    gate_side
                bita    #2              ; S: lines 168-173
                beq     +
                ldx     #SCREEN+(PLAY-CY)*32+13
                jsr     gd_row
+               rts
gd_col:         ldab    #9*CY           ; (54 lines)
-               ldaa    gate_pat
                bitb    #2
                bne     +
                clra
+               staa    0,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                rts
gd_row:         ldab    #CY
-               ldaa    gate_pat
                bitb    #2
                bne     +
                clra
+               staa    0,x
                staa    1,x
                staa    2,x
                staa    3,x
                staa    4,x
                staa    5,x
                staa    6,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                rts

; status: the corners: high score and score (top left), lives (top
; right), keys held (bottom right); st_score, st_lives, st_keys each alone
status:
                jsr     st_score
                jsr     st_lives
                jmp     st_keys
st_score:
                jsr     haze_corner     ; (HAZE off the corner a moment)
                ldx     #SCREEN+1*32    ; the score's corner: black
                ldab    #20
-               clr     0,x
                clr     1,x
                clr     2,x
                clr     3,x
                clr     4,x
                clr     5,x
                clr     6,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                ldaa    #TXT_WHITE
                staa    txt_col
                ldaa    #3
                staa    tx_n
                ldx     #TXT_AT(4,1)    ; (Mark: the high score white on top,
                ldd     #hiscore        ; ... this game's orange under it, as
                jsr     txt_bcd         ; ... the bar's room and area)
cp_score:       ldaa    #TXT_ORANGE
                staa    txt_col
                ldaa    #3
                staa    tx_n
                ldx     #TXT_AT(12,1)
                ldd     #score
                jsr     txt_bcd
                jmp     haze_corner
st_lives:
                jsr     haze_corner     ; (HAZE off the corner a moment)
                ldx     #SCREEN+1*32+25 ; lives in reserve (but the one playing):
                jsr     st_clear        ; ... black, then a little Amos each
                clr     tmp
-               ldaa    tmp
                inca
                cmpa    lives
                bcc     +
                ldaa    tmp
                jsr     st_place
                addd    #SCREEN+3*32+25
                std     tmpx
                ldx     tmpx
                ldaa    #OB_LIFE
                jsr     pic_at
                inc     tmp
                bra     -
+               jmp     haze_corner
st_keys:
                ldx     #SCREEN+KEYS_Y*32+KEYS_B ; the keys held: in the bar, between
                ldab    #OBJ_H          ; ... the room's number and the area's,
-               clr     0,x             ; ... in the order taken
                clr     1,x
                clr     2,x
                clr     3,x
                clr     4,x
                clr     5,x
                clr     6,x
                clr     7,x
                clr     8,x
                clr     9,x
                clr     10,x
                clr     11,x
                clr     12,x
                clr     13,x
                clr     14,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                clr     tmp
st_key:         ldaa    tmp
                cmpa    hcount
                bcc     +
                asla                    ; (its place: byte, shift)
                tab
                ldx     #key_cols
                abx
                ldaa    1,x
                staa    ishift
                ldab    0,x
                ldx     #SCREEN+KEYS_Y*32+KEYS_B
                abx
                pshx
                ldx     #hlist
                ldab    tmp
                abx
                ldaa    0,x
                adda    #OB_KEY
                pulx
                jsr     pic_at
                inc     tmp
                bra     st_key
+               rts
key_cols:       fcb     0,0, 2,2, 5,0, 7,2, 10,0, 12,2  ; (10 pixels apart)

; st_clear: X = a corner's top-left byte: 7 bytes x 44 lines black
st_clear:
                ldab    #44
-               clr     0,x
                clr     1,x
                clr     2,x
                clr     3,x
                clr     4,x
                clr     5,x
                clr     6,x
                pshb
                ldab    #32
                abx
                pulb
                decb
                bne     -
                rts
; st_place: A = an icon's number (0-8) -> D its byte's offset in a corner
; (3 a row, 10 pixels apart: a black gap between; rows 14 lines apart),
; ishift its pixels past that byte (0 or 2)
st_place:
                clrb
-               cmpa    #3
                bcs     +
                suba    #3
                addb    #14
                bra     -
+               asla                    ; (its column: its byte, its shift)
                psha
                ldaa    #32             ; (its row's lines * 32)
                mul
                std     tmpx
                pulb
                ldx     #st_cols
                abx
                ldaa    1,x
                staa    ishift
                ldab    0,x
                clra
                addd    tmpx
                rts
st_cols:        fcb     0,0, 2,2, 5,0   ; (pixels 0, 10, 20 across: byte, shift)

; pic_at: A = a picture, X = a byte of a black panel, ishift = pixels past
; it (0-3): drawn there (ORed in, its rows shifted)
pic_at:
                tst     ishift
                bne     +
                jmp     pic
+               stx     dst
                ldab    #OBJ_H*2
                mul
                addd    #obj_art
                std     wptr
                ldaa    #OBJ_H
                staa    cnt
pa_row:         ldx     wptr
                ldd     0,x
                inx
                inx
                stx     wptr
                std     arow            ; (the row, 3 bytes: shifted right)
                clr     arow+2
                ldab    ishift
                aslb
-               lsr     arow
                ror     arow+1
                ror     arow+2
                decb
                bne     -
                ldx     dst
                ldaa    0,x
                oraa    arow
                staa    0,x
                ldaa    1,x
                oraa    arow+1
                staa    1,x
                ldaa    2,x
                oraa    arow+2
                staa    2,x
                ldab    #32
                abx
                stx     dst
                dec     cnt
                bne     pa_row
                rts

; touch: carry set if Amos in frame tf at (tx, ty) would have a pixel on a
; wall's or rock's: each of his 12 rows, each of the 3 bytes it covers,
; his pixels there against the cells' solid ones
touch:
                tst     chal_on         ; (quick: no challenge's walls, and
                bne     tc_full         ; ... every cell his box is in floor:
                ldaa    #171            ; ... nothing to touch; most of the
                ldab    ty              ; ... time, far cheaper than his 36
                mul                     ; ... bytes' pixels)
                lsra
                lsra
                staa    tc_r0           ; (his top's row: ty / 6,
                ldaa    #171
                ldab    ty
                addb    #AH-1
                mul
                lsra
                lsra
                suba    tc_r0           ; ... his bottom's, the rows between)
                inca
                staa    tc_nr
                ldab    tc_r0
                incb
                ldaa    #CROW
                mul
                addd    #cells+1
                std     tc_p
                ldab    tx
                lsrb
                lsrb
                ldx     tc_p
                abx
tc_q:           ldab    #3              ; (each cell floor: the lair's missile,
-               ldaa    0,x             ; ... booth too, to him: see solid)
                beq     +
                cmpa    #CELL_LAIR
                bne     tc_full
+               inx
                decb
                bne     -
                ldab    #CROW-3
                abx
                dec     tc_nr
                bne     tc_q
                clc
                rts
tc_full:        ldab    ty              ; his top line: its cell row, its line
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
                ldaa    ty              ; (his lines, his bytes: a challenge's
                staa    tline           ; ... walls)
                ldab    tx
                lsrb
                lsrb
                stab    tbx
tc_line:        ldx     cp
                ldab    0,x
                ldaa    #0
                jsr     tc_solid
                ldx     wptr
                tab
                andb    0,x             ; (solid & ~kept: his)
                cba
                bne     tc_hit
                ldx     cp
                ldab    1,x
                ldaa    #1
                jsr     tc_solid
                ldx     wptr
                tab
                andb    1,x
                cba
                bne     tc_hit
                ldx     cp
                ldab    2,x
                ldaa    #2
                jsr     tc_solid
                ldx     wptr
                tab
                andb    2,x
                cba
                bne     tc_hit
                ldd     wptr            ; the next row
                addd    #6
                std     wptr
                inc     tline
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
; tc_solid: B = a cell's code, A = his byte (0-2): the solid pixels there
; on line cl (tline), a challenge's walls' too
tc_solid:
                staa    t2
                jsr     solid
                psha
                ldab    tbx
                addb    t2
                ldaa    tline
                jsr     cw_mask
                tsx
                oraa    0,x
                ins
                rts

; ---------------------------------------------------------------- robots
; HAZE's guard robots.  A room's robots: as many each time it's entered
; (fixed for the game: rcount), placed at random clear of the walls and
; away from Amos.  A Thug heads for Amos (slowly), sliding along a wall in
; its way, stepping aside a while when it can't; robots stop at walls (only
; Amos dies on them).  Amos's shots kill them; one touching Amos kills him.
; Drawn by the engine's sprite manager (compiled halo sprites: never
; flicker), the table robs: MAXR robots.

; robots_off: every robot erased and gone
robots_off:
                jsr     rd_dirty
                ldx     #robs
ro_next:        stx     rp_
                ldd     O_SPR,x
                beq     ro_skip
                jsr     rbox_clear      ; (its box: one shot has no picture)
                ldx     rp_
                ldd     #0
                std     O_SPR,x
ro_skip:        ldx     rp_
                ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     ro_next
                rts

; robots_on: the room's robots, placed
robots_on:
                jsr     rd_dirty        ; (all drawn afresh)
                ldd     #THUG_FIRE*256+GOON_FIRE        ; (a while before the
                std     rf_t            ; ... first shots)
                clr     rh_nopts
                ldx     #0
                stx     rh_who
                jsr     rcount
                staa    tmp2
                bne     rn_some
                rts
rn_some:        ldx     #robs
                stx     rp_
rn_one:         ldaa    #60             ; (tries for a clear place)
                staa    rtry
rn_try:         jsr     rnd             ; a place: x 8 .. 128-AW-2, y 8 ..
                ldab    #128-AW-9       ; ... PLAY-AH-9 (scaled: every try
                mul                     ; ... in the room)
                adda    #8
                staa    rx
                jsr     rnd
                ldab    #PLAY-AH-16
                mul
                adda    #8
                staa    ry
                ldaa    rx              ; (away from Amos: 48 pixels, lines)
                suba    ax
                bcc     +
                nega
+               staa    tmp
                ldaa    ry
                suba    ay
                bcc     +
                nega
+               adda    tmp
                bcs     rn_far
                cmpa    #48
                bcs     rn_bad2
                bra     rn_far
rn_bad2:        jmp     rn_bad          ; (a try no good: far below)
rn_far:         ldaa    rx
                ldab    ry
                jsr     rclear          ; (clear of the walls)
                bcs     rn_bad2
                ldaa    rtry            ; (and of the robots placed, the first
                cmpa    #30             ; ... 30 tries: none on another; then
                bls     +               ; ... any (a narrow hall: they spread)
                ldaa    rx
                ldab    ry
                jsr     rovl
                bcs     rn_bad2
+
                ldx     rp_             ; placed: a Thug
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
                jsr     rnd             ; its kind: a Thug, a Goon, a Dork,
                ldab    #3              ; ... each as likely
                mul
                inca
                ldx     rp_
                staa    R_TYPE,x
                ldab    #1              ; (a Goon, a Dork: its first choice at
                stab    R_TMR,x         ; ... once)
                ldx     #rkind_spr      ; (its picture)
                deca
                asla
                tab
                abx
                ldd     0,x
                ldx     rp_
                std     O_SPR,x
                jsr     rnd             ; (its own speed: 20% either way of its
                ldab    #$40            ; ... kind's; a Dork's hops none yet)
                mul
                ldx     rp_
                ldab    R_TYPE,x
                cmpb    #RT_DORK
                bne     +
                clra
                bra     rn_spd
+               adda    #THUG_SPD-$20
                cmpb    #RT_GOON
                bne     rn_spd
                adda    #GOON_SPD-THUG_SPD
rn_spd:         staa    R_SPD,x
                jsr     rnd             ; (its own aim: -6 to 6)
                ldab    #13
                mul
                suba    #6
                ldx     rp_
                staa    R_AIM,x
                ldab    #OBJ_SIZE
                abx
                stx     rp_
                dec     tmp2
                beq     rn_done
                cpx     #robs_end
                beq     rn_done
                jmp     rn_one
rn_done:        rts
rn_bad:         dec     rtry
                beq     rn_done         ; (no place found: fewer robots)
                jmp     rn_try

; rcount: A = the room's robots (drawn afresh each time it's entered,
; and after a death; a hall as an open room; a challenge with its walls
; down (cleared: its guards; beaten or its object taken: an open room)
; the same); none in the start, a challenge with its walls up, the lair
rcount:
                if      DEBUG
                ldaa    norobots        ; (the tests: $A5, no robots)
                cmpa    #$A5
                beq     rc_none
                endif
                ldab    room
                beq     rc_none
                jsr     kind_of
                cmpa    #1
                beq     rc_none
                cmpa    #2
                beq     rc_none
                cmpa    #3              ; a challenge: its guards once its
                beq     rc_chal         ; ... walls are down (cleared), till
                cmpa    #4              ; ... its object's taken; none while
                bne     rc_some         ; ... they're up
rc_chal:        tst     chal_on         ; (walls down: cleared, beaten, its
                bne     rc_none         ; ... object taken: an open room's)
rc_some:        jsr     rnd             ; an open room or a hall alike, any
                ldab    #21             ; ... area: 1 to 6, the more the likelier
                mul                     ; ... (1 in 21, 2 in 21 ... 6 in 21: in
                tab                     ; ... and out again for an easy room
                ldx     #rc_odds        ; ... doesn't pay, Mark), afresh each
                abx                     ; ... time it's entered, after a death
                ldaa    0,x
                rts
rc_odds:        fcb     1,2,2,3,3,3,4,4,4,4,5,5,5,5,5,6,6,6,6,6,6
rc_none:        clra
                rts

; rclear: A = x, B = y (a robot's box's top-left): carry set if it'd be on
; a wall, rock or the edge (its box and a pixel round it, by cells)
rclear:
                cmpa    #RMARGIN        ; (clear of the screen's edges too: the
                bcs     rcl_no          ; ... exits, their gates)
                cmpa    #128-AW-RMARGIN
                bcc     rcl_no
                cmpb    #RMARGIN+2
                bcs     rcl_no
                cmpb    #PLAY-AH-RMARGIN-2
                bcc     rcl_no
                staa    t2              ; (the cells: columns (x-1)/4 .. (x+8)/4,
                deca                    ; ... rows (y-1)/6 .. (y+12)/6)
                lsra
                lsra
                staa    rc_c0
                ldaa    t2
                adda    #AW
                lsra
                lsra
                suba    rc_c0
                inca
                staa    rc_nc
                decb
                pshb
                ldaa    #171
                mul
                lsra
                lsra
                staa    rc_r0           ; (row of y-1)
                pulb
                addb    #AH+1
                ldaa    #171
                mul
                lsra
                lsra
                suba    rc_r0
                inca
                staa    rc_nr
                ldab    rc_r0           ; the first row's first cell
                incb
                ldaa    #CROW
                mul
                addd    #cells+1
                std     cp
                ldab    rc_c0
                ldx     cp
                abx
                stx     cp
rcl_row:        ldx     cp
                ldab    rc_nc
rcl_cell:       tst     0,x
                bne     rcl_no
                inx
                decb
                bne     rcl_cell
                ldd     cp
                addd    #CROW
                std     cp
                dec     rc_nr
                bne     rcl_row
                clc
                rts
rcl_no:         sec
                rts

rkind_spr:      fdb     thug0_dsc,goon0_dsc,dork0_dsc   ; (each kind's picture)

; rm_goon: a Goon (X = it): a diagonal of its own (R_AIM: bit 0 left,
; bit 1 up), kept a while (R_TMR), then another: at random, or (half the
; time) toward Amos (it doesn't see him: it gets in his way); moved as a
; Thug is (rm_step: its walls, the robots), turned back off what stops it
rm_goon:
                dec     R_TMR,x
                bne     rg_way
                jsr     rnd             ; (a while: 40 to 103 thinks)
                anda    #63
                adda    #40
                ldx     rp_
                staa    R_TMR,x
                jsr     rnd
                bmi     rg_amos
                anda    #3              ; (at random)
                bra     rg_set
rg_amos:        clrb                    ; (toward him)
                ldaa    ax
                cmpa    rx
                bcc     +
                orab    #1
+               ldaa    ay
                cmpa    ry
                bcc     +
                orab    #2
+               tba
rg_set:         ldx     rp_
                staa    R_AIM,x
rg_way:         ldaa    R_AIM,x         ; (its way: +-1, +-1)
                ldab    #1
                bita    #1
                beq     +
                ldab    #-1
+               stab    rdx
                ldab    #1
                bita    #2
                beq     +
                ldab    #-1
+               stab    rdy
                jmp     rm_step

; rm_dork: a Dork (X = it): squats a while (R_TMR thinks), then darts at
; Amos the straight way (across or down: the nearer to his line), hop by
; hop (R_SPD hops left, DORK_HOP thinks apart): each hop a character, 4
; pixels across or 8 lines down, its box cleared and drawn there (no
; halo can clear so far), unless a wall or a robot's there (the dart over)
rm_dork:
                tst     R_SPD,x
                bne     rd_dart
                dec     R_TMR,x         ; squatting
                beq     +
                jmp     rm_obj
+               clrb                    ; (aimed: 0 right, 1 left, 2 down, 3 up)
                ldaa    ax              ; (how far across, twice: wide pixels)
                suba    rx
                bcc     +
                nega
                incb                    ; (left)
+               asla
                bcc     +
                ldaa    #$FF
+               staa    tmp
                ldaa    ay              ; (how far down)
                suba    ry
                bcc     +
                nega
                cmpa    tmp
                bls     rd_aim          ; (nearer his line across: across)
                ldab    #3              ; (up)
                bra     rd_aim
+               cmpa    tmp
                bls     rd_aim
                ldab    #2              ; (down)
rd_aim:         ldx     rp_
                tst     R_AIM,x         ; (its last dart stopped by a wall:
                bpl     rd_aimok        ; ... any way at random, out of any
                jsr     rnd             ; ... corner; then at him again)
                anda    #3
                tab
                ldx     rp_
rd_aimok:
                stab    R_AIM,x
                jsr     rnd             ; (1 or 2 hops: short darts, often; Mark)
                anda    #1
                inca
                ldx     rp_
                staa    R_SPD,x
                ldaa    #1
                staa    R_TMR,x
rd_dart:        dec     R_TMR,x
                beq     +
                jmp     rm_obj
+               ldaa    #DORK_HOP
                staa    R_TMR,x
                ldaa    rx              ; (the hop: where it'd land)
                staa    rs_x
                ldaa    ry
                staa    rs_y
                ldab    R_AIM,x
                andb    #3
                bne     +
                ldaa    rs_x            ; (right)
                adda    #4
                staa    rs_x
                bra     rd_land
+               cmpb    #1
                bne     +
                ldaa    rs_x            ; (left)
                suba    #4
                staa    rs_x
                bra     rd_land
+               cmpb    #2
                bne     +
                ldaa    rs_y            ; (down)
                adda    #8
                staa    rs_y
                bra     rd_land
+               ldaa    rs_y            ; (up)
                suba    #8
                staa    rs_y
rd_land:        ldaa    rs_x
                ldab    rs_y
                cmpa    #RMARGIN        ; (there: clear of the edges, walls,
                                        ; ... robots?)
                bcs     rd_stop
                cmpa    #128-AW-RMARGIN
                bcc     rd_stop
                cmpb    #RMARGIN+2
                bcs     rd_stop
                cmpb    #PLAY-AH-RMARGIN-2
                bcc     rd_stop
                jsr     rclear          ; (a wall: the dart over; robots it
                bcs     rd_stop         ; ... goes through)
                jsr     shots_flip      ; (its box cleared: the shots off it a
                ldx     rp_             ; ... moment)
                jsr     rbox_clear
                jsr     shots_flip
                jsr     rob_obj         ; (on the object, where it was: the
                ldx     rp_             ; ... object drawn again, its box
                ldaa    rs_x            ; ... cleared over it)
                staa    rx
                suba    #thug0_PADX
                staa    O_X,x
                ldaa    rs_y
                staa    ry
                suba    #thug0_PADY
                staa    O_Y,x
                dec     R_SPD,x
                beq     rd_end
                jmp     rm_obj
rd_stop:        ldx     rp_
                clr     R_SPD,x
                ldaa    R_AIM,x         ; (stopped by a wall: next time a way
                oraa    #$80            ; ... at random)
                staa    R_AIM,x
rd_end:         jsr     rnd             ; (squats DORK_SQUAT to +15 thinks)
                anda    #15
                adda    #DORK_SQUAT
                ldx     rp_
                staa    R_TMR,x
                jmp     rm_obj

; rob_obj: a robot at (rx, ry) on the room's object (if shown): the
; object drawn again after the robots (ob_redraw)
rob_obj:
                tst     ob_on
                beq     ro_r
                ldaa    rx
                suba    ob_x
                adda    #AW
                cmpa    #2*AW+1
                bcc     ro_r
                ldaa    ry
                suba    ob_y
                adda    #AH
                cmpa    #2*AH+1
                bcc     ro_r
                inc     ob_redraw
ro_r:           rts

; rgrow_x: A = x, B = y: a robot a pixel across (rdx) to there: carry
; set if it can't; rgrow_y the same down (rdy).  Where it is now is clear
; (it got there by these), so only a new column (row) of cells its box
; takes in can stop it: rclear only then (a move in 4 across, 6 down);
; the screen's edges always
rgrow_x:
                cmpa    #RMARGIN
                bcs     rg_no
                cmpa    #128-AW-RMARGIN
                bcc     rg_no
                psha
                tst     rdx
                bmi     rgx_l
                adda    #AW             ; (right: its last column (x+8)/4 new?)
rgx_l:          anda    #3              ; (left: its first, (x-1)/4, new if x
                pula                    ; ... is a byte's first pixel)
                beq     rg_full
                jmp     rsep_x
rg_full:        psha
                pshb
                jsr     rclear
                pulb
                pula
                bcs     rg_no
                jmp     rsep_x
rg_no:          sec
                rts
rgrow_y:
                cmpb    #RMARGIN+2
                bcs     rg_no
                cmpb    #PLAY-AH-RMARGIN-2
                bcc     rg_no
                pshb                    ; (its rows (y-1)/6 .. (y+12)/6: down,
                tst     rdy             ; ... its last new if y+12 is a row's
                bmi     rgy_u           ; ... first line; up, its first if y is)
                addb    #AH
rgy_u:          stab    t2
                psha
                ldaa    #171            ; (t2 / 6, times 6: t2 again?)
                mul
                lsra
                lsra
                ldab    #6
                mul
                cmpb    t2
                pula
                pulb
                bne     rsep_y
                psha
                pshb
                jsr     rclear
                pulb
                pula
                bcs     rg_no
                jmp     rsep_y

; rsep_x: A = x, B = y, a robot's move across to there (rp_ the robot,
; rx its x now): carry set if it'd be on another robot and nearer it
; (none walks into another: they queue, spread; a move apart always
; allowed); rsep_y the same down (ry).  rovl: A, B: carry set if a box
; there is on any robot (placing).
rsep_x:
                clr     rs_axis
                bra     rs_go
rsep_y:         pshb                    ; (rs_axis 1: down)
                ldab    #1
                stab    rs_axis
                pulb
rs_go:          staa    rs_x
                stab    rs_y
                ldx     rp_             ; (Thugs alone keep apart, from each
                ldaa    R_TYPE,x        ; ... other: Goons, Dorks go through
                cmpa    #RT_THUG        ; ... robots, as robots through them;
                                        ; ... walls stop all)
                beq     +
                ldaa    rs_x
                clc
                rts
+               ldx     #robs
rs_next:        cpx     rp_             ; (not itself)
                beq     rs_skip
                ldd     O_SPR,x
                beq     rs_skip
                ldaa    R_TYPE,x        ; (a Thug's the only kind in its way)
                cmpa    #RT_THUG
                bne     rs_skip
                ldaa    O_X,x           ; (on it there?)
                adda    #thug0_PADX
                suba    rs_x
                adda    #AW-1
                cmpa    #2*AW-1
                bcc     rs_skip
                ldaa    O_Y,x
                adda    #thug0_PADY
                suba    rs_y
                adda    #AH-1
                cmpa    #2*AH-1
                bcc     rs_skip
                tst     rs_axis         ; (nearer it that way?)
                bne     rs_down
                ldaa    O_X,x
                adda    #thug0_PADX
                tab
                suba    rx
                bsr     rs_abs
                staa    rs_d
                tba
                suba    rs_x
                bsr     rs_abs
                cmpa    rs_d
                bcs     rs_no
                bra     rs_skip
rs_down:        ldaa    O_Y,x
                adda    #thug0_PADY
                tab
                suba    ry
                bsr     rs_abs
                staa    rs_d
                tba
                suba    rs_y
                bsr     rs_abs
                cmpa    rs_d
                bcs     rs_no
rs_skip:        ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     rs_next
                ldaa    rs_x
                ldab    rs_y
                clc
                rts
rs_no:          ldaa    rs_x
                ldab    rs_y
                sec
                rts
rs_abs:         tsta
                bpl     +
                nega
+               rts
rovl:
                staa    rs_x
                stab    rs_y
                ldx     #robs
rv_next:        cpx     rp_
                beq     rv_skip
                ldd     O_SPR,x
                beq     rv_skip
                ldaa    O_X,x
                adda    #thug0_PADX
                suba    rs_x
                adda    #AW-1
                cmpa    #2*AW-1
                bcc     rv_skip
                ldaa    O_Y,x
                adda    #thug0_PADY
                suba    rs_y
                adda    #AH-1
                cmpa    #2*AH-1
                bcs     rs_no
rv_skip:        ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     rv_next
                clc
                rts

; robots_move: each robot its move (a Thug: toward Amos, round walls); any
; touching Amos: he's dead
robots_move:
                clr     ob_redraw
                jsr     nav_plan        ; (Amos's place: the ways to him)
#if UPDATE == 1
                ldaa    frame_count     ; half the robots move each frame (the
                anda    #1              ; ... rest only see if they touch him;
                staa    rhalf           ; ... at 30 a second, all each pass)
#else
                clr     rhalf
#endif
                ldx     #robs
rm_next:        stx     rp_
                ldaa    R_TYPE,x        ; shot: scrambled a moment, then gone
                cmpa    #RT_DIE
                bne     rm_live
                ldd     O_SPR,x
                beq     rm_live
                jsr     rdying
                jmp     rm_skip
rm_live:
#if UPDATE == 1
                ldaa    rhalf           ; (this one's turn: every other frame,
                eora    #1              ; ... its neighbour's the other)
                staa    rhalf
#endif
                ldd     O_SPR,x
                bne     +
                jmp     rm_skip
+               ldaa    O_X,x           ; its box (and where it was)
                adda    #thug0_PADX
                staa    rx
                staa    rox
                ldaa    O_Y,x
                adda    #thug0_PADY
                staa    ry
                staa    roy
                tst     dead            ; touching Amos?
                bne     rm_go
                ldaa    rx
                suba    ax
                adda    #AW-1
                cmpa    #2*AW-1
                bcc     rm_go
                ldaa    ry
                suba    ay
                adda    #AH-1
                cmpa    #2*AH-1
                bcc     rm_go
                jsr     amos_dies       ; (caught)
                ldx     rp_
rm_go:          tst     rhalf           ; not its turn: stands
                beq     +
                jmp     rm_anim
+
                if      DEBUG
                ldaa    rfreeze         ; (the tests: $A5, robots stand still)
                cmpa    #$A5
                bne     +
                jmp     rm_anim
+
                endif
                ldx     rp_             ; (its kind's own ways)
                ldaa    R_TYPE,x
                cmpa    #RT_GOON
                bne     +
                jmp     rm_goon
+               cmpa    #RT_DORK
                bne     +
                jmp     rm_dork
+               jsr     rtarget         ; (where it heads: Amos, or the way to
                clr     rdx             ; ... him round the barriers)
                clr     rdy
                ldaa    rx              ; that way (a pixel's slack; compared,
                adda    #AW/2           ; ... not subtracted: a hall's 174 lines
                staa    tmp             ; ... overflowed a signed byte, and one
                ldaa    tgx             ; ... far below walked away)
                cmpa    tmp
                beq     rm_ay
                bhi     rm_right
                ldaa    tmp
                suba    tgx
                cmpa    #1
                bls     rm_ay
                dec     rdx
                bra     rm_ay
rm_right:       suba    tmp
                cmpa    #1
                bls     rm_ay
                inc     rdx
rm_ay:          ldaa    ry
                adda    #AH/2
                staa    tmp
                ldaa    tgy
                cmpa    tmp
                beq     rm_step
                bhi     rm_down
                ldaa    tmp
                suba    tgy
                cmpa    #1
                bls     rm_step
                dec     rdy
                bra     rm_step
rm_down:        suba    tmp
                cmpa    #1
                bls     rm_step
                inc     rdy
rm_step:        clr     rblk
                ldx     rp_             ; across: a pixel when the fraction carries
                ldaa    rdx
                beq     rm_y
                ldaa    R_SPD,x         ; (its own speed: no two in step)
                bne     +
                ldaa    #THUG_SPD
+               ldab    R_TYPE,x        ; (a Goon: across half its speed down,
                cmpb    #RT_GOON        ; ... a pixel across to two lines: the
                bne     +               ; ... screen's true diagonal)
                lsra
+               adda    O_XF,x
                staa    O_XF,x
                bcc     rm_y
                ldaa    rx
                adda    rdx
                ldab    ry
                jsr     rgrow_x
                bcs     rm_xb
                ldx     rp_
                ldaa    O_X,x
                adda    rdx
                staa    O_X,x
                ldaa    rx
                adda    rdx
                staa    rx
                bra     rm_y
rm_xb:          ldaa    rblk            ; (blocked across: bit 0)
                oraa    #1
                staa    rblk
rm_y:           ldx     rp_             ; down the same
                ldaa    rdy
                beq     rm_anim
                ldaa    R_SPD,x
                bne     +
                ldaa    #THUG_SPD
+               adda    O_YF,x
                staa    O_YF,x
                bcc     rm_anim
                ldaa    rx
                ldab    ry
                addb    rdy
                jsr     rgrow_y
                bcs     rm_yb
                ldx     rp_
                ldaa    O_Y,x
                adda    rdy
                staa    O_Y,x
                ldaa    ry
                adda    rdy
                staa    ry
                bra     rm_anim
rm_yb:          ldaa    rblk            ; (down: bit 1)
                oraa    #2
                staa    rblk
rm_anim:        ldx     rp_
                ldaa    R_TYPE,x
                cmpa    #RT_THUG        ; (a Thug's legs; a Goon bounces off
                beq     rm_frame        ; ... what stops it: that way turned
                cmpa    #RT_GOON        ; ... back)
                bne     rm_obj
                ldaa    R_AIM,x
                eora    rblk
                staa    R_AIM,x
                clr     rblk
                bra     rm_obj
rm_frame:       ldx     rp_             ; its legs: a step every 8 frames, a
                ldaa    rx              ; ... frame changed only when it hasn't
                cmpa    rox             ; ... moved (no trail: see robots.spr)
                bne     rm_obj
                ldaa    ry
                cmpa    roy
                bne     rm_obj
                ldaa    frame_count
                anda    #8
                bne     rm_f1
                ldd     #thug0_dsc
                bra     rm_fset
rm_f1:          ldd     #thug1_dsc
rm_fset:        std     O_SPR,x
rm_obj:         jsr     rob_obj         ; on the room's object: it's drawn again
                                        ; ... after the robots
rm_skip:        ldx     rp_
                ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                beq     +
                jmp     rm_next
+               rts

; ---------------------------------------------------------------- the way
; A plus room's places: the 9 boxes of its barriers' 3x3 grid (0-8: column
; + 3 x row) and its two arms (9 west, 10 east); a barrier lies only on the
; grid's lines, so two neighbouring boxes are joined unless the segment
; between them is there (the room's barrier mask).  When Amos is in
; another place, the next place on the way to him from each (nav_next:
; the edge to cross); a robot heads for the middle of that edge, or, in
; his place, for him.  (A hall: no grid, straight for him.)

; nav_init: entering a room: its open edges
nav_init:
                clr     nav_on
                ldaa    #$FF
                staa    amos_node
                ldx     rp
                ldaa    R_FLAGS,x
                bita    #F_HALL
                beq     ni_plus
                rts
ni_plus:        inc     nav_on
                ldd     R_SEGS,x
                std     segw
                clr     tmp             ; (each edge: open?)
ni_edge:        ldab    tmp
                ldaa    #5
                mul
                addd    #nav_edges
                std     tmpx
                ldx     tmpx
                ldab    2,x             ; (its segment)
                clra
                cmpb    #$FF
                beq     ni_open
                ldx     #segw+1         ; (bit seg of the mask: the low byte
                cmpb    #8              ; ... 0-7, the high 8-11)
                bcs     +
                subb    #8
                ldx     #segw
+               ldaa    0,x
-               tstb
                beq     +
                lsra
                decb
                bra     -
+               anda    #1
                eora    #1              ; (a segment: shut)
                bra     ni_set
ni_open:        ldaa    #1
ni_set:         ldx     #nav_open
                ldab    tmp
                abx
                staa    0,x
                inc     tmp
                ldaa    tmp
                cmpa    #NEDGES
                bne     ni_edge
                ldx     #nav_adj        ; each place's neighbours (none yet:
                ldab    #NPLACES*8      ; ... $FF)
ni_clr:         ldaa    #$FF
                staa    0,x
                inx
                decb
                bne     ni_clr
                clr     tmp             ; (each open edge: each end's list)
ni_adj:         ldx     #nav_open
                ldab    tmp
                abx
                tst     0,x
                beq     ni_anext
                ldaa    #5
                mul
                addd    #nav_edges
                std     tmpx
                ldx     tmpx
                ldaa    0,x
                ldab    1,x
                jsr     ni_add
                ldx     tmpx
                ldaa    1,x
                ldab    0,x
                jsr     ni_add
ni_anext:       inc     tmp
                ldaa    tmp
                cmpa    #NEDGES
                bne     ni_adj
                clr     nb_p            ; (the way to each place from each:
ni_all:         ldaa    nb_p            ; ... nav_all, a row a place, so
                jsr     nav_bfs         ; ... Amos changing place costs a
                ldaa    nb_p            ; ... row's copy, not a search)
                ldab    #NPLACES
                mul
                addd    #nav_all
                std     tmpx
                ldx     #nav_next
                ldab    #NPLACES
ni_cp:          ldaa    0,x
                pshx
                ldx     tmpx
                staa    0,x
                inx
                stx     tmpx
                pulx
                inx
                decb
                bne     ni_cp
                inc     nb_p
                ldaa    nb_p
                cmpa    #NPLACES
                bne     ni_all
ni_done:        rts
; ni_add: A = a place, B = a neighbour (by edge tmp): in A's list (its
; first free slot: 4 of them, each the neighbour and the edge)
ni_add:
                stab    t2
                ldab    #8
                mul                     ; (A * 8: D)
                addd    #nav_adj
                std     wptr
                ldx     wptr
ni_slot:        ldaa    0,x
                cmpa    #$FF
                beq     ni_put
                inx
                inx
                bra     ni_slot
ni_put:         ldaa    t2
                staa    0,x
                ldaa    tmp
                staa    1,x
                rts

; node_of: A = x, B = y (a point, pixels, lines) -> A its place
node_of:
                lsra                    ; (its cell across)
                lsra
                cmpa    #8
                bcs     no_w
                cmpa    #24
                bcc     no_e
                clr     tmp
                cmpa    #13
                bcs     +
                inc     tmp
                cmpa    #18
                bcs     +
                inc     tmp
+               ldaa    #171            ; (its cell down: y * 171 / 1024)
                mul
                lsra
                lsra
                ldab    tmp
                cmpa    #9
                bcs     +
                addb    #3
                cmpa    #19
                bcs     +
                addb    #3
+               tba
                rts
no_w:           ldaa    #9
                rts
no_e:           ldaa    #10
                rts

; nav_plan: Amos's place; when it's changed, every place's next edge on
; the way to him (nav_next: his place's row of nav_all, made on entering)
nav_plan:
                tst     nav_on
                bne     +
                rts
+               ldaa    ax
                adda    #AW/2
                ldab    ay
                addb    #AH/2
                jsr     node_of
                cmpa    amos_node
                bne     +
                rts
+               staa    amos_node
                if      DEBUG
                ldd     FRC             ; (the tests: the lookup's cycles)
                std     nav_t0
                endif
                ldaa    amos_node
                ldab    #NPLACES        ; (his place's row of nav_all: each
                mul                     ; ... place's next edge to him)
                addd    #nav_all
                std     tmpx
                ldx     tmpx
                ldd     0,x
                std     nav_next
                ldd     2,x
                std     nav_next+2
                ldd     4,x
                std     nav_next+4
                ldd     6,x
                std     nav_next+6
                ldd     8,x
                std     nav_next+8
                ldaa    10,x
                staa    nav_next+10
                if      DEBUG
                ldd     FRC
                subd    nav_t0
                std     nav_cyc
                endif
                rts

; nav_bfs: A = a place: every place's next edge on the way to it
; (nav_next: a breadth-first search over the open edges, each place
; once; about 3,200 cycles: done for each place on entering the room)
nav_bfs:
                staa    nb_src
                ldx     #nav_dist       ; (none reached; his 0)
                ldab    #NPLACES
np_clr:         ldaa    #$7F
                staa    0,x
                ldaa    #$FF
                staa    NPLACES,x       ; (nav_next)
                inx
                decb
                bne     np_clr
                ldx     #nav_dist
                ldab    nb_src
                abx
                clr     0,x
                ldaa    nb_src          ; (the queue: its place)
                staa    nav_q
                clr     nq_head
                ldaa    #1
                staa    nq_tail
np_take:        ldab    nq_head         ; a place from the queue
                cmpb    nq_tail
                bne     np_have
                rts
np_have:        ldx     #nav_q
                abx
                ldaa    0,x
                staa    nq_cur
                inc     nq_head
                ldab    #8              ; its neighbours (its list)
                mul
                addd    #nav_adj
                std     wptr
                ldx     wptr
                ldab    #4
                stab    tmp
np_nb:          ldaa    0,x
                cmpa    #$FF
                beq     np_take
                stx     wptr
                tab                     ; (not reached yet: one more step)
                ldx     #nav_dist
                abx
                ldaa    0,x
                cmpa    #$7F
                bne     np_nnext
                stab    t2              ; (its number)
                pshx
                ldx     #nav_dist
                ldab    nq_cur
                abx
                ldaa    0,x
                inca
                pulx
                staa    0,x
                pshx
                ldx     wptr
                ldaa    1,x             ; (its edge)
                pulx
                staa    NPLACES,x       ; (nav_next)
                ldx     #nav_q          ; (queued)
                ldab    nq_tail
                abx
                ldaa    t2
                staa    0,x
                inc     nq_tail
np_nnext:       ldx     wptr
                inx
                inx
                dec     tmp
                bne     np_nb
                jmp     np_take

; rtarget: the robot at (rx, ry) -> tgx, tgy: where it heads (a point)
rt_ret:         rts
rtarget:
                ldx     rp_             ; (Amos, unless the way's round: a
                ldab    R_AIM,x         ; ... little off his middle, its own
                stab    t2              ; ... way: across one way, down the
                ldaa    ax              ; ... other; no two the same; kept on
                adda    #AW/2           ; ... the screen: not below 0)
                tst     t2
                bpl     rta_xp
                adda    t2
                bcs     rta_x           ; (a negative added: a carry if >= 0)
                clra
                bra     rta_x
rta_xp:         adda    t2
rta_x:          staa    tgx
                ldaa    ay
                adda    #AH/2
                tst     t2
                bmi     rta_yn
                suba    t2
                bcc     rta_y
                clra
                bra     rta_y
rta_yn:         suba    t2
rta_y:          staa    tgy
                tst     nav_on
                beq     rt_ret
                ldaa    rx
                adda    #AW/2
                ldab    ry
                addb    #AH/2
                jsr     node_of
                staa    rnode
                cmpa    amos_node
                beq     rt_ret
                ldx     #nav_next
                tab
                abx
                ldab    0,x
                cmpb    #$FF
                beq     rt_ret         ; (no way: straight for him)
                stab    tmp             ; (the edge)
                ldaa    #5
                mul
                addd    #nav_edges
                std     tmpx
                ldx     tmpx
                ldaa    3,x             ; (the edge's middle, and a little past
                staa    tgx             ; ... it into the next place, so it's
                ldaa    4,x             ; ... crossed: its first place is left
                staa    tgy             ; ... or above, its second right, below)
                ldab    #1              ; (the way across: into the second
                ldaa    0,x             ; ... place, or back into the first)
                cmpa    rnode
                beq     +
                ldab    #-1
+               stab    t2
                ldaa    tmp             ; (edges 0-5, 12, 13 across: x;
                cmpa    #6              ; ... 6-11 down: y)
                bcs     rt_x
                cmpa    #12
                bcc     rt_x
                ldaa    #18
                tst     t2
                bpl     +
                nega
+               adda    tgy
                staa    tgy
                ldaa    rx              ; (not lined up with the way through
                adda    #AW/2           ; ... yet: across first, in its own
                suba    tgx             ; ... place; going straight for the
                bsr     rt_abs          ; ... far side it could catch a
                cmpa    #1              ; ... barrier's corner, held both ways:
                                        ; ... the way's middle, no aim of its own)
                bls     +
                ldaa    ry
                adda    #AH/2
                staa    tgy
+               rts
rt_x:           ldaa    #12
                tst     t2
                bpl     +
                nega
+               adda    tgx
                staa    tgx
                ldaa    ry              ; (not lined up: down first)
                adda    #AH/2
                suba    tgy
                bsr     rt_abs
                cmpa    #8
                bls     rt_done
                ldaa    rx
                adda    #AW/2
                staa    tgx
rt_done:        rts
rt_abs:         tsta
                bpl     +
                nega
+               rts

nav_edges:      ; (a place, another, the barrier segment between them ($FF:
                ; ... none), the middle of their shared edge: x, y)
                fcb     0,1,$06,54,27
                fcb     3,4,$07,54,84
                fcb     6,7,$08,54,141
                fcb     1,2,$09,74,27
                fcb     4,5,$0A,74,84
                fcb     7,8,$0B,74,141
                fcb     0,3,$00,40,57
                fcb     1,4,$01,62,57
                fcb     2,5,$02,84,57
                fcb     3,6,$03,40,117
                fcb     4,7,$04,62,117
                fcb     5,8,$05,84,117
                fcb     9,3,$FF,30,84
                fcb     5,10,$FF,98,84

; robot_hit: A = x, B = y, a shot's tip: carry set if it's in a robot's
; box: the robot gone, its points (a Thug 10)
robot_hit:
                staa    hx
                stab    hy
                ldx     #robs
rh_next:        ldd     O_SPR,x
                bne     +
                jmp     rh_skip
+               cpx     rh_who          ; (a robot's shot: not the one that
                bne     +               ; ... fired it)
                jmp     rh_skip
+               ldaa    hx
                suba    O_X,x
                suba    #thug0_PADX
                cmpa    #AW
                bcc     rh_skip2
                ldaa    hy
                suba    O_Y,x
                suba    #thug0_PADY
                cmpa    #AH
                bcs     rh_in
rh_skip2:       jmp     rh_skip
rh_in:          stx     rp_             ; hit: the shot's last image XORed off
                ldaa    sv_new          ; ... first (as the screen still is), not
                cmpa    #SH_NEW         ; ... to be erased again; then the
                beq     +               ; ... robot's whole box (its halo too:
                ldaa    sv_ox           ; ... floor, all of it) black
                staa    sx_x
                ldaa    sv_oy
                staa    sx_y
                jsr     shot_xor
                ldaa    #SH_NEW
                staa    sv_new
+               ldx     rp_
                ldaa    R_TYPE,x        ; (one already shot: the shot stops on
                cmpa    #RT_DIE         ; ... it, nothing more; it's redrawn
                beq     rh_done         ; ... every frame: no XOR across it)
                ldx     shp             ; (scrambled a moment: rdying; the
                stx     sfl_skip        ; ... other shots off its box a
                jsr     shots_flip      ; ... moment: their XOR kept)
                ldx     rp_
                jsr     rbox_mess
                jsr     shots_flip
                ldx     #0
                stx     sfl_skip
                ldx     rp_
                ldaa    R_TYPE,x        ; (its kind: its points, below)
                staa    rh_kind
                ldd     #rnone_dsc      ; (the manager draws nothing of it)
                std     O_SPR,x
                ldaa    #RT_DIE
                staa    R_TYPE,x
                ldaa    rh_kind         ; (its kind kept: its debris's outline)
                staa    R_SPD,x
                ldaa    #RDIE_T
                staa    R_TMR,x
                tst     rh_nopts        ; (shot by a robot: no points)
                bne     rh_np
                ldaa    rh_kind         ; (its points: 10 a Thug, 20 a Goon, 30
                bne     +               ; ... a Dork: BCD, the tens; a kind of 0,
                ldaa    #RT_THUG        ; ... a test's: a Thug's)
+               asla
                asla
                asla
                asla
                jsr     add_tens
                jsr     st_score
rh_np:          ldx     #fx_robot
                ldaa    #3
                jsr     sfx
                jsr     cleared         ; (the last: Amos quick-steps)
rh_done:        ldaa    hx
                ldab    hy
                sec
                rts
rh_skip:        ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                beq     rh_none
                jmp     rh_next
rh_none:        ldaa    hx
                ldab    hy
                clc
                rts

; robots_draw: each live robot drawn (its sprite: art and halo) only
; when it's changed since it was last: moved, or its frame (rd_tab: its
; last place and frame); a robot moves a pixel at most between drawings,
; so its halo still clears what it leaves.  (The sprite manager's
; spr_update_all drew every one every frame: a Thug moves a pixel every
; third frame or so.)  rd_dirty: all drawn afresh (placed, or a box
; cleared or scrambled by them).
robots_draw:
                ldx     #rd_near        ; (first: the robots near one that's
                ldab    #MAXR           ; ... changed, at its new place or its
rdn_clr:        clr     0,x             ; ... old, drawn again too, after it:
                inx                     ; ... its drawing, its halo, would leave
                decb                    ; ... them part wiped, robots going
                bne     rdn_clr         ; ... through each other)
                ldx     #rd_live        ; (the live robots listed once: slot,
                stx     rd_lend         ; ... place, picture; then only they
                ldx     #robs           ; ... paired)
                clr     rdn_j
rdg_loop:       ldd     O_SPR,x
                beq     rdg_next
                subd    #rnone_dsc
                beq     rdg_next
                ldaa    O_SPR+1,x
                staa    rdn_s
                ldaa    O_X,x
                ldab    O_Y,x
                pshx
                ldx     rd_lend
                std     1,x
                ldaa    rdn_s
                staa    3,x
                ldaa    rdn_j
                staa    0,x
                inx
                inx
                inx
                inx
                stx     rd_lend
                pulx
rdg_next:       ldab    #OBJ_SIZE
                abx
                inc     rdn_j
                ldaa    rdn_j
                cmpa    #MAXR
                bne     rdg_loop
                ldx     #rd_live        ; (each live one changed: the others
rdi_loop:       cpx     rd_lend         ; ... near its new place, or its old)
                bne     +
                jmp     rdi_done
+               stx     rdn_pi
                ldaa    0,x
                staa    rdn_i
                ldaa    1,x
                staa    rdn_nx
                ldaa    2,x
                staa    rdn_ny
                ldaa    3,x
                staa    rdn_s
                ldaa    rdn_i           ; (its record: slot * 3)
                ldab    #3
                mul
                ldx     #rd_tab
                abx
                ldaa    0,x             ; (changed?)
                staa    rdn_ox
                ldab    1,x
                stab    rdn_oy
                cmpa    rdn_nx
                bne     rdi_chg
                cmpb    rdn_ny
                bne     rdi_chg
                ldaa    2,x
                cmpa    rdn_s
                beq     rdi_next
rdi_chg:        ldx     #rd_live
rdj_loop:       ldaa    0,x             ; (each other robot near it)
                cmpa    rdn_i
                beq     rdj_next
                bcs     rdj_old         ; (at its new place: only one drawn
                ldaa    1,x             ; ... after it, in front, needs it;
                suba    rdn_nx          ; ... one before it is behind it)
                adda    #10
                cmpa    #21
                bcc     rdj_old
                ldaa    2,x
                suba    rdn_ny
                adda    #14
                cmpa    #29
                bcs     rdj_mark
rdj_old:        ldaa    rdn_ox          ; (its old place: never drawn, none)
                cmpa    #$FF
                beq     rdj_next
                ldaa    1,x
                suba    rdn_ox
                adda    #10
                cmpa    #21
                bcc     rdj_next
                ldaa    2,x
                suba    rdn_oy
                adda    #14
                cmpa    #29
                bcc     rdj_next
rdj_mark:       ldab    0,x
                pshx
                ldx     #rd_near
                abx
                inc     0,x
                pulx
rdj_next:       inx
                inx
                inx
                inx
                cpx     rd_lend
                bne     rdj_loop
rdi_next:       ldx     rdn_pi
                inx
                inx
                inx
                inx
                jmp     rdi_loop
rdi_done:
                clr     rdk             ; then each: drawn if changed or near
                ldx     #robs
                stx     rp_
                ldx     #rd_tab
                stx     rdp
rd_loop:        ldx     rp_
                ldd     O_SPR,x
                beq     rd_skip
                subd    #rnone_dsc      ; (one shot: no picture)
                beq     rd_skip
                ldaa    O_X,x
                ldab    O_Y,x
                ldx     rdp
                cmpa    0,x
                bne     rd_draw
                cmpb    1,x
                bne     rd_draw
                ldx     rp_
                ldaa    O_SPR+1,x
                ldx     rdp
                cmpa    2,x
                bne     rd_draw
                ldx     #rd_near        ; (unchanged: near one that has?)
                ldab    rdk
                abx
                tst     0,x
                beq     rd_skip
rd_draw:        ldx     rp_
                ldaa    O_SPR+1,x
                ldx     rdp
                staa    2,x
                ldx     rp_
                ldaa    O_X,x
                ldab    O_Y,x
                ldx     rdp
                staa    0,x
                stab    1,x
                ldx     rp_
                ldx     O_SPR,x         ; (its descriptor: its routine, table)
                ldd     D_CALL,x
                std     rd_call+1
                ldd     D_DRAW,x
                std     rd_tbl
                ldx     rp_
                ldaa    O_X,x
                ldab    O_Y,x
                ldx     rd_tbl
rd_call:        jsr     rd_call         ; (patched: its routine)
rd_skip:        inc     rdk
                ldx     rp_
                ldab    #OBJ_SIZE
                abx
                stx     rp_
                ldx     rdp
                inx
                inx
                inx
                stx     rdp
                cpx     #rd_tab+3*MAXR
                bne     rd_loop
                rts
rd_dirty:
                ldx     #rd_tab
rdd_loop:       ldaa    #$FF
                staa    0,x
                inx
                inx
                inx
                cpx     #rd_tab+3*MAXR
                bne     rdd_loop
                rts

; cleared: no live robot left in the room (all shot): Amos quick-steps
cleared:
                ldx     #robs
cl_next:        ldd     O_SPR,x
                beq     cl_skip
                ldaa    R_TYPE,x
                cmpa    #RT_DIE
                bne     cl_r            ; (one left)
cl_skip:        ldab    #OBJ_SIZE
                abx
                cpx     #robs_end
                bne     cl_next
                jsr     pace_quick
                tst     chal_on         ; (a challenge, its walls down: beaten
                bne     cl_r            ; ... for good, an open room)
                ldab    room
                jsr     kind_of
                cmpa    #3
                bcs     cl_r
                cmpa    #5
                bcc     cl_r
                ldab    room
                ldx     #objs
                abx
                ldaa    0,x
                oraa    #OB_DONE
                staa    0,x
cl_r:           rts

; rdying: X = a robot shot: its moment scrambled (its frames changed on
; a cleared box), then its box cleared and it gone (the object drawn
; again if it was over it)
rdying:
                dec     R_TMR,x
                beq     rdg_gone
                ldaa    R_TMR,x
                cmpa    #RDIE_T*2/3
                beq     rdg_mess
                cmpa    #RDIE_T/3
                bne     rdg_r
rdg_mess:       jsr     shots_flip      ; (scrambled anew: the shots off it
                ldx     rp_             ; ... a moment)
                jsr     rbox_mess
                jmp     shots_flip
rdg_gone:       jsr     shots_flip
                ldx     rp_
                jsr     rbox_clear
                jsr     shots_flip
                ldx     rp_
                ldd     #0
                std     O_SPR,x
                tst     ob_on           ; (over the object: it drawn again)
                beq     rdg_r
                ldaa    O_X,x
                adda    #thug0_PADX
                suba    ob_x
                adda    #AW
                cmpa    #2*AW+1
                bcc     rdg_r
                ldaa    O_Y,x
                adda    #thug0_PADY
                suba    ob_y
                adda    #AH
                cmpa    #2*AH+1
                bcc     rdg_r
                inc     ob_redraw
rdg_r:          rts

rnone_dsc:      fdb     0,0,rnone       ; (a robot shot: drawn by rbox_mess,
                fcb     thug0_PADX,thug0_PADY,8,12      ; ... not the manager)
rnone:          rts

; rbox_mess: X = a robot (rp_ it too): its box cleared, then debris in
; its shape: orange pixels at random within its outline (mess_mask)
rbox_mess:
                jsr     rbox_clear
                ldx     rp_
                ldaa    O_X,x           ; (its art's left pixel, top line)
                adda    #thug0_PADX
                staa    tmp
                ldab    O_Y,x
                addb    #thug0_PADY
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldab    tmp
                lsrb
                lsrb
                abx
                stx     rm_scr
                anda    #3              ; (its pixel in the byte: the shift)
                staa    rm_sh
                ldx     rp_             ; (its kind's outline: shot, its kind
                ldab    R_TYPE,x        ; ... kept in R_SPD)
                cmpb    #RT_DIE
                bne     +
                ldab    R_SPD,x
+               decb
                cmpb    #2
                bls     +
                clrb                    ; (none known: a Thug's)
+               ldaa    #0              ; (its color: 0 orange, 1 blue, -1
                cmpb    #1              ; ... white)
                bcs     +
                bne     rmc_w
                inca
                bra     +
rmc_w:          deca
+               staa    rm_col
                aslb
                ldx     #mess_tab
                abx
                ldx     0,x
                stx     rm_mp
                jsr     rnd             ; (where in the specks it starts)
                anda    #63
                staa    rm_i
                ldaa    #12
                staa    cnt
rm_line:        ldx     rm_mp           ; a line of the outline, shifted to
                ldd     0,x             ; ... its pixel (3 bytes)
                inx
                inx
                stx     rm_mp
                staa    rm_b
                stab    rm_b+1
                clr     rm_b+2
                ldab    rm_sh
                beq     rm_put
rm_shift:       lsr     rm_b
                ror     rm_b+1
                ror     rm_b+2
                lsr     rm_b
                ror     rm_b+1
                ror     rm_b+2
                decb
                bne     rm_shift
rm_put:         ldaa    rm_i            ; (3 bytes of specks, masked)
                adda    #3
                anda    #63
                staa    rm_i
                ldx     #specks
                tab
                abx
                ldaa    0,x
                anda    rm_b
                bsr     rm_tint
                staa    rm_o
                ldaa    1,x
                anda    rm_b+1
                bsr     rm_tint
                staa    rm_o+1
                ldaa    2,x
                anda    rm_b+2
                bsr     rm_tint
                ldx     rm_scr
                staa    2,x
                ldd     rm_o
                std     0,x
                ldab    #32
                abx
                stx     rm_scr
                dec     cnt
                bne     rm_line
                rts
rm_tint:        tst     rm_col          ; (A: orange specks in its kind's color:
                beq     rmt_r           ; ... a Thug's orange; a Goon's blue,
                bmi     rmt_w           ; ... each pair's bit a place down; a
                lsra                    ; ... Dork's white, both)
rmt_r:          rts
rmt_w:          staa    rm_t
                lsra
                oraa    rm_t
                rts

; specks: orange pixels at random, half of them (and 2 over: read 3 at
; a time from any of 64)
specks:         fcb     $8A,$28,$AA,$A2,$80,$88,$2A,$82,$A8,$28,$0A,$02,$88,$A2,$02,$08,$08,$22,$80,$A2,$2A,$2A,$0A,$A0,$82,$AA,$A8,$02,$80,$00,$2A,$AA
                fcb     $AA,$2A,$A8,$0A,$AA,$8A,$82,$08,$A0,$02,$0A,$00,$A2,$2A,$08,$A8,$0A,$08,$02,$28,$82,$82,$0A,$02,$A2,$00,$82,$2A,$2A,$0A,$02,$A8
                fcb     $8A,$28

; mess_mask, mess_goon, mess_dork: each kind's outline, 2 bits a pixel, a line a word
mess_tab:       fdb     mess_mask,mess_goon,mess_dork   ; (each kind's outline)
mess_mask:      ; (a Thug's)
                fdb     %0000111111110000
                fdb     %0011111111111100
                fdb     %0011111111111100
                fdb     %0011111111111100
                fdb     %0000111111110000
                fdb     %1111111111111111
                fdb     %1111111111111111
                fdb     %1100111111110011
                fdb     %0000111111110000
                fdb     %0000110000110000
                fdb     %0000110000110000
                fdb     %0011110000111100
mess_goon:      ; (a Goon's)
                fdb     %1111000000001111
                fdb     %1111110000111111
                fdb     %0000110000110000
                fdb     %0000001111000000
                fdb     %0000111111110000
                fdb     %0000111111110000
                fdb     %0000111111110000
                fdb     %0000111111110000
                fdb     %0000001111000000
                fdb     %0000110000110000
                fdb     %1111110000111111
                fdb     %1111000000001111
mess_dork:      ; (a Dork's)
                fdb     %0000111111110000
                fdb     %0011111111111100
                fdb     %0011111111111100
                fdb     %0000111111110000
                fdb     %0000001111000000
                fdb     %0000110000110000
                fdb     %0000001111000000
                fdb     %0000110000110000
                fdb     %0000001111000000
                fdb     %0000110000110000
                fdb     %0011111111111100
                fdb     %1111111111111111

; rbox_clear: X = a robot: its padded box (its art and halo, 10 x 14)
; black, whole bytes (all floor: robots stand clear of walls)
rbox_clear:
                pshx                    ; (a neighbour's picture may be in the
                jsr     rd_dirty        ; ... box: all drawn afresh)
                pulx
                ldaa    O_X,x
                ldab    O_Y,x
                psha
                tba
                tab
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                pula
                psha
                lsra
                lsra
                tab
                abx                     ; (its first byte)
                pula
                tab                     ; (bytes: (x+9)/4 - x/4 + 1)
                addb    #thug0_W-1
                lsrb
                lsrb
                lsra
                lsra
                sba
                nega
                inca
                staa    tmp
                ldab    #thug0_H
                stab    cnt
rb_line:        pshx
                ldab    tmp
rb_byte:        clr     0,x
                inx
                decb
                bne     rb_byte
                pulx
                ldab    #32
                abx
                dec     cnt
                bne     rb_line
                rts

; add_tens: A = tens and units in BCD: added to the score
add_tens:
                adda    score+2
                daa
                staa    score+2
                ldaa    #0
                jmp     add_hcarry      ; (the carry on, the high score kept)

; ---------------------------------------------------------------- challenges
; A challenge room (not cleared, its object not taken): two walls across
; it, one each side of its object, electrified (deadly; shots stop at
; them), each with a slit at the same height, moving down a line a frame
; and round again.  A shot through a slit that hits the object clears it:
; the walls gone, 100 points.  Left without the object taken (a keyhole:
; opened), the walls are back next time.

; chal_show: entering a room: a challenge's walls up, if it has them
chal_show:
                clr     chal_on
                ldab    room
                jsr     kind_of
                cmpa    #3              ; (a challenge or the key's)
                bcs     +
                cmpa    #5
                bcc     +
                ldx     #objs           ; (its object taken, or it beaten: no
                ldab    room            ; ... walls)
                abx
                ldaa    0,x
                bmi     +
                bita    #OB_DONE
                bne     +
                ldaa    #1
                staa    chal_on
                clr     slit_acc
                ldaa    #CW_TOP         ; the walls drawn, the slit at the top
                staa    tline
-               ldaa    tline
                jsr     cw_line_on
                inc     tline
                ldaa    tline
                cmpa    #CW_BOT
                bne     -
                ldaa    #CW_TOP
                staa    slit_y
                staa    tline
-               ldaa    tline
                jsr     cw_line_off
                inc     tline
                ldaa    tline
                cmpa    #CW_TOP+SLIT_H
                bne     -
+               rts

; chal_after: a challenge just cleared: its walls gone
chal_after:
                tst     chal_clr
                beq     +
                clr     chal_clr
                jsr     chal_erase
                jmp     robots_on       ; (its guards: at once, to attack)
+               rts

; chal_erase: the walls (if up) gone from the screen
chal_erase:
                tst     chal_on
                beq     ++
                clr     chal_on
                ldaa    #CW_TOP         ; (the white lines: all but the slit's)
                staa    tline
-               ldaa    tline
                suba    slit_y
                cmpa    #SLIT_H
                bcs     +
                ldaa    tline
                jsr     cw_line_off
+               inc     tline
                ldaa    tline
                cmpa    #CW_BOT
                bne     -
+               rts

; chal_step: the slits a line down (at the bottom: back to the top).  A
; wall's line changes only between all white and all black: XORed with
; $FF (cw_line_on, cw_line_off), so a shot over it (XORed too) is never
; spoiled (no hole in the wall, no stray pixel) and never taken off the
; screen (the beam always sees it)
chal_step:
                tst     fire_cool       ; (the knock-back wearing off)
                beq     +
                dec     fire_cool
+               tst     chal_on
                beq     sl_done
                ldaa    slit_acc        ; (SLIT_SPD quarter-lines a frame: a
                adda    #SLIT_SPD*UPDATE        ; ... line each whole one; a pass's)
                staa    slit_acc
sl_more:        ldaa    slit_acc
                cmpa    #4
                bcs     sl_done
                suba    #4
                staa    slit_acc
                jsr     sl_line
                bra     sl_more
sl_line:        ldaa    slit_y
                adda    #SLIT_H
                cmpa    #CW_BOT
                bcc     sl_wrap
                jsr     cw_line_off     ; (its new bottom line open,
                ldaa    slit_y          ; ... its top line shut)
                jsr     cw_line_on
                inc     slit_y
sl_done:        rts
sl_wrap:        ldaa    slit_y          ; (the slit at the bottom shut, a new one
                staa    tline           ; ... at the top)
-               ldaa    tline
                jsr     cw_line_on
                inc     tline
                ldaa    tline
                cmpa    #CW_BOT
                bne     -
                ldaa    #CW_TOP
                staa    slit_y
                staa    tline
-               ldaa    tline
                jsr     cw_line_off
                inc     tline
                ldaa    tline
                cmpa    #CW_TOP+SLIT_H
                bne     -
                rts

; cw_line_on, cw_line_off: A = a line: the walls' pixels on it drawn
; (white) or gone (black): XORed (it's always the other way: see chal_step)
cw_line_on:
cw_line_off:
                tab                     ; (either: the walls' bytes XORed)
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                ldaa    CW_B1,x
                coma
                staa    CW_B1,x
                ldaa    CW_B1+1,x
                coma
                staa    CW_B1+1,x
                ldaa    CW_B1+2,x
                coma
                staa    CW_B1+2,x
                ldaa    CW_B2,x
                coma
                staa    CW_B2,x
                ldaa    CW_B2+1,x
                coma
                staa    CW_B2+1,x
                ldaa    CW_B2+2,x
                coma
                staa    CW_B2+2,x
                rts

; cw_mask: A = a line, B = a byte across -> A the walls' pixels there (0:
; none, or no walls, or in the slit)
cw_mask:
                tst     chal_on
                beq     cm_none
                cmpa    #CW_TOP
                bcs     cm_none
                cmpa    #CW_BOT
                bcc     cm_none
                suba    slit_y          ; (in the slit: line - slit_y < SLIT_H)
                cmpa    #SLIT_H
                bcs     cm_none
                subb    #CW_B1          ; (bytes CW_B1-CW_B1+2, CW_B2-CW_B2+2)
                cmpb    #3
                bcs     cm_full
                subb    #CW_B2-CW_B1
                cmpb    #3
                bcs     cm_full
cm_none:        clra
                rts
cm_full:        ldaa    #$FF
                rts

; cw_body: A = x, B = y, a shot's tip: carry set if the line above it or
; below (the shot's whole height) is on a challenge's wall (A, B kept)
cw_body:
                tst     chal_on
                beq     +
                psha
                pshb
                decb
                jsr     cw_pt
                bcs     ++
                tsx
                ldab    0,x
                incb
                ldaa    1,x
                jsr     cw_pt
                bcs     ++
                pulb
                pula
+               clc
                rts
+               pulb
                pula
                sec
                rts
; cw_pt: A = x, B = y: carry set if a challenge's wall is there
cw_pt:
                psha
                tba                     ; (the line)
                tsx
                ldab    0,x
                lsrb
                lsrb                    ; (the byte)
                jsr     cw_mask
                tsx
                ldab    0,x
                andb    #3
                ldx     #pix_bits
                abx
                anda    0,x
                pula
                beq     +
                sec
                rts
+               clc
                rts

; chal_hit: A = x, B = y, a shot's tip: carry set if it's on a challenge's
; object (walls up): cleared, the walls gone, 100 points
chal_hit:
                tst     chal_on
                beq     ch_no
                tst     chal_clr        ; (already cleared this frame)
                bne     ch_no
                tst     ob_on
                beq     ch_no
                suba    ob_x            ; (in its box?)
                cmpa    #OBJ_W
                bcc     ch_no
                subb    ob_y
                cmpb    #OBJ_H
                bcc     ch_no
                clr     fire_cool       ; (the guards: full fire at once)
                inc     chal_clr        ; cleared (the walls gone once the shots
                ldaa    #1              ; ... have moved: chal_after) (100)
                jsr     add_hundreds
                jsr     st_score
                ldx     #fx_clear
                ldaa    #4
                jsr     sfx
                sec
                rts
ch_no:          clc
                rts

; solid: B = a cell's code -> A = its solid pixels on line cl
solid:
                tstb
                beq     +
                cmpb    #CELL_LAIR      ; (the lair's missile, booth: floor to
                bne     ++              ; ... his pixels, shots: their own
+               clra                    ; ... tests; robots kept off) floor
                rts
+
                cmpb    #$FE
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
                ldaa    #ROOM_SIZE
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
bd_segs:        jsr     in_lair         ; the lair (Mark's shape): the bottom
                bne     bd_sg           ; ... half out to the lower corners, its
                                        ; ... escape east (sealed by the game)
                ldx     #box_lair
                jsr     box
                ldx     #box_arme0
                jsr     box
bd_sg:          ldx     rp              ; the barrier segments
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
                bne     +
                jmp     bc_done
+               ldx     0,x             ; (X: the wall's up neighbor)
                ldaa    CROW,x          ; (made floor by a later box: not
                cmpa    #WALL_NEW       ; ... a wall now)
                beq     +
                jmp     bc_skip
+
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
+               ldaa    CROW-1,x        ; (at the screen's edge, a wall running
                cmpa    #$FE            ; ... straight to it, no wall across:
                bne     +               ; ... on through it, to the edge's
                tba                     ; ... last pixel, not short of it)
                anda    #$07            ; (left edge: right, not up or down)
                cmpa    #$04
                bne     +
                andb    #$7F
                orab    #$08
+               ldaa    CROW+1,x
                cmpa    #$FE
                bne     +
                tba                     ; (right edge: left, not up or down)
                anda    #$0B
                cmpa    #$08
                bne     +
                andb    #$BF
                orab    #$04
+               ldaa    0,x
                cmpa    #$FE
                bne     +
                tba                     ; (top: down, not left or right)
                anda    #$0D
                cmpa    #$01
                bne     +
                andb    #$DF
                orab    #$02
+               ldaa    2*CROW,x
                cmpa    #$FE
                bne     +
                tba                     ; (bottom: up, not left or right)
                anda    #$0E
                cmpa    #$02
                bne     +
                andb    #$EF
                orab    #$01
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
                jmp     bc_next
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
box_lair:       fcb     1,10,30,27      ; the lair's bottom half (its escape: an east arm)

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
                ldaa    area            ; ... its walls' colors (36 bytes:
                ldab    #36             ; ... by column mod 3, row mod 2, line)
                mul
                addd    #wall_col
                std     wbase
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
                ldd     wbase
                addd    #6
                bra     ++
+               ldd     rock0
                std     rockh
                ldd     wbase
+               std     wrow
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
                ldab    cx              ; (its walls' colors, its column's)
                ldx     #mod3x12
                abx
                ldab    0,x
                ldx     wrow
                abx
                ldd     0,x
                std     wcur
                ldd     2,x
                std     wcur+2
                ldd     4,x
                std     wcur+4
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
; bar_clr: the bar cleared (black)
bar_clr:        ldx     #SCREEN+PLAY*32
-               clr     0,x
                inx
                cpx     #SCREEN_END+1
                bne     -
                rts
bar:
                bsr     bar_clr
cp_bar:         ldaa    #TXT_ORANGE
                staa    txt_col
                ldx     #TXT_AT(BAR_Y,1)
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
                ldx     #TXT_AT(BAR_Y,6)
                ldd     #numbuf
                jsr     txt_str
                ldx     #TXT_AT(BAR_Y,25)
                ldd     #s_area
                jsr     txt_str
                ldaa    area
                adda    #'A'
                jsr     txt_char
                rts
s_nofile:       fcc     "AMOS.OVL NOT FOUND"
                fcb     0
s_ovl:          fcc     "AMOS.OVL"
S_OVL_LEN       equ     8
s_over:         fcc     "GAME OVER"
                fcb     0
s_room:         fcc     "ROOM "
                fcb     0
s_area:         fcc     "AREA "
                fcb     0

; ---------------------------------------------------------------- HAZE
; The room's clock (Mark's rules): HAZE_T frames in a room (from coming
; in, or back after a death), then HAZE's alarm; HAZE_WARN frames after
; it ends, HAZE himself: in a top corner on the side Amos came in by (a
; vertical way in: that end's corner on the side he's nearer then; an L
; hall: the corner away from its way out, on his way in's side; a dead
; end: the top corner on the side opposite its one opening), after
; Amos through anything (walls, rock, robots: XORed, nothing disturbed);
; his touch kills; Amos's shot stuns him HAZE_FRZ frames.  A question
; mark's alarm (never in the start): the clock cut to QM_WAIT (its jingle
; heard, then his alarm).
haze_reset:
                ldx     snd_ptr         ; (his alarm playing: cut off where it
                cpx     #fx_alarm       ; ... is, not heard on in the next room:
                bcs     +               ; ... Mark)
                cpx     #fx_stun
                bcc     +
                jsr     snd_stop
+               jsr     haze_off
                clr     hz_st
                clr     hz_goal         ; (after Amos)
                ldd     #HAZE_T/UPDATE
                std     hz_t
haze_lair:      clr     lair_hold
                ldd     #HAZE_T/UPDATE  ; (set whole, the room now known: not
                std     hz_t            ; ... the last room's, the lair's 2 s)
                jsr     in_lair         ; (the lair: its own clock, 2 s: then
                bne     +               ; ... the finale, lair_go; entering:
                ldd     #LAIR_T/UPDATE  ; ... called once it's built; held
                std     hz_t            ; ... back till its lights are up)
                inc     lair_hold
+               rts
haze_alarm:                             ; (Mark: its jingle, 2 s, then the alarm)
                tst     hz_st
                bne     +
                ldd     hz_t
                subd    #QM_WAIT/UPDATE
                bls     +               ; (sooner anyway)
                ldd     #QM_WAIT/UPDATE
                std     hz_t
+               rts
; haze_off: HAZE erased (gone); haze_flip: XORed off, then on by a second
; call (around writes where he may be: see shots_flip)
haze_off:
                tst     hz_on
                beq     hzf_r
                clr     hz_on
                jmp     hz_xor_at
haze_flipg:     tst     hz_goal         ; (in his booth, the lair's: nothing
                bne     hzf_r           ; ... round him to make way for: as
                bra     haze_flip       ; ... shots_hide leaves him)
haze_corner:    ldaa    hz_y            ; (the corners: HAZE flipped only if
                cmpa    #21             ; ... he's up by them: rows 1-20; else
                bcc     hzf_r           ; ... two whole redraws for nothing)
haze_flip:
                tst     hz_on
                beq     hzf_r
                jmp     hz_xor_at
hzf_r:          rts

; haze_tick: each pass, Amos alive: the clock; HAZE out: his move, his touch
haze_tick:
                tst     dead
                bne     hzf_r
                tst     hz_free         ; (a new game's start: no clock)
                bne     hzf_r
                ldaa    hz_st
                cmpa    #2
                beq     hz_out
                ldd     hz_t
                subd    #1
                std     hz_t
                bne     hzf_r
                jsr     in_lair         ; (the lair: its finale)
                bne     +
                jmp     lair_go
+               inc     hz_st
                ldaa    hz_st
                cmpa    #2
                beq     hz_enter
                ldd     #HAZE_WARN/UPDATE       ; the alarm, then HAZE
                std     hz_t
                ldx     #fx_alarm
                ldaa    #4
                jmp     sfx
hz_enter:       jsr     hz_corner
                ldd     hz_x            ; (where he goes: where he's drawn)
                std     hz_lx
                clr     hz_xf
                clr     hz_yf
                clr     hz_frz
                inc     hz_on
                jsr     hz_xor_at
                jmp     hz_catch
hz_out:         tst     hz_frz          ; (stunned: still)
                beq     +
                dec     hz_frz
                bra     hz_draw
+               ldaa    ax              ; after him (or his goal: the lair's
                tst     hz_goal         ; ... booth), his middle, each axis
                beq     +
                ldaa    hz_gx
+               suba    #(HZ_W-AW)/2    ; ... (where he goes: each pass; drawn
                bcc     +               ; ... there every other: half the
                clra                    ; ... drawing)
+               cmpa    #HZ_XMAX
                bls     +
                ldaa    #HZ_XMAX
+               ldab    #0
                cmpa    hz_lx
                beq     +
                incb
                bcc     +
                ldab    #-1
+               stab    hz_dx
                ldaa    ay
                tst     hz_goal
                beq     +
                ldaa    hz_gy
+               cmpa    #HZ_YMAX
                bls     +
                ldaa    #HZ_YMAX
+               ldab    #0
                cmpa    hz_ly
                beq     +
                incb
                bcc     +
                ldab    #-1
+               stab    hz_dy
                ldd     #HAZE_SPDX*256+HAZE_SPDY        ; (each axis its full
                adda    hz_xf                           ; ... speed: a diagonal
                                                        ; ... quicker, Mark)
                staa    hz_xf
                bcc     +
                ldaa    hz_lx
                adda    hz_dx
                staa    hz_lx
+               addb    hz_yf
                stab    hz_yf
                bcc     hz_draw
                ldaa    hz_ly
                adda    hz_dy
                staa    hz_ly
hz_draw:        com     hz_par          ; moved: drawn there (every other
                bpl     hz_catch        ; ... pass), erased where he was
                ldd     hz_lx           ; ... (never missing)
                subd    hz_x
                beq     hz_catch
                ldd     hz_x            ; (where he was: the old)
                std     hx_x
                ldd     hz_lx
                std     hz_x
                jsr     hz_move
hz_catch:       tst     hz_goal         ; (going to his goal: harmless)
                bne     hz_cr
                ldaa    ax              ; his touch: Amos's box (where he
                ldab    ay              ; ... is, or still drawn) on his
                jsr     hz_box
                bcs     hz_kill
                ldaa    dax
                ldab    day
                jsr     hz_box
                bcs     hz_kill
hz_cr:          rts
hz_kill:        jmp     amos_dies
; amos_drawh: amos_draw, HAZE (if he's on Amos: Amos dying under him, or
; the lair's harmless HAZE passing) XORed off a moment round it: else his
; XOR, drawn over, comes back as a ghost of Amos
amos_drawh:
                clr     hz_ad
                tst     hz_on
                beq     ah_d
                ldaa    ax
                ldab    ay
                bsr     hz_box
                bcs     +
                ldaa    dax
                ldab    day
                bsr     hz_box
                bcc     ah_d
+               inc     hz_ad
                jsr     hz_xor_at
ah_d:           jsr     amos_draw
                tst     hz_ad
                beq     +
                jmp     hz_xor_at
+               rts
; hz_box: A, B = Amos's box's left, top: carry set if it meets HAZE's
hz_box:
                suba    hz_x
                adda    #AW-1
                cmpa    #AW+HZ_W-1
                bcc     hb_no
                subb    hz_y
                addb    #AH-1
                cmpb    #AH+HZ_ROWS-1
                rts
hb_no:          clc
                rts

; lair_go: the lair's clock out (2 s in): its entrance sealed (no way
; back: nothing beyond needs the rooms' table now), its record kept aside,
; the lair's overlay read over the rooms' table, and run (it never comes
; back: it ends at lair_end)
lair_go:
                ldaa    #5              ; (sealed both ways, orange)
                staa    gate_side
                jsr     gate_draw
                ldx     rp              ; (its record kept)
                ldd     0,x
                std     lair_rec
                ldd     2,x
                std     lair_rec+2
                ldd     4,x
                std     lair_rec+4
                ldd     6,x
                std     lair_rec+6
                ldd     8,x
                std     lair_rec+8
                ldx     #lair_rec
                stx     rp
                ldaa    #OV_LAIRA
                bsr     lair_rda
                ldaa    #OV_LAIRB
                bsr     lair_rdb
                jmp     LAIR_A
lair_rda:       ldx     #LAIR_A_LEN     ; (overlay A to the lair's area A, all
                stx     ovl_len         ; ... of it; lair_rdb B: there, or the
                ldx     #LAIR_A         ; ... card's failed)
                bra     lair_rd
lair_rdb:       ldx     #LAIR_B_LEN
                stx     ovl_len
                ldx     #LAIR_B
lair_rd:        jsr     ovl_load_to
                bcs     +
                rts
+               jmp     ng_nofile
; lair_end: the finale over: the rooms' table put back (its overlay: the
; same records), the game on as ever (GAME OVER showing, or a new game)
lair_end:
                ldaa    #OV_WORLDA
                bsr     lair_rda
                ldaa    #OV_WORLDB
                bsr     lair_rdb
                ldx     #cs_world       ; (their colors swapped again, if the
                bsr     cs_if           ; ... machine's are the other way)
                lds     #STACK_TOP
                jmp     loop

; The colors' swap (the power-on's check: this machine's artifact colors
; the other way round): every byte in a list's stretches with each
; pixel's two bits swapped (10 orange <-> 01 blue; 11 white, 00 black,
; and masks, as they are).  cs_if: only if they're swapped (cs_on).
; cs_run: X = the list (from, past it), 0 its end.  Uses A, B, X.
cs_if:          tst     cs_on
                beq     csr_r
cs_run:         stx     cs_p
csr_s:          ldx     cs_p
                ldd     2,x
                std     cs_e
                ldx     0,x
                beq     csr_r
-               ldaa    0,x
                tab
                anda    #$AA
                lsra
                andb    #$55
                aslb
                aba
                staa    0,x
                inx
                cpx     cs_e
                bne     -
                ldx     cs_p
                inx
                inx
                inx
                inx
                stx     cs_p
                bra     csr_s
csr_r:          rts
cs_world:       fdb     wall_col,mod3x12        ; (the walls' colors, the rock's:
                fdb     rock_a,kh_room          ; ... the tables the lair lends)
                fdb     0

; haze_hit: A, B = Amos's shot's tip: carry set if on HAZE (stunned)
haze_hit:
                tst     hz_on
                beq     hh_no
                tst     hz_goal         ; (in his booth: the booth's hit, not
                bne     hh_no           ; ... him: the lair's own test)
                psha
                pshb
                suba    hz_x
                cmpa    #HZ_W
                bcc     hh_out
                subb    hz_y
                cmpb    #HZ_ROWS
                bcc     hh_out
                pulb
                pula
                ldaa    #(HAZE_FRZ+UPDATE-1)/UPDATE
                staa    hz_frz
                ldx     #fx_stun
                ldaa    #3
                jsr     sfx
                sec
                rts
hh_out:         pulb
                pula
hh_no:          clc
                rts

; hz_corner: where HAZE comes in (hz_x, hz_y): see the rules above
hz_corner:
                ldaa    ey              ; the side Amos came in by (0-3: N,
                cmpa    #INSET          ; ... E, S, W)
                bne     +
                clra
                bra     hc_in
+               cmpa    #AY_MAX-INSET
                bne     +
                ldaa    #2
                bra     hc_in
+               ldaa    #3
                ldab    ex
                cmpb    #64
                bcs     hc_in
                ldaa    #1
hc_in:          staa    hz_in
                ldx     rp              ; an L hall: two ways, at right angles
                                        ; ... (only halls turn)
                clr     hz_n
                clrb
-               ldaa    R_DEST,x
                cmpa    #$FF
                beq     +
                inc     hz_n
                stab    hz_lst          ; (a way)
                cmpb    hz_in
                beq     +
                stab    hz_ex           ; (the way out)
+               inx
                incb
                cmpb    #4
                bne     -
                ldaa    hz_n
                cmpa    #1              ; a dead end (Mark): as if in from the
                bne     +               ; ... side opposite its one opening
                ldaa    hz_lst
                eora    #2
                staa    hz_in
                bra     hc_gen
+               cmpa    #2
                bne     hc_gen
                ldaa    hz_ex
                eora    hz_in
                cmpa    #2              ; (straight through)
                beq     hc_gen
                ldaa    hz_ex           ; the corner away from the way out,
                eora    #2              ; ... on the way in's side
                jsr     hz_at
                bra     hc_inat
hc_gen:         ldaa    hz_in           ; in at the top or bottom: that end,
                bita    #1              ; ... the side he's nearer
                bne     +
                ldaa    #3
                ldab    ax
                cmpb    #64-AW/2
                bcs     hc_x
                ldaa    #1
hc_x:           jsr     hz_at
                bra     hc_inat
+               clra                    ; in at a side: its top corner
                jsr     hz_at
hc_inat:        ldaa    hz_in
; hz_at: A = a side (0-3: N, E, S, W): HAZE against it
hz_at:
                tsta
                beq     ha_n
                cmpa    #2
                beq     ha_s
                bcs     ha_e
                clr     hz_x
                rts
ha_n:           clr     hz_y
                rts
ha_s:           ldaa    #HZ_YMAX
                staa    hz_y
                rts
ha_e:           ldaa    #HZ_XMAX
                staa    hz_x
                rts

; hz_xor: HAZE XORed on (drawn) or off (erased) at (hx_x, hx_y) (his
; picture pre-shifted: tools/art.py); hz_xor_at: where he is
hz_xor_at:
                ldaa    hz_x
                staa    hx_x
                ldaa    hz_y
                staa    hx_y
hz_xor:         ldd     hx_x            ; (one picture: at hx_x, hx_y)
                std     hm_xn
                std     hm_xo
                ldaa    #HZ_ROWS
                staa    hm_nr
                clr     hm_or
                bra     hm_core
; hz_move: HAZE from (hx_x, hx_y) to (hz_x, hz_y), line by line down the
; lines he covers (new or old): each line's new row XORed and at once its
; old row (drawn whole, then the old erased, they cancelled where they
; overlapped till the second pass; row by row, the beam, faster, still
; caught a line half done: black bands, blue eyes: Mark)
hz_move:        ldd     hz_x
                std     hm_xn
                ldd     hx_x
                std     hm_xo
                ldaa    #HZ_ROWS
                staa    hm_nr
                staa    hm_or
hm_core:        ldaa    hm_yn           ; the top line: the higher of the two
                cmpa    hm_yo
                bls     +
                ldaa    hm_yo
+               staa    hm_yt
                ldab    hm_yn           ; (each picture: lines before its first)
                subb    hm_yt
                stab    hm_ns
                ldab    hm_yo
                subb    hm_yt
                stab    hm_os
                cmpb    hm_ns           ; (the lines: the later start + its rows)
                bcc     +
                ldab    hm_ns
+               addb    #HZ_ROWS
                stab    hm_n
                ldaa    hm_xn           ; (each picture's byte across)
                lsra
                lsra
                staa    hm_on
                ldaa    hm_xo
                lsra
                lsra
                staa    hm_oo
                ldab    hm_yt           ; (the top line's first byte)
                ldx     #rowtab
                abx
                abx
                ldx     0,x
                stx     hm_sc
                ldaa    hm_xn           ; (each picture's data: pre-shifted)
                anda    #3
                ldab    #HZ_ROWS*4
                mul
                addd    #haze_pre
                std     hm_dn
                ldaa    hm_xo
                anda    #3
                ldab    #HZ_ROWS*4
                mul
                addd    #haze_pre
                std     hm_do
hm_line:        tst     hm_ns           ; a line: the new picture's row XORed,
                beq     +               ; ... then at once the old's (a few
                dec     hm_ns           ; ... cycles apart: the beam, 57 a line,
                bra     hm_old          ; ... sees it done or not begun)
+               tst     hm_nr
                beq     hm_old
                dec     hm_nr
                ldx     hm_dn
                ldab    hm_on
                bsr     hm_xr
                stx     hm_dn
hm_old:         tst     hm_os
                beq     +
                dec     hm_os
                bra     hm_nx
+               tst     hm_or
                beq     hm_nx
                dec     hm_or
                ldx     hm_do
                ldab    hm_oo
                bsr     hm_xr
                stx     hm_do
hm_nx:          ldx     hm_sc
                ldab    #32
                abx
                stx     hm_sc
                dec     hm_n
                bne     hm_line
                rts
; hm_xr: X = a picture's row, B = its byte across: XORed onto the line
; (hm_sc); X on to its next row
hm_xr:          pshx
                ldx     hm_sc
                abx
                pshx
                tsx
                ldx     2,x             ; (its data)
                ldd     0,x
                std     arow
                ldd     2,x
                std     arow+2
                pulx                    ; (its screen bytes)
                ldd     0,x
                eora    arow
                eorb    arow+1
                std     0,x
                ldd     2,x
                eora    arow+2
                eorb    arow+3
                std     2,x
                pulx
                ldab    #4
                abx
                rts

HZ_XMAX         equ     128-HZ_W        ; (his box's left at the east edge,
HZ_YMAX         equ     PLAY-HZ_ROWS    ; ... its top at the south)

; The sounds (a footstep: click; priorities: a shot 2, a robot 3, an object 4,
; Amos's death 5: a higher one cuts a lower off; a tone's CPU cost is
; about 128 / HALF: kept low, in the game).
fx_zap:         fcb     5,SND_TONE      ; a shot: a quick falling zip
                fdb     ZAP_HALF,ZAP_SW
                fcb     0
fx_clear:       fcb     10,SND_TONE     ; a challenge cleared (a placeholder)
                fdb     1200,-60
                fcb     0
fx_robot:       fcb     4,SND_TONE      ; a robot gone: "ew-ew!", two quick
                fdb     ROBOT_HALF,ROBOT_SW     ; ... falling slides
                fcb     2,SND_REST
                fdb     0,0
                fcb     4,SND_TONE
                fdb     ROBOT_HALF,ROBOT_SW
                fcb     0
; the objects' jingle (Mark's): root, minor third, fifth, root, a key
; each: C a question mark, D a potion, E a key, F a keyhole opened
JINGLE          macro   N1,N2,N3        ; (each note plucked: its width
                fcb     J_LEN,SND_TONE|SND_PWM  ; ... falling to the floor,
                fdb     N1,0                    ; ... then silent: a string)
                fcb     128,J_DECAY
                fcb     J_LEN,SND_TONE|SND_PWM
                fdb     N2,0
                fcb     128,J_DECAY
                fcb     J_LEN,SND_TONE|SND_PWM
                fdb     N3,0
                fcb     128,J_DECAY
                fcb     J_LAST,SND_TONE|SND_PWM
                fdb     N1,0
                fcb     128,J_DECAY2
                fcb     0
                endm
fx_qmark:       JINGLE  J_C,J_DS,J_G
fx_potion:      JINGLE  J_D,J_F,J_A
fx_key:         JINGLE  J_E,J_G,J_B
fx_open:        JINGLE  J_F,J_GS,J_C2
fx_alarm:       ; HAZE's alarm (Mark's): D dotted quarter, quarter rest, E eighth, F
                ; ... eighth, quarter rest, D eighth; plucked as the
                ; ... objects' jingles (the first's ring through its length)
                fcb     3*A_Q/2,SND_TONE|SND_PWM
                fdb     J_D,0
                fcb     128,A_DECAY
                fcb     A_Q,SND_REST
                fdb     0,0
                fcb     A_Q/2,SND_TONE|SND_PWM
                fdb     J_E,0
                fcb     128,J_DECAY
                fcb     A_Q/2,SND_TONE|SND_PWM
                fdb     J_F,0
                fcb     128,J_DECAY
                fcb     A_Q,SND_REST
                fdb     0,0
                fcb     A_Q/2,SND_TONE|SND_PWM
                fdb     J_D,0
                fcb     128,J_DECAY2
                fcb     0
fx_stun:        ; HAZE shot: stunned, and mad: a low grunt, "hmph!"
                fcb     2,SND_TONE
                fdb     3600,-300
                fcb     4,SND_TONE
                fdb     3000,250
                fcb     0
fx_die:         ; Amos's death: electrocuted, "tak-tak-tak..." (double time)
                rept    DIE_N           ; (its bursts as his flashes: see
                fcb     2,SND_NOISE|SND_MIXT    ; ... die_flash; a tone in the
                fdb     DIE_HALF,0              ; ... noise: an electric hum)
                fcb     DIE_K,0
                fcb     DIE_GAP,SND_REST        ; (then silent: 6 frames a burst)
                fdb     0,0
                endm
                fcb     0
; his flashes, dead: a bit a frame (1: seen), the first 49 frames, with
; the sound's bursts (a segment of n frames sounds n + 1)
die_flash:      fcb     %11110001,%11000111,%00011100,%01110001,%11000111,%00011100,%00000000

#include "gfx.asm"
#include "frame.asm"
#include "sound.asm"
#include "overlay.asm"
#include "input.asm"
#include "text.asm"
#include "sprite.asm"
#include "robots_spr.inc"
#define WLABEL(n) n:
#include "world.inc"
                if      NROOMS <> ROOMS_N
                error   "the world's rooms aren't ROOMS_N"
                endif
                if      MAX_WALLS > NWALLS
                error   "a room lists more walls than NWALLS"
                endif
nav_all         rmb     NPLACES*NPLACES ; (the way: each place's next edge to
                                        ; ... each, a row a place: nav_init)
                CODE_CHECK

; ---------------------------------------------------------------- overlays
; (on the SD in AMOS.OVL, read into the room's cells when needed: see
; overlay.asm)
OVL_BASE        equ     cells
LAIR_A          equ     rooms           ; (the lair's areas: the tables it
LAIR_A_LEN      equ     wents-rooms     ; ... borrows, world_a.inc, world_b.inc)
LAIR_B          equ     wall_col
LAIR_B_LEN      equ     kh_room-wall_col

; the new game's overlay: score 0, lives, no keys; this play's objects (one
; of the placements tools/world.py proved solvable, picked at random)
                OVL_BEGIN OV_NEWGAME
ov_newgame:
                tst     ng_cold         ; power-on: the game's state made, once
                bne     +               ; ... (here, not in the program: it
                jmp     ng_over         ; ... runs once; else a game's over)
+               clr     ng_cold
                clr     deaths
                clr     dead
                clr     respawn
                clr     goto
                clr     steps
                ldaa    #1              ; (his first step at once)
                staa    step_t
                clr     prevjoy
                clr     aimdir
                clr     aimrel
                ldx     #shots          ; no shots
                ldab    #NSHOTS*SHREC
-               clr     0,x
                inx
                decb
                bne     -
                clr     axf
                clr     ayf
                jsr     pace_norm
                ldaa    #AF_X           ; (nothing of him drawn yet)
                staa    dfr
                ldx     #robs           ; the robots' table: all free
-               clr     0,x
                inx
                cpx     #robs_end
                bne     -
                ldd     FRC             ; (the dice: never zero)
                orab    #1
                std     seed
                clr     hiscore
                clr     hiscore+1
                clr     hiscore+2
                clr     ob_on           ; (nothing on the screen yet: no object,
                clr     gate_on         ; ... gate, walls to erase)
                clr     chal_on
                clr     hz_on
                ldd     cs_mag          ; the colors: asked already (AMOS.BIN
                subd    #CS_MAGIC       ; ... loaded again after a victory: as
                beq     ng_cs           ; ... chosen then)
                clr     cs_on
                jsr     cc_ask          ; (else asked: this machine's artifact
                ldd     #CS_MAGIC       ; ... colors either way round)
                std     cs_mag
ng_cs:          tst     cs_on           ; (the other way: the game's colors
                beq     ng_warm         ; ... swapped, all of it in memory now;
                ldx     #cs_main        ; ... the overlays swap their own)
                jsr     cs_run
                ldx     #cs_world
                jsr     cs_run
                ldx     #cs_sprs
                jsr     col_swap
ng_warm:
                jsr     hn_new          ; (the last game's best: saved; the
ng_back:        jsr     hn_load         ; ... card's: read, kept if higher)
                clr     klatch          ; (no key pressed in the last game's end
                clr     kheld           ; ... kept: Mark, a shot at the start)
                clr     krel
                clr     krelp
                clr     aiming
                clr     score
                clr     score+1
                clr     score+2
                ldaa    #LIVES0
                staa    lives
                clr     held
                clr     held+1
                clr     hcount
                clr     opened
                clr     opened+1
                clr     over
                clr     dead
                clr     respawn
                ldx     #objs           ; no objects
-               clr     0,x
                inx
                cpx     #objs+ROOMS_N
                bne     -
                clra                    ; the keyholes, spot 0
-               psha
                tab
                ldx     #kh_room
                abx
                ldab    0,x
                ldx     #objs
                abx
                adda    #OB_HOLE
                staa    0,x
                pula
                inca
                cmpa    #9
                bne     -
                jsr     rnd             ; the placement
                anda    #NVAR-1
                ldab    #VAR_SIZE
                mul
                addd    #variants
                std     vp
                clra                    ; its keys' rooms (the fixed ones too)
ng_k:           psha
                tab
                ldx     vp
                abx
                ldab    0,x             ; (the key's room)
                ldx     #objs
                abx
                adda    #OB_KEY
                staa    0,x
                pula
                inca
                cmpa    #9
                bne     ng_k
ng_free:        ldaa    #OB_QMARK       ; the start's question mark (500)
                staa    objs+START_ROOM
                ldd     vp              ; the free rooms: a potion or a
                addd    #9              ; ... question mark each (a bit each)
                std     vp
                ldaa    #1
                staa    vbit
                clr     cx              ; (the room)
ng_room:        ldab    cx
                cmpb    #START_ROOM
                beq     ng_next
                ldx     #objs
                abx
                tst     0,x
                bne     ng_next         ; (a key's or keyhole's)
                jsr     kind_of         ; (O or C: free)
                cmpa    #0
                beq     +
                cmpa    #3
                bne     ng_next
+               ldx     vp
                ldaa    0,x
                anda    vbit
                beq     +
                ldaa    #OB_POTION
                bra     ++
+               ldaa    #OB_QMARK
+               ldx     #objs
                ldab    cx
                abx
                staa    0,x
                asl     vbit            ; (the next bit)
                bne     ng_next
                ldaa    #1
                staa    vbit
                ldx     vp
                inx
                stx     vp
ng_next:        inc     cx
                ldaa    cx
                cmpa    #NROOMS
                bne     ng_room
#ifdef START_AT
                if      DEBUG           ; (make run CPPDEFS="-DSTART_AT=126":
                ldd     #$FFFF          ; ... every game in that room, every
                std     opened          ; ... gate open, its object taken (a
                ldx     #objs+START_AT  ; ... challenge's walls down): Mark's
                ldaa    0,x             ; ... tests of the end; any room)
                oraa    #OB_TAKEN
                staa    0,x
                ldaa    #START_AT
                staa    room
                ldab    #START_AT       ; (in by its west, else east, else north)
                ldaa    #ROOM_SIZE
                mul
                addd    #rooms
                std     tmpx
                ldx     tmpx
                ldd     #INSET*256+10*CY+(9*CY-AH)/2
                tst     R_DEST+3,x
                bpl     +
                ldaa    #AX_MAX-INSET
                tst     R_DEST+1,x
                bpl     +
                ldd     #60*256+INSET
+               staa    ex
                stab    ey
                endif
#endif
                rts
; ng_over: a game over (GAME OVER shown its while): its best saved; 20 s
; in silence (Mark), GAME OVER still there; then the title (AMOS.BIN, its
; own program) loaded and run.  Not on the card, or the tests' (notitle):
; a new game, as before
ng_over:        jsr     hn_new
                if      DEBUG
                ldaa    notitle         ; (the tests: straight on)
                cmpa    #$A5
                beq     ng_ob
                endif
                ldaa    #OVER_QUIET
                staa    tmp
-               ldaa    #60
                staa    t2
-               jsr     frame_wait
                dec     t2
                bne     -
                dec     tmp
                bne     --
                sei                     ; (the title read over the game's low
                ldx     #ng_tpb         ; ... code: no tick from here on)
                ldab    #PB_SIZE
-               clr     0,x
                inx
                decb
                bne     -
                ldd     #s_ttl
                std     ng_tpb+PB_NAME
                ldaa    #4
                staa    ng_tpb+PB_NLEN
                ldaa    #PB_LOADM
                staa    ng_tpb+PB_MODE
                clra
                ldab    #BIOS_LOAD
                ldx     #ng_tpb
                jsr     MCX_BIOS
                bcs     +
                jmp     TT_BASE
+               cli                     ; (no title: a new game)
ng_ob:          jmp     ng_back
s_ttl:          fcc     "AMOS"
ng_tpb:         fcb     0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0

; The best score, in AMOS.HI on the SD card: "HS", the score (3 BCD
; bytes), a checksum (the five summed), as the other games keep theirs.
; hn_new: the game just ended made the best (the score is it, not 0):
; written.  hn_load: the card's read: taken if it's higher (a card that
; couldn't be written keeps this play's best).  A missing or bad file
; is none; the card's errors are ignored.
hn_r0:          rts
hn_new:         ldd     score
                subd    hiscore
                bne     hn_r0
                ldaa    score+2
                cmpa    hiscore+2
                bne     hn_r0
                ldd     score
                bne     +
                tst     score+2
                beq     hn_r0
+               ldd     #'H'*256+'S'
                std     hn_buf
                ldd     hiscore
                std     hn_buf+2
                ldaa    hiscore+2
                staa    hn_buf+4
                bsr     hn_sum
                staa    hn_buf+5
                ldaa    #HI_FILE
                bsr     hn_pb
                ldab    #BIOS_CLOSE
                bsr     hn_bios
                ldaa    #PB_OUT|HI_FILE ; (made if it's new)
                bsr     hn_pb
                ldab    #BIOS_OPEN
                bsr     hn_bios
                bcs     hn_r
                ldab    #BIOS_WRITE
                bsr     hn_bios
                ldaa    #PB_OUT|HI_FILE
                staa    ovl_pb+PB_MODE
                ldab    #BIOS_CLOSE
                bra     hn_bios
hn_load:        ldaa    #HI_FILE        ; (closed first, as BASIC does)
                bsr     hn_pb
                ldab    #BIOS_CLOSE
                bsr     hn_bios
                ldaa    #PB_IN|HI_FILE
                bsr     hn_pb
                ldab    #BIOS_OPEN
                bsr     hn_bios
                bcs     hn_r            ; (none yet)
                ldab    #BIOS_READ
                bsr     hn_bios
                ldaa    #HI_FILE
                staa    ovl_pb+PB_MODE
                ldab    #BIOS_CLOSE
                bsr     hn_bios
                ldd     hn_buf          ; (ours, and whole?)
                subd    #'H'*256+'S'
                bne     hn_r
                bsr     hn_sum
                cmpa    hn_buf+5
                bne     hn_r
                ldd     hn_buf+2        ; (higher than this play's?)
                subd    hiscore
                bhi     +
                bne     hn_r
                ldaa    hn_buf+4
                cmpa    hiscore+2
                bls     hn_r
+               ldd     hn_buf+2
                std     hiscore
                ldaa    hn_buf+4
                staa    hiscore+2
hn_r:           rts
hn_sum:         ldx     #hn_buf         ; (A = the first five summed)
                clra
                ldab    #5
-               adda    0,x
                inx
                decb
                bne     -
                rts
hn_bios:        clra                    ; (B = the BIOS's function)
                ldx     #ovl_pb
                jmp     MCX_BIOS
hn_pb:          ldx     #ovl_pb         ; (the block: zeros, A its mode,
                ldab    #PB_SIZE        ; ... AMOS.HI, its 6 bytes)
-               clr     0,x
                inx
                decb
                bne     -
                staa    ovl_pb+PB_MODE
                ldd     #s_hn
                std     ovl_pb+PB_NAME
                ldaa    #S_HN_LEN
                staa    ovl_pb+PB_NLEN
                ldd     #hn_buf
                std     ovl_pb+PB_BUF
                ldd     #HI_SIZE
                std     ovl_pb+PB_LEN
                rts
s_hn:           fcc     "AMOS.HI"
S_HN_LEN        equ     *-s_hn
hn_buf:         fcb     0,0,0,0,0,0
; The power-on's color check (an NTSC machine can start with its artifact
; colors either way round): a block that should be orange; C swaps it,
; any other key goes on (as the title's).  cs_on: swapped.
cc_ask:         clr     cc_prev
                bsr     cc_draw
cc_lp:          bsr     cc_keyc
                cmpa    cc_prev
                beq     +
                staa    cc_prev
                tsta
                beq     +
                ldaa    cs_on
                eora    #1
                staa    cs_on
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
-               clr     P1DAT           ; (let go first: no shot at the start)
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
cc_draw:        ldx     #SCREEN         ; (the screen black,
-               clr     0,x
                inx
                cpx     #SCREEN_END
                bne     -
                ldaa    #TXT_ORANGE     ; ... the block: orange's bits, or
                tst     cs_on           ; ... blue's when swapped: orange then
                beq     +               ; ... on this machine)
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
s_cc1:          fcc     "THIS BLOCK SHOULD BE ORANGE"
                fcb     0
s_cc2:          fcc     "IF IT IS BLUE, PRESS C TO SWAP"
                fcb     0
s_cc3:          fcc     "PRESS ANY KEY"
                fcb     0
cc_prev:        fcb     0
cc_c:           fcb     0
cs_main:        fdb     amos_pre,shot_half      ; (the swap: Amos's art; the shots',
                fdb     shot_pre,haze_end       ; ... the objects', HAZE's;
                fdb     specks,specks+32        ; ... a robot's end's specks;
                fdb     cp_gate+1,cp_gate+2     ; ... the colors in the code)
                fdb     cp_score+1,cp_score+2
                fdb     cp_bar+1,cp_bar+2
                fdb     0
cs_sprs:        fdb     thug0_dsc,thug1_dsc,goon0_dsc,dork0_dsc,0       ; (the robots: compiled)
#include "colswap.asm"
#include "variants.inc"
                OVL_END

; the tables the lair borrows (only building and drawing rooms use them),
; as they are: put back after it (world_a.inc, world_b.inc: their labels
; only in the game, not here)
#undef WLABEL
#define WLABEL(n)
                OVL_BEGIN_AT OV_WORLDA,LAIR_A
#include "world_a.inc"
                OVL_END
                OVL_BEGIN_AT OV_WORLDB,LAIR_B
#include "world_b.inc"
                OVL_END

; the lair's finale, in two: read over those tables (lair_go)
                OVL_BEGIN_AT OV_LAIRA,LAIR_A
#include "lair.asm"
                if      * > LAIR_A+LAIR_A_LEN
                error   "the lair's overlay (A): bigger than its tables"
                endif
                OVL_END
                OVL_BEGIN OV_LAIREND
#include "lair_end.asm"
                OVL_END
                OVL_BEGIN OV_LAIRWIN
#include "lair_win.asm"
                OVL_END
                OVL_BEGIN_AT OV_LAIRB,LAIR_B
#include "lair_b.asm"
                if      * > LAIR_B+LAIR_B_LEN
                error   "the lair's overlay (B): bigger than its tables"
                endif
                OVL_END

                org     BSS             ; (here: OBJ_SIZE known by now)
ex              rmb     1               ; Amos: where he came in (and comes
ey              rmb     1               ; ... back after a death),
ox              rmb     1               ; ... where he was a move ago,
oy              rmb     1
axf             rmb     1               ; ... his place's fractions,
ayf             rmb     1
room            rmb     1               ; the room we're in (out of the direct page: SND_PW's there)
area            rmb     1               ; ... its area (0-3)
rp              rmb     2               ; ... its record
dframe          rmb     1               ; ... his frame as he died,
dt0             rmb     1               ; ... the frame he died,
sst_last        rmb     1               ; (snd_steps: the frame of the last step,
sst_n           rmb     1               ; ... steps to go)
pass_t          rmb     1               ; (the pass's first frame)
speed           rmb     1               ; ... his speed (a fraction a frame: down,
speedx          rmb     1               ; ... across: these two in order),
speedd          rmb     1               ; ... on a diagonal (down,
speedxd         rmb     1               ; ... across),
spd_y           rmb     1               ; ... this move's (down,
spd_x           rmb     1               ; ... across),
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
akeep           rmb     4               ; ... a line's 4 bytes: kept pixels,
arow            rmb     4               ; ... his new ones,
ooff            rmb     1               ; ... the old one's byte in them,
noff            rmb     1               ; ... the new one's,
wbx             rmb     1               ; ... their first byte across,
aline           rmb     1               ; ... the top line,
ascr            rmb     2               ; ... a line's window's screen byte,
abp             rmb     2               ; ... the lines as they'll be:
abuf            rmb     4*AW_LINES      ; ... 4 bytes each)
ishift          rmb     1               ; (a corner's icon: its shift)
robs            rmb     MAXR*OBJ_SIZE   ; the robots (the sprite manager's table)
robs_end:
sr_room         rmb     1               ; (spot_roll: the room)
cur_spot        rmb     1               ; the room's object's box this time ($FF: its own spot)
rnd_n           rmb     1               ; (rnd: bits to go)
rp_             rmb     2               ; (robots: one,
rx              rmb     1               ; ... its box's place,
ry              rmb     1
rdx             rmb     1               ; ... its way,
rdy             rmb     1
rblk            rmb     1               ; ... (blocked),
rhalf           rmb     1               ; ... (its turn to move: 0),
rs_x            rmb     1               ; ... (rsep, rovl: the place,
rs_y            rmb     1
rs_axis         rmb     1               ; ... the way: 0 across, 1 down,
rs_d            rmb     1               ; ... the distance now),
rm_scr          rmb     2               ; ... (its debris: a screen byte,
rm_mp           rmb     2               ; ... its outline's line,
rm_sh           rmb     1               ; ... the shift,
rm_i            rmb     1               ; ... where in the specks,
rm_b            rmb     3               ; ... the line shifted,
rm_o            rmb     2               ; ... two bytes of it, specked,
rm_col          rmb     1               ; ... its color,
rm_t            rmb     1               ; ... (scratch)),
rtry            rmb     1               ; ... (placing: tries),
tmp2            rmb     1
rc_c0           rmb     1               ; ... (rclear: cells),
rc_nc           rmb     1
rc_r0           rmb     1
rc_nr           rmb     1
hx              rmb     1               ; ... (a shot's tip),
rox             rmb     1               ; ... where it was,
roy             rmb     1
ob_redraw       rmb     1               ; ... (on the object: draw it again)
nav_on          rmb     1               ; the way: a plus room's (0: a hall),
amos_node       rmb     1               ; ... Amos's place,
nav_open        rmb     NEDGES          ; ... each edge open,
nav_dist        rmb     NPLACES         ; ... each place's steps to him,
nav_next        rmb     NPLACES         ; ... its edge on the way ($FF: none)
nb_src          rmb     1               ; ... (nav_bfs: its place,
nb_p            rmb     1               ; ... nav_init: each),
nav_adj         rmb     NPLACES*8       ; ... each place's neighbours (4: place, edge),
nav_q           rmb     NPLACES         ; ... (the search's queue,
nq_head         rmb     1               ; ... its head, tail,
nq_tail         rmb     1
nq_cur          rmb     1               ; ... the place taken)
rnode           rmb     1               ; (a robot's place,
tgx             rmb     1               ; ... its goal: x,
tgy             rmb     1               ; ... y)
hy              rmb     1
chal_on         rmb     1               ; a challenge's walls up,
chal_clr        rmb     1               ; ... cleared this frame (walls to go),
fire_cool       rmb     1               ; ... frames Amos can't fire (knocked back),
slit_y          rmb     1               ; ... their slit's top line,
slit_acc        rmb     1               ; ... its quarter-lines to go
tline           rmb     1               ; (touch, the walls: a line,
tbx             rmb     1               ; ... his first byte)
py_             rmb     1               ; (point: its line)
moved           rmb     1               ; ... (moved this frame),
steps           rmb     1               ; ... his steps (his feet),
step_t          rmb     1               ; ... frames till the next,
wks_n           rmb     1               ; ... (walks: frames to go,
wk_room         rmb     1               ; ... the room),
step_len        rmb     1               ; ... his steps' frames (STEP_T, STEP_TQ),
dead            rmb     1               ; ... frames till he's back (0: alive),
respawn         rmb     1               ; ... (back next frame)
deaths          rmb     1               ; (deaths: for the tests)
goto            rmb     1               ; (the tests: non-zero, enter room at ex, ey)
loops           rmb     1               ; (the tests: the main loop's passes)
fired           rmb     1               ; (the tests: shots fired)
nav_t0          rmb     2               ; (the tests: the search's start,
nav_cyc         rmb     2               ; ... its cycles)
cyc0            rmb     2               ; (the tests: a pass's start,
cycmax          rmb     2               ; ... the longest pass's cycles)
prof            rmb     24
pskip           rmb     1
profmax         rmb     24
sndtest         rmb     2               ; (the tests: a sound to play)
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
wbase           rmb     2               ; ... the area's wall colors,
wrow            rmb     2               ; ... the row's,
pr_x            rmb     2               ; ... scratch)
cl_x            rmb     2
drawn_area      rmb     1               ; the area drawn ($FF: none)
numbuf          rmb     4               ; (the room's number, as text)
score           rmb     3               ; the score (BCD: 6 digits),
hiscore         rmb     3               ; ... the high score,
lives           rmb     1               ; ... lives,
ng_cold         rmb     1               ; (power-on: its settings still to make)
held            rmb     2               ; ... the keys held (a bit each: keys 0-7
                                        ; ... the second byte, 8 the first),
opened          rmb     2               ; ... the keyholes opened (the same),
hlist           rmb     MAX_HELD        ; ... the keys held, in the order taken,
hcount          rmb     1               ; ... how many
hz_st           rmb     1               ; HAZE: 0 the clock running, 1 his alarm, 2 out,
hz_t            rmb     2               ; ... the passes left till the next,
hz_on           rmb     1               ; ... drawn,
hz_free         rmb     1               ; ... (no clock: a new game's start),
hz_x            rmb     1               ; ... where (hz_x, hz_y: together),
hz_y            rmb     1
hz_lx           rmb     1               ; ... where he's going (together),
hz_ly           rmb     1
hz_par          rmb     1               ; ... (drawn this pass: every other),
hz_xf           rmb     1               ; ... the fractions,
hz_yf           rmb     1
hz_dx           rmb     1               ; ... his way,
hz_dy           rmb     1
hz_frz          rmb     1               ; ... stunned: passes left,
hz_hid          rmb     1               ; ... off by a robot (shots_hide),
hz_in           rmb     1               ; ... (coming: Amos's way in,
hz_ex           rmb     1               ; ... an L's way out,
hz_goal         rmb     1               ; ... going to a goal (the lair's booth),
hz_gx           rmb     1               ; ... it (his middle less half Amos's
hz_gy           rmb     1               ; ... width: as Amos's left),
lair_hold       rmb     1               ; (the lair: Amos held back, its lights not up)
lair_rec        rmb     ROOM_SIZE       ; (the lair's record, while the table's lent)
hz_ad           rmb     1               ; ... (off round Amos's drawing),
hz_lst          rmb     1               ; ... a way it has,
hz_n            rmb     1               ; ... its ways)
hx_x            rmb     1               ; (hz_xor: where)
hx_y            rmb     1
hm_xn           rmb     1               ; (hz_move: the new picture's place,
hm_yn           rmb     1
hm_xo           rmb     1               ; ... the old's,
hm_yo           rmb     1
hm_nr           rmb     1               ; ... their rows to go,
hm_or           rmb     1
hm_ns           rmb     1               ; ... lines before their first,
hm_os           rmb     1
hm_on           rmb     1               ; ... their bytes in the window,
hm_oo           rmb     1
hm_dn           rmb     2               ; ... their data,
hm_do           rmb     2
hm_yt           rmb     1               ; ... the top line, the lines,
hm_n            rmb     1
hm_sc           rmb     2               ; ... the line's first byte)
alarms          rmb     1               ; ... (HAZE's alarms raised: HAZE to come)
over            rmb     1               ; GAME OVER: frames left (0: playing)
seed            rmb     2               ; (the dice)
vp              rmb     2               ; (a new game: its placement,
vbit            rmb     1               ; ... the potions' bit)
ob_on           rmb     1               ; the room's object shown,
ob_kind         rmb     1               ; ... its kind (OB_*),
ob_bx           rmb     1               ; ... its first byte across,
ob_x            rmb     1               ; ... its left pixel,
ob_y            rmb     1               ; ... its top line,
ob_scr          rmb     2               ; ... its screen byte
gate_on         rmb     1               ; the room's gate shut and shown,
gate_side       rmb     1               ; ... its exits (R_GATE),
gate_key        rmb     1               ; ... its key (0-8),
gate_pat        rmb     1               ; ... its bars' byte
prevjoy         rmb     1               ; the joystick last frame
aiming          rmb     1               ; frames till a shot goes (0: none)
newkeys         rmb     1               ; (the joystick's new presses)
klatch          rmb     1               ; (its presses since the last pass,
kheld           rmb     1               ; ... the keys held at any frame since,
krel            rmb     1               ; ... the ways all let go at a frame,
krelp           rmb     1               ; ... the pass's)
joyp            rmb     1               ; (this pass's keys: held, or pressed since)
aimdir          rmb     1               ; a gathering shot's way (direction bits),
aimrel          rmb     1               ; ... its keys let go since (non-zero)
sl_ptr          rmb     2               ; (solid: a wall's masks)
shots           rmb     NSHOTS*SHREC    ; the shots: Amos's, then a Thug's, a Goon's
tc_r0           rmb     1               ; (touch's quick look: the first row,
tc_nr           rmb     1               ; ... the rows,
tc_p            rmb     2               ; ... the first cell)
rh_kind         rmb     1               ; (robot_hit: the kind shot,
rh_who          rmb     2               ; ... a robot not to hit (its shooter),
rh_nopts        rmb     1               ; ... no points (a robot's shot))
rf_t            rmb     2               ; (robots_fire: a Thug's wait, a Goon's,
rs_who          rmb     4               ; ... the robot each shot's from,
rf_n            rmb     1               ; ... (choosing: how many,
rf_k            rmb     1               ; ... the kind),
rf_cx           rmb     1               ; ... the shooter's middle)
rf_cy           rmb     1
rd_tab          rmb     3*MAXR
rd_near         rmb     MAXR            ; (robots_draw: near one changed: again,
rdk             rmb     1               ; ... each's number,
rdn_i           rmb     1               ; ... (the marking: one changed,
rdn_j           rmb     1               ; ... another,
rdn_pi          rmb     2               ; ... its robot,
rdn_nx          rmb     1               ; ... where it is,
rdn_ny          rmb     1
rdn_s           rmb     1               ; ... its picture,
rdn_ox          rmb     1               ; ... where it was))
rdn_oy          rmb     1          ; (robots_draw: each robot's last place, frame,
rdp             rmb     2               ; ... its entry,
rd_tbl          rmb     2               ; ... its draw table)
sh_near         rmb     NSHOTS          ; (shots_hide: each shot off by a robot,
snp             rmb     2               ; ... its mark,
sn_x            rmb     1               ; ... its point)
sn_y            rmb     1
po_a            rmb     1               ; (pic_over: a byte of the picture,
po_m            rmb     1               ; ... its mask)
sfl_save        rmb     2               ; (shots_flip: shp kept,
sfl_skip        rmb     2               ; ... the shot not to flip: 0, none)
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
sp_x            rmb     1               ; (a new shot's way out: a step,
sp_y            rmb     1               ; ... its line)
wbuf            rmb     5               ; (drawing a wall: its lines)
cs_mag          rmb     2               ; (the colors asked: CS_MAGIC, kept over
cs_on           rmb     1               ; ... AMOS.BIN's reload; swapped: not 0;
cs_p            rmb     2               ; ... cs_run's list,
cs_e            rmb     2               ; ... a stretch's end)
norobots        rmb     1               ; (the tests: $A5, rooms without robots,
rfreeze         rmb     1               ; ... robots standing still,
nodie           rmb     1               ; ... Amos never dying: kept over the
                                        ; ... start's clearing, as cs_mag)
                if      DEBUG
notitle         rmb     1               ; (the tests: $A5, no title: a game over,
                endif                   ; ... the victory, straight to a new game)
                BSS_CHECK
