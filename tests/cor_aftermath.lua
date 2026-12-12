-- sim: Eisenzahn COR
-- Aftermath sets follow the gun that earned the aftermath, by level, and sit under Triple Shot gear.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    h.monster(5102, 'Aminon')
    local ra = { action_type = 'Ranged Attack', english = 'Ranged', name = 'Ranged', type = 'Misc', skill = 'Marksmanship',
                 target = { id = 5102, distance = 10, model_size = 1, type = 'MONSTER', raw = '<t>' } }
    local AM = sets.midcast.RA.Aftermath
    sim.check(AM and AM['Death Penalty'] and AM['Death Penalty'].Lv3 and AM['Death Penalty'].Lv3.head, 'old AM set moved to Aftermath[Death Penalty].Lv3')

    player.equipment.range = 'Death Penalty'
    h.buff('Aftermath: Lv.3', true)
    sim.call(extra_user_buff_change, 'Aftermath: Lv.3', true, {})
    sim.clear()
    sim.call(job_post_midcast, ra, nil, {})
    sim.check(sim.equipped(AM['Death Penalty'].Lv3), 'Death Penalty AM3: Lv3 set on')

    -- Triple Shot goes on after the aftermath set, so its pieces win.
    h.buff('Triple Shot', true)
    sim.clear()
    sim.call(job_post_midcast, ra, nil, {})
    local order = {}
    for i, e in ipairs(SIM.equips) do if e == AM['Death Penalty'].Lv3 then order.am = i end; if e == sets.buff['Triple Shot'] then order.ts = i end end
    sim.check(order.am and order.ts and order.am < order.ts, 'Triple Shot set equips after the aftermath set')
    h.buff('Triple Shot', false)

    -- Swap to a gun that did not earn the aftermath: no aftermath set.
    player.equipment.range = 'Armageddon'
    sim.clear()
    sim.call(job_post_midcast, ra, nil, {})
    sim.check(not sim.equipped(AM['Death Penalty'].Lv3), 'other gun: Death Penalty aftermath set not used')
    sim.check(core.ranged.aftermath() == nil, 'aftermath belongs to Death Penalty only')

    -- Armageddon earns its own Lv.2: its gun table (any level) is used.
    h.buff('Aftermath: Lv.3', false)
    sim.call(extra_user_buff_change, 'Aftermath: Lv.3', false, {})
    AM['Armageddon'].head = 'Meghanada Visor +2'
    h.buff('Aftermath: Lv.2', true)
    sim.call(extra_user_buff_change, 'Aftermath: Lv.2', true, {})
    sim.clear()
    sim.call(job_post_midcast, ra, nil, {})
    sim.check(sim.equipped(AM['Armageddon']), 'Armageddon AM2 uses the Armageddon set')

    -- PDL ranged goes under the aftermath set and is not applied a second time by the core.
    sets.midcast.RA.PDL = { neck = 'Iskur Gorget' }
    state.PDLMode:set('On'); core.pdl.update()
    sim.clear()
    sim.call(job_post_midcast, ra, nil, {})
    sim.call(extra_user_post_midcast, ra, nil, {})
    local pdl, am, n = nil, nil, 0
    for i, e in ipairs(SIM.equips) do if e == sets.midcast.RA.PDL then pdl = pdl or i; n = n + 1 end; if e == AM['Armageddon'] then am = i end end
    sim.check(pdl and am and pdl < am and n == 1, 'PDL once, before the aftermath set')
end
