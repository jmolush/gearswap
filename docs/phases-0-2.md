# Phases 0–2: what was built and how to try it

Nothing here is deployed yet. To deploy: `python3 tools/deploy.py "E:/_CLAUDE/FFXI/Windower/addons/GearSwap"`
(dry run), then add `--apply` (backs up every replaced file, tags the repo, deletes nothing).

## Phase 0 — foundation
- **Simulator with a virtual clock** (`tools/sim/`): boots every character × job through Selindrile's real
  loader, runs scenario tests that fire game events and move time forward.
- **23 scenario tests** (`tests/`), run with `tools/sim/test.sh`. All pass.
- **Regression check** (`tools/sim/compare.py`): proves gear sets are unchanged between two versions.
- **Deploy script** (`tools/deploy.py`): dry-run default, backup + restore, deploy tags.

## Phase 1 — hotfixes
| Job | Problem | Fix |
| --- | --- | --- |
| SCH | `gs c elemental endskillchain` crashed (undefined variables) | Checks and casts the element's helix |
| SCH | Double-pressing a chain key stacked two timelines | One chain at a time; second press refused |
| SCH | Closer fired after the target died, changed, or you were silenced | Every step re-checks target, status and stratagems; the chain stops with a chat message |
| SCH | No way to cancel | `gs c sc stop`; zoning also cancels |
| COR | AM3 ranged group never applied (`equipment.Ranged`) | Fixed to `equipment.range` |
| COR | `gs c elemental quickdraw` crash (`.Value`) | Fixed (upstream also routes this through the shared library now) |
| WAR | Warrior's Charge sets never equipped; Mighty Strikes acc set name mismatch | Both fixed |

## Phase 2 — core runtime (`src/libs/Eis-Core.lua`, loaded from User-Globals)
| Piece | What it does | How you use it |
| --- | --- | --- |
| PrimaryMode | One key cycles **Normal → DT → Acc** on every job except PLD/RUN | **F9** (PLD/RUN keep F9 on OffenseMode) |
| DT mapping | Uses the job's own DT-type hybrid (DT, PDT, DTLite, MDT); WAR/DRK/mages fall back to your physical defense set | automatic |
| Mode cleanup | Fodder, SomeAcc, FullAcc removed from every job's mode lists except PLD/RUN; 109 Fodder sets deleted (THF/SAM sets that built on them keep identical items) | — |
| DRG | HybridMode gains PDT so your `.PDT` engaged sets are reachable | via F9 → DT |
| COR Quick Draw | QuickDrawMode Normal / Damage / Proc replaces the Fodder casting mode | **Win+`** |
| PDL layer | Off / On / Auto. Auto = any two of: 4+ songs, 2+ rolls, Geomancer (Geomancer detection lands in Phase 5). 5-second hold before turning off. DT slots always win. Sets: `sets.engaged.PDL`, `sets.engaged.Acc.PDL`, `sets.precast.WS['Name'].PDL`, `sets.precast.WS.PDL`, `sets.midcast.RA.PDL` | **Ctrl+Alt+F9**, `gs c pdl` for status |
| Saved modes | Your modes are saved per character + job and restored on load | automatic; `gs c settings reset` to forget |
| Equip trace | Records which function equipped what for each action | `gs c why`, `gs c trace` |
| Event bus | Turns game packets into events (cast done, interrupted, skillchain landed, monster TP move, ranged hit count) | used by Phase 3+ |
| Sequencer | Multi-step actions where each step waits for the game to confirm the last | used by Phase 3+; `gs c seq stop` |

Saved modes live in `Windower/addons/GearSwap/data/<Character>/settings/<job>.lua` (not in the repo).

## Try in game (after deploying)
1. Load SCH on a training dummy: `gs c elemental skillchain1`, press it twice (second should be refused), retarget mid-chain (should stop), `gs c sc stop`.
2. F9 on WAR/COR/SCH cycles Normal → DT → Acc; check the HUD and `gs c why` after a weaponskill.
3. COR: Win+` to Damage, fire a Quick Draw, `gs c why` should show `CorsairShot.Damage`.
4. Change a few modes, `//gs reload`: they should come back.
5. PDL: Ctrl+Alt+F9 to On, weaponskill, `gs c why`. It only changes gear once you add `.PDL` sets.

## Open items for you
- No `.PDL` sets exist yet in your gear files; PDL does nothing until you add some.
- SomeAcc/FullAcc set definitions are still in the files (unreachable). Say the word and they go.
- F9 changed meaning on non-tank jobs (was OffenseMode). Ctrl+F9 still cycles HybridMode directly.

## Follow-up, 2026-12-11 evening (your decisions)
- **F9 everywhere** (except PLD/RUN): Normal = your full-send base set, DT = `sets.engaged.DT` override,
  Acc = `sets.engaged.Acc` override **plus** enfeebling accuracy (`.Acc` on enfeebling midcast sets, falling back
  to `.Resistant`; never on damage spells).
- **Consistent DT naming**: BST, DNC, DRG, MNK, SAM, SCH engaged `.PDT` sets renamed `.DT` (37 sets, identical items).
  `sets.defense.PDT` untouched. Extra hybrids (DTLite, MDT, Pet, ...) stay reachable on Ctrl+F9.
- **Every job now has DT and Acc**: missing `sets.engaged.DT` / `.Acc` added as copies of your base set (behave like
  Normal until you fill them); empty `.Acc` overrides added to every enfeebling family you use.
- **SomeAcc / FullAcc sets deleted** (476 across all files; references inlined, dependent sets unchanged).
- **RDM** `^q` / `!q` binds removed. **GEO** keeps the forced Idris swap (UnlockGeomancy Always).
- **Regelinda + Domitius BST and SMN**: template gear wiped to empty sets.

## Decisions, 2026-12-12 (SCH Phase 3 scope)
- Dropped: the Helix / Nuke burst option. The user manages when to burst with a helix; Silmaril does the bursting.
- Keep: a non-helix skillchain closer option, with every chain mapped, cycled with a shortcut like ElementalMode.
- Later, after everything else: a SCH Sortie UI panel (design it once all changes are in).
- Party call-outs stay on for now.
- On failure, stop quietly (no party message; one line in the user's own chat only).
- COR / RNG: F7 cycles weapon sets (chosen per weapon skill; *Acc sets such as EarpAcc are high-accuracy).
  Ranged accuracy is Win+F9 (RangedMode); the user wants an easier toggle.
