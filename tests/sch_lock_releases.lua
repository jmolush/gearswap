-- sim: Eisenzahn SCH
-- The one-chain lock must release after the chain finishes, so the next chain can start.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5101, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Water')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(12)
    sim.check(sc_chain == nil, 'lock released after the closer')
    sim.command('elemental skillchain2')
    sim.advance(12)
    sim.check(h.count(sim, '/ma ') == 4, 'a second chain runs after the first finished (4 spells total)')
end
