#!/usr/bin/env bash
# Run every scenario in tests/ (or the files given). Each test's first line names its character and job:
#   -- sim: Eisenzahn SCH
# usage: tools/sim/test.sh [tests/foo.lua ...]     needs WLIBS and WROOT (see tools/README.md)
set -u
HERE=$(cd "$(dirname "$0")" && pwd); ROOT=$(cd "$HERE/../.." && pwd)
PRE=$(mktemp -d); python3 "$HERE/winlua.py" "$ROOT/src" "$PRE"
FILES=("$@"); if [ ${#FILES[@]} -eq 0 ]; then for f in "$ROOT"/tests/*.lua; do [[ $(basename "$f") == _* ]] || FILES+=("$f"); done; fi
fail=0
for t in "${FILES[@]}"; do
  read -r _ _ char job < <(head -1 "$t")
  RUN=$(mktemp -d); cp -r "$PRE"/. "$RUN"/
  out=$(timeout 120 luajit "$HERE/sim.lua" "$RUN" "$WLIBS" "$WROOT" "$char" "$job" "$RUN/report.json" "$t" 2>&1)
  echo "$out"
  echo "$out" | grep -q '  PASS$' || fail=$((fail+1))
  rm -rf "$RUN"
done
rm -rf "$PRE"
echo "---- $(( ${#FILES[@]} - fail ))/${#FILES[@]} tests passed"
[ $fail -eq 0 ]
