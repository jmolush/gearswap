-- sim: Eisenzahn RNG
-- RNG uses the same ranged engine: aftermath set under Double Shot gear, shots counted.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    local ra = { action_type = 'Ranged Attack', english = 'Ranged', name = 'Ranged', type = 'Misc',
                 target = { id = 5102, distance = 10, model_size = 1, type = 'MONSTER', raw = '<t>' } }
    player.equipment.range = 'Armageddon'
    sets.midcast.RA.Aftermath = { Armageddon = { Lv3 = { head = 'Meghanada Visor +2' } } }
    sets.buff['Double Shot'] = sets.buff['Double Shot'] or { body = 'Arcadian Jerkin +3' }
    h.buff('Aftermath: Lv.3', true)
    sim.call(extra_user_buff_change, 'Aftermath: Lv.3', true, {})
    h.buff('Double Shot', true)
    sim.clear()
    local ok = sim.call(job_post_midcast, ra, nil, {})
    local am, ds
    for i, e in ipairs(SIM.equips) do
        if e == sets.midcast.RA.Aftermath.Armageddon.Lv3 then am = i end
        if ds == nil and type(e) == 'table' and (e == sets.buff['Double Shot'] or (sets.buff['Double Shot'] and e == sets.buff['Double Shot'][state.RangedMode.value])) then ds = i end
    end
    sim.check(ok and am, 'Armageddon AM3 set equipped on RNG')
    sim.check(ds == nil or am < ds, 'Double Shot gear (if any) goes on after the aftermath set')
    core.handle_action({ actor_id = player.id, category = 2, param = 0, targets = { { id = 5102, actions = { {}, {} } } } })
    sim.check(core.ranged.stats['Armageddon + Double Shot'] and core.ranged.stats['Armageddon + Double Shot'].counts[2] == 1, 'double shot counted')
end
