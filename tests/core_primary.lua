-- sim: Eisenzahn WAR
-- PrimaryMode maps one key onto Sel's OffenseMode + HybridMode.
return function(sim)
    sim.check(state.PrimaryMode ~= nil, 'PrimaryMode exists on WAR')
    state.HybridMode:options('Normal', 'DT')
    state.OffenseMode:options('Normal', 'Acc')
    sim.command('set PrimaryMode DT')
    sim.check(state.HybridMode.value == 'DT' and state.OffenseMode.value == 'Normal', 'DT -> Hybrid DT')
    sim.command('set PrimaryMode Acc')
    sim.check(state.OffenseMode.value == 'Acc' and state.HybridMode.value == 'Normal', 'Acc -> Offense Acc, Hybrid Normal')
    sim.command('cycle PrimaryMode')
    sim.check(state.PrimaryMode.value == 'Normal' and state.OffenseMode.value == 'Normal', 'cycle wraps to Normal')
end
