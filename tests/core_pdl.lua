-- sim: Eisenzahn WAR
-- PDL: Auto turns on with 4 songs + 2 rolls, holds 5s after buffs drop, layers PDL sets, and DT slots win.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    sets.engaged.PDL = {head = 'PDL Head', body = 'PDL Body'}
    sets.engaged.DT = {body = 'DT Body'}
    sets.precast.WS["Ukko's Fury"] = sets.precast.WS["Ukko's Fury"] or {}
    sets.precast.WS["Ukko's Fury"].PDL = {neck = 'PDL Neck'}
    state.PDLMode:set('Auto')
    core.pdl.update()
    sim.check(not core.pdl.active, 'off with no buffs')
    buffactive['minuet'] = 2; buffactive['march'] = 2
    buffactive['chaos roll'] = 1
    core.pdl.update()
    sim.check(not core.pdl.active, '4 songs + 1 roll is one qualifier: still off')
    buffactive['samurai roll'] = 1
    core.pdl.update()
    sim.check(core.pdl.active, '4 songs + 2 rolls: on')

    local melee = core.pdl.melee({head = 'TP Head', body = 'TP Body', legs = 'TP Legs'})
    sim.check(melee.head == 'PDL Head' and melee.legs == 'TP Legs', 'PDL set layers over the TP set')
    state.HybridMode:options('Normal', 'DT'); state.HybridMode:set('DT')
    melee = core.pdl.melee({head = 'TP Head', body = 'TP Body'})
    sim.check(melee.body == 'DT Body' and melee.head == 'PDL Head', 'DT slots win over PDL')
    state.HybridMode:set('Normal')

    sim.clear()
    core.pdl.weaponskill({english = "Ukko's Fury"})
    sim.check(sim.equipped(sets.precast.WS["Ukko's Fury"].PDL), 'weaponskill PDL variant equipped')

    buffactive['minuet'] = nil; buffactive['march'] = nil
    core.pdl.update()
    sim.check(core.pdl.active, 'held on right after songs drop')
    sim.advance(6)
    core.pdl.update()
    sim.check(not core.pdl.active, 'off after the 5s hold')

    state.PDLMode:set('On'); core.pdl.update()
    sim.check(core.pdl.active, 'On forces it')
end
