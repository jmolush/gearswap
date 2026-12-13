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

os.execute('rm -rf "' .. root .. '"')
print(('---- ClaudeBridge: %d passed, %d failed'):format(pass, fail))
os.exit(fail == 0 and 0 or 1)
