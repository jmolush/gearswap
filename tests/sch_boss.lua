-- sim: Eisenzahn SCH
-- Sortie bosses: the chain follows each boss's element rules (BG Wiki), live from its TP moves.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.buff('Dark Arts', true)
    local id = 5400
    local function target(name) id = id + 1; h.monster(id, name); return id end
    local function chain(cmd)
        sim.clear()
        sim.command('elemental ' .. (cmd or 'skillchain1'))
        sim.advance(15)
        return table.concat(h.casts(sim), ' > ')
    end

    -- Aminon: counter the element of its last TP move, never that element
    local a = target('Aminon')
    state.ElementalMode:set('Fire')
    h.tp(a, 'Demonfire')
    sim.check(state.ElementalMode.value == 'Water', 'Aminon Demonfire: element follows the counter, Water')
    sim.check(chain() == 'Stone > Hydrohelix', 'Aminon: Reverberation, Stone > Hydrohelix')
    h.tp(a, 'Ceaseless Surge')
    sim.check(state.ElementalMode.value == 'Earth', 'Aminon Ceaseless Surge: Earth')

    -- Degei after Flashflood: Lightning, and no Water spell (it heals from Water)
    local d = target('Degei')
    h.tp(d, 'Flashflood')
    sim.check(chain() == 'Blizzard > Ionohelix', 'Degei Flashflood: Impaction without the Water opener')

    -- Skomora absorbs Dark: Light, but Transfixion needs Noctohelix, so it uses Fusion
    target('Skomora')
    state.ElementalMode:set('Dark')
    sim.check(chain() == 'Fire > Ionohelix', 'Skomora: Light via Fusion (no Dark spell)')
    sim.check(state.ElementalMode.value == 'Light', 'Skomora: element set to Light')

    -- Leshonn: no helix ever; hands decide the element
    local l = target('Leshonn')
    state.ElementalMode:set('Fire')
    sim.check(chain() == 'Stone > Fire', 'Leshonn, hands unknown: your element, no helix')
    h.tp(l, 'Zap')
    sim.check(chain() == 'Fire > Stone', 'Leshonn Thunder hands: Earth, Fire > Stone')
    h.tp(l, 'Undulating Shockwave')
    sim.check(chain() == 'Water > Blizzard', 'Leshonn after Undulating Shockwave (Wind hands): Ice, Water > Blizzard')
    sim.check(chain('skillchain5') == '', 'Leshonn: the 5-step (helixes) is refused')

    -- Ghatjot absorbs Water: Earth, and nothing with Water in it
    target('Ghatjot')
    state.ElementalMode:set('Water')
    sim.check(chain() == 'Fire > Geohelix', 'Ghatjot: Earth (Scission)')
    sim.check(chain('skillchain4') == '', 'Ghatjot: the 4-step (has Water) is refused')

    -- Boss logic off: Ghatjot is just a mob
    sim.command('toggle SCBoss')
    state.ElementalMode:set('Water')
    sim.check(chain() == 'Stone > Hydrohelix', 'SCBoss off: your element and usual chain')
end
