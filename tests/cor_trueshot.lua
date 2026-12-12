-- sim: Eisenzahn COR
-- True Shot check: never errors when size data is missing; equips the set only inside the sweet spot.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    local ra = { action_type = 'Ranged Attack', english = 'Ranged', name = 'Ranged', type = 'Misc',
                 target = { id = 5102, distance = 6, model_size = 1, type = 'MONSTER', raw = '<t>' } }
    sets.TrueShot = { body = 'Nisroch Jerkin' }
    player.model_size = nil
    sim.clear()
    local ok = sim.call(job_post_midcast, ra, nil, {})
    sim.check(ok and not sim.equipped(sets.TrueShot), 'no size data: no error, no True Shot set')
    player.model_size = 1
    sim.clear(); sim.call(job_post_midcast, ra, nil, {})
    sim.check(sim.equipped(sets.TrueShot), 'distance 6 with sizes 1+1: in the sweet spot')
    ra.target.distance = 15
    sim.clear(); sim.call(job_post_midcast, ra, nil, {})
    sim.check(not sim.equipped(sets.TrueShot), 'distance 15: outside the sweet spot')
end
