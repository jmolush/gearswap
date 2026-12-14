# GearSwapX (GSX)

A full fork and refactor of Selindrile's GearSwap framework (Windower 4, FFXI, Bahamut). Upstream compatibility
is not a goal; this repo is the source of truth. `GSX-*` files are our own modules; `Sel-*` files are
Selindrile's framework, edited where needed.

Plan, feature research and roadmap: the "GearSwap rebuild" Claude Doc. Project notes for Claude: `CLAUDE.md`.

## Characters

| Character | Gear | What loads |
| --- | --- | --- |
| Eisenzahn | `src/chars/Eisenzahn/` (22 jobs) | Full gear sets |
| Regelinda | `src/chars/Regelinda/` (22 jobs) | Full gear sets |
| Domitius | `src/chars/Domitius/` (22 jobs) | Full gear sets |
| Alacrious, Guinanlore, Santaria | none (alts, listed in `tools/characters.txt`) | Every job loads with empty sets |

An alt (any character with no gear file for the job it's on) loads without errors and swaps nothing. GearSwap
prints one gray line on load: `[core] no gear file for <Name> <JOB>: empty sets, nothing will swap`. Keybinds,
modes and the F9 toggle still work. Nothing has to be put in an alt's folder.

## How a change reaches every character

| What changed | Where it lives | How it reaches every character |
| --- | --- | --- |
| Core, modules, job logic, ClaudeBridge | `src/libs`, `src/jobs`, `src/chars/User`, `addons/` | One copy per PC. One deploy updates every character on that PC. |
| A character's gear | `src/chars/<Name>/` | Only that character. Deploy as usual. |
| Key binds | `job_binds()` in `src/jobs/<JOB>.lua` | Every character on that job. To change a key for one character, bind it in that character's gear file (`character_user_job_setup`): it runs after `job_binds`, so it wins. A job's keys are unbound when you change jobs. |
| The structure every gear file must follow | `tools/migrations/` | A migration rewrites every character's files the same way (`tools/migrate.py --apply`); the check fails until all are done. |
| What a module reads from gear files | `core.gear_input{...}` beside the code | The check fails if a geared character lacks a required one. In game: `gs c contract`. |
| A new or renamed character | `tools/char.py` | `newchar.bat` / `renamechar.bat` / `altchar.bat` |

Shared code never names a character: `tools/check.sh` fails if one appears in `src/libs`, `src/jobs`,
`User-Globals` or `addons/`. The character is read at runtime (`player.name`), only to find its gear folder and
its saved modes (`data/<Name>/settings/<job>.lua`).

## Windows scripts (repo root)

Double-click, or run from a Command Prompt in the repo folder.

| Script | What it does |
| --- | --- |
| `deploy.bat` | Pulls from GitHub (if git is installed), shows every file that would change, asks, then deploys all characters, backing up what it replaces. Removes retired files (backed up first). |
| `newchar.bat` | New character from an existing one: copies its gear files under the new name. `newchar.bat <Name> <From> [COR,SCH]`, or run it and answer the prompts. |
| `renamechar.bat` | Renames a character's folder, files and any mention inside them. `renamechar.bat <Old> <New>`. |
| `altchar.bat` | Records an alt (no gear). `altchar.bat <Name>`. |

They need **Python 3** on the PC. If it's missing, the script says so and how to install it:
`winget install -e --id Python.Python.3.12`. **git** is optional (without it, `deploy.bat` deploys the folder as
it is, without pulling or tagging): `winget install -e --id Git.Git`.

`deploy.bat` finds this PC's GearSwap folder (`C:\Program Files (x86)\Windower\addons\GearSwap` on alacrious,
`E:\_CLAUDE\FFXI\Windower\addons\GearSwap` on creationist), or asks for it, and remembers it in
`deploy-target.txt` (not committed; delete it to choose again). If Windows refuses to write into Program Files,
right-click `deploy.bat` and choose Run as administrator. After a deploy: `//gs reload` on each character.
To undo one: `python tools\deploy.py "<GearSwap folder>" --restore .deploy-backups\<time>.zip`.

**Edits made in the live folder are protected.** Each deploy records a fingerprint of every file it put there
(`gsx-deployed.json` in the GearSwap folder). If you tweak a gear file in place between deploys, the next deploy
lists it as `EDITED` and refuses to overwrite it until the edit is in the repo (ask Claude to carry it over), or
you pass `--overwrite-live` (it's backed up first).

The character scripts only change the repo. After one, check, commit and deploy (each prints the steps), or
ask Claude to pick it up.

## Command-line tools

```
python tools/char.py list                                   characters, their jobs, alts
python tools/char.py new <Name> --from <Char> [--jobs COR,SCH]
python tools/char.py rename <Old> <New>
python tools/char.py alt <Name>

python tools/migrate.py [--apply | --check] [--chars A,B]   structure changes to every character's files
python tools/deploy.py <GearSwap folder> [--apply [--prune]] [--restore <zip>]
tools/check.sh [--update]                                    every gate a commit must pass (needs tools/setup.sh)
```

`tools/check.sh` runs: lint, migrations, the scenario tests (including every job on a blank alt), ClaudeBridge,
deploy and tool tests, every character x job loading, gear/bind/mode snapshots, the gear-file contract and
item names. It must print ALL CHECKS PASSED before a commit. `--update` accepts intended snapshot changes
(review the diff). More on the simulator: `tools/README.md`.

### Writing a migration

When a feature changes what gear files must contain, add `tools/migrations/mNNN_<what>.py`:

```python
"""One line on what changes and why."""
FILES = '*_Cor_Gear.lua'          # which files under src/chars/<Name>/ it looks at

def migrate(text, path):          # return the new text, or the same text if there's nothing to do
    if 'sets.midcast.RA.Aftermath' in text:
        return text
    return text.replace('function init_gear_sets()', 'function init_gear_sets()\n\tsets.midcast.RA.Aftermath = {}', 1)
```

It must be idempotent (running it on its own output changes nothing; `tools/test_tools.py` checks this on every
character file). Run `python tools/migrate.py` (dry run), then `--apply`, then `tools/check.sh`.
`m001_gsx_names` is the first one: character files that still point at the old `Eis-*` names are fixed.

### The gear-file contract

Modules declare what they read from gear files with `core.gear_input{jobs, path, level, use, missing}`, next to
the code that reads it. `gs c contract` in game lists them for the current job, and whether your gear file
has each. Current inputs:

| Job | Input | Level | Without it |
| --- | --- | --- | --- |
| COR | `gear.RAbullet` | required | AmmoMode Auto stocks nothing |
| COR | `gear.MAbullet` | required | magic WS bullet not stocked |
| RNG | `DefaultAmmo` | required | AmmoMode Auto stocks nothing |
| COR | `ammo_plan` | optional | Auto uses gear.RAbullet / gear.MAbullet |
| COR, RNG | `sets.midcast.RA.Aftermath` | optional | no aftermath layer |
| COR, RNG | `sets.midcast.RA.PDL` | optional | no ranged PDL layer |
| all | `sets.engaged.PDL`, `sets.precast.WS.PDL` | optional | no melee / WS PDL layer |

## Layout

| Repo path | Deploys to (Windower) | What it is |
| --- | --- | --- |
| `src/libs/` | `addons/GearSwap/libs/` | `GSX-Core.lua` (runtime), `GSX-Modes.lua`, `GSX-Ranged.lua`, and Selindrile's `Sel-*` libraries |
| `src/jobs/` | `addons/GearSwap/data/` | Job logic (COR.lua, SCH.lua, ...) |
| `src/chars/<Name>/` | `addons/GearSwap/data/<Name>/` | One character's gear, globals, items |
| `src/chars/User/` | `addons/GearSwap/data/User/` | `User-Globals.lua`, loaded for every character (it loads GSX-Core) |
| `addons/ClaudeBridge/` | `addons/ClaudeBridge/` | In-game command bridge for Claude (docs/claude-bridge.md) |
| `tools/`, `tests/`, `docs/`, `archive/` | never deployed | Tools, simulator scenarios and snapshots, write-ups, old exports |

## Rules

- The live Windower folder is changed only by the deploy script, never by hand. Every deploy is backed up and
  tagged `deploy-<time>` (and logged in `.deploy-backups/deploy-log.txt`), so rolling back is one command.
- Bug fixes start as a failing simulator test; features ship with a scenario.
- Shared code never names a character. Anything per-character goes in that character's folder.

## History anchors

- `baseline-live`: what ran in game on 2026-12-11 (Selindrile commit 45ea38f, 2025-02-10, plus the gear files).
- `upstream-2026-12-06`: libraries and job files updated to Selindrile HEAD (919ed7d, 2026-12-06).
- `deploy-*`: one tag per deploy.

## GitHub

Remote: https://github.com/jmolush/gearswap (main). Claude commits and pushes from its cloud workspace; the PCs
pull (`deploy.bat` does it when git is installed).
