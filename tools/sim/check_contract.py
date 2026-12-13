#!/usr/bin/env python3
"""Gear-file contract: every geared character's gear files provide what the modules require.

The modules declare what they read from gear files with core.gear_input{...} (GSX-Core). The simulator
records, per character x job, each input that applies and whether the gear files provide it.
A missing 'required' input on a character that has a gear file for that job is a failure (the feature
would quietly do nothing). Characters with no gear file (alts) are exempt. Optional inputs are counted.

usage: check_contract.py <run_all report dir>
"""
import json, os, sys
from collections import defaultdict

d = sys.argv[1]
problems, optional = [], defaultdict(lambda: [0, 0])
for f in sorted(os.listdir(d)):
    r = json.load(open(os.path.join(d, f)))
    if r.get('blank'):
        continue
    for c in r.get('contract', []):
        if c['level'] == 'required' and not c['present']:
            problems.append(f"{r['char']} {r['job']}: missing {c['path']}")
        elif c['level'] == 'optional':
            optional[c['path']][0 if c['present'] else 1] += 1
for p in problems:
    print('  ' + p)
if optional:
    print('  optional inputs (set / not set): ' +
          ', '.join(f'{k} {v[0]}/{v[0] + v[1]}' for k, v in sorted(optional.items())))
print(f'---- contract: {len(problems)} required inputs missing')
sys.exit(1 if problems else 0)
