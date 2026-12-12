#!/usr/bin/env bash
# One-time setup for the simulator and tests on a new machine (Linux, macOS, or Windows Git Bash/WSL).
# Needs: git, python3, luajit. Puts the Windower libs/resources in .sim-env/ (git-ignored).
# Then: source .sim-env/env.sh && tools/sim/test.sh
set -euo pipefail
cd "$(dirname "$0")/.."
for c in git python3 luajit; do command -v $c >/dev/null || { echo "missing: $c"; exit 1; }; done
mkdir -p .sim-env && cd .sim-env
[ -d windower_lua ] || git clone -q --depth 1 https://github.com/Windower/Lua.git windower_lua
[ -d windower_res ] || git clone -q --depth 1 https://github.com/Windower/Resources.git windower_res
mkdir -p winroot
[ -e winroot/res ] || cp -r windower_res/resources_data winroot/res
rm -rf wlibs && python3 ../tools/sim/winlua.py windower_lua/addons/libs wlibs >/dev/null
cat > env.sh <<ENV
export WLIBS="$PWD/wlibs"
export WROOT="$PWD/winroot"
ENV
echo "ready: source .sim-env/env.sh && tools/sim/test.sh"
