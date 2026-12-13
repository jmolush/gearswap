-- sim: Eisenzahn SCH
-- If your opener is interrupted, the chain stops: no Immanence, no closer.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5501, 'Mob')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain1')
    sim.advance(2)
    core.handle_action({ actor_id = player.id, category = 8, param = 28787, targets = { { id = 5501, actions = { { param = 0 } } } } })
    sim.advance(12)
    sim.check(table.concat(h.casts(sim), ' > ') == 'Stone', 'only the interrupted opener was sent')
    sim.check(sc_chain == nil, 'chain released')
end
