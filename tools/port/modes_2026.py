#!/usr/bin/env python3
"""Mode restructure (Phase 2): Normal / DT / Acc primary modes, Fodder removed.

Applies to every character x job except PLD and RUN.
  * OffenseMode, WeaponskillMode, RangedMode: drop 'Fodder', 'SomeAcc', 'FullAcc'
  * CastingMode: drop 'Fodder'
  * DRG HybridMode gains 'PDT' (its .PDT engaged sets were unreachable)
  * Every set whose path has a Fodder segment (sets.engaged.Fodder, sets.precast.WS.Fodder, ...) is deleted
  * COR: Quick Draw keybind (Win+`) for the new QuickDrawMode
SomeAcc / FullAcc set definitions are left in place (unreachable now) so no gear data is lost.

usage: python3 tools/port/modes_2026.py      (edits src/chars in place, prints a change log)
"""
import os
import re
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..', 'sim'))
from winlua import tokenize  # noqa: E402

ROOT = 'src/chars'
CHARS = ['Eisenzahn', 'Regelinda', 'Domitius']
SKIP = {'Pld', 'Run'}
DROP = {'OffenseMode': {'Fodder', 'SomeAcc', 'FullAcc'}, 'WeaponskillMode': {'Fodder', 'SomeAcc', 'FullAcc'},
        'RangedMode': {'Fodder', 'SomeAcc', 'FullAcc'}, 'CastingMode': {'Fodder'}}
log = []


def fix_options(text, path):
    def repl(m):
        name, args = m.group(1), m.group(2)
        if name not in DROP:
            return m.group(0)
        items = re.findall(r"""(['"])(.*?)\1""", args)
        keep = [(q, v) for q, v in items if v not in DROP[name]]
        if len(keep) == len(items):
            return m.group(0)
        log.append(f"{path}: {name} drops {', '.join(v for _, v in items if v in DROP[name])}")
        return f"state.{name}:options({', '.join(q + v + q for q, v in keep)})"
    return re.sub(r"state\.(\w+):options\(([^)]*)\)", repl, text)


def remove_fodder_sets(text, path, segment='Fodder'):
    toks = [(k, a, b) for k, a, b in tokenize(text) if k not in ('ws', 'comment')]
    def line_of(pos): return text.count('\n', 0, pos)
    cuts = []
    i = 0
    while i < len(toks):
        k, a, b = toks[i]
        starts_line = i == 0 or line_of(toks[i - 1][1]) != line_of(a)
        if k == 'name' and text[a:b] == 'sets' and starts_line:
            j, lhs_fodder = i + 1, False
            while j < len(toks) and text[toks[j][1]:toks[j][2]] not in ('=',) and line_of(toks[j][1]) == line_of(a):
                t = text[toks[j][1]:toks[j][2]]
                if t in (segment, "'" + segment + "'", '"' + segment + '"'):
                    lhs_fodder = True
                j += 1
            if j < len(toks) and text[toks[j][1]:toks[j][2]] == '=' and lhs_fodder:
                depth, e = 0, j + 1
                while e < len(toks):
                    t = text[toks[e][1]:toks[e][2]]
                    if t in ('(', '{', '['):
                        depth += 1
                    elif t in (')', '}', ']'):
                        depth -= 1
                    nxt = toks[e + 1] if e + 1 < len(toks) else None
                    if depth == 0 and (nxt is None or (line_of(nxt[1]) != line_of(toks[e][1])
                                                       and text[nxt[1]:nxt[2]] not in ('..', 'or', 'and', ','))):
                        break
                    e += 1
                start = text.rfind('\n', 0, a) + 1
                end = text.find('\n', toks[e][2])
                end = len(text) if end < 0 else end + 1
                lhs = ' '.join(text[a:toks[j][1]].split())
                cuts.append((start, end, lhs))
                i = e + 1
                continue
        i += 1
    # Sets built on top of a Fodder set (e.g. THF's .SA = set_combine(sets.precast.WS[x].Fodder, ...)) get the
    # Fodder set's own definition in its place, so their items stay exactly the same.
    defs = {}
    for start, end, lhs in cuts:
        stmt = text[start:end]
        lhs_src = stmt[:stmt.index('=')].strip()
        rhs_src = stmt[stmt.index('=') + 1:].strip()
        defs[lhs_src] = rhs_src
    kept = []
    last = 0
    for start, end, lhs in cuts:
        kept.append(text[last:start])
        last = end
    kept.append(text[last:])
    text = ''.join(kept)
    inlined = 0
    for _ in range(3):   # a Fodder set may itself build on another Fodder set
        for lhs_src, rhs_src in defs.items():
            pattern = re.escape(lhs_src) + r'(?![\w.\[])'
            text, n = re.subn(pattern, lambda m: '(' + rhs_src + ')', text)
            inlined += n
    if cuts:
        log.append(f'{path}: removed {len(cuts)} {segment} sets' + (f', inlined {inlined} references to them' if inlined else ''))
    return text


def main():
  for char in CHARS:
      for name in sorted(os.listdir(os.path.join(ROOT, char))):
          m = re.match(re.escape(char) + r'_(\w+)_Gear\.lua$', name)
          if not m or m.group(1) in SKIP:
              continue
          job = m.group(1)
          path = os.path.join(ROOT, char, name)
          rel = os.path.relpath(path, ROOT)
          orig = open(path, 'rb').read().decode('latin-1')
          crlf = orig.count('\r\n') > orig.count('\n') // 2
          text = orig.replace('\r\n', '\n')

          text = fix_options(text, rel)
          if job == 'Drg':
              new = re.sub(r"state\.HybridMode:options\('Normal'\)", "state.HybridMode:options('Normal', 'PDT')", text)
              if new != text:
                  log.append(f"{rel}: HybridMode adds 'PDT' (its .PDT engaged sets were unreachable)")
                  text = new
          text = remove_fodder_sets(text, rel)
          if job == 'Cor' and 'QuickDrawMode' not in text:
              text = re.sub(r"(\n([ \t]*)send_command\('bind \^` gs c cycle ElementalMode'\)\n)",
                            r"\1\2send_command('bind @` gs c cycle QuickDrawMode')\n", text, count=1)
              log.append(f'{rel}: bind Win+` -> cycle QuickDrawMode')

          if crlf:
              text = text.replace('\n', '\r\n')
          if text != orig:
              open(path, 'wb').write(text.encode('latin-1'))

  print('\n'.join(log))


if __name__ == '__main__':
    main()
