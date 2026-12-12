"""Find where a top-level Lua function ends (block-aware, not indentation-based)."""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'sim'))
from winlua import tokenize

OPEN = {'function', 'if', 'do', 'repeat'}


def function_span(text, name):
    """(start, end_of_end_keyword) for `function <name>(`, or None."""
    toks = [(k, a, b) for k, a, b in tokenize(text) if k not in ('ws', 'comment')]
    for i, (k, a, b) in enumerate(toks):
        if text[a:b] == 'function' and i + 1 < len(toks) and text[toks[i + 1][1]:toks[i + 1][2]] == name:
            depth, j = 0, i
            pending_loop = 0
            while j < len(toks):
                t = text[toks[j][1]:toks[j][2]] if toks[j][0] == 'name' else None
                if t in ('for', 'while'):
                    depth += 1; pending_loop += 1
                elif t == 'do':
                    if pending_loop: pending_loop -= 1
                    else: depth += 1
                elif t in ('function', 'if', 'repeat'):
                    depth += 1
                elif t in ('end', 'until'):
                    depth -= 1
                    if depth == 0:
                        return a, toks[j][2]
                j += 1
    return None
