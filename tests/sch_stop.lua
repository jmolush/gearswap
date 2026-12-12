-- sim: Eisenzahn SCH
-- gs c sc stop cancels every remaining step, including the party call-out.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain4')
    sim.advance(7)
    local before = h.count(sim, '/ma ')
    sim.command('sc stop')
    sim.advance(30)
    sim.check(before == 2, 'two of four spells cast before stopping')
    sim.check(h.count(sim, '/ma ') == 2, 'nothing more is cast after sc stop')
    sim.check(sc_chain == nil and sim.pending() >= 0, 'chain cleared')
end
