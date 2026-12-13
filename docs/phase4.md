# Phase 4: WAR layers, BRD Miracle Cheer

## WAR
F9 still cycles Normal / DT / Acc. Three layers go on top:

| Layer | How | Gear (empty until you fill it) |
| --- | --- | --- |
| Subtle Blow | Alt+F11 cycles Extra Melee Mode: None / SubtleBlow | `sets.SubtleBlow` |
| Crit Aftermath | on by default; `gs c toggle CritAM`. Layered while any Aftermath is up | `sets.CritAM` |
| Dual Wield | automatic: Sel switches to the DW engaged sets when you dual wield (WAR/NIN, WAR/DNC) | `sets.engaged.DW`, `.DW.Acc`, `.DW.DT` |

The empty sets were added to all three WAR gear files by migration `m002_war_layers`.

## BRD: Miracle Cheer
Silmaril sings; GearSwap only picks the instrument and gear.

| Song | Instrument |
| --- | --- |
| Honor March | `info.MarchInstrument` (Marsyas) if you own it; otherwise the song set's instrument (Domitius has no Marsyas) |
| Dummy songs (`info.DummySongs`: Army's Paeon I-IV, Knight's Minne I-II, Fowl Aubade, Herb Pastoral, Shining Fantasia, Scop's Operetta) | `info.ExtraSongInstrument` (Blurred Harp +1) |
| Buff songs with CheerMode On or Lock (or Pianissimo with Pianissimode) | Miracle Cheer, plus `sets.midcast.SongEffect.Cheer` |
| Debuffs, Dummy / FullLength modes | unchanged (your song sets, Ctrl+`) |

- `gs c cycle CheerMode`: Off, On (the next buff song only), Lock (every buff song). Replaces the old Cheer and
  CheerLock entries of Extra Songs Mode. Saved per character.
- A missing instrument is reported once, then the song set's own instrument is used.
- `gs c cheer` lists Miracle Cheer songs and their time left; one line warns a minute before they wear off.
  Duration is `info.CheerDuration` (900 s, BG Wiki's fixed 15 minutes). The October 2026 update reworded Miracle
  Cheer to "+15 min" with no tests posted yet: once you've seen a real duration in game, set it in the BRD gear
  file (`info.CheerDuration = <seconds>`). Reading it from the buff packet (0x063) is not built: it needs
  in-game packet checks.

## COR Quick Draw
Already done: Quick Draw Mode (Normal / Damage / Proc) on Win+` picks the Quick Draw set; nothing uses Fodder.
