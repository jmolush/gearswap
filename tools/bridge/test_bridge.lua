-- Standalone tests for addons/ClaudeBridge (run: luajit tools/bridge/test_bridge.lua)
-- Fakes Windower's API over a real temp folder; string.format is Windower-strict like the GearSwap sim.
do
    local raw = string.format
    string.format = function(fmt, ...)
        local args, n, i = {...}, select('#', ...), 0
        for spec in tostring(fmt):gmatch('%%[-+ #0]*%d*%.?%d*([%a%%])') do
            if spec ~= '%' then
                i = i + 1
                if spec == 's' and (i > n or (type(args[i]) ~= 'string' and type(args[i]) ~= 'number')) then
                    error("bad argument #" .. (i + 1) .. " to 'format'", 2)
                end
            end
        end
        return raw(fmt, ...)
    end
end

local root = os.tmpname(); os.remove(root); root = root .. '_cb/'
os.execute('mkdir -p "' .. root .. '"')
local clock = 0
os.clock = function() return clock end

local sent, chat, events = {}, {}, {}
_addon = {}
windower = {
    addon_path = root,
    ffxi = {
        get_player = function() return {name = 'Eisenzahn', main_job = 'COR', main_job_level = 99, sub_job = 'NIN', buffs = {}, vitals = {hpp = 100, tp = 0}, status = 0} end,
        get_info = function() return {zone = 243} end,
        get_items = function() return {equipment = {}} end,
    },
    dir_exists = function(p) return os.execute('test -d "' .. p .. '"') == 0 or os.execute('test -d "' .. p .. '"') == true end,
    create_dir = function(p) os.execute('mkdir -p "' .. p .. '"') end,
    get_dir = function(p)
        local t, h = {}, io.popen('ls -1 "' .. p .. '" 2>/dev/null')
        for l in h:lines() do t[#t + 1] = l end
        h:close(); return t
    end,
    send_command = function(c) sent[#sent + 1] = c end,
    add_to_chat = function(_, t) chat[#chat + 1] = t end,
    register_event = function(name, fn) events[name] = fn end,
}
package.loaded.resources = {items = {}, buffs = {}, zones = {[243] = {en = 'Ru\'Lude Gardens'}}}

local bridge = dofile(arg[1] or 'addons/ClaudeBridge/ClaudeBridge.lua')
local base = root .. 'mail/Eisenzahn/'
local pass, fail = 0, 0
local function check(cond, label) if cond then pass = pass + 1 else fail = fail + 1; print('FAIL: ' .. label) end end
local function tick(seconds) local stop = clock + (seconds or 0.6); repeat clock = clock + 0.5; events.prerender() until clock >= stop end
local function put(seq, text) local f = io.open(base .. 'in/' .. seq .. '.cmd', 'w'); f:write(text); f:close() end
local function out(seq) local f = io.open(base .. 'out/' .. seq .. '.json'); if not f then return nil end; local s = f:read('*a'); f:close(); return s end
local function run(seq, text, wait) put(seq, text); tick(wait or 4) return out(seq) or '' end

tick(6)                                   -- first poll makes the folders and a heartbeat
check(io.open(base .. 'status.json') ~= nil, 'heartbeat written')

-- Off by default.
check(run(1, 'gs reload'):find('"status":"refused"'), 'off by default: refused')
check(#sent == 0, 'nothing sent while off')

events['addon command']('on')
local r = run(2, 'gs reload')
check(r:find('"status":"ran"') and sent[#sent] == 'gs reload', 'gs reload runs')
check(r:find('"tier":"A"'), 'gs reload is tier A')

-- Chat captured during the window.
put(3, 'gs c cycle Weapons\ncapture=2'); tick(0.6)
events['incoming text']('GearSwap: Weapons set to Earp', '', 207)
tick(3)
check((out(3) or ''):find('Weapons set to Earp', 1, true), 'chat line captured into the result')

-- Tier B.
check(run(4, 'lua unload Silmaril'):find('"tier":"B"'), 'lua unload Silmaril is tier B')
check(run(5, 'unload JaZero'):find('"tier":"B"'), 'plugin unload is tier B')
check(run(6, '//lua r gearswap'):find('"status":"ran"') and sent[#sent] == 'lua r gearswap', 'leading // stripped')

-- Blocked.
local blocked = {'/p hello', 'input /ma "Fire" <t>', 'gs org', 'unload luacore', 'lua load GearSwap_2025',
    'lua unload claudebridge', 'send @all gs reload', 'gs reload; /p hi', 'logout', 'exec init.txt',
    'bind f1 input /p hi', 'lua invoke gearswap x', 'gs c ammo now'}
local n = 10
for _, c in ipairs(blocked) do
    n = n + 1
    local res = run(n, c, 1)
    check(res:find('"status":"blocked"'), 'blocked: ' .. c)
end
check(sent[#sent] == 'lua r gearswap', 'no blocked command was sent')

-- Tier C needs automation on.
check(run(40, 'sm on'):find('automation commands are off', 1, true), 'sm on blocked while automation off')
check(run(41, 'gs c elemental skillchain1'):find('"status":"blocked"'), 'acting gs c command blocked while automation off')
events['addon command']('automation', 'on')
check(run(42, 'sm on'):find('"tier":"C"') and sent[#sent] == 'sm on', 'sm on runs once automation is on')
events['addon command']('automation', 'off')

-- Order: lower sequence numbers first.
put(51, 'gs c why'); put(50, 'gs showswaps'); tick(4.2)
check(sent[#sent - 1] == 'gs showswaps' or sent[#sent] == 'gs showswaps', 'seq 50 ran')
tick(4)
check(sent[#sent] == 'gs c why', 'seq 51 ran after 50')

-- Screenshot option.
run(60, 'gs reload\nshot=1')
check(sent[#sent] == 'screenshot png', 'shot=1 takes a screenshot after the capture window')

-- Off again stops everything.
events['addon command']('off')
check(run(70, 'gs reload'):find('"status":"refused"'), 'off again: refused')

-- A failing poll reports once per 30 s, not twice a second.
local real_get_dir = windower.get_dir
windower.get_dir = function() error('disk gone') end
local before = #chat
tick(10)
local errs = 0
for i = before + 1, #chat do if chat[i]:find('disk gone', 1, true) then errs = errs + 1 end end
check(errs == 1, 'poll error reported once in 10 s, got ' .. errs)
windower.get_dir = real_get_dir

-- Inbox files are deleted after reading.
check(#windower.get_dir(base .. 'in/') == 0, 'inbox emptied')

---------------------------------------------------------------------------------------------------
-- Registry: addon commands must match registry.json word for word
---------------------------------------------------------------------------------------------------
local items = package.loaded.resources.items
items[9539] = {id = 9539, en = "Beastmen's Medal", enl = "beastmen's medal", flags = {}}
items[9540] = {id = 9540, en = "Beastmen's Seal", enl = "beastmen's seal", flags = {['No Auction'] = true, Exclusive = true}}
bridge.registry = assert(bridge.load_registry('addons/ClaudeBridge/registry.json'))
local function tier(c) local t, why = bridge.classify(c) return t, why end
check(tier('bidder buy "Beastmen\'s Medal" 0 150000') == 'AH', 'one bid is tier AH')
check(tier('bidder buy "beastmen\'s medal" 1 150000') == 'AH', 'item names are matched without case')
local _, why = tier('bidder buy "Beastmen\'s Medal" 0 15k')
check(why and why:find('whole number', 1, true), 'price must be a number: ' .. tostring(why))
check(not tier('bidder buy "Beastmen\'s Medal" 2 150000'), 'stack must be 0 or 1')
_, why = tier('bidder buy "Beastmen\'s Seal" 0 150000')
check(why and why:find('cannot be sold', 1, true), 'an Exclusive item is refused: ' .. tostring(why))
check(not tier('bidder buy "Not An Item" 0 5'), 'unknown items are refused')
check(not tier('bidder repeat "Beastmen\'s Medal" 0 150000 30'), "Bidder's own repeat is not in the registry")
check(not tier('bidder buy "Beastmen\'s Medal" 0 150000 extra'), 'extra words are refused')
check(tier('findall beastmen\'s medal') == 'A', 'findall search is tier A')
check(tier('findall :Regelinda medal') == 'A', 'findall on one character')
check(not tier('findall medal -eexport'), 'findall export (writes a file) is refused')
check(tier('cp') == 'A' and tier('checkparam') == 'A', 'checkparam is tier A')
check(tier('dim') == 'C' and tier('dim all') == 'C', 'Dimmer acts: tier C')
check(not tier('dim holla'), 'Dimmer takes no destination')
check(tier('craft make "Sheep Leather" 5') == 'C', 'craft make is tier C')
check(not tier('craft put "Sheep Leather" safe2'), 'craft put (moves items) is not in the registry')
check(not tier('craft make "Sheep Leather" 500'), 'craft count is capped at 99')
local pw = bridge.registry.commands[1]
for _, e in ipairs(bridge.registry.commands) do if e.id == 'pointwatch.rates' then pw = e end end
check(tier(table.concat(pw.words, ' ')) == 'A', 'the fixed pointwatch rates line is tier A')
check(not tier('pw eval os.execute("del")'), 'any other pw eval is refused')
check(not tier('bidder buy "Beastmen\'s Medal" 0 150000; lua u gearswap'), '; is refused before the registry')

-- Tier AH needs //cb ah on; tier C needs //cb automation on
events['addon command']('on')
check(run(80, 'bidder buy "Beastmen\'s Medal" 0 150000'):find('auction house purchases are off', 1, true), 'AH off: one bid refused')
local nsent = #sent
check(run(81, 'dim'):find('automation commands are off', 1, true) and #sent == nsent, 'Dimmer blocked while automation is off')
check(run(82, 'findall medal'):find('"status":"ran"', 1, true) and sent[#sent] == 'findall medal', 'findall runs')

---------------------------------------------------------------------------------------------------
-- @ah orders
---------------------------------------------------------------------------------------------------
local inv = {gil = 1000000, zone = 243, slots = {max = 80, {id = 9539, count = 0}}}
windower.ffxi.get_items = function(bag) if bag then return nil end return {equipment = {}, gil = inv.gil, inventory = inv.slots} end
windower.ffxi.get_info = function() return {zone = inv.zone} end
local function medals() return inv.slots[1].count end
local function bids() local n = 0 for _, c in ipairs(sent) do if c:find('^bidder buy') then n = n + 1 end end return n end
local function last_bid() for i = #sent, 1, -1 do if sent[i]:find('^bidder buy') then return sent[i] end end end
local function ahjson() local f = io.open(base .. 'ah.json') if not f then return '' end local t = f:read('*a') f:close() return t end

check(run(90, '@ah buy "Beastmen\'s Medal" 0 150000'):find('auction house purchases are off', 1, true), '@ah refused while AH is off')
events['addon command']('ah', 'on')
local r = run(91, '@ah buy "Beastmen\'s Medal" 0 150000 max=160000 step=5000 count=2 every=5', 1)
check(r:find('order started', 1, true), 'order starts: ' .. r)
check(last_bid() == 'bidder buy "Beastmen\'s Medal" 0 150000', 'first bid at 150000: ' .. tostring(last_bid()))
inv.slots[1].count, inv.gil = 1, inv.gil - 150000          -- that bid won
tick(4.5)
check(bridge.order and bridge.order.bought == 1, 'a won bid is counted')
tick(2)
check(bids() >= 2 and last_bid():find(' 150000$'), 'after a win it bids the same price again')
tick(4.5)                                                     -- no sale
check(bridge.order and bridge.order.price == 155000, 'no sale: raises by step to 155000')
tick(5.5)                                                     -- 155000 bid, no sale
check(bridge.order and bridge.order.price == 160000, 'then 160000')
tick(5.5)                                                     -- 160000 bid, no sale at the top
check(bridge.order == nil and ahjson():find('no sale at 160000, the top price', 1, true), 'no sale at the top price stops the order')
check(bridge.last_order.bought == 1 and bridge.last_order.spent == 150000, 'report: 1 bought for 150000')

events['addon command']('ah', 'on')
run(92, '@ah buy "Beastmen\'s Medal" 0 150000 count=1', 1)
inv.slots[1].count, inv.gil = 2, inv.gil - 150000
tick(4.5); tick(5.5)
check(bridge.order == nil and bridge.last_order.stopped == 'bought all 1', 'stops when the count is reached')

inv.gil = 100000
run(93, '@ah buy "Beastmen\'s Medal" 0 150000', 1)
check(bridge.order == nil and bridge.last_order.stopped:find('not enough gil', 1, true), 'stops when gil cannot cover the bid')
inv.gil = 1000000

for i = 2, 80 do inv.slots[i] = {id = 1, count = 1} end
run(94, '@ah buy "Beastmen\'s Medal" 0 150000', 1)
check(bridge.order == nil and bridge.last_order.stopped == 'inventory is full', 'stops when inventory is full')
for i = 2, 80 do inv.slots[i] = nil end

run(95, '@ah buy "Beastmen\'s Medal" 0 150000', 1)
inv.zone = 231
tick(6)
check(bridge.order == nil and bridge.last_order.stopped == 'zone changed', 'stops on zoning')
inv.zone = 243

run(96, '@ah buy "Beastmen\'s Medal" 0 150000', 1)
events['addon command']('stop')
check(bridge.order == nil and bridge.last_order.stopped == 'stopped by you', '//cb stop ends the order')
check(run(97, '@ah buy "Beastmen\'s Seal" 0 150000'):find('cannot be sold', 1, true), 'orders use the same item checks')
check(run(98, '@ah buy "Beastmen\'s Medal" 0 150000 max=170000'):find('needs step', 1, true), 'a max without a step is refused')
events['addon command']('ah', 'off')

os.execute('rm -rf "' .. root .. '"')
print(('---- ClaudeBridge: %d passed, %d failed'):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
