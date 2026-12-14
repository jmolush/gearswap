# Phase 6: set resolver trail, ranged layer lookup

## gs c why: the decision, not just the equips
`gs c why` now explains the last action (spell, weapon skill, ranged attack, status change or `gs c update`):

```
[GSX] why, Leaden Salute:
  1. sets.precast.WS["Leaden Salute"]  body=..., head=..., ...      <- the set Sel picked (its path)
  2. - PDL on (2 rolls, Geomancer): sets.precast.WS.PDL
  3. sets.engaged.Acc  ...                                           <- aftercast back to the melee set
  4. - Dual Wield tier DW11 (magic haste 448/1024, gear must give 11% DW)
```

- The set Sel picked is shown by its path, the way you'd write it in a gear file (Sel's own breadcrumbs).
- Every GSX layer says whether it went on and why: PDL (and, in Auto, why it is off: songs, rolls,
  Geomancer against 2 of 3), Dual Wield tier (or why it was skipped: DT, defense mode, PDL), F9 Acc enfeebling
  overrides, aftermath, Double/Triple Shot with the exact branch used, True Shot, Velocity Shot, Barrage,
  Camouflage, WAR Crit Aftermath, Extra melee mode (Subtle Blow), BRD Miracle Cheer and song instrument.
- Anything else equipped is shown with the function and line that equipped it.
- The last 5 trails are kept: `gs c why 2` is the one before, and so on. `gs c trace` prints lines as they happen.
- `gs c update` now starts its own trail and clears Sel's set path first (Sel never cleared it on updates,
  so the path kept growing).

For code: `core.because(text)` records a decision; `core.use(set, reason)` equips a layer with its reason
(and skips a missing or empty set); `core.layer(name, base, keys, variant)` picks and equips.

## Ranged layer lookup (RNG Double Shot ladder)
RNG's 40-line Double Shot `if` ladder is now one call:
`core.layer('Double Shot', sets.buff['Double Shot'], {weapon set, ranged mode}, aftermath and 'AM')`.
`core.pick` walks the keys, steps into each one the gear file defines and skips the rest, then takes `.AM`
if that level has it: [weapon][mode], [weapon], [mode], base, the same order as before. A test checks it
against the old ladder for 108 combinations of gear-file shape, weapon, mode and aftermath. RNG Camouflage
and COR Triple Shot use the same lookup. Gear files need no change.

## Key binds: job files, not gear files
The key binds (214 per character, identical on Eisenzahn, Regelinda and Domitius for every job) moved out of
the gear files into `job_binds()` in each job file (migration `m003_binds_to_jobs.py`). Gear files now hold
modes, gear, macro book and lockstyle.

- `job_binds()` runs where the gear-file binds used to: after `job_setup`, before the gear file's
  `character_user_job_setup`, and before GSX's own binds (F9, Ctrl+Alt+F9 ...). Every character x job sends
  the same binds in the same order as before (checked on all 66 snapshots; only DRG and PUP's macro-book
  command now comes after the binds instead of before, which changes nothing).
- To change a key for one character, bind it in that character's gear file (`character_user_job_setup`): it
  runs after `job_binds`, so it wins. The migration only removes a gear-file bind that the job file has
  word for word, so a character-specific bind is never lost (also for a character added later from an
  older copy).
- New: a job's keys are unbound when the job unloads (job change, `//gs reload` rebinds them). Before, gear-file
  binds stayed live on the next job until something rebound the key.
- Alts now get the job's keys too (they had none, having no gear files).
- BLU used to bind Ctrl+Win+Alt+` twice (SkillchainMode, then MagicBurstMode); only MagicBurstMode ever
  worked. The user chose MagicBurstMode, so the SkillchainMode bind is gone (`gs c cycle SkillchainMode` still works).
