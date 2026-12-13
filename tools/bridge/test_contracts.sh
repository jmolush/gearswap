#!/usr/bin/env bash
# Contract tests: run each supported addon's real code against every command in ClaudeBridge's registry.
# needs WLIBS and WROOT (source .sim-env/env.sh)
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; ROOT="$(cd "$HERE/../.." && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
python3 "$ROOT/tools/sim/winlua.py" "$HERE/vendor" "$TMP" >/dev/null
# Claude's side (tools/ingame.py) builds a sample of every registry entry; the addon must accept each one.
python3 -c "
import json, sys, os
sys.path.insert(0, os.path.join('$ROOT', 'tools'))
import ingame
samples = {'item': \"Beastmen's Medal\", 'stack': '0', 'price': '150000', 'recipe': 'Sheep Leather', 'count': '3',
           'query': 'Leather', 'terms': \"beastmen's medal\", 'char': ':Regelinda'}
for e in ingame.load_registry()['commands']:
    names = [t.strip('{}.') for t in e['words'] if t.startswith('{')]
    print(e['id'] + '\t' + ingame.build(e['id'], {n: samples[n] for n in names})[0])
" > "$TMP/built.txt"
cd "$ROOT" && luajit "$HERE/test_contracts.lua" "$TMP" "$WLIBS" "$WROOT" "$TMP/built.txt"
