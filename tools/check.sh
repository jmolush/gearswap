#!/usr/bin/env bash
# Every gate a commit must pass, in one command.
#   tools/check.sh            run everything; exit 1 on any failure
#   tools/check.sh --update   same, but accept the current gear/bind/mode snapshots as the new baseline
# Needs tools/setup.sh to have been run once (it creates .sim-env/).
set -u
cd "$(dirname "$0")/.."
[ -f .sim-env/env.sh ] || { echo "run tools/setup.sh first"; exit 1; }
source .sim-env/env.sh
fail=0
step() { echo; echo "== $1"; }

step "structure lint (hooks, timers, no character names in shared code)"
python3 tools/sim/lint.py || fail=1

step "migrations (every character file is up to date)"
python3 tools/migrate.py --check || fail=1

step "scenario tests"
bash tools/sim/test.sh | tail -1 | tee /tmp/check_tests.txt
grep -q "^---- \([0-9]*\)/\1 tests passed" /tmp/check_tests.txt || fail=1

step "ClaudeBridge tests"
luajit tools/bridge/test_bridge.lua | tail -1 | tee /tmp/check_bridge.txt
grep -q ", 0 failed" /tmp/check_bridge.txt || fail=1

step "ClaudeBridge registry contracts (each addon's real code)"
bash tools/bridge/test_contracts.sh | tail -1 | tee /tmp/check_contracts.txt
grep -q ", 0 failed" /tmp/check_contracts.txt || fail=1

step "deploy script"
python3 tools/test_deploy.py | tail -1 | tee /tmp/check_deploy.txt
grep -q ", 0 failed" /tmp/check_deploy.txt || fail=1

step "character and migration tools"
python3 tools/test_tools.py | tail -1 | tee /tmp/check_tools.txt
grep -q ", 0 failed" /tmp/check_tools.txt || fail=1

step "load every character x job"
REP=$(mktemp -d)
bash tools/sim/run_all.sh src "$REP" > /tmp/check_runall.txt 2>&1
errs=$(python3 - "$REP" <<'EOF'
import json, os, sys
d = sys.argv[1]; bad = 0
for f in sorted(os.listdir(d)):
    r = json.load(open(os.path.join(d, f)))
    if r.get('errors'):
        bad += 1; print(f'  {f}: {r["errors"][0]}', file=sys.stderr)
print(bad)
EOF
)
n=$(ls "$REP" | wc -l)
chars=$(ls -d src/chars/*/ | grep -vc "/User/")
expected=$((chars * 22))   # 22 jobs per character
echo "$n loaded (expected $expected for $chars characters), $errs with errors"; [ "$errs" = 0 ] && [ "$n" = "$expected" ] || fail=1

step "gear / bind / mode snapshots"
if [ "${1:-}" = "--update" ]; then
  python3 tools/sim/snapshot.py write "$REP" tests/snapshots
else
  python3 tools/sim/snapshot.py check "$REP" tests/snapshots || fail=1
fi

step "gear-file contract"
python3 tools/sim/check_contract.py "$REP" || fail=1

step "item names"
python3 tools/sim/check_items.py "$REP" .sim-env/winroot/res | tail -1 | tee /tmp/check_items.txt
grep -q "^---- 0 problems" /tmp/check_items.txt || fail=1

rm -rf "$REP"
echo
if [ $fail = 0 ]; then echo "ALL CHECKS PASSED"; else echo "CHECKS FAILED"; fi
exit $fail
