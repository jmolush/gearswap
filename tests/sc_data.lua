-- sim: Eisenzahn SCH
-- The skillchain tables agree with BG Wiki's chart: every chain the SCH file can cast makes the skillchain it
-- names and bursts its element, and helix mode with no boss picks exactly your usual chains.
return function(sim)
    local n = 0
    for _ in pairs(core.sc.combo) do n = n + 1 end
    local l1 = 0
    for open, row in pairs(core.sc.combo) do
        if core.sc.level[open] == 1 then for _ in pairs(row) do l1 = l1 + 1 end end
    end
    sim.check(l1 == 19, 'the 19 level 1 combinations (got ' .. l1 .. ')')
    sim.check(core.sc.result('Fusion', 'Fragmentation') == 'Light' and core.sc.result('Gravitation', 'Distortion') == 'Darkness',
        'level 2 pairs make Light and Darkness')

    local bad = {}
    for _, lv in ipairs({'1', '2'}) do
        for el, e in pairs(data.skillchains.scholar[lv]) do
            local sc = core.sc.result(sc_spells[e.first_spell].prop, sc_spells[e.second_spell].prop)
            if sc ~= e.skillchain or not core.sc.bursts(sc, el) then bad[#bad + 1] = 'helix L' .. lv .. ' ' .. el end
            local pick = sc_pick(lv, el)
            if not pick or pick.first_spell ~= e.first_spell or pick.second_spell ~= e.second_spell then
                bad[#bad + 1] = 'helix mode changed ' .. lv .. ' ' .. el
            end
        end
        for el, p in pairs(data.skillchains.scholar_nonhelix[lv]) do
            local sc = core.sc.result(sc_spells[p[1]].prop, sc_spells[p[2]].prop)
            if not sc or core.sc.level[sc] ~= tonumber(lv) or not core.sc.bursts(sc, el) or sc_spells[p[2]].helix then
                bad[#bad + 1] = 'non-helix L' .. lv .. ' ' .. el
            end
        end
    end
    for el, e in pairs(data.skillchains.scholar['ws']) do
        if not core.sc.bursts(e.skillchain, el) or sc_spells[e.second_spell].prop ~= e.skillchain then bad[#bad + 1] = 'ws ' .. el end
    end
    sim.check(#bad == 0, 'every chain is valid (' .. table.concat(bad, ', ') .. ')')
    sim.check(table.concat(sc_walk({'Stone', 'Pyrohelix', 'Ionohelix'}), ' ') == 'Liquefaction Fusion', '3-step walk: Liquefaction then Fusion')
end
