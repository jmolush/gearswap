-- sim: Eisenzahn COR
-- Bug: `gs c elemental quickdraw` read state.ElementalMode.Value (nil) -> Lua error.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(6001, 'Test')
    state.ElementalMode:set('Ice')
    sim.clear()
    local ok = sim.command('elemental quickdraw')
    sim.check(ok, 'quickdraw command runs without a Lua error')
    sim.check(h.count(sim, '/ja "Ice Shot"') == 1, 'casts the Ice Shot')
end
