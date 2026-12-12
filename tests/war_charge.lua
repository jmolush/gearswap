-- sim: Eisenzahn WAR
-- Bug: Charge sets checked state.Buff.Charge (never tracked); Mighty Strikes acc set name mismatch.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(7001, 'Test')
    sets.WSCharge = { head = 'Test Charge Helm' }
    sets.ACCWSMighty = { head = 'Test Mighty Acc Helm' }
    local ws = { type = 'WeaponSkill', english = "Ukko's Fury", name = "Ukko's Fury", skill = 'Great Axe',
                 target = { type = 'MONSTER', raw = '<t>', distance = 3, model_size = 1 }, element = 'Light', action_type = 'Ability' }
    h.buff("Warrior's Charge", true)
    sim.clear()
    sim.call(job_post_precast, ws, 'WeaponSkill', {})
    sim.check(sim.equipped(sets.WSCharge), "Warrior's Charge equips sets.WSCharge on a weaponskill")
    h.buff("Warrior's Charge", false)
    h.buff('Mighty Strikes', true)
    state.WeaponskillMode:set('Acc')
    sim.clear()
    sim.call(job_post_precast, ws, 'WeaponSkill', {})
    sim.check(sim.equipped(sets.ACCWSMighty), 'Mighty Strikes + Acc equips sets.ACCWSMighty')
end
