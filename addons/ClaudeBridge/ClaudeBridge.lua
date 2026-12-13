--[[
ClaudeBridge: lets Claude run allowlisted console commands in this FFXI instance and read the result.

How it works: a file mailbox in this addon's folder, one folder per character.
  mail/<Character>/in/<seq>.cmd     line 1: the command; optional line 2: "capture=3 shot=1"
  mail/<Character>/out/<seq>.json   what ran (or why not), chat seen in the next few seconds, a snapshot
  mail/<Character>/status.json      heartbeat every 5 s (online, job, zone, bridge on/off)

Safety:
  * Off every time it loads. //cb on  |  //cb off  |  //cb status
  * Automation commands (Silmaril, autocor, AutoMB, autoSC, Singer, CurePlease, and gs c commands that act)
    stay blocked until you run //cb automation on (off again: //cb automation off).
  * Addon commands (Bidder, craft, Dimmer, findAll, pointwatch, checkparam) must match registry.json word for
    word; anything else for those addons is refused.
  * Auction house purchases stay blocked until you run //cb ah on. An order (@ah buy) bids once per interval,
    checks gil and the item count after each bid, and stops on the first bid that doesn't buy at its top price,
    when gil can't cover the next bid, when inventory is full, when you zone, or on //cb stop.
  * Everything not on the allowlist is refused and reported back as blocked.
  * Every command it runs is echoed in your chat log.
Spec: docs/claude-bridge.md in the gearswap repo.
--]]

_addon.name = 'ClaudeBridge'
_addon.author = 'Alacrious'  -- lint: names ok (author credit)
_addon.version = '1.1.0'
_addon.commands = {'cb', 'claudebridge'}

local ok_res, res = pcall(require, 'resources')
if not ok_res then res = nil end

local bridge = {
	enabled = false,
	automation = false,
	ah = false,          -- auction house purchases (//cb ah on)
	order = nil,         -- the running @ah order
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

---------------------------------------------------------------------------------------------------
-- Registry: the exact commands each supported addon takes (registry.json, shared with Claude's side)
---------------------------------------------------------------------------------------------------
-- A small JSON reader for registry.json (objects, arrays, strings, numbers, true/false/null).
function bridge.json_decode(text)
	local pos = 1
	local function err(what) error(('registry.json: %s at character %d'):format(what, pos)) end
	local function ws() pos = text:find('[^%s]', pos) or #text + 1 end
	local value
	local function str()
		local out, i = {}, pos + 1
		while true do
			local c = text:sub(i, i)
			if c == '' then err('unfinished string') end
			if c == '"' then pos = i + 1 return table.concat(out) end
			if c == '\\' then
				local n = text:sub(i + 1, i + 1)
				local map = {['"'] = '"', ['\\'] = '\\', ['/'] = '/', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t'}
				if map[n] then out[#out + 1] = map[n]; i = i + 2
				elseif n == 'u' then out[#out + 1] = string.char(tonumber(text:sub(i + 2, i + 5), 16) % 256); i = i + 6
				else err('bad escape') end
			else out[#out + 1] = c; i = i + 1 end
		end
	end
	value = function()
		ws()
		local c = text:sub(pos, pos)
		if c == '{' then
			local obj = {}
			pos = pos + 1; ws()
			if text:sub(pos, pos) == '}' then pos = pos + 1 return obj end
			while true do
				ws(); if text:sub(pos, pos) ~= '"' then err('expected a key') end
				local k = str(); ws()
				if text:sub(pos, pos) ~= ':' then err('expected :') end
				pos = pos + 1
				obj[k] = value(); ws()
				local d = text:sub(pos, pos); pos = pos + 1
				if d == '}' then return obj elseif d ~= ',' then err('expected , or }') end
			end
		elseif c == '[' then
			local arr = {}
			pos = pos + 1; ws()
			if text:sub(pos, pos) == ']' then pos = pos + 1 return arr end
			while true do
				arr[#arr + 1] = value(); ws()
				local d = text:sub(pos, pos); pos = pos + 1
				if d == ']' then return arr elseif d ~= ',' then err('expected , or ]') end
			end
		elseif c == '"' then return str()
		elseif text:sub(pos, pos + 3) == 'true' then pos = pos + 4 return true
		elseif text:sub(pos, pos + 4) == 'false' then pos = pos + 5 return false
		elseif text:sub(pos, pos + 3) == 'null' then pos = pos + 4 return nil
		else
			local num = text:match('^-?%d+%.?%d*[eE]?[-+]?%d*', pos)
			if not num or num == '' then err('unexpected input') end
			pos = pos + #num
			return tonumber(num)
		end
	end
	local v = value()
	return v
end

function bridge.load_registry(path)
	local f = io.open(path or (windower.addon_path .. 'registry.json'), 'r')
	if not f then return nil, 'registry.json is missing' end
	local text = f:read('*a'); f:close()
	local ok, reg = pcall(bridge.json_decode, text)
	if not ok then return nil, tostring(reg) end
	return reg
end

-- Split a command the way Windower does: spaces separate words, "double quotes" group them (quotes removed).
function bridge.split(cmd)
	local words, i = {}, 1
	while i <= #cmd do
		local c = cmd:sub(i, i)
		if c:match('%s') then i = i + 1
		elseif c == '"' then
			local j = cmd:find('"', i + 1, true)
			if not j then return nil, 'unbalanced quotes' end
			words[#words + 1] = cmd:sub(i + 1, j - 1); i = j + 1
		else
			local j = cmd:find('[%s"]', i) or #cmd + 1
			words[#words + 1] = cmd:sub(i, j - 1); i = j
		end
	end
	return words
end

local function find_item(name)
	if not (res and res.items) then return nil end
	local low = name:lower()
	for _, it in pairs(res.items) do
		if (it.en and it.en:lower() == low) or (it.enl and it.enl:lower() == low) then return it end
	end
end

-- Check one value against its type in the registry. Returns true or nil, reason.
function bridge.check_arg(name, spec, value)
	local t = spec.type
	if t == 'int' then
		if not value:match('^%d+$') then return nil, name .. ' must be a whole number' end
		local n = tonumber(value)
		if (spec.min and n < spec.min) or (spec.max and n > spec.max) then
			return nil, ('%s must be between %s and %s'):format(name, tostring(spec.min), tostring(spec.max))
		end
	elseif t == 'enum' then
		for _, v in ipairs(spec.values or {}) do if v == value:lower() then return true end end
		return nil, name .. ' must be one of ' .. table.concat(spec.values or {}, ', ')
	elseif t == 'text' then
		if #value == 0 or #value > (spec.max or 40) then return nil, name .. ' is empty or too long' end
		if not value:match("^[%w%s'%.%+%*%(%)&,!/]+$") then return nil, name .. ' has characters that are not allowed' end
		for w in value:gmatch('%S+') do if w:sub(1, 1) == '-' then return nil, name .. ' may not have a word starting with -' end end
	elseif t == 'pattern' then
		if not value:match(spec.pattern) then return nil, name .. ' must look like ' .. (spec.example or spec.pattern) end
	elseif t == 'item' then
		local it = find_item(value)
		if not it then return nil, 'no item named ' .. value end
		if spec.auction and it.flags and (it.flags['No Auction'] or it.flags['Exclusive']) then
			return nil, it.en .. ' cannot be sold on the auction house'
		end
	else
		return nil, 'unknown argument type ' .. tostring(t)
	end
	return true
end

-- Match a command against one registry entry: the values, or nil and why.
local function match_entry(entry, words)
	local values, n = {}, #entry.words
	for i, tok in ipairs(entry.words) do
		local rest = tok:match('^{(%w+)%.%.%.}$')
		local name = rest or tok:match('^{(%w+)}$')
		if rest then
			if #words < i then return nil, 'missing ' .. rest end
			values[rest] = table.concat(words, ' ', i)
			n = #words
			break
		elseif name then
			if not words[i] then return nil, 'missing ' .. name end
			values[name] = words[i]
		elseif not words[i] or words[i]:lower() ~= tok:lower() then
			return nil, 'expected ' .. tok
		end
	end
	if #words ~= n then return nil, 'too many words' end
	for name, value in pairs(values) do
		local spec = entry.args and entry.args[name]
		if not spec then return nil, 'no type for ' .. name end
		local ok, why = bridge.check_arg(name, spec, value)
		if not ok then return nil, why end
	end
	return values
end

-- The registry entry a command matches: entry, values; or nil and the closest reason.
function bridge.registry_match(cmd)
	if not bridge.registry then return nil, bridge.registry_error or 'no registry loaded' end
	local words, err = bridge.split(cmd)
	if not words then return nil, err end
	local best
	for _, entry in ipairs(bridge.registry.commands or {}) do
		if entry.words[1]:lower() == (words[1] or ''):lower() then
			local values, why = match_entry(entry, words)
			if values then return entry, values end
			best = best or (entry.id .. ': ' .. why)
		end
	end
	return nil, 'does not match the registry' .. (best and (' (' .. best .. ')') or '')
end

bridge.registry, bridge.registry_error = bridge.load_registry()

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
	if bridge.registry and bridge.registry.heads and bridge.registry.heads[head] then
		local entry, values = bridge.registry_match(cmd)
		if not entry then return nil, values end
		return entry.tier, nil, cmd, entry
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
	if job.cmd:sub(1, 3):lower() == '@ah' then
		local result = bridge.ah_command(job.cmd)
		result.order = bridge.order_report()
		respond(paths, job, result)
		return
	end
	local tier, reason, cmd = bridge.classify(job.cmd)
	if not tier then
		respond(paths, job, {status = 'blocked', reason = reason})
		windower.add_to_chat(167, '[ClaudeBridge] blocked: ' .. job.cmd .. ' (' .. reason .. ')')
		return
	end
	if tier == 'AH' and not bridge.ah then
		respond(paths, job, {status = 'blocked', tier = 'AH', reason = 'auction house purchases are off (//cb ah on in game)'})
		windower.add_to_chat(167, '[ClaudeBridge] blocked (AH off): ' .. job.cmd)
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
			automation = bridge.automation, ah = bridge.ah, order = bridge.order and bridge.order.name or nil,
			job = snap.job, zone = snap.zone, version = _addon.version,
			busy = bridge.running ~= nil, changed_by_bridge = loaded}))
	end

	bridge.order_tick()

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
-- Auction house orders: @ah buy "<item>" <0|1> <price> [max=<gil>] [step=<gil>] [count=<n>] [every=<seconds>]
-- One Bidder bid per interval. After each bid (result_wait seconds) the item count and gil say whether it
-- bought. A bid that doesn't buy raises the price by step up to max; at max it stops the order.
---------------------------------------------------------------------------------------------------
bridge.result_wait = 4        -- seconds after a bid before checking whether it bought
bridge.min_every = 5          -- never bid more often than this

local function inventory()
	local items = windower.ffxi.get_items()
	return items or {}
end

local function item_count(id)
	local inv = inventory().inventory or {}
	local n = 0
	for _, it in ipairs(inv) do if it.id == id then n = n + (it.count or 1) end end
	return n
end

local function free_slots()
	local inv = inventory().inventory or {}
	local used = 0
	for _, it in ipairs(inv) do if it.id and it.id ~= 0 then used = used + 1 end end
	return (inv.max or 80) - used
end

local function gil() return inventory().gil or 0 end

function bridge.order_report()
	local o = bridge.order or bridge.last_order
	if not o then return nil end
	return {item = o.name, stack = o.stack, price = o.price, max = o.max, step = o.step, count = o.count,
		every = o.every, bought = o.bought, spent = o.spent, bids = o.bids, state = o.state, stopped = o.stopped}
end

local function order_write()
	local paths = bridge.paths()
	if paths then write_file(paths.base .. 'ah.json', to_json(bridge.order_report() or {})) end
end

local function order_say(text) windower.add_to_chat(207, '[ClaudeBridge] AH: ' .. text) end

function bridge.order_stop(reason)
	local o = bridge.order
	if not o then return false end
	o.state, o.stopped = 'stopped', reason
	bridge.last_order, bridge.order = o, nil
	order_say(('%s stopped: %s. Bought %d for %d gil.'):format(o.name, reason, o.bought, o.spent))
	order_write()
	return true
end

function bridge.ah_command(text)
	local words, err = bridge.split(trim(text))
	if not words then return {status = 'blocked', reason = err} end
	local verb = (words[2] or 'status'):lower()
	if verb == 'status' then return {status = 'ran'} end
	if verb == 'stop' then
		return {status = 'ran', reason = bridge.order_stop('stopped by Claude') and 'stopped' or 'no order running'}
	end
	if verb ~= 'buy' then return {status = 'blocked', reason = 'use @ah buy, @ah stop or @ah status'} end
	if not bridge.ah then return {status = 'blocked', tier = 'AH', reason = 'auction house purchases are off (//cb ah on in game)'} end
	if bridge.order then return {status = 'blocked', reason = 'an order is already running (@ah stop first)'} end
	local item, stack, price = words[3], words[4], words[5]
	if not (item and stack and price) then return {status = 'blocked', reason = 'expected @ah buy "<item>" <0|1> <price> [max= step= count= every=]'} end
	local opts = {}
	for i = 6, #words do
		local k, v = words[i]:match('^(%a+)=(%d+)$')
		if not k or not ({max = 1, step = 1, count = 1, every = 1})[k:lower()] then
			return {status = 'blocked', reason = 'unknown option ' .. words[i]}
		end
		opts[k:lower()] = tonumber(v)
	end
	-- The same checks as a single bid: through the registry
	local entry, why = bridge.registry_match(('bidder buy "%s" %s %s'):format(item, stack, price))
	if not entry or entry.id ~= 'bidder.buy' then return {status = 'blocked', reason = why or 'not a bid'} end
	local it = find_item(item)
	local o = {
		id = it.id, name = it.en, stack = tonumber(stack), price = tonumber(price),
		max = opts.max or tonumber(price), step = opts.step or 0, count = opts.count or 999,
		every = math.max(opts.every or bridge.min_every, bridge.min_every),
		bought = 0, spent = 0, bids = 0, state = 'bid', next_at = os.clock(),
		zone = (windower.ffxi.get_info() or {}).zone,
	}
	if o.max < o.price then return {status = 'blocked', reason = 'max is below the starting price'} end
	if o.max > o.price and o.step <= 0 then return {status = 'blocked', reason = 'a max above the price needs step=<gil>'} end
	local ok, mwhy = bridge.check_arg('max', {type = 'int', min = 1, max = 999999999}, tostring(o.max))
	if not ok then return {status = 'blocked', reason = mwhy} end
	bridge.order = o
	order_say(('%s (%s) from %d up to %d gil, step %d, up to %d bought, every %d s. //cb stop to cancel.')
		:format(o.name, o.stack == 1 and 'stack' or 'single', o.price, o.max, o.step, o.count, o.every))
	order_write()
	return {status = 'ran', reason = 'order started'}
end

-- One step of the running order; called from poll.
function bridge.order_tick()
	local o = bridge.order
	if not o then return end
	local now = os.clock()
	if now < o.next_at then return end
	if not (bridge.enabled and bridge.ah) then return bridge.order_stop('purchases or the bridge were turned off') end
	local zone = (windower.ffxi.get_info() or {}).zone
	if zone ~= o.zone then return bridge.order_stop('zone changed') end
	if o.state == 'bid' then
		if o.bought >= o.count then return bridge.order_stop('bought all ' .. o.count) end
		if gil() < o.price then return bridge.order_stop(('not enough gil for %d'):format(o.price)) end
		if free_slots() < 1 then return bridge.order_stop('inventory is full') end
		o.before = {gil = gil(), count = item_count(o.id)}
		o.bids = o.bids + 1
		windower.send_command(('bidder buy "%s" %d %d'):format(o.name, o.stack, o.price))
		o.state, o.next_at = 'wait', now + bridge.result_wait
	elseif o.state == 'wait' then
		local got = item_count(o.id) - o.before.count
		local paid = o.before.gil - gil()
		if got > 0 then
			o.bought, o.spent = o.bought + 1, o.spent + math.max(paid, 0)
			order_say(('bought %s at %d (%d of %d)'):format(o.name, paid > 0 and paid or o.price, o.bought, o.count))
		elseif o.price < o.max then
			local from = o.price
			o.price = math.min(o.max, o.price + o.step)
			order_say(('no sale at %d; next bid %d'):format(from, o.price))
		else
			order_write()
			return bridge.order_stop(('no sale at %d, the top price'):format(o.price))
		end
		o.state, o.next_at = 'bid', now + math.max(o.every - bridge.result_wait, 1)
		order_write()
	end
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

windower.register_event('zone change', function() bridge.order_stop('zone changed') end)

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
	elseif cmd == 'ah' then
		bridge.ah = (arg == 'on')
		if not bridge.ah then bridge.order_stop('auction house purchases turned off') end
		windower.add_to_chat(207, '[ClaudeBridge] auction house purchases ' .. (bridge.ah and 'ALLOWED' or 'blocked') .. '.')
	elseif cmd == 'stop' then
		if not bridge.order_stop('stopped by you') then windower.add_to_chat(207, '[ClaudeBridge] no order running.') end
	else
		windower.add_to_chat(207, ('[ClaudeBridge] v%s: %s, automation %s, AH %s%s. Registry: %s.')
			:format(_addon.version, bridge.enabled and 'ON' or 'OFF', bridge.automation and 'allowed' or 'blocked',
				bridge.ah and 'allowed' or 'blocked', bridge.order and (', order: ' .. bridge.order.name) or '',
				bridge.registry and (#(bridge.registry.commands or {}) .. ' commands') or ('missing (' .. tostring(bridge.registry_error) .. ')')))
	end
end)

return bridge
