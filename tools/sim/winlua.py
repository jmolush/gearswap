#!/usr/bin/env python3
"""Rewrite Windower-dialect Lua into standard LuaJIT.

Windower's LuaJIT is patched to accept method calls and calls directly on literals:
    'x':format(...)   true:fn()   {...}:map(f)   5:times()   function() ... end()
Stock LuaJIT rejects these. This wraps each such literal in parentheses:
    ('x'):format(...) (true):fn() ({...}):map(f) (5):times() (function() ... end)()

usage: winlua.py <in_dir> <out_dir>   (mirrors every .lua file)
"""
import os
import re
import shutil
import sys

KEYWORDS = {'and', 'break', 'do', 'else', 'elseif', 'end', 'false', 'for', 'function', 'goto', 'if', 'in',
            'local', 'nil', 'not', 'or', 'repeat', 'return', 'then', 'true', 'until', 'while'}


def tokenize(src):
    """Yield (kind, start, end) over src. Kinds: ws, comment, str, num, name, op."""
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if c in ' \t\r\n':
            j = i
            while j < n and src[j] in ' \t\r\n':
                j += 1
            yield 'ws', i, j
            i = j
        elif src.startswith('--', i):
            m = re.match(r'--\[(=*)\[', src[i:])
            if m:
                close = ']' + m.group(1) + ']'
                j = src.find(close, i + len(m.group(0)))
                j = n if j < 0 else j + len(close)
            else:
                j = src.find('\n', i)
                j = n if j < 0 else j
            yield 'comment', i, j
            i = j
        elif c == '[' and re.match(r'\[=*\[', src[i:]):
            m = re.match(r'\[(=*)\[', src[i:])
            close = ']' + m.group(1) + ']'
            j = src.find(close, i + len(m.group(0)))
            j = n if j < 0 else j + len(close)
            yield 'str', i, j
            i = j
        elif c in '"\'':
            j = i + 1
            while j < n and src[j] != c:
                if src[j] == '\\':
                    j += 1
                elif src[j] == '\n':
                    break
                j += 1
            j = min(j + 1, n)
            yield 'str', i, j
            i = j
        elif c.isdigit() or (c == '.' and i + 1 < n and src[i + 1].isdigit()):
            m = re.match(r'0[xX][0-9a-fA-F]+|\d*\.?\d+(?:[eE][+-]?\d+)?', src[i:])
            j = i + len(m.group(0))
            yield 'num', i, j
            i = j
        elif c.isalpha() or c == '_':
            j = i
            while j < n and (src[j].isalnum() or src[j] == '_'):
                j += 1
            yield 'name', i, j
            i = j
        else:
            for op in ('...', '..', '==', '~=', '<=', '>=', '::'):
                if src.startswith(op, i):
                    yield 'op', i, i + len(op)
                    i += len(op)
                    break
            else:
                yield 'op', i, i + 1
                i += 1


VALID_ESCAPES = set('abfnrtvxz0123456789\\"\'\n\r')


def fix_escapes(lit):
    out, i = [], 0
    while i < len(lit):
        c = lit[i]
        if c == '\\' and i + 1 < len(lit):
            nxt = lit[i + 1]
            out.append(c + nxt if nxt in VALID_ESCAPES else nxt)
            i += 2
        else:
            out.append(c)
            i += 1
    return ''.join(out)


def rewrite(src):
    toks = [t for t in tokenize(src)]
    sig = [k for k, t in enumerate(toks) if t[0] not in ('ws', 'comment')]   # significant token indexes

    def text(k):
        return src[toks[k][1]:toks[k][2]]

    opens, closes = {}, {}          # token index -> wrap start/end markers
    stack = []                      # (kind, token_index, is_expression)
    prev = None
    for pos, k in enumerate(sig):
        kind, t = toks[k][0], text(k)
        nxt = text(sig[pos + 1]) if pos + 1 < len(sig) else ''
        prev_t = text(prev) if prev is not None else ''
        prev_kind = toks[prev][0] if prev is not None else ''
        if kind == 'name' and t == 'function':
            # Expression if not a statement start: `function name` statements have a name next.
            is_expr = nxt == '('
            stack.append(('function', k, is_expr))
        elif kind == 'name' and t in ('if', 'while', 'for'):
            stack.append((t, k, False))
        elif kind == 'name' and t == 'do':
            if stack and stack[-1][0] in ('while', 'for') and stack[-1][2] is False:
                stack[-1] = (stack[-1][0], stack[-1][1], 'do-seen')
            else:
                stack.append(('do', k, False))
        elif kind == 'name' and t == 'repeat':
            stack.append(('repeat', k, False))
        elif kind == 'name' and t == 'until':
            if stack and stack[-1][0] == 'repeat':
                stack.pop()
        elif kind == 'name' and t == 'end':
            if stack:
                opener = stack.pop()
                if opener[0] == 'function' and opener[2] is True and nxt in ('(', ':', '[', '.', '"', "'", '{'):
                    # Only a problem when the literal starts the expression statement or is
                    # directly called; wrap it.
                    opens[opener[1]] = opens.get(opener[1], 0) + 1
                    closes[k] = closes.get(k, 0) + 1
        elif kind == 'op' and t == '{':
            stack.append(('{', k, True))
        elif kind == 'op' and t == '}':
            if stack and stack[-1][0] == '{':
                opener = stack.pop()
                if nxt == ':' and prev_t != '':
                    opens[opener[1]] = opens.get(opener[1], 0) + 1
                    closes[k] = closes.get(k, 0) + 1
        elif kind in ('str', 'num') or (kind == 'name' and t in ('true', 'false', 'nil')):
            if nxt == ':' and not (prev_kind == 'op' and prev_t in ('.', ':')):
                opens[k] = opens.get(k, 0) + 1
                closes[k] = closes.get(k, 0) + 1
        prev = k

    out = []
    for k, (kind, a, b) in enumerate(toks):
        out.append('(' * opens.get(k, 0))
        piece = src[a:b]
        if kind == 'str' and piece[:1] in ('"', "'"):
            # Lua 5.1 (and Windower) accept unknown escapes like \\/ as the bare character.
            piece = fix_escapes(piece)
        out.append(piece)
        out.append(')' * closes.get(k, 0))
    return ''.join(out)


def main():
    src_dir, out_dir = sys.argv[1], sys.argv[2]
    for root, _, files in os.walk(src_dir):
        for name in files:
            path = os.path.join(root, name)
            rel = os.path.relpath(path, src_dir)
            dest = os.path.join(out_dir, rel)
            os.makedirs(os.path.dirname(dest), exist_ok=True)
            if not name.lower().endswith('.lua'):
                shutil.copyfile(path, dest)   # data files (xml, txt) travel unchanged
                continue
            with open(path, 'rb') as f:
                raw = f.read()
            if raw.startswith(b'\xef\xbb\xbf'):
                raw = raw[3:]
            text = raw.decode('latin-1')
            with open(dest, 'wb') as f:
                f.write(rewrite(text).encode('latin-1'))


if __name__ == '__main__':
    main()
