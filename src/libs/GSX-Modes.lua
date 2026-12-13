--[[
GSX-Modes: feature module on the GSX-Core bus (included by GSX-Core.lua).

  core.primary   F9 cycles Normal / DT / Acc (PrimaryMode), mapped onto Sel's OffenseMode / HybridMode /
                 DefenseMode. PLD and RUN keep F9 on OffenseMode. Acc also equips enfeebling .Acc overrides.
  core.pdl       High Buff (PDL) layer, Ctrl+Alt+F9: Off / On / Auto (any two of 4+ songs, 2+ rolls,
                 Geomancer support). DT slots always stay on top.
Commands: gs c pdl
]]
local msg = core.msg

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

-- Geomancer support: Fury on you and Frailty on your target (GSX-Combat core.geo).
function core.pdl.geo_support()
	if not core.geo then return false end
	local target = player and player.target and player.target.type == 'MONSTER' and player.target.id
	local frailty = target and core.geo.frailty(target)
	return core.geo.fury() and frailty and true or false
end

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

-- Why PDL is off in Auto, for gs c why: what it saw against what it needs (2 of the 3).
function core.pdl.auto_off_reason()
	local _, _, songs, rolls = core.pdl.qualifies()
	return ('PDL Auto: off (songs %d/%d, rolls %d/%d, Geomancer %s; needs 2 of 3)'):format(
		songs, core.pdl.songs, rolls, core.pdl.rolls, core.pdl.geo_support() and 'yes' or 'no')
end

local function pdl_label() return 'PDL on ('..(core.pdl.reason or '?')..')' end

function core.pdl.melee(meleeSet)
	if not core.pdl.active then
		if state.PDLMode and state.PDLMode.value == 'Auto' then core.because(core.pdl.auto_off_reason()) end
		return meleeSet
	end
	local off = state.OffenseMode and state.OffenseMode.value
	local own = variant(variant(sets.engaged, off), 'PDL')
	local pdl = own or variant(sets.engaged, 'PDL')
	if not pdl then core.because(pdl_label()..': no sets.engaged.PDL, nothing layered') return meleeSet end
	local out = set_combine(meleeSet, pdl)
	local dt = dt_layer()
	if dt then out = set_combine(out, dt) end
	core.because(pdl_label()..': sets.engaged.'..(own and off..'.' or '')..'PDL'..(dt and ', then your DT slots on top' or ''))
	return out
end

function core.pdl.weaponskill(spell)
	if not core.pdl.active or not sets.precast or not sets.precast.WS then return end
	local own = variant(sets.precast.WS[spell.english], 'PDL')
	core.use(own or variant(sets.precast.WS, 'PDL'), pdl_label()..(own and ' '..spell.english or ''))
end

function core.pdl.ranged()
	if not core.pdl.active or not sets.midcast or not sets.midcast.RA then return end
	core.use(variant(sets.midcast.RA, 'PDL'), pdl_label())
end

function core.pdl.status()
	local ok, why, songs, rolls = core.pdl.qualifies()
	msg(('PDL %s, mode %s. Songs %d/%d, rolls %d/%d, Geomancer %s. Reason: %s'):format(
		core.pdl.active and 'ON' or 'OFF', state.PDLMode and state.PDLMode.value or '-', songs, core.pdl.songs,
		rolls, core.pdl.rolls, core.pdl.geo_support() and 'yes' or 'no', core.pdl.reason))
end

---------------------------------------------------------------------------------------------------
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
			if acc then core.use(acc, 'F9 Acc: enfeebling .'..variant_name..' ('..tostring(key)..')') return acc end
		end
	end
end

---------------------------------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------------------------------
core.settings.track('PrimaryMode', 'PDLMode')

-- Gear-file inputs (gs c contract)
core.gear_input{path = 'sets.engaged.PDL', use = 'melee PDL layer (Ctrl+Alt+F9)', missing = 'no melee PDL layer'}
core.gear_input{path = 'sets.precast.WS.PDL', use = 'weaponskill PDL layer', missing = 'no WS PDL layer'}

core.on('setup', function()
	core.primary.setup()
	state.PDLMode = M{['description'] = 'PDL Mode', 'Off', 'On', 'Auto'}
	-- Keys: F9 cycles Normal / DT / Acc (PLD and RUN keep F9 on OffenseMode); Ctrl+Alt+F9 cycles PDL.
	if state.PrimaryMode then send_command('bind f9 gs c cycle PrimaryMode') else send_command('bind f9 gs c cycle OffenseMode') end
	send_command('bind ^!f9 gs c cycle PDLMode')
end)

core.on('settings_loaded', function()
	if state.PrimaryMode then core.primary.apply(state.PrimaryMode.value) end
end)

core.on('mode_changing', function(field, new)
	if field == 'Primary Mode' then core.primary.apply(new) end
end)

core.on('mode_changed', function(field)
	if field == 'PDL Mode' then core.pdl.update() end
end)

core.filter('melee_set', core.pdl.melee)

-- Dual Wield tiers: while you dual wield, layer sets.engaged.DW.DW<n> (the smallest that covers the Dual Wield
-- your gear must supply at your current haste; gs c haste). Not over DT, defense modes or PDL.
core.dw = {last = nil}
function core.dw.melee(meleeSet)
	if not (core.haste and state.CombatForm and state.CombatForm.value == 'DW') then return meleeSet end
	local skip = (state.DefenseMode and state.DefenseMode.value ~= 'None' and 'defense mode')
		or (state.PrimaryMode and state.PrimaryMode.value == 'DT' and 'F9 DT')
		or (core.pdl.active and 'PDL')
	if skip then core.because('Dual Wield tier: skipped ('..skip..')') return meleeSet end
	local tier, need = core.haste.tier()
	local why = ('magic haste %d/1024, gear must give %d%% DW'):format(core.haste.magic(), need)
	local layer = sets.engaged and sets.engaged.DW and rawget(sets.engaged.DW, tier)
	if layer then
		meleeSet = set_combine(meleeSet, layer)
		core.because('Dual Wield tier '..tier..' ('..why..')')
	else
		core.because('Dual Wield tier '..tier..' ('..why..'): no sets.engaged.DW.'..tier..', nothing layered')
	end
	return meleeSet
end
core.filter('melee_set', core.dw.melee)
core.gear_input{jobs = 'NIN DNC THF BLU WAR', path = 'sets.engaged.DW.DW11',
	use = 'Dual Wield tier sets (sets.engaged.DW.DW0 / DW11 / DW21 / DW31 / DW41 ...): gs c haste shows the one in use',
	missing = 'one dual wield set for every haste level'}

core.on('post_precast', function(spell)
	if spell.type == 'WeaponSkill' then core.pdl.weaponskill(spell) end
end)

core.on('post_midcast', function(spell, spellMap)
	core.primary.enfeeble_acc(spell, spellMap)
end)

core.on('tick', function()
	local changed = core.pdl.update()
	if core.haste and state.CombatForm and state.CombatForm.value == 'DW' then
		local tier = core.haste.tier()
		if tier ~= core.dw.last then core.dw.last = tier; changed = true end
	end
	if changed and not midaction() and player.status == 'Engaged' then
		send_command('gs c update')
	end
end)

core.command('pdl', function() core.pdl.status() end, 'PDL state and why')
