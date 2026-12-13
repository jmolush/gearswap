--[[
Eis-Core: the core runtime that sits beside Selindrile's libraries.

Loaded from User-Globals.lua (so every character and job gets it). It never edits Sel's code; it attaches
through the extra_user_* hooks Sel calls (defined ONLY here; a lint check enforces that) and turns them into
bus events that the feature modules subscribe to.

Core runtime (this file)
  core.on / emit / filter  event bus and filters, fed by game packets and Sel's hooks
  core.schedule / cancel   every delayed Lua callback; all cancelled when the file unloads
  core.settings            modes saved per character and job, restored on load (track() to add one)
  core.seq                 step sequencer: each step waits for a game event, not a clock
  core.trace               "why did I equip that": gs c why / gs c trace
  core.command             gs c <name> registry
Feature modules (included at the end)
  Eis-Modes.lua            F9 Normal / DT / Acc, enfeebling Acc overrides, PDL (High Buff)
  Eis-Ranged.lua           COR/RNG ranged layers, aftermath per gun, shot tracking, ammo restock

Bus events: setup, settings_loaded, mode_changing, mode_changed, precast, post_precast, post_midcast, tick,
buff, status, shutdown, and from the action packet: cast_start, cast_done, interrupted, ja_done, ws_done,
ra_done, sc_landed, tp_move; plus target_changed and zone. Filter: melee_set.
]]

core = core or {}
core.version = '2026.12.2'

local function msg(text) windower.add_to_chat(207, '[core] '..text) end

function core.has_option(s, value)
	return s ~= nil and s._track ~= nil and s._track._invert ~= nil and s._track._invert[value] ~= nil
end
core.msg = msg

---------------------------------------------------------------------------------------------------
-- Event bus
---------------------------------------------------------------------------------------------------
core.handlers = core.handlers or {}

function core.on(name, fn)
	core.handlers[name] = core.handlers[name] or {}
	table.insert(core.handlers[name], fn)
	return fn
end

function core.off(name, fn)
	local list = core.handlers[name]
	if not list then return end
	for i = #list, 1, -1 do if list[i] == fn then table.remove(list, i) end end
end

-- A failing handler is reported at most once per 30 seconds, so a bug in a handler that runs on every
-- action packet can't flood the chat log.
core.error_seen = core.error_seen or {}
local function report(where, err)
	local key = where..tostring(err)
	local now = os.clock()
	if core.error_seen[key] and now - core.error_seen[key] < 30 then return end
	core.error_seen[key] = now
	msg(where..': '..tostring(err))
end
core.report = report

function core.emit(name, ...)
	local list = core.handlers[name]
	if not list then return end
	for _, fn in ipairs({unpack(list)}) do
		local ok, err = pcall(fn, ...)
		if not ok then report('handler error on '..name, err) end
	end
end

-- Filters: each handler takes a value and returns the (possibly changed) value, in registration order.
core.filters = core.filters or {}
function core.filter(name, fn)
	core.filters[name] = core.filters[name] or {}
	table.insert(core.filters[name], fn)
	return fn
end
function core.apply_filters(name, value, ...)
	for _, fn in ipairs(core.filters[name] or {}) do
		local ok, out = pcall(fn, value, ...)
		if ok then value = out == nil and value or out else report('filter error on '..name, out) end
	end
	return value
end

-- Skillchain add-effect messages (level 1-3 and the alternate message range).
core.skillchain_names = {
	[288]='Light', [289]='Darkness', [290]='Gravitation', [291]='Fragmentation', [292]='Distortion',
	[293]='Fusion', [294]='Compression', [295]='Liquefaction', [296]='Induration', [297]='Reverberation',
	[298]='Transfixion', [299]='Scission', [300]='Detonation', [301]='Impaction',
	[385]='Light', [386]='Darkness', [387]='Gravitation', [388]='Fragmentation', [389]='Distortion',
	[390]='Fusion', [391]='Compression', [392]='Liquefaction', [393]='Induration', [394]='Reverberation',
	[395]='Transfixion', [396]='Scission', [397]='Detonation', [398]='Impaction',
	[767]='Radiance', [768]='Umbra', [769]='Radiance', [770]='Umbra',
}

-- Translate the parsed action packet into named events.
--   cast_start(spell_id, target_id)   cast_done(spell_id, target_id)   interrupted()
--   ja_done(ability_id, target_id)    ws_done(ws_id, target_id)        ra_done(hits, target_id)
--   sc_landed(target_id, name, actor_id)                                tp_move(actor_id, ability_id, target_id)
function core.handle_action(act)
	if not act or not act.targets then return end
	local me = player and player.id
	local first = act.targets[1]
	local target_id = first and first.id

	if act.actor_id == me then
		local actions = first and first.actions or {}
		if act.category == 8 then
			if act.param == 28787 then core.emit('interrupted') else core.emit('cast_start', actions[1] and actions[1].param, target_id) end
		elseif act.category == 4 then core.emit('cast_done', act.param, target_id)
		elseif act.category == 6 then core.emit('ja_done', act.param, target_id)
		elseif act.category == 3 then core.emit('ws_done', act.param, target_id)
		elseif act.category == 2 then core.emit('ra_done', #actions, target_id)
		end
	elseif act.category == 11 then
		core.emit('tp_move', act.actor_id, act.param, target_id)
	end

	for _, t in ipairs(act.targets) do
		for _, a in ipairs(t.actions or {}) do
			local name = a.has_add_effect ~= false and core.skillchain_names[a.add_effect_message]
			if name then core.emit('sc_landed', t.id, name, act.actor_id) end
		end
	end
end

if not core.events_registered then
	core.events_registered = true
	windower.raw_register_event('action', function(act)
		local ok, err = pcall(core.handle_action, act)
		if not ok then report('action packet', err) end
	end)
	windower.raw_register_event('target change', function(index) core.emit('target_changed', index) end)
	windower.raw_register_event('zone change', function(new_id, old_id) core.emit('zone', new_id, old_id) end)
end


---------------------------------------------------------------------------------------------------
-- Saved settings: modes per character + job, written on change, restored on load
---------------------------------------------------------------------------------------------------
core.settings = core.settings or {}
-- Sel's own modes are saved by default; modules and job files add theirs with core.settings.track(name, ...).
core.settings.saved_states = S{'OffenseMode','HybridMode','WeaponskillMode','CastingMode','IdleMode',
	'RangedMode','PhysicalDefenseMode','MagicalDefenseMode','ResistDefenseMode','Weapons','ElementalMode',
	'QuickDrawMode','ExtraMeleeMode','Passive','TreasureMode','LuzafRing','CompensatorMode','RollMode'}
function core.settings.track(...)
	for _, name in ipairs({...}) do core.settings.saved_states:add(name) end
end

function core.settings.path()
	return windower.addon_path..'data/'..player.name..'/settings/'..player.main_job:lower()..'.lua'
end

function core.settings.snapshot()
	local out = {}
	for name in core.settings.saved_states:it() do
		local s = state[name]
		if s and s.value ~= nil then out[name] = s.value end
	end
	return out
end

function core.settings.save()
	local path = core.settings.path()
	local dir = path:match('^(.*)[/\\][^/\\]+$')
	if windower.create_dir and dir and not windower.dir_exists(dir) then windower.create_dir(dir) end
	local f = io.open(path, 'w')
	if not f then return false end
	f:write('-- Saved by Eis-Core; safe to delete (gs c settings reset).\nreturn {\n')
	local snap = core.settings.snapshot()
	local keys = {}
	for k in pairs(snap) do keys[#keys + 1] = k end
	table.sort(keys)
	for _, k in ipairs(keys) do
		local v = snap[k]
		if type(v) == 'boolean' then f:write(('\t%s = %s,\n'):format(k, tostring(v)))
		else f:write(('\t%s = %q,\n'):format(k, tostring(v))) end
	end
	f:write('}\n')
	f:close()
	return true
end

-- Restore only values that are still valid options, so a renamed mode never breaks loading.
function core.settings.load()
	local f = io.open(core.settings.path(), 'r')
	if not f then return 0 end
	local text = f:read('*a')
	f:close()
	local chunk = loadstring(text)
	if not chunk then return 0 end
	local ok, data = pcall(chunk)
	if not ok or type(data) ~= 'table' then return 0 end
	local restored = 0
	for name, value in pairs(data) do
		local s = state[name]
		if s and core.settings.saved_states:contains(name) then
			local valid
			if s._track and s._track._type == 'boolean' then valid = type(value) == 'boolean'
			else valid = core.has_option(s, tostring(value)) end
			if valid and s.value ~= value then
				if type(value) == 'boolean' then s:set(value) else s:set(tostring(value)) end
				restored = restored + 1
			end
		end
	end
	return restored
end

---------------------------------------------------------------------------------------------------
-- Timers: every delayed Lua callback goes through core.schedule so it can be cancelled.
-- A callback that fires after GearSwap has unloaded this file (job change, //gs reload) can close the
-- game client with no error, so core.shutdown() cancels all of them when the file unloads.
---------------------------------------------------------------------------------------------------
core.timers = core.timers or {}
function core.schedule(fn, delay)
	local token
	token = coroutine.schedule(function()
		core.timers[token] = nil
		if core.dead then return end
		fn()
	end, delay)
	core.timers[token] = true
	return token
end
function core.cancel(token)
	if token and core.timers[token] then
		core.timers[token] = nil
		pcall(coroutine.close, token)
	end
end
function core.shutdown()
	core.emit('shutdown')
	core.dead = true
	for token in pairs(core.timers) do pcall(coroutine.close, token) end
	core.timers = {}
	core.seq.current = nil
end

core.settings.pending = false
function core.settings.save_soon()
	if core.settings.pending or core.settings.loading then return end
	core.settings.pending = true
	core.schedule(function()
		core.settings.pending = false
		core.settings.save()
	end, 2)
end

---------------------------------------------------------------------------------------------------
-- Sequencer: a list of steps; each step acts, then waits for an event (or a delay) before the next.
--   core.seq.run{ name = 'label', guard = function() return ok, reason end, on_abort = fn, on_done = fn,
--                 steps = { {act = '/ma "Stone" <t>', wait = 'cast_done', timeout = 8},
--                           {delay = 1.0},
--                           {act = function() ... end, wait = 'ja_done', match = function(id) return true end} } }
-- One sequence at a time. guard() is checked before every step; a step that does not see its event
-- within `timeout` seconds aborts the sequence.
---------------------------------------------------------------------------------------------------
core.seq = core.seq or {}
core.seq.current = nil

local function seq_cleanup(run)
	if run.listener then core.off(run.wait_event, run.listener) end
	if run.timer then core.cancel(run.timer) end
	run.listener, run.timer, run.wait_event = nil, nil, nil
end

function core.seq.stop(reason)
	local run = core.seq.current
	if not run then return false end
	seq_cleanup(run)
	core.seq.current = nil
	if run.on_abort then pcall(run.on_abort, reason) end
	msg((run.name or 'sequence')..' stopped: '..tostring(reason))
	return true
end

local function seq_next(run)
	if core.seq.current ~= run then return end
	seq_cleanup(run)
	run.index = run.index + 1
	local step = run.steps[run.index]
	if not step then
		core.seq.current = nil
		if run.on_done then pcall(run.on_done) end
		return
	end
	if run.guard then
		local ok, reason = run.guard(step)
		if not ok then return core.seq.stop(reason) end
	end
	if step.wait then
		run.wait_event = step.wait
		run.listener = core.on(step.wait, function(...)
			if core.seq.current ~= run then return end
			if step.match and not step.match(...) then return end
			if step.fail_on and step.fail_on(...) then return core.seq.stop(step.fail_reason or 'step failed') end
			seq_next(run)
		end)
		run.timer = core.schedule(function()
			if core.seq.current == run then core.seq.stop('timed out waiting for '..step.wait) end
		end, step.timeout or 10)
	elseif step.delay then
		run.timer = core.schedule(function() seq_next(run) end, step.delay)
	end
	if step.act then
		if type(step.act) == 'string' then windower.chat.input(step.act) else step.act(run) end
	end
	if not step.wait and not step.delay then seq_next(run) end
end

function core.seq.run(spec)
	if core.seq.current then
		msg('busy: '..(core.seq.current.name or 'sequence')..' is running (gs c seq stop)')
		return false
	end
	local run = {name = spec.name, steps = spec.steps or {}, guard = spec.guard, on_abort = spec.on_abort,
	             on_done = spec.on_done, index = 0}
	core.seq.current = run
	seq_next(run)
	return true
end

function core.seq.running() return core.seq.current ~= nil end

core.on('zone', function() if core.seq.current then core.seq.stop('zoned') end end)

---------------------------------------------------------------------------------------------------
-- Equip trace: records which function equipped what, per action.
---------------------------------------------------------------------------------------------------
core.trace = core.trace or {enabled = false, last = {}, current = {}, label = 'idle'}

local function set_summary(set)
	if type(set) ~= 'table' then return tostring(set) end
	local parts = {}
	for slot, item in pairs(set) do
		if type(slot) == 'string' then
			local name = type(item) == 'table' and (item.name or '?') or tostring(item)
			parts[#parts + 1] = slot..'='..name
		end
	end
	table.sort(parts)
	return table.concat(parts, ', ')
end

function core.trace.begin(label)
	if #core.trace.current > 0 then core.trace.last = core.trace.current end
	core.trace.current = {}
	core.trace.label = label
end

function core.trace.wrap_equip()
	if core.trace.wrapped or type(equip) ~= 'function' then return end
	core.trace.wrapped = true
	local raw_equip = equip
	equip = function(...)
		local info = debug.getinfo(2, 'nSl')
		local where = (info and (info.name or '?')..':'..(info.currentline or 0)) or '?'
		for i = 1, select('#', ...) do
			local s = select(i, ...)
			local line = where..'  '..set_summary(s)
			table.insert(core.trace.current, line)
			if core.trace.enabled then windower.add_to_chat(8, '[trace '..core.trace.label..'] '..line) end
		end
		return raw_equip(...)
	end
end

function core.trace.why()
	local list = #core.trace.current > 0 and core.trace.current or core.trace.last
	if #list == 0 then msg('nothing equipped yet') return end
	msg('equip trail for '..core.trace.label..':')
	for i, line in ipairs(list) do windower.add_to_chat(8, ('  %d. %s'):format(i, line)) end
end

---------------------------------------------------------------------------------------------------
-- Commands: gs c <name> ...  (modules register theirs with core.command)
---------------------------------------------------------------------------------------------------
core.commands = core.commands or {}
function core.command(name, fn, help)
	core.commands[name] = {fn = fn, help = help}
end

core.command('why', function() core.trace.why() end, 'equip trail of your last action')
core.command('trace', function()
	core.trace.enabled = not core.trace.enabled
	msg('trace '..(core.trace.enabled and 'on' or 'off'))
end, 'print every equip as it happens')
core.command('settings', function(args)
	local sub = args[2] and args[2]:lower()
	if sub == 'save' then msg(core.settings.save() and 'saved' or 'could not save')
	elseif sub == 'reset' then os.remove(core.settings.path()); msg('saved modes cleared for this job')
	else msg('gs c settings save | reset') end
end, 'save | reset saved modes for this job')
core.command('seq', function(args)
	if args[2] and args[2]:lower() == 'stop' then
		if not core.seq.stop('stopped by you') then msg('nothing running') end
	end
end, 'seq stop: cancel the running sequence')
core.command('core', function()
	local names = {}
	for name in pairs(core.commands) do names[#names + 1] = name end
	table.sort(names)
	msg('core '..core.version..' commands:')
	for _, name in ipairs(names) do windower.add_to_chat(8, '  gs c '..name..'  '..(core.commands[name].help or '')) end
end, 'list these commands')

---------------------------------------------------------------------------------------------------
-- Sel hooks -> bus. These are the only definitions of these names anywhere (lint-checked).
---------------------------------------------------------------------------------------------------
function extra_user_setup()
	core.trace.wrap_equip()

	-- Cancel every pending timer when this file unloads (job change, //gs reload).
	if type(file_unload) == 'function' and not core.unload_wrapped then
		core.unload_wrapped = true
		local raw_unload = file_unload
		file_unload = function(...)
			core.shutdown()
			return raw_unload(...)
		end
	end

	core.emit('setup')

	core.settings.loading = true
	local restored = core.settings.load()
	core.settings.loading = false
	core.emit('settings_loaded')
	if restored > 0 then msg(('restored %d saved modes for %s %s'):format(restored, player.name, player.main_job)) end

	-- Every mode change: modules hear it before and after Sel handles it, then it is saved.
	if not core.settings.wrapped and type(state_change) == 'function' then
		core.settings.wrapped = true
		local raw_state_change = state_change
		state_change = function(field, new, old, ...)
			core.emit('mode_changing', field, new, old)
			local r = raw_state_change(field, new, old, ...)
			core.emit('mode_changed', field, new, old)
			core.settings.save_soon()
			return r
		end
	end
end

function extra_user_customize_melee_set(meleeSet) return core.apply_filters('melee_set', meleeSet) end
function extra_user_precast(spell, spellMap, eventArgs)
	core.trace.begin(spell.english or 'action')
	core.emit('precast', spell, spellMap, eventArgs)
end
function extra_user_post_precast(spell, spellMap, eventArgs) core.emit('post_precast', spell, spellMap, eventArgs) end
function extra_user_post_midcast(spell, spellMap, eventArgs) core.emit('post_midcast', spell, spellMap, eventArgs) end
function extra_user_buff_change(buff, gain, eventArgs) core.emit('buff', buff, gain) end
function extra_user_status_change(new, old, eventArgs) core.emit('status', new, old) end
function extra_user_tick()
	core.emit('tick')
	return false
end

function user_self_command(commandArgs, eventArgs)
	local name = commandArgs[1] and commandArgs[1]:lower()
	local entry = name and core.commands[name]
	if not entry then return end
	entry.fn(commandArgs)
	eventArgs.handled = true
end

---------------------------------------------------------------------------------------------------
-- Feature modules
---------------------------------------------------------------------------------------------------
include('Eis-Modes.lua')
include('Eis-Ranged.lua')
