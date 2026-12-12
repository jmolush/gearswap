# gs-dev: GearSwap rebuild

A full fork and refactor of Selindrile's GearSwap job files for Eisenzahn, Regelinda and Domitius.
Upstream compatibility is not a goal; this repo is the source of truth.

Plan, feature-gap research and roadmap: https://claude.ai/artifact/2QYWWGKTckK1JMuJRdyfR1

## Layout

| Repo path | Deploys to (Windower) | What it is |
| --- | --- | --- |
| `src/libs/` | `addons/GearSwap/libs/` | Core libraries (Sel-*, Snaps RngHelper, organizer, closetCleaner) |
| `src/jobs/` | `addons/GearSwap/data/` | Job logic files (COR.lua, SCH.lua, WAR.lua, ...) |
| `src/chars/<Char>/` | `addons/GearSwap/data/<Char>/` | Per-character gear, globals, items |
| `src/chars/User/` | `addons/GearSwap/data/User/` | Settings shared by all characters |
| `archive/` | never deployed | Old exports, retired SCH variants, temp files |

## Rules

- The live `Windower/addons/GearSwap` folder is only changed by the deploy script (coming in Phase 0), never by hand.
- Every deploy is tagged, so rolling back is one command.
- Bug fixes start as a failing simulator test; features ship with a scenario.

## History anchors

- `baseline-live`: exact copy of what ran in game on 2026-12-11 (Selindrile commit 45ea38f, 2025-02-10, plus your gear files).
- `upstream-2026-12-06`: libraries and job files updated to Selindrile HEAD (919ed7d, 2026-12-06). Gear files are not yet verified against it; do not deploy until Phase 0 checks pass.

## Syncing with GitHub

Remote: https://github.com/jmolush/gearswap. Claude commits here, then pushes via a git bundle from its
workspace, so no GitHub credentials are stored on this PC. You can also use GitHub Desktop or plain git on this folder.
