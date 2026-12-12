-- sim: Eisenzahn SCH
-- If stratagems run out mid-chain, the chain stops instead of casting a closer without Immanence.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5103, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(3)
    get_current_stratagem_count = function() return 0 end
    sim.advance(10)
    sim.check(h.count(sim, '/ma "Pyrohelix"') == 0, 'no closer without a stratagem for Immanence')
end
