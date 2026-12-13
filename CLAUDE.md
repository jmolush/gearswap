# GearSwap rebuild: project notes

**GearSwapX (GSX)**: a full fork of Selindrile's GearSwap framework (Windower 4, FFXI) for three characters on Bahamut:
**Eisenzahn** (main; plays SCH and COR in Sortie, runs all 8 bosses + Aminon), **Regelinda** (second, close
but less geared), **Domitius** (BRD and basic jobs). Upstream compatibility is not a goal.
Alts **Alacrious, Guinanlore, Santaria** (`tools/characters.txt`) have no gear: every job loads with empty sets
(`core.blank` in GSX-Core). User-facing guide to characters, scripts and tools: `README.md`.

## Layout
- `src/libs/` → `Windower/addons/GearSwap/libs/` (Sel-* framework, plus our core: `GSX-Core.lua` runtime,
  `GSX-Modes.lua` and `GSX-Ranged.lua` feature modules it includes)
- `addons/<Name>/` → `Windower/addons/<Name>/` (ClaudeBridge), deployed by the same script
- `src/jobs/` → `GearSwap/data/` (job logic: `SCH.lua`, `COR.lua`, ...)
- `src/chars/<Char>/` → `GearSwap/data/<Char>/` (gear files `<Char>_<Job>_Gear.lua`, globals, items)
- `src/chars/User/User-Globals.lua` loads `GSX-Core.lua`
- `archive/` old exports, never deployed. `docs/` write-ups. `tests/` simulator scenarios,
  `tests/snapshots/` committed gear/bind/mode snapshots of all 66 character × job files.
- Repo root: `deploy.bat`, `newchar.bat`, `renamechar.bat`, `altchar.bat` (Windows; need Python, git optional).
  Tools: `tools/char.py`, `tools/migrate.py` + `tools/migrations/`, `tools/deploy.py`.

## Rules
- **Silmaril owns combat and movement automation** (singing, rolling, bursting, following, pathing). Don't rebuild
  those. Everything else (auction house via Bidder, other addons) is fair game through ClaudeBridge, with guardrails
  and exactly formatted commands per extension.
- **BG Wiki (bg-wiki.com) is the primary reference** for formulas and mechanics.
- **F9 = Normal / DT / Acc** on every job except PLD and RUN (they keep OffenseMode on F9).
  Normal = low-DT full send; DT = engaged DT override; Acc = high-acc engaged + enfeebling `.Acc` (never nukes).
- No Fodder, no SomeAcc/FullAcc tiers. Engaged DT sets are named `.DT`.
- Every delayed Lua callback goes through `core.schedule` (cancelled on unload: a stray callback can close the client).
- SCH chains never send two chat inputs in the same frame (`sc_step` spacing).
- **Never deploy to the live Windower folder without the user saying so.** Treat the user's PC as view-only unless asked.
- The simulator's string.format is Windower-strict (nil in %s errors). Keep it that way.
- Sel's `extra_user_*` hooks and `user_self_command` are defined only in `GSX-Core.lua`; features register on
  the bus (`core.on`, `core.filter`, `core.command`, `core.settings.track`). Lint enforces it.
- **Shared code never names a character** (src/libs, src/jobs, User-Globals, addons). Lint enforces it;
  `lint: names ok` on a line for a non-dependency (pet name, author credit).
- Anything a module reads from gear files is declared with `core.gear_input{...}` (contract; check fails on a
  missing required input). A change to what gear files must contain is a migration in `tools/migrations/`,
  never a one-off script.
- Before every commit: `tools/check.sh` must print ALL CHECKS PASSED (lint, migrations, scenario tests incl.
  blank alt on all 22 jobs, bridge, deploy and tool tests, all 66 files load, snapshots, contract, item names). Intended gear/bind/mode changes: `tools/check.sh --update`
  and review the snapshot diff.

## Setup on a new machine
```
git clone https://github.com/jmolush/gearswap && cd gearswap
tools/setup.sh                       # needs git, python3, luajit
source .sim-env/env.sh && tools/sim/test.sh
```
Deploy (Windows, from the repo): `deploy.bat`, or `python tools/deploy.py <path to Windower/addons/GearSwap>` (dry run),
then `--apply --prune` (backs up replaced and retired files to `.deploy-backups/`, tags `deploy-<time>`), `--restore <zip>` to undo.
In game: `//gs reload` after deploying.

## Core features
- GSX-Core: event bus + filters, timers, settings saved per character/job, sequencer, `gs c why` / `gs c trace`,
  command registry (`gs c core` lists commands), gear-file contract (`gs c contract`), blank sets for alts. Review and layer status: `docs/review-2026-12-13.md`.
- GSX-Modes: PrimaryMode (F9), enfeebling Acc overrides, PDL toggle (Ctrl+Alt+F9: Off/On/Auto; Auto = 2 of 4+ songs,
  2+ rolls, Geomancer support: Fury + Frailty from Indi holders or Geo-Frailty luopans), haste/DW tiers (`gs c haste`).
- GSX-Ranged: ranged engine (COR/RNG): `sets.midcast.RA.Aftermath[gun].Lv1-3`, shot tracking (`gs c shots`),
  layer order base → PDL → aftermath → Triple/Double Shot, True Shot, Barrage. See `docs/cor-ranged.md`.
- Ammo restock (COR/RNG): AmmoMode on Ctrl+F7 (COR: Auto/Chrono/Living/Both/Off; RNG: Auto/Off). Auto = gear.RAbullet
  + gear.MAbullet on Death Penalty/Armageddon, or `ammo_plan[<weapon set>]` in the gear file. RNG Auto = what the
  equipped weapon shoots (`DefaultAmmo['<weapon>']` wins over `DefaultAmmo['<type>']`: Fail-Not → Chrono Arrow,
  Gastraphetes → Quelling Bolt). Source: gun in hand,
  else its pouch (user owns every pouch); never swaps guns; out of combat; threshold 98. `gs c ammo [now]`.

## Status (2026-12-13)
Done: port to Selindrile HEAD, Phases 0-2, F9 model, SCH crash fixes, COR/RNG ranged engine, item-name fixes,
GSX rename + multi-character tooling (alts load blank, contract, migrations, char.py, deploy.bat),
Phase 3 SCH (`docs/sch-phase3.md`), ClaudeBridge 1.1 (registry, contract tests, AH loop), Phase 4 WAR/BRD
(`docs/phase4.md`), Phase 5 Geomancer PDL + haste/DW tiers (`docs/phase5.md`), Phase 6 resolver trail +
ranged lookup (`docs/phase6.md`).
Live on creationist (main PC): deploy `deploy-20261212-170145` = commit `2a7b2dd` (has the COR display error fixed in `933c427`; redeploy needed).
Live on alacrious (multibox/test machine): deploy `deploy-20261213-234924` = commit `03e8902` (everything above,
Phases 3-6, ClaudeBridge 1.1.0, the /warp use-item fix and the gs c why path fix). In game after it: `//gs reload` on each character and
`//lua reload ClaudeBridge`. The user edits gear files in the live folder too (2026-12-13: Domitius
BRD idle neck/back, carried into the repo after a deploy overwrote it; then Eisenzahn COR idle back and Domitius BRD
Linos augments, carried in as `0405c72`). Deploys fingerprint what they put live (`gsx-deployed.json`, on alacrious at
`03e8902`, live = repo) and refuse to overwrite live edits; carry such edits into the repo first
(stage the live file, copy it over the repo file, check --update, commit).
alacrious clone: `C:\Users\jmolu\OneDrive\Desktop\_CLAUDE\gearswap`; Windower: `C:\Program Files (x86)\Windower`.

## Next
- **Test** SCH Phase 3 in Sortie on Eisenzahn (deployed 2026-12-13).
- **/warp on Domitius (WAR):** Sel's Warp Ring fallback errored every tick at Sel-Utility.lua:1731 (ring's timer
  unreadable; the ring is in the wardrobe). Fixed to print one line with the reason and stop; next `/warp` shows which.
- **Gear files to pure data (Phase 6, waiting for the user's go):** move the key binds (645 lines, identical on
  all three characters for every job) into the job files as migration `m003_binds_to_jobs.py`; gear files keep
  sets, macro book and lockstyle. Rewrites every gear file, so ask first and carry live edits in before.
- **SCH Sortie UI panel:** basic panel built (`gs c toggle SCPanel`); final design after testing.
- **Phase 4 leftovers:** BRD Cheer duration from packet 0x063, per-song HUD timers.
- **ClaudeBridge (built, 1.1):** allowlisted in-game command bridge on alacrious via a file mailbox, command registry
  (`addons/ClaudeBridge/registry.json`), contract tests that run each addon's real code (`tools/bridge/test_contracts.sh`),
  AH order loop via Bidder (`//cb ah on`, `python3 tools/ingame.py ah ... --confirm`). Spec: `docs/claude-bridge.md`.
  Addon/plugin inventory: `docs/windower-addons.md`. Always ask when a request is ambiguous. Beastmen's Seal is
  Exclusive (not on AH).
- **Phase 7 (parked):** procedurally generated gear sets.

## Open questions for the user
1. ~~Non-helix closer key~~ decided: **Ctrl+Alt+H** (checked free in all GearSwap files, Windower scripts and addons on alacrious).
2. ~~Ranged accuracy~~ decided: **Shift+F9** (RangedMode) on every job; Win+F9 unbound (BLM keeps it for DeathMode).
3. ~~Shift+F7~~ decided and built: **Shift+F7** steps back through weapon sets (`gs c cycleback Weapons`), every job.
4. ~~COR Win+Pause~~ decided: `roller roll` bind removed; Win+Pause is Auto buff mode again.
5. The user's full shortcut list: deferred by the user (easy add later).
6. ~~Windower profile~~ answered: alacrious launches the **720** profile (1080 also used). `send` and `Silmaril`
   added to `scripts/init.txt` (run by the 720, 1080 and test profiles); backup `init.txt.bak-20261213-0356`.
   `lua load Bidder` (the addon, not the old Bidder.dll plugin) added 2026-12-13; backup `init.txt.bak-20261213-1818`.
7. ClaudeBridge tier C: v1 blocks it until the user runs `//cb automation on` in game; confirm that's what they want.
