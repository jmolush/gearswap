#!/usr/bin/env python3
"""Structure rules for src/ that a test run can't see. Exit 1 on any violation.

1. Sel's extra_user_* hooks and user_self_command are defined only in src/libs/Eis-Core.lua.
   Another definition would silently replace the core's (and every feature module behind it).
2. Delayed Lua callbacks go through core.schedule (cancelled on unload). A standalone file that isn't on
   the core may use coroutine.schedule only if its file_unload cancels it: a callback that fires after
   GearSwap unloads the file can close the game client.
3. The SCH chain never uses windower.chat.input:schedule (the old fixed-timeline pattern); it uses sc_step.
4. Feature modules (Eis-Modes, Eis-Ranged) don't define Sel hooks or global functions; they register on the bus.
"""
import os, re, sys

ROOT = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))), 'src')
CORE = os.path.join('libs', 'Eis-Core.lua')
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
                problems.append(f'{rel}: defines {m.group(1)} (only Eis-Core may; register on core.on / core.filter instead)')
            if 'coroutine.schedule' in code:
                # Standalone files (not on the core) may schedule only if file_unload cancels it.
                unload = re.search(r'function file_unload\(\)(.*?)\nend', code, re.S)
                if not (unload and 'coroutine.close' in unload.group(1)):
                    problems.append(f'{rel}: uses coroutine.schedule without cancelling it in file_unload (use core.schedule)')
        if rel == os.path.join('jobs', 'SCH.lua') and 'chat.input:schedule' in code:
            problems.append(f'{rel}: uses windower.chat.input:schedule in the chain (use sc_step)')
        if rel in (os.path.join('libs', 'Eis-Modes.lua'), os.path.join('libs', 'Eis-Ranged.lua')):
            for m in GLOBAL_FN.finditer(code):
                problems.append(f'{rel}: defines global function {m.group(1)} (feature modules use core.* only)')

for p in problems:
    print('  ' + p)
print(f'---- lint: {len(problems)} problems')
sys.exit(1 if problems else 0)
