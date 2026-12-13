#!/usr/bin/env bash
# Boot every character x job on one source tree and write one JSON report per run.
# usage: run_all.sh <src_dir> <out_dir>   (needs WLIBS and WROOT env vars, see README)
set -u
SRC_IN=$1; OUT=$2
HERE=$(cd "$(dirname "$0")" && pwd)
PRE=$(mktemp -d)
python3 "$HERE/winlua.py" "$SRC_IN" "$PRE"
mkdir -p "$OUT"
# every character folder in the source tree except the shared User folder
CHARS=$(cd "$SRC_IN/chars" && for d in */; do d=${d%/}; [ "$d" != User ] && echo "$d"; done)
for char in $CHARS; do
  for job in BLM BLU BRD BST COR DNC DRG DRK GEO MNK NIN PLD PUP RDM RNG RUN SAM SCH SMN THF WAR WHM; do
    # fresh copy per run: some libs write settings files on load
    RUN=$(mktemp -d); cp -r "$PRE"/. "$RUN"/
    timeout 120 luajit "$HERE/sim.lua" "$RUN" "$WLIBS" "$WROOT" "$char" "$job" "$OUT/${char}_${job}.json" \
      || echo "$char $job: sim crashed"
    rm -rf "$RUN"
  done
done
rm -rf "$PRE"
