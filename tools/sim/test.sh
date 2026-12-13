#!/usr/bin/env bash
# Run every scenario in tests/ (or the files given). Each test's first line names its character and job:
#   -- sim: Eisenzahn SCH        (or "-- sim: Blankalt ALL" to run it on every job)
# usage: tools/sim/test.sh [tests/foo.lua ...]     needs WLIBS and WROOT (see tools/README.md)
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(cd "$HERE/../.." && pwd)
PRE=$(mktemp -d); python3 "$HERE/winlua.py" "$ROOT/src" "$PRE"
FILES=("$@"); if [ ${#FILES[@]} -eq 0 ]; then for f in "$ROOT"/tests/*.lua; do [[ $(basename "$f") == _* ]] || FILES+=("$f"); done; fi
fail=0
ALL_JOBS="BLM BLU BRD BST COR DNC DRG DRK GEO MNK NIN PLD PUP RDM RNG RUN SAM SCH SMN THF WAR WHM"
runs=0
for t in "${FILES[@]}"; do
  read -r _ _ char job < <(head -1 "$t")
  # "-- sim: <Char> ALL" runs the scenario once per job; each run counts as a test
  jobs=$job; [ "$job" = ALL ] && jobs=$ALL_JOBS
  for j in $jobs; do
    runs=$((runs+1))
    RUN=$(mktemp -d); cp -r "$PRE"/. "$RUN"/
    out=$(timeout 120 luajit "$HERE/sim.lua" "$RUN" "$WLIBS" "$WROOT" "$char" "$j" "$RUN/report.json" "$t" 2>&1)
    echo "$out"
    echo "$out" | grep -q '  PASS$' || fail=$((fail+1))
    rm -rf "$RUN"
  done
done
rm -rf "$PRE"
echo "---- $(( runs - fail ))/$runs tests passed"
[ $fail -eq 0 ]
