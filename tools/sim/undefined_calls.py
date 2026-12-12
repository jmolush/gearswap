#!/usr/bin/env python3
"""List calls in character files to global functions the libraries don't define.

usage: undefined_calls.py <src_dir> <defined_names.txt>
defined_names.txt: one global function name per line (dumped by sim.lua --dump-globals).
"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from winlua import tokenize

src, defined_file = sys.argv[1], sys.argv[2]
defined = set(open(defined_file).read().split())
BUILTIN = {'function', 'if', 'elseif', 'while', 'until', 'return', 'and', 'or', 'not', 'local', 'in', 'then', 'do', 'end'}
for root, _, files in os.walk(os.path.join(src, 'chars')):
    for name in sorted(files):
        if not name.endswith('.lua'):
            continue
        path = os.path.join(root, name)
        text = open(path, encoding='latin-1').read()
        toks = [(k, text[a:b], a) for k, a, b in tokenize(text) if k not in ('ws', 'comment')]
        local = {toks[i + 1][1] for i, t in enumerate(toks[:-1]) if t[1] in ('function', 'local') and toks[i + 1][0] == 'name'}
        local |= {toks[i + 2][1] for i, t in enumerate(toks[:-2]) if t[1] == 'local' and toks[i + 1][1] == 'function'}
        seen = set()
        for i in range(1, len(toks) - 1):
            k, t, pos = toks[i]
            if k == 'name' and toks[i + 1][1] == '(' and toks[i - 1][1] not in ('.', ':', 'function') \
               and t not in BUILTIN and t not in local and t not in defined and t not in seen:
                seen.add(t)
                line = text.count('\n', 0, pos) + 1
                print(f'{os.path.relpath(path, src)}:{line}: {t}()')
