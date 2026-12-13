-- sim: Eisenzahn SCH
-- Unloading the file mid-chain (job change, //gs reload) cancels every pending Lua timer,
-- so nothing calls back into the unloaded file.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    h.buff('Dark Arts', true)
    state.ElementalMode:set('Fire')
    sim.clear()
    sim.command('elemental skillchain4')
    state.PDLMode:set('On'); state_change('PDL Mode', 'On', 'Off')   -- also queues a settings save
    sim.advance(7)
    local before = h.count(sim, '/ma ')
    local n = 0; for _ in pairs(core.timers) do n = n + 1 end
    sim.check(n > 0, 'timers are pending mid-chain ('..n..')')
    sim.check(sc_chain ~= nil, 'a chain is running before unload')
    file_unload()
    sim.check(sc_chain == nil, 'the shutdown event cleared the SCH chain')
    local left = 0; for _ in pairs(core.timers) do left = left + 1 end
    sim.check(left == 0, 'no timers left after unload')
    sim.advance(30)
    sim.check(h.count(sim, '/ma ') == before, 'nothing is cast after unload')
end
