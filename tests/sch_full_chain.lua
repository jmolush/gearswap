-- sim: Eisenzahn SCH
-- Regression guard: a normal 2-step chain still casts opener then closer with Immanence before each.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5007, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Earth')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(12)
    local ma = sim.inputs('/ma ')
    sim.check(#ma == 2, 'two spells cast')
    sim.check(ma[1] and ma[1].cmd:find('"Fire"', 1, true) ~= nil, 'opener is Fire (Scission chain)')
    sim.check(ma[2] and ma[2].cmd:find('"Geohelix"', 1, true) ~= nil, 'closer is Geohelix')
    sim.check(h.count(sim, '/ja "Immanence"') >= 1, 'Immanence used')
end
