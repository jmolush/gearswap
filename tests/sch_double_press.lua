-- sim: Eisenzahn SCH
-- Bug: pressing a skillchain key twice stacks two full timelines (4 spells instead of 2).
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5002, 'Ghatjot')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(0.5)
    sim.command('elemental skillchain1')
    sim.advance(15)
    sim.check(h.count(sim, '/ma ') == 2, 'second press while a chain runs is refused (2 spells cast, not 4)')
end
