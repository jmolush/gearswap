-- sim: Eisenzahn SCH
-- Bug: `gs c elemental endskillchain` compared undefined locals (skillchain, second_spell_id) -> Lua error.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5001, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    local ok = sim.command('elemental endskillchain')
    sim.check(ok, 'endskillchain runs without a Lua error')
    sim.advance(3)
    sim.check(h.count(sim, '/ma "Pyrohelix"') == 1, 'endskillchain casts the Fire helix closer once')
end
