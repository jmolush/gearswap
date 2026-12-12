#!/usr/bin/env python3
"""Literal sets.* paths read by library/job code.  usage: set_refs.py <file...>  -> prints one path per line."""
import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from winlua import tokenize

def refs(text):
    toks = [(k, text[a:b]) for k, a, b in tokenize(text) if k not in ('ws', 'comment')]
    out = set()
    i = 0
    while i < len(toks):
        if toks[i] == ('name', 'sets') and (i == 0 or toks[i - 1][1] not in ('.', ':')):
            path, j = 'sets', i + 1
            while j + 1 < len(toks):
                if toks[j][1] == '.' and toks[j + 1][0] == 'name':
                    path += '.' + toks[j + 1][1]; j += 2
                elif toks[j][1] == '[' and toks[j + 1][0] == 'str' and j + 2 < len(toks) and toks[j + 2][1] == ']':
                    path += '["%s"]' % toks[j + 1][1][1:-1]; j += 3
                else:
                    break
            out.add(path)
            i = j
        else:
            i += 1
    return out

allr = set()
for f in sys.argv[1:]:
    allr |= refs(open(f, encoding='latin-1').read())
print('\n'.join(sorted(allr)))
