#!/usr/bin/env python3
"""Structure rules for src/ that a test run can't see. Exit 1 on any violation.

1. Sel's extra_user_* hooks and user_self_command are defined only in src/libs/GSX-Core.lua.
   Another definition would silently replace the core's (and every feature module behind it).
2. Delayed Lua callbacks go through core.schedule (cancelled on unload). A standalone file that isn't on
   the core may use coroutine.schedule only if its file_unload cancels it: a callback that fires after
   GearSwap unloads the file can close the game client.
3. The SCH chain never uses windower.chat.input:schedule (the old fixed-timeline pattern); it uses sc_step.
4. Feature modules (every GSX-* file but GSX-Core) don't define Sel hooks or global functions; they register on the bus.
5. Shared code (src/libs, src/jobs, src/chars/User, addons/) never names a character (src/chars folders and the
   alts in tools/characters.txt). It is deployed once per machine and runs for every character; anything
   per-character belongs in that character's folder. A line that names one for another reason (a pet called
   Eisenzahn, a stray folder) carries the comment "lint: names ok".
"""
import os, re, sys

REPO = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
ROOT = os.path.join(REPO, 'src')
CORE = os.path.join('libs', 'GSX-Core.lua')
HOOKS = re.compile(r'^\s*function\s+(extra_user_\w+|user_self_command)\s*\(', re.M)
GLOBAL_FN = re.compile(r'^function\s+([A-Za-z_]\w*)\s*\(', re.M)

problems = []
for base, _, files in os.walk(ROOT):
    for name in files:
        if not name.endswith('.lua'):
            continue
        path = os.path.join(base, name)
        rel = os.path.relpath(path, ROOT)
        text = open(path, encoding='utf-8', errors='replace').read()
        code = re.sub(r'--\[\[.*?\]\]', '', text, flags=re.S)
        code = re.sub(r'--[^\n]*', '', code)
        if rel != CORE:
            for m in HOOKS.finditer(code):
                problems.append(f'{rel}: defines {m.group(1)} (only GSX-Core may; register on core.on / core.filter instead)')
            if 'coroutine.schedule' in code:
                # Standalone files (not on the core) may schedule only if file_unload cancels it.
                unload = re.search(r'function file_unload\(\)(.*?)\nend', code, re.S)
                if not (unload and 'coroutine.close' in unload.group(1)):
                    problems.append(f'{rel}: uses coroutine.schedule without cancelling it in file_unload (use core.schedule)')
        if rel == os.path.join('jobs', 'SCH.lua') and 'chat.input:schedule' in code:
            problems.append(f'{rel}: uses windower.chat.input:schedule in the chain (use sc_step)')
        if os.path.dirname(rel) == 'libs' and name.startswith('GSX-') and name != 'GSX-Core.lua':
            for m in GLOBAL_FN.finditer(code):
                problems.append(f'{rel}: defines global function {m.group(1)} (feature modules use core.* only)')

# 5. no character names in shared code
names = [d for d in os.listdir(os.path.join(ROOT, 'chars')) if d != 'User' and os.path.isdir(os.path.join(ROOT, 'chars', d))]
with open(os.path.join(REPO, 'tools', 'characters.txt')) as f:
    for line in f:
        parts = line.split('#')[0].split()
        if len(parts) == 2 and parts[0] == 'alt':
            names.append(parts[1])
name_re = re.compile(r'\b(' + '|'.join(map(re.escape, names)) + r')\b', re.I)
shared = [os.path.join(ROOT, 'libs'), os.path.join(ROOT, 'jobs'), os.path.join(ROOT, 'chars', 'User'), os.path.join(REPO, 'addons')]
for top in shared:
    for base, _, files in os.walk(top):
        for name in files:
            if not name.endswith('.lua'):
                continue
            path = os.path.join(base, name)
            for n, line in enumerate(open(path, encoding='utf-8', errors='replace'), 1):
                m = name_re.search(line)
                if m and 'lint: names ok' not in line:
                    problems.append(f'{os.path.relpath(path, REPO)}:{n}: names character {m.group(1)} '
                                    '(shared code runs for every character; put it in that character\'s folder)')

for p in problems:
    print('  ' + p)
print(f'---- lint: {len(problems)} problems')
sys.exit(1 if problems else 0)
