-- sim: Eisenzahn SCH
-- Bug: the closer still fires after you are silenced mid-chain.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5004, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Lightning')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(3)
    h.buff('silence', true)
    sim.advance(10)
    sim.check(h.count(sim, '/ma "Ionohelix"') == 0, 'closer is not attempted while silenced')
end
