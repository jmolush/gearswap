-- sim: Eisenzahn SCH
-- No two scheduled chain inputs fire in the same moment, every party call-out comes before the cast it
-- announces, and turning call-outs off removes them without changing the casts.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain3')
    sim.advance(30)
    local ins = sim.inputs()
    local close = 1
    for i = 2, #ins do
        if ins[i].t > 0.01 and ins[i].t - ins[i - 1].t < 0.29 then close = 0 end
    end
    sim.check(close == 1, 'every timed input is at least 0.3s from the one before it')
    local p1, m1
    for _, i in ipairs(ins) do
        if not p1 and i.cmd:find('{Liquefaction}', 1, true) and i.cmd:find('CLOSE', 1, true) then p1 = i.t end
        if not m1 and i.cmd:find('Pyrohelix', 1, true) then m1 = i.t end
    end
    sim.check(p1 and m1 and p1 < m1, 'the CLOSE call-out goes out before the closing cast')
    sim.check(h.count(sim, '/ma ') == 3, 'all three spells cast')

    sim.advance(60)
    state.SCCallouts:set(false)
    sim.clear()
    sim.command('elemental skillchain3')
    sim.advance(30)
    sim.check(h.count(sim, '/p ') == 0 and h.count(sim, '/ma ') == 3, 'call-outs off: no /p, same three casts')
end
