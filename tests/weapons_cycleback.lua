-- sim: Eisenzahn COR
-- Shift+F7 (gs c cycleback Weapons) steps back through weapon sets and equips them, same as F7 forward.
return function(sim)
    state.Weapons:set('Default')
    sim.clear()
    sim.command('cycleback Weapons')
    sim.check(state.Weapons.value == 'Fomalhaut', 'back from Default wraps to the last set (Fomalhaut), got '..tostring(state.Weapons.value))
    local w, hit = sets.weapons.Fomalhaut, false
    for _, e in ipairs(SIM.equips) do
        if type(e) == 'table' and e.range == w.range and e.main == w.main then hit = true end
    end
    sim.check(hit, 'Fomalhaut weapons equipped ('..tostring(w.main)..' / '..tostring(w.range)..')')
    sim.command('cycleback Weapons')
    sim.check(state.Weapons.value == 'Aeolian', 'one more step back: Aeolian')
    sim.command('cycle Weapons')
    sim.check(state.Weapons.value == 'Fomalhaut', 'F7 forward again: Fomalhaut')
end
