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
