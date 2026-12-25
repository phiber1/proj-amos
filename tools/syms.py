#!/usr/bin/env python3
"""syms.py LST NAME...: the named symbols' values from an AS listing's
symbol table, as equates (for a separate program that shares the game's
memory: AMOS.MUS)."""
import re, sys
lst, names = sys.argv[1], sys.argv[2:]
vals = {}
for m in re.finditer(r'(\w+) :\s+([0-9A-F]+) [A-Z-]', open(lst, errors='replace').read()):
    vals.setdefault(m.group(1), int(m.group(2), 16))
for n in names:
    if n not in vals:
        sys.exit(f'syms.py: {n} not in {lst}')
    print(f'{n:15s} equ     ${vals[n]:04X}')
