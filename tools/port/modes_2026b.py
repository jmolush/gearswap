#!/usr/bin/env python3
"""Mode restructure, part 2 (your decisions of 2026-12-11):

All characters, every job except PLD and RUN:
  * Consistent DT naming: HybridMode 'PDT' -> 'DT', and engaged sets *.PDT -> *.DT
    (BST, DNC, DRG, MNK, SAM, SCH). sets.defense.PDT is not touched.
  * Every job gets 'DT' in HybridMode and 'Acc' in OffenseMode.
  * Missing sets.engaged.DT / sets.engaged.Acc are added as copies of your base engaged set
    (set_combine(sets.engaged, {})) for you to fill in. They behave like Normal until you do.
  * Every enfeebling midcast family you have gets an empty .Acc override for F9 = Acc.
  * SomeAcc / FullAcc sets deleted (references inlined so dependent sets keep their items).
  * RDM: the ^q / !q binds to weapon sets that don't exist are removed.
Regelinda and Domitius BST and SMN: every gear table is wiped to {} (Selindrile's template gear).

usage: python3 tools/port/modes_2026b.py
"""
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'sim'))
sys.path.insert(0, HERE)
from winlua import tokenize  # noqa: E402
import modes_2026  # noqa: E402

ROOT = 'src/chars'
CHARS = ['Eisenzahn', 'Regelinda', 'Domitius']
SKIP = {'Pld', 'Run'}
RENAME_PDT = {'Bst', 'Dnc', 'Drg', 'Mnk', 'Sam', 'Sch'}
WIPE = {('Regelinda', 'Bst'), ('Regelinda', 'Smn'), ('Domitius', 'Bst'), ('Domitius', 'Smn')}
SLOTS = {'main', 'sub', 'range', 'ranged', 'ammo', 'head', 'neck', 'ear1', 'ear2', 'left_ear', 'right_ear', 'lear', 'rear',
         'body', 'hands', 'ring1', 'ring2', 'left_ring', 'right_ring', 'lring', 'rring', 'back', 'waist', 'legs', 'feet'}
ENFEEBLE_FAMILIES = ["'Enfeebling Magic'", 'ElementalEnfeeble', 'MndEnfeebles', 'IntEnfeebles', 'SongDebuff',
                     'EnfeeblingNinjutsu', 'Stun', 'Absorb']
log = modes_2026.log


def options(text, name):
    m = re.search(r"state\.%s:options\(([^)]*)\)" % name, text)
    return (m, re.findall(r"""['"](.*?)['"]""", m.group(1))) if m else (None, [])


def set_options(text, name, values):
    m, _ = options(text, name)
    return text[:m.start()] + "state.%s:options(%s)" % (name, ', '.join("'%s'" % v for v in values)) + text[m.end():]


def wipe_gear(text):
    """Replace every table constructor that assigns gear slots with {} (outermost only)."""
    toks = [(k, a, b) for k, a, b in tokenize(text) if k not in ('ws', 'comment')]
    stack, spans = [], []
    for i, (k, a, b) in enumerate(toks):
        t = text[a:b]
        if t == '{':
            stack.append([a, False, len(stack)])
        elif t == '}' and stack:
            start, has_slot, _ = stack.pop()
            if has_slot:
                spans.append((start, b))
        elif k == 'name' and t in SLOTS and stack and i + 1 < len(toks) and text[toks[i + 1][1]:toks[i + 1][2]] == '=':
            # top-level key of the innermost open table
            stack[-1][1] = True
    spans.sort()
    outer, last_end = [], -1
    for s, e in spans:
        if s >= last_end:
            outer.append((s, e))
            last_end = e
    for s, e in reversed(outer):
        text = text[:s] + '{}' + text[e:]
    return text, len(outer)


def placeholder_block(text, lines):
    from luablock import function_span
    start, stop = function_span(text, 'init_gear_sets')
    pos = text.rfind('\n', 0, stop - 3) + 1      # start of the line holding init_gear_sets' closing `end`
    block = '\n\t-- F9 overrides (added 2026-12-11). Fill these in; until then they match your base set.\n' + \
            ''.join('\t' + l + '\n' for l in lines)
    return text[:pos] + block + text[pos:]


for char in CHARS:
    for name in sorted(os.listdir(os.path.join(ROOT, char))):
        m = re.match(re.escape(char) + r'_(\w+)_Gear\.lua$', name)
        if not m:
            continue
        job = m.group(1)
        path = os.path.join(ROOT, char, name)
        rel = os.path.relpath(path, ROOT)
        orig = open(path, 'rb').read().decode('latin-1')
        crlf = orig.count('\r\n') > orig.count('\n') // 2
        text = orig.replace('\r\n', '\n')

        if (char, job) in WIPE:
            text, n = wipe_gear(text)
            log.append(f'{rel}: wiped {n} gear tables (template gear)')

        if job not in SKIP:
            # DT naming
            _, hy = options(text, 'HybridMode')
            if job in RENAME_PDT and 'PDT' in hy and 'DT' not in hy:
                text = set_options(text, 'HybridMode', ['DT' if v == 'PDT' else v for v in hy])
                text, n = re.subn(r"""(sets\.engaged(?:\.[A-Za-z_]\w*|\[['"][^'"]+['"]\])*?)\.PDT\b""", r'\1.DT', text)
                log.append(f"{rel}: HybridMode PDT -> DT, {n} engaged set references renamed")
            _, hy = options(text, 'HybridMode')
            if hy and 'DT' not in hy:
                text = set_options(text, 'HybridMode', hy + ['DT'])
                log.append(f"{rel}: HybridMode adds DT")
            _, off = options(text, 'OffenseMode')
            if off and 'Acc' not in off:
                text = set_options(text, 'OffenseMode', off + ['Acc'])
                log.append(f"{rel}: OffenseMode adds Acc")

            # old accuracy tiers
            for seg in ('SomeAcc', 'FullAcc'):
                text = modes_2026.remove_fodder_sets(text, rel, seg)

            # placeholders
            lines = []
            if not re.search(r'^\s*sets\.engaged\.DT\s*=', text, re.M):
                lines.append('sets.engaged.DT = set_combine(sets.engaged, {})   -- DT override')
            if not re.search(r'^\s*sets\.engaged\.Acc\s*=', text, re.M):
                lines.append('sets.engaged.Acc = set_combine(sets.engaged, {})  -- high accuracy override (Sortie basement)')
            for fam in ENFEEBLE_FAMILIES:
                key = 'sets.midcast[%s]' % fam if fam.startswith("'") else 'sets.midcast.%s' % fam
                bare = fam.strip("'")
                defined = re.search(r"^\s*sets\.midcast(\.%s|\[['\"]%s['\"]\])\s*=" % (re.escape(bare), re.escape(bare)), text, re.M)
                has_acc = re.search(r"^\s*sets\.midcast(\.%s|\[['\"]%s['\"]\])\.Acc\s*=" % (re.escape(bare), re.escape(bare)), text, re.M)
                if defined and not has_acc:
                    lines.append('%s.Acc = {}   -- enfeebling accuracy override (F9 = Acc)' % key)
            if lines:
                text = placeholder_block(text, lines)
                log.append(f'{rel}: placeholders: ' + ', '.join(l.split(' =')[0] for l in lines))

        if job == 'Rdm':
            new = re.sub(r"\n[ \t]*send_command\('bind \^q gs c set weapons enspellonly[^\n]*", '', text)
            new = re.sub(r"\n[ \t]*send_command\('bind !q gs c set skipprocweapons false;gs c set weapons DualProcDaggers[^\n]*", '', new)
            if new != text:
                log.append(f'{rel}: removed ^q / !q binds to missing weapon sets')
                text = new

        if crlf:
            text = text.replace('\n', '\r\n')
        if text != orig:
            open(path, 'wb').write(text.encode('latin-1'))

print('\n'.join(log))
