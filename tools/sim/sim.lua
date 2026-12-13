-- GearSwap load simulator.
--
-- Boots a job the way GearSwap does in game: loads the job file, calls get_sets(),
-- which includes Sel-Include, which pulls in User-Globals, <Char>-Globals, Items,
-- Crafting and the <Char>_<JOB>_Gear.lua file, runs every setup hook and
-- init_gear_sets(). Windower and the game client are stubbed; the Windower Lua
-- helper libraries and resource tables are the real ones.
--
-- usage: lua5.1 sim.lua <src_root> <windower_libs_dir> <windower_root_with_res> <Char> <JOB> <out.json>
--   src_root           repo src/ (libs/, jobs/, chars/<Char>/, chars/User/)
--   windower_libs_dir  Windower/Lua addons/libs (strings.lua, tables.lua, ...)
--   windower_root      folder containing res/ (Windower resources_data)

local SRC, WLIBS, WROOT, CHAR, JOB, OUT, SCENARIO = unpack(arg)
assert(OUT, 'usage: sim.lua <src> <wlibs> <wroot> <Char> <JOB> <out.json>')
JOB = JOB:upper()

local report = { char = CHAR, job = JOB, errors = {}, messages = {}, binds = {},
                 includes = {}, missing_includes = {}, sets = {}, states = {},
                 hooks = {}, gear_vars = {}, warnings = {} }

-- Virtual runtime: clock, scheduled callbacks, event handlers, captured game input.
SIM = { now = 0, queue = {}, handlers = {}, inputs = {}, next_id = 0 }

-- Windower's Lua (Lua 5.1 rules) errors on string.format("%s", x) unless x is a string or number;
-- LuaJIT 2.1 silently calls tostring(). Make the sim as strict as the game so these errors show up.
do
    local raw_format = string.format
    local function strict_format(fmt, ...)
        local args, n, i = {...}, select('#', ...), 0
        for spec in tostring(fmt):gmatch('%%[-+ #0]*%d*%.?%d*([%a%%])') do
            if spec ~= '%' then
                i = i + 1
                if spec == 's' then
                    local v = args[i]
                    if i > n or (type(v) ~= 'string' and type(v) ~= 'number') then
                        error(("bad argument #%d to 'format' (string expected, got %s)"):format(i + 1, i > n and 'no value' or type(v)), 2)
                    end
                end
            end
        end
        return raw_format(fmt, ...)
    end
    string.format = strict_format
end
local function sim_input(s) SIM.inputs[#SIM.inputs + 1] = { t = SIM.now, cmd = tostring(s) } end
local function sim_register(name, fn)
    SIM.handlers[name] = SIM.handlers[name] or {}
    table.insert(SIM.handlers[name], fn)
    SIM.next_id = SIM.next_id + 1
    return SIM.next_id
end

local function err(where, e) report.errors[#report.errors + 1] = where .. ': ' .. tostring(e) end
local function msg(s) report.messages[#report.messages + 1] = tostring(s) end

---------------------------------------------------------------------------
-- Real Windower helper libs (strings, tables, sets, lists, functions, ...)
---------------------------------------------------------------------------
package.path = WLIBS .. '/?.lua;' .. package.path

-- Inputs are pre-rewritten from Windower's LuaJIT dialect by winlua.py.
function load_windower_file(path)
    local f = io.open(path, 'rb')
    if not f then return nil, 'cannot open ' .. path end
    local src = f:read('*a'); f:close()
    src = src:gsub('^\239\187\191', '')
    return loadstring(src, '@' .. path)
end
table.insert(package.loaders, 2, function(name)
    local path = WLIBS .. '/' .. name:gsub('%.', '/') .. '.lua'
    local f = io.open(path, 'rb')
    if not f then return nil end
    f:close()
    local chunk, e = load_windower_file(path)
    if not chunk then error(e) end
    return chunk
end)

-- Permissive object for Windower APIs we don't model: any field is another
-- permissive object, calling it returns nil.
local function magic(name)
    return setmetatable({}, {
        __index = function(t, k) local m = magic(name .. '.' .. tostring(k)); rawset(t, k, m); return m end,
        __call = function() return nil end,
    })
end

local zeroes = function() return setmetatable({}, { __index = function() return 0 end }) end

windower = setmetatable({
    windower_path = WROOT .. '/',
    addon_path = SRC .. '/',
    send_command = function(s) report.binds[#report.binds + 1] = s end,
    add_to_chat = function(c, s) msg(s or c) end,
    register_event = function(name, fn) return sim_register(name, fn) end,
    raw_register_event = function(name, fn) return sim_register(name, fn) end,
    unregister_event = function() end,
    -- Windower paths -> repo layout (data/User -> chars/User, data/<Char> -> chars/<Char>, data/x -> jobs/x).
    file_exists = function(path)
        local f = io.open(path, 'rb')
        if f then f:close() return true end
        local rel = path:sub(#SRC + 2):lower()
        local mapped = rel:gsub('^data/user/', 'chars/user/'):gsub('^data/' .. CHAR:lower() .. '/', 'chars/' .. CHAR:lower() .. '/')
        if mapped == rel then mapped = rel:gsub('^data/', 'jobs/') end
        local p = io.popen('find "' .. SRC .. '" -type f 2>/dev/null')
        for line in p:lines() do if line:lower() == (SRC .. '/' .. mapped):lower() then p:close() return true end end
        p:close()
        return false
    end,
    dir_exists = function(p) return os.execute('test -d "' .. p .. '"') == 0 end,
    create_dir = function(p) os.execute('mkdir -p "' .. p .. '"') end,
    get_dir = function(path)
        local out, p = {}, io.popen('ls -1 "' .. path .. '" 2>/dev/null')
        for line in p:lines() do out[#out + 1] = line end
        p:close()
        return out
    end,
    get_windower_settings = function() return { ui_x_res = 1920, ui_y_res = 1080, x_res = 1920, y_res = 1080 } end,
    chat = { input = function(s) sim_input(s) end },
    ffxi = { get_info = function() return { server = 28, zone = 256, language = 'English', time = 600,
                                             day = 0, weather = 0, moon = 50, logged_in = true, menu_open = false } end },
}, { __index = function(t, k) local m = magic('windower.' .. k); rawset(t, k, m); return m end })

_addon = { name = 'GearSwap', version = '0.9', path = SRC .. '/' }

-- luau minus logger/config (they write files): the helper libs Sel relies on.
package.loaded.logger = true
log, notice, warning, error_log = function() end, function() end, function() end, function() end
for _, lib in ipairs({ 'functions', 'strings', 'tables', 'lists', 'sets', 'maths' }) do require(lib) end
config = { load = function(_, d) return d or {} end, save = function() end, register = function() end }
package.loaded.config = config

---------------------------------------------------------------------------
-- Game state
---------------------------------------------------------------------------
local res = require('resources')

local SUB = { BLM='SCH', BLU='NIN', BRD='WHM', BST='DNC', COR='NIN', DNC='NIN', DRG='SAM', DRK='SAM',
              GEO='RDM', MNK='WAR', NIN='WAR', PLD='RUN', PUP='WAR', RDM='NIN', RNG='WAR', RUN='BLU',
              SAM='WAR', SCH='RDM', SMN='SCH', THF='DNC', WAR='SAM', WHM='SCH' }

local function job_id(ens) for id, j in pairs(res.jobs) do if j.ens == ens then return id end end end

local job_points = {}
for _, j in pairs(res.jobs) do if j.ens then job_points[j.ens:lower()] = { jp_spent = 2100, jp = 500, cp = 0 } end end

local empty_bag = function() return setmetatable({}, { __index = function() return nil end }) end
local slots = { 'main', 'sub', 'range', 'ammo', 'head', 'neck', 'left_ear', 'right_ear', 'body', 'hands',
                'left_ring', 'right_ring', 'back', 'waist', 'legs', 'feet' }
local equipment = {}
for _, s in ipairs(slots) do equipment[s] = 'empty' end
equipment.ear1, equipment.ear2, equipment.ring1, equipment.ring2 = 'empty', 'empty', 'empty', 'empty'

player = {
    name = CHAR, id = 1001, index = 1, status = 'Idle', status_id = 0,
    main_job = JOB, main_job_id = job_id(JOB), main_job_level = 99, main_job_full = res.jobs[job_id(JOB)].en,
    sub_job = SUB[JOB] or 'WAR', sub_job_id = job_id(SUB[JOB] or 'WAR'), sub_job_level = 49,
    sub_job_full = res.jobs[job_id(SUB[JOB] or 'WAR')].en,
    hp = 2000, max_hp = 2000, hpp = 100, mp = 1000, max_mp = 1000, mpp = 100, tp = 0,
    job_points = job_points, equipment = equipment, buffs = {}, target = { type = 'NONE' },
    inventory = empty_bag(), wardrobe = empty_bag(), wardrobe2 = empty_bag(), wardrobe3 = empty_bag(),
    wardrobe4 = empty_bag(), wardrobe5 = empty_bag(), wardrobe6 = empty_bag(), wardrobe7 = empty_bag(),
    wardrobe8 = empty_bag(), satchel = empty_bag(), sack = empty_bag(), case = empty_bag(),
    safe = empty_bag(), storage = empty_bag(), locker = empty_bag(),
    skills = setmetatable({}, { __index = function() return 500 end }),
    merits = setmetatable({}, { __index = function() return 5 end }),
    vitals = { hp = 2000, mp = 1000, tp = 0, hpp = 100, mpp = 100 },
    buff_details = {}, autoranged = false, in_combat = false,
}
for _, bag in ipairs({ 'safe2', 'locker2', 'wardrobe', 'temporary', 'recycle', 'mog_wardrobe', 'equipment' }) do
    player[bag] = player[bag] or empty_bag()
end
world = { area = 'Western Adoulin', zone = 'Western Adoulin', day = 'Firesday', day_element = 'Fire',
          weather = 'None', weather_element = 'None', weather_intensity = 0, time = 600, moon = 50, moon_pct = 50 }
buffactive = {}
pet = { isvalid = false, name = 'None', status = 'Idle', tp = 0, hpp = 0 }
alliance = { { count = 1, player } }
party = alliance[1]
spell = nil

windower.ffxi.get_player = function()
    return { name = CHAR, id = 1001, index = 1, main_job = JOB, main_job_id = player.main_job_id,
             main_job_level = 99, sub_job = player.sub_job, sub_job_id = player.sub_job_id, sub_job_level = 49,
             buffs = {}, job_points = job_points, status = 0, vitals = player.vitals,
             skills = player.skills, merits = player.merits, item_level = 119 }
end
windower.ffxi.get_info = function() return { server = 28, zone = 256, language = 'English', time = 600,
                                             day = 0, weather = 0, moon = 50, logged_in = true, menu_open = false } end
windower.ffxi.get_ability_recasts = zeroes
windower.ffxi.get_spell_recasts = zeroes
windower.ffxi.get_abilities = function() return { job_abilities = {}, weapon_skills = {}, pet_commands = {}, job_traits = {} } end
windower.ffxi.get_spells = function() return setmetatable({}, { __index = function() return true end }) end
windower.ffxi.get_items = function(bag) if bag then return { max = 80, count = 0, enabled = true } end
                                          return setmetatable({}, { __index = function() return { max = 80, count = 0, enabled = true } end }) end
windower.ffxi.get_mob_by_target = function() return nil end
windower.ffxi.get_mob_by_id = function() return nil end
windower.ffxi.get_mob_by_index = function() return nil end
windower.ffxi.get_party = function() return { p0 = { name = CHAR, mob = { id = 1001 } } } end
windower.ffxi.get_key_items = function() return {} end
windower.ffxi.get_position = function() return '' end
windower.ffxi.get_bag_info = function() return { max = 80, count = 0, enabled = true } end

---------------------------------------------------------------------------
-- GearSwap user environment
---------------------------------------------------------------------------
local files = {}
local function index_dir(dir)
    local p = io.popen('find "' .. dir .. '" -type f -name "*.lua" 2>/dev/null')
    for line in p:lines() do files[#files + 1] = line end
    p:close()
end
index_dir(SRC)

-- GearSwap search order, case-insensitive like Windows.
local search = { SRC .. '/libs/', SRC .. '/chars/' .. CHAR .. '/', SRC .. '/jobs/', SRC .. '/chars/' }
local function find_file(name)
    if not name:lower():match('%.lua$') then name = name .. '.lua' end
    for _, base in ipairs(search) do
        local want = (base .. name):lower()
        for _, f in ipairs(files) do if f:lower() == want then return f end end
    end
end

gearswap = { res = res, pathsearch = function(t) return find_file(t[1]) end,
             refresh_globals = function() end, equip_list = {}, language = 'english',
             -- copied from GearSwap statics.lua
             unify_prefix = { ['/ma'] = '/ma', ['/magic'] = '/ma', ['/jobability'] = '/ja', ['/ja'] = '/ja', ['/item'] = '/item',
                 ['/song'] = '/ma', ['/so'] = '/ma', ['/ninjutsu'] = '/ma', ['/weaponskill'] = '/ws', ['/ws'] = '/ws', ['/ra'] = '/ra',
                 ['/rangedattack'] = '/ra', ['/nin'] = '/ma', ['/throw'] = '/ra', ['/range'] = '/ra', ['/shoot'] = '/ra',
                 ['/monsterskill'] = '/ms', ['/ms'] = '/ms', ['/pet'] = '/ja', ['Monster'] = 'Monster', ['/bstpet'] = '/ja' },
             validabils = { english = { ['/ma'] = {}, ['/ja'] = {}, ['/ws'] = {} } } }
-- Real GearSwap builds validabils from resources; Sel reads it in a few places.
for id, s in pairs(res.spells) do if s.en then gearswap.validabils.english['/ma'][s.en:lower()] = id end end
for id, s in pairs(res.job_abilities) do if s.en then gearswap.validabils.english['/ja'][s.en:lower()] = id end end
for id, s in pairs(res.weapon_skills) do if s.en then gearswap.validabils.english['/ws'][s.en:lower()] = id end end

function include(name)
    local path = find_file(name)
    if not path then
        report.missing_includes[#report.missing_includes + 1] = name
        error('GearSwap: Cannot find ' .. name)
    end
    report.includes[#report.includes + 1] = path:sub(#SRC + 2)
    local chunk, e = load_windower_file(path)
    if not chunk then error(e, 2) end
    return chunk()
end

local _require = require
function require(name)
    if package.loaded[name] and package.loaded[name] ~= true then return package.loaded[name] end
    if name == 'extdata' or name == 'packets' or name == 'config' or name == 'logger' then
        local ok, m = pcall(_require, name)
        if ok and type(m) == 'table' then return m end
        return magic(name)
    end
    local path = find_file(name)
    if path then
        if package.loaded[name] == nil then
            local chunk, e = load_windower_file(path)
            if not chunk then error(e, 2) end
            package.loaded[name] = chunk() or true
        end
        return package.loaded[name]
    end
    return _require(name)
end

local slot_alias = { ear1 = 'left_ear', ear2 = 'right_ear', ring1 = 'left_ring', ring2 = 'right_ring',
                     lear = 'left_ear', rear = 'right_ear', lring = 'left_ring', rring = 'right_ring',
                     range = 'range', ranged = 'range' }
function set_combine(...)
    local out = {}
    for i = 1, select('#', ...) do
        local s = select(i, ...)
        if type(s) == 'table' then
            for k, v in pairs(s) do
                local key = (type(k) == 'string' and slot_alias[k]) or k
                if key ~= k then out[k] = nil end
                if type(v) ~= 'table' or v.name or v[1] then out[key] = v end
            end
        end
    end
    return out
end

local equipped_log = {}
SIM.equips = {}
function equip(...) for i = 1, select('#', ...) do local v = select(i, ...); equipped_log[#equipped_log + 1] = v; SIM.equips[#SIM.equips + 1] = v end end
function send_command(s) report.binds[#report.binds + 1] = s end
function add_to_chat(c, s) msg(s or c) end
function cancel_spell() end
function verify_equip() return true end
function force_send() end
function change_target() end
function cast_delay() end
function disable() end
function enable() end
function register_unhandled_command() end
function move_spell_target() end
function midaction() return false end
function pet_midaction() return false end
function show_swaps() end
function debug_mode() end
function print_set() end
function is_encumbered() return false end
function user_pcall(f, ...) return pcall(f, ...) end
local _print = print
print = function(...) local t = {} for i = 1, select('#', ...) do t[#t + 1] = tostring(select(i, ...)) end msg(table.concat(t, ' ')) end

---------------------------------------------------------------------------
-- Boot
---------------------------------------------------------------------------
-- On-screen text/image objects: every method is a no-op.
local function widget() return setmetatable({}, { __index = function() return function() end end }) end
texts = { new = widget, destroy = function() end }
images = { new = widget, destroy = function() end }
package.loaded.texts, package.loaded.images = texts, images
-- Windower timers run on the virtual clock; scenarios move it with sim.advance().
coroutine.schedule = function(fn, delay)
    SIM.next_id = SIM.next_id + 1
    local token = { id = SIM.next_id }
    table.insert(SIM.queue, { at = SIM.now + (tonumber(delay) or 0), fn = fn, token = token, seq = SIM.next_id })
    return token
end
coroutine.sleep = function() end
coroutine.close = function(token)
    for i = #SIM.queue, 1, -1 do if SIM.queue[i].token == token then table.remove(SIM.queue, i) end end
end
local _clock0, _time0 = 1000, 1797040000
os.clock = function() return _clock0 + SIM.now end
os.time = function(t) if t then return _time0 end return _time0 + math.floor(SIM.now) end
_global = { pretarget_cast_delay = 0, precast_cast_delay = 0, cancel_spell = false, current_event = 'None' }
_settings = { debug_mode = false, demo_mode = false, show_swaps = false }
sets = {}   -- GearSwap creates this in the user environment before get_sets()
local ok, e = pcall(include, JOB .. '.lua')
if not ok then err('load ' .. JOB .. '.lua', e) end
if get_sets then
    ok, e = pcall(get_sets)
    if not ok then err('get_sets', e) end
else
    err('boot', 'job file defines no get_sets()')
end

---------------------------------------------------------------------------
-- Scenario: a file returning function(sim) run after boot
---------------------------------------------------------------------------
if SCENARIO and SCENARIO ~= '' then
    report.scenario = { name = SCENARIO:match('([^/]+)$'), checks = {}, failures = {}, errors = {} }
    local sc = report.scenario
    local api = {}
    function api.advance(sec)
        local target = SIM.now + sec
        while true do
            table.sort(SIM.queue, function(a, b) if a.at == b.at then return a.seq < b.seq end return a.at < b.at end)
            local nxt = SIM.queue[1]
            if not nxt or nxt.at > target then break end
            table.remove(SIM.queue, 1)
            SIM.now = nxt.at
            local ok2, e2 = pcall(nxt.fn)
            if not ok2 then sc.errors[#sc.errors + 1] = string.format('t=%.1f scheduled: %s', SIM.now, tostring(e2)) end
        end
        SIM.now = target
    end
    function api.fire(name, ...)
        for _, fn in ipairs(SIM.handlers[name] or {}) do
            local ok2, e2 = pcall(fn, ...)
            if not ok2 then sc.errors[#sc.errors + 1] = string.format('t=%.1f event %s: %s', SIM.now, name, tostring(e2)) end
        end
    end
    function api.call(fn, ...)
        local ok2, e2 = pcall(fn, ...)
        if not ok2 then sc.errors[#sc.errors + 1] = string.format('t=%.1f call: %s', SIM.now, tostring(e2)) end
        return ok2, e2
    end
    function api.command(text)   -- like typing //gs c <text>
        local args = {}
        for w in text:gmatch('%S+') do args[#args + 1] = w end
        return api.call(self_command, args)
    end
    function api.inputs(filter)
        local out = {}
        for _, i in ipairs(SIM.inputs) do if not filter or i.cmd:find(filter, 1, true) then out[#out + 1] = i end end
        return out
    end
    function api.clear() SIM.inputs = {}; SIM.equips = {} end
    function api.equipped(set) for _, e in ipairs(SIM.equips) do if e == set then return true end end return false end
    function api.check(cond, label)
        sc.checks[#sc.checks + 1] = label
        if not cond then sc.failures[#sc.failures + 1] = label end
        return cond
    end
    function api.now() return SIM.now end
    function api.messages() return report.messages end   -- everything printed to the chat log so far
    function api.pending() return #SIM.queue end
    api.report = report
    api.dir = SCENARIO:match('^(.*)/[^/]+$') or '.'
    local chunk, e3 = loadfile(SCENARIO)
    if not chunk then sc.errors[#sc.errors + 1] = 'load: ' .. tostring(e3)
    else
        local ok3, fn = pcall(chunk)
        if ok3 and type(fn) == 'function' then api.call(fn, api) else sc.errors[#sc.errors + 1] = 'scenario: ' .. tostring(fn) end
    end
    sc.inputs = {}
    for _, i in ipairs(SIM.inputs) do sc.inputs[#sc.inputs + 1] = string.format('%.1f %s', i.t, i.cmd) end
end

-- Error messages Sel prints instead of raising (optional_include, gear file pcall)
for _, m in ipairs(report.messages) do
    if m:match('%.lua:%d+:') or m:match('attempt to') then report.errors[#report.errors + 1] = 'printed: ' .. m end
end

---------------------------------------------------------------------------
-- Collect
---------------------------------------------------------------------------
local SLOTSET = {}
for _, s in ipairs(slots) do SLOTSET[s] = true end
for k in pairs(slot_alias) do SLOTSET[k] = true end

local function item_name(v)
    if type(v) == 'string' then return v end
    if type(v) == 'table' then return v.name or '?' end
    return tostring(v)
end

local function walk(t, path, depth, stack)
    if depth > 10 or stack[t] then return end
    stack[t] = true
    local items, children = {}, {}
    for k, v in pairs(t) do
        if type(k) == 'string' and SLOTSET[k] then
            items[#items + 1] = (slot_alias[k] or k) .. '=' .. item_name(v)
        elseif type(k) == 'number' and (type(v) == 'string' or (type(v) == 'table' and v.name)) then
            -- an item with no slot (eg {"Chaac Belt"}): GearSwap ignores it, so report it as a problem
            items[#items + 1] = 'NO_SLOT=' .. item_name(v)
        elseif type(v) == 'table' and not v.name then
            children[#children + 1] = k
        end
    end
    table.sort(items)
    report.sets[#report.sets + 1] = { path = path, items = items }
    table.sort(children, function(a, b) return tostring(a) < tostring(b) end)
    for _, k in ipairs(children) do
        local seg = (type(k) == 'string' and k:match('^[%a_][%w_]*$')) and ('.' .. k) or ('[' .. string.format('%q', tostring(k)) .. ']')
        walk(t[k], path .. seg, depth + 1, stack)
    end
    stack[t] = nil
end
if type(sets) == 'table' then walk(sets, 'sets', 0, {}) end

if type(state) == 'table' then
    for name, m in pairs(state) do
        if type(m) == 'table' and m.value ~= nil and name ~= 'Buff' then
            local opts = {}
            if m._track and m._track._class == 'Mode' then
                for i = 1, (m._track._count or 0) do opts[#opts + 1] = tostring(m[i]) end
            end
            if #opts == 0 then for i = 1, 40 do if m[i] == nil then break end opts[#opts + 1] = tostring(m[i]) end end
            report.states[#report.states + 1] = { name = name, value = tostring(m.value), options = opts }
        end
    end
    table.sort(report.states, function(a, b) return a.name < b.name end)
end

for _, h in ipairs({ 'user_job_setup', 'character_user_job_setup', 'user_setup', 'character_setup', 'extra_user_setup',
                     'init_gear_sets', 'select_default_macro_book', 'user_job_lockstyle', 'user_job_tick',
                     'user_job_self_command', 'user_job_buff_change', 'user_job_precast', 'user_job_post_precast',
                     'user_job_midcast', 'user_job_post_midcast', 'user_job_aftercast', 'user_job_customize_idle_set',
                     'user_job_customize_melee_set', 'user_job_state_change', 'user_unload' }) do
    if type(_G[h]) == 'function' then report.hooks[#report.hooks + 1] = h end
end
-- Calls in the character's own files to functions that don't exist after boot.
report.undefined_calls = {}
local LUA_BUILTIN = { ['function'] = true, ['if'] = true, ['elseif'] = true, ['while'] = true, ['until'] = true,
                      ['return'] = true, ['and'] = true, ['or'] = true, ['not'] = true, ['local'] = true, ['in'] = true }
for _, rel in ipairs(report.includes) do
    if rel:match('^chars/') then
        local f = io.open(SRC .. '/' .. rel, 'rb')
        local text = f:read('*a'); f:close()
        local locals = {}
        for name in text:gmatch('function%s+([%a_][%w_]*)%s*%(') do locals[name] = true end
        for name in text:gmatch('local%s+([%a_][%w_]*)%s*=') do locals[name] = true end
        local seen = {}
        for lead, name in text:gmatch('([^%w_%.:])([%a_][%w_]*)%s*%(') do
            if not LUA_BUILTIN[name] and not locals[name] and not seen[name] and type(_G[name]) ~= 'function'
               and not (type(_G[name]) == 'table' and getmetatable(_G[name]) and getmetatable(_G[name]).__call) then
                seen[name] = true
                report.undefined_calls[#report.undefined_calls + 1] = rel .. ': ' .. name
            end
        end
    end
end

-- Every global function after boot, for undefined_calls.py.
if os.getenv('SIM_DUMP_GLOBALS') then
    local f = io.open(os.getenv('SIM_DUMP_GLOBALS'), 'w')
    for k, v in pairs(_G) do if type(v) == 'function' or (type(v) == 'table' and getmetatable(v) and getmetatable(v).__call) then f:write(k, '\n') end end
    for k in pairs(string) do f:write(k, '\n') end
    f:close()
end

-- Gear-file contract (GSX-Core): what the modules read from this character's gear files, and whether it is there.
report.contract = {}
if type(core) == 'table' and core.contract and core.contract.check then
    report.blank = core.blank and core.blank.active or false
    for _, r in ipairs(core.contract.check(JOB)) do
        report.contract[#report.contract + 1] = { path = r.entry.path, level = r.entry.level, present = r.present }
    end
end

if type(gear) == 'table' then
    for k, v in pairs(gear) do report.gear_vars[#report.gear_vars + 1] = k .. '=' .. item_name(v) end
    table.sort(report.gear_vars)
end

---------------------------------------------------------------------------
-- JSON out
---------------------------------------------------------------------------
local function enc(v)
    local t = type(v)
    if t == 'table' then
        if #v > 0 or next(v) == nil then
            local o = {} for _, x in ipairs(v) do o[#o + 1] = enc(x) end return '[' .. table.concat(o, ',') .. ']'
        end
        local o = {}
        for k, x in pairs(v) do o[#o + 1] = string.format('%q', tostring(k)) .. ':' .. enc(x) end
        return '{' .. table.concat(o, ',') .. '}'
    elseif t == 'string' then
        return '"' .. v:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', ''):gsub('\t', ' '):gsub('[%c]', '') .. '"'
    else
        return tostring(v)
    end
end
local f = assert(io.open(OUT, 'w'))
f:write(enc(report))
f:close()
if report.scenario then
    local sc = report.scenario
    _print(string.format('%s %s %s: %d/%d checks passed, %d errors%s', CHAR, JOB, sc.name, #sc.checks - #sc.failures, #sc.checks,
        #sc.errors + #report.errors, (#sc.failures + #sc.errors + #report.errors == 0) and '  PASS' or '  FAIL'))
    for _, f in ipairs(sc.failures) do _print('    failed: ' .. f) end
    for _, e in ipairs(sc.errors) do _print('    error:  ' .. e) end
    for _, e in ipairs(report.errors) do _print('    boot:   ' .. e) end
else
    _print(string.format('%s %s: %d errors, %d sets, %d states', CHAR, JOB, #report.errors, #report.sets, #report.states))
end
