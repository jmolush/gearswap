--[[
Eis-Core: the core runtime that sits beside Selindrile's libraries.

Loaded from User-Globals.lua (so every character and job gets it). It never edits Sel's code; it attaches
through the extra_user_* hooks Sel calls and that nothing else uses.

  core.on / core.emit      event bus fed by game packets and Sel's hooks
  core.settings            modes saved per character and job, restored on load
  core.seq                 step sequencer: each step waits for a game event, not a clock
  core.trace               "why did I equip that": gs c why / gs c trace
  core.primary             one key for Normal / DT / Acc (PrimaryMode)
  core.pdl                 High Buff (PDL) layer: Off / On / Auto

Commands (gs c ...):
  why                      print the equip trail of your last action
  trace                    toggle printing every equip as it happens
  pdl                      print PDL state and why
  settings save|reset      save now / forget saved modes for this job
  seq stop                 cancel the running sequence
]]

core = core or {}
core.version = '2026.12.1'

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

function core.emit(name, ...)
	local list = core.handlers[name]
	if not list then return end
	for _, fn in ipairs({unpack(list)}) do
		local ok, err = pcall(fn, ...)
		if not ok then msg('handler error on '..name..': '..tostring(err)) end
	end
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
		if act.category == 8 then
			if act.param == 28787 then core.emit('interrupted') else core.emit('cast_start', first and first.actions[1] and first.actions[1].param, target_id) end
		elseif act.category == 4 then core.emit('cast_done', act.param, target_id)
		elseif act.category == 6 then core.emit('ja_done', act.param, target_id)
		elseif act.category == 3 then core.emit('ws_done', act.param, target_id)
		elseif act.category == 2 then core.emit('ra_done', first and #first.actions or 0, target_id)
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
	windower.raw_register_event('action', function(act) core.handle_action(act) end)
	windower.raw_register_event('target change', function(index) core.emit('target_changed', index) end)
	windower.raw_register_event('zone change', function(new_id, old_id) core.emit('zone', new_id, old_id) end)
end

-- Sel's hooks feed the bus too (these names are free for us: Sel calls them, nobody defines them).
function extra_user_buff_change(buff, gain, eventArgs) core.emit('buff', buff, gain) end
function extra_user_status_change(new, old, eventArgs) core.emit('status', new, old) end

---------------------------------------------------------------------------------------------------
-- Saved settings: modes per character + job, written on change, restored on load
---------------------------------------------------------------------------------------------------
core.settings = core.settings or {}
core.settings.saved_states = S{'PrimaryMode','OffenseMode','HybridMode','WeaponskillMode','CastingMode','IdleMode',
	'RangedMode','PhysicalDefenseMode','MagicalDefenseMode','ResistDefenseMode','Weapons','ElementalMode',
	'PDLMode','QuickDrawMode','ExtraMeleeMode','Passive','TreasureMode','LuzafRing','CompensatorMode','RollMode'}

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
	local keys = {}
	for k in pairs(core.settings.snapshot()) do keys[#keys + 1] = k end
	table.sort(keys)
	local snap = core.settings.snapshot()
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
	core.dead = true
	for token in pairs(core.timers) do pcall(coroutine.close, token) end
	core.timers = {}
	if sc_chain then sc_chain = nil end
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
-- PrimaryMode: one key for Normal / DT / Acc, mapped onto Sel's OffenseMode + HybridMode
---------------------------------------------------------------------------------------------------
core.primary = core.primary or {}
core.primary.skip_jobs = S{'PLD', 'RUN'}

local has_option = core.has_option

-- DT uses the job's own DT-type hybrid mode (first of DT, PDT, DTLite, MDT), then OffenseMode DT, and
-- for jobs with neither (WAR, DRK, mages) your physical defense set. Leaving DT releases what DT set.
core.primary.dt_names = {'DT', 'PDT', 'DTLite', 'MDT'}

function core.primary.release_dt()
	if core.primary.dt_via_defense and state.DefenseMode and state.DefenseMode.value == 'Physical' then
		state.DefenseMode:reset()
	end
	core.primary.dt_via_defense = false
end

function core.primary.apply(value)
	if value ~= 'DT' then core.primary.release_dt() end
	if value == 'Normal' then
		if has_option(state.OffenseMode, 'Normal') then state.OffenseMode:set('Normal') end
		if has_option(state.HybridMode, 'Normal') then state.HybridMode:set('Normal') end
	elseif value == 'DT' then
		for _, name in ipairs(core.primary.dt_names) do
			if has_option(state.HybridMode, name) then
				state.HybridMode:set(name)
				if has_option(state.OffenseMode, 'Normal') then state.OffenseMode:set('Normal') end
				return
			end
		end
		if has_option(state.OffenseMode, 'DT') then
			state.OffenseMode:set('DT')
		elseif state.DefenseMode then
			state.DefenseMode:set('Physical')
			core.primary.dt_via_defense = true
		end
	elseif value == 'Acc' then
		if has_option(state.OffenseMode, 'Acc') then state.OffenseMode:set('Acc') end
		if has_option(state.HybridMode, 'Normal') then state.HybridMode:set('Normal') end
	end
end

function core.primary.setup()
	if core.primary.skip_jobs:contains(player.main_job) then
		state.PrimaryMode = nil
		return
	end
	state.PrimaryMode = M{['description'] = 'Primary Mode', 'Normal', 'DT', 'Acc'}
end

---------------------------------------------------------------------------------------------------
-- PDL (High Buff) layer
--   Off / On / Auto. Auto: any two of { 4+ songs, 2+ rolls, Geomancer support }.
--   Geomancer support detection arrives in Phase 5; until then core.pdl.geo_support() returns false.
--   Sets: sets.engaged.PDL, sets.engaged.<Offense>.PDL, sets.precast.WS['Name'].PDL, sets.precast.WS.PDL,
--         sets.midcast.RA.PDL. Missing variants fall back to the normal set. DT slots always win.
---------------------------------------------------------------------------------------------------
core.pdl = core.pdl or {songs = 4, rolls = 2, hold = 5, active = false, reason = '', off_since = nil}

core.pdl.song_buffs = S{'Minuet','March','Madrigal','Minne','Paeon','Ballad','Mambo','Etude','Carol','Prelude',
	'Hymnus','Aubade','Pastoral','Operetta','Capriccio','Round','Gavotte','Fantasia','Mazurka','Scherzo','Sirvente',
	'Dirge','Honor March','Aria of Passion'}

function core.pdl.counts()
	local songs, rolls = 0, 0
	for name, n in pairs(buffactive) do
		if type(name) == 'string' and type(n) == 'number' and name == name:lower() then
			-- buffactive holds both 'Minuet' and 'minuet'; count each buff once, via its lower-case key
			local proper = nil
			for s in core.pdl.song_buffs:it() do if s:lower() == name then proper = s break end end
			if proper then songs = songs + n
			elseif name:endswith(' roll') then rolls = rolls + 1 end
		end
	end
	return songs, rolls
end

function core.pdl.geo_support() return false end

function core.pdl.qualifies()
	local songs, rolls = core.pdl.counts()
	local met, why = 0, {}
	if songs >= core.pdl.songs then met = met + 1; why[#why + 1] = songs..' songs' end
	if rolls >= core.pdl.rolls then met = met + 1; why[#why + 1] = rolls..' rolls' end
	if core.pdl.geo_support() then met = met + 1; why[#why + 1] = 'Geomancer' end
	return met >= 2, table.concat(why, ', '), songs, rolls
end

function core.pdl.update()
	if not state.PDLMode then return false end
	local mode = state.PDLMode.value
	local was = core.pdl.active
	if mode == 'Off' then core.pdl.active, core.pdl.reason = false, 'off'
	elseif mode == 'On' then core.pdl.active, core.pdl.reason = true, 'forced on'
	else
		local ok, why = core.pdl.qualifies()
		if ok then
			core.pdl.active, core.pdl.reason, core.pdl.off_since = true, why, nil
		elseif core.pdl.active then
			core.pdl.off_since = core.pdl.off_since or os.clock()
			if os.clock() - core.pdl.off_since >= core.pdl.hold then
				core.pdl.active, core.pdl.reason, core.pdl.off_since = false, 'buffs dropped', nil
			end
		end
	end
	if was ~= core.pdl.active then
		msg('PDL '..(core.pdl.active and 'ON' or 'OFF')..' ('..core.pdl.reason..')')
		return true
	end
	return false
end

local function variant(base, key)
	return type(base) == 'table' and type(base[key]) == 'table' and base[key] or nil
end

-- The DT layer to re-apply on top of PDL so DT slots are never given up.
local function dt_layer()
	if state.DefenseMode and state.DefenseMode.value ~= 'None' then
		return sets.defense and sets.defense[state[state.DefenseMode.value..'DefenseMode'].value]
	end
	if state.HybridMode and state.HybridMode.value ~= 'Normal' then
		local off = state.OffenseMode and state.OffenseMode.value
		return variant(variant(sets.engaged, off), state.HybridMode.value) or variant(sets.engaged, state.HybridMode.value)
	end
end

function core.pdl.melee(meleeSet)
	if not core.pdl.active then return meleeSet end
	local off = state.OffenseMode and state.OffenseMode.value
	local pdl = variant(variant(sets.engaged, off), 'PDL') or variant(sets.engaged, 'PDL')
	if not pdl then return meleeSet end
	local out = set_combine(meleeSet, pdl)
	local dt = dt_layer()
	if dt then out = set_combine(out, dt) end
	return out
end

function core.pdl.weaponskill(spell)
	if not core.pdl.active or not sets.precast or not sets.precast.WS then return end
	local pdl = variant(sets.precast.WS[spell.english], 'PDL') or variant(sets.precast.WS, 'PDL')
	if pdl then equip(pdl) end
end

function core.pdl.ranged()
	if not core.pdl.active or not sets.midcast or not sets.midcast.RA then return end
	local pdl = variant(sets.midcast.RA, 'PDL')
	if pdl then equip(pdl) end
end

function core.pdl.status()
	local ok, why, songs, rolls = core.pdl.qualifies()
	msg(('PDL %s, mode %s. Songs %d/%d, rolls %d/%d, Geomancer %s. Reason: %s'):format(
		core.pdl.active and 'ON' or 'OFF', state.PDLMode and state.PDLMode.value or '-', songs, core.pdl.songs,
		rolls, core.pdl.rolls, core.pdl.geo_support() and 'yes' or 'no', core.pdl.reason))
end

---------------------------------------------------------------------------------------------------
-- Wiring into Sel's hooks
---------------------------------------------------------------------------------------------------
function extra_user_setup()
	core.primary.setup()
	state.PDLMode = M{['description'] = 'PDL Mode', 'Off', 'On', 'Auto'}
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

	-- Keys: F9 cycles Normal / DT / Acc (PLD and RUN keep F9 on OffenseMode); Ctrl+Alt+F9 cycles PDL.
	if state.PrimaryMode then send_command('bind f9 gs c cycle PrimaryMode') else send_command('bind f9 gs c cycle OffenseMode') end
	send_command('bind ^!f9 gs c cycle PDLMode')

	core.settings.loading = true
	local restored = core.settings.load()
	core.settings.loading = false
	if state.PrimaryMode then core.primary.apply(state.PrimaryMode.value) end
	if restored > 0 then msg(('restored %d saved modes for %s %s'):format(restored, player.name, player.main_job)) end

	-- Save whenever Sel reports a mode change.
	if not core.settings.wrapped and type(state_change) == 'function' then
		core.settings.wrapped = true
		local raw_state_change = state_change
		state_change = function(field, new, old, ...)
			if field == 'Primary Mode' then core.primary.apply(new) end
			local r = raw_state_change(field, new, old, ...)
			if field == 'PDL Mode' then core.pdl.update() end
			core.settings.save_soon()
			return r
		end
	end
end

function extra_user_customize_melee_set(meleeSet)
	return core.pdl.melee(meleeSet)
end

function extra_user_precast(spell, spellMap, eventArgs) core.trace.begin(spell.english or 'action') end

function extra_user_post_precast(spell, spellMap, eventArgs)
	if spell.type == 'WeaponSkill' then core.pdl.weaponskill(spell) end
end

-- F9 = Acc also means enfeebling accuracy: debuffs (never damage spells) get their .Acc override.
-- Lookup: .Acc on sets.midcast[spell], [spellMap], [skill] (first non-empty wins); if none, .Resistant the same way.
core.primary.enfeeble_maps = S{'ElementalEnfeeble', 'MndEnfeebles', 'IntEnfeebles', 'SongDebuff', 'EnfeeblingNinjutsu', 'Stun', 'Absorb'}

function core.primary.is_enfeeble(spell, spellMap)
	if spell.action_type ~= 'Magic' then return false end
	if spell.skill == 'Enfeebling Magic' then return true end
	if spellMap and core.primary.enfeeble_maps:contains(spellMap) then return true end
	if spell.skill == 'Singing' and spell.targets and spell.targets.Enemy then return true end
	return false
end

local function non_empty(t) return type(t) == 'table' and next(t) ~= nil and t or nil end

function core.primary.enfeeble_acc(spell, spellMap)
	if not (state.PrimaryMode and state.PrimaryMode.value == 'Acc') then return end
	if not core.primary.is_enfeeble(spell, spellMap) then return end
	local mid = sets.midcast or {}
	for _, variant_name in ipairs({'Acc', 'Resistant'}) do
		for _, key in ipairs({spell.english, spellMap, spell.skill}) do
			local base = key and mid[key]
			local acc = type(base) == 'table' and non_empty(base[variant_name])
			if acc then equip(acc) return acc end
		end
	end
end

function extra_user_post_midcast(spell, spellMap, eventArgs)
	-- COR and RNG layer ranged gear themselves (core.ranged.layer); other jobs get PDL here.
	if spell.action_type == 'Ranged Attack' and not core.ranged.layered then core.pdl.ranged() end
	core.ranged.layered = false
	core.primary.enfeeble_acc(spell, spellMap)
end

function extra_user_tick()
	if core.pdl.update() and not midaction() and player.status == 'Engaged' then
		send_command('gs c update')
	end
	return false
end

---------------------------------------------------------------------------------------------------
-- Ranged engine (COR and RNG): aftermath per gun, shot tracking, and one fixed layer order.
--
-- Midcast layers for a ranged attack, applied by the job file through core.ranged.layer(spell):
--   Sel base set (sets.midcast.RA[gun][RangedMode]...)  ->  PDL (sets.midcast.RA.PDL, when PDL is on)
--   ->  Aftermath (below)  ->  the job's buff layers (Triple Shot, Double Shot, True Shot, Barrage...)
-- so Triple Shot / Quad Shot gear is never overwritten by a later generic layer.
--
-- Aftermath sets, most specific first (gun name as the game shows it, level as Lv1 / Lv2 / Lv3):
--   sets.midcast.RA.Aftermath['Death Penalty'].Lv3   (also .Lv1 / .Lv2)
--   sets.midcast.RA.Aftermath['Death Penalty']        (any level)
-- An aftermath only counts while the gun that earned it is still equipped.
---------------------------------------------------------------------------------------------------
core.ranged = core.ranged or {}

-- What each gun's aftermath does (BG Wiki). Display only; gear choice comes from your sets.
core.ranged.guns = {
	['Death Penalty'] = {kind = 'Mythic',   ws = 'Leaden Salute', am = {'Ranged Accuracy+', 'Ranged Attack+', 'occasionally double (40%) or triple (20%) damage'}},
	['Armageddon']    = {kind = 'Empyrean', ws = 'Wildfire',      am = {'chance of triple damage', '40% chance of triple damage', '50% chance of triple damage'}},
	['Fomalhaut']     = {kind = 'Aeonic',   ws = 'Last Stand',    am = {'skillchain / burst +3-4%', 'skillchain / burst +5-9%', 'skillchain / burst +10%'}},
	['Earp']          = {kind = 'Prime',    ws = 'Terminus'},
	['Gastraphetes']  = {kind = 'Mythic',   ws = 'Trueflight',    am = {'Ranged Accuracy+', 'Ranged Attack+', 'occasionally double or triple damage'}},
	['Annihilator']   = {kind = 'Relic',    ws = 'Coronach',      am = {'Ranged Attack+10%, Enmity-25'}},
	['Yoichinoyumi']  = {kind = 'Relic',    ws = 'Namas Arrow',   am = {'Ranged Accuracy+30, Snapshot+5'}},
	['Gandiva']       = {kind = 'Empyrean', ws = "Jishnu's Radiance", am = {'30% chance of triple damage', '40% chance of triple damage', '50% chance of triple damage'}},
	['Fail-Not']      = {kind = 'Aeonic',   ws = 'Apex Arrow',    am = {'skillchain / burst +3-4%', 'skillchain / burst +5-9%', 'skillchain / burst +10%'}},
}

local function gun() return player and player.equipment and player.equipment.range end

-- Current aftermath: level (1-3, or 0 for a plain 'Aftermath'), the gun it belongs to; nil if none applies.
function core.ranged.aftermath()
	local level
	if buffactive['Aftermath: Lv.3'] then level = 3
	elseif buffactive['Aftermath: Lv.2'] then level = 2
	elseif buffactive['Aftermath: Lv.1'] then level = 1
	elseif buffactive['Aftermath'] then level = 0
	else return nil end
	local g = gun()
	if not g or g == 'empty' then return nil end
	if core.ranged.am_gun and core.ranged.am_gun ~= g then return nil end
	return level, g
end

function core.ranged.aftermath_set()
	local level, g = core.ranged.aftermath()
	if not level then return nil end
	local root = sets.midcast and sets.midcast.RA and sets.midcast.RA.Aftermath
	local per_gun = type(root) == 'table' and root[g]
	if type(per_gun) ~= 'table' then return nil end
	local mode = state.RangedMode and state.RangedMode.value
	local lv = level > 0 and per_gun['Lv'..level]
	if type(lv) == 'table' then
		return type(lv[mode]) == 'table' and lv[mode] or lv
	end
	return type(per_gun[mode]) == 'table' and per_gun[mode] or per_gun
end

-- Called by COR / RNG job_post_midcast before their own buff layers.
function core.ranged.layer(spell)
	core.ranged.layered = true
	if core.pdl.active then core.pdl.ranged() end
	local am = core.ranged.aftermath_set()
	if am then equip(am) end
end

-- Remember which gun earned the aftermath; forget it when the aftermath ends.
core.on('buff', function(buff, gain)
	if type(buff) ~= 'string' or not buff:startswith('Aftermath') then return end
	if gain then core.ranged.am_gun = gun()
	elseif not (buffactive['Aftermath'] or buffactive['Aftermath: Lv.1'] or buffactive['Aftermath: Lv.2'] or buffactive['Aftermath: Lv.3']) then
		core.ranged.am_gun = nil
	end
end)

-- Shot tracking: each ranged attack's packet carries one action per projectile, so 2 = Double Shot,
-- 3 = Triple Shot, 4 = Quad Shot (Lanun Gants with Triple Shot up).
core.ranged.names = {[2] = 'Double Shot', [3] = 'Triple Shot', [4] = 'Quad Shot'}
core.ranged.log = false
function core.ranged.reset()
	core.ranged.stats = {}
	core.ranged.last = nil
end
core.ranged.reset()

function core.ranged.bucket()
	local key = (gun() or '?')..(buffactive['Triple Shot'] and ' + Triple Shot' or buffactive['Double Shot'] and ' + Double Shot' or '')
	local b = core.ranged.stats[key]
	if not b then b = {shots = 0, counts = {}}; core.ranged.stats[key] = b end
	return b, key
end

core.on('ra_done', function(hits)
	hits = tonumber(hits) or 0
	if hits < 1 then return end
	local b = core.ranged.bucket()
	b.shots = b.shots + 1
	b.counts[hits] = (b.counts[hits] or 0) + 1
	core.ranged.last = hits
	if core.ranged.log and core.ranged.names[hits] then msg(core.ranged.names[hits]..'!') end
end)

function core.ranged.report()
	local any = false
	for key, b in pairs(core.ranged.stats) do
		any = true
		local parts = {}
		for n = 2, 4 do
			if b.counts[n] then parts[#parts + 1] = ('%s %d (%.0f%%)'):format(core.ranged.names[n], b.counts[n], 100 * b.counts[n] / b.shots) end
		end
		msg(('%s: %d shots. %s'):format(key, b.shots, #parts > 0 and table.concat(parts, ', ') or 'no multi-shots'))
	end
	if not any then msg('no ranged attacks recorded yet') end
	local level, g = core.ranged.aftermath()
	if level then
		local info = core.ranged.guns[g]
		local text = info and info.am and info.am[math.max(level, 1)]
		msg(('Aftermath %s on %s%s%s'):format(level > 0 and 'Lv.'..level or '', g, text and ': '..text or '',
			core.ranged.aftermath_set() and ' (aftermath set on)' or ' (no aftermath set for this gun)'))
	end
end

---------------------------------------------------------------------------------------------------
-- Ammo restock (COR and RNG): what to keep stocked is chosen by AmmoMode (Ctrl+F7), not only by the gun.
--   Auto   = ammo_plan[<Weapons value>] from the gear file if given, else gear.RAbullet, plus gear.MAbullet
--            when the gun has a magic WS (Death Penalty: Leaden Salute, Armageddon: Wildfire);
--            only bullets a pouch or gun can make
--   Chrono / Living / Both = those bullets whatever gun is equipped        Off = nothing
-- Sources, in order: the gun in hand if it makes that ammo (never swaps guns: that costs TP), then its pouch.
-- Out of combat only (same as Sel). `gs c ammo` = status, `gs c ammo now` = restock now (ignores combat).
---------------------------------------------------------------------------------------------------
core.ammo = core.ammo or {}
core.ammo.magic_ws_guns = {['Death Penalty'] = true, ['Armageddon'] = true}
core.ammo.fixed = {
	Chrono = {'Chrono Bullet'},
	Living = {'Living Bullet'},
	Both   = {'Chrono Bullet', 'Living Bullet'},
}

local function makeable(ammo)
	local eq = data and data.equipment
	return eq and ammo and ((eq.rema_ammo_pouch_of and eq.rema_ammo_pouch_of[ammo]) or (eq.rema_ammo_weapon_of and eq.rema_ammo_weapon_of[ammo])) and true or false
end

function core.ammo.wanted()
	local mode = state.AmmoMode and state.AmmoMode.value or 'Auto'
	if mode == 'Off' then return {} end
	if core.ammo.fixed[mode] then return core.ammo.fixed[mode] end
	local plan = type(ammo_plan) == 'table' and state.Weapons and ammo_plan[state.Weapons.value]
	if type(plan) == 'table' then return plan end
	local list, seen = {}, {}
	local function add(a) if a and not seen[a] and makeable(a) then seen[a] = true; list[#list + 1] = a end end
	-- A job can supply its own Auto list (RNG: what the equipped weapon shoots).
	if type(core.ammo.auto) == 'function' then
		for _, a in ipairs(core.ammo.auto() or {}) do add(a) end
		return list
	end
	-- Stock what you shoot, plus the magic WS bullet when the gun has a magic WS (Leaden Salute, Wildfire).
	local range = player and player.equipment and player.equipment.range
	add(gear and gear.RAbullet)
	if core.ammo.magic_ws_guns[range] then add(gear and gear.MAbullet) end
	return list
end

local function threshold(ammo)
	if type(ammostock) == 'table' then return ammostock[ammo] or 98 end
	return tonumber(ammostock) or 98
end

-- The source that would restock `ammo` right now: 'gun', 'pouch', or nil plus a reason.
function core.ammo.source(ammo)
	local eq = data.equipment
	local range = player.equipment.range
	if eq.rema_ammo_weapon_of[ammo] == range then
		local u = get_usable_item(range)
		if u and u.usable then return 'gun', range end
	end
	local pouch = eq.rema_ammo_pouch_of[ammo]
	if pouch and item_available(pouch) then
		local u = get_usable_item(pouch)
		if u and u.next_use_time and (u.next_use_time + 18000 - os.time()) < 10 then return 'pouch', pouch end
		return nil, pouch..' not ready'
	end
	return nil, pouch and ('no '..pouch) or 'nothing makes it'
end

-- Returns true when it started a restock (so the tick waits), like Sel's check_ammo.
function core.ammo.check(force)
	if not (state.AutoAmmoMode and state.AutoAmmoMode.value) then return false end
	if useItem or not player.equipment.range or world.in_mog_house then return false end
	if in_combat and not force then return false end
	for _, ammo in ipairs(core.ammo.wanted()) do
		if count_total_ammo(ammo) < threshold(ammo) then
			local kind, name = core.ammo.source(ammo)
			if kind == 'gun' then
				windower.chat.input("/item '"..name.."' <me>")
				add_to_chat(217, "You're low on "..ammo..", using "..name..".")
				add_tick_delay(2)
				return true
			elseif kind == 'pouch' then
				add_to_chat(217, "You're low on "..ammo..", using "..name..".")
				useItem = true
				useItemName = name
				useItemSlot = 'waist'
				return true
			end
		end
	end
	return false
end

function core.ammo.status()
	local list = core.ammo.wanted()
	msg('Ammo mode: '..tostring(state.AmmoMode and state.AmmoMode.value)..(#list == 0 and ' (nothing to restock)' or ''))
	for _, ammo in ipairs(list) do
		local kind, why = core.ammo.source(ammo)
		msg(('  %s: %d / %d, next source: %s'):format(ammo, count_total_ammo(ammo), threshold(ammo), kind and (kind..' ('..why..')') or tostring(why)))
	end
end

function user_self_command(commandArgs, eventArgs)
	local cmd = commandArgs[1] and commandArgs[1]:lower()
	if cmd == 'why' then core.trace.why()
	elseif cmd == 'trace' then core.trace.enabled = not core.trace.enabled; msg('trace '..(core.trace.enabled and 'on' or 'off'))
	elseif cmd == 'pdl' then core.pdl.status()
	elseif cmd == 'ammo' then
		if commandArgs[2] and commandArgs[2]:lower() == 'now' then
			if not core.ammo.check(true) then msg('ammo: nothing to restock right now') end
		else core.ammo.status() end
	elseif cmd == 'shots' then
		local sub = commandArgs[2] and commandArgs[2]:lower()
		if sub == 'reset' then core.ranged.reset(); msg('shot counts cleared')
		elseif sub == 'log' then core.ranged.log = not core.ranged.log; msg('multi-shot messages '..(core.ranged.log and 'on' or 'off'))
		else core.ranged.report() end
	elseif cmd == 'settings' then
		local sub = commandArgs[2] and commandArgs[2]:lower()
		if sub == 'save' then msg(core.settings.save() and 'saved' or 'could not save')
		elseif sub == 'reset' then os.remove(core.settings.path()); msg('saved modes cleared for this job')
		else msg('gs c settings save | reset') end
	elseif cmd == 'seq' and commandArgs[2] and commandArgs[2]:lower() == 'stop' then
		if not core.seq.stop('stopped by you') then msg('nothing running') end
	else
		return
	end
	eventArgs.handled = true
end
