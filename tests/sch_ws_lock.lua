-- sim: Eisenzahn SCH
-- Bug: a weapon skill chain you can't do (weapon skill not available) left the chain lock on, so every later
-- chain said "a skillchain is already running" until reload.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5601, 'Mob')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    player.tp = 1500
    windower.ffxi.get_abilities = function() return { weapon_skills = {} } end
    sim.clear()
    sim.command('elemental wsskillchain')
    sim.check(sc_chain == nil, 'lock released when the weapon skill is not available')
    sim.command('elemental skillchain1')
    sim.advance(15)
    sim.check(#h.casts(sim) == 2, 'the next chain runs')
end
