-- sim: Eisenzahn WAR
-- Core runtime structure: hooks become bus events, commands are a registry, failures are contained.
return function(sim)
    local h = dofile(sim.dir .. '/_helpers.lua')
    local function count(pattern)
        local n = 0
        for _, m in ipairs(sim.messages()) do if m:find(pattern, 1, true) then n = n + 1 end end
        return n
    end

    -- Feature modules loaded and registered on the bus.
    sim.check(core.primary and core.pdl and core.ranged and core.ammo, 'GSX-Modes and GSX-Ranged loaded')
    sim.check(core.commands.why and core.commands.pdl and core.commands.ammo and core.commands.shots, 'commands registered')

    -- gs c core lists the commands; unknown commands fall through to Sel.
    sim.command('core')
    sim.check(count('gs c ammo') == 1 and count('gs c pdl') == 1, 'gs c core lists commands')

    -- A failing handler is reported once, not on every event.
    core.on('test_event', function() error('boom') end)
    for _ = 1, 20 do core.emit('test_event') end
    sim.check(count('handler error on test_event') == 1, 'a failing handler is reported once, got '..count('handler error on test_event'))
    -- that error was deliberate: take it out of the log so the run isn't flagged
    local msgs = sim.messages()
    for i = #msgs, 1, -1 do if msgs[i]:find('handler error on test_event', 1, true) then table.remove(msgs, i) end end

    -- A malformed action packet can't throw out of the translator.
    local ok = pcall(core.handle_action, { actor_id = player.id, category = 2, targets = { { id = 1 } } })
    sim.check(ok, 'malformed packet handled')

    -- Jobs without their own ranged layers (WAR) still get PDL on ranged attacks, exactly once.
    sets.midcast.RA = sets.midcast.RA or {}
    sets.midcast.RA.PDL = { neck = 'Iskur Gorget' }
    state.PDLMode:set('On'); core.pdl.update()
    sim.clear()
    local ra = { action_type = 'Ranged Attack', english = 'Ranged', name = 'Ranged', type = 'Misc' }
    sim.call(extra_user_post_midcast, ra, nil, {})
    local n = 0
    for _, e in ipairs(SIM.equips) do if e == sets.midcast.RA.PDL then n = n + 1 end end
    sim.check(core.ranged.owned ~= true and n == 1, 'WAR ranged attack: PDL applied once by the generic layer')

    -- Modes the modules track are saved.
    sim.check(core.settings.saved_states:contains('PrimaryMode') and core.settings.saved_states:contains('PDLMode')
        and core.settings.saved_states:contains('AmmoMode'), 'module modes are tracked for saving')
end
