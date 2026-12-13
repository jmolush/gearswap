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
across other jobs, then Carmine Cuisses +1 (PLD, COR), Malignance Tabard (RDM), Bub./Bur. Carrion Broth (BST),
Plat. Mog. Belt (SCH). The check now finds 0 problems.

## RNG aftermath (BG Wiki)
| Weapon | Type | WS | Aftermath |
|---|---|---|---|
| Gastraphetes | Mythic | Trueflight | Lv.1 R.Acc+ (1.5 min), Lv.2 R.Atk+ (2 min), Lv.3 occasionally double/triple damage (3 min) |
| Annihilator | Relic | Coronach | Ranged Attack+10%, Enmity-25; lasts floor(0.06 x TP) s |
| Yoichinoyumi | Relic | Namas Arrow | Ranged Accuracy+30, Snapshot+5; lasts floor(0.06 x TP) s |
| Gandiva | Empyrean | Jishnu's Radiance | triple damage chance 30/40/50%, 60/120/180 s |

RNG's old aftermath group only switched to `.AM` Double Shot sets, which no gear file defined, so it never changed gear.
RNG now uses the same `sets.midcast.RA.Aftermath[gun]` tables; `.AM` Double Shot variants still work.

## Ammo restock (AmmoMode, Ctrl+F7)
| Mode | Keeps stocked (threshold 98) |
|---|---|
| Auto | `gear.RAbullet`, plus `gear.MAbullet` on Death Penalty / Armageddon (Leaden Salute, Wildfire); or `ammo_plan[<weapon set>]` |
| Chrono / Living / Both | those bullets, whatever gun is equipped |
| Off | nothing |

Source order: the gun in hand if it makes that bullet (Death Penalty: Living, Fomalhaut: Chrono, Armageddon: Devastating),
else the bullet's pouch. It never swaps guns (that costs TP). Out of combat only; `gs c ammo now` ignores combat.
`gs c ammo` shows counts and the next source. Optional per-set override in a gear file:
`ammo_plan = { Earp = {'Chrono Bullet'}, DeathPenalty = {'Living Bullet', 'Chrono Bullet'} }`

### RNG
AmmoMode on RNG is Auto / Off. Auto keeps stocked what the equipped weapon shoots: `DefaultAmmo['<weapon name>']`
wins over `DefaultAmmo['<weapon type>']`. Fail-Not has its own entry (Chrono Arrow, restocked from Fail-Not or the
Chrono Quiver); Gastraphetes uses the crossbow default (Quelling Bolt, from Gastraphetes or the Quelling B. Quiver).
