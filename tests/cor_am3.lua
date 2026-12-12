-- sim: Eisenzahn COR
-- Bug: AM3 check used player.equipment.Ranged (always nil), so the AM ranged group never applied.
return function(sim)
    player.equipment.range = 'Death Penalty'
    buffactive['Aftermath: Lv.3'] = 1
    sim.call(job_buff_change, 'Aftermath: Lv.3', true)
    sim.check(classes.CustomRangedGroups:contains('AM'), 'Death Penalty + AM3 adds the AM ranged group')
end
