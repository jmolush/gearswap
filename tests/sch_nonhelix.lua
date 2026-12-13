-- sim: Eisenzahn SCH
-- Non-helix closer (Ctrl+Alt+H): chains close with tier I spells; Light falls back to Fusion, Dark has none,
-- and the helix-closing commands use the matching tier I spell.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.buff('Dark Arts', true)
    sim.command('cycle SCCloser')
    sim.check(state.SCCloser.value == 'Non-helix', 'SCCloser cycles to Non-helix')
    local id = 5300
    local function run(el, cmd)
        id = id + 1
        h.monster(id, 'Mob' .. id)
        state.ElementalMode:set(el)
        sim.clear()
        sim.command('elemental ' .. cmd)
        sim.advance(15)
        return table.concat(h.casts(sim), ' > ')
    end
    sim.check(run('Fire', 'skillchain1') == 'Stone > Fire', 'Fire L1: Stone > Fire')
    sim.check(run('Ice', 'skillchain1') == 'Water > Blizzard', 'Ice L1: Water > Blizzard')
    sim.check(run('Light', 'skillchain1') == 'Fire > Thunder', 'Light L1 falls back to Fusion: Fire > Thunder')
    sim.check(run('Wind', 'skillchain2') == 'Blizzard > Water', 'Wind L2: Fragmentation, Blizzard > Water')
    sim.check(run('Earth', 'skillchain2') == 'Fire > Stone', 'Earth L2 has no non-helix Gravitation: falls back to Scission')
    sim.check(run('Dark', 'skillchain1') == '', 'Dark: nothing cast (no non-helix chain)')
    local refused = 0
    for _, m in ipairs(sim.messages()) do if m:find('no non-helix skillchain bursts Dark', 1, true) then refused = refused + 1 end end
    sim.check(refused == 1, 'Dark says why')
    sim.check(sc_chain == nil, 'lock released after a refused chain')
    sim.check(run('Fire', 'endskillchain') == 'Fire', 'endskillchain closes with Fire, not Pyrohelix')
    sim.check(run('Light', 'endskillchain') == '', 'endskillchain Light: no non-helix closer')
    sim.command('cycle SCCloser')
    sim.check(run('Fire', 'skillchain1') == 'Stone > Pyrohelix', 'back to Helix: Stone > Pyrohelix')
end
