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
- `test.sh`: runs every scenario in `tests/` (first line of each names its character and job; `ALL` runs it on all 22 jobs).
- `lint.py`: structure rules (hooks only in GSX-Core, timers through core.schedule, no character names in shared code).
- `check_contract.py`: every geared character provides the gear-file inputs the modules require (`core.gear_input`).
- `compare.py`: diff two `run_all.sh` report folders (errors, sets and items, modes, keybinds).

## deploy.py

`python3 tools/deploy.py <GearSwap folder>` is a dry run. `--apply` copies, after zipping every file it replaces into
`.deploy-backups/`, tags the repo `deploy-<time>` and logs the deploy in `.deploy-backups/deploy-log.txt`.
`--prune` (with `--apply`) also backs up and removes retired files (`RETIRED` in the script: the old `Eis-*` names).
`--restore <zip>` puts a backup back. Works without git (no commit check, no tag). `deploy.bat` in the repo root wraps it.
It fingerprints what it deployed (`<GearSwap>/gsx-deployed.json`); a file edited in the live folder since then shows as
`EDITED` and `--apply` refuses to overwrite it unless `--overwrite-live`.

## char.py, migrate.py

- `char.py list | new <Name> --from <Char> [--jobs ..] | rename <Old> <New> | alt <Name>`: characters in `src/chars`
  and the alts in `characters.txt`. Wrapped by `newchar.bat`, `renamechar.bat`, `altchar.bat`.
- `migrate.py [--apply | --check]`: runs `migrations/mNNN_*.py` over every character's files. See the root README.
- `win/findpy.bat`: finds Python for the .bat files, or says how to install it.
- Tests: `test_deploy.py`, `test_tools.py` (throwaway copies, never the real folders). All run by `check.sh`.

## port/

- `port_gear.py`: the December 2026 port of gear files to Selindrile HEAD conventions. See `docs/port-2026-12.md`.
- `modes_2026.py`: Normal/DT/Acc restructure and Fodder removal. See `docs/phases-0-2.md`.
