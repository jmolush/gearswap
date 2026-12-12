# COR / RNG ranged engine (2026-12-12)

Built on Eisenzahn's COR, then carried to Regelinda and Domitius (COR) and all three RNG files.

## Layer order for a ranged attack
1. Sel base set: `sets.midcast.RA[gun][RangedMode]` (gun-specific base sets already work, e.g. `sets.midcast.RA.Armageddon`)
2. PDL: `sets.midcast.RA.PDL`, when PDL is on (Ctrl+Alt+F9)
3. Aftermath: `sets.midcast.RA.Aftermath[gun].Lv3` / `.Lv2` / `.Lv1`, else `sets.midcast.RA.Aftermath[gun]`
4. Job buff layers: Triple Shot (COR), Double Shot / Velocity Shot (RNG), True Shot, Barrage

An aftermath only counts while the gun that earned it is still equipped.

## Aftermath reference (BG Wiki)
| Gun | Type | WS | Aftermath |
|---|---|---|---|
| Death Penalty | Mythic | Leaden Salute | Lv.1 R.Acc+, Lv.2 R.Atk+, Lv.3 occasionally double (40%) or triple (20%) damage, 3 min |
| Armageddon | Empyrean | Wildfire | chance of triple damage: Lv.2 40%, Lv.3 50%, 3 min |
| Fomalhaut | Aeonic | Last Stand | skillchain / magic burst damage +3% to +10% by TP, 3 min |
| Earp | Prime | Terminus | (BG Wiki page could not be read) |

## Commands
- `gs c shots`: multi-shot counts per gun (Double / Triple / Quad Shot rates), plus current aftermath
- `gs c shots reset`, `gs c shots log` (chat message on each multi-shot)

## Gear check
`tools/sim/check_items.py <report_dir> <res_dir>` checks every item name against the game's item list.
GearSwap matches names exactly (case aside), so a typo silently skips the item.
Fixed: Chasseur's Gants +3, Hachirin-no-Obi, Chaac Belt (no slot), Null Shawl, Ilabrat Ring and 20 more
across other jobs. Still open (need the owner's call): Crimson Cuisses +1 (PLD), Malignance Tabard +2 (RDM),
B. Carrion Broth (BST), Moogle Belti (SCH).
