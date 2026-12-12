-- sim: Eisenzahn DRG
-- DRG's engaged .PDT sets were renamed .DT (consistent naming): PrimaryMode DT -> HybridMode DT.
return function(sim)
    sim.command('set PrimaryMode DT')
    sim.check(state.HybridMode.value == 'DT', 'DRG DT -> HybridMode DT')
    sim.check(sets.engaged.DT ~= nil and sets.engaged.PDT == nil, 'engaged .PDT renamed to .DT')
    sim.check(state.DefenseMode.value == 'None', 'no defense-set fallback needed')
end
