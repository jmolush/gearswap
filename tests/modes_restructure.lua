-- sim: Eisenzahn WAR
-- After the restructure: no Fodder/SomeAcc/FullAcc options, no Fodder sets, and DT reaches a DT set.
return function(sim)
    for _, name in ipairs({'OffenseMode', 'WeaponskillMode', 'CastingMode', 'RangedMode'}) do
        local s = state[name]
        for _, bad in ipairs({'Fodder', 'SomeAcc', 'FullAcc'}) do
            sim.check(not core.has_option(s, bad), name..' has no '..bad)
        end
    end
    local fodder = 0
    for _, s in ipairs(sim.report.sets or {}) do if s.path:find('Fodder', 1, true) then fodder = fodder + 1 end end
    sim.check(sets.engaged.Fodder == nil and sets.precast.WS.Fodder == nil, 'no Fodder sets left')
    -- WAR has no DT hybrid sets: DT falls back to the physical defense set
    sim.command('set PrimaryMode DT')
    sim.check(state.DefenseMode.value == 'Physical', 'WAR DT -> physical defense set')
    sim.command('set PrimaryMode Normal')
    sim.check(state.DefenseMode.value == 'None', 'leaving DT releases the defense set')
end
