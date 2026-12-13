-- sim: Eisenzahn WAR
-- Phase 5: magic haste from the spells that landed on you, Dual Wield needed (BG Wiki: (1-DW)(1-haste) >= 0.2),
-- the DW tier set layered while dual wielding, and Geomancer support (Fury + Frailty) for PDL Auto.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    local function spell_id(name) for id, s in pairs(res.spells) do if s.en == name then return id end end end
    local function land(actor, name, target)
        core.handle_action({actor_id = actor, category = 4, param = spell_id(name), targets = {{id = target, actions = {{}}}}})
    end
    player.sub_job, player.sub_job_level = 'NIN', 49
    player.buffs = {33}
    land(9100, 'Haste II', player.id)
    local magic = core.haste.magic()
    sim.check(magic == 307, 'Haste II seen: 307/1024 (got ' .. magic .. ')')
    sim.check(core.haste.trait() == 25, '/NIN at 49: Dual Wield III, 25%')
    local tier, need = core.haste.tier()
    sim.check(need == 31 and tier == 'DW31', 'Haste II only: 31% DW from gear -> DW31 (got ' .. need .. ' ' .. tier .. ')')
    land(9101, 'Honor March', player.id); land(9101, 'Victory March', player.id)
    buffactive['March'] = 2; buffactive['march'] = 2
    magic = core.haste.magic()
    sim.check(magic == 448, 'Haste II + 2 marches caps at 448/1024')
    tier, need = core.haste.tier()
    sim.check(need == 11 and tier == 'DW11', 'capped magic haste: 11% DW from gear (BG Wiki) -> DW11 (got ' .. need .. ')')

    -- the tier set is layered while dual wielding
    sets.engaged.DW = sets.engaged.DW or {}
    sets.engaged.DW.DW11 = {waist = 'Reiki Yotai'}
    state.CombatForm:set('DW')
    player.status = 'Engaged'
    core.trace.begin('engaged')
    sim.check(get_melee_set().waist == 'Reiki Yotai', 'sets.engaged.DW.DW11 layered')
    local said = false
    for _, line in ipairs(core.trace.current) do
        if line:find('Dual Wield tier DW11 (magic haste 448/1024, gear must give 11% DW)', 1, true) then said = true end
    end
    sim.check(said, 'gs c why: the Dual Wield tier and its reason')
    state.PDLMode:set('Auto')
    core.trace.begin('engaged')
    get_melee_set()
    said = false
    for _, line in ipairs(core.trace.current) do if line:find('PDL Auto: off (songs', 1, true) then said = true end end
    sim.check(said, 'gs c why: why PDL Auto is off')
    state.PDLMode:set('Off')
    state.CombatForm:reset()
    sim.check(get_melee_set().waist ~= 'Reiki Yotai', 'not layered when not dual wielding')

    -- Geomancer: Indi-Frailty on the GEO (Colure Active in the party buff packet), GEO near your target
    local mob = h.monster(9500, 'Ghatjot'); mob.x, mob.y = 0, 0
    local geo = {id = 9200, name = 'Geo', x = 3, y = 0, hpp = 100}
    h.mobs[9200] = geo
    land(9200, 'Indi-Frailty', 9200)
    local function party_packet(id, colure)
        local bytes = {0x76, 0, 0, 0}
        local idb = {id % 256, math.floor(id / 256) % 256, math.floor(id / 65536) % 256, 0}
        for _, b in ipairs(idb) do bytes[#bytes + 1] = b end
        for _ = 1, 4 do bytes[#bytes + 1] = 0 end                       -- index, unknown
        bytes[#bytes + 1] = colure and 2 or 0                            -- bit mask: buff 1 high bits = 2 (612 = 2*256 + 100)
        for _ = 2, 8 do bytes[#bytes + 1] = 0 end
        bytes[#bytes + 1] = colure and 100 or 255
        for _ = 2, 32 do bytes[#bytes + 1] = 255 end
        for _ = 1, 4 * 0x30 do bytes[#bytes + 1] = 0 end                 -- four empty members
        local t = {}
        for i, b in ipairs(bytes) do t[i] = string.char(b) end
        return table.concat(t)
    end
    core.geo.parse_party_buffs(party_packet(9200, true))
    sim.check(core.geo.colure[9200] == true, '0x076: Colure Active read for the GEO')
    sim.check(core.geo.frailty(9500) == true, 'Indi-Frailty holder within 6 yalms: Frailty on the target')
    sim.check(core.pdl.geo_support() == false, 'no Fury yet: no Geomancer support')
    h.buff('Attack Boost', true)
    sim.check(core.pdl.geo_support() == true, 'Fury + Frailty: Geomancer support')
    geo.x = 9
    sim.check(core.geo.frailty(9500) == false, 'GEO 9 yalms away: out of range')
    core.geo.parse_party_buffs(party_packet(9200, false))
    geo.x = 3
    sim.check(core.geo.frailty(9500) == false, 'Indi gone (no Colure Active): no Frailty')

    -- Geo-Frailty luopan near the target
    local luopan = {id = 9300, name = 'Luopan', x = 1, y = 1, hpp = 100, index = 77}
    geo.pet_index = 77
    windower.ffxi.get_mob_by_index = function(i) if i == 77 then return luopan end end
    land(9200, 'Geo-Frailty', 9500)
    sim.check(core.geo.frailty(9500) == true, 'Geo-Frailty luopan within 6 yalms')
    luopan.hpp = 0
    sim.check(core.geo.frailty(9500) == false, 'dead luopan: no Frailty')
end
