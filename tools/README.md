# Tools

## sim/: GearSwap load simulator

Boots a character + job exactly the way GearSwap does in game (job file → `get_sets()` → `Sel-Include` →
User-Globals, `<Char>-Globals`, Items, Crafting, `<Char>_<JOB>_Gear.lua`, every setup hook, `init_gear_sets()`),
with Windower and the game client stubbed. It records errors, every set and its items, every mode and its
options, keybinds and hooks to a JSON report.

Quick setup: `tools/setup.sh`, then `source .sim-env/env.sh`. Manual equivalent (needs `luajit`, `python3`, Windower's Lua helper libs and resource tables):

```
git clone --depth 1 https://github.com/Windower/Lua.git       windower_lua
git clone --depth 1 https://github.com/Windower/Resources.git windower_res
mkdir -p winroot && ln -s "$PWD/windower_res/resources_data" winroot/res
python3 tools/sim/winlua.py windower_lua/addons/libs wlibs      # Windower-dialect Lua -> stock LuaJIT
export WLIBS=$PWD/wlibs WROOT=$PWD/winroot
tools/sim/run_all.sh src /tmp/reports                          # all characters x all jobs
```

- `winlua.py`: rewrites Windower's patched-LuaJIT syntax (methods on literals, lenient escapes) to stock LuaJIT.
- `sim.lua`: one boot, one JSON report.
- `run_all.sh`: every character x job.
- `set_refs.py`: literal `sets.*` paths read by library/job code (what the logic expects).
- `undefined_calls.py`: calls in character files to functions the libraries don't define.
- `test.sh`: runs every scenario in `tests/` (first line of each names its character and job).
- `compare.py`: diff two `run_all.sh` report folders (errors, sets and items, modes, keybinds).

## deploy.py

`python3 tools/deploy.py <GearSwap folder>` is a dry run. `--apply` copies, after zipping every file it replaces into
`.deploy-backups/`, and tags the repo `deploy-<time>`. `--restore <zip>` puts a backup back. It never deletes files.

## port/

- `port_gear.py`: the December 2026 port of gear files to Selindrile HEAD conventions. See `docs/port-2026-12.md`.
- `modes_2026.py`: Normal/DT/Acc restructure and Fodder removal. See `docs/phases-0-2.md`.
