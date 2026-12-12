-- sim: Eisenzahn SCH
-- Bug: switching targets mid-chain sends the closer to the old target id anyway.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5005, 'First')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Ice')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(3)
    h.monster(5006, 'Second')
    sim.advance(10)
    sim.check(h.count(sim, '/ma "Cryohelix"') == 0, 'chain aborts when the target changes')
    sim.check(sim.command('sc stop') ~= false, 'gs c sc stop is accepted')
end
