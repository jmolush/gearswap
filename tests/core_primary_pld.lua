-- sim: Eisenzahn PLD
-- PLD (and RUN) keep their own modes: no PrimaryMode, F9 stays on OffenseMode.
return function(sim)
    sim.check(state.PrimaryMode == nil, 'no PrimaryMode on PLD')
    local f9 = nil
    for _, b in ipairs(sim.report.binds) do if b:find('bind f9 ', 1, true) then f9 = b end end
    sim.check(f9 == 'bind f9 gs c cycle OffenseMode', 'last F9 bind is OffenseMode')
end
