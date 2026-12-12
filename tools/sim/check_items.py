#!/usr/bin/env python3
"""Check every item in every set of a run_all report directory against the game's item list.

usage: check_items.py <report_dir> <res_dir>
Flags names the game does not know (typos, missing spaces) and items given without a slot.
GearSwap matches names case-insensitively against the short (en) or long (enl) name.
"""
import json, os, re, sys
from collections import defaultdict

rep, res = sys.argv[1], sys.argv[2]
names = set()
for m in re.finditer(r'\ben="((?:[^"\\]|\\.)*)",.*?\benl="((?:[^"\\]|\\.)*)"', open(os.path.join(res, 'items.lua'), encoding='utf-8').read()):
    for n in m.groups():
        names.add(n.replace('\\"', '"').lower())
IGNORE = {'empty', '?', ''}
found = defaultdict(set)   # (char, problem) -> set paths
for f in sorted(os.listdir(rep)):
    if not f.endswith('.json'):
        continue
    r = json.load(open(os.path.join(rep, f)))
    char = f[:-5]
    for s in r.get('sets', []):
        for it in s['items']:
            slot, _, name = it.partition('=')
            if slot == 'NO_SLOT':
                found[(char, 'no slot: ' + name)].add(s['path'])
            elif name.lower() not in names and name.lower() not in IGNORE and not name.startswith('gear.'):
                found[(char, 'unknown item: ' + name)].add(s['path'])
bad = 0
for (char, prob), paths in sorted(found.items()):
    bad += 1
    p = sorted(paths)
    print(f'{char:22s} {prob}   in {p[0]}' + (f' (+{len(p)-1} more)' if len(p) > 1 else ''))
print(f'---- {bad} problems')
