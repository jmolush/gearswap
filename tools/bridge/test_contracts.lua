-- Contract tests: every command in addons/ClaudeBridge/registry.json, split the way Windower splits it, run
-- through each addon's real code (tools/bridge/vendor, copied from alacrious) to check it does what the
-- registry says. Run with tools/bridge/test_contracts.sh (rewrites the vendor code from Windower's Lua dialect).
--   luajit tools/bridge/test_contracts.lua <converted vendor dir> <WLIBS> <WROOT>
local VENDOR, WLIBS, WROOT, BUILT = arg[1], arg[2], arg[3], arg[4]
package.path = WLIBS .. '/?.lua;' .. package.path

local pass, fail = 0, 0
local function check(cond, label)
    if cond then pass = pass + 1 else fail = fail + 1; print('FAIL: ' .. label) end
end

-- Any field is another stub; calling one returns nil.
local function magic()
    return setmetatable({}, {__index = function(t, k) local m = magic(); rawset(t, k, m); return m end,
                             __call = function() return nil end})
end

-- One Windower-like world per addon, recording what the addon does.
local function world(name)
    local w = {chat = {}, sent = {}, inputs = {}, ipc = {}, injected = {}, events = {}}
    local player = {name = 'Eisenzahn', main_job = 'SCH', sub_job = 'RDM', status = 0, id = 1, index = 1}
    w.windower = setmetatable({
        addon_path = VENDOR .. '/' .. name .. '/',
        windower_path = WROOT .. '/',
        add_to_chat = function(_, text) w.chat[#w.chat + 1] = tostring(text) end,
        send_command = function(c) w.sent[#w.sent + 1] = c end,
        send_ipc_message = function(m) w.ipc[#w.ipc + 1] = m end,
        register_event = function(ev, fn) w.events[ev] = fn; return #w.chat end,
        unregister_event = function() end,
        from_shift_jis = function(s) return s end,
        to_shift_jis = function(s) return s end,
        get_dir = function(path)
            local t, h = {}, io.popen('ls -1 "' .. path .. '" 2>/dev/null')
            for l in h:lines() do t[#t + 1] = l end
            h:close(); return t
        end,
        dir_exists = function() return true end,
        file_exists = function() return false end,
        create_dir = function() end,
        chat = {input = function(c) w.inputs[#w.inputs + 1] = c end},
        packets = {inject_incoming = function() end, inject_outgoing = function() end, last_incoming = function() return nil end},
        regex = {replace = function(s, pat, rep) return (s:gsub(' ', rep)) end},
        ffxi = setmetatable({
            get_info = function() return {language = 'English', zone = 246, logged_in = true} end,
            get_player = function() return player end,
            get_mob_by_target = function() return {name = player.name, id = 1} end,
            get_items = function(bag, slot)
                if bag then return {id = 0} end
                local eq = {}
                for _, s in ipairs({'main', 'sub', 'range', 'ammo', 'head', 'neck', 'left_ear', 'right_ear', 'body',
                        'hands', 'left_ring', 'right_ring', 'back', 'waist', 'legs', 'feet'}) do eq[s] = 0; eq[s .. '_bag'] = 0 end
                return {equipment = eq, gil = 0, inventory = {max = 80}}
            end,
            get_key_items = function() return {} end,
        }, {__index = function() return function() return nil end end}),
    }, {__index = function(t, k) local m = magic(); rawset(t, k, m); return m end})
    return w
end

windower = world('shared').windower   -- for the real Windower libs loaded below
local res = require('resources')

-- Stubs for libraries that talk to the game; the rest are Windower's real libs.
local function stub_libs(w)
    package.loaded.packets = {
        new = function(dir, id, fields) local p = {dir = dir, id = id}; for k, v in pairs(fields or {}) do p[k] = v end; return p end,
        inject = function(p) w.injected[#w.injected + 1] = p end,
        parse = function() return {} end,
    }
    package.loaded.config = {load = function(a, b) local defaults = type(a) == 'table' and a or b
                                 local t = {}; for k, v in pairs(defaults or {}) do t[k] = v end; return t end,
                             save = function() end, register = function() end}
    package.loaded.texts = setmetatable({new = function() return magic() end}, {__index = function() return function() end end})
    package.loaded.extdata = {decode = function() return {type = 'General'} end}
    package.loaded.files = setmetatable({new = function() return magic() end}, {__index = function() return function() end end})
    package.loaded.pack = {}
    package.loaded.recipes = {['Sheep Leather'] = {crystal = 'Dark Crystal', ingredients = {'Sheep Hide'}}}
    package.loaded.resources = res
end

-- Load an addon file in its own globals (standard library and Windower libs still visible).
local function load_addon(dir, file, tweak)
    local w = world(dir)
    if tweak then tweak(w) end
    stub_libs(w)
    local env = setmetatable({}, {__index = _G})
    env.windower, env._addon = w.windower, {}
    -- In Windower each addon is its own Lua state: its globals, and code it compiles, live there
    env._G = env
    env.loadstring = function(src, name) local f, e = loadstring(src, name); if f then setfenv(f, env) end; return f, e end
    -- Windower adds timers to coroutine; here they never fire
    env.coroutine = setmetatable({schedule = function() end, sleep = function() end, close = function() end}, {__index = coroutine})
    env.print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end; w.chat[#w.chat + 1] = table.concat(t, ' ') end
    env.require = function(n)
        if n == 'statics' or n == 'message_ids' then
            local chunk = assert(loadfile(VENDOR .. '/' .. dir .. '/' .. n .. '.lua'))
            setfenv(chunk, env)
            return chunk()
        end
        local mod = require(n)
        -- logger and friends define globals in _G; copy the ones addons call by name
        for _, g in ipairs({'log', 'notice', 'warning', 'error', 'T', 'S', 'L', 'Q'}) do if rawget(_G, g) ~= nil then env[g] = rawget(_G, g) end end
        return mod
    end
    local chunk = assert(loadfile(VENDOR .. '/' .. dir .. '/' .. file))
    setfenv(chunk, env)
    windower = w.windower
    chunk()
    return env, w
end

-- The bridge's own splitter, so these are the exact words Windower hands the addon.
windower = world('ClaudeBridge').windower
windower.addon_path = 'addons/ClaudeBridge/'
_addon = {}
local bridge = dofile('addons/ClaudeBridge/ClaudeBridge.lua')
check(bridge.registry ~= nil, 'registry loads: ' .. tostring(bridge.registry_error))
local registry = bridge.registry

-- A sample command for each entry (placeholders filled with real values).
local samples = {
    item = "Beastmen's Medal", stack = '0', price = '150000', recipe = 'Sheep Leather', count = '3',
    query = 'Leather', terms = "beastmen's medal", char = ':Regelinda',
}
local function sample(entry)
    local out = {}
    for _, tok in ipairs(entry.words) do
        local name = tok:match('^{(%w+)%.?%.?%.?}$')
        local v = name and samples[name] or tok
        out[#out + 1] = (name and v:find(' ')) and ('"' .. v .. '"') or v
    end
    return table.concat(out, ' ')
end

-- Run a sample through the bridge's checks, then the addon's command handler.
local function run(w, cmd)
    local entry = bridge.registry_match(cmd)
    check(entry ~= nil, 'registry accepts its own sample: ' .. cmd)
    local words = bridge.split(cmd)
    table.remove(words, 1)
    local ok, err = pcall(w.events['addon command'], unpack(words))
    check(ok, cmd .. ' runs in the addon: ' .. tostring(err))
    return words
end

local covered = {}
local function entry(id) for _, e in ipairs(registry.commands) do if e.id == id then covered[id] = true; return e end end error('no entry ' .. id) end

---------------------------------------------------------------------------------------------------
-- Bidder: a bid becomes outgoing packet 0x4E with the item, price and single/stack the order asked for
---------------------------------------------------------------------------------------------------
do
    local env, w = load_addon('Bidder', 'bidder.lua')
    run(w, sample(entry('bidder.buy')))
    local p = w.injected[1]
    check(p and p.id == 0x4E and p.Item == 9539 and p.Price == 150000 and p.Stack == true,
        'bidder buy single: 0x4E, item 9539, 150000 gil, single')
    run(w, 'bidder buy "Beastmen\'s Medal" 1 160000')
    p = w.injected[2]
    check(p and p.Stack == false and p.Price == 160000, 'bidder buy stack: stack flag set')
    w.chat = {}
    pcall(w.events['addon command'], 'buy', "Beastmen's Seal", '0', '1')
    check(#w.injected == 2 and table.concat(w.chat, ' '):find('cannot be placed on the auction house', 1, true),
        'Bidder itself refuses an item the registry refuses (Beastmen\'s Seal)')
    local _, why = bridge.registry_match('bidder buy "Beastmen\'s Seal" 0 1')
    check(why and why:find('cannot be sold', 1, true), 'and so does the registry')
    w.chat = {}
    run(w, sample(entry('bidder.status')))
    check(table.concat(w.chat, ' '):find('Bidder:', 1, true), 'bidder status prints its state')
end

---------------------------------------------------------------------------------------------------
-- craft: make and repeat queue syntheses; status, find, pause, resume, clear run
---------------------------------------------------------------------------------------------------
do
    local env, w = load_addon('craft', 'craft.lua')
    local queued = {}
    env.process_queue = function() end
    local said = function() return table.concat(w.chat, ' ') end
    run(w, sample(entry('craft.make')))
    check(said():find('Adding 3 make Sheep Leather', 1, true), 'craft make queues 3 Sheep Leather: ' .. said())
    w.chat = {}
    run(w, sample(entry('craft.repeat')))
    check(said():find('Adding 3 repeat', 1, true), 'craft repeat queues 3: ' .. said())
    for _, id in ipairs({'craft.status', 'craft.pause', 'craft.resume', 'craft.clear', 'craft.find', 'craft.find_details'}) do
        run(w, sample(entry(id)))
    end
end

---------------------------------------------------------------------------------------------------
-- Dimmer: dim uses a ring on this character; dim all tells every character
---------------------------------------------------------------------------------------------------
do
    local env, w = load_addon('Dimmer', 'Dimmer.lua')
    local searched = 0
    env.search_item = function() searched = searched + 1 end
    run(w, sample(entry('dimmer.use')))
    check(searched == 1, 'dim looks for a ring on this character')
    run(w, sample(entry('dimmer.use_long')))
    run(w, sample(entry('dimmer.all')))
    check(w.inputs[1] == '//dimmer' and w.ipc[1] == 'dimmer', 'dim all teleports this character and tells the others')
    run(w, sample(entry('dimmer.all_long')))
end

---------------------------------------------------------------------------------------------------
-- findAll: re-issues the same search once (to refresh other characters), then searches
---------------------------------------------------------------------------------------------------
do
    local env, w = load_addon('findAll', 'findAll.lua')
    local queries = {}
    env.search = function(query) queries[#queries + 1] = query end
    local words = run(w, sample(entry('findall.search')))
    check(w.sent[1] == "wait 0.05;findall beastmen's medal", 'first pass re-issues the same search: ' .. tostring(w.sent[1]))
    pcall(w.events['addon command'], unpack(words))
    check(queries[1] and queries[1][1] == "beastmen's medal", 'second pass searches for the words')
    words = run(w, sample(entry('findall.char')))
    pcall(w.events['addon command'], unpack(words))
    check(queries[2] and queries[2][1] == ':Regelinda' and queries[2][2] == "beastmen's medal", 'a :Name limits the search to that character')
end

---------------------------------------------------------------------------------------------------
-- pointwatch: the fixed eval line prints EP, EP/hr, CP/hr, XP/hr
---------------------------------------------------------------------------------------------------
do
    -- logged out at load: pointwatch skips compiling its display strings (Windower Lua dialect)
    local env, w = load_addon('PointWatch', 'pointwatch.lua', function(w)
        w.windower.ffxi.get_info = function() return {language = 'English', zone = 246, logged_in = false} end
    end)
    if env.initialize then pcall(env.initialize) end
    env.ep = env.ep or {}
    env.ep.current, env.ep.tnml, env.ep.master_level, env.ep.rate = 12345, 50000, 7, 98765
    env.cp, env.xp = env.cp or {rate = 0}, env.xp or {rate = 0}
    w.chat = {}
    run(w, sample(entry('pointwatch.rates')))
    local line = table.concat(w.chat, ' ')
    check(line:find('[PW]_EP_12345/50000_ML7_EP/hr_98765', 1, true), 'pw eval prints EP and EP/hr: ' .. line)
    run(w, sample(entry('pointwatch.reset')))
end

---------------------------------------------------------------------------------------------------
-- checkparam: totals this character's gear
---------------------------------------------------------------------------------------------------
do
    local env, w = load_addon('checkparam', 'checkparam.lua')
    local shown
    env.show_results = function(name, mjob, sjob) shown = {name, mjob, sjob} end
    run(w, sample(entry('checkparam.me')))
    check(shown and shown[1] == 'Eisenzahn' and shown[2] == 'SCH', 'cp shows this character\'s totals')
    run(w, sample(entry('checkparam.me_long')))
end

-- Commands built by Claude's side (tools/ingame.py) match the same entry in the addon.
if BUILT then
    local n = 0
    for line in io.lines(BUILT) do
        local id, cmd = line:match('^(%S+)\t(.+)$')
        local e, why = bridge.registry_match(cmd)
        check(e and e.id == id, ('ingame.py builds %s as the addon expects: %s (%s)'):format(id, cmd, tostring(e and e.id or why)))
        n = n + 1
    end
    check(n == #registry.commands, 'ingame.py built every entry')
end

-- Every registry entry has a contract here.
local missing = {}
for _, e in ipairs(registry.commands) do if not covered[e.id] then missing[#missing + 1] = e.id end end
check(#missing == 0, 'every registry entry is covered: missing ' .. table.concat(missing, ', '))

print(('---- contracts: %d passed, %d failed'):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
