-- sim: Eisenzahn SCH
-- Every element's skillchain1 / skillchain2 runs to completion with 2 spells, and the 3/4/5/6-step chains complete.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.buff('Dark Arts', true)
    local id = 5200
    for _, cmd in ipairs({'skillchain1', 'skillchain2'}) do
        for _, el in ipairs({'Fire', 'Ice', 'Wind', 'Earth', 'Lightning', 'Water', 'Light', 'Dark'}) do
            id = id + 1
            h.monster(id, 'Mob'..id)
            state.ElementalMode:set(el)
            sim.clear()
            sim.command('elemental '..cmd)
            sim.advance(15)
            sim.check(h.count(sim, '/ma ') == 2, cmd..' '..el..' casts 2 spells')
        end
    end
    for _, c in ipairs({{'skillchain3', 3, 'Fire'}, {'skillchain4', 4, 'Fire'}, {'skillchain5', 5, 'Fire'}, {'skillchain6', 6, 'Fire'}}) do
        id = id + 1
        h.monster(id, 'Mob'..id)
        state.ElementalMode:set(c[3])
        if c[1] == 'skillchain6' then h.buff('Immanence', true) end
        sim.clear()
        sim.command('elemental '..c[1])
        sim.advance(40)
        sim.check(h.count(sim, '/ma ') == c[2], c[1]..' casts '..c[2]..' spells')
        h.buff('Immanence', false)
    end
end
