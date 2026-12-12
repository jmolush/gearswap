-- sim: Eisenzahn RDM
-- F9 = Acc: enfeebles get their .Acc override (falls back to .Resistant); nukes are never touched.
return function(sim)
    sets.midcast['Enfeebling Magic'].Acc = {head = 'Acc Enfeeble Head'}
    sets.midcast.ElementalEnfeeble = sets.midcast.ElementalEnfeeble or {}
    sets.midcast.ElementalEnfeeble.Acc = {}
    sets.midcast.ElementalEnfeeble.Resistant = {neck = 'Resistant Neck'}
    local dia = {english = 'Distract III', action_type = 'Magic', skill = 'Enfeebling Magic', targets = {Enemy = true}}
    local burn = {english = 'Burn', action_type = 'Magic', skill = 'Elemental Magic', targets = {Enemy = true}}
    local nuke = {english = 'Fire V', action_type = 'Magic', skill = 'Elemental Magic', targets = {Enemy = true}}
    sim.command('set PrimaryMode Normal'); sim.clear()
    sim.call(extra_user_post_midcast, dia, 'MndEnfeebles', {})
    sim.check(not sim.equipped(sets.midcast['Enfeebling Magic'].Acc), 'Normal: no override')
    sim.command('set PrimaryMode Acc'); sim.clear()
    sim.call(extra_user_post_midcast, dia, 'MndEnfeebles', {})
    sim.check(sim.equipped(sets.midcast['Enfeebling Magic'].Acc), 'Acc: enfeebling .Acc override')
    sim.clear()
    sim.call(extra_user_post_midcast, burn, 'ElementalEnfeeble', {})
    sim.check(sim.equipped(sets.midcast.ElementalEnfeeble.Resistant), 'empty .Acc falls back to .Resistant')
    sim.clear()
    sim.call(extra_user_post_midcast, nuke, 'ElementalMagic', {})
    sim.check(#sim.report.messages >= 0 and not sim.equipped(sets.midcast.ElementalEnfeeble.Resistant), 'nukes are never touched')
end
