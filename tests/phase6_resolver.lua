-- sim: Eisenzahn RNG
-- Phase 6: core.pick gives the same set as RNG's old Double Shot ladder for every shape of gear file, and
-- gs c why reports the set Sel picked plus every GSX layer that went on and why.
return function(sim)
    -- The ladder as it was in RNG.lua before Phase 6 (with and without aftermath).
    local function old_ladder(DS, W, R, am)
        if am then
            if DS[W] then
                if DS[W][R] then return DS[W][R].AM or DS[W][R] end
                return DS[W].AM or DS[W]
            elseif DS[R] then return DS[R].AM or DS[R]
            end
            return DS.AM or DS
        end
        if DS[W] then return DS[W][R] or DS[W] end
        return DS[R] or DS
    end
    local shapes = {
        {},
        {AM = {}},
        {Acc = {}},
        {Acc = {AM = {}}, AM = {}},
        {['Fail-Not'] = {}},
        {['Fail-Not'] = {AM = {}}, Acc = {AM = {}}},
        {['Fail-Not'] = {Acc = {}}},
        {['Fail-Not'] = {Acc = {AM = {}}, AM = {}}, Acc = {}, AM = {}},
        {Gastraphetes = {Acc = {}}, Acc = {AM = {}}},
    }
    local n, same = 0, 0
    for _, DS in ipairs(shapes) do
        for _, W in ipairs({'Fail-Not', 'Gastraphetes', 'Annihilator'}) do
            for _, R in ipairs({'Normal', 'Acc'}) do
                for _, am in ipairs({false, true}) do
                    n = n + 1
                    if core.pick(DS, {W, R}, am and 'AM') == old_ladder(DS, W, R, am) then same = same + 1 end
                end
            end
        end
    end
    sim.check(same == n, ('core.pick matches the old Double Shot ladder: %d/%d cases'):format(same, n))

    -- The live path: Double Shot with aftermath on Fail-Not, ranged mode Acc.
    sets.buff['Double Shot'] = {head = 'DS Base', ['Fail-Not'] = {head = 'DS Fail-Not', Acc = {head = 'DS FN Acc',
        AM = {head = 'DS FN Acc AM'}}}}
    state.RangedMode:set('Acc')
    if state.Weapons:contains('Fail-Not') then state.Weapons:set('Fail-Not') else state.Weapons.value = 'Fail-Not' end
    local real_am = core.ranged.aftermath
    core.ranged.aftermath = function() return 3, 'Fail-Not' end
    state.Buff['Double Shot'] = true
    core.trace.begin('Ranged')
    job_post_midcast({action_type = 'Ranged Attack', english = 'Ranged', type = 'Misc', name = 'Ranged'}, nil, {})
    core.ranged.aftermath = real_am
    state.Buff['Double Shot'] = false
    local found = false
    for _, line in ipairs(core.trace.current) do
        if line:find('Double Shot [Fail-Not.Acc.AM]', 1, true) and line:find('head=DS FN Acc AM', 1, true) then found = true end
    end
    sim.check(found, 'Double Shot layer recorded with its path: Fail-Not.Acc.AM')

    -- gs c why: the set Sel picked (breadcrumbs) and the reasons, and gs c why 2 for the trail before.
    mote_vars.set_breadcrumbs:clear()
    mote_vars.set_breadcrumbs:append('sets'); mote_vars.set_breadcrumbs:append('midcast')
    mote_vars.set_breadcrumbs:append('RA'); mote_vars.set_breadcrumbs:append('Acc')
    core.trace.begin('Ranged 2')
    equip({body = 'Base Body'})
    core.because('test reason')
    sim.check(core.trace.current[1]:find('^sets%.midcast%.RA%.Acc  body=Base Body') ~= nil, 'base equip labelled with the set Sel picked')
    sim.check(core.trace.current[2] == '- test reason', 'decision line recorded')
    sim.report.messages = {}
    sim.command('why 2')
    local before = false
    for _, m in ipairs(sim.report.messages) do if tostring(m):find('DS FN Acc AM', 1, true) then before = true end end
    sim.check(before, 'gs c why 2 shows the trail before')
    sim.check(core.use({}, 'empty') == false and core.use(nil, 'none') == false, 'core.use skips missing or empty sets')
    -- Sel never clears its breadcrumbs between idle re-equips: each lookup appends 'sets', 'idle' again.
    core.trace.begin('idle')
    mote_vars.set_breadcrumbs:clear()
    for i = 1, 3 do
        mote_vars.set_breadcrumbs:append('sets'); mote_vars.set_breadcrumbs:append('idle')
        equip({neck = 'Idle Neck'})
    end
    local all_plain = true
    for i = 1, 3 do
        if not core.trace.current[i]:find('^sets%.idle  neck=Idle Neck') then all_plain = false end
    end
    sim.check(all_plain, 'repeated idle equips: each labelled sets.idle, not sets.idle.sets.idle... (' .. tostring(core.trace.current[2]) .. ')')
end
