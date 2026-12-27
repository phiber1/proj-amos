; tmus_areas.inc: where the title's music goes (src/tmus.asm, src/title.asm)
MUS_BIG         equ     $5800           ; (most of a register: to MUS_BIG_END,
MUS_BIG_END     equ     $AF80           ; ... the title's stack above it)
MUS_LOW         equ     $0400           ; (the rest: under the title's code)
MUS_LOW_END     equ     $1540
TT_BASE         equ     MUS_LOW_END     ; (the title's code: its entry here)
TT_END          equ     $2000
