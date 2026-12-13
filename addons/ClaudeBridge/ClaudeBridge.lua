--[[
ClaudeBridge v1: lets Claude run allowlisted console commands in this FFXI instance and read the result.

How it works: a file mailbox in this addon's folder, one folder per character.
  mail/<Character>/in/<seq>.cmd     line 1: the command; optional line 2: "capture=3 shot=1"
  mail/<Character>/out/<seq>.json   what ran (or why not), chat seen in the next few seconds, a snapshot
  mail/<Character>/status.json      heartbeat every 5 s (online, job, zone, bridge on/off)

Safety:
  * Off every time it loads. //cb on  |  //cb off  |  //cb status
  * Automation commands (Silmaril, autocor, AutoMB, autoSC, Singer, CurePlease, and gs c commands that act)
    stay blocked until you run //cb automation on (off again: //cb automation off).
  * Everything not on the allowlist is refused and reported back as blocked.
  * Every command it runs is echoed in your chat log.
Spec: docs/claude-bridge.md in the gearswap repo.
--]]

_addon.name = 'ClaudeBridge'
_addon.author = 'Alacrious'  -- lint: names ok (author credit)
_addon.version = '1.0.1'
_addon.commands = {'cb', 'claudebridge'}

local ok_res, res = pcall(require, 'resources')
if not ok_res then res = nil end

local bridge = {
	enabled = false,
	automation = false,
	poll_every = 0.5,    -- seconds between mailbox checks
	beat = 5,            -- seconds between heartbeats
	capture = 3,         -- default seconds of chat captured after a command
	last_poll = 0,
	last_beat = 0,
	running = nil,       -- the command whose output is being captured
	queue = {},
	loaded_here = {},    -- addons loaded/unloaded through the bridge this session
}

---------------------------------------------------------------------------------------------------
-- Allowlist
---------------------------------------------------------------------------------------------------
-- gs c verbs that only change or show modes (tier A). Any other gs c command acts in game (tier C).
local gs_c_safe = {
	cycle = true, cycleback = true, set = true, toggle = true, reset = true, unset = true,
	update = true, why = true, trace = true, pdl = true, shots = true, settings = true,
	showset = true, display = true,
}
-- Folders that must never be loaded or unloaded through the bridge.
local never_touch = {
	gearswap_2025 = 'a second copy of GearSwap: loading both double-swaps gear',
	eisenzahn = 'a folder of gear files, not an addon',  -- lint: names ok (a stray folder in Windower/addons)
	claudebridge = 'unloading the bridge would cut the connection; do it yourself in game',
	luacore = 'unloading LuaCore stops every addon',
}
local automation_heads = {
	sm = true, silmaril = true, cor = true, amb = true, automb = true, asc = true, autosc = true,
	autoskillchain = true, sing = true, singer = true, cpaddon = true,
}

local function trim(s) return (s:gsub('^%s+', ''):gsub('%s+$', '')) end

-- Returns tier ('A', 'B', 'C') or nil plus a reason.
function bridge.classify(raw)
	local cmd = trim(raw or ''):gsub('^//', ''):gsub('^/console%s+', '')
	cmd = trim(cmd)
	local low = cmd:lower()
	if low == '' then return nil, 'empty command' end
	if low:find('[;\n\r]') then return nil, 'one command per message (no ; or line breaks)' end
	local words = {}
	for w in low:gmatch('%S+') do words[#words + 1] = w end
	local head, second = words[1], words[2]

	if head == 'gs' or head == 'gearswap' then
		if second == 'reload' or second == 'showswaps' or second == 'debugmode' then return 'A', nil, cmd end
		if second == 'validate' or second == 'export' then return 'A', nil, cmd end
		if (second == 'load' or second == 'l') and words[3] and #words == 3 then return 'A', nil, cmd end
		if second == 'equip' and words[3] then return 'A', nil, cmd end
		if second == 'c' and words[3] then
			if gs_c_safe[words[3]] then return 'A', nil, cmd end
			if words[3] == 'ammo' and (#words == 3) then return 'A', nil, cmd end
			return 'C', nil, cmd
		end
		if second == 'org' or second == 'organizer' then return nil, 'gs org moves items' end
		return nil, 'that gs command is not on the allowlist'
	end
	if head == 'screenshot' then
		if #words == 1 or (#words <= 3 and (second == 'png' or second == 'jpg' or second == 'hide')) then return 'A', nil, cmd end
		return nil, 'screenshot takes only png/jpg and hide'
	end
	if head == 'lua' then
		local verb, name = second, words[3]
		if (verb == 'load' or verb == 'l' or verb == 'unload' or verb == 'u' or verb == 'reload' or verb == 'r') and name and #words == 3 then
			if never_touch[name] then return nil, never_touch[name] end
			return 'B', nil, cmd
		end
		if verb == 'list' then return 'A', nil, cmd end
		return nil, 'only lua load / unload / reload <addon> (and lua list) are allowed'
	end
	if (head == 'load' or head == 'unload' or head == 'reload') and second and #words == 2 then
		if never_touch[second] then return nil, never_touch[second] end
		return 'B', nil, cmd
	end
	if automation_heads[head] then return 'C', nil, cmd end
	return nil, 'not on the allowlist'
end

---------------------------------------------------------------------------------------------------
-- Files
---------------------------------------------------------------------------------------------------
local function json_escape(s)
	return (tostring(s):gsub('[%c"\\]', function(c)
		local map = {['"'] = '\\"', ['\\'] = '\\\\', ['\n'] = '\\n', ['\r'] = '\\r', ['\t'] = '\\t'}
		return map[c] or string.format('\\u%04x', c:byte())
	end))
end

local function to_json(v)
	local t = type(v)
	if t == 'table' then
		if #v > 0 or next(v) == nil then
			local parts = {}
			for _, x in ipairs(v) do parts[#parts + 1] = to_json(x) end
			return '[' .. table.concat(parts, ',') .. ']'
		end
		local keys, parts = {}, {}
		for k in pairs(v) do keys[#keys + 1] = tostring(k) end
		table.sort(keys)
		for _, k in ipairs(keys) do parts[#parts + 1] = '"' .. json_escape(k) .. '":' .. to_json(v[k]) end
		return '{' .. table.concat(parts, ',') .. '}'
	elseif t == 'number' or t == 'boolean' then
		return tostring(v)
	elseif v == nil then
		return 'null'
	end
	return '"' .. json_escape(v) .. '"'
end

local function write_file(path, text)
	local tmp = path .. '.tmp'
	local f = io.open(tmp, 'w')
	if not f then return false end
	f:write(text)
	f:close()
	os.remove(path)
	return os.rename(tmp, path)
end

local function read_file(path)
	local f = io.open(path, 'r')
	if not f then return nil end
	local text = f:read('*a')
	f:close()
	return text
end

local function ensure_dir(path)
	if not windower.dir_exists(path) then windower.create_dir(path) end
end

function bridge.paths()
	local p = windower.ffxi.get_player()
	if not p or not p.name then return nil end
	local base = windower.addon_path .. 'mail/' .. p.name .. '/'
	return {base = base, inbox = base .. 'in/', outbox = base .. 'out/', status = base .. 'status.json', name = p.name}
end

---------------------------------------------------------------------------------------------------
-- Snapshot of this character
---------------------------------------------------------------------------------------------------
local function item_name(id)
	if not id or id == 0 then return 'empty' end
	local it = res and res.items[id]
	return it and it.en or ('item ' .. id)
end

function bridge.snapshot()
	local snap = {}
	local p = windower.ffxi.get_player()
	if p then
		snap.name = p.name
		snap.job = (p.main_job or '?') .. (p.main_job_level and tostring(p.main_job_level) or '') .. '/' .. (p.sub_job or '?')
		snap.status = p.status
		snap.hpp, snap.tp = p.vitals and p.vitals.hpp, p.vitals and p.vitals.tp
		local buffs = {}
		for _, id in ipairs(p.buffs or {}) do
			if id ~= 255 then buffs[#buffs + 1] = res and res.buffs[id] and res.buffs[id].en or tostring(id) end
		end
		snap.buffs = buffs
	end
	local info = windower.ffxi.get_info()
	if info then snap.zone = res and res.zones[info.zone] and res.zones[info.zone].en or tostring(info.zone) end
	local items = windower.ffxi.get_items()
	if items and items.equipment then
		local eq = {}
		for _, slot in ipairs({'main', 'sub', 'range', 'ammo', 'head', 'neck', 'left_ear', 'right_ear', 'body', 'hands',
				'left_ring', 'right_ring', 'back', 'waist', 'legs', 'feet'}) do
			local index, bag = items.equipment[slot], items.equipment[slot .. '_bag']
			if index and index > 0 then
				local entry = windower.ffxi.get_items(bag, index)
				eq[slot] = item_name(entry and entry.id)
			else
				eq[slot] = 'empty'
			end
		end
		snap.equipment = eq
	end
	return snap
end

---------------------------------------------------------------------------------------------------
-- Running commands
---------------------------------------------------------------------------------------------------
local function respond(paths, job, extra)
	local out = {seq = job.seq, cmd = job.cmd, received = job.received, finished = os.time()}
	for k, v in pairs(extra) do out[k] = v end
	write_file(paths.outbox .. job.seq .. '.json', to_json(out))
end

local function parse_options(line)
	local opts = {}
	for k, v in (line or ''):gmatch('(%w+)=(%w+)') do opts[k:lower()] = v end
	return opts
end

function bridge.handle(paths, job)
	if not bridge.enabled then
		respond(paths, job, {status = 'refused', reason = 'bridge is off (//cb on in game)'})
		return
	end
	local tier, reason, cmd = bridge.classify(job.cmd)
	if not tier then
		respond(paths, job, {status = 'blocked', reason = reason})
		windower.add_to_chat(167, '[ClaudeBridge] blocked: ' .. job.cmd .. ' (' .. reason .. ')')
		return
	end
	if tier == 'C' and not bridge.automation then
		respond(paths, job, {status = 'blocked', tier = 'C', reason = 'automation commands are off (//cb automation on in game)'})
		windower.add_to_chat(167, '[ClaudeBridge] blocked (automation off): ' .. job.cmd)
		return
	end
	windower.add_to_chat(207, '[ClaudeBridge] ' .. cmd)
	local low = cmd:lower()
	local verb, name = low:match('^lua%s+(%a+)%s+(%S+)$')
	if verb and name then bridge.loaded_here[name] = (verb == 'load' or verb == 'l' or verb == 'reload' or verb == 'r') end
	bridge.running = {
		job = job, paths = paths, tier = tier, chat = {},
		until_t = os.clock() + (tonumber(job.opts.capture) or bridge.capture),
		shot = job.opts.shot == '1' or job.opts.shot == 'yes',
	}
	windower.send_command(cmd)
end

function bridge.finish()
	local r = bridge.running
	bridge.running = nil
	local extra = {status = 'ran', tier = r.tier, chat = r.chat, snapshot = bridge.snapshot()}
	if r.shot then
		windower.send_command('screenshot png')
		extra.screenshot_requested = os.time()
	end
	respond(r.paths, r.job, extra)
end

function bridge.poll()
	local paths = bridge.paths()
	if not paths then return end
	ensure_dir(windower.addon_path .. 'mail/')
	ensure_dir(paths.base); ensure_dir(paths.inbox); ensure_dir(paths.outbox)
	local now = os.clock()

	if now - bridge.last_beat >= bridge.beat then
		bridge.last_beat = now
		local snap = bridge.snapshot()
		local loaded = {}
		for k, v in pairs(bridge.loaded_here) do loaded[k] = v end
		write_file(paths.status, to_json({name = paths.name, time = os.time(), enabled = bridge.enabled,
			automation = bridge.automation, job = snap.job, zone = snap.zone, version = _addon.version,
			busy = bridge.running ~= nil, changed_by_bridge = loaded}))
	end

	if bridge.running then
		if os.clock() >= bridge.running.until_t then bridge.finish() end
		return
	end

	local files = windower.get_dir(paths.inbox) or {}
	local seqs = {}
	for _, f in ipairs(files) do
		local n = f:match('^(%d+)%.cmd$')
		if n then seqs[#seqs + 1] = tonumber(n) end
	end
	if #seqs == 0 then return end
	table.sort(seqs)
	local seq = seqs[1]
	local path = paths.inbox .. seq .. '.cmd'
	local text = read_file(path) or ''
	os.remove(path)
	local line1, line2 = text:match('^([^\r\n]*)\r?\n?([^\r\n]*)')
	bridge.handle(paths, {seq = seq, cmd = trim(line1 or ''), opts = parse_options(line2), received = os.time()})
end

---------------------------------------------------------------------------------------------------
-- Events and in-game commands
---------------------------------------------------------------------------------------------------
windower.register_event('prerender', function()
	local now = os.clock()
	if now - bridge.last_poll < bridge.poll_every then return end
	bridge.last_poll = now
	local ok, err = pcall(bridge.poll)
	if not ok then
		-- report each distinct error at most once per 30 s: this runs twice a second
		local key = tostring(err)
		bridge.errors = bridge.errors or {}
		if not bridge.errors[key] or now - bridge.errors[key] >= 30 then
			bridge.errors[key] = now
			windower.add_to_chat(167, '[ClaudeBridge] error: ' .. key)
		end
	end
end)

windower.register_event('incoming text', function(original, modified, mode)
	local r = bridge.running
	if r and #r.chat < 60 then
		local text = (original or ''):gsub('\30.', ''):gsub('\31.', ''):gsub('[%c]', ' ')
		r.chat[#r.chat + 1] = trim(text)
	end
end)

windower.register_event('addon command', function(cmd, arg)
	cmd = (cmd or 'status'):lower()
	arg = arg and arg:lower()
	if cmd == 'on' then
		bridge.enabled = true
		windower.add_to_chat(207, '[ClaudeBridge] ON: Claude can send allowlisted commands. //cb off to stop.')
	elseif cmd == 'off' then
		bridge.enabled = false
		windower.add_to_chat(207, '[ClaudeBridge] OFF.')
	elseif cmd == 'automation' then
		bridge.automation = (arg == 'on')
		windower.add_to_chat(207, '[ClaudeBridge] automation commands ' .. (bridge.automation and 'ALLOWED' or 'blocked') .. '.')
	else
		windower.add_to_chat(207, ('[ClaudeBridge] v%s: %s, automation %s. Allowed: gs reload/load/validate/equip/showswaps, gs c cycle/set/toggle/why..., screenshot, lua load/unload/reload <addon>, load/unload <plugin>.')
			:format(_addon.version, bridge.enabled and 'ON' or 'OFF', bridge.automation and 'allowed' or 'blocked'))
	end
end)

return bridge
