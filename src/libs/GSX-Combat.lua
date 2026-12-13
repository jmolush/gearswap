--[[
GSX-Combat (GearSwapX): what is happening to the mobs you fight. Feature module, included by GSX-Core.

  core.combat.mob(id)       per mob: name, last TP move and when, last skillchain and when (cleared on zoning)
  core.sc                   skillchain math (BG Wiki, Category:Skillchain and each property's page):
                            combinations, levels, magic burst elements
  core.sortie               Sortie bosses: which element to use and which to avoid, kept up to date from each
                            boss's TP moves; core.sortie.advice(mob) answers for the current fight
  gs c boss                 that advice for your target; gs c boss hand thunder|wind sets Leshonn/Gartell's hand

Elements use Sel's names (Lightning, not Thunder) so they match ElementalMode.
--]]

local function msg(text) windower.add_to_chat(207, '[core] '..text) end

---------------------------------------------------------------------------------------------------
-- Skillchain math
---------------------------------------------------------------------------------------------------
core.sc = core.sc or {}

-- Level 1 properties and their element
core.sc.element = {
	Transfixion = 'Light', Compression = 'Dark', Liquefaction = 'Fire', Scission = 'Earth',
	Reverberation = 'Water', Detonation = 'Wind', Induration = 'Ice', Impaction = 'Lightning',
}

-- What each skillchain lets you burst
core.sc.burst = {
	Transfixion = {'Light'}, Compression = {'Dark'}, Liquefaction = {'Fire'}, Scission = {'Earth'},
	Reverberation = {'Water'}, Detonation = {'Wind'}, Induration = {'Ice'}, Impaction = {'Lightning'},
	Fusion = {'Fire', 'Light'}, Fragmentation = {'Wind', 'Lightning'},
	Distortion = {'Ice', 'Water'}, Gravitation = {'Earth', 'Dark'},
	Light = {'Fire', 'Wind', 'Lightning', 'Light'}, Darkness = {'Ice', 'Earth', 'Water', 'Dark'},
}

core.sc.level = {
	Transfixion = 1, Compression = 1, Liquefaction = 1, Scission = 1, Reverberation = 1, Detonation = 1,
	Induration = 1, Impaction = 1,
	Fusion = 2, Fragmentation = 2, Distortion = 2, Gravitation = 2,
	Light = 3, Darkness = 3,
}

-- opener property -> closer property -> skillchain. The 19 level 1 combinations and the 8 level 2 ones.
core.sc.combo = {
	Transfixion   = {Compression = 'Compression', Reverberation = 'Reverberation', Scission = 'Distortion'},
	Compression   = {Transfixion = 'Transfixion', Detonation = 'Detonation'},
	Liquefaction  = {Scission = 'Scission', Impaction = 'Fusion'},
	Scission      = {Liquefaction = 'Liquefaction', Reverberation = 'Reverberation', Detonation = 'Detonation'},
	Reverberation = {Induration = 'Induration', Impaction = 'Impaction'},
	Detonation    = {Scission = 'Scission', Compression = 'Gravitation'},
	Induration    = {Compression = 'Compression', Reverberation = 'Fragmentation', Impaction = 'Impaction'},
	Impaction     = {Liquefaction = 'Liquefaction', Detonation = 'Detonation'},
	Gravitation   = {Fragmentation = 'Fragmentation', Distortion = 'Darkness'},
	Distortion    = {Fusion = 'Fusion', Gravitation = 'Darkness'},
	Fusion        = {Gravitation = 'Gravitation', Fragmentation = 'Light'},
	Fragmentation = {Distortion = 'Distortion', Fusion = 'Light'},
}

function core.sc.result(opener, closer)
	local row = core.sc.combo[opener]
	return row and row[closer]
end

function core.sc.bursts(skillchain, element)
	for _, e in ipairs(core.sc.burst[skillchain] or {}) do
		if e == element then return true end
	end
	return false
end

-- '{Fire}, {Light}' for party call-outs
function core.sc.burst_text(skillchain)
	local out = {}
	for _, e in ipairs(core.sc.burst[skillchain] or {}) do out[#out + 1] = '{'..e..'}' end
	return table.concat(out, ', ')
end

---------------------------------------------------------------------------------------------------
-- Combat tracker
---------------------------------------------------------------------------------------------------
core.combat = core.combat or {}
core.combat.mobs = {}

function core.combat.mob(id)
	if not id then return nil end
	local m = core.combat.mobs[id]
	if not m then
		local mob = windower.ffxi.get_mob_by_id(id)
		m = {id = id, name = mob and mob.name or '?'}
		core.combat.mobs[id] = m
	end
	return m
end

function core.combat.target_id()
	local t = player and player.target
	if t and t.type == 'MONSTER' then return t.id end
	local mob = windower.ffxi.get_mob_by_target('t')
	return mob and mob.spawn_type == 16 and mob.id or nil
end

---------------------------------------------------------------------------------------------------
-- Sortie bosses (BG Wiki: each boss's page, Aminon, Sortie Yourself Out)
---------------------------------------------------------------------------------------------------
core.sortie = core.sortie or {}

-- Element of each "blue proc" TP move, and the element that counters it (the boss's weakness after it).
core.sortie.counter_of = {Fire = 'Water', Water = 'Lightning', Ice = 'Fire', Earth = 'Wind', Lightning = 'Earth', Wind = 'Ice'}
core.sortie.blue_moves = {
	['Flaming Kick'] = 'Fire', ['Flashflood'] = 'Water', ['Icy Grasp'] = 'Ice',
	['Eroding Flesh'] = 'Earth', ['Fulminous Smash'] = 'Lightning',
}
core.sortie.aminon_moves = {
	['Demonfire'] = 'Fire', ['Torrential Pain'] = 'Water', ['Frozen Blood'] = 'Ice',
	['Ensepulcher'] = 'Earth', ['Ceaseless Surge'] = 'Lightning', ['Blast of Reticence'] = 'Wind',
}
-- Leshonn and Gartell: the element in their hand decides what hurts them. The third move of each hand
-- swaps it (Undulating Shockwave -> Wind hands, Shrieking Gale -> Thunder hands).
core.sortie.hand_moves = {
	['Zap'] = 'Thunder', ['Concussive Shock'] = 'Thunder', ['Undulating Shockwave'] = 'Thunder',
	['Chokehold'] = 'Wind', ['Tearing Gust'] = 'Wind', ['Shrieking Gale'] = 'Wind',
}
core.sortie.hand_swap = {['Undulating Shockwave'] = 'Wind', ['Shrieking Gale'] = 'Thunder'}
core.sortie.hand_use = {Thunder = 'Earth', Wind = 'Ice'}   -- 70% for that element, 5% for the rest

core.sortie.bosses = {
	Ghatjot   = {sector = 'A', use = 'Earth', avoid = {'Water'},
	             note = 'absorbs Water (so no Darkness, Distortion or Reverberation); Earth 85%, Dark 5%'},
	Dhartok   = {sector = 'E', use = 'Earth', avoid = {'Water'},
	             note = 'absorbs Water and retaliates (so no Darkness, Distortion or Reverberation); Earth 85%, Dark 5%'},
	Leshonn   = {sector = 'B', hands = true, no_helix = true,
	             note = 'Zap copies debuffs to the party: no helix. Thunder hands: Earth; Wind hands: Ice'},
	Gartell   = {sector = 'F', hands = true, no_helix = true,
	             note = 'Zap copies debuffs to the party: no helix. Thunder hands: Earth; Wind hands: Ice'},
	Skomora   = {sector = 'C', use = 'Light', avoid = {'Dark'},
	             note = 'absorbs Dark; Light 70%, Fire and Lightning 60%, Ice 30%'},
	Triboulex = {sector = 'G', use = 'Light', avoid = {'Dark'},
	             note = 'assumed like Skomora (BG Wiki lists no resistances for Triboulex)'},
	Degei     = {sector = 'D', moves = core.sortie.blue_moves,
	             note = 'heals from the element of its last TP move; its counter procs blue'},
	Aita      = {sector = 'H', moves = core.sortie.blue_moves,
	             note = 'heals from the element of its last TP move; its counter procs blue'},
	Aminon    = {sector = 'Aminon', moves = core.sortie.aminon_moves,
	             note = 'its last TP move element heals it and can set off Bane of Tartarus; only the counter hurts'},
}

function core.sortie.boss(mob)
	return mob and core.sortie.bosses[mob.name]
end

-- {boss, use, avoid (set), no_helix, why} for a mob, or nil if it isn't a Sortie boss.
function core.sortie.advice(mob)
	local boss = core.sortie.boss(mob)
	if not boss then return nil end
	local a = {boss = mob.name, avoid = {}, no_helix = boss.no_helix or false, note = boss.note}
	for _, e in ipairs(boss.avoid or {}) do a.avoid[e] = true end
	if boss.use then
		a.use, a.why = boss.use, mob.name..': '..boss.note
	elseif boss.moves then
		local el = mob.tp and boss.moves[mob.tp.name]
		if el then
			a.use = core.sortie.counter_of[el]
			a.avoid[el] = true
			a.why = ('%s used %s (%s): counter with %s, never %s'):format(mob.name, mob.tp.name, el, a.use, el)
		else
			a.why = mob.name..': waiting for its first TP move to know the counter element'
		end
	elseif boss.hands then
		if mob.hand then
			a.use = core.sortie.hand_use[mob.hand]
			a.why = ('%s has %s hands: %s only, no helix'):format(mob.name, mob.hand, a.use)
		else
			a.why = mob.name..': hands unknown (gs c boss hand thunder|wind, or wait for a TP move); no helix'
		end
	end
	return a
end

function core.sortie.on_tp(mob)
	local boss = core.sortie.boss(mob)
	if not boss or not mob.tp then return end
	if boss.hands then
		local hand = core.sortie.hand_moves[mob.tp.name]
		if hand then mob.hand = core.sortie.hand_swap[mob.tp.name] or hand end
	end
end

---------------------------------------------------------------------------------------------------
-- Wiring
---------------------------------------------------------------------------------------------------
core.on('tp_move', function(actor_id, param, target_id)
	local ability = res.monster_abilities[param]
	local m = core.combat.mob(actor_id)
	m.tp = {id = param, name = ability and ability.en or tostring(param), at = os.clock()}
	core.sortie.on_tp(m)
	local advice = core.sortie.advice(m)
	if advice then core.emit('boss_advice', actor_id, advice) end
end)

core.on('sc_landed', function(target_id, name, actor_id)
	local m = core.combat.mob(target_id)
	m.sc = {name = name, at = os.clock(), by = actor_id}
end)

core.on('zone', function() core.combat.mobs = {} end)

core.command('boss', function(args)
	local id = core.combat.target_id()
	local m = core.combat.mob(id)
	if args[2] and args[2]:lower() == 'hand' and args[3] then
		local hand = args[3]:lower() == 'wind' and 'Wind' or args[3]:lower() == 'thunder' and 'Thunder' or nil
		if not (m and core.sortie.boss(m) and core.sortie.boss(m).hands and hand) then
			msg('target Leshonn or Gartell: gs c boss hand thunder|wind')
			return
		end
		m.hand = hand
		core.emit('boss_advice', id, core.sortie.advice(m))
	end
	local a = core.sortie.advice(m)
	if not a then msg('target is not a Sortie boss') return end
	msg(a.why)
	if a.no_helix then msg('  no helix on this boss') end
end, 'boss [hand thunder|wind]: Sortie boss advice for your target')

---------------------------------------------------------------------------------------------------
-- Haste on you (BG Wiki, Attack Speed): the buff alone can't tell Haste from Haste II or which marches you
-- have, so the spells that land on you are remembered. Values are x/1024; change them in your globals.
---------------------------------------------------------------------------------------------------
core.haste = core.haste or {}
core.haste.values = {
	['Haste'] = 150, ['Haste II'] = 307, ['Hastega'] = 153, ['Hastega II'] = 307, ['Erratic Flutter'] = 307,
	['Refueling'] = 102, ['Animating Wail'] = 153, ['Mighty Guard'] = 153,
	['Honor March'] = 126, ['Victory March'] = 163, ['Advancing March'] = 108,   -- no instrument bonus: safe side
	['Indi-Haste'] = 295, ['Geo-Haste'] = 295,
}
core.haste.gear = 256          -- equipment haste, assumed capped (25%)
core.haste.default_haste = 307 -- the Haste buff when no spell was seen (most often Haste II)
core.haste.last = {}           -- spell name -> os.clock() it landed on you
core.haste.marches = {}        -- the last march songs on you, newest first

core.on('spell_landed', function(actor_id, spell_id, targets)
	local sp = res.spells[spell_id]
	if not (sp and player) then return end
	for _, t in ipairs(targets or {}) do
		if t.id == player.id then
			if core.haste.values[sp.en] and not sp.en:find('March') then core.haste.last.haste = sp.en end
			if sp.en:find('March') then
				for i = #core.haste.marches, 1, -1 do if core.haste.marches[i] == sp.en then table.remove(core.haste.marches, i) end end
				table.insert(core.haste.marches, 1, sp.en)
			end
		end
	end
	core.geo.on_cast(actor_id, sp, targets)
end)

-- Magic haste from your buffs, capped at 448/1024, and what it's made of.
function core.haste.magic()
	local v, parts = 0, {}
	local function add(name, value) v = v + value; parts[#parts + 1] = name end
	local ids = S(player.buffs or {})
	if ids:contains(33) then
		local name = core.haste.last.haste or 'Haste II?'
		add(name, core.haste.values[core.haste.last.haste] or core.haste.default_haste)
	end
	if ids:contains(580) then add('Geo-Haste', core.haste.values['Geo-Haste']) end
	if buffactive['Mighty Guard'] then add('Mighty Guard', core.haste.values['Mighty Guard']) end
	local marches = buffactive['March'] or 0
	for i = 1, marches do
		local name = core.haste.marches[i] or 'Honor March'
		add(name, core.haste.values[name] or 126)
	end
	return math.min(v, 448), parts
end

-- Job ability haste you can see (Haste Samba 5%, Hasso 10%), capped at 256/1024.
function core.haste.ability()
	local v = 0
	if buffactive['Haste Samba'] then v = v + 51 end
	if buffactive['Hasso'] then v = v + 102 end
	return math.min(v, 256)
end

-- Dual Wield from traits for your jobs (BG Wiki, Dual Wield): main job tiers by level, subjob at its level.
core.haste.trait_tiers = {
	NIN = {{85, 35}, {65, 30}, {45, 25}, {25, 15}, {10, 10}},
	DNC = {{80, 30}, {60, 25}, {40, 15}, {20, 10}},
	THF = {{98, 25}, {90, 15}, {83, 10}},
}
local function trait_for(job, level)
	for _, tier in ipairs(core.haste.trait_tiers[job] or {}) do if level >= tier[1] then return tier[2] end end
	return 0
end
function core.haste.trait()
	local main = trait_for(player.main_job, player.main_job_level or 99)
	local jp = player.job_points and player.job_points[(player.main_job or ''):lower()]
	if jp and (jp.jp_spent or 0) >= 550 and (player.main_job == 'DNC' or player.main_job == 'THF') and (player.main_job_level or 0) >= 99 then
		main = main + 5   -- DNC V, THF IV at 550 job points
	end
	local sub = trait_for(player.sub_job, player.sub_job_level or 0)
	return math.max(main, sub)
end

-- Dual Wield needed from gear to reach the 80% delay cap: (1 - DW) x (1 - haste) >= 0.2
function core.haste.dw_needed()
	local magic = core.haste.magic()
	local total = (magic + core.haste.ability() + core.haste.gear) / 1024
	if total >= 0.8 then return 0 end
	local need = math.ceil((1 - 0.2 / (1 - total)) * 100)
	return math.max(0, need - core.haste.trait())
end

-- The tier name for sets.engaged.DW.<tier>: the smallest DW<n> that covers what gear must supply.
core.haste.tiers = {0, 11, 21, 31, 41, 51, 61}
function core.haste.tier()
	local need = core.haste.dw_needed()
	for _, n in ipairs(core.haste.tiers) do if need <= n then return 'DW'..n, need end end
	return 'DW'..core.haste.tiers[#core.haste.tiers], need
end

---------------------------------------------------------------------------------------------------
-- Geomancer support for PDL Auto: Fury on you (Attack Boost) and Frailty on your target.
-- Frailty: an Indi-Frailty holder (Colure Active in the party buff packet, 0x076) or a Geo-Frailty luopan
-- within 6 yalms of your target (BG Wiki, Geomancy: base radius 6 yalms).
---------------------------------------------------------------------------------------------------
core.geo = core.geo or {}
core.geo.range = 6
core.geo.indi = {}      -- holder id -> {spell, caster, at}
core.geo.bubble = {}    -- caster id -> {spell, at}
core.geo.colure = {}    -- party member id -> true while Colure Active (0x076)

function core.geo.on_cast(actor_id, sp, targets)
	if not (sp and sp.type == 'Geomancy') then return end
	if sp.en:sub(1, 5) == 'Indi-' then
		local holder = targets and targets[1] and targets[1].id or actor_id
		core.geo.indi[holder] = {spell = sp.en, caster = actor_id, at = os.clock()}
	elseif sp.en:sub(1, 4) == 'Geo-' then
		core.geo.bubble[actor_id] = {spell = sp.en, at = os.clock()}
	end
end

-- The party buff packet: who has Colure Active (an Indi is up on them).
function core.geo.parse_party_buffs(data)
	for k = 0, 4 do
		local base = 5 + k * 0x30
		local id = data:byte(base) + data:byte(base + 1) * 256 + data:byte(base + 2) * 65536 + data:byte(base + 3) * 16777216
		if id ~= 0 then
			local colure = false
			for i = 0, 31 do
				local low = data:byte(base + 0x10 + i)
				local mask = data:byte(base + 8 + math.floor(i / 4))
				local high = math.floor(mask / (4 ^ (i % 4))) % 4
				if low + high * 256 == 612 then colure = true break end
			end
			core.geo.colure[id] = colure
		end
	end
end

if not core.geo.registered then
	core.geo.registered = true
	windower.raw_register_event('incoming chunk', function(id, data)
		if id == 0x076 then
			local ok, err = pcall(core.geo.parse_party_buffs, data)
			if not ok then core.report('party buffs', err) end
		end
	end)
end

local function dist(a, b)
	if not (a and b and a.x and b.x) then return math.huge end
	return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2)
end

-- Is Frailty on this mob? true and where it comes from, or false.
function core.geo.frailty(mob_id)
	local mob = mob_id and windower.ffxi.get_mob_by_id(mob_id)
	if not mob then return false end
	for holder, indi in pairs(core.geo.indi) do
		if indi.spell == 'Indi-Frailty' then
			local active = (player and holder == player.id) and buffactive['Colure Active'] or core.geo.colure[holder]
			local h = windower.ffxi.get_mob_by_id(holder)
			if active and dist(h, mob) <= core.geo.range then return true, 'Indi-Frailty on '..(h and h.name or '?') end
		end
	end
	for caster, geo in pairs(core.geo.bubble) do
		if geo.spell == 'Geo-Frailty' then
			local c = windower.ffxi.get_mob_by_id(caster)
			local luopan = c and c.pet_index and windower.ffxi.get_mob_by_index(c.pet_index)
			if luopan and (luopan.hpp or 0) > 0 and dist(luopan, mob) <= core.geo.range then return true, 'Geo-Frailty luopan' end
		end
	end
	return false
end

function core.geo.fury() return buffactive['Attack Boost'] and true or false end

core.on('zone', function() core.geo.indi, core.geo.bubble, core.geo.colure = {}, {}, {} end)

core.command('haste', function()
	local magic, parts = core.haste.magic()
	local tier, need = core.haste.tier()
	msg(('magic haste %d/1024 (%s), ability %d, gear %d assumed; trait DW %d%%; DW from gear needed %d%% -> sets.engaged.DW.%s')
		:format(magic, #parts > 0 and table.concat(parts, ', ') or 'none', core.haste.ability(), core.haste.gear,
			core.haste.trait(), need, tier))
end, 'haste: magic haste on you, Dual Wield needed from gear and the DW tier set in use')
