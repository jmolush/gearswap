# Phase 5: Geomancer support for PDL, haste and Dual Wield tiers

## PDL Auto: Geomancer support
PDL Auto turns on when two of three are true: 4+ songs, 2+ rolls, Geomancer support. Geomancer support now means
**Fury on you** (Attack Boost) **and Frailty on your target**, found automatically:

1. **Indi-Frailty**: the party buff packet (0x076) shows Colure Active on the player holding an Indi; the
   Indi-Frailty cast (or Entrust onto someone) says which Indi it is; that player must be within 6 yalms of your
   target (BG Wiki, Geomancy: base radius 6 yalms). Your own Indi: your Colure Active buff.
2. **Geo-Frailty**: the GEO's luopan (its pet) must be alive and within 6 yalms of your target.

`gs c pdl` shows songs, rolls and Geomancer yes/no. Widened Compass doubles the radius; set `core.geo.range = 12`
in your globals if your GEO uses it. Bolster and Blaze of Glory need nothing: they only make the effect stronger.

## Haste and Dual Wield tiers (all jobs that dual wield)
`gs c haste` shows the magic haste on you, the Dual Wield your gear must still supply to reach the 80% delay cap,
and the tier set in use. While you dual wield, `sets.engaged.DW.DW<n>` is layered over your engaged set, where
DW<n> is the smallest of DW0, DW11, DW21, DW31, DW41, DW51, DW61 that covers what gear must supply. Define only
the tiers you want; a missing tier changes nothing.

How it's worked out (BG Wiki, Attack Speed and Dual Wield):
- Magic haste from your buffs, capped at 448/1024. The Haste buff can't tell Haste (150) from Haste II (307) or
  which marches you have, so the spells that land on you are remembered (no spell seen: Haste II assumed).
  Marches use their no-instrument values (Honor 126, Victory 163, Advancing 108): the safe side, never too little
  Dual Wield. Geo/Indi-Haste 295, Mighty Guard 153. Job ability haste: Haste Samba 51, Hasso 102.
- Gear haste assumed capped (256/1024). Change any value in your globals (`core.haste.values[...]`,
  `core.haste.gear`).
- Needed = (1 - 0.2 / (1 - total haste)) minus your Dual Wield trait: NIN, DNC, THF by level (BG Wiki tiers;
  DNC and THF +5% at 550 job points), the subjob at its level (/NIN 49: 25%, /DNC 49: 15%).
- Not layered over DT (F9), defense modes or PDL. The set refreshes by itself when the tier changes while engaged.
