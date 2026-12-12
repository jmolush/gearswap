#!/usr/bin/env python3
"""Compare two run_all.sh report folders: errors, sets (paths + items), modes, keybinds.
usage: compare.py <before_dir> <after_dir>"""
import json, os, sys, collections
a_dir, b_dir = sys.argv[1], sys.argv[2]
out = collections.Counter(); errors = 0
for name in sorted(os.listdir(b_dir)):
    a = json.load(open(os.path.join(a_dir, name))); b = json.load(open(os.path.join(b_dir, name)))
    errors += len(b['errors'])
    for e in b['errors']: out[f'ERROR {name}: {e[:150]}'] += 1
    job = name.split('_')[1][:-5]
    sa = {s['path']: s['items'] for s in a['sets']}; sb = {s['path']: s['items'] for s in b['sets']}
    for p in set(sb) - set(sa): out[f'{job} +set {p}'] += 1
    for p in set(sa) - set(sb): out[f'{job} -set {p}'] += 1
    for p in set(sa) & set(sb):
        if sa[p] != sb[p]: out[f'{job} ~items {p}'] += 1
    ta = {s['name']: s['options'] for s in a['states']}; tb = {s['name']: s['options'] for s in b['states']}
    for k in set(ta) | set(tb):
        if ta.get(k) != tb.get(k): out[f'{job} mode {k}: {ta.get(k)} -> {tb.get(k)}'] += 1
    for x in set(b['binds']) - set(a['binds']): out[f'{job} +bind {x}'] += 1
    for x in set(a['binds']) - set(b['binds']): out[f'{job} -bind {x}'] += 1
print(f'errors: {errors}   differences: {len(out)}')
for k, v in sorted(out.items()): print(f'  {v:2}x {k[:190]}')
