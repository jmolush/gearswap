-- sim: Eisenzahn DRG
-- DRG's .PDT engaged sets are now reachable: PrimaryMode DT -> HybridMode PDT.
return function(sim)
    sim.command('set PrimaryMode DT')
    sim.check(state.HybridMode.value == 'PDT', 'DRG DT -> HybridMode PDT')
    sim.check(state.DefenseMode.value == 'None', 'no defense-set fallback needed')
end
