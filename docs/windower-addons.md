# Windower addons and plugins on alacrious (2026-12-12)

`C:\Program Files (x86)\Windower`. Startup = the `<autoload>` list in `settings.xml` (edited 2026-12-10);
"profile" = only in some `scripts/autoload/profile.*.txt` files. Official = in the Windower/Lua repo.
`?` = purpose read from the addon's own files or name, not confirmed.

## Chosen for ClaudeBridge first (2026-12-13)
Bidder, craft, Dimmer, findAll, pointwatch, checkparam.

## Which list actually loads
The user launches the **720** profile (sometimes 1080). Their `scripts/autoload/profile.*.txt` files were last
generated in May 2026 and differ from `settings.xml`; both end with `exec init.txt`. On 2026-12-12 `lua load send`
and `lua load Silmaril` were added to `scripts/init.txt` so those two load on 720 and 1080 (and test).
`lua load Bidder` (the addon) was added the same way on 2026-12-13.

## Loaded at startup (settings.xml)
| Addon | Source | What it does | Bridge / project notes |
|---|---|---|---|
| GearSwap | official | Gear swapping (this project) | Tier A target. Never run alongside GearSwap_2025 |
| Silmaril | 3rd party (Mirdain) | Multibox automation: follow, singing, rolls, bursting, Sortie | **Owns all automation.** UDP 127.0.0.1:2025 to its Windows app. Bridge: tier C only |
| shortcuts | official | Lets you type spells/abilities without `/ma "…" <t>` | Rewrites outgoing chat commands. Bridge uses console commands, so no clash |
| battlemod | official | Compacts and colors the battle log | Changes chat text: bridge chat capture must read its format |
| instaLS | official | Linkshell chat without the delay | Hooks outgoing text; harmless |
| rolltracker | official | Shows COR roll values, lucky/unlucky | Hooks outgoing text; useful for COR testing |
| Anchor | 3rd party | ? Stops knockback/position resets | No bridge impact |
| boxdestroyer | official | Solves treasure casket guesses | — |
| autojoin | official | Auto-accepts party invites | — |
| ConsoleBG | official | Console background | — |
| Debuffed | official | Shows debuffs on your target | Useful for enfeebling Acc testing |
| Dimmer | official | Dimensional Ring teleports | Uses IPC between instances. Chosen for the bridge |
| DistancePlus | official | Distance display with ranged sweet spot | Useful for True Shot testing |
| equipviewer | official | On-screen equipment display | Visual check of swaps; bridge snapshot gives the same as text |
| FastCS | official | Speeds up cutscenes | — |
| findAll | official | Searches inventory across characters | Writes `findAll/data/<Char>.lua` on login/zone, which shows who was online |
| pointwatch | official | XP/CP/merit tracking | — |
| Pouches | official | Uses pouches/bags in bulk | Item use: bridge blocks its commands |
| scoreboard | official | Damage parser | — |
| Stubborn | official | Blocks the "Call for Help" key | — |
| targetinfo | official | Extra target details | — |
| temps | official | Buys Escha/Reisen temporary items | Purchases: bridge blocks its commands |
| thtracker | official | Treasure Hunter level on mobs | — |
| timestamp | official | Timestamps in the chat log | Changes chat text: bridge capture strips it |
| TParty | official | Party/target HP/TP details | — |
| Treasury | official | Auto-lots/passes/drops loot | Item movement: bridge blocks its commands |

## Loaded only in some profiles
autoinvite, checkparam, dynamishelper, InfoBar (addon), NyzulHelper, Omen, TreasurePool: all official.
`checkparam` shows a set's total stats: handy for checking gear sets in game.

## Installed but never auto-loaded (candidates to remove if unused)
| Addon | Source | What it does | Notes |
|---|---|---|---|
| AutoMB | 3rd party | Automatic magic bursts | Overlaps Silmaril and our SCH engine. Do not load with either |
| autoSC | 3rd party | Automatic skillchains | Overlaps our SCH engine |
| autocor | 3rd party | Automatic Phantom Rolls | Overlaps Silmaril |
| Singer | 3rd party | Automatic BRD songs | Overlaps Silmaril |
| CurePlease_Addon | 3rd party | Link to the CurePlease healer app | Opens a socket |
| FastFollow | 3rd party | Tight multibox following | Overlaps Silmaril follow |
| NpcInteract | 3rd party | Alts copy your NPC interactions | — |
| Skillchains | 3rd party (Ivaar) | Shows skillchain window and elements on target | **Useful for Phase 3 testing**: confirms chains land |
| PartyBuffs | 3rd party | Party members' buff icons | Useful for the PDL Auto check (songs/rolls) |
| Leaderboard | 3rd party | Battle stat boards | — |
| allseeingeye | 3rd party | ? Shows hidden entities | — |
| AutoTorque | 3rd party | Solves a chest minigame (`//at set`) | — |
| lockpick | 3rd party | ? Chest lock helper | — |
| displacers | 3rd party | ? Voidwatch displacer helper | — |
| Voidwatch | 3rd party | Voidwatch helper | — |
| SirPopaLot | 3rd party | ? NM pop helper | — |
| Bidder | 3rd party | Repeat/interval AH bidding | Bridge blocks |
| Quicktrade | 3rd party | Fast trades to NPCs | Bridge blocks |
| SellNPC | 3rd party | Sells items to NPCs (also a stray `SellNPC.zip`) | Bridge blocks |
| Synthchain | 3rd party | Chain synthesis | Crafting automation: bridge blocks |
| Synthlog | 3rd party | Bonecraft HQ tracker | — |
| craft | official | Crafting queue | Bridge blocks |
| distance, highlight, Logger, send | official | Distance / highlight names / chat logging / cross-instance commands | `send` can drive other boxes: bridge blocks `send` |

## Not addons
| Folder | What it is | Note |
|---|---|---|
| GearSwap_2025 | Full older copy of GearSwap (Feb 2025) | Loading it next to GearSwap would double-swap gear. Bridge refuses it |
| Eisenzahn | Loose copy of Eisenzahn's gear files (2023 to 2025), no addon file | Not loadable. Bridge refuses it |
| libs | Shared Windower Lua libraries | — |

## Plugins (`plugins/` folder)
| Plugin | What it does | Notes |
|---|---|---|
| LuaCore | Runs every Lua addon | **Never unload** (kills all addons and the bridge) |
| DelayMeNot | Removes some client-side delays | May shift cast/ability timing: matters for SCH chain timing tests |
| JaZero | Removes job ability animation delay | Same: test SCH chains with it in its usual state |
| FFXIDB | FFXIDB item/mob lookups | — |
| Guildwork | Uploads character data to Guildwork | Writes `gw*.tmp` files |
| LightLuggage | Inventory organiser | Moves items: bridge blocks its commands |
| WinControl | Window position/size control | — |
| Bidder | AH bidding plugin | Bridge blocks |

`settings.xml` also lists MipmapFix, Sandbox, Config and InfoBar as plugins, but none of them is in
`plugins/`, so those entries do nothing (or log a load error).
