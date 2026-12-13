# SCH Phase 3: skillchains for Sortie

Your chain keys (`gs c elemental skillchain1`, `skillchain2`, `wsskillchain`, `endskillchain`, the 3-6 step
chains) work as before. Three things change what they cast:

| Setting | Key / command | What it does |
| --- | --- | --- |
| Closer | **Ctrl+Alt+H** (`gs c cycle SCCloser`) | **Helix**: your usual chains. **Non-helix**: chains close with a tier I spell (shorter magic burst window, no helix damage over time). |
| Sortie bosses | `gs c toggle SCBoss` (on by default) | On a Sortie boss, picks the element and spells the boss needs (table below). Off: the boss is just a mob. |
| Panel | `gs c toggle SCPanel` | Draggable box: closer, element, stratagems, the boss's rules, and the level 1 and 2 chains you'd get right now. |

Modes are saved per character and job. Every choice comes from BG Wiki: the skillchain chart (Category:Skillchain
and each property's page), Immanence pairs (Community Scholar Guide), and each boss's page.

## Non-helix chains

| Element | Level 1 | Level 2 |
| --- | --- | --- |
| Fire | Stone > Fire (Liquefaction) | Fire > Thunder (Fusion) |
| Wind | Stone > Aero (Detonation) | Blizzard > Water (Fragmentation) |
| Lightning | Water > Thunder (Impaction) | Blizzard > Water (Fragmentation) |
| Earth | Fire > Stone (Scission) | none: uses level 1 Scission |
| Ice | Water > Blizzard (Induration) | Luminohelix > Stone (Distortion) |
| Water | Stone > Water (Reverberation) | Luminohelix > Stone (Distortion) |
| Light | none: uses Fusion (Fire > Thunder) | Fire > Thunder (Fusion) |
| Dark | none (only Noctohelix makes Compression) | none |

`endskillchain` and `wsskillchain` close with the tier I spell instead of the helix (Pyrohelix becomes Fire);
Light and Dark have no tier I spell, so they say so and cast nothing.

## Sortie bosses

| Boss | Use | Never | Notes |
| --- | --- | --- | --- |
| Ghatjot (A), Dhartok (E) | Earth | Water | Absorbs Water, so no Reverberation, Distortion or Darkness and no Water spell in a chain. |
| Leshonn (B), Gartell (F) | Thunder hands: Earth. Wind hands: Ice | any helix | Zap copies debuffs to the party, so helixes are never used (closer forced to non-helix). Hands follow its TP moves (Undulating Shockwave swaps to Wind, Shrieking Gale to Thunder); set them yourself with `gs c boss hand thunder` or `wind`. |
| Skomora (C), Triboulex (G) | Light | Dark | Absorbs Dark, so Light comes from Fusion (Transfixion needs Noctohelix). Triboulex has no resistance table on BG Wiki: assumed like Skomora. |
| Degei (D), Aita (H) | the counter of its last TP move | that move's element | Flaming Kick > Water, Flashflood > Lightning, Icy Grasp > Fire, Eroding Flesh > Wind, Fulminous Smash > Earth. It heals from its own element. |
| Aminon | the counter of its last TP move | that move's element | Demonfire > Water, Torrential Pain > Lightning, Frozen Blood > Fire, Ensepulcher > Wind, Ceaseless Surge > Earth, Blast of Reticence > Ice. Its own element heals it and can set off Bane of Tartarus. |

When a counter boss uses a TP move while it's your target, ElementalMode follows the counter and one line says why.
A chain that would break a boss's rule picks another pair that bursts the same element, then the other level,
and otherwise stops with the reason. `gs c boss` shows the rules for your target.

## Failure and safety

- One chain at a time; `gs c sc stop` cancels; zoning, a new target, the target dying, being silenced or out of
  stratagems stop it (Phase 1).
- New: if your own cast is interrupted, the chain stops (no Immanence, no closer).
- Fixed: a weapon skill chain you couldn't do (weapon skill not available, closer on recast) left the chain
  locked until reload.
- Party call-outs are unchanged (`gs c toggle SCCallouts`).

## Test in game

1. Training dummy, Dark Arts on: Ctrl+Alt+H to Non-helix, then your skillchain1 / skillchain2 keys for a few
   elements (Fire: Stone > Fire). Ctrl+Alt+H back to Helix: your usual chains.
2. `gs c toggle SCPanel`: the panel shows the chains you'd get; drag it where you want it.
3. In Sortie: target each boss and run `gs c boss`; watch ElementalMode follow Degei, Aita and Aminon after
   their TP moves; on Leshonn and Gartell no helix is ever cast.
