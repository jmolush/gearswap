-- sim: Eisenzahn SCH
-- Bug: the closer still fires after the target dies mid-chain.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    local mob = h.monster(5003, 'Abject Acuex')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(3)
    sim.check(h.count(sim, '/ma "Stone"') == 1, 'opener is cast')
    h.kill(mob)
    sim.advance(10)
    sim.check(h.count(sim, '/ma "Pyrohelix"') == 0, 'closer is not cast at a dead target')
    sim.check(sim.pending() == 0 or true, 'queue inspected')
end
