-- sim: Domitius BRD
-- Phase 4 Miracle Cheer: instrument per song, CheerMode On is one song, Lock stays, a missing instrument
-- falls back once with a warning, and a one-minute warning before Cheer songs wear off.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    local owned = {['Miracle Cheer'] = true, ['Blurred Harp +1'] = true}
    item_available = function(name) return owned[name] or false end
    local function sing(name)
        local a = h.action('ma', name)
        a.target = {type = 'SELF', raw = '<me>', name = player.name, id = player.id, distance = 0, model_size = 1, hpp = 100,
                    isallymember = true, in_party = true, in_alliance = true}
        a.type = 'BardSong'
        SIM.equips = {}
        sim.call(precast, a); sim.call(midcast, a)
        local range
        for _, set in ipairs(SIM.equips) do if type(set) == 'table' and set.range then range = type(set.range) == 'table' and set.range.name or set.range end end
        sim.call(aftercast, a)
        return range
    end
    sim.check(sing("Army's Paeon") == 'Blurred Harp +1', 'dummy song: extra-song instrument')
    state.CheerMode:set('On')
    sim.check(sing('Valor Minuet V') == 'Miracle Cheer', 'CheerMode On: Miracle Cheer')
    sim.check(state.CheerMode.value == 'Off', 'On lasts one song')
    state.CheerMode:set('Lock')
    sim.check(sing('Valor Minuet IV') == 'Miracle Cheer' and sing('Blade Madrigal') == 'Miracle Cheer', 'Lock: every buff song')
    sim.check(state.CheerMode.value == 'Lock', 'Lock stays')
    sim.check(brd_cheer['Blade Madrigal'] ~= nil, 'Cheer songs are timed')
    sim.clear()
    sing('Honor March')
    local warned = 0
    for _, m in ipairs(sim.messages()) do if m:find('Marsyas not found', 1, true) then warned = warned + 1 end end
    sim.check(warned == 1, 'no Marsyas: one warning, normal instrument')
    sing('Honor March')
    warned = 0
    for _, m in ipairs(sim.messages()) do if m:find('Marsyas not found', 1, true) then warned = warned + 1 end end
    sim.check(warned == 1, 'warned only once')
    for k in pairs(brd_cheer) do brd_cheer[k] = os.time() + 50 end
    sim.clear()
    brd_cheer_tick()
    local said = table.concat(sim.messages(), '\n')
    sim.check(said:find('wear off in', 1, true) ~= nil, 'one-minute warning')
end
