-- sim: Eisenzahn COR
-- Quick Draw gear follows QuickDrawMode (replaces the old CastingMode Fodder trigger).
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(6101, 'Test')
    local shot = {type = 'CorsairShot', english = 'Fire Shot', name = 'Fire Shot', element = 'Fire', action_type = 'Ability',
                  target = {type = 'MONSTER', distance = 5, model_size = 1, raw = '<t>'}}
    sim.check(sets.precast.CorsairShot.Damage ~= nil, 'your Quick Draw damage set exists')
    state.QuickDrawMode:set('Damage'); sim.clear()
    sim.call(job_post_precast, shot, nil, {})
    sim.check(sim.equipped(sets.precast.CorsairShot.Damage), 'Damage mode equips CorsairShot.Damage')
    state.QuickDrawMode:set('Proc'); sim.clear()
    sim.call(job_post_precast, shot, nil, {})
    sim.check(sim.equipped(sets.precast.CorsairShot.Proc), 'Proc mode equips CorsairShot.Proc')
    state.QuickDrawMode:set('Normal'); sim.clear()
    sim.call(job_post_precast, shot, nil, {})
    sim.check(not sim.equipped(sets.precast.CorsairShot.Damage) and not sim.equipped(sets.precast.CorsairShot.Proc), 'Normal mode adds neither')
end
