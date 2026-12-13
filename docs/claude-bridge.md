# ClaudeBridge: spec, v1 (2026-12-12) and v1.1 (2026-12-13)

**v1.1 built (registry, contracts, auction house orders):**
- **Registry** `addons/ClaudeBridge/registry.json`: every command the bridge accepts for Bidder, craft, Dimmer,
  findAll, pointwatch and checkparam, word by word, with typed arguments (item, int with range, enum, text,
  pattern). The addon refuses any command for those addons that doesn't match an entry exactly; Claude builds
  commands from the same file (`python3 tools/ingame.py registry`, `... cmd <who> <id> name=value`).
- **Tiers:** A shows or reads (findall, cp, pw rates, craft status/find, bidder status). C acts (craft make/repeat,
  dim) and needs `//cb automation on`. AH spends gil and needs `//cb ah on`.
- **Contract tests** `tools/bridge/test_contracts.sh`: each addon's real code (copied from alacrious into
  `tools/bridge/vendor/`) runs every registry command, split the way Windower splits it, and the test checks what it
  did (Bidder: packet 0x4E with item id, price and single/stack; findAll: the query; pointwatch: the printed line).
  Commands built by `ingame.py` must match the same entry in the addon. Part of `tools/check.sh`.
- **Auction house orders** (`@ah buy "<item>" <0|1> <price> [max= step= count= every=]`): one Bidder bid per
  interval (5 s minimum), then item count and gil decide whether it bought. A bid that doesn't buy raises the price by
  `step` up to `max`; no sale at `max` stops the order. Also stops when gil can't cover the bid, inventory is full,
  on zoning, when the bridge or purchases are turned off, on `//cb stop`, or `@ah stop`. Progress in chat and in
  `mail/<Character>/ah.json`. Claude prints the order with `ingame.py ah ... ` and sends it only with `--confirm`
  after the user says yes. Bidder's own `repeat` is not in the registry.
- pointwatch shows EP/hr only in its on-screen box, so the registry has one fixed `pw eval` line that prints EP,
  EP/hr, CP/hr and XP/hr to chat; no other `pw eval` is accepted.


**v1 built:** `addons/ClaudeBridge/ClaudeBridge.lua` (install to `Windower/addons/ClaudeBridge/`), Claude's tool
`tools/ingame.py`, tests `luajit tools/bridge/test_bridge.lua` (31 checks). Changes from the draft below:
- Tier C is gated **in game**: blocked until the user runs `//cb automation on` (`//cb automation off` to close).
- `gs c` commands are tier A only for mode/status verbs (cycle, cycleback, set, toggle, reset, unset, update, why,
  trace, pdl, shots, settings, showset, display, and `gs c ammo` status). Any other `gs c` acts in game
  (skillchains, Quick Draw, `ammo now`) and is tier C.
- Command files may carry a second line of options: `capture=<seconds>` and `shot=1` (screenshot after capture).
- GearSwap's red Lua errors print to the Windower console, which addons cannot read. Use `shot=1` to see them.

A small Windower 4 addon that lets Claude send **allowlisted** console commands to a running FFXI
instance on alacrious and read back what happened. Built for testing this GearSwap rebuild in game:
reload, validate, cycle modes, check gear, screenshots, and loading/unloading addons on request.

Not for playing the game. Combat, chat and item movement stay with the user and Silmaril.

## 1. Transport: a file mailbox
Claude's shell on alacrious runs in an isolated Linux VM that can see connected folders but cannot reach
Windows localhost. Silmaril already uses UDP 127.0.0.1:2025 for its companion app. So: files, no sockets.

```
Windower/addons/ClaudeBridge/
  ClaudeBridge.lua
  mail/<Character>/in/<seq>.cmd      Claude writes one command per file (written as .tmp, then renamed)
  mail/<Character>/out/<seq>.json    addon writes the result
  mail/<Character>/status.json       heartbeat every 5 s: online, job/sub, zone, bridge on/off, GearSwap job file
```
- Each instance only reads its own character's folder, so every box can run it.
- Polling: a `prerender` handler throttled to every 0.5 s lists `in/` with `windower.get_dir`, runs files in
  sequence order, deletes each after running. No coroutine loops (events die with the addon on unload).
- The heartbeat answers "which instances are running": a fresh `status.json` = that character is online.

## 2. Result format (`out/<seq>.json`)
```
{ "seq": 17, "cmd": "gs reload", "status": "ran" | "blocked" | "error", "reason": "...",
  "chat": [ ...chat/console lines seen in the next 3 s, including red GearSwap errors... ],
  "snapshot": { "job": "SCH/RDM", "zone": "...", "equipment": {"main": "...", ...},
                "buffs": [...], "gs_states": "<output of gs c why, when asked>" } }
```
Screenshots: `screenshot png` goes to `Windower/screenshots/`; Claude reads the newest file.

## 3. Safety model
- **Off every time it loads.** `//cb on` enables it for that character, `//cb off` stops it at once.
  `//cb status` shows what's allowed. Every command run is echoed in the chat log: `[ClaudeBridge] gs reload`.
- **The allowlist is enforced inside the addon.** Anything not matched is refused and reported back as blocked.

| Tier | Commands | Rule |
|---|---|---|
| A: testing | `gs reload` · `gs load <job>` · `gs c <anything>` · `gs equip <set>` · `gs showswaps` · `gs validate` · `gs debugmode` · `gs export` · `screenshot png/jpg` (every reply carries a snapshot; there is no separate command) | Runs when the bridge is on |
| B: addons and plugins | `lua load/unload/reload <addon>` · `load/unload <plugin>` | Runs, echoed. Never `unload LuaCore` (kills every addon, bridge included). Never load `GearSwap_2025` or the `Eisenzahn` folder (see §6) |
| C: automation addons | `sm …` (Silmaril), `cor`, `amb`, `asc`, `sing`, `cpaddon` | Claude only sends these when the user asks in chat for that specific command |
| Blocked | chat (`/p /t /l /l2 /s /sh /y /em` and `input` of any of them), `/ma /ja /ws /ra /item /pet`, trade, bazaar, delivery box, drop, sell, AH (`Bidder`, `SellNPC`, `Quicktrade`), crafting automation, `logout/shutdown/exit/quit`, `exec`, `alias`, `bind/unbind`, `lua invoke/exec`, `send @all …` | Always refused |

## 4. Talking to it conversationally
Claude keeps a registry of every addon and plugin on alacrious (§6) with aliases, and turns plain
requests into exact Windower commands, then reports what was sent and what came back:

| You say | Claude sends | To |
|---|---|---|
| "unload Silmaril on Regelinda" | `lua unload Silmaril` | Regelinda |
| "reload GearSwap everywhere" | `lua reload GearSwap` | every online character |
| "turn off JaZero on Eisen" | `unload JaZero` (plugin) | Eisenzahn |
| "load skillchains for testing" | `lua load Skillchains` | the character being tested |
| "put Eisen on COR and validate" | `gs load COR` then `gs validate` | Eisenzahn (job change itself stays with the user) |

Windower syntax: addons use `lua load|unload|reload <name>` (`lua l|u|r`), plugins use `load|unload <name>`.
Names are case-insensitive. Windower has no Lua call that lists loaded addons, so the bridge tracks what it
loads/unloads itself and starts from the user's autoload profile.

## 5. Build plan
1. `ClaudeBridge.lua` (~200 lines): mailbox, allowlist, chat capture (`incoming text`), snapshot, heartbeat.
2. Simulator tests: allowlist cases (allowed / blocked / tier C), mailbox ordering, off-by-default.
3. `tools/ingame.py` on Claude's side: `send <char> <cmd>`, wait for `out/<seq>.json`, print it.
4. Deploy to alacrious only: needs write access to `Windower/addons/ClaudeBridge` (plus `GearSwap` for our build).
5. First run together on one character: `//lua load ClaudeBridge`, `//cb on`, Claude sends `gs reload`.

## 6. Addon and plugin inventory (alacrious, 2026-12-12)
See `docs/windower-addons.md` for the full list and per-addon notes.

## Open questions
1. Which Windower profile do you launch on alacrious (default, 1080, 720, AltWindow, test)? The startup lists differ.
2. Tier C: OK as "only when you ask for that exact command", or block Silmaril commands entirely?
3. Anything to add to tier A or B, or move to blocked?
